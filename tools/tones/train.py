#!/usr/bin/env python3
"""Навчає перевірку тонів і пише lib/src/tone_model.dart та tone_refs.dart.

  python3 tools/tones/train.py --cmn ТЕКА --pinyin ТЕКА \
      --aishell ТЕКА [--dart dart]

  --cmn     cmn-*.mp3 з github.com/hugolpz/audio-cmn (склади Chen Wang і
            двоскладові слова Yue Tan, CC BY-SA 4.0)
  --pinyin  *.mp3 з github.com/davinfifield/mp3-chinese-pinyin-sound
  --aishell *.wav і *content.txt з AISHELL-3 (openslr.org/93, Apache-2.0):
            беремо лише фрази з двох складів, багато дикторів

Ознаки рахує той самий код Dart, що й телефон (extract.dart). Перед навчанням
друкує точність на голосах, яких модель не чула: склади — між двома
дикторами, слова — на відкладених дикторах AISHELL-3.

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
    lst, res = Path(tmp) / 'list.tsv', Path(tmp) / 'out.tsv'
    lst.write_text('\n'.join(lines), encoding='utf8')
    subprocess.run([dart, str(ROOT / 'tools/tones/extract.dart'), str(lst), str(res)],
                   check=True, stdout=subprocess.DEVNULL)
    rows = [r.split('\t') for r in res.read_text(encoding='utf8').splitlines()]
    return [r[1] for r in rows], np.array([[float(v) for v in r[2].split()] for r in rows])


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


def fit(x, y):
    net = make_pipeline(StandardScaler(), MLPClassifier(
        (24,), activation='tanh', alpha=3, max_iter=300, random_state=0))
    return net.fit(*augment(x, np.array(y)))


def dart_list(a):
    if np.ndim(a) == 0:
        return f'{a:.4g}'
    return '[' + ','.join(dart_list(v) for v in a) + ']'


def dart_net(name, about, net):
    scaler, mlp = net[0], net[1]
    assert list(mlp.classes_) == [str(i + 1) for i in range(len(mlp.classes_))], mlp.classes_
    return (f'/// {about}\nconst {name} = ToneNet(\n'
            f'  mean: {dart_list(scaler.mean_)},\n  scale: {dart_list(scaler.scale_)},\n'
            f'  w1: {dart_list(mlp.coefs_[0])},\n  b1: {dart_list(mlp.intercepts_[0])},\n'
            f'  w2: {dart_list(mlp.coefs_[1])},\n  b2: {dart_list(mlp.intercepts_[1])},\n);\n')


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
            if len(p) != 4 or not f.exists():
                continue
            t = p[1][-1] + p[3][-1]
            if re.fullmatch('[1-4][1-5]', t):
                files.append((f, f'{name[:7]} {"23" if t == "33" else t}'))
    with tempfile.TemporaryDirectory() as tmp:
        labels, x = features(files, a.dart, tmp)
    kind = np.array([s.split()[0] for s in labels])
    tone = np.array([s.split()[1] for s in labels])

    for p, q in (('chen', 'pd'), ('pd', 'chen')):
        score = fit(x[kind == p], tone[kind == p]).score(x[kind == q], tone[kind == q])
        print(f'Склади: навчання {p}, перевірка на {q}: {score:.3f}')
    pd_chen = np.isin(kind, ['chen', 'pd'])
    single = fit(x[pd_chen], tone[pd_chen])
    w, wt, who = x[~pd_chen], tone[~pd_chen], kind[~pd_chen]
    many = who != 'word'
    print(f'Слова: {(~many).sum()} від Yue Tan, {many.sum()} від '
          f'{len(set(who[many]))} дикторів AISHELL-3')
    pair = []
    for i in (0, 1):
        y = np.array([t[i] for t in wt])
        p = np.zeros((len(w), len(set(y))))
        for train, test in GroupKFold(4).split(w, y, who):
            net = fit(w[train], y[train])
            p[np.ix_(test, [int(c) - 1 for c in net[1].classes_])] = net.predict_proba(w[test])
        ok = y.astype(int) - 1
        mine = p[np.arange(len(w)), ok]
        # Ті самі пороги, що в pron_score.dart (judgeTone, слова).
        false = (p.max(1) > .85) & (mine < .03)
        # Наче учень сказав цей тон замість будь-якого іншого.
        caught = np.mean([((p.max(1) > .85) & (p[:, k] < .03))[ok != k].mean() for k in range(4)])
        for name, m in (('незнайомі диктори', many), ('Yue Tan', ~many)):
            print(f'Склад {i + 1}, {name}: вгадано {(p.argmax(1) == ok)[m].mean():.3f}, '
                  f'хибних зауважень {false[m].mean():.3f}')
        print(f'  помічено чужих тонів: {caught:.3f}')
        pair.append(fit(w, y))

    head = '// Згенеровано tools/tones/train.py, не редагувати.\n'
    (ROOT / 'lib/src/tone_model.dart').write_text(
        head + "import 'tone.dart';\n\n"
        + dart_net('toneNetSingle', 'Окремий склад: тони 1–4.', single) + '\n'
        + dart_net('toneNetFirst', 'Перший склад двоскладового слова.', pair[0]) + '\n'
        + dart_net('toneNetSecond', 'Другий склад; індекс 4 — легкий тон.', pair[1]),
        encoding='utf8')
    print('Записано tone_model.dart')


if __name__ == '__main__':
    main()
