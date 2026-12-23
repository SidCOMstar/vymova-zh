import 'dart:convert';

import 'package:flutter/services.dart';

import 'edition.dart';
import 'progress.dart';

/// Файл не від Vymova, пошкоджений або від іншої мови.
class BackupException implements Exception {
  const BackupException(this.message);

  /// Пояснення українською для користувача.
  final String message;

  @override
  String toString() => message;
}

/// Прогрес у файлі: слова, тести, статистика, налаштування. Записів голосу
/// там нема. Файл читається як текст (JSON).
class Backup {
  const Backup(this.saved, this.data);

  final DateTime saved;
  final Map<String, Object> data;

  static const _app = 'vymova';
  static const _format = 1;

  static const _language = 'zh';

  static String fileName(DateTime now) =>
      '${appName.toLowerCase().replaceAll(' ', '-')}-'
      '${Progress.dayKey(now)}.json';

  static String encode(Progress p, DateTime now) => jsonEncode({
    'app': _app,
    'format': _format,
    'language': _language,
    'saved': now.toIso8601String(),
    'data': p.exportData(),
  });

  /// Перевіряє файл. Чужі чи зіпсовані значення не проходять, щоб
  /// застосунок не падав від них потім.
  static Backup decode(String text) {
    final Object? raw;
    try {
      raw = jsonDecode(text);
    } on FormatException {
      throw const BackupException('Це не файл прогресу Vymova.');
    }
    if (raw is! Map<String, dynamic> || raw['app'] != _app) {
      throw const BackupException('Це не файл прогресу Vymova.');
    }
    final format = raw['format'];
    if (format is! int || format > _format) {
      throw const BackupException(
        'Файл створено новішою версією. Спершу онови застосунок.',
      );
    }
    if (raw['language'] != _language) {
      throw const BackupException(
        'Це прогрес з іншої мови. Тут потрібен файл, де $langName мова.',
      );
    }
    final saved = DateTime.tryParse('${raw['saved']}');
    final data = raw['data'];
    if (saved == null || data is! Map<String, dynamic>) {
      throw const BackupException('Файл прогресу пошкоджено.');
    }
    final clean = <String, Object>{};
    for (final MapEntry(:key, :value) in data.entries) {
      final v = Progress.validValue(key, value);
      if (v != null) clean[key] = v;
    }
    return Backup(saved, clean);
  }

  /// Скільки слів почато чи вивчено у файлі.
  int get words => data.keys
      .where(
        (k) =>
            k.startsWith('due_') &&
            !k.startsWith('due_${Progress.writingPrefix}'),
      )
      .length;
}

/// Системні вікна «Зберегти файл» і «Відкрити файл» (MainActivity.kt).
class BackupFiles {
  static const _channel = MethodChannel('vymova/backup');

  /// false, якщо людина передумала.
  static Future<bool> save(String name, String text) async =>
      await _channel.invokeMethod<bool>('save', {'name': name, 'text': text}) ??
      false;

  /// null, якщо людина передумала.
  static Future<String?> open() => _channel.invokeMethod<String>('open');

  static Future<void> replaceInts(
    List<String> remove,
    Map<String, int> ints,
  ) async {
    final ok = await _channel.invokeMethod<bool>('replaceInts', {
      'remove': remove,
      'ints': ints,
    });
    if (ok != true) throw PlatformException(code: 'prefs');
  }
}
