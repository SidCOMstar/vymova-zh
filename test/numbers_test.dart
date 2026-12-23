import 'package:flutter_test/flutter_test.dart';
import 'package:vymova_zh/src/numbers_zh.dart';
import 'package:vymova_zh/src/pinyin.dart';

void main() {
  String zh(int n) => numberPartsZh(n).map((p) => p.zh).join();
  String pinyin(int n) => numberPartsZh(n).map((p) => p.pinyin).join(' ');

  test('numbers are put together the Chinese way', () {
    const expected = {
      0: '零',
      7: '七',
      10: '十',
      12: '十二',
      20: '二十',
      99: '九十九',
      100: '一百',
      105: '一百零五',
      110: '一百一十',
      115: '一百一十五',
      200: '二百',
      348: '三百四十八',
      1000: '一千',
      1005: '一千零五',
      1015: '一千零一十五',
      1050: '一千零五十',
      1500: '一千五百',
      2348: '两千三百四十八',
      10000: '一万',
      10005: '一万零五',
      10500: '一万零五百',
      11000: '一万一千',
      20000: '两万',
      35000: '三万五千',
      100000: '十万',
      120000: '十二万',
      1000000: '一百万',
      1050000: '一百零五万',
      99999999: '九千九百九十九万九千九百九十九',
    };
    for (final MapEntry(:key, :value) in expected.entries) {
      expect(zh(key), value, reason: '$key');
    }
    expect(pinyin(11100), 'yí wàn yì qiān yì bǎi');
  });

  test('parts add up and every hanzi has a syllable', () {
    for (var n = 0; n <= maxNumberZh; n = n < 3000 ? n + 1 : n * 3 + 7) {
      expect(numberPartsZh(n).fold(0, (s, p) => s + p.value), n);
      expect(syllables(pinyin(n)).length, hanziOf(zh(n)).length);
    }
  });
}
