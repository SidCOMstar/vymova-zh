import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vymova_zh/src/lesson.dart';
import 'package:vymova_zh/src/letters_screen.dart';
import 'package:vymova_zh/src/level_test.dart';
import 'package:vymova_zh/src/native_talks.dart';
import 'package:vymova_zh/src/phrases.dart';
import 'package:vymova_zh/src/progress.dart';
import 'package:vymova_zh/src/talk_screen.dart';
import 'package:vymova_zh/src/words.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_audio.dart';

const _review = 'Звучить як еталон? Послухати ще раз';

Future<FakeAudio> _open(
  WidgetTester tester,
  Widget Function(FakeAudio, Progress) screen,
) async {
  // Без розпізнавача: у тестах нема бібліотеки sherpa-onnx.
  SharedPreferences.setMockInitialValues({
    'check_pronunciation': false,
    'guide_done': ['asked', 'today', 'menu', 'lesson', 'settings'],
  });
  final progress = await Progress.load();
  final audio = FakeAudio();
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => screen(audio, progress)),
          ),
          child: const Text('home'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('home'));
  await _wait(tester, 400);
  return audio;
}

/// Час минає маленькими кроками, як на телефоні.
Future<void> _wait(WidgetTester tester, int ms) async {
  for (var i = 0; i < ms; i += 20) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Future<void> _doubleTap(WidgetTester tester, IconData icon) async {
  await tester.tap(find.byIcon(icon));
  await tester.tap(find.byIcon(icon));
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await _wait(tester, 2000);
}

Widget _lesson(FakeAudio audio, Progress progress) => LessonScreen(
  title: 'Урок',
  words: groups.first.words,
  audio: audio,
  progress: progress,
);

void main() {
  final total = groups.first.words.length;

  testWidgets('lesson: double tap on accept counts one repeat', (tester) async {
    await _open(tester, _lesson);
    await _wait(tester, 6000);
    expect(find.text(_review), findsOneWidget);
    await _doubleTap(tester, Icons.check);
    await _wait(tester, 200);
    expect(find.text('Повтори: 1 з 3'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('lesson: double tap on skip skips one word', (tester) async {
    await _open(tester, _lesson);
    await _wait(tester, 6000);
    await _doubleTap(tester, Icons.skip_next);
    await _wait(tester, 200);
    expect(find.text('Урок 2/$total'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('lesson: accept still works after the reference', (tester) async {
    await _open(tester, _lesson);
    await _wait(tester, 6000);
    await tester.tap(find.byIcon(Icons.volume_up));
    await _wait(tester, 300);
    await tester.tap(find.byIcon(Icons.check));
    await _wait(tester, 200);
    expect(find.text('Повтори: 1 з 3'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('lesson: leaving while recording deletes the voice', (
    tester,
  ) async {
    final audio = await _open(tester, _lesson);
    await _wait(tester, 1400);
    expect(audio.recording, isTrue);
    await _close(tester);
    expect(audio.recording, isFalse);
    expect(audio.files, isEmpty);
  });

  testWidgets('lesson: hiding the app cancels the recording', (tester) async {
    final audio = await _open(tester, _lesson);
    await _wait(tester, 1400);
    expect(audio.recording, isTrue);
    audio.hidden.value = true;
    await _wait(tester, 500);
    expect(audio.recording, isFalse);
    expect(audio.files, isEmpty);
    audio.hidden.value = false;
    await _wait(tester, 500);
    expect(find.text('Натисни мікрофон і говори'), findsOneWidget);
    // Після повернення кнопка мікрофона знову працює.
    await tester.tap(find.byIcon(Icons.mic));
    await _wait(tester, 200);
    expect(audio.recording, isTrue);
    await _close(tester);
  });

  testWidgets('letters: leaving as the mic starts turns it off', (
    tester,
  ) async {
    final audio = await _open(
      tester,
      (a, p) => LetterScreen(index: 0, audio: a, progress: p),
    );
    await tester.tap(find.byIcon(Icons.mic));
    await tester.pump(const Duration(milliseconds: 25));
    await _close(tester);
    expect(tester.takeException(), isNull);
    expect(audio.recording, isFalse);
    expect(audio.files, isEmpty);
  });

  testWidgets('letters: next stops reading the old words', (tester) async {
    final audio = await _open(
      tester,
      (a, p) => LetterScreen(index: 0, audio: a, progress: p),
    );
    await tester.tap(find.text('Усі склади'));
    await _wait(tester, 100);
    await tester.tap(find.textContaining(RegExp('^(Далі|Пройдено)')));
    await _wait(tester, 100);
    final heard = audio.spoken.length;
    await _wait(tester, 3000);
    expect(audio.spoken.length, heard);
    await _close(tester);
  });

  testWidgets('dialogue: double tap on skip skips one line', (tester) async {
    final set = sentenceSets.first;
    await _open(tester, (a, p) => TalkScreen(talk: set, audio: a, progress: p));
    await _wait(tester, 200);
    await _doubleTap(tester, Icons.skip_next);
    await _wait(tester, 200);
    expect(find.text('${set.title} 2/${set.lines.length}'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('native dialogue: listening plays every line, no recording', (
    tester,
  ) async {
    final talk = nativeTalks.first;
    late Progress progress;
    final audio = await _open(tester, (a, p) {
      progress = p;
      return TalkListScreen(audio: a, progress: p);
    });
    await tester.tap(find.text('Живі голоси'));
    await _wait(tester, 600);
    await tester.tap(find.text(talk.title));
    await _wait(tester, 600);
    await tester.tap(find.text('Послухати'));
    await _wait(tester, 8000);
    expect(find.text('Прослухано'), findsOneWidget);
    expect(audio.spoken.length, talk.lines.length);
    expect(audio.recording, isFalse);
    expect(progress.talksDone, isNot(contains(talk.id)));
    await tester.tap(find.text('Говорити'));
    await _wait(tester, 6000);
    expect(find.text('Прослухано'), findsNothing);
    await _close(tester);
  });

  testWidgets('level test: double tap on record starts once', (tester) async {
    final audio = await _open(
      tester,
      (a, p) => LevelTestScreen(level: levels.first, audio: a, progress: p),
    );
    await _doubleTap(tester, Icons.mic);
    await _wait(tester, 300);
    expect(audio.recording, isTrue);
    await _close(tester);
    expect(audio.recording, isFalse);
    expect(audio.files, isEmpty);
  });
}
