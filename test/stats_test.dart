import 'package:flutter_test/flutter_test.dart';
import 'package:vymova_zh/src/menu_screens.dart';
import 'package:vymova_zh/src/progress.dart';
import 'package:vymova_zh/src/themes.dart';
import 'package:vymova_zh/src/words.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Progress> _fresh() async {
  SharedPreferences.setMockInitialValues({});
  return Progress.load();
}

void main() {
  test('streak counts days in a row, yesterday keeps it alive', () async {
    final p = await _fresh();
    final now = DateTime(2026, 12, 14, 18);
    DateTime ago(int d) => DateTime(2026, 12, 14 - d, 12);
    expect(p.currentStreak(now), 0);
    await p.addStudyTime(120, ago(1));
    await p.addStudyTime(90, ago(2));
    await p.addStudyTime(30, ago(3)); // менше хвилини: не день серії
    await p.addStudyTime(300, ago(4));
    await p.addStudyTime(300, ago(5));
    await p.addStudyTime(300, ago(6));
    expect(p.currentStreak(now), 2);
    expect(p.bestStreak, 3);
    await p.addStudyTime(60, ago(0));
    expect(p.currentStreak(now), 3);
    expect(p.minutesOn(ago(4)), 5);
    expect(p.totalMinutes, 20);
  });

  test('a learned word makes the day active', () async {
    final p = await _fresh();
    await p.markLearned('cat');
    await p.markLearned('cat'); // той самий день не рахується двічі
    expect(p.studyWords[Progress.dayKey(DateTime.now())], 1);
    expect(p.currentStreak(), 1);
  });

  test('first theme is open, a passed test opens the next', () async {
    final p = await _fresh();
    expect(await refreshThemes(p), isNull);
    expect(themeNotifier.value.levelId, '1');
    expect(levelThemes.map((t) => t.levelId), levels.map((l) => l.id));
    // Зданий тест рівня відкриває тему наступного.
    await p.saveLevelTest('1', 80);
    expect((await refreshThemes(p))?.levelId, '2');
    for (final g in groupsOfLevel('1')) {
      for (final w in g.words) {
        expect(groupFinished(p, g), isFalse);
        await p.markLearned(w.id);
      }
    }
    expect(p.unlockedThemes, {'1', '2'});
  });
}
