import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'audio.dart';
import 'cards.dart';
import 'goal.dart';
import 'guide.dart';
import 'grammar_screen.dart';
import 'lesson.dart';
import 'level_test.dart';
import 'letters.dart';
import 'landmark.dart';
import 'letters_screen.dart';
import 'menu_screens.dart';
import 'military.dart';
import 'military_screen.dart';
import 'pictures.dart';
import 'progress.dart';
import 'select_screen.dart';
import 'talk_screen.dart';
import 'themes.dart';
import 'voice_test_screen.dart';
import 'words.dart';
import 'writing_screen.dart';
import 'edition.dart';

/// Головний екран: одна сторінка без прокрутки.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.audio, required this.progress});

  final AudioService audio;
  final Progress progress;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Progress get _p => widget.progress;

  // Що підсвічує знайомство з екраном.
  final _menuKey = GlobalKey();
  final _streakKey = GlobalKey();
  final _levelKey = GlobalKey();
  final _wordsKey = GlobalKey();
  final _lettersKey = GlobalKey();
  final _selectKey = GlobalKey();
  final _startKey = GlobalKey();
  final _talksKey = GlobalKey();
  final _grammarKey = GlobalKey();
  final _writeKey = GlobalKey();
  final _rewardsKey = GlobalKey();
  bool _guiding = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _checkThemes();
      // Спершу показуємо, що де, потім тест голосу.
      await _guide();
      if (mounted && !_p.voiceAsked) {
        await _push(VoiceTestScreen(audio: widget.audio, progress: _p));
      }
    });
  }

  /// Новий рівень відкриває новий колір і значок: показуємо це.
  Future<void> _checkThemes() async {
    final fresh = await refreshThemes(_p);
    if (fresh == null || !mounted) return;
    final level = levelById(fresh.levelId);
    final manual = _p.chosenTheme != null;
    final turnOn = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(fresh.icon, size: 48, color: fresh.seed),
        title: const Text('Новий колір і значок!'),
        content: Text(
          'Ти дійшов до рівня ${level.id}. Нагорода: тема «${fresh.name}» '
          'і значок «${fresh.badge}».'
          '${manual ? '' : '\n\nКолір уже змінено.'} '
          'Будь-який відкритий колір можна обрати в Налаштуваннях.',
        ),
        actions: [
          if (manual)
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Залишити старий'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(context, manual),
            child: Text(manual ? 'Увімкнути' : 'Чудово'),
          ),
        ],
      ),
    );
    if (turnOn == true) {
      await _p.setChosenTheme(fresh.levelId);
      themeNotifier.value = activeTheme(_p);
    }
  }

  /// Знайомство: при першому запуску або коли його ввімкнули знову.
  Future<void> _guide() async {
    if (_guiding || !mounted) return;
    if (_p.guideDone.contains(GuideSection.home.name)) return;
    _guiding = true;
    try {
      if (!await askGuide(context, _p) || !mounted) return;
      final lettersLeft = _p.lettersDone.length < letters.length;
      await runGuide(context, _p, GuideSection.home, [
        const GuideStep(
          null,
          'Вітаю у $appName!',
          'Покажу, що за що відповідає. Це займе хвилину. Можна пропустити '
              'цей розділ або всі підказки одразу.',
        ),
        GuideStep(
          _startKey,
          'Почати тренування',
          'Головна кнопка. Слухаєш слово, повторюєш у мікрофон і бачиш, які '
              'склади й тони почув телефон. Застосунок сам пропонує нові слова '
              'і повторення.',
        ),
        GuideStep(
          _levelKey,
          'Твій рівень',
          'Скільки слів рівня HSK вже вивчено, скільки чекає на повторення '
              'і скільки хвилин ти займаєшся сьогодні.',
        ),
        GuideStep(
          _wordsKey,
          'Слова',
          'Тут видно, що вчимо зараз. Торкнись, щоб обрати іншу тему.',
        ),
        if (lettersLeft)
          GuideStep(
            _lettersKey,
            'Тони',
            'У китайській висота голосу змінює слово. З нуля краще почати '
                'звідси.',
          )
        else
          GuideStep(
            _lettersKey,
            'Тема в картинці',
            'Картинка до слів, які вчимо зараз. Торкнись, щоб обрати іншу '
                'тему.',
          ),
        GuideStep(
          _selectKey,
          'Вибір слів і рівня',
          'Усі рівні й теми. Можна обрати кілька груп слів одразу.',
        ),
        GuideStep(
          _talksKey,
          'Речення та діалоги',
          'Цілі фрази й розмови: співрозмовник говорить, а ти відповідаєш. '
              'Тут же записи носіїв мови.',
        ),
        GuideStep(
          _grammarKey,
          'Граматика',
          'Правила з поясненнями українською, прикладами і вправами.',
        ),
        GuideStep(
          _writeKey,
          'Писати ієрогліфи',
          'Пишеш пальцем, а застосунок перевіряє порядок і напрям рисок.',
        ),
        GuideStep(
          _rewardsKey,
          'Нагороди',
          'За кожну вивчену групу тут з\'являється те, що ти вже вмієш.',
        ),
        GuideStep(
          _streakKey,
          'Дні поспіль',
          'Скільки днів ти займаєшся без перерви. Торкнись, щоб побачити '
              'статистику.',
        ),
        GuideStep(
          _menuKey,
          'Меню',
          'Тут словник, картки, військовий курс і налаштування. Відкрий, '
              'коли захочеш, і я покажу кожен розділ.',
        ),
      ]);
    } finally {
      _guiding = false;
    }
  }

  List<Word> get _due => [
    for (final g in allGroups)
      for (final w in g.words)
        if (_p.isDue(w.id)) w,
  ];

  /// Перша група, у якій є слова, яких ще не почали вчити.
  WordGroup? get _firstUnfinished {
    for (final g in planGroups(_p)) {
      if (g.words.any((w) => !_p.isStarted(w.id))) return g;
    }
    return null;
  }

  List<WordGroup> get _selectedGroups {
    final ids = _p.selectedGroups;
    return allGroups.where((g) => ids.contains(g.id)).toList();
  }

  /// Група, картинку якої показуємо на головній.
  WordGroup get _pictureGroup {
    final selected = _selectedGroups;
    if (selected.isNotEmpty) return selected.first;
    return _firstUnfinished ?? planGroups(_p).last;
  }

  /// Що саме тренуємо: назва і слова.
  (String, List<Word>) get _plan {
    final selected = _selectedGroups;
    if (selected.isNotEmpty) {
      return (
        selected.map((g) => g.title).join(', '),
        [for (final g in selected) ...g.words],
      );
    }
    final due = _due;
    if (due.isNotEmpty) return ('Повторення', due);
    final g = _firstUnfinished ?? planGroups(_p).first;
    return (g.title, g.words);
  }

  Future<void> _push(Widget screen) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    if (!mounted) return;
    setState(() {});
    await _checkThemes();
    await _guide();
  }

  Future<void> _start() {
    final (title, words) = _plan;
    return _push(
      LessonScreen(
        title: title,
        words: words,
        audio: widget.audio,
        progress: _p,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final theme = Theme.of(context);
    final level = currentLevel(p);
    final ids = [
      for (final g in groupsOfLevel(level.id)) ...g.words.map((w) => w.id),
    ];
    final learned = p.learnedCount(ids);
    final due = _due;
    final cardsDue = dueCards(p).length;
    final today = p.minutesOn(DateTime.now());
    final (planTitle, planWords) = _plan;
    final planLearned = p.learnedCount(planWords.map((w) => w.id));
    final lettersDone = p.lettersDone;
    final nextLetter = letters.firstWhere(
      (l) => !lettersDone.contains(l.char),
      orElse: () => letters.first,
    );
    final finishedGroups = groups.where((g) => groupFinished(p, g)).toList();
    final testLevel = levelWaitingForTest(p);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: brandLight(context),
        leading: Builder(
          builder: (context) => IconButton(
            key: _menuKey,
            tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
            onPressed: () => Scaffold.of(context).openDrawer(),
            icon: const Icon(Icons.menu),
          ),
        ),
        title: Row(
          children: [
            Icon(brandIcon(context), color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(appName)),
            ),
          ],
        ),
        actions: [
          _StreakChip(
            key: _streakKey,
            days: p.currentStreak(),
            onTap: () => _push(StatsScreen(progress: p)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      drawer: _Menu(progress: p, audio: widget.audio, open: _push),
      body: LandmarkBackground(
        levelId: themeNotifier.value.levelId,
        // Внизу кнопки: силует стоїть одразу над ними.
        bottom: 304 + MediaQuery.paddingOf(context).bottom,
        child: SafeArea(
          child: _FitOrScroll(
            minHeight: MediaQuery.textScalerOf(context).scale(590),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Прогрес рівня
                _Block(
                  key: _levelKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${level.title} · вивчено $learned/${ids.length}',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: learned / ids.length,
                        minHeight: 8,
                      ),
                      const SizedBox(height: 6),
                      if (testLevel != null)
                        InkWell(
                          onTap: () => _push(
                            LevelTestScreen(
                              level: testLevel,
                              audio: widget.audio,
                              progress: p,
                            ),
                          ),
                          child: Text(
                            '${testLevel.title} вивчено! Пройди тест вимови →',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        )
                      else
                        Text(
                          due.isEmpty && cardsDue == 0
                              ? 'Прогрес рівня · сьогодні повторювати нічого'
                              : due.isEmpty
                              ? 'На повторення чекає карток: $cardsDue'
                              : 'На повторення чекає слів: ${due.length}'
                                    '${cardsDue == 0 ? '' : ', карток: $cardsDue'}',
                          style: theme.textTheme.bodySmall,
                        ),
                      const SizedBox(height: 2),
                      InkWell(
                        onTap: () async {
                          await chooseDailyGoal(context, p);
                          if (mounted) setState(() {});
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Icon(
                                today >= p.dailyMinutes
                                    ? Icons.check_circle
                                    : Icons.timer_outlined,
                                size: 16,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Сьогодні $today з ${p.dailyMinutes} хв',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                              Icon(
                                Icons.edit_outlined,
                                size: 16,
                                color: theme.colorScheme.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Над картками лишаємо місце для визначного місця.
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) => Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Що вивчаємо',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: cardsHeight(
                            box.maxHeight -
                                8 -
                                MediaQuery.textScalerOf(context).scale(20),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _InfoCard(
                                  key: _wordsKey,
                                  icon: Icons.menu_book_outlined,
                                  title: 'Слова',
                                  value: planTitle,
                                  detail:
                                      '$planLearned з ${planWords.length} вивчено',
                                  progress: planWords.isEmpty
                                      ? 0
                                      : planLearned / planWords.length,
                                  onTap: () => _push(
                                    SelectScreen(
                                      audio: widget.audio,
                                      progress: p,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: lettersDone.length == letters.length
                                    ? _PictureCard(
                                        key: _lettersKey,
                                        group: _pictureGroup,
                                        onTap: () => _push(
                                          SelectScreen(
                                            audio: widget.audio,
                                            progress: p,
                                          ),
                                        ),
                                      )
                                    : _InfoCard(
                                        key: _lettersKey,
                                        icon: Icons.graphic_eq,
                                        title: 'Тони',
                                        value:
                                            lettersDone.length == letters.length
                                            ? 'Усі пройдено'
                                            : nextLetter.name,
                                        detail:
                                            'Почни звідси · ${lettersDone.length}/${letters.length}',
                                        progress:
                                            lettersDone.length / letters.length,
                                        onTap: () => _push(
                                          LettersScreen(
                                            audio: widget.audio,
                                            progress: p,
                                          ),
                                        ),
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  key: _selectKey,
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () =>
                        _push(SelectScreen(audio: widget.audio, progress: p)),
                    child: const Row(
                      children: [
                        Expanded(child: Text('Вибір слів, груп слів та рівня')),
                        Icon(Icons.unfold_more),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  key: _startKey,
                  height: 60,
                  child: FilledButton.icon(
                    onPressed: _start,
                    icon: const Icon(Icons.play_arrow, size: 32),
                    label: Text(
                      'Почати тренування',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: theme.colorScheme.onPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  key: _talksKey,
                  height: 48,
                  child: FilledButton.tonalIcon(
                    onPressed: () =>
                        _push(TalkListScreen(audio: widget.audio, progress: p)),
                    icon: const Icon(Icons.forum_outlined),
                    label: const Text('Речення та діалоги'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: _grammarKey,
                          onPressed: () => _push(
                            GrammarListScreen(audio: widget.audio, progress: p),
                          ),
                          icon: const Icon(Icons.rule),
                          label: const _OneLine('Граматика'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: _writeKey,
                          onPressed: () => _push(
                            WritingScreen(audio: widget.audio, progress: p),
                          ),
                          icon: const Icon(Icons.draw_outlined),
                          label: const _OneLine('Писати'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Нагороди
                Container(
                  key: _rewardsKey,
                  decoration: BoxDecoration(
                    color: brandLight(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: finishedGroups.isEmpty
                      ? const SizedBox(
                          height: 48,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Нагороди: пройди першу групу',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                      : _RewardCarousel(
                          ids: [for (final g in finishedGroups) g.id],
                          titles: {
                            for (final g in finishedGroups) g.id: g.title,
                          },
                          progress: p,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Висота карток «Слова» і «Тони»: на малому екрані все вільне місце,
/// на великому близько половини.
double cardsHeight(double free) => max(0, min(free, max(150, free * 0.5)));

/// Напис кнопки в один рядок; завеликий стискається.
class _OneLine extends StatelessWidget {
  const _OneLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text));
}

/// Займає весь екран, а коли екран малий чи текст великий, прокручується.
class _FitOrScroll extends StatelessWidget {
  const _FitOrScroll({
    required this.minHeight,
    required this.padding,
    required this.child,
  });

  final double minHeight;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: Container(
        height: max(box.maxHeight, minHeight),
        padding: padding,
        child: child,
      ),
    ),
  );
}

/// Картинка до групи слів: своя або схожої групи (див. pictures.dart).
/// Поки жодної картинки немає, показуємо значок нагороди групи.
class _PictureCard extends StatelessWidget {
  const _PictureCard({super.key, required this.group, required this.onTap});

  final WordGroup group;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emoji = Center(
      child: Text(
        rewards[group.id]?.$1 ?? (group.level == 'mil' ? '🎖️' : '⭐'),
        style: const TextStyle(fontSize: 56),
      ),
    );
    return Material(
      color: cardColor(scheme),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _picture(pictureIds(group.id), emoji)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Text(
                group.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Пробує картинки [ids] по черзі (.webp, потім .png і .jpg), а якщо жодної
/// немає, показує [fallback].
Widget _picture(List<String> ids, Widget fallback) {
  if (ids.isEmpty) return fallback;
  final id = ids.first;
  Widget tryExt(List<String> exts) {
    if (exts.isEmpty) return _picture(ids.sublist(1), fallback);
    return Image.asset(
      'assets/images/$id.${exts.first}',
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => tryExt(exts.sublist(1)),
    );
  }

  return tryExt(const ['webp', 'png', 'jpg']);
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.detail,
    required this.progress,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final String detail;
  final double progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: cardColor(scheme),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: LayoutBuilder(
          builder: (context, box) {
            // Маленький екран: назва в один рядок, а на зовсім малому без деталей.
            final compact = box.maxHeight < 150;
            final tiny = box.maxHeight < 110;
            return Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 20, color: scheme.primary),
                      const SizedBox(width: 6),
                      Text(title, style: theme.textTheme.labelLarge),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    value,
                    maxLines: compact ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                  if (!tiny) ...[
                    const SizedBox(height: 4),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: progress, minHeight: 6),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RewardCarousel extends StatefulWidget {
  const _RewardCarousel({
    required this.ids,
    required this.titles,
    required this.progress,
  });

  final List<String> ids;
  final Map<String, String> titles;
  final Progress progress;

  @override
  State<_RewardCarousel> createState() => _RewardCarouselState();
}

class _RewardCarouselState extends State<_RewardCarousel> {
  static const _newHold = Duration(minutes: 3);
  static const _step = Duration(minutes: 1);

  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _showNewOrRotate();
  }

  @override
  void didUpdateWidget(covariant _RewardCarousel old) {
    super.didUpdateWidget(old);
    if (_index >= widget.ids.length) _index = 0;
    _showNewOrRotate();
  }

  void _showNewOrRotate() {
    final seen = widget.progress.seenRewards;
    final fresh = widget.ids.lastIndexWhere((id) => !seen.contains(id));
    if (fresh >= 0) {
      _index = fresh;
      widget.progress.markRewardsSeen(widget.ids);
      _schedule(_newHold);
    } else if (_timer == null) {
      _schedule(_step);
    }
  }

  void _schedule(Duration d) {
    _timer?.cancel();
    _timer = Timer(d, _next);
  }

  void _next() {
    if (!mounted) return;
    setState(() => _index = (_index + 1) % widget.ids.length);
    _schedule(_step);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.ids.isEmpty) return const SizedBox(height: 48);
    final id = widget.ids[_index];
    final reward = rewards[id];
    final count = widget.ids.length;
    return InkWell(
      onTap: count > 1 ? _next : null,
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 48,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: Row(
            key: ValueKey(id),
            children: [
              Text(
                '${_index + 1}/$count',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(width: 12),
              Text(reward?.$1 ?? '⭐', style: const TextStyle(fontSize: 28)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  reward?.$2 ?? widget.titles[id] ?? id,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Скільки днів поспіль займаєшся: вогник у верхній панелі.
class _StreakChip extends StatelessWidget {
  const _StreakChip({super.key, required this.days, required this.onTap});

  final int days;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: 'Днів поспіль: $days',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.local_fire_department,
                color: days > 0 ? Colors.deepOrange : theme.disabledColor,
              ),
              const SizedBox(width: 2),
              Text('$days', style: theme.textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cardColor(scheme),
        border: Border.all(color: scheme.primary, width: 1.5),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(12),
      child: child,
    );
  }
}

class _Menu extends StatefulWidget {
  const _Menu({
    required this.progress,
    required this.audio,
    required this.open,
  });

  final Progress progress;
  final AudioService audio;
  final Future<void> Function(Widget) open;

  @override
  State<_Menu> createState() => _MenuState();
}

class _MenuState extends State<_Menu> {
  final _dictionaryKey = GlobalKey();
  final _cardsKey = GlobalKey();
  final _militaryKey = GlobalKey();
  final _lettersKey = GlobalKey();
  final _grammarKey = GlobalKey();
  final _writeKey = GlobalKey();
  final _testKey = GlobalKey();
  final _helpKey = GlobalKey();
  final _settingsKey = GlobalKey();
  final _statsKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // Меню виїжджає чверть секунди: спершу дочекаємось.
    Future<void>.delayed(const Duration(milliseconds: 350), _guide);
  }

  Future<void> _guide() async {
    if (!mounted) return;
    await runGuide(context, widget.progress, GuideSection.menu, [
      GuideStep(
        _dictionaryKey,
        'Словник',
        'Усі слова застосунку, більше дев\'яти тисяч. Шукай українською, піньїнем або ієрогліфами.',
      ),
      GuideStep(
        _cardsKey,
        'Картки',
        'Слова понад уроки: бачиш і чуєш, потім обираєш відповідь.',
      ),
      GuideStep(
        _militaryKey,
        'Військовий курс',
        'Звання, техніка, команди й скорочення. Окремо від основного плану.',
      ),
      GuideStep(
        _lettersKey,
        'Піньїнь і тони',
        'Як читається піньїнь і як звучать чотири тони.',
      ),
      GuideStep(
        _grammarKey,
        'Граматика',
        'Усі правила за рівнями HSK, з прикладами й вправами.',
      ),
      GuideStep(
        _writeKey,
        'Писати ієрогліфи',
        'Спершу дивишся, потім обводиш, потім пишеш із пам\'яті.',
      ),
      GuideStep(
        _testKey,
        'Тест вимови',
        'Коротка перевірка на кожен рівень. Після неї можна перейти вище.',
      ),
      GuideStep(
        _helpKey,
        'Як вчитися',
        'Коли слово вважається вивченим. Тут можна ввімкнути ці підказки знову.',
      ),
      GuideStep(
        _settingsKey,
        'Налаштування',
        'Світлий чи темний вигляд, тест голосу, мікрофон, кольори і копія прогресу.',
      ),
      GuideStep(
        _statsKey,
        'Статистика',
        'Скільки хвилин і слів у тебе за тиждень.',
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.progress;
    final audio = widget.audio;
    void go(Widget screen) {
      Navigator.pop(context);
      widget.open(screen);
    }

    final cardsDue = dueCards(progress).length;
    return Drawer(
      child: ListView(
        // Усі рядки одразу: підказки мають знайти й нижні.
        scrollCacheExtent: const ScrollCacheExtent.pixels(2000),
        children: [
          DrawerHeader(
            decoration: BoxDecoration(color: brandLight(context)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  brandIcon(context),
                  size: 32,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text('Меню $appName', style: TextStyle(fontSize: 26)),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('Профіль'),
            onTap: () => go(ProfileScreen(progress: progress)),
          ),
          ListTile(
            key: _dictionaryKey,
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('Словник'),
            onTap: () => go(DictionaryScreen(progress: progress, audio: audio)),
          ),
          ListTile(
            key: _cardsKey,
            leading: const Icon(Icons.style_outlined),
            title: const Text('Картки'),
            subtitle: Text(
              cardsDue == 0
                  ? 'Більше слів, ніж в уроках'
                  : 'Повторити: $cardsDue',
            ),
            onTap: () => go(CardsScreen(audio: audio, progress: progress)),
          ),
          ListTile(
            key: _militaryKey,
            leading: const Icon(Icons.military_tech_outlined),
            title: const Text('Військовий курс'),
            onTap: () => go(MilitaryScreen(audio: audio, progress: progress)),
          ),
          ListTile(
            key: _lettersKey,
            leading: const Icon(Icons.graphic_eq),
            title: const Text('Піньїнь і тони'),
            onTap: () => go(LettersScreen(audio: audio, progress: progress)),
          ),
          ListTile(
            key: _grammarKey,
            leading: const Icon(Icons.rule),
            title: const Text('Граматика'),
            onTap: () =>
                go(GrammarListScreen(audio: audio, progress: progress)),
          ),
          ListTile(
            key: _writeKey,
            leading: const Icon(Icons.draw_outlined),
            title: const Text('Писати ієрогліфи'),
            onTap: () => go(WritingScreen(audio: audio, progress: progress)),
          ),
          ListTile(
            key: _testKey,
            leading: const Icon(Icons.record_voice_over_outlined),
            title: const Text('Тест вимови'),
            onTap: () =>
                go(LevelTestListScreen(audio: audio, progress: progress)),
          ),
          ListTile(
            key: _helpKey,
            leading: const Icon(Icons.help_outline),
            title: const Text('Як вчитися'),
            onTap: () => go(RulesScreen(progress: progress)),
          ),
          ListTile(
            key: _settingsKey,
            leading: const Icon(Icons.settings_outlined),
            title: const Text('Налаштування'),
            onTap: () => go(SettingsScreen(progress: progress, audio: audio)),
          ),
          ListTile(
            leading: const Icon(Icons.emoji_events_outlined),
            title: const Text('Досягнення'),
            onTap: () => go(AchievementsScreen(progress: progress)),
          ),
          ListTile(
            key: _statsKey,
            leading: const Icon(Icons.bar_chart),
            title: const Text('Статистика'),
            onTap: () => go(StatsScreen(progress: progress)),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Про додаток'),
            onTap: () {
              final outer = Navigator.of(context).context;
              Navigator.pop(context);
              showAbout(outer);
            },
          ),
        ],
      ),
    );
  }
}
