import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'themes.dart';

import 'audio.dart';
import 'hanzi_text.dart' show toneColor;
import 'lesson.dart' show HeardLine;
import 'letters.dart';
import 'pinyin.dart';
import 'progress.dart';
import 'pron_score.dart';
import 'study_time.dart';
import 'tone_graph.dart' show ToneLine;
import 'tone_refs.dart';
import 'voice_take.dart';

/// Розділ «Піньїнь і тони»: з нього краще почати.
class LettersScreen extends StatefulWidget {
  const LettersScreen({super.key, required this.audio, required this.progress});

  final AudioService audio;
  final Progress progress;

  @override
  State<LettersScreen> createState() => _LettersScreenState();
}

class _LettersScreenState extends State<LettersScreen> {
  int get _nextIndex {
    final done = widget.progress.lettersDone;
    final i = letters.indexWhere((l) => !done.contains(l.char));
    return i < 0 ? 0 : i;
  }

  Future<void> _open(int index) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => LetterScreen(
          index: index,
          audio: widget.audio,
          progress: widget.progress,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final done = widget.progress.lettersDone;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('Піньїнь і тони · ${done.length}/${letters.length}'),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                'Піньїнь — запис китайських звуків латинкою. Позначка над '
                'голосною — тон. Той самий склад з іншим тоном — інше слово, '
                'тож почни з тонів.',
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (var i = 0; i < letters.length; i++)
                    ListTile(
                      leading: Icon(
                        done.contains(letters[i].char)
                            ? Icons.check_circle
                            : Icons.circle_outlined,
                        color: done.contains(letters[i].char)
                            ? goodColor(context)
                            : null,
                      ),
                      title: Text(letters[i].name),
                      subtitle: Text(letters[i].char),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _open(i),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: () => _open(_nextIndex),
                icon: const Icon(Icons.play_arrow),
                label: Text(
                  done.isEmpty
                      ? 'Почати з тонів'
                      : 'Далі: ${letters[_nextIndex].name}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Одна сторінка: звуки по черзі. Торкнись складу, щоб почути; мікрофон
/// записує вибраний склад і показує, чи вийшов тон.
class LetterScreen extends StatefulWidget {
  const LetterScreen({
    super.key,
    required this.index,
    required this.audio,
    required this.progress,
    this.onDone,
  });

  /// Сторінка є кроком заняття: після неї кажемо, що далі.
  final VoidCallback? onDone;
  final int index;
  final AudioService audio;
  final Progress progress;

  @override
  State<LetterScreen> createState() => _LetterScreenState();
}

enum _RecState { idle, recording, playing }

class _LetterScreenState extends State<LetterScreen>
    with StudyTime<LetterScreen> {
  @override
  Progress? get studyProgress => widget.progress;

  int _sound = 0;
  int _picked = 0;
  _RecState _rec = _RecState.idle;
  bool _hasRecording = false;
  PronResult? _result;
  bool _tooQuiet = false;
  late final _take = VoiceTake(widget.audio);
  final _taps = TapGuard();

  /// Кожне «Усі склади» і кожен перехід збільшують його: старе читання
  /// вголос бачить це і зупиняється.
  int _playGen = 0;

  Letter get _letter => letters[widget.index];
  LetterWord get _word => _letter.sounds[_sound].words[_picked];

  Future<void> _play(LetterWord w) async {
    if (_rec == _RecState.recording) return;
    await widget.audio.speakReference('', asset: w.asset);
  }

  Future<void> _pick(int i) async {
    if (_rec == _RecState.recording) return;
    _playGen++;
    setState(() {
      if (i != _picked) _clear();
      _picked = i;
    });
    await _play(_word);
  }

  void _clear() {
    _result = null;
    _tooQuiet = false;
    _hasRecording = false;
  }

  Future<void> _playAll() async {
    final gen = ++_playGen;
    for (final w in _letter.sounds[_sound].words) {
      if (!mounted || gen != _playGen || _rec == _RecState.recording) return;
      await _play(w);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
  }

  Future<void> _record() async {
    if (_rec == _RecState.recording) {
      _take.finish();
      return;
    }
    final gen = ++_playGen;
    if (!await micAllowed(context, widget.audio)) return;
    if (!mounted) return;
    final path = await _take.record(
      max: const Duration(seconds: 4),
      silentTicks: 10,
      onStarted: () => setState(() {
        _rec = _RecState.recording;
        _clear();
      }),
    );
    if (!mounted) return;
    if (path == null) {
      setState(() => _rec = _RecState.idle);
      return;
    }
    setState(() {
      _rec = _RecState.playing;
      _hasRecording = true;
    });
    if (widget.progress.checkPronunciation) {
      final r = await widget.audio.pronunciation.checkTone(path, _word.pinyin);
      if (!mounted || gen != _playGen) return;
      setState(() {
        _result = r;
        _tooQuiet = r == null;
      });
    }
    await widget.audio.playMineThenReference('', asset: _word.asset);
    if (mounted) setState(() => _rec = _RecState.idle);
  }

  Future<void> _listenMine() async {
    setState(() => _rec = _RecState.playing);
    await widget.audio.playLast();
    if (mounted) setState(() => _rec = _RecState.idle);
  }

  Future<void> _next() => _taps.run(() async {
    _playGen++;
    await widget.audio.stopAll();
    await widget.audio.deleteLast();
    if (!mounted) return;
    if (_sound + 1 < _letter.sounds.length) {
      setState(() {
        _sound++;
        _picked = 0;
        _rec = _RecState.idle;
        _clear();
      });
      return;
    }
    await widget.progress.markLetterDone(_letter.char);
    if (!mounted) return;
    final onDone = widget.onDone;
    if (onDone != null) {
      onDone();
      return;
    }
    final next = widget.index + 1;
    if (next >= letters.length) {
      Navigator.pop(context);
      return;
    }
    await Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => LetterScreen(
          index: next,
          audio: widget.audio,
          progress: widget.progress,
        ),
      ),
    );
  });

  @override
  void dispose() {
    _playGen++;
    _take.cancel();
    widget.audio.stopAll();
    widget.audio.deleteLast();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final letter = _letter;
    final sound = letter.sounds[_sound];
    final last = _sound + 1 == letter.sounds.length;
    final recording = _rec == _RecState.recording;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${letter.name} · ${_sound + 1}/${letter.sounds.length}',
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (widget.index == 0 && _sound == 0) ...[
                    const FourTones(),
                    const SizedBox(height: 16),
                  ],
                  Text(sound.name, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  Text(sound.rule, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 8),
                  for (var i = 0; i < sound.words.length; i++)
                    ListTile(
                      selected: i == _picked,
                      selectedTileColor: theme.colorScheme.primaryContainer
                          .withValues(alpha: 0.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      title: Text(
                        sound.words[i].pinyin,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: toneColor(
                            toneOf(sound.words[i].pinyin),
                            theme.brightness,
                          ),
                        ),
                      ),
                      subtitle: Text(sound.words[i].about),
                      trailing: const Icon(Icons.volume_up),
                      onTap: () => _pick(i),
                    ),
                  if (_result != null) ...[
                    const SizedBox(height: 8),
                    HeardLine(
                      checking: false,
                      result: _result,
                      reference: toneRefs['y_${syllableKey(_word.pinyin)}'],
                    ),
                  ] else if (_tooQuiet)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Голосу замало для перевірки. Скажи довше й голосніше.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                children: [
                  Text(
                    recording
                        ? 'Кажи «${_word.pinyin}». Запис зупиниться сам.'
                        : 'Послухай склад, вибери його і скажи сам.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _rec == _RecState.idle ? _playAll : null,
                          icon: const Icon(Icons.volume_up),
                          label: const Text('Усі склади'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _rec == _RecState.playing ? null : _record,
                          style: recording
                              ? FilledButton.styleFrom(
                                  backgroundColor: theme.colorScheme.error,
                                )
                              : null,
                          icon: Icon(recording ? Icons.stop : Icons.mic),
                          label: Text(
                            recording ? 'Готово' : 'Сказати ${_word.pinyin}',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _hasRecording && _rec == _RecState.idle
                              ? _listenMine
                              : null,
                          icon: const Icon(Icons.hearing),
                          label: const Text('Мій запис'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonal(
                          onPressed: recording ? null : _next,
                          child: Text(last ? 'Пройдено' : 'Далі'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Той самий склад чотирма тонами: як рухається голос і що це за слово.
class FourTones extends StatelessWidget {
  const FourTones({super.key});

  static const _tones = [
    (1, 'mā', 'мама', 'рівно й високо', [4.0, 4.0]),
    (2, 'má', 'коноплі', 'угору, як «Га?»', [-3.0, 0.0, 4.0]),
    (3, 'mǎ', 'кінь', 'низько', [-1.0, -4.0, -4.5, -2.0]),
    (4, 'mà', 'сварити', 'різко вниз', [4.5, 0.0, -4.5]),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget tile((int, String, String, String, List<double>) t) {
      final color = toneColor(t.$1, theme.brightness);
      return Expanded(
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: theme.colorScheme.outlineVariant),
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              ToneLine(t.$5, color: color),
              Text(
                t.$2,
                style: theme.textTheme.headlineSmall?.copyWith(color: color),
              ),
              Text(t.$3, textAlign: TextAlign.center),
              Text(
                t.$4,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Text(
          'Той самий склад, чотири різні слова',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        for (final row in [_tones.sublist(0, 2), _tones.sublist(2)]) ...[
          const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [for (final t in row) tile(t)],
            ),
          ),
        ],
      ],
    );
  }
}
