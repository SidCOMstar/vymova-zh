import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vymova_zh/src/edition.dart';
import 'package:vymova_zh/src/guide.dart';
import 'package:vymova_zh/src/home.dart';
import 'package:vymova_zh/src/lesson.dart';
import 'package:vymova_zh/src/menu_screens.dart';
import 'package:vymova_zh/src/progress.dart';
import 'package:vymova_zh/src/words.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_audio.dart';

Future<Progress> _open(
  WidgetTester tester,
  Map<String, Object> saved,
  Widget Function(FakeAudio, Progress) screen,
) async {
  SharedPreferences.setMockInitialValues(saved);
  final p = await Progress.load();
  await tester.pumpWidget(MaterialApp(home: screen(FakeAudio(), p)));
  await _settle(tester);
  return p;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await _settle(tester);
}

/// Проходить розділ до кінця. Повертає заголовки підказок.
Future<int> _walk(WidgetTester tester) async {
  var steps = 1;
  while (find.text('Далі').evaluate().isNotEmpty) {
    await _tap(tester, 'Далі');
    expect(tester.takeException(), isNull);
    steps++;
  }
  await _tap(tester, 'Зрозуміло');
  return steps;
}

/// Тест голосу вже пропонували: сам він не відкривається.
const _tested = {'voice_asked': true};

Widget _home(FakeAudio a, Progress p) => HomeScreen(audio: a, progress: p);
Widget _lesson(FakeAudio a, Progress p) => LessonScreen(
  title: 'Урок',
  words: groups.first.words,
  audio: a,
  progress: p,
);

/// Рамки, які зараз на екрані.
List<Rect> _frames() => [
  for (final e in find.byType(CustomPaint).evaluate())
    if ((e.widget as CustomPaint).painter case final painter?
        when painter.runtimeType.toString() == '_Spotlight')
      (painter as dynamic).hole as Rect,
];

void main() {
  const hello = 'Вітаю у $appName!';

  for (final size in const [Size(360, 640), Size(411, 891), Size(740, 360)]) {
    testWidgets('first launch: every card and button fits at $size', (
      tester,
    ) async {
      // Лежачи головний екран і без підказок завеликий: там лише картка.
      final wide = size.width > size.height;
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      if (wide) {
        await _open(
          tester,
          {},
          (a, p) => SettingsScreen(audio: a, progress: p),
        );
        expect(await _walk(tester), 8);
        return;
      }
      final p = await _open(tester, _tested, _home);
      expect(find.text(hello), findsOneWidget);
      expect(await _walk(tester), 10);
      expect(p.guideDone, {'asked', 'today'});

      await tester.tap(find.byIcon(Icons.menu));
      await _settle(tester);
      expect(await _walk(tester), 10);
      expect(p.guideDone, contains('menu'));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('a section or everything can be skipped', (tester) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var p = await _open(tester, _tested, _home);
    await _tap(tester, 'Пропустити розділ');
    expect(p.guideDone, {'asked', 'today'});
    expect(find.text('Почати перше заняття'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    p = await _open(tester, _tested, _home);
    await _tap(tester, 'Пропустити все');
    expect(p.guideDone, {'asked', 'today', 'menu', 'lesson', 'settings'});
    await tester.tap(find.byIcon(Icons.menu));
    await _settle(tester);
    expect(find.text('Пропустити все'), findsNothing);
    // Підказки можна ввімкнути знову.
    await _tap(tester, 'Як вчитися');
    await _tap(tester, 'Показати підказки знову');
    expect(find.text(hello), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('who has studied before is asked first', (tester) async {
    const saved = {..._tested, 'step_nihao': 2, 'due_nihao': 5};
    final p = await _open(tester, saved, _home);
    expect(find.text('Показати, що де?'), findsOneWidget);
    await _tap(tester, 'Ні, я вже знаю');
    expect(find.text(hello), findsNothing);
    expect(p.guideDone.length, GuideSection.values.length + 1);

    await tester.pumpWidget(const SizedBox());
    await _open(tester, saved, _home);
    await _tap(tester, 'Показати');
    expect(find.text(hello), findsOneWidget);
  });

  testWidgets('first lesson waits for the guide', (tester) async {
    late FakeAudio audio;
    final p = await _open(tester, {}, (a, p) => _lesson(audio = a, p));
    await tester.pump(const Duration(seconds: 3));
    expect(audio.spoken, isEmpty);
    expect(await _walk(tester), 5);
    expect(p.guideDone, {'lesson'});
    await _settle(tester);
    expect(audio.spoken, isNotEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  // Екран ще виїжджає збоку, коли починаються підказки: рамка має стати
  // там, де кнопка зупиниться.
  for (final (name, screen) in <(String, Widget Function(FakeAudio, Progress))>[
    ('lesson', _lesson),
    ('settings', (a, p) => SettingsScreen(audio: a, progress: p)),
  ]) {
    testWidgets('the frame is around its target after sliding in: $name', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(411, 891);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final p = await Progress.load();
      final audio = FakeAudio();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: (_) => screen(audio, p))),
              child: const Text('Відкрити'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Відкрити'));
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final frames = _frames();
      expect(frames, hasLength(1));
      // Обидві перші підказки підсвічують рядок на всю ширину екрана.
      expect(frames.single.center.dx, closeTo(411 / 2, 1));
      expect(frames.single.width, lessThanOrEqualTo(411 + 12));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  }

  testWidgets('voice test opens after the guide', (tester) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _open(tester, {}, _home);
    expect(find.text('Познайомимося з твоїм голосом'), findsNothing);
    await _tap(tester, 'Пропустити розділ');
    expect(find.text('Познайомимося з твоїм голосом'), findsOneWidget);
    await _tap(tester, 'Пізніше');
    expect(find.text(hello), findsNothing);
    expect(find.text('Почати перше заняття'), findsOneWidget);
  });

  // Рамка кожної підказки обводить саме той рядок, про який мова.
  testWidgets('menu and settings frames match their rows', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> check() async {
      while (true) {
        final title = tester
            .widgetList<Text>(
              find.descendant(
                of: find.byType(Card).last,
                matching: find.byType(Text),
              ),
            )
            .first
            .data!;
        final row = tester.getRect(
          find
              .descendant(of: find.byType(ListTile), matching: find.text(title))
              .first,
        );
        final hole = _frames().single;
        expect(hole.contains(row.center), isTrue, reason: '$title $hole $row');
        expect(hole.top, greaterThanOrEqualTo(-6), reason: title);
        expect(hole.bottom, lessThanOrEqualTo(646), reason: title);
        if (find.text('Далі').evaluate().isEmpty) break;
        await _tap(tester, 'Далі');
      }
      await _tap(tester, 'Зрозуміло');
    }

    await _open(tester, {}, (a, p) => SettingsScreen(audio: a, progress: p));
    await check();
    await tester.pumpWidget(const SizedBox());
    await _open(tester, {
      ..._tested,
      'guide_done': ['asked', 'today'],
    }, _home);
    await tester.tap(find.byIcon(Icons.menu));
    await _settle(tester);
    await _settle(tester);
    await check();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
