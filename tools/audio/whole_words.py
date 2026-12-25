"""Цілі слова, яких нема в Audio-CMN: w_*.ogg, без склеювання зі складів.

Раніше їх складали з окремих записів або вирізали з живих фраз, і на слух
вони були неприродні. Тепер спершу беремо запис людини, яка прочитала саме
це слово, а коли його нема, читає Kokoro. Окремому слову він псує тони, тому
слово стоїть на початку короткої фрази перед паузою («过敏，对不对？»), і
відрізаємо його по цій паузі.

whole_words.json: слово → ["kokoro", номер із CARRIERS] або [збірка, файл].
Варіант вибрано так: слово мають упізнати дві моделі розпізнавання, а
висота голосу має відповідати тонам.

З 0.27 більшість слів Kokoro замінив Qwen3-TTS: ["qwen", голос, спроба], файли
дає qwen_words.py. Kokoro лишився там, де Qwen не пройшов перевірки.

  cmn-balm-congcong (CC BY 3.0), cmn-caen-tan (CC BY-SA 3.0 US): Shtooka,
      https://fsi-languages.yojik.eu/audiocollections/
  commons: Lingua Libre у Wikimedia Commons, автора вказано в README

Запускати перед make_audio.py:

    python whole_words.py --kokoro ТЕКА --records ТЕКА
"""
import argparse
import json
from pathlib import Path

import numpy as np

from make_audio import WOMAN, Kokoro, load, plan, save

# Що йде після слова, як це читати, швидкість.
CARRIERS = [
    ('，对不对？', 'duì bú duì', 0.85),
    ('，我知道。', 'wǒ zhī dào', 0.8),
    ('，这是什么？', 'zhè shì shén me', 0.75),
    ('，好吗？', 'hǎo ma', 0.8),
    ('，再说一遍。', 'zài shuō yí biàn', 0.78),
    ('。再说一遍。', 'zài shuō yí biàn', 0.72),
]


def before_pause(audio):
    """Усе до найдовшої паузи (Kokoro: 24 кГц, крок 5 мс)."""
    k = 240
    e = np.sqrt(np.convolve(audio ** 2, np.ones(k) / k, 'same'))[::120]
    loud = np.where(20 * np.log10(e / e.max() + 1e-6) > -30)[0]
    gaps = np.diff(loud)
    at = int(gaps.argmax())
    if gaps[at] < 11:
        raise ValueError('нема паузи')
    return audio[max(0, loud[0] - 14) * 120:(loud[at] + min(24, int(gaps[at] * 0.45))) * 120]


def main():
    a = argparse.ArgumentParser()
    a.add_argument('--kokoro', required=True)
    a.add_argument('--records', required=True, help='теки cmn-balm-congcong, cmn-caen-tan, commons')
    a = a.parse_args()
    chosen = json.loads((Path(__file__).parent / 'whole_words.json').read_text(encoding='utf8'))
    jobs = [j for j in plan() if j[4] == 'word' and j[1] in chosen]
    vocab = {j[1] for j in plan() if j[4] == 'word'}
    tts = Kokoro(a.kokoro)
    for name, zh, py, *_ in jobs:
        source, *which = chosen[zh]
        if source == 'kokoro':
            tail, tail_py, speed = CARRIERS[which[0]]
            audio, rate = tts.say(tts.text(zh + tail, f'{py} {tail_py}', vocab), WOMAN, speed)
            save(name, before_pause(audio), rate)
        elif source == 'qwen':
            save(name, *load(Path(a.records) / source / f'{zh}_{which[0]}_{which[1]}.wav'))
        else:
            save(name, *load(Path(a.records) / source / which[0]))


if __name__ == '__main__':
    main()
