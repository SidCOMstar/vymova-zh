import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'audio.dart';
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

/// Тест голосу перед навчанням: пояснення, ноти, шість слів, підсумок.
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
  static const _intro = -1;
  static const _scale = 0;
  static final _done = voiceTasks.length + 1;

  int _step = _intro;
  _Rec _rec = _Rec.idle;
  VoiceSample? _last;
  bool _tooQuiet = false;
  VoiceSample? _notes;
  final _words = <int, VoiceSample>{};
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
    final scale = _step == _scale;
    final path = await _take.record(
      max: Duration(seconds: scale ? 14 : 5),
      // Між нотами люди набирають повітря: чекаємо довше.
      silentTicks: scale ? 18 : 10,
      onStarted: () => setState(() {
        _rec = _Rec.recording;
        _last = null;
        _tooQuiet = false;
      }),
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
      if (s == null) return;
      if (scale) {
        _notes = s;
      } else {
        _words[_step - 1] = s;
      }
    });
  }

  Future<void> _example(String name) async {
    if (_rec != _Rec.idle) return;
    await widget.audio.speakReference(
      '',
      asset: 'assets/audio/notes_$name.ogg',
    );
  }

  Future<void> _next() => _taps.run(() async {
    await widget.audio.stopAll();
    if (!mounted) return;
    if (_step + 1 == _done) {
      await widget.progress.setVoiceWords([
        for (final s in _words.values) s.contour.absolute,
      ]);
      await widget.progress.setVoiceAsked();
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

  void _again() => setState(() {
    _step = _scale;
    _last = null;
    _notes = null;
    _words.clear();
  });

  @override
  Widget build(BuildContext context) {
    final title = switch (_step) {
      _intro => 'Тест голосу',
      _scale => 'Ноти',
      _ when _step == _done => 'Готово',
      _ => 'Слово $_step з ${voiceTasks.length}',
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
                  _scale => _scaleStep(context),
                  _ when _step == _done => _result(context),
                  _ => _wordStep(context, voiceTasks[_step - 1]),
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
    if (_step == _intro) {
      return [
        FilledButton(onPressed: _next, child: const Text('Почати')),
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
      if (_step == _scale && _last == null && _rec == _Rec.idle)
        TextButton(
          onPressed: _next,
          child: const Text('Не співаю, одразу до слів'),
        ),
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
        'точніше перевірятиме тони.',
        style: theme.bodyLarge,
      ),
      gap,
      const ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.music_note),
        title: Text('Ноти від до до сі'),
        subtitle: Text('Гарно співати не треба'),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.record_voice_over),
        title: Text('${voiceTasks.length} коротких слів'),
        subtitle: const Text('Звичайно, високо й низько'),
      ),
      const ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.lock_outline),
        title: Text('Приблизно дві хвилини, без інтернету'),
        subtitle: Text('Записи стираються, лишаються тільки числа: висота'),
      ),
      Text('Знайди тихе місце і говори як завжди.', style: theme.bodyMedium),
    ];
  }

  List<Widget> _scaleStep(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return [
      Text('до ре мі фа соль ля сі', style: theme.headlineSmall),
      const SizedBox(height: 12),
      Text(
        'Почни з найнижчої зручної ноти й підіймайся. Тягни кожну ноту. '
        'Якщо не певен, послухай приклад для нижчого чи вищого голосу.',
        style: theme.bodyLarge,
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        children: [
          for (final (name, label) in const [
            ('low', 'Нижчий голос'),
            ('high', 'Вищий голос'),
          ])
            OutlinedButton.icon(
              onPressed: _rec == _Rec.idle ? () => _example(name) : null,
              icon: const Icon(Icons.volume_up),
              label: Text(label),
            ),
        ],
      ),
      ..._feedback(context, (s) {
        final span = 'Від ${noteName(s.low)} до ${noteName(s.high)}.';
        return s.high - s.low < 5
            ? '$span Ноти вийшли майже однакові. Можна спробувати ще раз, '
                  'від найнижчої до найвищої.'
            : '$span Мікрофон добре чує твій голос.';
      }),
    ];
  }

  List<Widget> _wordStep(BuildContext context, VoiceTask task) {
    final theme = Theme.of(context).textTheme;
    return [
      const SizedBox(height: 16),
      Text(task.say, textAlign: TextAlign.center, style: theme.displaySmall),
      const SizedBox(height: 16),
      Text(task.how, textAlign: TextAlign.center, style: theme.titleMedium),
      ..._feedback(context, (_) => 'Записано. Так рухався твій голос.'),
    ];
  }

  List<Widget> _feedback(
    BuildContext context,
    String Function(VoiceSample) text,
  ) {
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
        Text(text(s), textAlign: TextAlign.center),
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
    final notes = _notes;
    Widget row(IconData icon, String name, double st) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(name),
      trailing: Text(noteName(st), style: theme.bodyLarge),
    );
    return [
      Text('Голос запам\'ятовано', style: theme.headlineSmall),
      const SizedBox(height: 12),
      row(Icons.arrow_upward, 'Високо', v.high),
      row(Icons.remove, 'Звичайно', v.mid),
      row(Icons.arrow_downward, 'Низько', v.low),
      if (notes != null) row(Icons.music_note, 'Найвища нота', notes.high),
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
