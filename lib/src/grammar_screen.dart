import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'themes.dart';

import 'articles.dart';
import 'audio.dart';
import 'grammar.dart';
import 'hanzi_text.dart';
import 'literal_text.dart';
import 'number_builder.dart';
import 'phrases.dart';
import 'progress.dart';
import 'study_time.dart';
import 'talk_screen.dart';
import 'words.dart';

/// Довідник: усі правила за рівнями.
class GrammarListScreen extends StatefulWidget {
  const GrammarListScreen({
    super.key,
    required this.audio,
    required this.progress,
  });

  final AudioService audio;
  final Progress progress;

  @override
  State<GrammarListScreen> createState() => _GrammarListScreenState();
}

class _GrammarListScreenState extends State<GrammarListScreen> {
  Future<void> _open(Rule r) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => RuleScreen(
          queue: [r],
          audio: widget.audio,
          progress: widget.progress,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _header(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );

  Widget _tile(Rule r, Widget leading) {
    final best = widget.progress.ruleBest(r.id);
    return ListTile(
      leading: CircleAvatar(child: leading),
      title: Text(r.title),
      subtitle: Text(
        '${r.pattern}'
        '${best == null ? '' : '\nВправи: $best%'}',
      ),
      trailing: best != null && best >= 70
          ? Icon(Icons.check_circle, color: goodColor(context))
          : const Icon(Icons.chevron_right),
      onTap: () => _open(r),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Граматика')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          _header('Як влаштована китайська'),
          for (final a in articles) _tile(a, const Icon(Icons.menu_book)),
          for (final l in levels)
            for (final (i, r)
                in rules.where((r) => r.level == l.id).indexed) ...[
              if (i == 0) _header(l.title),
              _tile(r, Text('${i + 1}')),
            ],
        ],
      ),
    );
  }
}

/// Правило: пояснення з прикладами, потім вправи. [queue]: кілька правил
/// поспіль; після останнього пропонує діалог групи [dialogue].
class RuleScreen extends StatefulWidget {
  const RuleScreen({
    super.key,
    required this.queue,
    required this.audio,
    required this.progress,
    this.dialogue,
    this.onDone,
  });

  /// Правило є кроком заняття: після вправ кажемо, що далі.
  final VoidCallback? onDone;
  final List<Rule> queue;
  final AudioService audio;
  final Progress progress;
  final Talk? dialogue;

  @override
  State<RuleScreen> createState() => _RuleScreenState();
}

class _RuleScreenState extends State<RuleScreen> with StudyTime<RuleScreen> {
  @override
  Progress? get studyProgress => widget.progress;

  Rule get _rule => widget.queue.first;

  /// −1: пояснення; далі номер вправи; після останньої підсумок.
  int _step = -1;
  int _right = 0;
  final _random = Random();

  // Стан поточної вправи.
  List<String> _options = const [];
  final List<int> _chosen = [];
  int? _picked;

  /// null: ще не відповів.
  bool? _ok;

  Exercise get _exercise => _rule.exercises[_step];

  void _begin(int step) {
    setState(() {
      _step = step;
      _chosen.clear();
      _picked = null;
      _ok = null;
      if (step < _rule.exercises.length) {
        final e = _rule.exercises[step];
        _options = switch (e) {
          Arrange() => _shuffled([...e.words, ...e.extra], e.words),
          Gap() => _shuffled(e.options, const []),
          FindError() => e.words,
        };
      }
    });
    if (step == _rule.exercises.length) {
      widget.progress.saveRuleBest(_rule.id, _score);
    }
  }

  /// Перемішує так, щоб слова не стояли вже в правильному порядку.
  List<String> _shuffled(List<String> list, List<String> avoid) {
    final out = [...list];
    for (var i = 0; i < 8; i++) {
      out.shuffle(_random);
      if (avoid.isEmpty || out.join('|') != avoid.join('|')) break;
    }
    return out;
  }

  int get _score => (_right / _rule.exercises.length * 100).round();

  void _answer(bool ok) => setState(() {
    _ok = ok;
    if (ok) _right++;
  });

  void _checkOrder() {
    final e = _exercise as Arrange;
    _answer(e.accepts([for (final i in _chosen) _options[i]]));
  }

  Future<void> _finish() async {
    final onDone = widget.onDone;
    if (onDone != null) {
      onDone();
      return;
    }
    final rest = widget.queue.skip(1).toList();
    final Widget? next = rest.isNotEmpty
        ? RuleScreen(
            queue: rest,
            audio: widget.audio,
            progress: widget.progress,
            dialogue: widget.dialogue,
          )
        : widget.dialogue == null
        ? null
        : TalkScreen(
            talk: widget.dialogue!,
            audio: widget.audio,
            progress: widget.progress,
          );
    if (next == null) {
      Navigator.pop(context);
      return;
    }
    await Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(builder: (_) => next),
    );
  }

  @override
  void dispose() {
    widget.audio.stopAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = _rule.exercises.length;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _step < 0 || _step >= total
              ? _rule.title
              : 'Вправа ${_step + 1} з $total',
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
                children: _step < 0
                    ? _explain(context)
                    : _step < total
                    ? _question(context)
                    : _summary(context),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SizedBox(height: 52, child: _button(total)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _button(int total) {
    if (_step < 0) {
      return FilledButton(
        onPressed: () => _begin(0),
        child: const Text('До вправ'),
      );
    }
    if (_step >= total) {
      final more = widget.queue.length > 1;
      return FilledButton(
        onPressed: _finish,
        child: Text(
          more
              ? 'Далі: ${widget.queue[1].title}'
              : widget.dialogue != null
              ? 'Далі: діалог «${widget.dialogue!.title}»'
              : 'Готово',
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    if (_ok != null) {
      return FilledButton(
        onPressed: () => _begin(_step + 1),
        child: const Text('Далі'),
      );
    }
    final e = _exercise;
    return FilledButton(
      onPressed: e is Arrange && _chosen.length >= e.words.length
          ? _checkOrder
          : null,
      child: Text(e is Arrange ? 'Перевірити' : 'Вибери відповідь'),
    );
  }

  List<Widget> _explain(BuildContext context) {
    final theme = Theme.of(context);
    return [
      Card(
        color: theme.colorScheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            _rule.pattern,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
        ),
      ),
      const SizedBox(height: 12),
      Text(_rule.text, style: theme.textTheme.bodyLarge),
      const SizedBox(height: 12),
      for (final (i, e) in _rule.examples.indexed) _exampleCard(i, e),
      if (_rule.numberTool) const NumberBuilder(),
      for (final (n, p) in _rule.parts.indexed) ...[
        const SizedBox(height: 20),
        Text(p.title, style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(p.text, locale: zhLocale, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 8),
        if (p.rows.isNotEmpty) _table(p.rows),
        for (final (i, e) in p.examples.indexed)
          _exampleCard(_firstExample(n) + i, e),
      ],
      if (_rule.nuance != null) ...[
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lightbulb_outline, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(_rule.nuance!, style: theme.textTheme.bodyMedium),
            ),
          ],
        ),
      ],
      for (final a in articles.where((a) => a.id == _rule.article)) ...[
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _openArticle(a),
          style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(12)),
          icon: const Icon(Icons.menu_book),
          label: Text('Докладніше: ${a.title}'),
        ),
      ],
    ];
  }

  /// Стаття відкривається поверх правила: після неї урок триває далі.
  Future<void> _openArticle(Rule article) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => RuleScreen(
        queue: [article],
        audio: widget.audio,
        progress: widget.progress,
      ),
    ),
  );

  /// Номер першого прикладу розділу [part] серед усіх прикладів правила.
  int _firstExample(int part) => _rule.parts
      .take(part)
      .fold(_rule.examples.length, (n, p) => n + p.examples.length);

  Widget _table(List<(String, String)> rows) {
    final theme = Theme.of(context);
    Widget cell(String text, TextStyle? style) => Padding(
      padding: const EdgeInsets.all(8),
      child: Text(text, locale: zhLocale, style: style),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Table(
        columnWidths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(3)},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: TableBorder.all(
          color: theme.colorScheme.outlineVariant,
          borderRadius: BorderRadius.circular(8),
        ),
        children: [
          for (final (left, right) in rows)
            TableRow(
              children: [
                cell(left, theme.textTheme.titleSmall),
                cell(right, theme.textTheme.bodyLarge),
              ],
            ),
        ],
      ),
    );
  }

  Widget _exampleCard(int i, Example e) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => widget.audio.speakReference(e.zh, asset: _rule.asset(i)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HanziText(
                      e.zh,
                      e.pinyin,
                      size: 26,
                      align: WrapAlignment.start,
                    ),
                    const SizedBox(height: 4),
                    Text(e.uk, style: theme.textTheme.titleSmall),
                    LiteralText(
                      e.literal,
                      shown: literalAlwaysShown(_rule.level),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.volume_up),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String text, VoidCallback? onTap, {Color? color}) => ActionChip(
    backgroundColor: color,
    label: Text(text, locale: zhLocale, style: const TextStyle(fontSize: 24)),
    onPressed: onTap,
  );

  List<Widget> _question(BuildContext context) {
    final theme = Theme.of(context);
    final e = _exercise;
    final good = Colors.green.withValues(alpha: 0.25);
    final bad = Colors.orange.withValues(alpha: 0.3);
    final (task, body, answer) = switch (e) {
      Arrange() => (
        e.extra.isEmpty ? 'Склади речення' : 'Склади речення (є зайве слово)',
        [
          Container(
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: theme.colorScheme.outline, width: 2),
              ),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final i in _chosen)
                  _chip(
                    _options[i],
                    _ok == null
                        ? () => setState(() => _chosen.remove(i))
                        : null,
                    color: _ok == null
                        ? null
                        : _ok!
                        ? good
                        : bad,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _options.length; i++)
                if (!_chosen.contains(i))
                  _chip(
                    _options[i],
                    _ok == null ? () => setState(() => _chosen.add(i)) : null,
                  ),
            ],
          ),
        ],
        e.words.join(),
      ),
      Gap() => (
        'Встав слово',
        [
          Text(
            e.sentence,
            locale: zhLocale,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 32),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              for (final (i, o) in _options.indexed)
                _chip(
                  o,
                  _ok == null
                      ? () {
                          _picked = i;
                          _answer(o == e.options.first);
                        }
                      : null,
                  color: _ok == null
                      ? null
                      : o == e.options.first
                      ? good
                      : i == _picked
                      ? bad
                      : null,
                ),
            ],
          ),
        ],
        e.sentence.replaceFirst('＿', e.options.first),
      ),
      FindError() => (
        'Знайди помилку: торкнись зайвого або хибного слова',
        [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, w) in e.words.indexed)
                _chip(
                  w,
                  _ok == null
                      ? () {
                          _picked = i;
                          _answer(i == e.wrong);
                        }
                      : null,
                  color: _ok == null
                      ? null
                      : i == e.wrong
                      ? good
                      : i == _picked
                      ? bad
                      : null,
                ),
            ],
          ),
        ],
        e.right,
      ),
    };
    return [
      Text(task, style: theme.textTheme.labelLarge),
      const SizedBox(height: 4),
      Text(e.uk, style: theme.textTheme.titleLarge),
      const SizedBox(height: 16),
      ...body,
      if (_ok != null) ...[
        const SizedBox(height: 20),
        Row(
          children: [
            Icon(
              _ok! ? Icons.check_circle : Icons.info,
              color: _ok! ? goodColor(context) : almostColor(context),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _ok! ? 'Правильно' : 'Не зовсім. Правильно: $answer',
                locale: zhLocale,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(e.why, style: theme.textTheme.bodyLarge),
      ],
    ];
  }

  List<Widget> _summary(BuildContext context) {
    final theme = Theme.of(context);
    return [
      const SizedBox(height: 32),
      Text(
        '$_right з ${_rule.exercises.length}',
        textAlign: TextAlign.center,
        style: theme.textTheme.displaySmall,
      ),
      const SizedBox(height: 8),
      Text(
        _score >= 70
            ? 'Правило засвоєно. Воно лишається в розділі «Граматика».'
            : 'Перечитай правило ще раз, воно в розділі «Граматика».',
        textAlign: TextAlign.center,
        style: theme.textTheme.titleMedium,
      ),
      const SizedBox(height: 16),
      Center(
        child: TextButton.icon(
          onPressed: () => setState(() {
            _right = 0;
            _step = -1;
          }),
          icon: const Icon(Icons.replay),
          label: const Text('Ще раз'),
        ),
      ),
    ];
  }
}
