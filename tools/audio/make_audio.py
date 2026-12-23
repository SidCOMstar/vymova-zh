#!/usr/bin/env python3
"""Озвучує Vymova ZH: читає lib/src/*.dart і створює файли, яких ще нема.

  python3 tools/audio/make_audio.py --kokoro ТЕКА --words ТЕКА --syllables ТЕКА

  --kokoro     розпакована модель kokoro-multi-lang-v1_1 (випуск tts-models
               у github.com/k2-fsa/sherpa-onnx), Apache-2.0
  --words      записи слів <слово>.mp3 (audio-cmn, Yue Tan, CC BY-SA 4.0);
               якого слова нема, те озвучує Kokoro
  --syllables  записи складів cmn-<склад><тон>.mp3 (audio-cmn, Chen Wang)

Голоси вибрав Ігор 23.12.2026: жінка zf_047 (30), чоловік zm_082 (95).

Kokoro запускаємо напряму через onnxruntime, а не через sherpa-onnx: та
додає зайвий склад на початку («不老师» замість «老师»). Склади беремо з
піньїню в даних, тож модель не вгадує читання ієрогліфів.

Потрібно: pip install numpy scipy onnxruntime pypinyin; ffmpeg з libopus.
"""
import argparse
import re
import subprocess
from collections import Counter, defaultdict
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'lib' / 'src'
OUT = ROOT / 'assets' / 'audio'
WOMAN, MAN = 30, 95

MARKS = {c: (p, i + 1) for p, row in {
    'a': 'āáǎà', 'e': 'ēéěè', 'i': 'īíǐì', 'o': 'ōóǒò', 'u': 'ūúǔù',
    'ü': 'ǖǘǚǜ'}.items() for i, c in enumerate(row)}


def numbered(s):
    tone, out = 5, ''
    for c in s:
        p, t = MARKS.get(c, (c, None))
        out += p
        tone = t or tone
    return out + str(tone)


def is_han(c):
    return '\u4e00' <= c <= '\u9fff'


class Kokoro:
    def __init__(self, folder):
        import onnxruntime as ort
        from pypinyin import Style, lazy_pinyin
        f = Path(folder)
        self.tokens = {}
        for line in open(f / 'tokens.txt', encoding='utf8'):
            a, b = line.rstrip('\n').rsplit(' ', 1)
            self.tokens[a or ' '] = int(b)
        seen = defaultdict(Counter)
        for line in open(f / 'lexicon-zh.txt', encoding='utf8'):
            w, *p = line.split()
            if len(w) == 1 and p and p[-1] in '12345':
                q = lazy_pinyin(w, style=Style.TONE3, neutral_tone_with_five=True, v_to_u=True)[0]
                if q[-1] == p[-1]:
                    seen[q[:-1]][''.join(p[:-1])] += 1
        self.phones = {k: v.most_common(1)[0][0] for k, v in seen.items()}
        self.phones.setdefault('shei', 'ㄕㄟ')  # 谁: словник знає лише shuí
        self.voices = np.fromfile(f / 'voices.bin', 'float32').reshape(103, -1, 1, 256)
        o = ort.SessionOptions()
        o.intra_op_num_threads = 4
        self.net = ort.InferenceSession(str(f / 'model.onnx'), o)

    def text(self, zh, pinyin, vocab):
        """Слова через «/», тони з урахуванням двох третіх поруч."""
        syl = [numbered(s) for s in pinyin.split()]
        assert len(syl) == sum(map(is_han, zh)), (zh, pinyin)
        out, k, i = '', 0, 0
        while i < len(zh):
            if not is_han(zh[i]):
                out = out.rstrip('/') + {'，': ',', '？': '?', '！': '!'}.get(zh[i], '.')
                i += 1
                continue
            n = next(n for n in (4, 3, 2, 1) 
                     if n == 1 or (i + n <= len(zh) and zh[i:i + n] in vocab))
            for j in range(k, k + n):
                s = syl[j]
                pos = i + j - k
                joined = pos + 1 < len(zh) and is_han(zh[pos + 1])
                if s[-1] == '3' and joined and syl[j + 1][-1] == '3':
                    s = s[:-1] + '2'
                out += self.phones[s[:-1]] + s[-1]
            out += '/'
            k += n
            i += n
        out = out.rstrip('/')
        return out if out[-1] in '.?!' else out + '.'

    def say(self, phones, voice, speed=0.9):
        ids = [self.tokens[c] for c in phones]
        a = self.net.run(None, {
            'tokens': np.array([[0, *ids, 0]], dtype=np.int64),
            'style': self.voices[voice][min(len(ids), 509)],
            'speed': np.array([speed], 'float32')})[0].squeeze()
        return a, 24000


def load(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', str(path), '-ac', '1', '-ar',
                          '24000', '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, 'float32').copy(), 24000


def save(name, audio, rate):
    from scipy.signal import butter, sosfiltfilt
    # Без гулу й зсуву, без тиші на краях, однакова гучність.
    x = sosfiltfilt(butter(2, 60, 'hp', fs=rate, output='sos'), audio)
    k = rate // 100
    e = np.sqrt(np.convolve(x ** 2, np.ones(k) / k, 'same'))
    on = np.where(e > e.max() * 0.02)[0]
    x = x[max(0, on[0] - 6 * k):on[-1] + 12 * k]
    fade = np.minimum(1, np.minimum(np.arange(len(x)), np.arange(len(x))[::-1]) / (2 * k))
    x = x * fade
    x *= 0.09 / np.sqrt(np.mean(x[np.abs(x) > 0.1 * np.abs(x).max()] ** 2)) * 1.6
    x = np.clip(x * min(1, 0.95 / np.abs(x).max()), -1, 1).astype('float32')
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(rate), '-ac', '1',
                    '-i', '-', '-c:a', 'libopus', '-b:a', '32k', str(OUT / f'{name}.ogg')],
                   input=x.tobytes(), check=True)


# Слово записане не так, як його вчимо: у слухавку кажуть wéi, а в записі wèi.
AS_SYLLABLE = {'喂': 'wei2'}


def join_number(zh, folder):
    """十一, 二十…: записів носія нема, а Kokoro псує тони окремих слів, тому
    складаємо зі слів 一…十 того самого диктора."""
    parts = []
    for n, c in enumerate(zh):
        a, rate = load(Path(folder) / f'{c}.mp3')
        k = rate // 100
        e = np.sqrt(np.convolve(a ** 2, np.ones(k) / k, 'same'))
        on = np.where(e > e.max() * 0.03)[0]
        a = a[on[0]:on[-1]]
        if n + 1 < len(zh):
            # Третій тон перед іншим складом низький, без підйому в кінці.
            if c in '五九':
                a = a[:int(len(a) * 0.62)]
            speed = 1.3
        else:
            speed = 1.1
        a = np.frombuffer(subprocess.run(
            ['ffmpeg', '-v', 'error', '-f', 'f32le', '-ar', str(rate), '-ac', '1', '-i', '-',
             '-af', f'atempo={speed}', '-f', 'f32le', '-'],
            input=a.astype('float32').tobytes(), capture_output=True, check=True).stdout, 'float32')
        fade = np.minimum(1, np.minimum(np.arange(len(a)), np.arange(len(a))[::-1]) / (2 * k))
        parts += [a * fade / np.sqrt(np.mean(a ** 2)), np.zeros(3 * k)]
    return np.concatenate(parts[:-1]) * 0.1, rate


def plan():
    """(файл, ієрогліфи, піньїнь, голос, вид)"""
    q = r"'((?:[^'\\]|\\.)*)'"
    s = r',\s*'
    words = (SRC / 'words.dart').read_text(encoding='utf8')
    jobs = []
    for m in re.finditer(rf'Word\(\s*{q}{s}{q}{s}{q}{s}{q}{s}{q}{s}{q}', words):
        i, zh, py, _, sz, sp = m.groups()
        jobs += [(f'w_{i}', zh, py, WOMAN, 'word'), (f's_{i}', sz, sp, WOMAN, 'text')]
    for m in re.finditer(rf'Say\(\s*{q}{s}{q}{s}{q}{s}{q}(\s*,\s*partner: true)?',
                         (SRC / 'phrases.dart').read_text(encoding='utf8')):
        jobs.append((f'p_{m[1]}', m[2], m[3], MAN if m[5] else WOMAN, 'text'))
    grammar = ''.join((SRC / f).read_text(encoding='utf8')
                      for f in ('grammar.dart', 'articles.dart'))
    for part in grammar.split('\n  Rule(\n')[1:]:
        rid = re.match(rf'\s*{q}', part)[1]
        for n, e in enumerate(re.finditer(rf'Example\(\s*{q}{s}{q}', part)):
            jobs.append((f'g_{rid}_{n}', e[1], e[2], WOMAN if n % 2 == 0 else MAN, 'text'))
    for p in dict.fromkeys(re.findall(r"LetterWord\(\s*'([^']+)'",
                                      (SRC / 'letters.dart').read_text(encoding='utf8'))):
        key = numbered(p).replace('ü', 'v')
        jobs.append((f'y_{key}', '', p, WOMAN, 'syllable'))
    return jobs


def main():
    a = argparse.ArgumentParser()
    a.add_argument('--kokoro', required=True)
    a.add_argument('--words', required=True)
    a.add_argument('--syllables', required=True)
    a = a.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    jobs = plan()
    vocab = {z for n, z, *_ in jobs if n.startswith('w_')} | {
        '乌克兰', '安娜', '王明', '两个', '什么', '我们', '他们', '你们'}
    todo = [j for j in jobs if not (OUT / f'{j[0]}.ogg').exists()]
    print(f'Усього {len(jobs)}, озвучити {len(todo)}')
    tts = None
    for name, zh, py, voice, kind in todo:
        native = (Path(a.words) / f'{zh}.mp3' if kind == 'word' else
                  Path(a.syllables) / f'cmn-{name[2:]}.mp3')
        if zh in AS_SYLLABLE and kind == 'word':
            native = Path(a.syllables) / f'cmn-{AS_SYLLABLE[zh]}.mp3'
        if kind != 'text' and native.exists():
            save(name, *load(native))
            continue
        if kind == 'word' and len(zh) > 1 and not zh.strip('一二三四五六七八九十'):
            save(name, *join_number(zh, a.words))
            continue
        if kind == 'word':
            print('Нема запису носія, озвучує Kokoro:', zh)
        tts = tts or Kokoro(a.kokoro)
        save(name, *tts.say(tts.text(zh, py, vocab), voice, 0.8 if kind == 'word' else 0.9))


if __name__ == '__main__':
    main()
