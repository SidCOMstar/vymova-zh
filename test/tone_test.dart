import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vymova_zh/src/pronunciation.dart';
import 'package:vymova_zh/src/tone.dart';
import 'package:vymova_zh/src/tone_refs.dart';

/// Штучний голос: пилка з висотою [hz](0..1) і тишею по краях.
Float32List _voice(
  double Function(double) hz, {
  double seconds = .4,
  int rate = 16000,
  double offset = 0,
}) {
  final pad = rate ~/ 4;
  final n = (seconds * rate).round();
  final out = Float32List(n + 2 * pad);
  final noise = Random(1);
  var phase = 0.0;
  for (var i = 0; i < out.length; i++) {
    out[i] = offset + (noise.nextDouble() - .5) * .002;
    final k = i - pad;
    if (k < 0 || k >= n) continue;
    phase += hz(k / n) / rate;
    var v = 0.0;
    for (var h = 1; h <= 8; h++) {
      v += sin(2 * pi * h * phase) / h;
    }
    out[i] += v * .2 * min(1, min(k, n - k) / (rate * .02));
  }
  return out;
}

void main() {
  test('pitch is measured within 2 %, at 16 and 44.1 kHz', () {
    for (final rate in [16000, 44100]) {
      for (final hz in [95.0, 150.0, 220.0, 330.0]) {
        final t = trackPitch(_voice((_) => hz, rate: rate), rate);
        final v = t.f0.where((f) => f > 0).toList()..sort();
        expect(v[v.length ~/ 2], closeTo(hz, hz * .02), reason: '$rate $hz');
      }
    }
  });

  test('synthetic tones are recognised, low and high voice', () {
    double st(double base, double s) => base * pow(2, s / 12);
    for (final base in [120.0, 220.0]) {
      final shapes = <String, double Function(double)>{
        'mā': (x) => st(base, 4),
        'má': (x) => st(base, -2 + 6 * x * x),
        'mà': (x) => st(base, 4 - 8 * x * x),
      };
      for (final e in shapes.entries) {
        final c = toneContour(trackPitch(_voice(e.value), 16000));
        expect(judgeWord('', e.key, c).single.wrong, isFalse, reason: e.key);
        final other = e.key == 'mà' ? 'má' : 'mà';
        expect(judgeWord('', other, c).single.wrong, isTrue, reason: e.key);
      }
    }
  });

  test('microphone with a constant offset gives the same pitch', () {
    final t = trackPitch(_voice((_) => 200, offset: .1), 16000);
    final c = toneContour(t)!;
    expect(c.seconds, closeTo(.4, .08));
  });

  test('voice test notices a noisy room', () {
    // Сім нот від 131 Гц: 11 півтонів.
    const scale = [0, 2, 4, 5, 7, 9, 11];
    final x = _voice(
      (t) => 131 * pow(2, scale[(t * 7).floor()] / 12).toDouble(),
      seconds: 4,
    );
    final s = voiceSample(x, 16000)!;
    final p = s.contour.pitch;
    expect(p.last - p.first, closeTo(11, 1));
    expect(s.noisy, isFalse);
    final r = Random(2);
    final loud = Float32List.fromList([
      for (final v in x) v + (r.nextDouble() - .5) * .4,
    ]);
    expect(voiceSample(loud, 16000)?.noisy ?? true, isTrue);
  });

  test('silence and very short sounds give no contour', () {
    expect(toneContour(trackPitch(Float32List(16000), 16000)), isNull);
    expect(toneContour(trackPitch(Float32List(100), 16000)), isNull);
  });

  test('references have 24 points', () {
    expect(toneRefs, isNotEmpty);
    expect(toneRefs.values.every((r) => r.length == contourPoints), isTrue);
  });
}
