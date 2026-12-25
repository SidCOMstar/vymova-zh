"""Озвучує речення (s_, p_, g_*.ogg) моделлю Qwen3-TTS (Apache-2.0).

    pip install qwen-tts soundfile
    python qwen_sentences.py --model ТЕКА [--take 1] [назва…]

Голоси: Vivian, чоловічі репліки Uncle_Fu (Dylan і Eric говорять діалектом).
Модель говорить близько 0,21 с на склад, для навчання зашвидко, тому ffmpeg
(rubberband) сповільнює до 0,27 с, але не більш як на чверть.

qwen_sentences.json: назва → [голос, спроба, темп]. Спробу вибрано так: модель
розпізнавання має почути всі склади речення. Тони в реченнях так не
перевіряються. Назв, яких там нема, Qwen не вимовив чисто за 5 спроб: їх читає
Kokoro (make_audio.py). Точно той самий звук повторний запуск не дасть.
"""
import argparse
import json
import subprocess
import tempfile
from pathlib import Path

import numpy as np

from make_audio import MAN, load, plan, save

TARGET = 0.27
BATCH = 24


def pace(audio, rate, count):
    """Секунд на склад від першого до останнього звуку."""
    k = rate // 100
    e = np.sqrt(np.convolve(audio ** 2, np.ones(k) / k, 'same'))[::k]
    on = np.where(e > 0.03 * e.max())[0]
    return (on[-1] - on[0]) * 0.01 / count


def main():
    a = argparse.ArgumentParser()
    a.add_argument('--model', required=True)
    a.add_argument('--take', type=int, default=1)
    a.add_argument('names', nargs='*')
    a = a.parse_args()
    import soundfile
    import torch
    from qwen_tts import Qwen3TTSModel
    chosen = json.loads((Path(__file__).parent / 'qwen_sentences.json').read_text(encoding='utf8'))
    jobs = sorted((j for j in plan() if j[4] == 'text' and j[0] in (a.names or chosen)),
                  key=lambda j: len(j[1]))
    tts = Qwen3TTSModel.from_pretrained(a.model, device_map='cpu', dtype=torch.bfloat16)
    for i in range(0, len(jobs), BATCH):
        part = jobs[i:i + BATCH]
        torch.manual_seed(1000 * a.take + i)
        audio, rate = tts.generate_custom_voice(
            text=[j[1] for j in part], language=['Chinese'] * len(part),
            speaker=['Uncle_Fu' if j[3] == MAN else 'Vivian' for j in part],
            max_new_tokens=20 + int(5.5 * len(part[-1][1])))
        for j, x in zip(part, audio):
            tempo = min(1, max(0.75, pace(x, rate, len(j[2].split())) / TARGET))
            with tempfile.TemporaryDirectory() as tmp:
                raw, slow = f'{tmp}/a.wav', f'{tmp}/b.wav'
                soundfile.write(raw, x, rate)
                subprocess.run(['ffmpeg', '-v', 'error', '-i', raw, '-af',
                                f'rubberband=tempo={tempo:.3f}:formant=preserved:pitchq=quality',
                                slow], check=True)
                save(j[0], *load(slow))


if __name__ == '__main__':
    main()
