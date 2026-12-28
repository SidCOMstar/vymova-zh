import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'themes.dart';

import 'audio.dart';
import 'hanzi_text.dart';
import 'lesson.dart' show HeardLine, RoundButton;
import 'menu_screens.dart' show groupFinished, planGroups;
import 'phrases.dart';
import 'pron_score.dart';
import 'progress.dart';
import 'words.dart';
import 'study_time.dart';
import 'voice_take.dart';

/// Короткий тест вимови після рівня: 7 слів і 3 речення цього рівня.
/// Еталон перед записом не грає: читаєш сам. Підказка можлива,
/// але тоді за цю фразу не більше [hintCap]%.
const testWords = 7;
const testSentences = 3;
const passScore = 70;
const hintCap = 70;
const maxAttempts = 2;

class TestItem {
  const TestItem(
    this.zh,
    this.pinyin,
    this.uk,
    this.asset, {
    this.isSentence = false,
  });

  final String zh;
  final String pinyin;
  final String uk;
  final String asset;
  final bool isSentence;
}

/// Випадкові слова і короткі речення рівня [levelId].
List<TestItem> buildLevelTest(String levelId, [Random? random]) {
  final r = random ?? Random();
  final words = [for (final g in groupsOfLevel(levelId)) ...g.words]
    ..shuffle(r);
  final lines = [
    for (final t in sentenceSets.where((t) => t.level == levelId))
      ...t.lines.where((s) => syllableCount(s.zh) <= 8),
  ]..shuffle(r);
  return [
    for (final w in words.take(testWords))
      TestItem(w.zh, w.pinyin, w.uk, 'assets/audio/w_${w.id}.ogg'),
    for (final s in lines.take(testSentences))
      TestItem(s.zh, s.pinyin, s.uk, s.asset, isSentence: true),
  ];
}

/// Середня оцінка тесту, 0–100.
int testScore(List<int> scores) => scores.isEmpty
    ? 0
    : (scores.reduce((a, b) => a + b) / scores.length).round();

bool levelFinished(Progress p, String levelId) {
  final gs = groupsOfLevel(levelId);
  return gs.isNotEmpty && gs.every((g) => groupFinished(p, g));
}

/// Перший рівень, який вивчено, але тест ще не здано.
Level? levelWaitingForTest(Progress p) {
  for (final l in levels) {
    if (levelFinished(p, l.id) && (p.levelTestBest(l.id) ?? 0) < passScore) {
      return l;
    }
  }
  return null;
}

/// Рівень після [levelId], або null, якщо це останній.
Level? nextLevel(String levelId) {
  final i = levels.indexWhere((l) => l.id == levelId);
  return i >= 0 && i + 1 < levels.length ? levels[i + 1] : null;
}

/// Тест здано: пропонуємо перейти на наступний рівень, але радимо
/// спершу довчити цей. true, якщо перейшли.
Future<bool> offerNextLevel(
  BuildContext context,
  Progress p,
  Level passed,
) async {
  final next = nextLevel(passed.id);
  if (next == null) return false;
  final ids = [
    for (final g in groupsOfLevel(passed.id)) ...g.words.map((w) => w.id),
  ];
  final learned = p.learnedCount(ids);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Перейти до ${next.title}?'),
      content: Text(
        'Тест ${passed.title} здано, тож можна вчити слова ${next.title}.\n\n'
        'Але краще йти за планом: спершу вивчити всі слова ${passed.title} '
        '(зараз вивчено $learned з ${ids.length}). Слова, які пропустиш, '
        'не зникнуть: їх можна вибрати в меню вибору слів, а повернутися '
        'до плану там же.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Залишитись за планом'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text('Перейти до ${next.title}'),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  await p.setStartLevel(next.id);
  await p.setSelectedGroups({});
  return true;
}

/// Список тестів за рівнями.
class LevelTestListScreen extends StatefulWidget {
  const LevelTestListScreen({
    super.key,
    required this.audio,
    required this.progress,
  });

  final AudioService audio;
  final Progress progress;

  @override
  State<LevelTestListScreen> createState() => _LevelTestListScreenState();
}

class _LevelTestListScreenState extends State<LevelTestListScreen> {
  @override
  Widget build(BuildContext context) {
    final p = widget.progress;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Тест вимови')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              'Після рівня: $testWords слів і $testSentences речення. '
              'Еталон наперед не звучить, читаєш сам. Тест здано, якщо '
              'середня оцінка $passScore% або вище. Можна проходити '
              'скільки завгодно разів.',
              style: theme.textTheme.bodyMedium,
            ),
          ),
          for (final l in levels)
            Builder(
              builder: (context) {
                final best = p.levelTestBest(l.id);
                final finished = levelFinished(p, l.id);
                final passed = (best ?? 0) >= passScore;
                return ListTile(
                  leading: Icon(
                    passed ? Icons.verified : Icons.record_voice_over,
                    color: passed
                        ? goodColor(context)
                        : theme.colorScheme.primary,
                  ),
                  title: Text(l.title),
                  subtitle: Text(
                    [
                      best == null ? 'Ще не проходив' : 'Найкраще: $best%',
                      if (!finished) 'рівень ще не вивчено',
                    ].join(' · '),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => LevelTestScreen(
                          level: l,
                          audio: widget.audio,
                          progress: p,
                        ),
                      ),
                    );
                    if (mounted) setState(() {});
                  },
                );
              },
            ),
        ],
      ),
    );
  }
}

enum _Phase { idle, hint, recording, checking, result, selfRate }

class LevelTestScreen extends StatefulWidget {
  const LevelTestScreen({
    super.key,
    required this.level,
    required this.audio,
    required this.progress,
  });

  final Level level;
  final AudioService audio;
  final Progress progress;

  @override
  State<LevelTestScreen> createState() => _LevelTestScreenState();
}

class _LevelTestScreenState extends State<LevelTestScreen>
    with StudyTime<LevelTestScreen> {
  @override
  Progress? get studyProgress => widget.progress;

  late List<TestItem> _items = buildLevelTest(widget.level.id);
  final _scores = <int>[];
  int _index = 0;
  int _attempt = 0;
  bool _hintUsed = false;
  int _best = 0;
  PronResult? _result;
  _Phase _phase = _Phase.idle;
  int _cycle = 0;
  late final _take = VoiceTake(widget.audio);
  final _taps = TapGuard();

  TestItem get _item => _items[_index];

  /// Є наступний рівень, і план ще не на ньому (чи далі).
  bool get _canGoNext {
    final next = nextLevel(widget.level.id);
    if (next == null) return false;
    final first = planGroups(widget.progress).first.level;
    return levels.indexWhere((l) => l.id == first) <
        levels.indexWhere((l) => l.id == next.id);
  }

  bool get _done => _index >= _items.length;

  bool _alive(int c) => mounted && c == _cycle;

  void _set(_Phase p) {
    if (mounted) setState(() => _phase = p);
  }

  Future<void> _cancel() async {
    _cycle++;
    await Future.wait([_take.cancel(), widget.audio.stopAll()]);
  }

  @override
  void initState() {
    super.initState();
    widget.audio.hidden.addListener(_onHidden);
    widget.audio.pronunciation.warmUp();
  }

  /// Застосунок згорнули: зупиняємо підказку чи запис.
  void _onHidden() {
    if (!widget.audio.hidden.value) return;
    if (_phase != _Phase.hint && _phase != _Phase.recording) return;
    _cancel();
    _set(_Phase.idle);
  }

  @override
  void dispose() {
    widget.audio.hidden.removeListener(_onHidden);
    _cancel();
    widget.audio.deleteLast();
    super.dispose();
  }

  Future<void> _hint() async {
    await _cancel();
    final cycle = _cycle;
    _hintUsed = true;
    _set(_Phase.hint);
    await widget.audio.speakReference(_item.zh, asset: _item.asset);
    if (_alive(cycle)) _set(_Phase.idle);
  }

  Future<void> _record() async {
    await _cancel();
    final cycle = _cycle;
    if (!mounted) return;
    if (!await micAllowed(context, widget.audio)) return;
    if (!_alive(cycle)) return;
    final words = syllableCount(_item.zh);
    final seconds = (4 + words * 0.5).clamp(4, 12);
    final path = await _take.record(
      max: Duration(milliseconds: (seconds * 1000).round()),
      silentTicks: words > 1 ? 15 : 10,
      onStarted: () => setState(() {
        _phase = _Phase.recording;
        _result = null;
      }),
    );
    if (!_alive(cycle)) return;
    if (path == null) {
      _set(_Phase.idle);
      return;
    }
    _set(_Phase.checking);
    final result = await widget.audio.pronunciation.check(
      path,
      _item.zh,
      _item.pinyin,
    );
    if (!_alive(cycle)) return;
    _attempt++;
    if (result == null) {
      _set(_Phase.selfRate);
      return;
    }
    _applyScore(result.score);
    setState(() {
      _result = result;
      _phase = _Phase.result;
    });
  }

  void _applyScore(int score) {
    final s = _hintUsed && score > hintCap ? hintCap : score;
    if (s > _best) _best = s;
  }

  /// [selfScore]: власна оцінка, якщо перевірка недоступна.
  Future<void> _next([int? selfScore]) => _taps.run(() async {
    if (_done) return;
    if (selfScore != null) _applyScore(selfScore);
    await _cancel();
    await widget.audio.deleteLast();
    if (!mounted) return;
    _scores.add(_best);
    setState(() {
      _index++;
      _attempt = 0;
      _hintUsed = false;
      _best = 0;
      _result = null;
      _phase = _Phase.idle;
    });
    if (_done) {
      await widget.progress.saveLevelTest(widget.level.id, testScore(_scores));
      if (mounted) setState(() {});
    }
  });

  void _restart() {
    setState(() {
      _items = buildLevelTest(widget.level.id);
      _scores.clear();
      _index = 0;
      _attempt = 0;
      _hintUsed = false;
      _best = 0;
      _result = null;
      _phase = _Phase.idle;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _done
              ? 'Тест: ${widget.level.title}'
              : 'Тест: ${widget.level.title} ${_index + 1}/${_items.length}',
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: _done ? _summary(context) : _question(context),
        ),
      ),
    );
  }

  Widget _question(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canRetry = _attempt < maxAttempts;
    final status = switch (_phase) {
      _Phase.idle =>
        _attempt == 0
            ? 'Прочитай уголос і натисни мікрофон'
            : 'Спроба ${_attempt + 1} з $maxAttempts',
      _Phase.hint => 'Підказка: слухай еталон…',
      _Phase.recording => 'Говори! Запис зупиниться сам після паузи',
      _Phase.checking => 'Перевіряю вимову…',
      _Phase.result =>
        canRetry ? 'Можна ще раз або далі' : 'Спроби закінчились, далі',
      _Phase.selfRate => 'Перевірка недоступна. Як вийшло?',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinearProgressIndicator(value: _index / _items.length),
        const SizedBox(height: 8),
        Text(
          _item.isSentence ? 'Речення' : 'Слово',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Тест на читання: піньїнь лише після підказки чи відповіді.
                  HanziText(
                    _item.zh,
                    _item.pinyin,
                    size: _item.isSentence ? 32 : 48,
                    showPinyin: _hintUsed || _phase == _Phase.result,
                    colours: _hintUsed || _phase == _Phase.result,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _item.uk,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                  if (_hintUsed) ...[
                    const SizedBox(height: 12),
                    Text(
                      'З підказкою: не більше $hintCap%',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (_phase == _Phase.result && _result != null) ...[
          const SizedBox(height: 8),
          HeardLine(checking: false, result: _result),
        ],
        const SizedBox(height: 8),
        SizedBox(
          height: 48,
          child: _phase == _Phase.recording
              ? TextButton.icon(
                  onPressed: _take.finish,
                  style: TextButton.styleFrom(foregroundColor: scheme.error),
                  icon: const Icon(Icons.fiber_manual_record),
                  label: const Text('Говори! Торкнись, щоб закінчити'),
                )
              : Center(
                  child: Text(
                    status,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
        ),
        const SizedBox(height: 8),
        if (_phase == _Phase.selfRate)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final (label, score) in [
                ('Погано', 0),
                ('Майже', 70),
                ('Добре', 100),
              ])
                FilledButton.tonal(
                  onPressed: () => _next(score),
                  child: Text(label),
                ),
            ],
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Flexible(
                child: _phase == _Phase.result
                    ? RoundButton(
                        icon: Icons.hearing,
                        label: 'Послухати',
                        onPressed: () => widget.audio.playMineThenReference(
                          _item.zh,
                          asset: _item.asset,
                        ),
                      )
                    : RoundButton(
                        icon: Icons.lightbulb_outline,
                        label: 'Підказка',
                        onPressed: _phase == _Phase.idle ? _hint : null,
                      ),
              ),
              Flexible(
                child: RoundButton(
                  icon: _attempt == 0 ? Icons.mic : Icons.replay,
                  label: _attempt == 0 ? 'Говорити' : 'Ще раз',
                  onPressed:
                      (_phase == _Phase.idle ||
                              _phase == _Phase.result ||
                              _phase == _Phase.hint) &&
                          canRetry
                      ? _record
                      : null,
                ),
              ),
              Flexible(
                child: RoundButton(
                  icon: Icons.arrow_forward,
                  label: 'Далі',
                  big: true,
                  onPressed:
                      _phase == _Phase.result ||
                          (_phase == _Phase.idle && _attempt > 0)
                      ? _next
                      : null,
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _summary(BuildContext context) {
    final theme = Theme.of(context);
    final total = testScore(_scores);
    final passed = total >= passScore;
    final best = widget.progress.levelTestBest(widget.level.id) ?? total;
    Color colorOf(int s) => s >= 85
        ? goodColor(context)
        : s >= 60
        ? almostColor(context)
        : theme.colorScheme.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '$total%',
          textAlign: TextAlign.center,
          style: theme.textTheme.displayMedium?.copyWith(color: colorOf(total)),
        ),
        Text(
          passed
              ? '${widget.level.title}: тест здано ↺'
              : 'Поки що не здано: треба $passScore%. Потренуй слова '
                    'з червоним і спробуй ще раз.',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        Text(
          'Найкращий результат: $best%',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView(
            children: [
              for (var i = 0; i < _items.length; i++)
                ListTile(
                  dense: true,
                  leading: Icon(Icons.circle, color: colorOf(_scores[i])),
                  title: Text('${_items[i].zh}  ${_items[i].pinyin}'),
                  subtitle: Text(_items[i].uk),
                  trailing: Text('${_scores[i]}%'),
                  onTap: () => widget.audio.speakReference(
                    _items[i].zh,
                    asset: _items[i].asset,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (passed && _canGoNext) ...[
          FilledButton.tonalIcon(
            onPressed: () async {
              if (await offerNextLevel(
                    context,
                    widget.progress,
                    widget.level,
                  ) &&
                  context.mounted) {
                Navigator.pop(context);
              }
            },
            icon: const Icon(Icons.trending_up),
            label: Text('Перейти до ${nextLevel(widget.level.id)!.title}'),
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _restart,
                child: const Text('Пройти ще раз'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Готово'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
