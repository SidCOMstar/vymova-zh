import 'dart:async';

import 'package:record/record.dart';
import 'package:vymova_zh/src/audio.dart';

/// AudioService без телефону: кожен виклик триває 20 мс, як справжній.
class FakeAudio extends AudioService {
  bool recording = false;
  String? _last;
  int _count = 0;

  /// Файли голосу, які ще лежать на «телефоні».
  final files = <String>{};
  final spoken = <String>[];

  Future<void> _call() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  @override
  Future<bool> hasMicPermission() async {
    await _call();
    return true;
  }

  @override
  Future<void> speakReference(String text, {String? asset}) {
    spoken.add(text);
    return _call();
  }

  @override
  Future<void> startRecording() async {
    await deleteLast();
    await _call();
    recording = true;
    files.add('rec${++_count}');
  }

  @override
  Future<String?> stopRecording() async {
    await _call();
    if (!recording) return null;
    recording = false;
    return _last = 'rec$_count';
  }

  @override
  Future<void> discardRecording() async {
    if (recording) {
      await stopRecording();
    }
    await deleteLast();
  }

  // onCancel з async: інакше await cancel() не завершується у тестовому часі.
  @override
  Stream<Amplitude> amplitude() =>
      StreamController<Amplitude>(onCancel: () async {}).stream;

  @override
  Future<void> stopAll() => _call();

  @override
  Future<void> playLast() => _call();

  @override
  Future<void> playMineThenReference(String text, {String? asset}) => _call();

  @override
  Future<void> deleteLast() async {
    final last = _last;
    _last = null;
    if (last != null) files.remove(last);
  }
}
