"""Живі голоси з AISHELL-3: речення p_lv*.ogg і слова w_*.ogg.

AISHELL-3, Beijing Shell Shell Technology, Apache License 2.0,
https://www.openslr.org/93/. aishell_cut.json: ім'я файлу → [запис, початок,
кінець, темп]. Слова, для яких в Audio-CMN нема запису, вирізано з живих фраз
за часом розпізнаних складів і найтихішим місцем між ними; кожне потім окремо
розпізнано двома моделями й перевірено на тони. Темп менший за 1: слово,
сказане у фразі надто швидко, трохи сповільнено без зміни висоти.

Запускати перед make_audio.py: воно доозвучить лише те, чого бракує.

    python cut_aishell.py <тека з SSB*.wav>
"""
import json
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np

from make_audio import load, save


def slower(audio, rate, tempo):
    if tempo >= 1:
        return audio
    raw = subprocess.run(
        ['ffmpeg', '-v', 'error', '-f', 'f32le', '-ar', str(rate), '-ac', '1', '-i', '-',
         '-af', f'atempo={tempo}', '-f', 'f32le', '-'],
        input=audio.astype('float32').tobytes(), capture_output=True, check=True).stdout
    return np.frombuffer(raw, 'float32').copy()


def one(item):
    name, (utterance, start, end, tempo) = item
    audio, rate = load(Path(sys.argv[1]) / f'{utterance}.wav')
    part = audio[int(start * rate):int(end * rate) if end else None]
    save(name, slower(part, rate, tempo), rate)


if __name__ == '__main__':
    cuts = json.loads((Path(__file__).resolve().parent / 'aishell_cut.json').read_text(encoding='utf8'))
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(one, cuts.items()))
