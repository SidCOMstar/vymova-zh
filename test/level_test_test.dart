import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vymova_zh/src/level_test.dart';
import 'package:vymova_zh/src/progress.dart';
import 'package:vymova_zh/src/words.dart';

void main() {
  test('every level has a full test of words and sentences', () {
    for (final l in levels) {
      final items = buildLevelTest(l.id, Random(1));
      expect(items.where((i) => !i.isSentence).length, testWords);
      expect(items.where((i) => i.isSentence).length, testSentences);
    }
  });

  test('score is average; best result is kept', () async {
    expect(testScore([100, 50, 60]), 70);
    SharedPreferences.setMockInitialValues({});
    final p = Progress(await SharedPreferences.getInstance());
    await p.saveLevelTest('1', 60);
    await p.saveLevelTest('1', 40);
    expect(p.levelTestBest('1'), 60);
    expect(levelWaitingForTest(p), isNull);
  });
}
