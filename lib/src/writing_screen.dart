import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'themes.dart';

import 'audio.dart';
import 'hanzi_text.dart';
import 'menu_screens.dart' show planGroups;
import 'pinyin.dart';
import 'progress.dart';
import 'strokes.dart';
import 'study_time.dart';
import 'words.dart';
import 'writing_pad.dart';
import 'writing_rules.dart';

/// Ієрогліф разом зі словом, у якому його вчать.
class WritingItem {
  const WritingItem(this.char, this.word, this.index);

  final String char;
  final Word word;

  /// Котрий це ієрогліф слова.
  final int index;

  String get syllable {
    final s = syllables(word.pinyin);
    return index < s.length ? s[index] : '';
  }

  /// Знак сам є словом.
  bool get isWord => hanziOf(word.zh).length == 1;
}

/// Усі ієрогліфи слів у порядку, в якому вони трапляються в [order].
/// Якщо знак сам є словом у словнику, показуємо саме це слово.
List<WritingItem> writingItems([List<WordGroup>? order]) {
  final single = {
    for (final g in groups.reversed)
      for (final w in g.words.reversed)
        if (hanziOf(w.zh).length == 1) hanziOf(w.zh).first: w,
  };
  final seen = <String>{};
  return [
    for (final g in order ?? groups)
      for (final w in g.words)
        for (final (i, c) in hanziOf(w.zh).indexed)
          if (seen.add(c))
            // Інакше читання (长 cháng і zhǎng) до цього слова не пасує.
            if (single[c] case final s?
                when s.pinyin.trim() == syllables(w.pinyin).elementAtOrNull(i))
              WritingItem(c, s, 0)
            else
              WritingItem(c, w, i),
  ];
}

/// Скільки нових ієрогліфів за раз.
const newPerSession = 5;

/// Розділ «Писати ієрогліфи»: що повторити, що нове, усі знаки за рівнями.
class WritingScreen extends StatefulWidget {
  const WritingScreen({super.key, required this.audio, required this.progress});

  final AudioService audio;
  final Progress progress;

  @override
  State<WritingScreen> createState() => _WritingScreenState();
}

class _WritingScreenState extends State<WritingScreen> {
  Progress get _p => widget.progress;
  late final List<WritingItem> _items = writingItems(planGroups(_p));
  late final Map<String, List<WritingItem>> _byLevel = {
    for (final l in levels) l.id: _ofLevel(l.id),
  };

  /// Знаки, що вперше трапляються на цьому рівні.
  List<WritingItem> _ofLevel(String levelId) {
    final first = {
      for (final g in groups.reversed)
        for (final w in g.words)
          for (final c in hanziOf(w.zh)) c: g.level,
    };
    return [
      for (final i in _items)
        if (first[i.char] == levelId) i,
    ];
  }

  List<WritingItem> get _due => [
    for (final i in _items)
      if (_p.isWritingDue(i.char)) i,
  ];

  /// Нові: спершу зі слів, які вже вчиш, потім далі за планом.
  List<WritingItem> get _fresh {
    final known = {
      for (final g in groups)
        for (final w in g.words)
          if (_p.isStarted(w.id)) ...hanziOf(w.zh),
    };
    final all = [
      for (final i in _items)
        if (!_p.isWritingStarted(i.char)) i,
    ];
    return [
      ...all.where((i) => known.contains(i.char)),
      ...all.where((i) => !known.contains(i.char)),
    ].take(newPerSession).toList();
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    if (mounted) setState(() {});
  }

  Future<void> _practise(List<WritingItem> items) => _open(
    WritingPracticeScreen(
      items: items,
      audio: widget.audio,
      progress: widget.progress,
    ),
  );

  Widget _tile(WritingItem i) {
    final scheme = Theme.of(context).colorScheme;
    final learned = _p.isWritingLearned(i.char);
    final started = _p.isWritingStarted(i.char);
    return Semantics(
      button: true,
      label: '${i.char} ${i.syllable}',
      excludeSemantics: true,
      child: Material(
        color: learned
            ? scheme.primaryContainer
            : started
            ? scheme.surfaceContainerHighest
            : scheme.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: started ? scheme.primary : scheme.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _practise([i]),
          child: Center(
            child: FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Text(
                  i.char,
                  locale: zhLocale,
                  style: const TextStyle(fontSize: 30),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final due = _due;
    final fresh = _fresh;
    final learned = _items.where((i) => _p.isWritingLearned(i.char)).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Писати ієрогліфи')),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              sliver: SliverList.list(
                children: [
                  Text(
                    'Умієш писати $learned з ${_items.length}',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: learned / _items.length,
                    minHeight: 8,
                  ),
                  const SizedBox(height: 16),
                  if (due.isNotEmpty) ...[
                    FilledButton.icon(
                      onPressed: () => _practise(due.take(20).toList()),
                      icon: const Icon(Icons.event_repeat),
                      label: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text('Повторити: ${due.length}'),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (fresh.isNotEmpty)
                    (due.isEmpty ? FilledButton.icon : FilledButton.tonalIcon)(
                      onPressed: () => _practise(fresh),
                      icon: const Icon(Icons.draw_outlined),
                      label: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Нові: ${fresh.map((i) => i.char).join(' ')}',
                          locale: zhLocale,
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.school_outlined),
                      title: const Text('Порядок рисок'),
                      subtitle: const Text(
                        'Почни звідси: 8 основних рисок і 7 правил',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _open(const StrokeRulesScreen()),
                    ),
                  ),
                ],
              ),
            ),
            for (final l in levels)
              if (_byLevel[l.id] case final items? when items.isNotEmpty) ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      '${l.title} · '
                      '${items.where((i) => _p.isWritingLearned(i.char)).length}'
                      '/${items.length}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid.builder(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 56,
                          mainAxisSpacing: 6,
                          crossAxisSpacing: 6,
                        ),
                    itemCount: items.length,
                    itemBuilder: (context, i) => _tile(items[i]),
                  ),
                ),
              ],
            const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
          ],
        ),
      ),
    );
  }
}

/// Три кроки одного знака.
enum WritingStep { watch, trace, memory }

/// Вправа: подивитися, обвести, написати з пам'яті. Знак, який уже вчили,
/// одразу пишемо з пам'яті.
class WritingPracticeScreen extends StatefulWidget {
  const WritingPracticeScreen({
    super.key,
    required this.items,
    required this.audio,
    required this.progress,
    this.book,
  });

  final List<WritingItem> items;
  final AudioService audio;
  final Progress progress;

  /// Уже завантажені риски (для тестів); null: взяти з файлу.
  final StrokeBook? book;

  @override
  State<WritingPracticeScreen> createState() => _WritingPracticeScreenState();
}

class _WritingPracticeScreenState extends State<WritingPracticeScreen>
    with StudyTime<WritingPracticeScreen> {
  @override
  Progress? get studyProgress => widget.progress;

  /// Після скількох промахів показуємо, як вести риску.
  static const _missesForHint = 2;

  StrokeBook? _book;
  bool _failed = false;

  /// Черга: знак, який не вдався, стає в кінець ще раз.
  late final List<WritingItem> _queue = [...widget.items];
  int _at = 0;
  WritingStep _step = WritingStep.watch;

  /// Скільки рисок поточного знака написано.
  int _done = 0;

  /// Промахи на поточній рисці й на всьому знаку.
  int _misses = 0;
  int _mistakes = 0;
  bool _hinted = false;
  String _message = '';
  bool _wrong = false;

  final _good = <String>{};
  final _hard = <String>{};
  Timer? _next;

  WritingItem get _item => _queue[_at];
  List<StrokeShape> get _strokes => _book!.of(_item.char);
  bool get _finished => _done >= _strokes.length;

  @override
  void initState() {
    super.initState();
    if (widget.book case final b?) {
      _book = b;
      _begin();
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final b = await StrokeBook.load();
      if (!mounted) return;
      setState(() {
        _book = b;
        _begin();
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _begin() {
    final again = _hard.contains(_item.char);
    _setStep(
      again
          ? WritingStep.trace
          : widget.progress.isWritingStarted(_item.char)
          ? WritingStep.memory
          : WritingStep.watch,
    );
    _say();
  }

  void _setStep(WritingStep step) {
    _next?.cancel();
    _step = step;
    _done = 0;
    _misses = 0;
    _mistakes = 0;
    _hinted = false;
    _wrong = false;
    _message = switch (step) {
      WritingStep.watch => 'Дивись, як ведуть риски',
      WritingStep.trace => 'Обведи за зразком',
      WritingStep.memory => 'Тепер з пам\'яті',
    };
  }

  void _say() => unawaited(
    widget.audio.speakReference(
      _item.word.zh,
      asset: 'assets/audio/w_${_item.word.id}.ogg',
    ),
  );

  void _onStroke(List<Offset> line) {
    if (_finished) return;
    final verdict = checkStroke(
      line,
      _strokes,
      _done,
      slack: _step == WritingStep.memory ? 1.25 : 1,
    );
    setState(() {
      if (verdict == StrokeVerdict.good) {
        _done++;
        _misses = 0;
        _hinted = false;
        _wrong = false;
        _message = _finished ? '' : 'Риска ${_done + 1} з ${_strokes.length}';
        if (_finished) _complete();
        return;
      }
      _misses++;
      _mistakes++;
      _wrong = true;
      _message = switch (verdict) {
        StrokeVerdict.backwards => 'Навпаки: веди з іншого кінця',
        StrokeVerdict.wrongOrder => 'Ця риска буде пізніше',
        _ => 'Не та риска, спробуй ще раз',
      };
      if (_misses >= _missesForHint) _hinted = true;
    });
  }

  /// Скільки промахів ще можна, щоб знак зарахувати.
  int get _allowed => 1 + _strokes.length ~/ 6;

  void _complete() {
    if (_step == WritingStep.trace) {
      _message = 'Добре! Зараз з пам\'яті';
      _next = Timer(const Duration(milliseconds: 900), () {
        if (mounted) setState(() => _setStep(WritingStep.memory));
      });
      return;
    }
    final char = _item.char;
    if (_mistakes <= _allowed) {
      _message = _mistakes == 0 ? 'Чудово!' : 'Добре!';
      if (!_hard.contains(char)) _good.add(char);
      unawaited(widget.progress.markWritten(char));
    } else {
      _wrong = true;
      _message = 'Ще повторимо цей знак наприкінці';
      // Один додатковий підхід за раз, щоб вправа не тягнулася без кінця.
      if (_hard.add(char)) _queue.add(_item);
    }
    _say();
  }

  void _forward() {
    if (_at + 1 >= _queue.length) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _at++;
      _begin();
    });
  }

  void _peek() => setState(() {
    if (!_hinted) _mistakes++;
    _hinted = true;
  });

  @override
  void dispose() {
    _next?.cancel();
    unawaited(widget.audio.stopAll());
    super.dispose();
  }

  /// Слово, у якому знак, що пишемо з пам'яті, закрито.
  Widget _word(ThemeData theme) {
    final i = _item;
    final hide = _step == WritingStep.memory && !_finished;
    final chars = hanziOf(i.word.zh);
    final shown = [for (final c in chars) hide && c == i.char ? '＿' : c].join();
    return Column(
      children: [
        Text(
          i.isWord && !hide
              ? i.syllable
              : '${i.isWord ? '' : '$shown  '}'
                    '${joinedPinyin(i.word.pinyin)}',
          locale: zhLocale,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        Text(
          i.word.uk,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyLarge,
        ),
        if (!i.isWord)
          Text(
            'пишемо склад ${i.syllable}',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_book == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Писати ієрогліфи')),
        body: Center(
          child: _failed
              ? const Text('Не вдалося відкрити дані про риски')
              : const CircularProgressIndicator(),
        ),
      );
    }
    final step = _step;
    return Scaffold(
      appBar: AppBar(
        title: Text('Писати ${_at + 1}/${_queue.length}'),
        actions: [
          IconButton(
            tooltip: 'Послухати',
            onPressed: _say,
            icon: const Icon(Icons.volume_up),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _word(theme),
              const SizedBox(height: 8),
              Expanded(
                child: HanziCell(
                  child: step == WritingStep.watch
                      ? HanziAnimation(
                          key: ValueKey('watch_${_item.char}'),
                          strokes: _strokes,
                          loop: true,
                        )
                      : WritingPad(
                          key: ValueKey('pad_${_at}_$step'),
                          strokes: _strokes,
                          done: _done,
                          showGhost: step == WritingStep.trace,
                          hint:
                              _hinted ||
                              (step == WritingStep.trace && _done == 0),
                          enabled: !_finished,
                          onStroke: _onStroke,
                        ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _message,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: _wrong
                      ? theme.colorScheme.error
                      : _finished && step != WritingStep.watch
                      ? goodColor(context)
                      : null,
                ),
              ),
              const SizedBox(height: 8),
              if (step == WritingStep.watch)
                FilledButton.icon(
                  onPressed: () => setState(() => _setStep(WritingStep.trace)),
                  icon: const Icon(Icons.draw_outlined),
                  label: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Обвести (${_strokes.length} ${_strokesWord(_strokes.length)})',
                    ),
                  ),
                )
              else if (_finished && step == WritingStep.memory)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () =>
                            setState(() => _setStep(WritingStep.memory)),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text('Ще раз'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _forward,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            _at + 1 >= _queue.length ? 'Готово' : 'Далі',
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () =>
                            setState(() => _setStep(WritingStep.watch)),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text('Показати знак'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _finished || _hinted ? null : _peek,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text('Підказка'),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _strokesWord(int n) {
  if (n % 100 >= 11 && n % 100 <= 14) return 'рисок';
  return switch (n % 10) {
    1 => 'риска',
    2 || 3 || 4 => 'риски',
    _ => 'рисок',
  };
}

/// Основні риски й порядок: коротка довідка з рухомими прикладами.
class StrokeRulesScreen extends StatefulWidget {
  const StrokeRulesScreen({super.key, this.book});

  final StrokeBook? book;

  @override
  State<StrokeRulesScreen> createState() => _StrokeRulesScreenState();
}

class _StrokeRulesScreenState extends State<StrokeRulesScreen> {
  late StrokeBook? _book = widget.book;

  @override
  void initState() {
    super.initState();
    if (_book == null) {
      StrokeBook.load().then((b) {
        if (mounted) setState(() => _book = b);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final book = _book;
    Widget header(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        text,
        style: theme.textTheme.titleMedium?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
    Widget cell(Widget child) =>
        SizedBox(width: 88, height: 88, child: HanziCell(child: child));
    return Scaffold(
      appBar: AppBar(title: const Text('Порядок рисок')),
      body: book == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                const SizedBox(height: 8),
                const Text(
                  'Українську літеру кожен виводить по-своєму. В ієрогліфа '
                  'порядок і напрям рисок сталі: так знак виходить рівним, '
                  'рука його запам\'ятовує, а телефони розпізнають '
                  'рукописне введення. Торкнись клітинки, щоб подивитися '
                  'ще раз.',
                ),
                header('8 основних рисок'),
                for (final s in basicStrokes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        cell(
                          HanziAnimation(
                            strokes: book.of(s.sample),
                            only: s.index,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${s.zh} ${s.pinyin}',
                                locale: zhLocale,
                                style: theme.textTheme.titleSmall,
                              ),
                              Text(s.how),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                header('7 правил порядку'),
                for (final (i, r) in orderRules.indexed) ...[
                  Text(
                    '${i + 1}. ${r.title}',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(r.text),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final c in hanziOf(r.examples)) ...[
                        cell(HanziAnimation(strokes: book.of(c))),
                        const SizedBox(width: 12),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                const Text(
                  'Винятки трапляються. Наприклад, у 我 чи 必 порядок треба '
                  'просто запам\'ятати, тому перед новим знаком завжди є показ.',
                  locale: zhLocale,
                ),
              ],
            ),
    );
  }
}
