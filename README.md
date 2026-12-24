# Vymova ZH

Застосунок для вивчення китайської (путунхуа) для українців. Працює без
інтернету, безкоштовний, без реклами. Код виріс із
[Vymova](https://github.com/SidCOMstar/Vymova-app), ліцензія GPL-3.0.

**Стан: прототип 0.21.** 3552 слова: HSK 1–4, увесь HSK 5 і службові слова HSK 6, вісім сторінок піньїню й тонів,
291 правило граматики з вправами, п'ять довгих статей про будову мови, 87 діалогів, живі голоси (70 діалогів і набори речень, які записали носії), вправа з писання 1534 ієрогліфів. Тексти й озвучку ще не
перевіряв носій мови.

## Як влаштовано

| Що | Де |
| --- | --- |
| Слова, речення й діалоги, граматика, піньїнь | `lib/src/words.dart`, `phrases.dart`, `grammar.dart`, `letters.dart` |
| Оцінка складів за розпізнаним текстом | `lib/src/pron_score.dart`, `char_pinyin.dart` |
| Тони за висотою голосу | `lib/src/tone.dart`, ваги `tone_model.dart` |
| Озвучка | `tools/audio/make_audio.py` |
| Писання ієрогліфів: дані й перевірка рисок, полотно, екрани | `lib/src/strokes.dart`, `writing_pad.dart`, `writing_screen.dart`; дані готує `tools/gen_strokes.py` |
| Діапазон голосу людини | `lib/src/voice_profile.dart`, `voice_test_screen.dart` |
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

- Тони у двоскладових словах перевірено на 142 незнайомих дикторах AISHELL-3.
  Коли відомий діапазон голосу (тест голосу перед навчанням), модель вгадує
  85% перших і 76% других складів, без нього 78% і 74%. Поріг такий, що
  носія даремно виправляємо у 2% складів; чужий тон при цьому помічаємо у
  43–51% випадків. Окремі склади: вгадано 87–96%, помічено 81–88%,
  даремно 1–4%. На записах учнів не перевірено.
- У реченнях і словах із трьох складів тони не перевіряються.
- Ліцензію збірки моделі розпізнавання треба з'ясувати до публікації.

## Матеріали

- Записи слів і складів: [Audio-CMN](https://github.com/hugolpz/audio-cmn/)
  (CC BY-SA 4.0, 2015), Chen Wang, Yue Tan, Nicolas Vion, Hugo Pierre Lopez.
  Обрізано тишу, вирівняно гучність.
- Речення: синтез [Kokoro v1.1-zh](https://huggingface.co/hexgrad/Kokoro-82M-v1.1-zh) (Apache-2.0).
- Живі діалоги: [Chinese Dialogues Podcast](https://coerll.utexas.edu/coerll/projects/chinese),
  Wen-Hua Teng, COERLL, University of Texas at Austin (CC BY). Поділено на репліки, додано піньїнь і
  український переклад; нарізка `tools/audio/cut_dialogues.py`.
- Живі речення й частина слів: [AISHELL-3](https://www.openslr.org/93/), Beijing Shell Shell Technology
  (Apache-2.0). Додано піньїнь і переклад; нарізка `tools/audio/cut_aishell.py`.
- Навчання тонів: Audio-CMN,
  [mp3-chinese-pinyin-sound](https://github.com/davinfifield/mp3-chinese-pinyin-sound) (public domain),
  [AISHELL-3](https://www.openslr.org/93/) (Apache-2.0).
- Розпізнавання: [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) (Apache-2.0).
- Риски ієрогліфів: [Make Me a Hanzi](https://github.com/skishore/makemeahanzi) через
  [hanzi-writer-data](https://github.com/chanind/hanzi-writer-data), з шрифтів Arphic
  (Arphic Public License, текст у `assets/strokes/ARPHICPL.TXT`). Відібрано знаки застосунку, змінено формат файлу.
- Читання ієрогліфів: [pypinyin](https://github.com/mozillazg/python-pinyin) (MIT).
