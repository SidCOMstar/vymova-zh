import 'package:flutter_test/flutter_test.dart';
import 'package:vymova_zh/src/progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('word is learned only after 3 different days', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final p = Progress(prefs);
    Future<void> nextDay() async {
      // Зсуваємо дату повторення на вчора, ніби минув день.
      final due = p.dueDate('cat')!;
      await prefs.setInt(
        'due_cat',
        due.subtract(const Duration(days: 2)).millisecondsSinceEpoch,
      );
    }

    expect(p.isStarted('cat'), isFalse);
    await p.markLearned('cat');
    expect(p.daysDone('cat'), 1);
    expect(p.isLearned('cat'), isFalse);
    expect(p.isDoneForNow('cat'), isTrue);
    await p.markLearned('cat'); // той самий день не рахується
    expect(p.daysDone('cat'), 1);
    await nextDay();
    expect(p.isDue('cat'), isTrue);
    await p.markLearned('cat');
    expect(p.daysDone('cat'), 2);
    expect(p.isLearned('cat'), isFalse);
    await nextDay();
    await p.markLearned('cat');
    expect(p.isLearned('cat'), isTrue);
    final gap = p.dueDate('cat')!.difference(DateTime.now()).inDays;
    expect(gap, greaterThanOrEqualTo(3));
  });

  test('an overdue word steps back slowly instead of resetting', () async {
    Future<int> days(int step, int late) async {
      SharedPreferences.setMockInitialValues({
        'step_cat': step,
        'due_cat': DateTime.now()
            .subtract(Duration(days: late, hours: 1))
            .millisecondsSinceEpoch,
      });
      return (await Progress.load()).daysDone('cat');
    }

    expect(await days(5, 0), 6);
    expect(await days(5, 3), 6);
    expect(await days(5, 4), 5); // 45-денне слово після 4 днів ще вивчене
    expect(await days(5, 17), 5);
    expect(await days(5, 18), 4);
    expect(await days(5, 400), 0);
    expect(await days(2, 4), 2); // щойно вивчене: знову вчимо, не з нуля
    expect(await days(0, 4), 0); // лише перший день: спочатку
  });

  test('practising an overdue word goes on from the lower step', () async {
    SharedPreferences.setMockInitialValues({
      'step_cat': 5,
      'due_cat': DateTime.now()
          .subtract(const Duration(days: 20))
          .millisecondsSinceEpoch,
    });
    final p = await Progress.load();
    expect(p.isDue('cat'), isTrue);
    await p.markLearned('cat');
    expect(p.daysDone('cat'), 5);
    expect(p.isDoneForNow('cat'), isTrue);
  });

  test('a well known word comes back after 90, then every 180 days', () async {
    SharedPreferences.setMockInitialValues({
      'step_cat': 5, // стан зі старої версії: 45-денний крок був останнім
      'due_cat': DateTime.now()
          .subtract(const Duration(hours: 1))
          .millisecondsSinceEpoch,
    });
    final prefs = await SharedPreferences.getInstance();
    final p = Progress(prefs);
    final now = DateTime.now();
    for (final days in [90, 180, 180]) {
      await p.markLearned('cat');
      expect(p.dueDate('cat'), DateTime(now.year, now.month, now.day + days));
      await prefs.setInt(
        'due_cat',
        now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch,
      );
    }
  });
}
