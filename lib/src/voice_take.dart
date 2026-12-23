import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'audio.dart';

/// Один запис голосу для всіх розділів: почати, дочекатися тиші після
/// мовлення (або кнопки, або кінця часу) і віддати файл.
///
/// Скасований запис (вихід з екрана, згортання, новий запис) завжди вимикає
/// мікрофон і стирає файл, у якому б місці його не перервали.
class VoiceTake {
  VoiceTake(this._audio);

  final AudioService _audio;

  /// Гучність, з якої вважаємо, що людина говорить (dBFS).
  static const speechLevel = -35;

  int _token = 0;
  Completer<void>? _stop;
  Future<String?>? _running;

  /// Пише голос. [silentTicks]: скільки десятих секунди тиші після мовлення
  /// закінчують запис. [onStarted]: мікрофон увімкнено, можна казати «Говори!».
  /// Повертає шлях до файлу або null, якщо запис скасовано чи не вдався.
  Future<String?> record({
    required Duration max,
    required int silentTicks,
    required VoidCallback onStarted,
  }) async {
    while (_running != null) {
      await cancel();
    }
    final run = _run(++_token, max, silentTicks, onStarted);
    _running = run;
    try {
      return await run;
    } finally {
      _running = null;
    }
  }

  /// Кнопка «Готово»: закінчити запис і залишити його.
  void finish() {
    final s = _stop;
    if (s != null && !s.isCompleted) s.complete();
  }

  /// Скасувати запис: мікрофон вимкнено, файл стерто.
  Future<void> cancel() async {
    _token++;
    finish();
    await _running;
  }

  Future<String?> _run(
    int token,
    Duration max,
    int silentTicks,
    VoidCallback onStarted,
  ) async {
    final stop = _stop = Completer<void>();
    StreamSubscription<dynamic>? amplitude;
    Timer? limit;
    bool stale() => token != _token || _audio.hidden.value;
    void onHidden() {
      if (_audio.hidden.value && token == _token) {
        _token++;
        finish();
      }
    }

    _audio.hidden.addListener(onHidden);
    try {
      await _audio.startRecording();
      if (stale()) {
        await _audio.discardRecording();
        return null;
      }
      onStarted();
      var heardSpeech = false;
      var silent = 0;
      amplitude = _audio.amplitude().listen((a) {
        if (a.current > speechLevel) {
          heardSpeech = true;
          silent = 0;
        } else if (heardSpeech && ++silent >= silentTicks) {
          finish();
        }
      });
      limit = Timer(max, finish);
      await stop.future;
      if (stale()) {
        await _audio.discardRecording();
        return null;
      }
      final path = await _audio.stopRecording();
      if (stale()) {
        await _audio.deleteLast();
        return null;
      }
      return path;
    } catch (_) {
      // Мікрофон зайнятий іншим застосунком або не ввімкнувся.
      try {
        await _audio.discardRecording();
      } catch (_) {}
      return null;
    } finally {
      _audio.hidden.removeListener(onHidden);
      limit?.cancel();
      unawaited(amplitude?.cancel());
    }
  }
}

/// Чи є дозвіл на мікрофон. Якщо нема, підказує, де його дати.
Future<bool> micAllowed(BuildContext context, AudioService audio) async {
  if (await audio.hasMicPermission()) return true;
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Дозвольте доступ до мікрофона в налаштуваннях.'),
      ),
    );
  }
  return false;
}

/// Захист від подвійного дотику: поки дія триває, і ще мить після її
/// початку, наступні дотики не рахуються.
class TapGuard {
  static const gap = Duration(milliseconds: 400);

  final _sinceTap = Stopwatch();
  bool _busy = false;

  Future<void> run(Future<void> Function() action) async {
    if (_busy || (_sinceTap.isRunning && _sinceTap.elapsed < gap)) return;
    _busy = true;
    _sinceTap
      ..reset()
      ..start();
    try {
      await action();
    } finally {
      _busy = false;
    }
  }
}
