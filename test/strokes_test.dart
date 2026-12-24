import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:vymova_zh/src/strokes.dart';
import 'package:vymova_zh/src/words.dart';
import 'package:vymova_zh/src/extra_words.dart';
import 'package:vymova_zh/src/pinyin.dart';
import 'package:vymova_zh/src/writing_rules.dart';

/// Рука: лінія зсунута, трохи більша чи менша, повернута й тремтить.
List<Offset> hand(List<Offset> m, Random r, double k) {
  double n() => (r.nextDouble() + r.nextDouble() + r.nextDouble()) / 1.5 - 1;
  final p = resample(m, 20);
  final c = p.reduce((a, b) => a + b) / p.length.toDouble();
  final shift = Offset(n(), n()) * 60 * k;
  final scale = 1 + n() * 0.2 * k;
  final turn = n() * 0.18 * k;
  return [
    for (final q in p)
      () {
        final d = (q - c) * scale;
        return c +
            Offset(
              d.dx * cos(turn) - d.dy * sin(turn),
              d.dx * sin(turn) + d.dy * cos(turn),
            ) +
            shift +
            Offset(n(), n()) * 12 * k;
      }(),
  ];
}

void main() {
  final book = StrokeBook(
    File('assets/strokes/strokes.txt').readAsStringSync(),
  );

  test('every hanzi of the words and examples can be drawn', () {
    final need = {
      for (final g in groups)
        for (final w in g.words) ...hanziOf(w.zh + w.sentence),
      for (final g in extraGroups)
        for (final w in g.words) ...hanziOf(w.zh),
      for (final r in orderRules) ...hanziOf(r.examples),
      for (final s in basicStrokes) s.sample,
    };
    expect(need.where((c) => !book.has(c)), isEmpty);
    for (final c in need) {
      final strokes = book.of(c);
      expect(strokes, isNotEmpty);
      for (final s in strokes) {
        expect(s.median.length, greaterThan(1), reason: c);
        final b = s.outline.getBounds();
        expect(b.isEmpty, isFalse, reason: c);
        expect(b.left > -60 && b.right < 1090, isTrue, reason: '$c $b');
        expect(b.top > -60 && b.bottom < 1090, isTrue, reason: '$c $b');
      }
    }
    for (final s in basicStrokes) {
      expect(s.index, lessThan(book.of(s.sample).length));
    }
  });

  test('resample keeps the ends and spacing', () {
    final p = resample(const [
      Offset(0, 0),
      Offset(100, 0),
      Offset(100, 100),
    ], 5);
    expect(p.length, 5);
    expect(p[2], const Offset(100, 0));
    expect(p.last, const Offset(100, 100));
  });

  test('a careful hand passes, a wrong one does not', () {
    final r = Random(7);
    var total = 0, exact = 0, good = 0;
    var reversed = 0, reversedPassed = 0;
    var other = 0, otherPassed = 0;
    for (final c in book.characters) {
      final s = book.of(c);
      for (var i = 0; i < s.length; i++) {
        total++;
        if (checkStroke(s[i].median, s, i) == StrokeVerdict.good) exact++;
        if (checkStroke(hand(s[i].median, r, 1), s, i) == StrokeVerdict.good) {
          good++;
        }
        reversed++;
        if (checkStroke(s[i].median.reversed.toList(), s, i) ==
            StrokeVerdict.good) {
          reversedPassed++;
        }
        if (i + 1 < s.length) {
          other++;
          final j = i + 1 + r.nextInt(s.length - i - 1);
          if (checkStroke(hand(s[j].median, r, 0.6), s, i) ==
              StrokeVerdict.good) {
            otherPassed++;
          }
        }
      }
    }
    // ignore: avoid_print
    print(
      'рисок $total: точно $exact, рука $good, '
      'задом наперед $reversedPassed/$reversed, чужа $otherPassed/$other',
    );
    expect(exact, total);
    expect(good / total, greaterThan(0.97));
    expect(reversedPassed / reversed, lessThan(0.005));
    expect(otherPassed / other, lessThan(0.05));
  });
}
