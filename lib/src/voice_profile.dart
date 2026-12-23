/// Діапазон голосу людини.
///
/// Сама лінія тону не каже, високо це чи низько: високий рівний тон у
/// чоловіка нижчий за низький тон у жінки. Тест голосу перед навчанням
/// (voice_test_screen.dart) дає перші слова, далі профіль уточнюють слова з
/// уроків: старі поступово витісняються.
library;

import 'dart:math';

import 'tone.dart';

class VoiceProfile {
  const VoiceProfile(this.low, this.mid, this.high);

  /// Висота у півтонах від 100 Гц: 10%, 50% і 90% звуків людини.
  final double low;
  final double mid;
  final double high;

  /// Скільки останніх слів пам'ятаємо і скільки треба, щоб профілю вірити.
  static const keep = 20;
  static const enough = 6;

  /// [words]: криві слів, півтони від 100 Гц. null, якщо слів замало.
  static VoiceProfile? of(List<List<double>> words) {
    if (words.length < enough) return null;
    final all = [for (final w in words) ...w]..sort();
    return VoiceProfile(
      percentile(all, .1),
      percentile(all, .5),
      percentile(all, .9),
    );
  }

  /// Де слово лежить у діапазоні: додаткові ознаки для toneNet…Voice.
  /// Рахувати так само, як voice() у tools/tones/train.py.
  List<double> features(ToneContour c) {
    final span = (high - low).clamp(4.0, 16.0);
    final level = c.mean - mid;
    return [level, level / span * 8, span];
  }
}

/// [sorted] упорядкований за зростанням.
double percentile(List<double> sorted, double p) {
  final x = p * (sorted.length - 1);
  final i = x.floor();
  final j = min(i + 1, sorted.length - 1);
  return sorted[i] + (sorted[j] - sorted[i]) * (x - i);
}

const _notes = [
  'до', 'до♯', 'ре', 'ре♯', 'мі', 'фа', 'фа♯', 'соль', 'соль♯', 'ля', //
  'ля♯', 'сі',
];
const _octaves = {
  2: 'великої',
  3: 'малої',
  4: 'першої',
  5: 'другої',
  6: 'третьої',
};

/// Назва ноти: «ля малої октави». [semitones] від 100 Гц.
String noteName(double semitones) {
  final midi = (69 + 12 * log(100 / 440) / ln2 + semitones).round();
  final octave = _octaves[midi ~/ 12 - 1];
  return '${_notes[midi % 12]}${octave == null ? '' : ' $octave октави'}';
}
