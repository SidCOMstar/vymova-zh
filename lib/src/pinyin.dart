/// Піньїнь: склади, тони й зміна тонів у потоці мовлення.
///
/// У даних кожен ієрогліф має рівно один склад, склади через пробіл:
/// 你好 → «nǐ hǎo». Два треті тони поруч пишемо за словником (nǐ hǎo),
/// а як вони звучать насправді (ní hǎo), рахує [spokenTones].
library;

const _marks = <String, (String, int)>{
  'ā': ('a', 1), 'á': ('a', 2), 'ǎ': ('a', 3), 'à': ('a', 4), //
  'ē': ('e', 1), 'é': ('e', 2), 'ě': ('e', 3), 'è': ('e', 4),
  'ī': ('i', 1), 'í': ('i', 2), 'ǐ': ('i', 3), 'ì': ('i', 4),
  'ō': ('o', 1), 'ó': ('o', 2), 'ǒ': ('o', 3), 'ò': ('o', 4),
  'ū': ('u', 1), 'ú': ('u', 2), 'ǔ': ('u', 3), 'ù': ('u', 4),
  'ǖ': ('ü', 1), 'ǘ': ('ü', 2), 'ǚ': ('ü', 3), 'ǜ': ('ü', 4),
};

/// Склади рядка піньїню.
List<String> syllables(String pinyin) =>
    pinyin.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();

/// Тон складу за позначкою: 1–4, без позначки 5 (легкий).
int toneOf(String syllable) {
  for (final ch in syllable.split('')) {
    final m = _marks[ch];
    if (m != null) return m.$2;
  }
  return 5;
}

/// «hǎo» → «hao».
String plainSyllable(String syllable) =>
    syllable.toLowerCase().split('').map((c) => _marks[c]?.$1 ?? c).join();

/// Той самий склад з іншим тоном: («nǐ», 2) → «ní».
String withTone(String syllable, int tone) {
  final plain = plainSyllable(syllable);
  if (tone < 1 || tone > 4) return plain;
  // Позначка стоїть над a чи e, в «ou» над o, інакше над останньою голосною.
  var at = plain.indexOf(RegExp('[ae]'));
  if (at < 0) at = plain.indexOf('ou');
  if (at < 0) at = plain.lastIndexOf(RegExp('[iouü]'));
  if (at < 0) return plain;
  final mark = _marks.entries
      .firstWhere((e) => e.value == (plain[at], tone))
      .key;
  return plain.replaceRange(at, at + 1, mark);
}

bool isHanzi(String ch) {
  final c = ch.runes.first;
  return (c >= 0x4E00 && c <= 0x9FFF) || c == 0x3007;
}

/// Лише ієрогліфи рядка.
List<String> hanziOf(String text) => [
  for (final r in text.runes)
    if (isHanzi(String.fromCharCode(r))) String.fromCharCode(r),
];

/// Без 儿-закінчень: у 哪儿 (nǎ r) це не окремий склад, а «р» наприкінці
/// попереднього, тож для перевірки вимови його прибираємо.
(String, String) withoutErhua(String zh, String pinyin) {
  final chars = hanziOf(zh);
  final syl = syllables(pinyin);
  if (chars.length != syl.length || !syl.contains('r')) return (zh, pinyin);
  final keep = [
    for (var i = 0; i < syl.length; i++)
      if (syl[i] != 'r') i,
  ];
  return (keep.map((i) => chars[i]).join(), keep.map((i) => syl[i]).join(' '));
}

/// Тони так, як вони звучать разом: 3 + 3 → 2 + 3, 不 перед 4-м тоном → 2,
/// 一 перед 4-м → 2, перед 1–3 → 4. Рахуємо в межах одного слова чи
/// короткої фрази.
List<int> spokenTones(String zh, String pinyin) {
  final chars = hanziOf(zh);
  final tones = syllables(pinyin).map(toneOf).toList();
  if (chars.length != tones.length) return tones;
  final out = [...tones];
  for (var i = 0; i + 1 < tones.length; i++) {
    final next = tones[i + 1];
    if (chars[i] == '不' && next == 4) out[i] = 2;
    if (chars[i] == '一' && tones[i] == 1 && next <= 4) {
      // 第一, 十一 та перелік цифр 一二三 тон не змінюють.
      final counting =
          _digits.contains(chars[i + 1]) ||
          (i > 0 && '第十'.contains(chars[i - 1]));
      if (!counting) out[i] = next == 4 ? 2 : 4;
    }
    if (tones[i] == 3 && next == 3) out[i] = 2;
  }
  return out;
}

const _digits = '一二三四五六七八九十';

/// Одне слово разом, як у словнику: «nǐ hǎo» → «nǐhǎo», «nǚ ér» → «nǚ'ér».
String joinedPinyin(String pinyin) {
  final b = StringBuffer();
  for (final s in syllables(pinyin)) {
    if (b.isNotEmpty && 'aoe'.contains(plainSyllable(s)[0])) b.write("'");
    b.write(s);
  }
  return b.toString();
}

/// Назва тону словами.
String toneName(int tone) => switch (tone) {
  1 => '1-й (рівний високий)',
  2 => '2-й (угору)',
  3 => '3-й (низький)',
  4 => '4-й (різко вниз)',
  _ => 'легкий (короткий)',
};
