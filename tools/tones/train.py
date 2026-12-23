#!/usr/bin/env python3
"""Навчає перевірку тонів і пише lib/src/tone_model.dart та tone_refs.dart.

  python3 tools/tones/train.py --cmn ТЕКА --pinyin ТЕКА \
      --aishell ТЕКА [--dart dart]

  --cmn     cmn-*.mp3 з github.com/hugolpz/audio-cmn (склади Chen Wang і
            двоскладові слова Yue Tan, CC BY-SA 4.0)
  --pinyin  *.mp3 з github.com/davinfifield/mp3-chinese-pinyin-sound
  --aishell *.wav і *content.txt з AISHELL-3 (openslr.org/93, Apache-2.0):
            короткі фрази багатьох дикторів. З фраз із двох складів вчимо
            тони, з решти беремо діапазон голосу диктора

Ознаки рахує той самий код Dart, що й телефон (extract.dart). Перед навчанням
друкує точність на голосах, яких модель не чула: склади — між двома
дикторами, слова — на відкладених дикторах AISHELL-3.

Слова мають дві моделі: без діапазону голосу і з ним (toneNet…Voice).
Діапазон рахуємо з кількох інших записів того самого диктора, як на телефоні
з тесту голосу (voice_profile.dart).

Потрібно: pip install numpy scikit-learn pypinyin; ffmpeg.
"""
import argparse
import re
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from pypinyin import Style, lazy_pinyin
from sklearn.model_selection import GroupKFold
from sklearn.neural_network import MLPClassifier
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler

ROOT = Path(__file__).resolve().parents[2]
N = 24


def features(files, dart, tmp):
    """[(файл, мітка)] → {мітка: ознаки}."""
    def convert(item):
        i, (path, label) = item
        out = Path(tmp) / f'{i}.f32'
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(path), '-ac', '1', '-ar',
                        '16000', '-f', 'f32le', str(out)], check=True)
        return f'{out}\t{label}'
    with ThreadPoolExecutor(4) as pool:
        lines = list(pool.map(convert, enumerate(files)))
    # Рахуємо чотирма процесами: файлів тисячі.
    jobs = []
    for k in range(4):
        lst, res = Path(tmp) / f'list{k}.tsv', Path(tmp) / f'out{k}.tsv'
        lst.write_text('\n'.join(lines[k::4]), encoding='utf8')
        jobs.append((res, subprocess.Popen(
            [dart, str(ROOT / 'tools/tones/extract.dart'), str(lst), str(res)],
            stdout=subprocess.DEVNULL)))
    rows = []
    for res, job in jobs:
        if job.wait() != 0:
            raise SystemExit('extract.dart не спрацював')
        rows += [r.split('\t') for r in res.read_text(encoding='utf8').splitlines()]
    return ([r[1] for r in rows], np.array([float(r[2]) for r in rows]),
            np.array([[float(v) for v in r[3].split()] for r in rows]))


def augment(x, y, times=4):
    """Інший діапазон голосу, нахил, темп і шум: щоб не вчити одного диктора."""
    rng = np.random.default_rng(1)
    g = np.linspace(0, 1, N)
    out = [x]
    for _ in range(times):
        z = x.copy()
        n = len(z)
        z[:, :N] = z[:, :N] * rng.uniform(.6, 1.4, (n, 1)) + rng.uniform(-1.5, 1.5, (n, 1)) * (g - .5)
        for i in range(n):
            w = g ** np.exp(rng.uniform(-.3, .3))
            for b in (0, N, 2 * N):
                z[i, b:b + N] = np.interp(w, g, z[i, b:b + N])
        z[:, N:2 * N] += rng.normal(0, .25, (n, N))
        z[:, 2 * N:3 * N] += rng.normal(0, .6, (n, N))
        z[:, 3 * N] *= rng.uniform(.6, 1.7, n)
        out.append(z)
    return np.concatenate(out), np.tile(y, times + 1)


def fit(x, y, extra=None):
    """extra(i) → додаткові ознаки рядків i; щоразу з іншої вибірки записів."""
    y = np.array(y)
    if extra is None:
        a, b = augment(x, y)
        net = MLPClassifier((24,), activation='tanh', alpha=3, max_iter=300, random_state=0)
    else:
        rows = np.arange(len(x))
        a, b = augment(x, y)
        a = np.column_stack([a, np.concatenate([extra(rows) for _ in range(len(a) // len(x))])])
        net = MLPClassifier((24,), activation='tanh', alpha=3, max_iter=120, random_state=0)
    return make_pipeline(StandardScaler(), net).fit(a, b)


def voice(rows, who, mean, x, rng):
    """Де слово лежить у діапазоні диктора: те саме, що VoiceProfile.features."""
    out = []
    for i in rows:
        others = np.flatnonzero((who == who[i]) & (np.arange(len(who)) != i))
        k = min(len(others), rng.integers(6, 21))
        others = rng.choice(others, k, replace=False)
        low, mid, high = np.percentile(mean[others, None] + x[others, :N], [10, 50, 90])
        span = np.clip(high - low, 4, 16)
        out.append([mean[i] - mid, (mean[i] - mid) / span * 8, span])
    return np.array(out)


def dart_list(a):
    if np.ndim(a) == 0:
        return f'{a:.4g}'
    return '[' + ','.join(dart_list(v) for v in a) + ']'


def dart_net(name, about, net, limit=0.0):
    scaler, mlp = net[0], net[1]
    assert list(mlp.classes_) == [str(i + 1) for i in range(len(mlp.classes_))], mlp.classes_
    return (f'/// {about}\nconst {name} = ToneNet(\n'
            f'  mean: {dart_list(scaler.mean_)},\n  scale: {dart_list(scaler.scale_)},\n'
            f'  w1: {dart_list(mlp.coefs_[0])},\n  b1: {dart_list(mlp.intercepts_[0])},\n'
            f'  w2: {dart_list(mlp.coefs_[1])},\n  b2: {dart_list(mlp.intercepts_[1])},\n'
            f'  limit: {limit:.3g},\n);\n')


def main():
    a = argparse.ArgumentParser()
    a.add_argument('--cmn', required=True)
    a.add_argument('--pinyin', required=True)
    a.add_argument('--aishell', required=True)
    a.add_argument('--dart', default='dart')
    a = a.parse_args()
    files = []
    for f in sorted(Path(a.cmn).glob('cmn-*.mp3')):
        n = f.stem[4:]
        if re.fullmatch('[a-zü]+[1-4]', n):
            files.append((f, f'chen {n[-1]}'))
        elif re.fullmatch('[\u4e00-\u9fff]{2}', n) and not set('一不') & set(n):
            t = ''.join(s[-1] for s in lazy_pinyin(
                n, style=Style.TONE3, neutral_tone_with_five=True))
            files.append((f, f'word {"23" if t == "33" else t}'))
    for f in sorted(Path(a.pinyin).glob('*.mp3')):
        if re.fullmatch('[a-zü]+[1-4]', f.stem):
            files.append((f, f'pd {f.stem[-1]}'))
    for text in sorted(Path(a.aishell).glob('*content.txt')):
        for line in text.read_text(encoding='utf8').splitlines():
            name, said = line.split('\t')
            p = said.split()
            f = Path(a.aishell) / name
            if not f.exists():
                continue
            t = ''.join(q[-1] for q in p[1::2])
            if not re.fullmatch('[1-4][1-5]', t):
                t = '-'
            files.append((f, f'{name[:7]} {"23" if t == "33" else t}'))
    with tempfile.TemporaryDirectory() as tmp:
        labels, mean, x = features(files, a.dart, tmp)
    kind = np.array([s.split()[0] for s in labels])
    tone = np.array([s.split()[1] for s in labels])

    # Два диктори — замало, щоб рахувати поріг: обрано за рядками нижче.
    single_limit = .05
    for p, q in (('chen', 'pd'), ('pd', 'chen')):
        net = fit(x[kind == p], tone[kind == p])
        r = net.predict_proba(x[kind == q])
        o = tone[kind == q].astype(int) - 1
        print(f'Склади: навчання {p}, перевірка на {q}: {(r.argmax(1) == o).mean():.3f}, '
              + ', '.join(f'limit {t}: помічено {np.mean([(r[o != k, k] < t).mean() for k in range(4)]):.3f} '
                          f'даремно {(r[np.arange(len(o)), o] < t).mean():.3f}' for t in (.02, .05, .1)))
    pd_chen = np.isin(kind, ['chen', 'pd'])
    single = fit(x[pd_chen], tone[pd_chen])
    use = np.array([len(t) == 2 for t in tone])
    use &= np.array([(kind == k).sum() > 6 for k in kind])
    idx = np.flatnonzero(use)
    who, many = kind[idx], kind[idx] != 'word'
    print(f'Слова: {(~many).sum()} від Yue Tan, {many.sum()} від '
          f'{len(set(who[many]))} дикторів AISHELL-3')
    rng = np.random.default_rng(0)
    nets = []
    for i in (0, 1):
        y = np.array([t[i] for t in tone[idx]])
        ok = y.astype(int) - 1
        for with_voice in (False, True):
            def train(rows):
                # Дикторів AISHELL багато, але записів від кожного мало: беремо їх тричі.
                rows = np.concatenate([rows] + [rows[many[rows]]] * 2)
                return fit(x[idx[rows]], y[rows], (lambda r: voice(
                    idx[rows[r]], kind, mean, x, rng)) if with_voice else None)

            p = np.zeros((len(idx), len(set(y))))
            for a_, b_ in GroupKFold(4).split(idx, y, who):
                net = train(a_)
                z = x[idx[b_]]
                if with_voice:
                    z = np.column_stack([z, voice(idx[b_], kind, mean, x, rng)])
                p[np.ix_(b_, [int(c) - 1 for c in net[1].classes_])] = net.predict_proba(z)
            q, o = p[many], ok[many]
            # Помилка = імовірність потрібного тону нижча за limit. Беремо limit,
            # за якого носія даремно виправляємо у 2% складів.
            limit = np.quantile(q[np.arange(len(o)), o], .02)
            # Наче учень сказав цей тон замість будь-якого іншого.
            caught = np.mean([(q[o != k, k] < limit).mean() for k in range(4)])
            print(f'Склад {i + 1}, {"з діапазоном" if with_voice else "без діапазону"}: '
                  f'вгадано {(q.argmax(1) == o).mean():.3f}, помічено чужих тонів '
                  f'{caught:.3f}, limit {limit:.3f}', flush=True)
            name = f'toneNet{("First", "Second")[i]}{"Voice" if with_voice else ""}'
            about = (f'{("Перший", "Другий")[i]} склад двоскладового слова'
                     f'{", діапазон голосу відомий" if with_voice else ""}.')
            nets.append(dart_net(name, about, train(np.arange(len(idx))), limit))

    head = '// Згенеровано tools/tones/train.py, не редагувати.\n'
    (ROOT / 'lib/src/tone_model.dart').write_text(
        head + "import 'tone.dart';\n\n"
        + dart_net('toneNetSingle', 'Окремий склад: тони 1–4.', single, single_limit) + '\n'
        + '\n'.join(nets),
        encoding='utf8')
    print('Записано tone_model.dart')


if __name__ == '__main__':
    main()
