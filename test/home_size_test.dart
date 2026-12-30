import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vymova_zh/src/home.dart';
import 'package:vymova_zh/src/progress.dart';

import 'fake_audio.dart';

void main() {
  testWidgets('home fits at any height', (t) async {
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    SharedPreferences.setMockInitialValues({
      'voice_asked': true,
      'guide_done': ['asked', 'today', 'menu', 'lesson', 'settings'],
    });
    final p = await Progress.load();
    t.view.devicePixelRatio = 1;
    for (final scale in const [1.0, 1.3]) {
      t.platformDispatcher.textScaleFactorTestValue = scale;
      for (var h = 520.0; h < 960; h += 10) {
        t.view.physicalSize = Size(360, h);
        await t.pumpWidget(
          MaterialApp(
            key: ValueKey((scale, h)),
            home: HomeScreen(audio: FakeAudio(), progress: p),
          ),
        );
        await t.pump(const Duration(milliseconds: 20));
        expect(t.takeException(), isNull, reason: '$h x$scale');
      }
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  });
}
