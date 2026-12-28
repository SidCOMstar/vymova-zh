import 'package:material_ui/material_ui.dart';

import 'audio.dart';
import 'mic_levels.dart';
import 'progress.dart';
import 'themes.dart';
import 'voice_take.dart';

/// Перевірка мікрофона: дві секунди тиші, потім кілька слів звичайним
/// голосом. Лишаються тільки два числа: гучність кімнати й голосу.
class MicTestScreen extends StatefulWidget {
  const MicTestScreen({super.key, required this.audio, required this.progress});

  final AudioService audio;
  final Progress progress;

  @override
  State<MicTestScreen> createState() => _MicTestScreenState();
}

enum _Step { intro, silence, speech, done, failed }

class _MicTestScreenState extends State<MicTestScreen> {
  late final _take = VoiceTake(widget.audio);
  final _taps = TapGuard();
  _Step _step = _Step.intro;
  double _level = -60;
  MicLevels? _result;

  @override
  void dispose() {
    _take.cancel();
    widget.audio.deleteLast();
    super.dispose();
  }

  /// Записує й одразу стирає; повертає гучність або null, якщо перервали.
  Future<List<double>?> _listen(_Step step, Duration max, int silent) async {
    final levels = <double>[];
    final path = await _take.record(
      max: max,
      silentTicks: silent,
      onStarted: () => setState(() => _step = step),
      onLevel: (db) {
        levels.add(db);
        if (mounted) setState(() => _level = db.isFinite ? db : -60);
      },
    );
    await widget.audio.deleteLast();
    return path == null ? null : levels;
  }

  Future<void> _start() => _taps.run(() async {
    await widget.audio.stopAll();
    if (!mounted || !await micAllowed(context, widget.audio)) return;
    if (!mounted) return;
    final silence = await _listen(
      _Step.silence,
      const Duration(milliseconds: 2500),
      1000,
    );
    if (!mounted) return;
    final speech = silence == null
        ? null
        : await _listen(_Step.speech, const Duration(seconds: 7), 15);
    if (!mounted) return;
    if (silence == null || speech == null) {
      setState(() => _step = _Step.intro);
      return;
    }
    final mic = MicLevels.of(silence, speech);
    if (mic != null && mic.usable) {
      await widget.progress.setMic(mic);
      widget.audio.mic = mic;
    }
    if (!mounted) return;
    setState(() {
      _result = mic;
      _step = mic != null && mic.usable ? _Step.done : _Step.failed;
    });
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = _step == _Step.silence || _step == _Step.speech;
    return Scaffold(
      appBar: AppBar(title: const Text('Перевірка мікрофона')),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: switch (_step) {
                  _Step.intro => _intro(theme),
                  _Step.silence => _live(
                    theme,
                    Icons.volume_off_outlined,
                    'Помовч дві секунди',
                    'Слухаю, як шумить у кімнаті.',
                  ),
                  _Step.speech => _live(
                    theme,
                    Icons.record_voice_over,
                    '«Добрий день! Сьогодні гарна погода»',
                    'Скажи це звичайним голосом, як завжди.',
                  ),
                  _Step.done => _done(theme),
                  _Step.failed => _failed(theme),
                },
              ),
            ),
            if (!busy)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      onPressed: _step == _Step.done
                          ? () => Navigator.pop(context)
                          : _start,
                      child: Text(switch (_step) {
                        _Step.done => 'Готово',
                        _Step.failed => 'Спробувати ще раз',
                        _ => 'Почати',
                      }),
                    ),
                    TextButton(
                      onPressed: _step == _Step.done
                          ? _start
                          : () => Navigator.pop(context),
                      child: Text(
                        _step == _Step.done ? 'Перевірити ще раз' : 'Пізніше',
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _intro(ThemeData theme) => [
    Text(
      'Навчимо застосунок чути саме тебе',
      style: theme.textTheme.headlineSmall,
    ),
    const SizedBox(height: 12),
    Text(
      'Телефони й кімнати різні. Після перевірки запис сам зупинятиметься '
      'навіть там, де шумно, і не пропустить тихий голос.',
      style: theme.textTheme.bodyLarge,
    ),
    const SizedBox(height: 12),
    const ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(Icons.timer_outlined),
      title: Text('Близько десяти секунд'),
      subtitle: Text('Дві секунди тиші і одне речення українською'),
    ),
    const ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(Icons.phone_android),
      title: Text('Тримай телефон, як під час навчання'),
      subtitle: Text('20–30 см від рота'),
    ),
    const ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(Icons.lock_outline),
      title: Text('Запис одразу стирається'),
      subtitle: Text('Лишаються два числа: гучність кімнати й голосу'),
    ),
  ];

  List<Widget> _live(
    ThemeData theme,
    IconData icon,
    String what,
    String how,
  ) => [
    const SizedBox(height: 32),
    Icon(icon, size: 56, color: theme.colorScheme.primary),
    const SizedBox(height: 24),
    Text(
      what,
      textAlign: TextAlign.center,
      style: theme.textTheme.headlineSmall,
    ),
    const SizedBox(height: 12),
    Text(how, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
    const SizedBox(height: 32),
    LinearProgressIndicator(
      value: ((_level + 60) / 60).clamp(0.0, 1.0),
      minHeight: 12,
      borderRadius: BorderRadius.circular(6),
    ),
  ];

  List<Widget> _done(ThemeData theme) {
    final m = _result!;
    final noisy = m.noise > -32;
    final quiet = m.voice < -30;
    Widget row(IconData icon, String name, String value, bool good) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        icon,
        color: good ? goodColor(context) : almostColor(context),
      ),
      title: Text(name),
      trailing: Text(value, style: theme.textTheme.bodyLarge),
    );
    return [
      Text('Мікрофон налаштовано', style: theme.textTheme.headlineSmall),
      const SizedBox(height: 12),
      row(
        noisy ? Icons.volume_up : Icons.volume_off_outlined,
        'Кімната',
        noisy ? 'шумно' : 'тихо',
        !noisy,
      ),
      row(
        Icons.record_voice_over,
        'Голос',
        quiet ? 'тихий' : 'добре чути',
        !quiet,
      ),
      const SizedBox(height: 12),
      Text(
        noisy
            ? 'Навчатися можна, але в тихішому місці перевірка вимови буде '
                  'точнішою.'
            : quiet
            ? 'Навчатися можна. Якщо тримати телефон трохи ближче, перевірка '
                  'вимови буде точнішою.'
            : 'Усе гаразд, можна навчатися.',
        style: theme.textTheme.bodyLarge,
      ),
      const SizedBox(height: 12),
      Text(
        'Новий телефон або інша кімната? Повтори перевірку в Налаштуваннях.',
        style: theme.textTheme.bodyMedium,
      ),
    ];
  }

  List<Widget> _failed(ThemeData theme) => [
    Text(
      'Голос не вдалося відрізнити від шуму',
      style: theme.textTheme.headlineSmall,
    ),
    const SizedBox(height: 12),
    Text(
      'Знайди тихіше місце, тримай телефон за 20–30 см від рота і скажи '
      'речення трохи голосніше.',
      style: theme.textTheme.bodyLarge,
    ),
  ];
}
