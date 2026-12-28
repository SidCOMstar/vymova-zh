/// Гучність кімнати й голосу: коли людина говорить, а коли вже мовчить.
///
/// Числа в dBFS: 0 — найгучніше, що може записати телефон, -60 — майже тиша.
library;

import 'dart:math';

/// Підсумок перевірки мікрофона (mic_test_screen.dart).
class MicLevels {
  const MicLevels({required this.noise, required this.voice});

  final int noise;
  final int voice;

  /// Голос має бути помітно гучнішим за шум, інакше перевірка не вдалася.
  static const minGap = 8;
  bool get usable => voice - noise >= minGap;

  /// Гучність, з якої вважаємо, що людина говорить.
  double get threshold =>
      (noise + (voice - noise) * 0.4).clamp(-55, -12).toDouble();

  /// [silence] і [speech] — гучність кожні 100 мс. null, якщо чисел замало.
  static MicLevels? of(List<double> silence, List<double> speech) {
    // Перші миті мікрофон вмикається; -160 означає «ще нема звуку».
    final quiet = silence.skip(3).where((v) => v.isFinite && v > -100).toList()
      ..sort();
    final said = speech.where((v) => v.isFinite && v > -100).toList()..sort();
    if (silence.length < 10 || said.length < 5) return null;
    // Телефон, що глушить тишу до нуля, показує -160: шуму нема.
    final noise = quiet.isEmpty ? -70.0 : quiet[(quiet.length * 0.8).floor()];
    // Чверть найгучніших миттєвостей: голос, а не паузи між словами.
    final loud = said.sublist((said.length * 0.75).floor());
    final voice = loud[loud.length ~/ 2];
    return MicLevels(noise: noise.round(), voice: voice.round());
  }
}

/// Слухає гучність запису і каже, коли людина договорила.
///
/// Працює і без перевірки мікрофона: тихий голос помічає, коли він став
/// гучнішим за кімнату, а кінець мовлення рахує від найгучнішої миті, тож
/// запис зупиняється і в шумі.
class SpeechGate {
  SpeechGate({required this.silentTicks, MicLevels? mic})
    : _start = mic != null && mic.usable ? mic.threshold : defaultStart;

  static const defaultStart = -35.0;

  /// Тихіше за це мовленням не вважаємо, якщо мікрофон не перевірено.
  static const _floor = -50.0;

  /// На скільки тихішою за найгучнішу мить має стати тиша.
  static const _drop = 18.0;

  final int silentTicks;
  final double _start;

  double _noise = 0;
  double _peak = -160;
  double _base = 0;
  bool _heard = false;
  int _silent = 0;
  int _mute = 0;

  /// Чергова гучність. true = людина договорила, запис можна закінчити.
  bool add(double db) {
    if (!db.isFinite) return false;
    if (!_heard) {
      if (db > _start) {
        _heard = true;
        _base = _start;
      } else if (db > _floor && db > _noise + 15) {
        // Діє й після перевірки: кімната могла стати тихішою за ту, де її
        // робили.
        _heard = true;
        _base = _floor;
      }
      // Одне -160 — мікрофон ще вмикається, кілька поспіль — телефон сам
      // глушить тишу.
      _mute = db > -100 ? 0 : _mute + 1;
      if (db > -100 || _mute > 3) _noise = min(_noise, max(db, -100));
      _peak = db;
      return false;
    }
    _peak = max(_peak, db);
    if (db > max(_base, _peak - _drop)) {
      _silent = 0;
      return false;
    }
    return ++_silent >= silentTicks;
  }
}
