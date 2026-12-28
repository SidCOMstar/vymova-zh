import 'package:material_ui/material_ui.dart';

import 'themes.dart';

import 'audio.dart';
import 'grammar.dart';
import 'grammar_screen.dart';
import 'lesson.dart';
import 'military.dart';
import 'phrases.dart';
import 'progress.dart';
import 'talk_screen.dart';
import 'words.dart';

/// Розділ «Військовий курс»: окремий від основного плану.
class MilitaryScreen extends StatefulWidget {
  const MilitaryScreen({
    super.key,
    required this.audio,
    required this.progress,
  });

  final AudioService audio;
  final Progress progress;

  @override
  State<MilitaryScreen> createState() => _MilitaryScreenState();
}

class _MilitaryScreenState extends State<MilitaryScreen> {
  Progress get _p => widget.progress;

  Future<void> _open(Widget screen) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    if (mounted) setState(() {});
  }

  void _learn(String title, List<Word> words) => _open(
    LessonScreen(title: title, words: words, audio: widget.audio, progress: _p),
  );

  Widget _header(String text) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }

  Widget _done(bool done) => done
      ? Icon(Icons.check_circle, color: goodColor(context))
      : const Icon(Icons.chevron_right);

  Widget _group(WordGroup g) {
    final learned = _p.learnedCount(g.words.map((w) => w.id));
    return ListTile(
      title: Text(g.title),
      subtitle: Text('Вивчено $learned з ${g.words.length}'),
      trailing: _done(learned == g.words.length),
      onTap: () => _learn(g.title, g.words),
    );
  }

  Widget _rule(Rule r) {
    final best = _p.ruleBest(r.id);
    return ListTile(
      leading: const Icon(Icons.menu_book_outlined),
      title: Text(r.title),
      subtitle: Text('${r.pattern}${best == null ? '' : '\nВправи: $best%'}'),
      trailing: _done(best != null && best >= 70),
      onTap: () =>
          _open(RuleScreen(queue: [r], audio: widget.audio, progress: _p)),
    );
  }

  Widget _talk(Talk t) => ListTile(
    leading: const Icon(Icons.forum_outlined),
    title: Text(t.title),
    subtitle: Text(t.about),
    trailing: _done(_p.talksDone.contains(t.id)),
    onTap: () => _open(TalkScreen(talk: t, audio: widget.audio, progress: _p)),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final words = [for (final g in militaryGroups) ...g.words];
    final learned = _p.learnedCount(words.map((w) => w.id));
    final due = [
      for (final w in words)
        if (_p.isDue(w.id)) w,
    ];
    final next = militaryGroups
        .where((g) => g.words.any((w) => !_p.isStarted(w.id)))
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('Військовий курс')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Вивчено $learned з ${words.length}',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: learned / words.length,
                    minHeight: 8,
                  ),
                  const SizedBox(height: 12),
                  if (due.isNotEmpty) ...[
                    FilledButton.icon(
                      onPressed: () => _learn('Повторення', due),
                      icon: const Icon(Icons.event_repeat),
                      label: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text('Повторити: ${due.length}'),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (next != null)
                    (due.isEmpty ? FilledButton.icon : FilledButton.tonalIcon)(
                      onPressed: () => _learn(next.title, next.words),
                      icon: const Icon(Icons.play_arrow),
                      label: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Далі: ${next.title}',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    'Курс не обов\'язковий. Краще починати після HSK 3: '
                    'приклади тут складніші. Китайські й українські звання '
                    'збігаються лише приблизно.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            _header('Як це влаштовано'),
            for (final r in militaryRules) _rule(r),
            _header('Слова'),
            for (final g in militaryGroups) _group(g),
            _header('Діалоги'),
            for (final t in militaryTalks) _talk(t),
          ],
        ),
      ),
    );
  }
}
