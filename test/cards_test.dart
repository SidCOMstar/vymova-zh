import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vymova_zh/src/cards.dart';
import 'package:vymova_zh/src/extra_words.dart';
import 'package:vymova_zh/src/progress.dart';
import 'package:vymova_zh/src/words.dart';

import 'fake_audio.dart';

final _words = extraGroups[1].words;

int _ago(int days) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day - days).millisecondsSinceEpoch;
}

Future<FakeAudio> _open(WidgetTester t, Progress p, List<Word> words) async {
  final audio = FakeAudio();
  await t.pumpWidget(
    MaterialApp(
      home: CardPracticeScreen(
        words: words,
        audio: audio,
        progress: p,
        random: Random(1),
      ),
    ),
  );
  await t.pump(const Duration(milliseconds: 50));
  return audio;
}

/// Натискає правильну або хибну відповідь.
Future<void> _answer(WidgetTester t, String right, {bool good = true}) async {
  final options = t.widgetList<Text>(
    find.descendant(
      of: find.byType(OutlinedButton),
      matching: find.byType(Text),
    ),
  );
  expect(options, hasLength(4));
  final text = options
      .map((o) => o.data!)
      .firstWhere((d) => (d == right) == good);
  await t.tap(find.widgetWithText(OutlinedButton, text));
  await t.pump(const Duration(milliseconds: 50));
}

Future<void> _next(WidgetTester t) async {
  await t.tap(find.text('Далі'));
  await t.pump(const Duration(milliseconds: 50));
}

/// Закриває екран і чекає, поки підробний звук замовкне.
Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(milliseconds: 50));
}

void main() {
  test('options have one right answer', () {
    final random = Random(3);
    for (final g in extraGroups) {
      for (final w in g.words) {
        final options = cardOptions(w, random);
        expect(options, hasLength(4), reason: w.zh);
        expect(options.where((o) => o == w), hasLength(1));
        expect({for (final o in options) o.uk}, hasLength(4), reason: w.zh);
        expect({for (final o in options) o.zh}, hasLength(4), reason: w.zh);
      }
    }
  });

  test('synonyms and homophones are not offered', () {
    Word w(String zh, String py, String uk) =>
        Word('x', zh, py, uk, '', '', '');
    final car = w('车', 'chē', 'машина, авто');
    expect(canConfuse(car, w('汽车', 'qì chē', 'авто, автомобіль')), isFalse);
    expect(canConfuse(car, w('砗', 'chē', 'мушля')), isFalse);
    expect(canConfuse(car, w('树', 'shù', 'дерево')), isTrue);
  });

  test('order is stable and complete', () {
    for (final g in extraGroups) {
      expect(cardOrder(g), cardOrder(g));
      expect(cardOrder(g).toSet(), g.words.toSet());
    }
  });

  testWidgets('a new word is shown, asked and scheduled', (t) async {
    SharedPreferences.setMockInitialValues({});
    final p = await Progress.load();
    final w = _words.first;
    final audio = await _open(t, p, [w]);
    expect(find.text('Нове слово'), findsOneWidget);
    expect(audio.spoken, [w.zh]);
    await _next(t);
    expect(find.text('Що це означає?'), findsOneWidget);
    await _answer(t, w.uk);
    expect(p.daysDone(w.id), 1);
    expect(p.isDue(w.id), isFalse);
    // Після правильної відповіді далі йде само.
    await t.pump(const Duration(seconds: 2));
    expect(find.text('Без помилок: 1 з 1'), findsOneWidget);
    await _close(t);
  });

  testWidgets('a missed card comes back and steps down', (t) async {
    final w = _words[1];
    SharedPreferences.setMockInitialValues({
      'step_${w.id}': 2,
      'due_${w.id}': _ago(0),
    });
    final p = await Progress.load();
    expect(dueCards(p), [w]);
    await _open(t, p, [w]);
    // Четвертий день: знову ієрогліфи й звук.
    expect(find.text('Що це означає?'), findsOneWidget);
    await _answer(t, w.uk, good: false);
    await t.pump(const Duration(seconds: 3));
    expect(p.isDue(w.id), isTrue);
    await _next(t);
    expect(find.text('Картка 2/2'), findsOneWidget);
    await _answer(t, w.uk);
    expect(p.daysDone(w.id), 2);
    expect(p.isDue(w.id), isFalse);
    expect(p.dueDate(w.id)!.difference(DateTime.now()).inHours, lessThan(25));
    await _next(t);
    expect(find.text('Без помилок: 0 з 1'), findsOneWidget);
    expect(find.text(w.uk), findsOneWidget);
    await _close(t);
  });

  testWidgets('listening hides the word, hanzi stays silent', (t) async {
    final a = _words[2], b = _words[3];
    SharedPreferences.setMockInitialValues({
      'step_${a.id}': 0,
      'due_${a.id}': _ago(0),
      'step_${b.id}': 1,
      'due_${b.id}': _ago(0),
    });
    final p = await Progress.load();
    final audio = await _open(t, p, [a, b]);
    expect(find.text('Що ти чуєш?'), findsOneWidget);
    expect(find.text(a.zh[0]), findsNothing);
    expect(audio.spoken, [a.zh]);
    await _answer(t, a.uk);
    await _next(t);
    expect(find.text('Як це китайською?'), findsOneWidget);
    expect(audio.spoken, [a.zh]);
    expect(find.byTooltip('Послухати'), findsNothing);
    await _answer(t, b.zh);
    expect(audio.spoken, [a.zh, b.zh]);
    expect(p.isLearned(b.id), isTrue);
    await _next(t);
    await _close(t);
  });

  testWidgets('overview starts ten new words', (t) async {
    SharedPreferences.setMockInitialValues({});
    final p = await Progress.load();
    await t.pumpWidget(
      MaterialApp(
        home: CardsScreen(audio: FakeAudio(), progress: p),
      ),
    );
    await t.tap(find.text('50'));
    await t.pumpAndSettle();
    expect(find.text('Нові слова: 50'), findsOneWidget);
    expect(p.exportData()['card_portion'], 50);
    expect(Progress.validValue('card_portion', 7), isNull);
    await t.tap(find.text('10'));
    await t.pumpAndSettle();
    await t.tap(find.text('Нові слова: 10'));
    await t.pumpAndSettle();
    expect(find.text('Картка 1/20'), findsOneWidget);
    await _close(t);
  });
}
