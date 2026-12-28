import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vymova_zh/src/progress.dart';
import 'package:vymova_zh/src/pronunciation.dart';
import 'package:vymova_zh/src/tone.dart';
import 'package:vymova_zh/src/voice_profile.dart';
import 'package:vymova_zh/src/voice_test_screen.dart';

import 'fake_audio.dart';

ToneContour _contour(double mean, [double slope = 0]) => ToneContour(
  [for (var i = 0; i < 24; i++) slope * (i / 23 - .5)],
  List.filled(24, 1),
  List.filled(24, -5),
  .5,
  mean,
);

/// Перший запис — тиша в кімнаті, решта — голос.
class _LoudAudio extends FakeAudio {
  int _take = 0;

  @override
  Stream<Amplitude> amplitude() {
    final v = _take++ == 0 ? -55.0 : -15.0;
    late final StreamController<Amplitude> c;
    Timer? t;
    c = StreamController<Amplitude>(
      onListen: () => t = Timer.periodic(
        const Duration(milliseconds: 20),
        (_) => c.add(Amplitude(current: v, max: v)),
      ),
      onCancel: () async => t?.cancel(),
    );
    return c.stream;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('profile needs six words and gives percentiles', () {
    final w = [for (var i = 0; i < 6; i++) List.filled(24, i * 2.0)];
    expect(VoiceProfile.of(w.sublist(1)), isNull);
    final v = VoiceProfile.of(w)!;
    expect((v.low, v.mid, v.high), (0, 5, 10));
    // Рівень 1 над серединою, діапазон 10: 1 / 10 * 8.
    final f = v.features(_contour(6));
    expect(f[0], closeTo(1, 1e-9));
    expect(f[1], closeTo(.8, 1e-9));
    expect(f[2], 10);
  });

  test('pitch in hertz', () {
    expect(hertz(0), '100 Гц');
    expect(hertz(-12), '50 Гц');
    expect(hertz(7), '150 Гц');
  });

  test(
    'lessons refine the profile; strangers and extra words do not',
    () async {
      SharedPreferences.setMockInitialValues({});
      final p = await Progress.load();
      await p.addVoiceWord(_contour(0));
      expect(p.voiceWords, isEmpty, reason: 'без тесту профілю нема');
      await p.setVoiceWords([for (var i = 0; i < 6; i++) List.filled(24, 5)]);
      await p.addVoiceWord(_contour(17));
      expect(p.voiceWords.length, 6);
      for (var i = 0; i < 30; i++) {
        await p.addVoiceWord(_contour(8.04));
      }
      expect(p.voiceWords.length, VoiceProfile.keep);
      expect(p.voice!.mid, 8);
      final kept = p.exportData();
      expect(kept.keys, contains('voice_words'));
      expect(Progress.validValue('voice_words', ['1 2 x']), isNull);
    },
  );

  test('the voice range changes the judgement of a level word', () {
    // Рівне слово вгорі діапазону й унизу: лінія однакова, висота різна.
    const v = VoiceProfile(-4, 0, 4);
    List<ToneCheck2> at(double m) => [
      for (final t in judgeWord('', 'mā mā', _contour(m), voice: v))
        (t.heard, t.wrong),
    ];
    expect(at(4).any((t) => t.$2), isFalse);
    expect(at(4), isNot(at(-6)));
  });

  testWidgets('voice test from the first page to the profile', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.record/messages'),
      (_) async => null,
    );
    SharedPreferences.setMockInitialValues({});
    final p = await Progress.load();
    final audio = _LoudAudio();
    const means = [0.0, 0.0, 5.0, -5.0, 1.0, 1.0];
    var n = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: VoiceTestScreen(
          audio: audio,
          progress: p,
          measure: (_) async => VoiceSample(_contour(means[n++]), 30),
        ),
      ),
    );
    expect(find.text('Познайомимося з твоїм голосом'), findsOneWidget);
    await tester.tap(find.text('Почати'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Помовч дві секунди'), findsOneWidget);
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(audio.files, isEmpty, reason: 'тишу стерто');
    for (var i = 0; i < voiceTasks.length; i++) {
      // TapGuard міряє справжній час.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 450)),
      );
      await tester.tap(find.text('Записати'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Готово'), findsOneWidget);
      await tester.tap(find.text('Готово'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(audio.files, isEmpty, reason: 'запис стерто');
      await tester.tap(find.text('Далі'));
      await tester.pumpAndSettle();
    }
    expect(find.text("Голос запам'ятовано"), findsOneWidget);
    expect(p.voiceAsked, isTrue);
    expect((p.mic!.noise, p.mic!.voice), (-55, -15));
    expect(audio.mic!.usable, isTrue);
    expect(p.voiceWords.length, 6);
    expect(p.voice!.high, greaterThan(p.voice!.low));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}

typedef ToneCheck2 = (int, bool);
