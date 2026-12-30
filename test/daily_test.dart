import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vymova_zh/src/daily.dart';
import 'package:vymova_zh/src/grammar.dart';
import 'package:vymova_zh/src/hanzi_text.dart';
import 'package:vymova_zh/src/home.dart';
import 'package:vymova_zh/src/lesson.dart';
import 'package:vymova_zh/src/letters.dart';
import 'package:vymova_zh/src/progress.dart';
import 'package:vymova_zh/src/words.dart';

import 'fake_audio.dart';

Future<Progress> _fresh([Map<String, Object> saved = const {}]) async {
  SharedPreferences.setMockInitialValues({
    'check_pronunciation': false,
    'voice_asked': true,
    'guide_done': ['asked', 'today', 'menu', 'lesson', 'settings'],
    ...saved,
  });
  return Progress.load();
}

/// Минула ніч: усі повторення стали на [days] днів ближчими.
Future<void> _night(Progress p, [int days = 1]) async {
  final prefs = await SharedPreferences.getInstance();
  for (final k in prefs.getKeys().where((k) => k.startsWith('due_')).toList()) {
    final d = DateTime.fromMillisecondsSinceEpoch(prefs.getInt(k)!);
    await prefs.setInt(
      k,
      DateTime(d.year, d.month, d.day - days).millisecondsSinceEpoch,
    );
  }
  await prefs.remove('day_plan');
}

Future<void> _do(Progress p, DayStep s) async {
  switch (s.kind) {
    case StepKind.recall || StepKind.learn:
      for (final w in s.words) {
        await p.markLearned(w.id);
      }
    case StepKind.tone:
      if (s.letter case final l?) await p.markLetterDone(l.char);
    case StepKind.rule:
      await p.saveRuleBest(s.rule!.id, 100);
    case StepKind.talk:
      await p.markTalkDone(s.talk!.id);
    case StepKind.sentences:
      break;
  }
}

/// Проходить усе заняття, як старанна людина.
Future<DayPlan> _study(Progress p) async {
  final first = todayPlan(p);
  var plan = first;
  while (!plan.finished) {
    await _do(p, plan.steps[plan.done]);
    plan = await finishStep(p, plan);
  }
  return first;
}

List<StepKind> _kinds(DayPlan plan) => [for (final s in plan.steps) s.kind];
DayStep? _step(DayPlan plan, StepKind k) =>
    plan.steps.where((s) => s.kind == k).firstOrNull;

Future<void> _wait(WidgetTester tester, int ms) async {
  for (var i = 0; i < ms; i += 20) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// «Правильно». Захист від подвійного дотику рахує справжній час, тому
/// чекаємо його насправді.
Future<void> _accept(WidgetTester tester) async {
  await _wait(tester, 10000);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 420)),
  );
  await tester.tap(find.byIcon(Icons.check));
  await _wait(tester, 200);
}

void main() {
  test('the first days follow the approved programme', () async {
    final p = await _fresh();
    var plan = await _study(p);
    expect(plan.number, 1);
    expect(_kinds(plan), [StepKind.tone, StepKind.learn, StepKind.sentences]);
    expect(plan.steps.first.title, 'Чотири тони');
    expect(_step(plan, StepKind.learn)!.words, hasLength(4));

    await _night(p);
    plan = await _study(p);
    expect(plan.number, 2);
    expect(_kinds(plan), [
      StepKind.tone,
      StepKind.recall,
      StepKind.learn,
      StepKind.rule,
    ]);
    expect(plan.steps.first.title, 'Звуки b і p');
    expect(plan.steps[1].about, '4 слова, з перекладу');
    expect(plan.steps[2].words, hasLength(3));
    expect(plan.steps[3].rule!.id, 'forms');

    await _night(p);
    plan = await _study(p);
    expect(_kinds(plan), [
      StepKind.tone,
      StepKind.recall,
      StepKind.learn,
      StepKind.sentences,
    ]);
    expect(plan.steps[1].title, 'Прочитай і згадай');
    expect(plan.steps[1].about, '4 слова ієрогліфами, 3 з перекладу');
    expect(plan.steps[2].group!.id, 'people');
    expect(plan.steps[2].words, hasLength(7));
    expect(p.learnedCount(groups.first.words.map((w) => w.id)), 4);

    await _night(p);
    plan = await _study(p);
    expect(_step(plan, StepKind.rule)!.rule!.id, 'shi');
    expect(_step(plan, StepKind.learn)!.words, hasLength(4));

    await _night(p);
    plan = await _study(p);
    expect(_step(plan, StepKind.rule)!.rule!.id, 'bu');
    expect(_step(plan, StepKind.talk)!.talk!.id, 'd_meet');
  });

  test('two months: one rule a day, sounds end, days fit the time', () async {
    for (final minutes in [10, 15, 30]) {
      final p = await _fresh({'daily_minutes': minutes});
      final rulesSeen = <String>{};
      for (var day = 1; day <= 60; day++) {
        final plan = await _study(p);
        expect(plan.number, day);
        final kinds = _kinds(plan);
        expect(kinds.toSet().length, kinds.length, reason: 'day $day');
        // Порядок кроків завжди той самий.
        expect([...kinds]..sort((a, b) => a.index - b.index), kinds);
        final fresh = _step(plan, StepKind.learn)?.words ?? const [];
        expect(fresh.length, lessThanOrEqualTo(maxNewWords(minutes)));
        expect(fresh.where((w) => numbersByRule.contains(w.id)), isEmpty);
        if (_step(plan, StepKind.rule)?.rule case final r?) {
          expect(rulesSeen.add(r.id), isTrue);
          final g = groups.firstWhere((g) => g.id == r.group);
          expect(
            g.words.where((w) => !p.isStarted(w.id)),
            isEmpty,
            reason: 'day $day ${r.id}',
          );
        }
        expect(
          _step(plan, StepKind.tone)?.letter,
          day <= letters.length ? isNotNull : isNull,
        );
        expect(plan.minutes, lessThanOrEqualTo(minutes * 1.5));
        await _night(p);
      }
      expect(rulesSeen, containsAll(['forms', 'shi', 'bu', 'num', 'ge']));
      // Числа 11–99 прийшли з правилом і вивчені повторенням.
      expect(numbersByRule.every(p.isStarted), isTrue);
    }
  });

  test('many repetitions: a review day without new words', () async {
    final p = await _fresh();
    final many = [for (final g in groups.take(6)) ...g.words];
    for (final w in many) {
      await p.markLearned(w.id);
    }
    await _night(p);
    final plan = buildPlan(p);
    expect(plan.review, isTrue);
    expect(_step(plan, StepKind.learn), isNull);
    expect(_step(plan, StepKind.recall)!.words, hasLength(maxRecall(15)));
  });

  test('a chosen theme comes next, then the plan goes on', () async {
    final p = await _fresh();
    await p.setSelectedGroups({'family'});
    final plan = todayPlan(p);
    expect(_step(plan, StepKind.learn)!.group!.id, 'family');
    for (var i = 0; i < 2; i++) {
      await _study(p);
      await _night(p);
    }
    expect(p.selectedGroups, isEmpty);
    expect(_step(todayPlan(p), StepKind.learn)!.group!.id, 'hello');
  });

  test('a started lesson continues; more gives no second sound page', () async {
    final p = await _fresh();
    var plan = todayPlan(p);
    await _do(p, plan.steps.first);
    plan = await finishStep(p, plan);
    final again = todayPlan(p);
    expect(again.done, 1);
    expect(_kinds(again), _kinds(plan));
    // Інший час посеред заняття плану не змінює.
    await p.setDailyMinutes(30);
    expect(todayPlan(p).done, 1);
    await _study(p);
    expect(todayPlan(p).finished, isTrue);
    final more = buildPlan(p);
    expect(more.number, 1);
    expect(_step(more, StepKind.tone), isNull);
    expect(_step(more, StepKind.learn)!.words, hasLength(3));
  });

  test('a wrong tone opens the next lesson, a right one leaves', () async {
    final p = await _fresh();
    await p.noteTone('nihao', wrong: true, contour: [1, -2.5, 3]);
    expect(p.toneFix['nihao'], [1, -2.5, 3]);
    expect(buildPlan(p).steps.first.words.single.id, 'nihao');
    final saved = p.exportData()['tone_fix'];
    expect(Progress.validValue('tone_fix', saved), saved);
    expect(Progress.validValue('tone_fix', ['bad']), isNull);
    await p.noteTone('nihao', wrong: false);
    expect(p.toneFix, isEmpty);
    // Слово, якого не було в списку, його не створює.
    await p.noteTone('zaijian', wrong: false);
    expect(p.toneFix, isEmpty);
  });

  test('every rule group and dialogue can appear', () {
    final ids = {for (final g in groups) g.id};
    expect(rules.where((r) => !ids.contains(r.group)), isEmpty);
    final words = {for (final g in groups) ...g.words.map((w) => w.id)};
    expect(words.containsAll(numbersByRule), isTrue);
    expect(rules.any((r) => r.id == numbersRule), isTrue);
  });

  testWidgets('the whole first lesson, then the end', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Мікрофон у тесті несправжній, але runAsync доходить до плагіна.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.record/messages'),
      (_) async => null,
    );
    final p = await _fresh();
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(audio: FakeAudio(), progress: p),
      ),
    );
    await _wait(tester, 300);
    await tester.ensureVisible(find.text('Почати перше заняття'));
    await tester.tap(find.text('Почати перше заняття'));
    await _wait(tester, 600);
    expect(find.text('Той самий склад, чотири різні слова'), findsOneWidget);
    while (find.text('Чудово, є!').evaluate().isEmpty) {
      await tester.tap(find.textContaining(RegExp('^(Далі|Пройдено)')));
      await _wait(tester, 200);
    }
    expect(tester.takeException(), isNull);

    // Вийшли й повернулися: продовжуємо з того самого місця.
    await tester.tap(find.text('Продовжу пізніше'));
    await _wait(tester, 600);
    await tester.ensureVisible(find.text('Продовжити'));
    await tester.tap(find.text('Продовжити'));
    await _wait(tester, 600);
    expect(find.textContaining('Нові слова: привітання 1/4'), findsOneWidget);
    for (var i = 0; i < 12; i++) {
      await _accept(tester);
    }
    await tester.tap(find.text('Далі: речення'));
    await _wait(tester, 600);
    for (var i = 0; i < 4; i++) {
      expect(find.text('Скажи речення'), findsOneWidget);
      await _accept(tester);
    }
    expect(find.text('На сьогодні все!'), findsOneWidget);
    expect(find.text('Завтра'), findsOneWidget);
    expect(find.textContaining('написати ієрогліф'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Готово'));
    await _wait(tester, 600);
    expect(find.text('Хочу ще'), findsOneWidget);
    expect(p.dayCount, 1);
    await tester.pumpWidget(const SizedBox());
    await _wait(tester, 2000);
  });

  testWidgets('reading hides pinyin, meaning and colour until the answer', (
    tester,
  ) async {
    final p = await _fresh();
    final w = groups.first.words.first;
    await tester.pumpWidget(
      MaterialApp(
        home: LessonScreen(
          title: 'Прочитай',
          words: [w],
          audio: FakeAudio(),
          progress: p,
          mode: LessonMode.recall,
          reading: {w.id},
          onDone: (_) {},
        ),
      ),
    );
    await _wait(tester, 400);
    expect(find.text(w.uk), findsNothing);
    final text = tester.widget<HanziText>(find.byType(HanziText));
    expect((text.showPinyin, text.colours), (false, false));
    await tester.tap(find.byType(HanziText));
    await _wait(tester, 200);
    expect(find.text(w.uk), findsOneWidget);
    expect(find.byType(DayDots), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await _wait(tester, 2000);
  });
}
