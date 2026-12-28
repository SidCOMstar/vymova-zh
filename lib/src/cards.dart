import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'themes.dart';

import 'audio.dart';
import 'extra_words.dart';
import 'hanzi_text.dart';
import 'military.dart';
import 'pinyin.dart';
import 'progress.dart';
import 'study_time.dart';
import 'words.dart';

/// Скільки карток повторення за раз, якщо порція нових слів не більша.
const reviewPerSession = 30;

/// Скільки нових слів показуємо поспіль, перш ніж їх спитати.
const _introsInRow = 5;

/// Додаткові слова групи в порядку вивчення. У словнику вони стоять за
/// абеткою, тож сусіди звучать схоже (běi, bēi, bèi). Тут порядок перемішаний,
/// але завжди однаковий.
List<Word> cardOrder(WordGroup g) {
  final words = [...g.words]..shuffle(Random(g.id.length + g.words.length));
  return words;
}

/// Додаткові слова, які сьогодні чекають на повторення: найдавніші спершу.
/// Слова військового курсу повторюють в уроці, разом із реченням.
List<Word> dueCards(Progress p) => [
  for (final g in extraGroups)
    for (final w in g.words)
      if (p.isDue(w.id) && !_military.contains(w.id)) w,
]..sort((a, b) => p.dueDate(a.id)!.compareTo(p.dueDate(b.id)!));

final _military = {
  for (final g in militaryGroups)
    for (final w in g.words) w.id,
};

/// Про що питає картка.
enum CardKind {
  /// Нове слово: показуємо все, питати ще нічого.
  intro,

  /// Ієрогліфи й звук, треба обрати переклад.
  meaning,

  /// Лише звук, треба обрати переклад.
  listening,

  /// Переклад, треба обрати ієрогліфи.
  hanzi,
}

/// Щодня інше запитання, щоб слово впізнавали і очима, і на слух.
CardKind cardKind(int daysDone) => switch (daysDone % 3) {
  0 => CardKind.meaning,
  1 => CardKind.listening,
  _ => CardKind.hanzi,
};

/// Початки значущих слів перекладу: за ними видно синоніми.
Set<String> _stems(String uk) => {
  for (final part in uk.toLowerCase().split(RegExp("[^а-яіїєґ'’ʼ-]+")))
    if (part.length > 3) part.substring(0, min(5, part.length)),
  for (final part in uk.toLowerCase().split(RegExp('[,;(]')))
    if (part.trim().isNotEmpty) part.trim(),
};

/// Чи [b] годиться як хибна відповідь до [a]: не синонім, не омонім і не той
/// самий запис, бо тоді правильних відповідей було б дві.
bool canConfuse(Word a, Word b) =>
    a.zh != b.zh &&
    joinedPinyin(a.pinyin) != joinedPinyin(b.pinyin) &&
    _stems(a.uk).intersection(_stems(b.uk)).isEmpty;

final _allCards = [for (final g in extraGroups) ...g.words];

/// Чотири варіанти: правильний і три інші слова такої самої довжини.
List<Word> cardOptions(Word word, Random random) {
  final pool = [
    for (final w in _allCards)
      if (w.zh.length == word.zh.length) w,
  ];
  // Довгих слів мало: добираємо з усіх.
  final from = pool.length < 20 ? _allCards : pool;
  final options = [word];
  for (var i = 0; options.length < 4 && i < 1000; i++) {
    final w = from[random.nextInt(from.length)];
    if (options.every((o) => canConfuse(o, w))) options.add(w);
  }
  return options..shuffle(random);
}

/// Розділ «Картки»: додаткові слова словника, яких нема в уроках.
class CardsScreen extends StatefulWidget {
  const CardsScreen({super.key, required this.audio, required this.progress});

  final AudioService audio;
  final Progress progress;

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends State<CardsScreen> {
  Progress get _p => widget.progress;
  late final Map<String, List<Word>> _order = {
    for (final g in extraGroups) g.id: cardOrder(g),
  };

  List<Word> _fresh(WordGroup g) => [
    for (final w in _order[g.id]!)
      if (!_p.isStarted(w.id)) w,
  ].take(_p.cardPortion).toList();

  Future<void> _practise(List<Word> words) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            CardPracticeScreen(words: words, audio: widget.audio, progress: _p),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final due = dueCards(_p);
    final fresh = extraGroups
        .map(_fresh)
        .firstWhere((w) => w.isNotEmpty, orElse: () => const []);
    final learned = _p.learnedCount(_allCards.map((w) => w.id));
    return Scaffold(
      appBar: AppBar(title: const Text('Картки')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Text(
              'Вивчено $learned з ${_allCards.length}',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: learned / _allCards.length,
              minHeight: 8,
            ),
            const SizedBox(height: 16),
            if (due.isNotEmpty) ...[
              FilledButton.icon(
                onPressed: () => _practise(
                  due.take(max(reviewPerSession, _p.cardPortion)).toList(),
                ),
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
                icon: const Icon(Icons.style_outlined),
                label: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text('Нові слова: ${fresh.length}'),
                ),
              ),
            const SizedBox(height: 16),
            Text('Нових слів за раз', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                for (final n in Progress.cardPortions)
                  ChoiceChip(
                    label: Text('$n'),
                    selected: _p.cardPortion == n,
                    onSelected: (_) async {
                      await _p.setCardPortion(n);
                      if (mounted) setState(() {});
                    },
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Скільки нових візьмеш сьогодні, стільки ж повторень додасться '
              'на завтра.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Text(
              'Це слова зі словника, яких нема в уроках. Уроки важливіші: '
              'картки бери, коли хочеш більше слів.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            for (final g in extraGroups) _group(theme, g),
          ],
        ),
      ),
    );
  }

  Widget _group(ThemeData theme, WordGroup g) {
    final done = _p.learnedCount(g.words.map((w) => w.id));
    final started = g.words.where((w) => _p.isStarted(w.id)).length;
    final fresh = _fresh(g);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        title: Text(g.title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Вивчено $done з ${g.words.length}, вчиш ${started - done}'),
            const SizedBox(height: 6),
            LinearProgressIndicator(value: done / g.words.length),
          ],
        ),
        trailing: Icon(fresh.isEmpty ? Icons.check : Icons.play_arrow),
        onTap: fresh.isEmpty ? null : () => _practise(fresh),
      ),
    );
  }
}

/// Одна картка в черзі.
class _Card {
  const _Card(this.word, this.kind);

  final Word word;
  final CardKind kind;
}

/// Тренування з картками. Нове слово спершу показуємо, потім питаємо.
/// Картка з помилкою повертається наприкінці, доки не вийде.
class CardPracticeScreen extends StatefulWidget {
  const CardPracticeScreen({
    super.key,
    required this.words,
    required this.audio,
    required this.progress,
    this.random,
  });

  final List<Word> words;
  final AudioService audio;
  final Progress progress;

  /// Для тестів.
  final Random? random;

  @override
  State<CardPracticeScreen> createState() => CardPracticeScreenState();
}

class CardPracticeScreenState extends State<CardPracticeScreen>
    with StudyTime<CardPracticeScreen> {
  @override
  Progress? get studyProgress => widget.progress;

  /// Скільки видно правильну відповідь, перш ніж іти далі.
  static const _pause = Duration(milliseconds: 1500);

  late final Random _random = widget.random ?? Random();
  late final List<_Card> _queue = _plan();
  int _at = 0;
  List<Word> _options = const [];
  Word? _picked;

  /// Слова, у яких була помилка.
  final _missed = <Word>{};
  bool _finished = false;
  Timer? _next;

  _Card get _card => _queue[_at];

  @override
  void initState() {
    super.initState();
    _begin();
  }

  List<_Card> _plan() {
    final plan = <_Card>[
      for (final w in widget.words)
        if (widget.progress.isStarted(w.id))
          _Card(w, cardKind(widget.progress.daysDone(w.id))),
    ];
    final fresh = [
      for (final w in widget.words)
        if (!widget.progress.isStarted(w.id)) w,
    ];
    for (var i = 0; i < fresh.length; i += _introsInRow) {
      final part = fresh.skip(i).take(_introsInRow).toList();
      plan
        ..addAll(part.map((w) => _Card(w, CardKind.intro)))
        ..addAll(
          ([...part]..shuffle(_random)).map((w) => _Card(w, CardKind.meaning)),
        );
    }
    return plan;
  }

  void _begin() {
    _picked = null;
    _options = _card.kind == CardKind.intro
        ? const []
        : cardOptions(_card.word, _random);
    if (_card.kind != CardKind.hanzi) _say();
  }

  void _say() => unawaited(
    widget.audio.speakReference(
      _card.word.zh,
      asset: 'assets/audio/w_${_card.word.id}.ogg',
    ),
  );

  void _pick(Word w) {
    if (_picked != null) return;
    final card = _card;
    final right = w == card.word;
    setState(() => _picked = w);
    if (right) {
      unawaited(
        widget.progress.markCard(
          card.word.id,
          missed: _missed.contains(card.word),
        ),
      );
      _next = Timer(_pause, _forward);
    } else {
      _missed.add(card.word);
      _queue.add(card);
    }
    if (card.kind == CardKind.hanzi || !right) _say();
  }

  void _forward() {
    _next?.cancel();
    if (!mounted) return;
    setState(() {
      if (_at + 1 >= _queue.length) {
        _finished = true;
        return;
      }
      _at++;
      _begin();
    });
  }

  @override
  void dispose() {
    _next?.cancel();
    unawaited(widget.audio.stopAll());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_finished) return _summary(context);
    final theme = Theme.of(context);
    final card = _card;
    final intro = card.kind == CardKind.intro;
    return Scaffold(
      appBar: AppBar(
        title: Text('Картка ${_at + 1}/${_queue.length}'),
        actions: [
          // Звук підказав би відповідь.
          if (card.kind != CardKind.hanzi || _picked != null)
            IconButton(
              tooltip: 'Послухати',
              onPressed: _say,
              icon: const Icon(Icons.volume_up),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LinearProgressIndicator(value: _at / _queue.length),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: _question(theme, card),
                  ),
                ),
              ),
              for (final w in _options)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _option(theme, w),
                ),
              // Місце під кнопку є завжди, щоб варіанти не стрибали.
              Visibility.maintain(
                visible: intro || _picked != null,
                child: FilledButton(
                  onPressed: _forward,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Далі'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _question(ThemeData theme, _Card card) {
    final w = card.word;
    final answered = _picked != null || card.kind == CardKind.intro;
    final hint = Text(
      switch (card.kind) {
        CardKind.intro => 'Нове слово',
        CardKind.meaning => 'Що це означає?',
        CardKind.listening => 'Що ти чуєш?',
        CardKind.hanzi => 'Як це китайською?',
      },
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.primary,
      ),
    );
    final uk = Text(
      w.uk,
      textAlign: TextAlign.center,
      style: theme.textTheme.titleLarge,
    );
    // Піньїнь і колір у вивченні показуємо, а після відповіді завжди.
    final hanzi = HanziText(
      w.zh,
      w.pinyin,
      size: w.zh.length > 3 ? 40 : 52,
      showPinyin: answered ? true : null,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        hint,
        const SizedBox(height: 12),
        if (card.kind == CardKind.listening && !answered)
          IconButton.filledTonal(
            tooltip: 'Послухати ще раз',
            iconSize: 56,
            padding: const EdgeInsets.all(16),
            onPressed: _say,
            icon: const Icon(Icons.volume_up),
          )
        else if (card.kind != CardKind.hanzi || answered)
          hanzi,
        if (card.kind == CardKind.hanzi || answered) ...[
          const SizedBox(height: 12),
          uk,
        ],
      ],
    );
  }

  Widget _option(ThemeData theme, Word w) {
    final scheme = theme.colorScheme;
    final picked = _picked;
    final right = picked != null && w == _card.word;
    final wrong = picked == w && !right;
    final byHanzi = _card.kind == CardKind.hanzi;
    // Після помилки видно, що означає обране слово.
    final text = byHanzi
        ? wrong
              ? '${w.zh}  ${joinedPinyin(w.pinyin)} · ${w.uk}'
              : w.zh
        : w.uk;
    final green = goodColor(context);
    return OutlinedButton(
      onPressed: picked == null ? () => _pick(w) : null,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        disabledForegroundColor: right
            ? green
            : wrong
            ? scheme.error
            : null,
        side: right || wrong
            ? BorderSide(color: right ? green : scheme.error, width: 2)
            : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              locale: byHanzi ? zhLocale : null,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: byHanzi && !wrong ? 24 : 16),
            ),
          ),
          if (right || wrong) Icon(right ? Icons.check : Icons.close),
        ],
      ),
    );
  }

  Widget _summary(BuildContext context) {
    final theme = Theme.of(context);
    final good = widget.words.length - _missed.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Картки')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  children: [
                    Text(
                      'Без помилок: $good з ${widget.words.length}',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _missed.isEmpty
                          ? 'Чудово! Завтра або пізніше слова повернуться '
                                'на повторення.'
                          : 'Ці слова прийдуть ще раз завтра:',
                    ),
                    for (final w in _missed)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.volume_up_outlined),
                        title: Text(
                          '${w.zh}  ${joinedPinyin(w.pinyin)}',
                          locale: zhLocale,
                        ),
                        subtitle: Text(w.uk),
                        onTap: () => widget.audio.speakReference(
                          w.zh,
                          asset: 'assets/audio/w_${w.id}.ogg',
                        ),
                      ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('Готово'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
