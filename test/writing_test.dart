import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vymova_zh/src/pinyin.dart';
import 'package:vymova_zh/src/progress.dart';
import 'package:vymova_zh/src/strokes.dart';
import 'package:vymova_zh/src/words.dart';
import 'package:vymova_zh/src/writing_pad.dart';
import 'package:vymova_zh/src/writing_screen.dart';

import 'fake_audio.dart';

void main() {
  final book = StrokeBook(
    File('assets/strokes/strokes.txt').readAsStringSync(),
  );
  final items = {for (final i in writingItems()) i.char: i};

  /// Веде пальцем уздовж [line], заданої на полотні ієрогліфа.
  Future<void> draw(WidgetTester t, List<Offset> line) async {
    final box = t.getRect(find.byType(WritingPad));
    Offset at(Offset p) => box.topLeft + p * (box.width / strokeBox);
    final finger = await t.startGesture(at(line.first));
    for (final p in resample(line, 12).skip(1)) {
      await finger.moveTo(at(p));
    }
    await finger.up();
    await t.pump();
  }

  Future<Progress> open(WidgetTester t, String chars) async {
    final p = await Progress.load();
    await t.pumpWidget(
      MaterialApp(
        home: WritingPracticeScreen(
          items: [for (final c in hanziOf(chars)) items[c]!],
          audio: FakeAudio(),
          progress: p,
          book: book,
        ),
      ),
    );
    return p;
  }

  /// Дає таймерам плеєра закінчитися.
  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('every hanzi of the words is listed once, with its syllable', () {
    final all = {
      for (final g in groups)
        for (final w in g.words) ...hanziOf(w.zh),
    };
    expect(items.keys.toSet(), all);
    expect(writingItems().length, all.length);
    for (final i in items.values) {
      expect(hanziOf(i.word.zh)[i.index], i.char);
      expect(i.syllable, isNotEmpty, reason: i.char);
    }
  });

  testWidgets('watch, trace, write from memory', (t) async {
    final p = await open(t, '人');
    await t.tap(find.textContaining('Обвести (2 риски)'));
    await t.pump();
    final s = book.of('人');
    await draw(t, s[1].median);
    expect(find.text('Ця риска буде пізніше'), findsOneWidget);
    await draw(t, s[0].median.reversed.toList());
    expect(find.text('Навпаки: веди з іншого кінця'), findsOneWidget);
    await draw(t, s[0].median);
    expect(find.text('Риска 2 з 2'), findsOneWidget);
    await draw(t, s[1].median);
    expect(p.isWritingStarted('人'), isFalse);
    await t.pump(const Duration(seconds: 1));
    expect(find.text("Тепер з пам'яті"), findsOneWidget);
    await draw(t, s[0].median);
    await draw(t, s[1].median);
    expect(find.text('Чудово!'), findsOneWidget);
    expect(p.isWritingStarted('人'), isTrue);
    expect(p.isWritingDue('人'), isFalse);
    // Писання не чіпає прогресу слів.
    expect(p.isStarted(items['人']!.word.id), isFalse);
    expect(find.text('Готово'), findsOneWidget);
    await close(t);
  });

  testWidgets('a badly written known hanzi comes back once', (t) async {
    SharedPreferences.setMockInitialValues({
      'step_hz_人': 1,
      'due_hz_人': DateTime.now()
          .subtract(const Duration(hours: 30))
          .millisecondsSinceEpoch,
    });
    final p = await open(t, '人');
    expect(find.text("Тепер з пам'яті"), findsOneWidget);
    final s = book.of('人');
    const wrong = [Offset(900, 60), Offset(980, 60)];
    await draw(t, wrong);
    await draw(t, wrong);
    await draw(t, s[0].median);
    await draw(t, s[1].median);
    expect(find.text('Ще повторимо цей знак наприкінці'), findsOneWidget);
    expect(p.isWritingDue('人'), isTrue);
    await t.tap(find.text('Далі'));
    await t.pump();
    expect(find.text('Обведи за зразком'), findsOneWidget);
    expect(find.text('Писати 2/2'), findsOneWidget);
    await close(t);
  });

  testWidgets('a tap is not a stroke', (t) async {
    await open(t, '人');
    await t.tap(find.textContaining('Обвести'));
    await t.pump();
    await t.tap(find.byType(WritingPad));
    await t.pump();
    expect(find.text('Обведи за зразком'), findsOneWidget);
    await close(t);
  });
}
