import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vymova_zh/src/home.dart';
import 'package:vymova_zh/src/menu_screens.dart';
import 'package:vymova_zh/src/progress.dart';
import 'package:vymova_zh/src/themes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_audio.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05;
  final y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  test('every level has its landmark', () {
    for (final t in levelThemes) {
      final f = 'assets/landmarks/${t.levelId}.webp';
      expect(File(f).existsSync(), isTrue, reason: f);
    }
  });

  testWidgets('look is chosen in settings, saved and backed up', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'voice_asked': true,
      'guide_done': ['asked', 'home', 'menu', 'lesson', 'settings'],
    });
    final p = await Progress.load();
    expect(activeLook(p), ThemeMode.system);
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(audio: FakeAudio(), progress: p),
      ),
    );
    await tester.tap(find.text('Темний'));
    await tester.pump();
    expect(lookNotifier.value, ThemeMode.dark);
    expect(activeLook(p), ThemeMode.dark);
    expect(p.exportData()['look'], 'dark');
    lookNotifier.value = ThemeMode.system;
  });

  testWidgets('answer colours are readable on both backgrounds', (
    tester,
  ) async {
    for (final b in Brightness.values) {
      for (final t in levelThemes) {
        final theme = buildTheme(t, b);
        late BuildContext c;
        await tester.pumpWidget(
          Theme(
            data: theme,
            child: Builder(
              builder: (context) {
                c = context;
                return const SizedBox();
              },
            ),
          ),
        );
        final bg = theme.colorScheme.surface;
        expect(_contrast(goodColor(c), bg), greaterThan(4.5));
        expect(_contrast(almostColor(c), bg), greaterThan(3));
        expect(
          _contrast(theme.colorScheme.onSurface, brandLight(c)),
          greaterThan(4.5),
        );
      }
    }
  });

  test('cards fill a small screen and leave room on a big one', () {
    expect(cardsHeight(-10), 0);
    expect(cardsHeight(120), 120);
    expect(cardsHeight(200), 150);
    expect(cardsHeight(400), 200);
  });
}
