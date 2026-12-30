import 'package:material_ui/material_ui.dart';

import 'audio.dart';
import 'cards.dart';
import 'daily.dart';
import 'day_screen.dart';
import 'goal.dart';
import 'guide.dart';
import 'grammar_screen.dart';
import 'level_test.dart';
import 'landmark.dart';
import 'letters_screen.dart';
import 'menu_screens.dart';
import 'military_screen.dart';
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
  final _dayKey = GlobalKey();
  final _startKey = GlobalKey();
  final _talksKey = GlobalKey();
  final _grammarKey = GlobalKey();
  final _writeKey = GlobalKey();
  final _selectKey = GlobalKey();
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
    if (_p.guideDone.contains(GuideSection.today.name)) return;
    _guiding = true;
    try {
      if (!await askGuide(context, _p) || !mounted) return;
      await runGuide(context, _p, GuideSection.today, [
        const GuideStep(
          null,
          'Вітаю у $appName!',
          'Покажу, що за що відповідає. Це займе хвилину. Можна пропустити '
              'цей розділ або всі підказки одразу.',
        ),
        GuideStep(
          _dayKey,
          'Заняття на сьогодні',
          'Застосунок сам обирає, що робити: тони, старі слова, нові слова, '
              'правило, речення чи діалог. Тут же можна змінити час на день.',
        ),
        GuideStep(
          _startKey,
          'Почати',
          'Головна кнопка. Веде крок за кроком. Можна зупинитися і '
              'продовжити пізніше того самого дня.',
        ),
        GuideStep(
          _levelKey,
          'Твій шлях',
          'Темна смужка: вивчені слова. Світліша: ті, які вже знайомі.',
        ),
        GuideStep(
          _talksKey,
          'Діалоги',
          'Усі речення й розмови, а також записи носіїв мови.',
        ),
        GuideStep(
          _grammarKey,
          'Граматика',
          'Усі правила з поясненнями українською, прикладами і вправами.',
        ),
        GuideStep(
          _writeKey,
          'Писати ієрогліфи',
          'За бажанням: пишеш пальцем, а застосунок перевіряє порядок і '
              'напрям рисок.',
        ),
        GuideStep(
          _selectKey,
          'Вибір теми',
          'Хочеш іншу тему? Обери її, і вона буде в наступному занятті.',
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

  Future<void> _start(DayPlan plan) =>
      _push(DayScreen(plan: plan, audio: widget.audio, progress: _p));

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final theme = Theme.of(context);
    final plan = todayPlan(p);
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
        // Внизу плитки: силует стоїть одразу над ними.
        bottom: 96 + MediaQuery.paddingOf(context).bottom,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    // Усе одразу: підказки мають знайти й нижні картки.
                    scrollCacheExtent: const ScrollCacheExtent.pixels(1000),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    children: [
                      _today(context, plan),
                      const SizedBox(height: 12),
                      BigButton(
                        key: _startKey,
                        icon: plan.finished ? Icons.add : Icons.play_arrow,
                        label: plan.finished
                            ? 'Хочу ще'
                            : plan.done > 0
                            ? 'Продовжити'
                            : plan.number == 1 && !p.hasStudied
                            ? 'Почати перше заняття'
                            : 'Почати',
                        onPressed: () =>
                            _start(plan.finished ? buildPlan(p) : plan),
                      ),
                      const SizedBox(height: 12),
                      _way(context),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                _tiles(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Що робимо сьогодні. Після заняття: що буде завтра.
  Widget _today(BuildContext context, DayPlan plan) {
    final theme = Theme.of(context);
    final today = _p.minutesOn(DateTime.now());
    final goal = InkWell(
      onTap: () async {
        await chooseDailyGoal(context, _p);
        if (mounted) setState(() {});
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              today >= _p.dailyMinutes
                  ? Icons.check_circle
                  : Icons.timer_outlined,
              size: 18,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 6),
            Expanded(child: Text('Сьогодні $today з ${_p.dailyMinutes} хв')),
            Icon(
              Icons.edit_outlined,
              size: 18,
              color: theme.colorScheme.primary,
            ),
          ],
        ),
      ),
    );
    if (plan.finished) {
      return Column(
        key: _dayKey,
        children: [
          DayCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      size: 32,
                      color: goodColor(context),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'На сьогодні все!',
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                  ],
                ),
                goal,
              ],
            ),
          ),
          const SizedBox(height: 12),
          TomorrowCard(progress: _p),
        ],
      );
    }
    return DayCard(
      key: _dayKey,
      strong: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Заняття на сьогодні',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            plan.done > 0
                ? 'День ${plan.number}, лишилося приблизно '
                      '${countMinutes(plan.minutes)}'
                : 'День ${plan.number}, приблизно '
                      '${countMinutes(plan.minutes)}',
          ),
          if (plan.review)
            const Text('Сьогодні день повторення, без нових слів.'),
          goal,
          const SizedBox(height: 4),
          DaySteps(plan: plan),
        ],
      ),
    );
  }

  /// Скільки пройдено з частини рівня.
  Widget _way(BuildContext context) {
    final theme = Theme.of(context);
    final part = currentPart(_p);
    final testLevel = levelWaitingForTest(_p);
    final cardsDue = dueCards(_p).length;
    return DayCard(
      key: _levelKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${levelById(part.level).title}, частина ${part.part}: '
            '${countWords(part.words.length)}',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          PartBar(progress: _p),
          const SizedBox(height: 6),
          Text(knownText(_p, part.words), style: theme.textTheme.bodySmall),
          if (cardsDue > 0)
            Text(
              'Карток на повторення: $cardsDue. Вони в меню «Картки».',
              style: theme.textTheme.bodySmall,
            ),
          if (testLevel != null)
            InkWell(
              onTap: () => _push(
                LevelTestScreen(
                  level: testLevel,
                  audio: widget.audio,
                  progress: _p,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  '${testLevel.title} вивчено! Пройди тест вимови →',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Усі розділи під рукою, але не заважають головній кнопці.
  Widget _tiles() => Row(
    spacing: 8,
    children: [
      for (final (key, icon, text, screen) in [
        (
          _talksKey,
          Icons.forum_outlined,
          'Діалоги',
          () => TalkListScreen(audio: widget.audio, progress: _p) as Widget,
        ),
        (
          _grammarKey,
          Icons.rule,
          'Граматика',
          () => GrammarListScreen(audio: widget.audio, progress: _p),
        ),
        (
          _writeKey,
          Icons.draw_outlined,
          'Писати',
          () => WritingScreen(audio: widget.audio, progress: _p),
        ),
        (
          _selectKey,
          Icons.checklist,
          'Вибір теми',
          () => SelectScreen(audio: widget.audio, progress: _p),
        ),
      ])
        Expanded(
          child: _Tile(
            key: key,
            icon: icon,
            text: text,
            onTap: () => _push(screen()),
          ),
        ),
    ],
  );
}

/// Плитка розділу внизу головного екрана.
class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.icon,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: cardColor(scheme),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Column(
            children: [
              Icon(icon, color: scheme.primary),
              const SizedBox(height: 4),
              FittedBox(fit: BoxFit.scaleDown, child: Text(text)),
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
