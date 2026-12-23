/// Складання китайських чисел із частин: для статті «Числа» в граматиці.
library;

/// Частина числа: 二百 = 200. Нуль ([value] 0) позначає порожній розряд.
class NumberPart {
  const NumberPart(this.zh, this.pinyin, this.value);

  final String zh;
  final String pinyin;
  final int value;
}

const maxNumberZh = 99999999;

const _digits = '零一二三四五六七八九';
const _digitPinyin = [
  'líng', 'yī', 'èr', 'sān', 'sì', 'wǔ', 'liù', 'qī', 'bā', 'jiǔ', //
];
const _units = [(1000, '千', 'qiān'), (100, '百', 'bǎi'), (10, '十', 'shí')];
const _zero = NumberPart('零', 'líng', 0);

/// Частини числа до 9999. [start]: число з цього починається, тож 十 без 一.
List<NumberPart> _section(int n, {required bool start}) {
  final out = <NumberPart>[];
  var gap = false;
  void add(NumberPart p) {
    if (gap && out.isNotEmpty) out.add(_zero);
    gap = false;
    out.add(p);
  }

  var rest = n;
  for (final (unit, zh, pinyin) in _units) {
    final d = rest ~/ unit;
    rest %= unit;
    if (d == 0) {
      gap = true;
      continue;
    }
    final (digit, sound) = switch ((d, unit)) {
      (1, 10) when start && out.isEmpty => ('', ''),
      // 一 перед 百 і 千 звучить yì; 二 перед 千 замінюють на 两.
      (1, 100 || 1000) => ('一', 'yì '),
      (2, 1000) => ('两', 'liǎng '),
      _ => (_digits[d], '${_digitPinyin[d]} '),
    };
    add(NumberPart('$digit$zh', '$sound$pinyin', d * unit));
  }
  if (rest > 0) add(NumberPart(_digits[rest], _digitPinyin[rest], rest));
  return out;
}

/// Розкладає 0…[maxNumberZh] на частини, які читають зліва направо.
List<NumberPart> numberPartsZh(int n) {
  assert(n >= 0 && n <= maxNumberZh);
  if (n == 0) return const [_zero];
  final high = n ~/ 10000, low = n % 10000;
  final out = <NumberPart>[];
  if (high > 0) {
    final parts = _section(high, start: true);
    out.add(switch (high) {
      1 => const NumberPart('一万', 'yí wàn', 10000),
      2 => const NumberPart('两万', 'liǎng wàn', 20000),
      _ => NumberPart(
        '${parts.map((p) => p.zh).join()}万',
        '${parts.map((p) => p.pinyin).join(' ')} wàn',
        high * 10000,
      ),
    });
    if (low > 0 && low < 1000) out.add(_zero);
  }
  return [...out, ..._section(low, start: high == 0)];
}
