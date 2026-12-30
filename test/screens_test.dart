import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vymova_zh/src/articles.dart';
import 'package:vymova_zh/src/audio.dart';
import 'package:vymova_zh/src/cards.dart';
import 'package:vymova_zh/src/extra_words.dart';
import 'package:vymova_zh/src/grammar.dart';
import 'package:vymova_zh/src/grammar_screen.dart';
import 'package:vymova_zh/src/home.dart';
import 'package:vymova_zh/src/lesson.dart';
import 'package:vymova_zh/src/letters.dart';
import 'package:vymova_zh/src/letters_screen.dart';
import 'package:vymova_zh/src/level_test.dart';
import 'package:vymova_zh/src/menu_screens.dart';
import 'package:vymova_zh/src/military.dart';
import 'package:vymova_zh/src/military_screen.dart';
import 'package:vymova_zh/src/phrases.dart';
import 'package:vymova_zh/src/progress.dart';
import 'package:vymova_zh/src/pron_score.dart';
import 'package:vymova_zh/src/select_screen.dart';
import 'package:vymova_zh/src/strokes.dart';
import 'package:vymova_zh/src/talk_screen.dart';
import 'package:vymova_zh/src/voice_test_screen.dart';
import 'package:vymova_zh/src/writing_screen.dart';

import 'fake_audio.dart';

Future<Progress> _progress() async {
  SharedPreferences.setMockInitialValues({
    'check_pronunciation': false,
    'voice_asked': true,
    'guide_done': ['asked', 'today', 'menu', 'lesson', 'settings'],
  });
  return Progress.load();
}

void main() {
  for (final (size, scale) in const [
    (Size(360, 640), 1.0),
    (Size(360, 640), 1.3),
    (Size(411, 891), 1.0),
  ]) {
    testWidgets('screens fit at $size, text x$scale', (tester) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final p = await _progress();
      final audio = FakeAudio();
      var n = 0;
      Future<void> show(Widget w) async {
        await tester.pumpWidget(MaterialApp(home: w, key: ValueKey(n++)));
        await tester.pump(const Duration(milliseconds: 50));
        final e = tester.takeException();
        expect(e, isNull, reason: e is FlutterError ? e.toStringDeep() : '$w');
      }

      await show(HomeScreen(audio: AudioService(), progress: p));
      expect(find.text('Почати перше заняття'), findsOneWidget);
      expect(find.text('Граматика'), findsOneWidget);
      await show(TalkListScreen(audio: audio, progress: p));
      await show(LevelTestListScreen(audio: audio, progress: p));
      await show(SelectScreen(audio: audio, progress: p));
      await show(StatsScreen(progress: p));
      await show(SettingsScreen(progress: p, audio: AudioService()));
      await show(VoiceTestScreen(audio: audio, progress: p));
      await show(RulesScreen(progress: p));
      await show(DictionaryScreen(progress: p, audio: audio));
      expect(find.textContaining('nǐhǎo'), findsWidgets);
      await show(LettersScreen(audio: audio, progress: p));
      for (var i = 0; i < letters.length; i++) {
        await show(LetterScreen(index: i, audio: audio, progress: p));
      }
      await show(GrammarListScreen(audio: audio, progress: p));
      await show(MilitaryScreen(audio: audio, progress: p));
      for (final r in [...rules, ...articles, ...militaryRules]) {
        await show(RuleScreen(queue: [r], audio: audio, progress: p));
      }
      for (final g in allGroups) {
        for (final w in g.words) {
          await show(
            LessonScreen(title: g.title, words: [w], audio: audio, progress: p),
          );
        }
      }
      for (final t in [...allTalks, ...militaryTalks]) {
        await show(TalkScreen(talk: t, audio: audio, progress: p));
      }
      final book = StrokeBook(
        File('assets/strokes/strokes.txt').readAsStringSync(),
      );
      await show(WritingScreen(audio: audio, progress: p));
      await show(CardsScreen(audio: audio, progress: p));
      final byLength = [for (final g in extraGroups) ...g.words]
        ..sort((a, b) => (b.zh + b.uk).length.compareTo((a.zh + a.uk).length));
      for (final w in byLength.take(150)) {
        await show(CardPracticeScreen(words: [w], audio: audio, progress: p));
        await tester.tap(find.text('Далі'));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.byType(OutlinedButton).first);
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull, reason: w.zh);
      }
      await show(StrokeRulesScreen(book: book));
      for (final i in writingItems()) {
        await show(
          WritingPracticeScreen(
            items: [i],
            audio: audio,
            progress: p,
            book: book,
          ),
        );
      }
      await show(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  }

  testWidgets('wrong tone is explained and drawn', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HeardLine(
            checking: false,
            reference: List.filled(24, 0),
            result: const PronResult(heard: '老师', score: 100).withTones(
              const [ToneCheck(3, 3, false), ToneCheck(1, 4, true)],
              [for (var i = 0; i < 24; i++) 4 - i / 3],
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('Склад 2: треба 1-й'), findsOneWidget);
    expect(find.text('еталон'), findsOneWidget);
    expect(find.textContaining('Майже 75%'), findsOneWidget);
  });

  testWidgets('a rule can be passed without a mistake', (tester) async {
    final p = await _progress();
    final r = rules.firstWhere((r) => r.id == 'shi');
    await tester.pumpWidget(
      MaterialApp(
        home: RuleScreen(queue: [r], audio: FakeAudio(), progress: p),
      ),
    );
    await tester.tap(find.text('До вправ'));
    await tester.pump();
    for (final e in r.exercises) {
      switch (e) {
        case Arrange():
          for (final w in e.words) {
            await tester.tap(find.widgetWithText(ActionChip, w).last);
            await tester.pump();
          }
          await tester.tap(find.text('Перевірити'));
        case Gap():
          await tester.tap(find.widgetWithText(ActionChip, e.options.first));
        case FindError():
          await tester.tap(
            find.widgetWithText(ActionChip, e.words[e.wrong]).first,
          );
      }
      await tester.pump();
      expect(find.text('Правильно'), findsOneWidget, reason: e.uk);
      expect(find.text(e.why), findsOneWidget);
      await tester.tap(find.text('Далі'));
      await tester.pump();
    }
    expect(find.text('3 з 3'), findsOneWidget);
    expect(p.ruleBest('shi'), 100);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
