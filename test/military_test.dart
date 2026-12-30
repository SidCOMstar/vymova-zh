import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vymova_zh/src/cards.dart';
import 'package:vymova_zh/src/goal.dart';
import 'package:vymova_zh/src/home.dart';
import 'package:vymova_zh/src/lesson.dart';
import 'package:vymova_zh/src/literal_text.dart';
import 'package:vymova_zh/src/menu_screens.dart';
import 'package:vymova_zh/src/military.dart';
import 'package:vymova_zh/src/military_screen.dart';
import 'package:vymova_zh/src/progress.dart';
import 'package:vymova_zh/src/select_screen.dart';

import 'fake_audio.dart';

Future<Progress> _progress([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues({
    'voice_asked': true,
    'guide_done': ['asked', 'today', 'menu', 'lesson', 'settings'],
    ...values,
  });
  return Progress.load();
}

Future<void> _show(WidgetTester t, Widget w) async {
  await t.pumpWidget(MaterialApp(home: w));
  await t.pump(const Duration(milliseconds: 50));
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 3));
}

void main() {
  test('the course does not touch the main plan', () async {
    final p = await _progress();
    expect(planGroups(p).any((g) => g.level == 'mil'), isFalse);
    expect(currentLevel(p).id, '1');
  });

  testWidgets('a due military word is repeated in a lesson, not on cards', (
    t,
  ) async {
    final w = militaryGroups.first.words.firstWhere(
      (w) => w.id.startsWith('x_'),
    );
    final p = await _progress({
      'step_${w.id}': 1,
      'due_${w.id}': DateTime(2020).millisecondsSinceEpoch,
    });
    // Прострочене давно слово забуте; беремо сьогоднішній день.
    expect(p.isDue(w.id), isFalse);
    final now = DateTime.now();
    final q = await _progress({
      'step_${w.id}': 1,
      'due_${w.id}': DateTime(
        now.year,
        now.month,
        now.day,
      ).millisecondsSinceEpoch,
    });
    expect(q.isDue(w.id), isTrue);
    expect(dueCards(q), isEmpty);
    await _show(t, HomeScreen(audio: FakeAudio(), progress: q));
    expect(find.text('1 слово, ієрогліфи без піньїню'), findsOneWidget);
    await _close(t);
  });

  testWidgets('groups can be picked in the word menu', (t) async {
    final p = await _progress();
    await _show(t, SelectScreen(audio: FakeAudio(), progress: p));
    await t.enterText(find.byType(TextField), 'радіообмін');
    await t.pump();
    await t.tap(find.text('Радіообмін'));
    await t.pump();
    expect(p.selectedGroups, {'mil_radio'});
    await _show(t, const SizedBox());
    await _show(t, HomeScreen(audio: FakeAudio(), progress: p));
    expect(find.text('Нові слова: радіообмін'), findsOneWidget);
    await _close(t);
  });

  testWidgets('the course screen starts the next group', (t) async {
    final p = await _progress();
    await _show(t, MilitaryScreen(audio: FakeAudio(), progress: p));
    await t.tap(find.text('Далі: ${militaryGroups.first.title}'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(LessonScreen), findsOneWidget);
    await _close(t);
  });

  testWidgets('daily goal: ready choice and own number', (t) async {
    final p = await _progress();
    expect(p.dailyMinutes, recommendedMinutes);
    await _show(t, HomeScreen(audio: FakeAudio(), progress: p));
    await t.tap(find.text('Сьогодні 0 з 15 хв'));
    await t.pumpAndSettle();
    await t.tap(find.text('30 хв'));
    await t.pumpAndSettle();
    expect(find.text('Сьогодні 0 з 30 хв'), findsOneWidget);
    await t.tap(find.text('Сьогодні 0 з 30 хв'));
    await t.pumpAndSettle();
    await t.tap(find.text('Свій час'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '2');
    await t.pump();
    expect(find.text('Від 5 до 240'), findsOneWidget);
    await t.enterText(find.byType(TextField), '25');
    await t.pump();
    await t.tap(find.text('Зберегти'));
    await t.pumpAndSettle();
    expect(p.dailyMinutes, 25);
    expect(p.exportData()['daily_minutes'], 25);
    expect(Progress.validValue('daily_minutes', 1000), isNull);
    await _close(t);
  });

  testWidgets('literal translation opens on tap after HSK 2', (t) async {
    expect(literalAlwaysShown('2'), isTrue);
    expect(literalAlwaysShown('3'), isFalse);
    await _show(
      t,
      const Scaffold(body: LiteralText('я є студент', shown: false)),
    );
    expect(find.textContaining('дослівно: '), findsNothing);
    await t.tap(find.text('Показати дослівно'));
    await t.pump();
    expect(find.text('дослівно: я є студент'), findsOneWidget);
  });
}
