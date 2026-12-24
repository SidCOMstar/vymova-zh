"""Нарізає живі діалоги на репліки: assets/audio/p_cd<діалог>_<репліка>.ogg.

Джерело: Chinese Dialogues Podcast, Wen-Hua Teng, COERLL, University of Texas
at Austin (CC BY): https://coerll.utexas.edu/coerll/projects/chinese
Межі реплік у dialogues_cut.json знайдено вирівнюванням тексту з
розпізнаним мовленням і найтихішим місцем між репліками.

    python cut_dialogues.py <тека з ep01.mp3 … ep21.mp3>
"""
import json
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from make_audio import load, save

here = Path(__file__).resolve().parent
cuts = json.loads((here / 'dialogues_cut.json').read_text(encoding='utf8'))


def episode(item):
    ep, lines = item
    audio, rate = load(Path(sys.argv[1]) / f'ep{int(ep):02}.mp3')
    for name, start, end in lines:
        save(name, audio[int(start * rate):int(end * rate)], rate)


with ThreadPoolExecutor(4) as pool:
    list(pool.map(episode, cuts.items()))
