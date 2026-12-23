import 'package:material_ui/material_ui.dart';

import 'progress.dart';

/// Рахує хвилини тренування для статистики: скільки часу відкритий екран
/// тренування, поки застосунок на екрані. Довгі паузи не рахуються.
mixin StudyTime<T extends StatefulWidget> on State<T> {
  /// Прогрес, куди записуємо час (null = не рахувати).
  Progress? get studyProgress;

  /// Один безперервний шматок не довший за це: якщо телефон лежить
  /// з відкритим екраном, час не накручується.
  static const maxChunk = Duration(minutes: 15);

  final Stopwatch _watch = Stopwatch();
  AppLifecycleListener? _listener;

  @override
  void initState() {
    super.initState();
    _watch.start();
    _listener = AppLifecycleListener(onHide: _flush, onShow: _watch.start);
  }

  void _flush() {
    _watch.stop();
    var secs = _watch.elapsed.inSeconds;
    if (secs > maxChunk.inSeconds) secs = maxChunk.inSeconds;
    _watch.reset();
    if (secs > 0) studyProgress?.addStudyTime(secs);
  }

  @override
  void dispose() {
    _flush();
    _listener?.dispose();
    super.dispose();
  }
}
