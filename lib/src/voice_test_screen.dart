import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'audio.dart';
import 'mic_levels.dart';
import 'progress.dart';
import 'pronunciation.dart';
import 'tone_graph.dart';
import 'voice_profile.dart';
import 'voice_take.dart';

/// Що сказати в тесті. Українські вигуки мають ту саму мелодію, що й
/// китайські тони, тож за шість записів чуємо весь робочий діапазон.
class VoiceTask {
  const VoiceTask(this.say, this.how);

  final String say;
  final String how;
}

const voiceTasks = [
  VoiceTask('мама', 'Звичайним голосом, як завжди.'),
  VoiceTask('добрий день', 'Теж звичайним голосом.'),
  VoiceTask('а-а-а', 'Високо і рівно, наче показуєш горло лікарю.'),
  VoiceTask('ну-у-у', 'Низько і спокійно, наче сумніваєшся.'),
  VoiceTask('га?', 'Знизу вгору, наче перепитуєш.'),
  VoiceTask('так!', 'Згори вниз, коротко й рішуче.'),
];

/// Які записи мають бути високим і низьким: за ними бачимо, чи вдався тест.
const _highTask = 2;
const _lowTask = 3;

/// Слова звичайним голосом: за ними міряємо гучність (mic_levels.dart).
const _usualTasks = [0, 1];

/// Тест голосу перед навчанням: пояснення, дві секунди тиші, шість слів,
/// підсумок.
class VoiceTestScreen extends StatefulWidget {
  const VoiceTestScreen({
    super.key,
    required this.audio,
    required this.progress,
    this.measure = measureVoice,
  });

  final AudioService audio;
  final Progress progress;

  /// Вимірює запис (у тестах підміняємо).
  final Future<VoiceSample?> Function(String path) measure;

  @override
  State<VoiceTestScreen> createState() => _VoiceTestScreenState();
}

enum _Rec { idle, recording, measuring }

class _VoiceTestScreenState extends State<VoiceTestScreen> {
  static const _intro = -2;
  static const _silence = -1;
  static final _done = voiceTasks.length;

  int _step = _intro;
  _Rec _rec = _Rec.idle;
  VoiceSample? _last;
  bool _tooQuiet = false;
  final _words = <int, VoiceSample>{};

  /// Гучність тиші в кімнаті й кожного слова.
  var _room = <double>[];
  final _levels = <int, List<double>>{};
  late final _take = VoiceTake(widget.audio);
  final _taps = TapGuard();

  @override
  void dispose() {
    _take.cancel();
    widget.audio.stopAll();
    widget.audio.deleteLast();
    super.dispose();
  }

  Future<void> _record() async {
    if (_rec == _Rec.recording) {
      _take.finish();
      return;
    }
    if (_rec != _Rec.idle) return;
    if (!await micAllowed(context, widget.audio)) return;
    if (!mounted) return;
    final levels = <double>[];
    final path = await _take.record(
      max: const Duration(seconds: 5),
      silentTicks: 10,
      onStarted: () => setState(() {
        _rec = _Rec.recording;
        _last = null;
        _tooQuiet = false;
      }),
      onLevel: levels.add,
    );
    if (!mounted) return;
    if (path == null) {
      setState(() => _rec = _Rec.idle);
      return;
    }
    setState(() => _rec = _Rec.measuring);
    final s = await widget.measure(path);
    await widget.audio.deleteLast();
    if (!mounted) return;
    setState(() {
      _rec = _Rec.idle;
      _last = s;
      _tooQuiet = s == null;
      if (s != null) {
        _words[_step] = s;
        _levels[_step] = levels;
      }
    });
  }

  /// Дві секунди тиші: як шумить у кімнаті.
  Future<void> _start() => _taps.run(() async {
    await widget.audio.stopAll();
    if (!mounted || !await micAllowed(context, widget.audio)) return;
    if (!mounted) return;
    final room = <double>[];
    final path = await _take.record(
      max: const Duration(milliseconds: 2500),
      silentTicks: 1000,
      onStarted: () => setState(() => _step = _silence),
      onLevel: room.add,
    );
    await widget.audio.deleteLast();
    if (!mounted) return;
    setState(() {
      _room = room;
      _step = path == null ? _intro : 0;
    });
  });

  Future<void> _saveMic() async {
    final mic = MicLevels.of(_room, [
      for (final i in _usualTasks) ...?_levels[i],
    ]);
    if (mic == null || !mic.usable) return;
    await widget.progress.setMic(mic);
    widget.audio.mic = mic;
  }

  Future<void> _next() => _taps.run(() async {
    await widget.audio.stopAll();
    if (!mounted) return;
    if (_step + 1 == _done) {
      await widget.progress.setVoiceWords([
        for (final s in _words.values) s.contour.absolute,
      ]);
      await widget.progress.setVoiceAsked();
      await _saveMic();
      if (!mounted) return;
    }
    setState(() {
      _step++;
      _last = null;
      _tooQuiet = false;
    });
  });

  Future<void> _later() async {
    await widget.progress.setVoiceAsked();
    if (mounted) Navigator.pop(context);
  }

  void _again() {
    setState(() {
      _step = _intro;
      _last = null;
      _words.clear();
      _levels.clear();
    });
    _start();
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_step) {
      _intro || _silence => 'Тест голосу',
      _ when _step == _done => 'Готово',
      _ => 'Слово ${_step + 1} з ${voiceTasks.length}',
    };
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: switch (_step) {
                  _intro => _introText(context),
                  _silence => _silenceText(context),
                  _ when _step == _done => _result(context),
                  _ => _wordStep(context, voiceTasks[_step]),
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _buttons(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buttons(BuildContext context) {
    if (_step == _silence) return const [];
    if (_step == _intro) {
      return [
        FilledButton(onPressed: _start, child: const Text('Почати')),
        TextButton(onPressed: _later, child: const Text('Пізніше')),
      ];
    }
    if (_step == _done) {
      return [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('До навчання'),
        ),
        TextButton(onPressed: _again, child: const Text('Пройти ще раз')),
      ];
    }
    final recording = _rec == _Rec.recording;
    final mic = Icon(recording ? Icons.stop : Icons.mic);
    final label = Text(
      recording
          ? 'Готово'
          : _rec == _Rec.measuring
          ? 'Слухаю…'
          : _last == null
          ? 'Записати'
          : 'Записати ще раз',
    );
    final onRecord = _rec == _Rec.measuring ? null : _record;
    return [
      if (_last == null)
        FilledButton.icon(
          onPressed: onRecord,
          style: recording
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                )
              : null,
          icon: mic,
          label: label,
        )
      else ...[
        FilledButton(onPressed: _next, child: const Text('Далі')),
        TextButton.icon(onPressed: onRecord, icon: mic, label: label),
      ],
    ];
  }

  List<Widget> _introText(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    const gap = SizedBox(height: 12);
    return [
      Text('Познайомимося з твоїм голосом', style: theme.headlineSmall),
      gap,
      Text(
        'У китайській висота голосу змінює слово: mā — мама, mǎ — кінь. '
        'Але «високо» у кожного своє: високий голос чоловіка нижчий за '
        'низький голос жінки.',
        style: theme.bodyLarge,
      ),
      gap,
      Text(
        'Тест покаже застосунку, де високо і де низько саме в тебе. Тоді він '
        'точніше перевірятиме тони, а запис сам зупинятиметься навіть там, '
        'де шумно.',
        style: theme.bodyLarge,
      ),
      gap,
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.record_voice_over),
        title: Text('Дві секунди тиші й ${voiceTasks.length} коротких слів'),
        subtitle: const Text('Звичайно, високо й низько'),
      ),
      const ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.lock_outline),
        title: Text('Приблизно хвилина, без інтернету'),
        subtitle: Text('Записи стираються, лишаються числа: висота й гучність'),
      ),
      Text('Знайди тихе місце і говори як завжди.', style: theme.bodyMedium),
    ];
  }

  List<Widget> _silenceText(BuildContext context) {
    final theme = Theme.of(context);
    return [
      const SizedBox(height: 32),
      Icon(
        Icons.volume_off_outlined,
        size: 56,
        color: theme.colorScheme.primary,
      ),
      const SizedBox(height: 24),
      Text(
        'Помовч дві секунди',
        textAlign: TextAlign.center,
        style: theme.textTheme.headlineSmall,
      ),
      const SizedBox(height: 12),
      Text(
        'Слухаю, як шумить у кімнаті.',
        textAlign: TextAlign.center,
        style: theme.textTheme.titleMedium,
      ),
      const SizedBox(height: 32),
      const LinearProgressIndicator(),
    ];
  }

  List<Widget> _wordStep(BuildContext context, VoiceTask task) {
    final theme = Theme.of(context).textTheme;
    return [
      const SizedBox(height: 16),
      Text(task.say, textAlign: TextAlign.center, style: theme.displaySmall),
      const SizedBox(height: 16),
      Text(task.how, textAlign: TextAlign.center, style: theme.titleMedium),
      ..._feedback(),
    ];
  }

  List<Widget> _feedback() {
    final s = _last;
    return [
      const SizedBox(height: 20),
      if (_rec == _Rec.recording)
        const Text(
          'Говори! Запис зупиниться сам після паузи.',
          textAlign: TextAlign.center,
        ),
      if (_tooQuiet)
        const Text(
          'Голосу замало. Скажи довше й голосніше.',
          textAlign: TextAlign.center,
        ),
      if (s != null) ...[
        ToneGraph(mine: s.contour.pitch, height: 96),
        const SizedBox(height: 12),
        const Text(
          'Записано. Так рухався твій голос.',
          textAlign: TextAlign.center,
        ),
        if (s.noisy) ...[
          const SizedBox(height: 8),
          const Text(
            'Навколо шумно. Підійди ближче до телефону або знайди тихше місце, '
            'тоді перевірка буде точнішою.',
            textAlign: TextAlign.center,
          ),
        ],
      ],
    ];
  }

  List<Widget> _result(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final v = widget.progress.voice;
    if (v == null) return const [SizedBox()];
    final high = _words[_highTask]!.contour.mean;
    final low = _words[_lowTask]!.contour.mean;
    Widget row(IconData icon, String name, double st) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(name),
      trailing: Text(hertz(st), style: theme.bodyLarge),
    );
    return [
      Text('Голос запам\'ятовано', style: theme.headlineSmall),
      const SizedBox(height: 12),
      row(Icons.arrow_upward, 'Високо', v.high),
      row(Icons.remove, 'Звичайно', v.mid),
      row(Icons.arrow_downward, 'Низько', v.low),
      const SizedBox(height: 12),
      Text(
        high - low < 3
            ? 'Високе «а-а-а» і низьке «ну-у-у» вийшли майже на одній висоті. '
                  'У китайській різниця має бути виразною, тож краще пройди '
                  'тест ще раз і перебільшуй.'
            : 'Тепер тони перевіряються відносно твого голосу. Далі застосунок '
                  'сам уточнюватиме його з кожним словом.',
        style: theme.bodyLarge,
      ),
      const SizedBox(height: 12),
      Text(
        'Новий телефон або застуда? Пройди тест ще раз у налаштуваннях.',
        style: theme.bodyMedium,
      ),
    ];
  }
}
