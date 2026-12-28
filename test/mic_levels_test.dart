import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';
import 'package:vymova_zh/src/mic_levels.dart';
import 'package:vymova_zh/src/mic_test_screen.dart';
import 'package:vymova_zh/src/progress.dart';
import 'package:vymova_zh/src/pronunciation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_audio.dart';

/// Через скільки десятих секунди запис зупинився; null = сам не зупинився.
int? _stop(List<double> levels, {MicLevels? mic}) {
  final gate = SpeechGate(silentTicks: 10, mic: mic);
  for (var i = 0; i < levels.length; i++) {
    if (gate.add(levels[i])) return i;
  }
  return null;
}

List<double> _take(double noise, double voice) => [
  -160,
  for (var i = 0; i < 6; i++) noise + i % 3,
  for (var i = 0; i < 8; i++) voice - i % 4,
  for (var i = 0; i < 25; i++) noise + i % 3,
];

class _MicAudio extends FakeAudio {
  _MicAudio(this.takes);

  /// Гучність для кожного наступного запису.
  final List<List<double>> takes;
  int _take = 0;

  @override
  Stream<Amplitude> amplitude() {
    final levels = takes[_take++];
    var i = 0;
    late final StreamController<Amplitude> c;
    Timer? t;
    c = StreamController<Amplitude>(
      onListen: () =>
          t = Timer.periodic(const Duration(milliseconds: 100), (_) {
            final v = levels[min(i++, levels.length - 1)];
            c.add(Amplitude(current: v, max: v));
          }),
      onCancel: () async => t?.cancel(),
    );
    return c.stream;
  }
}

void main() {
  test('recording stops by itself in usual, noisy and quiet cases', () {
    // Запис: 0,7 с шуму, 0,8 с голосу, далі тиша. Зупинка ≈ через секунду.
    for (final (noise, voice) in const [
      (-60.0, -12.0),
      (-45.0, -20.0),
      (-30.0, -6.0),
      (-62.0, -40.0),
      (-160.0, -45.0),
    ]) {
      expect(_stop(_take(noise, voice)), 24, reason: '$noise/$voice');
    }
  });

  test('silence and even noise are not speech', () {
    expect(_stop(List.filled(60, -60)), isNull);
    expect(_stop(List.filled(60, -42)), isNull);
  });

  test('checked microphone sets its own threshold', () {
    const mic = MicLevels(noise: -26, voice: -10);
    expect(_stop(_take(-26, -8), mic: mic), 24);
    const quiet = MicLevels(noise: -60, voice: -44);
    expect(_stop(_take(-60, -44), mic: quiet), 24);
    // Перевіряли в шумі, а вчимося в тиші.
    expect(_stop(_take(-60, -26), mic: mic), 24);
    // Невдала перевірка нічого не псує.
    const bad = MicLevels(noise: -20, voice: -18);
    expect(_stop(_take(-60, -12), mic: bad), 24);
  });

  test('levels are taken from silence and loud moments', () {
    final m = MicLevels.of(
      [-160, -160, -20, for (var i = 0; i < 20; i++) -50],
      [for (var i = 0; i < 20; i++) i.isEven ? -15 : -48],
    )!;
    expect(m.noise, -50);
    expect(m.voice, -15);
    expect(m.usable, isTrue);
    expect(MicLevels.of([], []), isNull);
  });

  test('a click does not stop a quiet voice from being amplified', () {
    final voice = Float32List(16000);
    for (var i = 0; i < voice.length; i++) {
      voice[i] = 0.02 * sin(i * 0.2);
    }
    expect(recordingGain(voice, 16000), closeTo(25, 0.6));
    voice[500] = 0.9;
    expect(recordingGain(voice, 16000), closeTo(25, 0.6));
    // Довга тиша перед коротким словом нічого не змінює.
    final late = Float32List(16000 * 6)..setRange(90000, 95000, voice, 8000);
    expect(recordingGain(late, 16000), closeTo(25, 0.6));
    expect(softLimit(0.9 * 25), lessThanOrEqualTo(1));
    expect(softLimit(-0.5), -0.5);
    final loud = Float32List.fromList(List.filled(16000, 0.5));
    expect(recordingGain(loud, 16000), 1);
  });

  Future<(_MicAudio, Progress)> open(
    WidgetTester tester,
    List<List<double>> takes,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final p = await Progress.load();
    final audio = _MicAudio(takes);
    await tester.pumpWidget(
      MaterialApp(
        home: MicTestScreen(audio: audio, progress: p),
      ),
    );
    await tester.tap(find.text('Почати'));
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    return (audio, p);
  }

  testWidgets('microphone check saves two numbers and no voice', (
    tester,
  ) async {
    final (audio, p) = await open(tester, [
      List.filled(30, -55),
      _take(-55, -14),
    ]);
    expect(find.text('Мікрофон налаштовано'), findsOneWidget);
    expect(p.mic!.noise, -55);
    expect(p.mic!.voice, closeTo(-14, 2));
    expect(audio.mic!.threshold, closeTo(-39, 2));
    expect(audio.files, isEmpty);
    expect(p.exportData().keys, isNot(contains('mic_noise')));
  });

  testWidgets('no voice: the check asks to try again', (tester) async {
    final (audio, p) = await open(tester, [
      List.filled(30, -30),
      List.filled(30, -28),
    ]);
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Спробувати ще раз'), findsOneWidget);
    expect(p.mic, isNull);
    expect(audio.mic, isNull);
    expect(audio.files, isEmpty);
  });
}
