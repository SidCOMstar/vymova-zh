"""Озвучує окремі слова моделлю Qwen3-TTS (Apache-2.0) у ТЕКА/qwen/<слово>_<голос>_<спроба>.wav.

    pip install qwen-tts soundfile
    python qwen_words.py --model ТЕКА --records ТЕКА --voice Vivian --take 1 слово…

Модель: https://huggingface.co/Qwen/Qwen3-TTS-12Hz-0.6B-CustomVoice. Спроби
різні, бо звук щоразу інший: слово озвучували до 9 разів голосами Vivian і
Serena і брали спробу, де слово впізнала модель розпізнавання, а обидва тони
збіглися за нашою ж перевіркою (toneNetFirst, toneNetSecond). Вибір записано
у whole_words.json. Точно той самий звук повторний запуск не дасть.
"""
import argparse
from pathlib import Path

BATCH = 32


def main():
    a = argparse.ArgumentParser()
    a.add_argument('--model', required=True)
    a.add_argument('--records', required=True)
    a.add_argument('--voice', default='Vivian', choices=['Vivian', 'Serena'])
    a.add_argument('--take', type=int, default=1)
    a.add_argument('words', nargs='+')
    a = a.parse_args()
    import soundfile
    import torch
    from qwen_tts import Qwen3TTSModel
    out = Path(a.records) / 'qwen'
    out.mkdir(parents=True, exist_ok=True)
    # bfloat16 на процесорі в кілька разів швидший за float32.
    tts = Qwen3TTSModel.from_pretrained(a.model, device_map='cpu', dtype=torch.bfloat16)
    words = sorted(a.words, key=len)
    for i in range(0, len(words), BATCH):
        part = words[i:i + BATCH]
        torch.manual_seed(1000 * a.take + i)
        audio, rate = tts.generate_custom_voice(
            text=[w + '。' for w in part], language=['Chinese'] * len(part),
            speaker=[a.voice] * len(part), max_new_tokens=16 + 6 * len(part[-1]))
        for w, x in zip(part, audio):
            soundfile.write(out / f'{w}_{a.voice}_{a.take}.wav', x, rate)


if __name__ == '__main__':
    main()
