import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as so;

import 'pinyin.dart';
import 'progress.dart';
import 'pron_score.dart';
import 'tone.dart';
import 'tone_model.dart';
import 'voice_profile.dart';

/// Офлайн-перевірка вимови: склади слухає розпізнавач sherpa-onnx
/// (китайська модель Zipformer CTC, ~26 МБ, assets/asr), тони — tone.dart.
///
/// Усе працює на телефоні, без інтернету. Запис нікуди не передається.
class PronunciationChecker {
  static const _files = ['model.int8.onnx', 'tokens.txt'];

  /// Звідси беремо діапазон голосу і тут його уточнюємо.
  Progress? progress;

  so.OnlineRecognizer? _recognizer;
  Future<bool>? _loading;

  /// Дані останнього запису для діагностики (Налаштування).
  String lastInfo = 'Ще не було запису';

  /// Завантажує модель у фоні. Безпечно викликати кілька разів.
  Future<bool> warmUp() => _loading ??= _load();

  Future<bool> _load() async {
    try {
      so.initBindings();
      final dir = Directory(
        '${(await getApplicationSupportDirectory()).path}/asr',
      );
      await dir.create(recursive: true);
      final paths = <String, String>{
        for (final f in _files) f: await _copyAsset('assets/asr/$f', dir),
      };
      _recognizer = so.OnlineRecognizer(
        so.OnlineRecognizerConfig(
          model: so.OnlineModelConfig(
            zipformer2Ctc: so.OnlineZipformer2CtcModelConfig(
              model: paths['model.int8.onnx']!,
            ),
            tokens: paths['tokens.txt']!,
            numThreads: 2,
            debug: false,
          ),
          enableEndpoint: false,
        ),
      );
      return true;
    } catch (_) {
      // Нема моделі (локальна збірка без tools/get_asr_model.sh) або
      // телефон її не потягнув: просто працюємо без підказки.
      return false;
    }
  }

  /// Модель має бути звичайним файлом: копіюємо з assets один раз.
  Future<String> _copyAsset(String asset, Directory dir) async {
    final data = await rootBundle.load(asset);
    final file = File('${dir.path}/${asset.split('/').last}');
    if (!await file.exists() || await file.length() != data.lengthInBytes) {
      await file.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
    }
    return file.path;
  }

  /// Розпізнає запис [wavPath] і порівнює з [zh] / [pinyin].
  /// У слові з одного чи двох складів перевіряє ще й тони.
  /// Повертає null, якщо перевірка недоступна.
  Future<PronResult?> check(String wavPath, String zh, String pinyin) async {
    if (!await warmUp()) return null;
    final recognizer = _recognizer!;
    final address = recognizer.ptr.address;
    final config = recognizer.config;
    try {
      // Розпізнавання займає частку секунди, але робимо його не в
      // головному потоці, щоб інтерфейс не підвисав.
      final (heard, contour, info) = await Isolate.run(() {
        so.initBindings();
        final r = so.OnlineRecognizer.fromPtr(
          ptr: Pointer.fromAddress(address),
          config: config,
        );
        final audio = loadSamples(wavPath);
        if (audio == null) return ('', null, 'Порожній запис');
        return (
          decodeSamples(r, audio),
          toneContour(trackPitch(audio.samples, audio.sampleRate)),
          audio.info,
        );
      });
      final (chars, plain) = withoutErhua(zh, pinyin);
      final result = scorePronunciation(
        plain,
        plain == pinyin ? heard : heard.replaceAll('儿', ''),
      );
      final tones = judgeWord(chars, plain, contour, voice: progress?.voice);
      // Слово впізнали, отже це справді голос учня: уточнюємо діапазон.
      if (tones.isNotEmpty && result.score >= 60) {
        await progress?.addVoiceWord(contour!);
      }
      lastInfo =
          '$info. Почуто: «$heard»'
          '${tones.isEmpty ? '' : ', тони: ${tones.map((t) => t.heard).join(' ')}'}';
      return result.withTones(tones, tones.isEmpty ? null : contour?.pitch);
    } catch (_) {
      return null;
    }
  }

  /// Лише тон одного складу (розділ «Піньїнь і тони»). null, якщо голосу
  /// замало. Розпізнавач тут не потрібен.
  Future<PronResult?> checkTone(String wavPath, String syllable) async {
    try {
      so.initBindings();
      final (result, contour) = await Isolate.run(() {
        so.initBindings();
        final audio = loadSamples(wavPath);
        if (audio == null) return (null, null);
        final c = toneContour(trackPitch(audio.samples, audio.sampleRate));
        final tones = judgeWord('', syllable, c);
        if (tones.isEmpty) return (null, null);
        final r = PronResult(
          heard: '',
          score: tones.first.wrong ? 50 : 100,
          tones: tones,
          contour: c!.pitch,
        );
        return (r, c);
      });
      if (contour != null) await progress?.addVoiceWord(contour);
      return result;
    } catch (_) {
      return null;
    }
  }
}

/// Тони слова з одного чи двох складів. Довші слова й речення поки
/// не перевіряємо: порожній список.
/// [voice]: діапазон голосу учня; з ним слова з двох складів перевіряємо точніше.
List<ToneCheck> judgeWord(
  String zh,
  String pinyin,
  ToneContour? contour, {
  VoiceProfile? voice,
}) {
  if (contour == null) return const [];
  final expected = zh.isEmpty
      ? syllables(pinyin).map(toneOf).toList()
      : spokenTones(zh, pinyin);
  final nets = switch (expected.length) {
    1 => const [toneNetSingle],
    2 when voice != null => const [toneNetFirstVoice, toneNetSecondVoice],
    2 => const [toneNetFirst, toneNetSecond],
    _ => const <ToneNet>[],
  };
  final x = [
    ...contour.features,
    if (nets.length == 2 && voice != null) ...voice.features(contour),
  ];
  return [
    for (var i = 0; i < nets.length; i++)
      judgeTone(expected[i], nets[i].predict(x), limit: nets[i].limit),
  ];
}

/// Що почули в тесті голосу.
class VoiceSample {
  const VoiceSample(this.contour, this.quiet);

  final ToneContour contour;

  /// На скільки дБ голос гучніший за тишу в кімнаті.
  final double quiet;

  bool get noisy => quiet < 15;
}

/// Висота голосу в записі тесту. null, якщо голосу замало.
Future<VoiceSample?> measureVoice(String wavPath) async {
  try {
    so.initBindings();
    return await Isolate.run(() {
      so.initBindings();
      final audio = loadSamples(wavPath);
      return audio == null
          ? null
          : voiceSample(audio.samples, audio.sampleRate);
    });
  } catch (_) {
    return null;
  }
}

/// [x]: запис із тишею по краях, як після [loadSamples].
VoiceSample? voiceSample(Float32List x, int rate) {
  final track = trackPitch(x, rate);
  final c = toneContour(track);
  if (c == null) return null;
  // Доточену тишу (рівно нуль) не рахуємо, лише справжній шум кімнати.
  // Беремо найтихіші 0,1 с: пауза є хоча б перед першим словом.
  final room = track.db.where((d) => d > -80).toList()..sort();
  return VoiceSample(c, -room[min(10, room.length - 1)]);
}

/// Запис, готовий для розпізнавача.
class LoadedAudio {
  LoadedAudio(this.samples, this.sampleRate, this.info);

  final Float32List samples;
  final int sampleRate;

  /// «16000 Гц, 1.2 с, гучність 35%» для діагностики.
  final String info;
}

/// Підсилення тихого запису. Гучність голосу беремо за шостим із найгучніших
/// вікон по 20 мс: клац чи стук займає одне-два вікна і не заважає, а
/// довга тиша перед словом нічого не змінює.
double recordingGain(Float32List s, int rate) {
  final size = max(1, rate ~/ 50);
  final peaks = <double>[];
  for (var i = 0; i + size <= s.length; i += size) {
    var p = 0.0;
    for (var j = i; j < i + size; j++) {
      p = max(p, s[j].abs());
    }
    peaks.add(p);
  }
  if (peaks.isEmpty) return 1;
  peaks.sort();
  final level = peaks[max(0, peaks.length - 6)];
  return (0.5 / max(level, 1e-4)).clamp(1.0, 30.0);
}

/// Підсилений клац не вилітає за межі: усе вище 0,8 плавно стискається.
double softLimit(double v) {
  final a = v.abs();
  if (a <= 0.8) return v;
  final t = exp(-2 * (a - 0.8) / 0.2);
  return v.sign * (0.8 + 0.2 * (1 - t) / (1 + t));
}

/// Читає wav і підсилює тихий запис до однакової гучності. null, якщо
/// запис порожній. Частоту беремо з файлу: деякі телефони (Samsung)
/// можуть записати не 16 кГц, а розпізнавач сам перетворить частоту.
LoadedAudio? loadSamples(String wavPath) {
  final wave = so.readWave(wavPath);
  final s = wave.samples;
  final rate = wave.sampleRate;
  if (s.isEmpty || rate <= 0) return null;
  var peak = 0.0;
  for (final v in s) {
    final a = v.abs();
    if (a > peak) peak = a;
  }
  final gain = recordingGain(s, rate);
  // Тиша на краях (0,25 с і 1 с): без неї модель ковтає короткі слова.
  final pre = rate ~/ 4;
  final out = Float32List(s.length + pre * 5);
  for (var i = 0; i < s.length; i++) {
    out[pre + i] = softLimit(s[i] * gain);
  }
  final info =
      '$rate Гц, ${(s.length / rate).toStringAsFixed(1)} с, '
      'гучність ${(peak * 100).round()}%';
  return LoadedAudio(out, rate, info);
}

String decodeSamples(so.OnlineRecognizer r, LoadedAudio audio) {
  final stream = r.createStream();
  stream.acceptWaveform(samples: audio.samples, sampleRate: audio.sampleRate);
  stream.inputFinished();
  while (r.isReady(stream)) {
    r.decode(stream);
  }
  final text = r.getResult(stream).text;
  stream.free();
  return text;
}
