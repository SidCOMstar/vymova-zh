/// Перевірка тонів за висотою голосу. Працює на телефоні, без інтернету.
///
/// Розпізнавач мовлення тони майже не чує: він вгадує слово за складами.
/// Тому тон перевіряємо окремо: міряємо висоту голосу кожні 10 мс,
/// і маленька модель (tone_model.dart, навчена на записах носіїв скриптом
/// tools/tones/train.py) каже, на який тон схожий кожен склад.
///
/// Файл не залежить від Flutter: tools/tones/extract.dart рахує ним ознаки
/// для навчання, тож телефон і навчання бачать однакові числа.
library;

import 'dart:math';
import 'dart:typed_data';

/// Висота голосу і гучність кожні 10 мс.
class PitchTrack {
  const PitchTrack(this.f0, this.db);

  /// Гц; 0 там, де голосу нема.
  final List<double> f0;

  /// Гучність у дБ відносно найгучнішого місця (0 і нижче).
  final List<double> db;
}

const _rate = 8000;
const _hop = 80; // 10 мс
const _win = 320; // 40 мс
const _minLag = 16; // 500 Гц
const _maxLag = 114; // 70 Гц

/// Зменшує частоту до 8 кГц (середнє сусідніх відліків замість фільтра).
Float64List _resample(Float32List x, int sampleRate) {
  final ratio = sampleRate / _rate;
  final n = (x.length / ratio).floor();
  final out = Float64List(n);
  for (var i = 0; i < n; i++) {
    final a = (i * ratio).floor();
    final b = min(x.length, max(a + 1, ((i + 1) * ratio).floor()));
    var s = 0.0;
    for (var j = a; j < b; j++) {
      s += x[j];
    }
    out[i] = s / (b - a);
  }
  // Прибираємо сталий зсув і гул нижче ~50 Гц: деякі мікрофони пишуть
  // із зсувом, і тоді тиша здається голосною.
  var prev = n == 0 ? 0.0 : out[0];
  var y = 0.0;
  for (var i = 0; i < n; i++) {
    final v = out[i];
    y = v - prev + 0.96 * y;
    prev = v;
    out[i] = y;
  }
  return out;
}

class _Cand {
  _Cand(this.lag, this.strength);
  final double lag; // 0 = глухий звук
  final double strength;
  double score = 0;
  int back = 0;
}

/// Висота голосу автокореляцією; найімовірніший шлях без стрибків на октаву.
PitchTrack trackPitch(Float32List samples, int sampleRate) {
  final x = _resample(samples, sampleRate);
  final frames = (x.length - _win - _maxLag) ~/ _hop;
  if (frames < 3) return const PitchTrack([], []);
  final db = List<double>.filled(frames, -90);
  var top = -200.0;
  for (var f = 0; f < frames; f++) {
    var e = 1e-10;
    for (var i = 0; i < _win; i++) {
      final v = x[f * _hop + i];
      e += v * v;
    }
    db[f] = 10 * log(e / _win) / ln10;
    if (db[f] > top) top = db[f];
  }
  for (var f = 0; f < frames; f++) {
    db[f] -= top;
  }

  final all = <List<_Cand>>[];
  final r = Float64List(_maxLag + 2);
  for (var f = 0; f < frames; f++) {
    final cands = [_Cand(0, 0.45)];
    if (db[f] > -35) {
      final o = f * _hop;
      var e0 = 1e-10;
      for (var i = 0; i < _win; i++) {
        e0 += x[o + i] * x[o + i];
      }
      for (var lag = _minLag - 1; lag <= _maxLag; lag++) {
        var c = 0.0;
        var e = 1e-10;
        for (var i = 0; i < _win; i++) {
          final b = x[o + i + lag];
          c += x[o + i] * b;
          e += b * b;
        }
        r[lag] = c / sqrt(e0 * e);
      }
      for (var lag = _minLag; lag < _maxLag; lag++) {
        final v = r[lag];
        if (v > 0.45 && v >= r[lag - 1] && v > r[lag + 1]) {
          final d = r[lag - 1] - 2 * v + r[lag + 1];
          final shift = d == 0 ? 0.0 : 0.5 * (r[lag - 1] - r[lag + 1]) / d;
          // Коротший період трохи краще: інакше обираємо октаву нижче.
          cands.add(_Cand(lag + shift, v - 0.06 * log(lag / _minLag) / ln2));
        }
      }
      if (cands.length > 7) {
        final best = cands.sublist(1)
          ..sort((a, b) => b.strength.compareTo(a.strength));
        cands
          ..removeRange(1, cands.length)
          ..addAll(best.take(6));
      }
    }
    if (f > 0) {
      for (final c in cands) {
        var best = -1e9;
        for (var k = 0; k < all[f - 1].length; k++) {
          final p = all[f - 1][k];
          final cost = p.lag == 0 && c.lag == 0
              ? 0.0
              : p.lag == 0 || c.lag == 0
              ? 0.12
              : 0.9 * (log(p.lag / c.lag) / ln2).abs();
          final s = p.score - cost;
          if (s > best) {
            best = s;
            c.back = k;
          }
        }
        c.score = best + c.strength;
      }
    } else {
      for (final c in cands) {
        c.score = c.strength;
      }
    }
    all.add(cands);
  }
  final f0 = List<double>.filled(frames, 0);
  var k = 0;
  for (var i = 1; i < all.last.length; i++) {
    if (all.last[i].score > all.last[k].score) k = i;
  }
  for (var f = frames - 1; f >= 0; f--) {
    final c = all[f][k];
    f0[f] = c.lag == 0 ? 0 : _rate / c.lag;
    k = c.back;
  }
  return PitchTrack(f0, db);
}

/// Скільки точок у кривій висоти.
const contourPoints = 24;

/// Крива тону одного слова: висота в півтонах відносно середини голосу.
class ToneContour {
  const ToneContour(
    this.pitch,
    this.voiced,
    this.energy,
    this.seconds,
    this.mean,
  );

  final List<double> pitch;
  final List<double> voiced;
  final List<double> energy;
  final double seconds;

  /// Середня висота слова, півтони від 100 Гц.
  final double mean;

  /// Крива у півтонах від 100 Гц.
  List<double> get absolute => [for (final v in pitch) v + mean];

  /// Ознаки для моделі.
  List<double> get features => [
    ...pitch,
    for (final v in voiced) v * 3,
    for (final e in energy) e / 5,
    seconds * 3,
  ];
}

double _at(List<double> xs, List<double> ys, double x) {
  if (x <= xs.first) return ys.first;
  if (x >= xs.last) return ys.last;
  var lo = 0;
  var hi = xs.length - 1;
  while (hi - lo > 1) {
    final m = (lo + hi) ~/ 2;
    if (xs[m] <= x) {
      lo = m;
    } else {
      hi = m;
    }
  }
  final t = (x - xs[lo]) / (xs[hi] - xs[lo]);
  return ys[lo] + (ys[hi] - ys[lo]) * t;
}

/// Місця, де справді звучить голос: гучніші за [_floor] і не коротші
/// за 40 мс (коротші шматки — це шум або клацання).
const _floor = -24.0;

List<bool> _voicedFrames(PitchTrack t) {
  final v = [
    for (var i = 0; i < t.f0.length; i++) t.f0[i] > 0 && t.db[i] > _floor,
  ];
  for (var i = 0; i < v.length;) {
    if (!v[i]) {
      i++;
      continue;
    }
    var j = i;
    while (j < v.length && v[j]) {
      j++;
    }
    if (j - i < 4) v.fillRange(i, j, false);
    i = j;
  }
  return v;
}

/// Крива слова із запису, або null, якщо голосу замало.
ToneContour? toneContour(PitchTrack t) {
  final on = _voicedFrames(t);
  final xs = <double>[];
  final st = <double>[];
  for (var i = 0; i < t.f0.length; i++) {
    if (on[i]) {
      xs.add(i.toDouble());
      st.add(12 * log(t.f0[i] / 100) / ln2);
    }
  }
  if (xs.length < 8) return null;
  final all = [for (var i = 0; i < t.f0.length; i++) i.toDouble()];
  final voiced = [for (var i = 0; i < t.f0.length; i++) on[i] ? 1.0 : 0.0];
  final a = xs.first;
  final b = xs.last;
  final grid = [
    for (var i = 0; i < contourPoints; i++)
      a + (b - a) * i / (contourPoints - 1),
  ];
  final c = [for (final g in grid) _at(xs, st, g)];
  final mean = c.reduce((p, q) => p + q) / c.length;
  return ToneContour(
    [for (final v in c) v - mean],
    [for (final g in grid) _at(all, voiced, g)],
    [for (final g in grid) max(-40, _at(all, t.db, g))],
    (b - a) * 0.01,
    mean,
  );
}

/// Невелика нейромережа (один прихований шар, tanh), ваги в tone_model.dart.
class ToneNet {
  const ToneNet({
    required this.mean,
    required this.scale,
    required this.w1,
    required this.b1,
    required this.w2,
    required this.b2,
    this.limit = 0,
  });

  final List<double> mean;
  final List<double> scale;

  /// w1[вхід][нейрон], w2[нейрон][вихід].
  final List<List<double>> w1;
  final List<double> b1;
  final List<List<double>> w2;
  final List<double> b2;

  /// Імовірність потрібного тону, нижче якої вважаємо його помилкою
  /// (носія так виправляємо даремно у 2% складів). 0: порогу нема.
  final double limit;

  /// Імовірність кожного тону; індекс 0 = тон 1.
  List<double> predict(List<double> x) {
    final h = List<double>.of(b1);
    for (var i = 0; i < x.length; i++) {
      final v = (x[i] - mean[i]) / scale[i];
      for (var j = 0; j < h.length; j++) {
        h[j] += v * w1[i][j];
      }
    }
    final o = List<double>.of(b2);
    for (var j = 0; j < h.length; j++) {
      final e = exp(2 * h[j].clamp(-20.0, 20.0));
      final t = (e - 1) / (e + 1);
      for (var k = 0; k < o.length; k++) {
        o[k] += t * w2[j][k];
      }
    }
    final top = o.reduce(max);
    final p = [for (final v in o) exp(v - top)];
    final s = p.reduce((a, b) => a + b);
    return [for (final v in p) v / s];
  }
}
