# Vymova ZH

Застосунок для вивчення китайської (путунхуа) для українців. Працює без
інтернету, безкоштовний, без реклами. Код виріс із
[Vymova](https://github.com/SidCOMstar/Vymova-app), ліцензія GPL-3.0.

**Стан: прототип 0.1.** 50 слів HSK 1, вісім сторінок піньїню й тонів,
десять правил граматики з вправами, три діалоги. Тексти й озвучку ще не
перевіряв носій мови.

## Як влаштовано

| Що | Де |
| --- | --- |
| Слова, речення й діалоги, граматика, піньїнь | `lib/src/words.dart`, `phrases.dart`, `grammar.dart`, `letters.dart` |
| Оцінка складів за розпізнаним текстом | `lib/src/pron_score.dart`, `char_pinyin.dart` |
| Тони за висотою голосу | `lib/src/tone.dart`, ваги `tone_model.dart` |
| Озвучка | `tools/audio/make_audio.py` |
| Навчання перевірки тонів | `tools/tones/train.py`, `refs.py` |

Додали слово: `make_audio.py`, потім `tools/tones/refs.py`, потім тести.

## Збірка

```
bash tools/get_asr_model.sh
flutter pub get
flutter test
flutter build apk --release --target-platform android-arm64
```

## Що ще не перевірено

- Тони у двоскладових словах на незнайомих голосах (100 дикторів AISHELL-3)
  модель вгадує у 70–73% випадків. Тому застосунок зауважує лише впевнені
  помилки: даремно у 1–2% випадків, але й помічає лише 10–15% чужих тонів.
  Окремі склади перевіряються надійніше: 87–97%.
- У реченнях і словах із трьох складів тони не перевіряються.
- Ліцензію збірки моделі розпізнавання треба з'ясувати до публікації.

## Матеріали

- Записи слів і складів: [Audio-CMN](https://github.com/hugolpz/audio-cmn/)
  (CC BY-SA 4.0, 2015), Chen Wang, Yue Tan, Nicolas Vion, Hugo Pierre Lopez.
  Обрізано тишу, вирівняно гучність.
- Речення: синтез [Kokoro v1.1-zh](https://huggingface.co/hexgrad/Kokoro-82M-v1.1-zh) (Apache-2.0).
- Навчання тонів: Audio-CMN,
  [mp3-chinese-pinyin-sound](https://github.com/davinfifield/mp3-chinese-pinyin-sound) (public domain),
  [AISHELL-3](https://www.openslr.org/93/) (Apache-2.0).
- Розпізнавання: [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) (Apache-2.0).
- Читання ієрогліфів: [pypinyin](https://github.com/mozillazg/python-pinyin) (MIT).
