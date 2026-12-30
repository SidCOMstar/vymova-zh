import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vymova_zh/src/audio.dart';
import 'package:vymova_zh/src/backup.dart';
import 'package:vymova_zh/src/menu_screens.dart';
import 'package:vymova_zh/src/progress.dart';
import 'package:vymova_zh/src/words.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('vymova/backup');
  String? file;

  setUp(() {
    file = null;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      final args = (call.arguments as Map?)?.cast<String, Object?>();
      switch (call.method) {
        case 'save':
          file = args!['text']! as String;
          return true;
        case 'open':
          return file;
        case 'replaceInts':
          final prefs = await SharedPreferences.getInstance();
          for (final k in (args!['remove']! as List).cast<String>()) {
            await prefs.remove(k);
          }
          for (final e in (args['ints']! as Map).entries) {
            await prefs.setInt(e.key as String, e.value as int);
          }
          return true;
      }
      return null;
    });
  });

  Future<Progress> filled() async {
    SharedPreferences.setMockInitialValues({});
    final p = await Progress.load();
    for (final w in allWords) {
      await p.markLearned(w.id);
    }
    for (final l in levels) {
      await p.saveLevelTest(l.id, 80);
    }
    await p.saveRuleBest('shi', 90);
    await p.setVoiceAsked();
    await p.setVoiceWords([for (var i = 0; i < 6; i++) List.filled(24, i - 3)]);
    await p.setShowPinyin(false);
    await p.setToneColours(false);
    await p.markWritten('我');
    await p.markLetterDone('A');
    await p.markTalkDone('x');
    await p.markRewardsSeen(['x']);
    await p.setSelectedGroups({'x'});
    await p.unlockThemes(['2']);
    await p.setChosenTheme('2');
    await p.setStartLevel('1');
    await p.setAutoRecord(false);
    await p.setCheckPronunciation(false);
    await p.addStudyTime(600);
    return p;
  }

  test('everything the app stores survives save and restore', () async {
    final p = await filled();
    final prefs = await SharedPreferences.getInstance();
    final before = {for (final k in prefs.getKeys()) k: prefs.get(k)};
    final data = p.exportData();
    expect(before.keys.toSet().difference(data.keys.toSet()), isEmpty);
    final text = Backup.encode(p, DateTime(2026, 12, 21));

    SharedPreferences.setMockInitialValues({'step_old': 2, 'due_old': 5});
    final fresh = await Progress.load();
    final backup = Backup.decode(text);
    expect(backup.words, allWords.length);
    await fresh.importData(backup.data);
    final prefs2 = await SharedPreferences.getInstance();
    expect({for (final k in prefs2.getKeys()) k: prefs2.get(k)}, before);
  });

  test('foreign and broken files are refused', () {
    String make(Map<String, Object?> change) => jsonEncode({
      'app': 'vymova',
      'format': 1,
      'language': 'zh',
      'saved': '2026-12-21T10:00:00.000',
      'data': <String, Object?>{},
      ...change,
    });
    expect(Backup.decode(make({})).data, isEmpty);
    for (final bad in [
      'not json',
      '[]',
      '{}',
      make({'app': 'other'}),
      make({'format': 2}),
      make({'language': 'en'}),
      make({'saved': 'yesterday'}),
      make({'data': 5}),
    ]) {
      expect(
        () => Backup.decode(bad),
        throwsA(isA<BackupException>()),
        reason: bad,
      );
    }
  });

  test('values that would break the app are dropped', () {
    final data = {
      'step_cat': 99,
      'due_cat': 8640000000000001,
      'due_dog': 'x',
      'level_test_A1': 500,
      'study_secs': '{"bad-day": 5}',
      'study_words': '[1]',
      'letters_done': [1, 2],
      'auto_record': 'yes',
      'unknown': 1,
      'step_ok': 2,
    };
    final text = jsonEncode({
      'app': 'vymova',
      'format': 1,
      'language': 'zh',
      'saved': '2026-12-21',
      'data': data,
    });
    expect(Backup.decode(text).data, {'step_ok': 2});
  });

  testWidgets('settings: save, then restore after confirming', (tester) async {
    SharedPreferences.setMockInitialValues({
      'guide_done': ['asked', 'today', 'menu', 'lesson', 'settings'],
    });
    final p = await Progress.load();
    await p.markLearned('cat');
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(progress: p, audio: AudioService()),
      ),
    );
    Future<void> tap(String text) async {
      await tester.scrollUntilVisible(find.text(text), 200);
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('Зберегти прогрес у файл');
    expect(file, contains('due_cat'));
    await p.markLearned('dog');
    await tap('Відновити прогрес із файлу');
    expect(find.text('Замінити прогрес?'), findsOneWidget);
    await tester.tap(find.text('Замінити'));
    await tester.pumpAndSettle();
    expect(p.isStarted('cat'), isTrue);
    expect(p.isStarted('dog'), isFalse);
  });

  testWidgets('dictionary finds words after a short pause', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final p = await Progress.load();
    await tester.pumpWidget(
      MaterialApp(
        home: DictionaryScreen(progress: p, audio: AudioService()),
      ),
    );
    await tester.enterText(find.byType(TextField), 'щщщщ');
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Нічого не знайдено'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.clear));
    await tester.pump();
    expect(find.text('Нічого не знайдено'), findsNothing);
    await tester.enterText(find.byType(TextField), allWords.last.uk);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text(allWords.last.uk), findsWidgets);
  });
}
