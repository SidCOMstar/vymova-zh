import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'audio.dart';
import 'daily.dart';
import 'grammar_screen.dart';
import 'landmark.dart' show cardColor;
import 'lesson.dart';
import 'letters.dart';
import 'letters_screen.dart';
import 'menu_screens.dart' show groupFinished, planGroups, rewards;
import 'progress.dart';
import 'talk_screen.dart';
import 'themes.dart';
import 'words.dart';
import 'writing_screen.dart';

/// Веде через «Заняття на сьогодні»: крок → «Далі» → крок → «На сьогодні все».
/// Вийти можна будь-коли: пройдені кроки збережено.
class DayScreen extends StatefulWidget {
  const DayScreen({
    super.key,
    required this.plan,
    required this.audio,
    required this.progress,
  });

  final DayPlan plan;
  final AudioService audio;
  final Progress progress;

  @override
  State<DayScreen> createState() => _DayScreenState();
}

class _DayScreenState extends State<DayScreen> {
  late DayPlan _plan = widget.plan;
  bool _between = false;
  List<Word> _skipped = const [];

  /// Номер заняття: «Хочу ще» починає нове з новими екранами.
  int _round = 0;

  Progress get _p => widget.progress;

  @override
  void initState() {
    super.initState();
    unawaited(savePlan(_p, _plan));
  }

  Future<void> _done([List<Word> skipped = const []]) async {
    final next = await finishStep(_p, _plan);
    if (!mounted) return;
    setState(() {
      _plan = next;
      _skipped = skipped;
      _between = true;
    });
    if (next.finished) await _countRewards();
  }

  Future<void> _more() async {
    final plan = buildPlan(_p);
    await savePlan(_p, plan);
    if (!mounted) return;
    setState(() {
      _plan = plan;
      _between = false;
      _round++;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_plan.finished) return _finish(context);
    if (_between) return _next(context);
    final step = _plan.steps[_plan.done];
    final key = ValueKey((_round, _plan.done));
    LessonScreen lesson(LessonMode mode) => LessonScreen(
      key: key,
      title: step.title,
      words: step.words,
      audio: widget.audio,
      progress: _p,
      mode: mode,
      reading: step.reading,
      groupId: mode == LessonMode.learn ? step.group?.id : null,
      onDone: _done,
    );
    return switch (step.kind) {
      StepKind.tone => _tone(step, key, lesson),
      StepKind.recall => lesson(LessonMode.recall),
      StepKind.learn => lesson(LessonMode.learn),
      StepKind.sentences => lesson(LessonMode.sentences),
      StepKind.rule => RuleScreen(
        key: key,
        queue: [step.rule!],
        audio: widget.audio,
        progress: _p,
        onDone: _done,
      ),
      StepKind.talk => TalkScreen(
        key: key,
        talk: step.talk!,
        audio: widget.audio,
        progress: _p,
        onDone: _done,
      ),
    };
  }

  /// Розминка: сторінка звуків, потім слова, де не вийшов тон.
  Widget _tone(
    DayStep step,
    Key key,
    LessonScreen Function(LessonMode) lesson,
  ) {
    final letter = step.letter;
    final words = step.words.isNotEmpty;
    if (letter != null && !(words && _p.lettersDone.contains(letter.char))) {
      return LetterScreen(
        key: ValueKey((key, 'letter')),
        index: letters.indexOf(letter),
        audio: widget.audio,
        progress: _p,
        onDone: words ? () => setState(() {}) : _done,
      );
    }
    return lesson(LessonMode.tones);
  }

  /// Слова, які пропустили, бо не могли говорити.
  Widget _skippedNote() => _skipped.isEmpty
      ? const SizedBox()
      : Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            'Без вимови лишилося: ${_skipped.map((w) => w.zh).join(', ')}. '
            'Нічого страшного: ми повернемося до них наступного разу.',
            textAlign: TextAlign.center,
          ),
        );

  /// Між кроками: що вже зроблено і що далі.
  Widget _next(BuildContext context) {
    final theme = Theme.of(context);
    final step = _plan.steps[_plan.done];
    return _Page(
      title: 'Заняття · ${_plan.done} з ${_plan.steps.length}',
      content: [
        Text(
          'Чудово, є!',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: 16),
        DayCard(child: DaySteps(plan: _plan)),
        _skippedNote(),
      ],
      buttons: [
        BigButton(
          label: switch (step.kind) {
            StepKind.tone => 'Далі: тони',
            StepKind.recall => 'Далі: згадати слова',
            StepKind.learn => 'Далі: нові слова',
            StepKind.rule => 'Далі: правило',
            StepKind.sentences => 'Далі: речення',
            StepKind.talk =>
              step.talk!.isDialogue ? 'Далі: діалог' : 'Далі: речення',
          },
          onPressed: () => setState(() => _between = false),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Продовжу пізніше'),
        ),
      ],
    );
  }

  /// Можливості, відкриті цим заняттям.
  List<String> _fresh = const [];

  Future<void> _countRewards() async {
    final seen = _p.seenRewards;
    final now = [
      for (final g in groups)
        if (!seen.contains(g.id) && groupFinished(_p, g)) g,
    ];
    await _p.markRewardsSeen([for (final g in now) g.id]);
    if (!mounted) return;
    setState(() {
      _fresh = [for (final g in now) rewards[g.id]?.$2 ?? g.title];
    });
  }

  /// Що вже вмієш після цього заняття.
  String get _can {
    if (_fresh.isNotEmpty) return '${_fresh.last}!';
    final learned = _plan.steps.where((s) => s.kind == StepKind.learn);
    if (learned.isEmpty) {
      return _plan.review ? 'Старі слова знову свіжі.' : 'Ще один день є.';
    }
    final g = learned.first.group!;
    return g.words.every((w) => _p.isStarted(w.id))
        ? 'Усі слова теми «${g.title}» уже знайомі.'
        : 'Є нові слова з теми «${g.title}».';
  }

  /// Ієрогліф сьогоднішніх слів, який ще не писали.
  WritingItem? get _toWrite {
    final words = {
      for (final s in _plan.steps)
        if (s.kind == StepKind.learn || s.kind == StepKind.recall)
          for (final w in s.words) w.id,
    };
    return writingItems(planGroups(_p))
        .where((i) => words.contains(i.word.id) && !_p.isWritingStarted(i.char))
        .firstOrNull;
  }

  Future<void> _write(WritingItem item) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => WritingPracticeScreen(
          items: [item],
          audio: widget.audio,
          progress: _p,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _finish(BuildContext context) {
    final theme = Theme.of(context);
    final item = _toWrite;
    return _Page(
      title: 'Заняття',
      content: [
        Icon(Icons.check_circle_outline, size: 72, color: goodColor(context)),
        Text(
          'На сьогодні все!',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: 16),
        DayCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_can, style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(knownText(_p, [for (final g in groups) ...g.words])),
              const SizedBox(height: 8),
              PartBar(progress: _p),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TomorrowCard(progress: _p),
        _skippedNote(),
      ],
      buttons: [
        BigButton(label: 'Готово', onPressed: () => Navigator.pop(context)),
        TextButton(onPressed: _more, child: const Text('Хочу ще')),
        if (item != null)
          TextButton(
            onPressed: () => _write(item),
            child: Text(
              'За бажанням: написати ієрогліф ${item.char}',
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}

/// «Знайомих слів 18, вивчених 14.»
String knownText(Progress p, List<Word> words) {
  final known = words.where((w) => p.isStarted(w.id)).length;
  final learned = p.learnedCount(words.map((w) => w.id));
  return 'Знайомих слів $known, вивчених $learned. '
      'Слово вивчене після трьох різних днів.';
}

/// Частина рівня, яку вчимо зараз: перша, де ще є невивчені слова.
({String level, int part, List<Word> words}) currentPart(Progress p) {
  final g = planGroups(p)
      .firstWhere((g) => !groupFinished(p, g), orElse: () => groups.last);
  return (
    level: g.level,
    part: g.part,
    words: [
      for (final x in groups)
        if (x.level == g.level && x.part == g.part) ...x.words,
    ],
  );
}

/// Смужка частини рівня: темне вивчене, світліше знайоме.
class PartBar extends StatelessWidget {
  const PartBar({super.key, required this.progress});

  final Progress progress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final words = currentPart(progress).words;
    final known = words.where((w) => progress.isStarted(w.id)).length;
    final learned = progress.learnedCount(words.map((w) => w.id));
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: Stack(
        children: [
          LinearProgressIndicator(
            value: known / words.length,
            minHeight: 9,
            color: scheme.primary.withValues(alpha: 0.45),
          ),
          LinearProgressIndicator(
            value: learned / words.length,
            minHeight: 9,
            backgroundColor: Colors.transparent,
          ),
        ],
      ),
    );
  }
}

/// Екран заняття: вміст посередині, кнопки внизу. На малому екрані гортається.
class _Page extends StatelessWidget {
  const _Page({
    required this.title,
    required this.content,
    required this.buttons,
  });

  final String title;
  final List<Widget> content;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title), backgroundColor: brandLight(context)),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: content,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            ...buttons,
          ],
        ),
      ),
    ),
  );
}

class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    final theme = Theme.of(context);
    return SizedBox(
      height: 60,
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 32),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: theme.colorScheme.onPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DayCard extends StatelessWidget {
  const DayCard({super.key, required this.child, this.strong = false});

  final Widget child;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cardColor(scheme),
        border: strong
            ? Border.all(color: scheme.primary, width: 1.5)
            : Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.all(14),
      child: child,
    );
  }
}

/// Кроки заняття: пройдені з галочкою.
class DaySteps extends StatelessWidget {
  const DaySteps({super.key, required this.plan});

  final DayPlan plan;

  static IconData _icon(DayStep s) => switch (s.kind) {
    StepKind.tone => Icons.graphic_eq,
    StepKind.recall =>
      s.reading.isEmpty ? Icons.history : Icons.visibility_outlined,
    StepKind.learn => Icons.add_circle_outline,
    StepKind.rule => Icons.rule,
    StepKind.sentences => Icons.short_text,
    StepKind.talk =>
      s.talk!.isDialogue ? Icons.forum_outlined : Icons.short_text,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      children: [
        for (final (i, s) in plan.steps.indexed) ...[
          if (i > 0) const Divider(height: 13),
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: i < plan.done
                    ? goodColor(context)
                    : scheme.primaryContainer,
                child: Icon(
                  i < plan.done ? Icons.check : _icon(s),
                  size: 22,
                  color: i < plan.done
                      ? scheme.surface
                      : scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      s.about,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class TomorrowCard extends StatelessWidget {
  const TomorrowCard({super.key, required this.progress});

  final Progress progress;

  @override
  Widget build(BuildContext context) => DayCard(
    strong: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Завтра', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(tomorrowText(progress)),
      ],
    ),
  );
}
