/// Розділ «Піньїнь і тони»: спершу чотири тони, потім звуки, яких немає
/// в українській. Склади озвучені записами носія:
/// assets/audio/`y_<склад з цифрою тону>.ogg`.
library;

import 'pinyin.dart';

class LetterWord {
  const LetterWord(this.pinyin, this.about);

  /// Один склад із позначкою тону.
  final String pinyin;
  final String about;

  String get asset => 'assets/audio/y_${syllableKey(pinyin)}.ogg';
}

/// «lǜ» → «lv4»: ім'я файлу лише латинкою.
String syllableKey(String s) =>
    '${plainSyllable(s).replaceAll('ü', 'v')}${toneOf(s)}';

class LetterSound {
  const LetterSound(this.name, this.rule, this.words);

  final String name;
  final String rule;
  final List<LetterWord> words;
}

class Letter {
  const Letter(this.char, this.name, this.sounds);

  /// Короткий підпис на плитці, він же ключ прогресу.
  final String char;
  final String name;
  final List<LetterSound> sounds;
}

const letters = <Letter>[
  Letter('ā á ǎ à', 'Чотири тони', [
    LetterSound(
      '1-й тон: ā',
      'Високо і рівно, як довга нота «ля-а-а». '
          'Голос не рухається.',
      [
        LetterWord('mā', 'мама'),
        LetterWord('tā', 'він, вона'),
        LetterWord('sān', 'три'),
        LetterWord('bā', 'вісім'),
      ],
    ),
    LetterSound('2-й тон: á', 'Знизу вгору, як здивоване «Га?».', [
      LetterWord('má', 'коноплі'),
      LetterWord('shí', 'десять'),
      LetterWord('rén', 'людина'),
      LetterWord('chá', 'чай'),
    ]),
    LetterSound(
      '3-й тон: ǎ',
      'Низько: голос падає на дно і трохи '
          'піднімається. У мовленні найчастіше просто низький.',
      [
        LetterWord('mǎ', 'кінь'),
        LetterWord('wǒ', 'я'),
        LetterWord('nǐ', 'ти'),
        LetterWord('shuǐ', 'вода'),
      ],
    ),
    LetterSound('4-й тон: à', 'Різко згори вниз, як наказ «Стій!».', [
      LetterWord('mà', 'сварити'),
      LetterWord('shì', 'є, бути'),
      LetterWord('èr', 'два'),
      LetterWord('qù', 'йти'),
    ]),
  ]),
  Letter('b p', 'Без видиху і з видихом', [
    LetterSound(
      'b — без видиху',
      'Глухе «п» без видиху. Не дзвінке '
          'українське «б»: горло не гуде.',
      [
        LetterWord('bā', 'вісім'),
        LetterWord('bù', 'не'),
        LetterWord('bái', 'білий'),
      ],
    ),
    LetterSound(
      'p — з видихом',
      '«П» із сильним видихом. Піднеси аркуш до '
          'губ: він має здригнутися.',
      [
        LetterWord('pà', 'боятися'),
        LetterWord('píng', 'рівний'),
        LetterWord('péng', 'перший склад у «друг»'),
      ],
    ),
  ]),
  Letter('d t', 'd і t', [
    LetterSound('d — без видиху', 'Як тихе «т» без видиху.', [
      LetterWord('dà', 'великий'),
      LetterWord('diǎn', 'година'),
      LetterWord('duì', 'правильно'),
    ]),
    LetterSound('t — з видихом', '«Т» із сильним видихом.', [
      LetterWord('tā', 'він, вона'),
      LetterWord('tiān', 'день, небо'),
      LetterWord('tīng', 'слухати'),
    ]),
  ]),
  Letter('g k h', 'g, k і h', [
    LetterSound('g — без видиху', 'Як «к» без видиху.', [
      LetterWord('gē', 'старший брат'),
      LetterWord('gāo', 'високий'),
      LetterWord('guó', 'країна'),
    ]),
    LetterSound('k — з видихом', '«К» із сильним видихом.', [
      LetterWord('kè', 'гість'),
      LetterWord('kàn', 'дивитися'),
      LetterWord('kǒu', 'рот'),
    ]),
    LetterSound('h', 'Глибоке «х». Ніколи не «г».', [
      LetterWord('hē', 'пити'),
      LetterWord('hǎo', 'добре'),
      LetterWord('huí', 'повертатися'),
    ]),
  ]),
  Letter('j q x', 'М\'які: j, q, x', [
    LetterSound(
      'j — без видиху',
      'М\'яке, майже «дзь». Губи усміхнені, '
          'кінчик язика біля нижніх зубів.',
      [
        LetterWord('jiā', 'дім'),
        LetterWord('jiǔ', 'дев\'ять'),
        LetterWord('jiàn', 'бачити'),
      ],
    ),
    LetterSound('q — з видихом', 'М\'яке «ч» із видихом, язик там само.', [
      LetterWord('qī', 'сім'),
      LetterWord('qǐng', 'прошу'),
      LetterWord('qù', 'йти'),
    ]),
    LetterSound('x', 'Між «сь» і «шь».', [
      LetterWord('xiǎng', 'хотіти'),
      LetterWord('xiè', 'дякувати'),
      LetterWord('xué', 'вчитися'),
    ]),
  ]),
  Letter('zh ch', 'Тверді: zh, ch, sh, r', [
    LetterSound(
      'zh — без видиху',
      'Кінчик язика загнутий до піднебіння: '
          'як тверде «дж», але глухе.',
      [
        LetterWord('zhōng', 'середина'),
        LetterWord('zhè', 'це'),
        LetterWord('zhù', 'жити десь'),
      ],
    ),
    LetterSound(
      'ch — з видихом',
      'Те саме положення, тверде «ч» із '
          'видихом.',
      [
        LetterWord('chī', 'їсти'),
        LetterWord('chá', 'чай'),
        LetterWord('chū', 'виходити'),
      ],
    ),
    LetterSound(
      'sh і r',
      'sh — тверде «ш». r — той самий язик, але з '
          'голосом: слабке «ж», не «р».',
      [
        LetterWord('shū', 'книжка'),
        LetterWord('shuǐ', 'вода'),
        LetterWord('rén', 'людина'),
        LetterWord('rì', 'день, сонце'),
      ],
    ),
  ]),
  Letter('z c s', 'Свистячі: z, c, s', [
    LetterSound('z — без видиху', 'Як «ц» без видиху, трохи схоже на «дз».', [
      LetterWord('zài', 'бути десь'),
      LetterWord('zì', 'ієрогліф'),
      LetterWord('zuò', 'робити'),
    ]),
    LetterSound('c — з видихом', '«Ц» із сильним видихом. Ніколи не «к».', [
      LetterWord('cài', 'страва'),
      LetterWord('cóng', 'від, з'),
      LetterWord('cì', 'раз'),
    ]),
    LetterSound(
      's',
      'Звичайне «с». Після z, c, s буква i — це не «і», а '
          'продовжений приголосний, схожий на «и».',
      [
        LetterWord('sì', 'чотири'),
        LetterWord('sān', 'три'),
        LetterWord('suì', 'рік віку'),
      ],
    ),
  ]),
  Letter('ü n ng', 'ü та -n / -ng', [
    LetterSound(
      'ü',
      'Губи як для «у», а язик як для «і». Після j, q, x, y '
          'пишуть просто u: qù, xué.',
      [
        LetterWord('nǚ', 'жінка'),
        LetterWord('lǜ', 'зелений'),
        LetterWord('qù', 'йти'),
        LetterWord('yuè', 'місяць'),
      ],
    ),
    LetterSound('-n', 'Кінчик язика торкається зубів, як в українському «н».', [
      LetterWord('sān', 'три'),
      LetterWord('fàn', 'їжа, рис'),
      LetterWord('jīn', 'сьогоднішній'),
    ]),
    LetterSound(
      '-ng',
      'Язик відходить назад, звук іде в ніс. «Ґ» у кінці '
          'не чути.',
      [
        LetterWord('fāng', 'квадрат'),
        LetterWord('míng', 'ясний'),
        LetterWord('péng', 'перший склад у «друг»'),
      ],
    ),
  ]),
];
