import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'audio.dart';
import 'backup.dart';
import 'cards.dart';
import 'hanzi_text.dart';
import 'lesson.dart' show requiredRepeats;
import 'letters.dart';
import 'goal.dart';
import 'military.dart';
import 'pinyin.dart';
import 'guide.dart';
import 'mic_test_screen.dart';
import 'progress.dart';
import 'phrases.dart' show allTalks;
import 'search.dart';
import 'themes.dart';
import 'voice_test_screen.dart';
import 'words.dart';
import 'writing_screen.dart';
import 'edition.dart';
import 'extra_words.dart';

/// Нагорода-можливість за повністю вивчену групу.
const rewards = <String, (String, String)>{
  'hello': ('👋', 'Привітаєшся, подякуєш і попрощаєшся'),
  'people': ('🙂', 'Скажеш, хто ти і хто поруч'),
  'who': ('🤝', 'Познайомишся з людиною'),
  'numbers': ('🔢', 'Порахуєш до ста і далі'),
  'family': ('👨‍👩‍👧', 'Розкажеш про свою сім\'ю'),
  'food': ('🍵', 'Попросиш чаю і скажеш, що хочеш їсти'),
  'day': ('📅', 'Домовишся на завтра'),
  'how': ('🌟', 'Опишеш, що навколо і як твої справи'),
  'where': ('📍', 'Спитаєш, де магазин чи лікарня'),
  'clock': ('⏰', 'Скажеш, котра година'),
  'date': ('🗓️', 'Назвеш день, місяць і свій вік'),
  'shop': ('🛍️', 'Спитаєш ціну і купиш, що треба'),
  'study': ('📖', 'Розкажеш, що вчиш китайську'),
  'around': ('🧑‍🤝‍🧑', 'Розкажеш, хто навколо тебе'),
  'daily': ('🛏️', 'Опишеш свій день від ранку до вечора'),
  'meals': ('🥟', 'Замовиш пельмені й баоцзи'),
  'room': ('🏠', 'Скажеш, що де стоїть удома'),
  'weather': ('🌦️', 'Поговориш про погоду'),
  'trip': ('🚆', 'Поясниш, чим і куди їдеш'),
  'talk': ('💬', 'Ввічливо спитаєш і подзвониш'),
  'fun': ('🎬', 'Запросиш у кіно'),
  'partday': ('🌅', 'Скажеш, коли і як довго'),
  'these': ('🤏', 'Поторгуєшся: трохи дешевше!'),
  'health': ('🩺', 'Поясниш лікарю, що болієш'),
  'schools': ('🎒', 'Розкажеш, хто де вчиться'),
  'doing': ('📱', 'Зателефонуєш другові'),
  'town': ('🚕', 'Поїдеш на таксі'),
  'colour': ('🎨', 'Купиш річ потрібного кольору'),
  'drinks': ('☕', 'Замовиш каву, чай і рибу'),
  'bodyh': ('💊', 'Скажеш, що в тебе болить'),
  'kin': ('👵', 'Познайомиш друга з родиною'),
  'side': ('🧭', 'Поясниш, що де стоїть'),
  'roads': ('🚇', 'Доїдеш на метро й автобусі'),
  'motion': ('🚪', 'Розрізниш «туди» і «сюди»'),
  'sport': ('⚽', 'Розкажеш про своє хобі'),
  'class': ('✏️', 'Перепитаєш учителя на уроці'),
  'help': ('🤝', 'Попросиш про допомогу'),
  'often': ('🔁', 'Скажеш, як часто і чи вже'),
  'link': ('🔗', 'Поясниш, чому так, а не інакше'),
  'world': ('🌏', 'Порівняєш, що краще'),
  'body3': ('🤒', 'Розкажеш лікарю про застуду'),
  'kitchen': ('🍜', 'Замовиш обід за меню'),
  'house3': ('🧹', 'Наведеш лад удома'),
  'wear': ('👟', 'Приміряєш одяг і взуття'),
  'nature3': ('🌳', 'Поговориш про пори року'),
  'compass': ('🗺️', 'Не заблукаєш у чужому місті'),
  'trip3': ('🧳', 'Полетиш із багажем і паспортом'),
  'people3': ('🧑‍💼', 'Опишеш людей навколо'),
  'feel': ('😊', 'Скажеш, що відчуваєш'),
  'school3': ('📚', 'Упораєшся з домашнім завданням'),
  'office': ('💼', 'Проведеш нараду й візьмеш вихідний'),
  'links3': ('🧩', 'Поєднаєш думки: якщо, крім, заради'),
  'timing': ('⏳', 'Скажеш «щойно», «нарешті» і «аж»'),
  'degree': ('⚖️', 'Купиш на ринку й порахуєш'),
  'handle': ('📦', 'Скажеш, що зробити з річчю'),
  'mind': ('💡', 'Висловиш думку і даси пораду'),
  'events3': ('🏆', 'Підеш на матч і на свято'),
  'society': ('📰', 'Поговориш про культуру і зміни'),
  'sorts': ('🔍', 'Знайдеш інше й вкажеш напрямок'),
  'dayto': ('🔋', 'Викрутишся, коли телефон сів'),
  'feel4': ('💗', 'Розкажеш, що в тебе на душі'),
  'char4': ('🦁', 'Опишеш характер людини'),
  'study4': ('🎓', 'Поговориш про навчання й книжки'),
  'job4': ('💼', 'Пройдеш співбесіду'),
  'trip4': ('🧳', 'Не загубишся, якщо рейс відклали'),
  'shop4': ('🏷️', 'Поговориш про ціну і якість'),
  'food4': ('🌶️', 'Скажеш, гостре чи солоне'),
  'home4': ('🔑', 'Орендуєш житло й наведеш лад'),
  'links4': ('🪢', 'Скажеш «навіть», «хоч би що», «інакше»'),
  'family4': ('👨‍👩‍👧', 'Розкажеш про рідних і рідний край'),
  'polite4': ('🙏', 'Вибачишся, запросиш і підтримаєш'),
  'nature4': ('🌲', 'Поговориш про ліс, море й погоду'),
  'moves4': ('✋', 'Штовхнеш, потягнеш, понесеш'),
  'links4b': ('🪜', 'Викладеш думку по порядку'),
  'media4': ('📱', 'Впораєшся з паролями й бланками'),
  'culture4': ('🎭', 'Підеш у театр і на концерт'),
  'city4': ('🚦', 'Знайдеш стоянку, метро й заправку'),
  'sport4': ('🏐', 'Запишешся до спортзалу'),
  'amount4': ('📊', 'Скажеш «більшість», «удвічі», «десь»'),
  'exam5': ('📝', 'Складеш іспит і поясниш на прикладі'),
  'work5': ('🗂️', 'Оформиш документи й поїдеш у відрядження'),
  'food5': ('🥮', 'Скуштуєш вуличну їжу й місячні пряники'),
  'shop5': ('🛍️', 'Не заплутаєшся в китайських знижках'),
  'way5': ('🛫', 'Зробиш пересадку в аеропорту'),
  'event5': ('🎉', 'Влаштуєш вечірку й виграєш приз'),
  'heart5': ('💭', 'Поділишся думкою та ідеєю'),
  'act5': ('👆', 'Натиснеш, повернеш і встигнеш'),
  'idea5': ('🎯', 'Поясниш причину, мету й результат'),
  'change5': ('📈', 'Скажеш, що росте, а що падає'),
  'kind5': ('🔬', 'Опишеш точно й докладно'),
  'time5': ('🌙', 'Розповіси про ніч, день і всіх разом'),
  'links5': ('🔗', 'Прочитаєш книжне й оголошення'),
  'health6': ('🩺', 'Поясниш лікареві, що болить'),
  'house6': ('🛋️', 'Опишеш квартиру й ремонт'),
  'food6': ('🍲', 'Прочитаєш меню і приготуєш страву'),
  'love6': ('💍', 'Привітаєш молодят і назвеш рідних'),
  'mood6': ('🌈', 'Скажеш про вдачу й переживання'),
  'firm6': ('🤝', 'Підпишеш договір і домовишся'),
  'screen6': ('💻', 'Впораєшся з налаштуваннями й паролями'),
  'hands6': ('🧤', 'Упіймаєш, сховаєш, піднімеш'),
  'links6': ('🔮', 'Скажеш, наскільки ти певен'),
  'state7': ('⚖️', 'Скажеш про владу, право й людей'),
  'nature7': ('🐉', 'Назвеш звірів, озера й негоду'),
  'culture7': ('🎭', 'Поговориш про кіно, сцену й традиції'),
  'road7': ('🧭', 'Не заблукаєш і владнаєш пригоди'),
  'science7': ('🔬', 'Поясниш дослід і поскаржишся на іспит'),
  'trade7': ('🛍️', 'Знайдеш знижку й забереш посилку'),
  'goal7': ('🏆', 'Розкажеш про мету й перемогу'),
  'think7': ('💬', 'Переконаєш, похвалиш, відкинеш'),
  'props7': ('💎', 'Опишеш точніше, ніж «дуже»'),
  'links7': ('🪢', 'Скажеш «якби не» і «навпаки»'),
  'things8': ('📎', 'Назвеш дрібниці з кишені й шухляди'),
  'people8': ('👥', 'Розрізниш гостя, знайомого й експерта'),
  'handy8': ('🫗', 'Розлите витреш, розбите заміниш'),
  'time8': ('⏳', 'Впораєшся зі строками й епохами'),
  'feast8': ('🧧', 'Привітаєш з Новим роком по-китайськи'),
  'work8': ('🗂️', 'Оформиш папери й відкриєш справу'),
  'news8': ('📰', 'Перекажеш новину й подивишся матч'),
  'mind8': ('🧠', 'Поясниш причину й наслідок'),
  'kinds8': ('🎨', 'Знайдеш влучне слово замість «дуже»'),
  'adverbs8': ('😮', 'Зітхнеш, здивуєшся, заспокоїш'),
  'moving9': ('🛫', 'Рушиш у дорогу й зустрінеш гостей'),
  'measure9': ('📐', 'Виміряєш, зважиш і порахуєш'),
  'look9': ('🪞', 'Опишеш вигляд, стиль і барви'),
  'health9': ('💪', 'Скажеш, що корисно, а що шкодить'),
  'study9': ('📝', 'Впораєшся з тестом і курсом'),
  'heart9': ('❤️‍🔥', 'Візьмеш на себе й не здасися'),
  'society9': ('🏗️', 'Розкажеш про рідний край і розвиток'),
  'things9': ('🔌', 'Під\'єднаєш, увімкнеш, підпишеш'),
  'links9': ('🌉', 'З\'єднаєш думки, як у книжці'),
  'counters10': ('💐', 'Полічиш зграї, букети й покоління'),
  'shortverb10': ('⛰️', 'Обійдешся одним складом, як у розмові'),
  'shortadj10': ('🧭', 'Скажеш коротко, який і як вийшло'),
  'together10': ('🤝', 'Заснуєш, розподілиш і збереш усіх'),
  'rules10': ('📋', 'Зрозумієш рішення й розпорядження'),
  'change10': ('🌱', 'Розкажеш, що виросло, а чого бракує'),
  'show10': ('🔎', 'Поясниш, за що ти це маєш'),
  'place10': ('🌍', 'Знайдеш шлях на землі й у небі'),
  'order10': ('🧩', 'Назвеш суть, міру й будову'),
  'bookish10': ('📜', 'Прочитаєш оголошення й новини'),
  'manner11': ('🤫', 'Скажеш, що навмисне, а що мимоволі'),
  'mood11': ('🎭', 'Передаси тон: докір, подив, полегшення'),
  'link11': ('⛓️', 'Збудуєш складне речення, як у книжці'),
  'degree11': ('🌡️', 'Відміряєш краплю, гілку й «наскрізь»'),
  'pattern11': ('🎯', 'Говоритимеш живими схемами, як місцеві'),
};

const appVersion = '0.31.0';

List<Word> get allWords => [for (final g in groups) ...g.words];

bool groupFinished(Progress p, WordGroup g) =>
    g.words.every((w) => p.isLearned(w.id));

/// Групи в порядку плану: спершу від обраного рівня ([Progress.startLevel])
/// і далі, потім пропущені рівні.
List<WordGroup> planGroups(Progress p) {
  final start = levels.indexWhere((l) => l.id == p.startLevel);
  if (start <= 0) return groups;
  bool after(WordGroup g) => levels.indexWhere((l) => l.id == g.level) >= start;
  return [...groups.where(after), ...groups.where((g) => !after(g))];
}

/// Поточний рівень: перший за планом, у якому ще є невивчена група.
Level currentLevel(Progress p) {
  for (final g in planGroups(p)) {
    if (!groupFinished(p, g)) return levelById(g.level);
  }
  return levels.last;
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.progress});

  final Progress progress;

  @override
  Widget build(BuildContext context) {
    final learned = progress.learnedCount(allWords.map((w) => w.id));
    final level = currentLevel(progress);
    final extraIds = [
      for (final g in extraGroups)
        for (final w in g.words) w.id,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Профіль')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.flag_outlined),
            title: const Text('Рівень'),
            subtitle: Text('${level.title} · ${level.about}'),
          ),
          ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('Вивчено слів'),
            subtitle: Text('$learned з ${allWords.length}'),
          ),
          ListTile(
            leading: const Icon(Icons.style_outlined),
            title: const Text('Вивчено картками'),
            subtitle: Text(
              '${extraIds.where(progress.isLearned).length}'
              ' з ${extraIds.length}',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.abc),
            title: const Text('Піньїнь і тони'),
            subtitle: Text(
              '${progress.lettersDone.length} з ${letters.length}',
            ),
          ),
        ],
      ),
    );
  }
}

/// Які слова показує словник.
enum _Shelf {
  all('Усі'),
  lessons('З уроків'),
  extra('Додаткові');

  const _Shelf(this.title);

  final String title;
}

class DictionaryScreen extends StatefulWidget {
  const DictionaryScreen({
    super.key,
    required this.progress,
    required this.audio,
  });

  final Progress progress;
  final AudioService audio;

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  final _search = TextEditingController();

  _Shelf _shelf = _Shelf.all;

  /// Рядки списку: заголовок групи (слово null) або слово.
  late List<(WordGroup, Word?)> _rows = _find('');
  Timer? _typing;

  /// Без запиту: слова за групами. Із запитом: одним списком, найточніші
  /// збіги вгорі.
  List<(WordGroup, Word?)> _find(String query) {
    final shown = [
      if (_shelf != _Shelf.extra) ...allGroups,
      if (_shelf != _Shelf.lessons) ...extraGroups,
    ];
    if (query.trim().isEmpty) {
      return [
        for (final g in shown) ...[(g, null), for (final w in g.words) (g, w)],
      ];
    }
    final seen = <String>{};
    final found = List.generate(4, (_) => <(WordGroup, Word?)>[]);
    for (final g in shown) {
      for (final w in g.words) {
        // Слово військового курсу є й серед додаткових.
        if (!seen.add(w.id)) continue;
        final rank = matchRank(w, query);
        if (rank != null) found[rank].add((g, w));
      }
    }
    return [for (final f in found) ...f];
  }

  void _pick(_Shelf shelf) => setState(() {
    _shelf = shelf;
    _rows = _find(_search.text);
  });

  /// Шукаємо, коли людина на мить перестала друкувати, а не на кожну літеру.
  void _onTyped() {
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 200), () {
      setState(() => _rows = _find(_search.text));
    });
    setState(() {});
  }

  void _clear() {
    _typing?.cancel();
    setState(() {
      _search.clear();
      _rows = _find('');
    });
  }

  Future<void> _cards() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            CardsScreen(audio: widget.audio, progress: widget.progress),
      ),
    );
    if (mounted) setState(() {});
  }

  /// Усі ієрогліфи слова по черзі.
  Future<void> _write(Word w) async {
    final seen = <String>{};
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => WritingPracticeScreen(
          items: [
            for (final (i, c) in hanziOf(w.zh).indexed)
              if (seen.add(c)) WritingItem(c, w, i),
          ],
          audio: widget.audio,
          progress: widget.progress,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _row(BuildContext context, (WordGroup, Word?) row) {
    final progress = widget.progress;
    final (g, w) = row;
    if (w == null) {
      final theme = Theme.of(context);
      return ListTile(
        title: Text(
          g.title,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        dense: true,
      );
    }
    return ListTile(
      leading: Icon(
        progress.isLearned(w.id)
            ? Icons.check_circle
            : progress.isStarted(w.id)
            ? Icons.timelapse
            : w.sentence.isEmpty
            ? Icons.volume_up_outlined
            : Icons.circle_outlined,
      ),
      title: Text('${w.zh}  ${joinedPinyin(w.pinyin)}', locale: zhLocale),
      subtitle: Text(w.uk),
      trailing: IconButton(
        tooltip: 'Як пишеться',
        icon: const Icon(Icons.draw_outlined),
        onPressed: () => _write(w),
      ),
      onTap: () => widget.audio.speakReference(
        w.zh,
        asset: 'assets/audio/w_${w.id}.ogg',
      ),
    );
  }

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.text;
    return Scaffold(
      appBar: AppBar(title: const Text('Словник')),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                controller: _search,
                onChanged: (_) => _onTyped(),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Українською, піньїнем або ієрогліфами',
                  border: const OutlineInputBorder(),
                  isDense: true,
                  suffixIcon: q.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Очистити',
                          icon: const Icon(Icons.clear),
                          onPressed: _clear,
                        ),
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  for (final s in _Shelf.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(s.title),
                        selected: _shelf == s,
                        onSelected: (_) => _pick(s),
                      ),
                    ),
                ],
              ),
            ),
            if (_shelf == _Shelf.extra)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: FilledButton.tonalIcon(
                  onPressed: _cards,
                  icon: const Icon(Icons.style_outlined),
                  label: const Text('Вчити картками'),
                ),
              ),
            Expanded(
              child: _rows.isEmpty
                  ? const Center(child: Text('Нічого не знайдено'))
                  : ListView.builder(
                      itemCount: _rows.length,
                      itemBuilder: (context, i) => _row(context, _rows[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.progress,
    required this.audio,
  });

  final Progress progress;
  final AudioService audio;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _voiceKey = GlobalKey();
  final _micKey = GlobalKey();
  final _lookKey = GlobalKey();
  final _autoKey = GlobalKey();
  final _checkKey = GlobalKey();
  final _pinyinKey = GlobalKey();
  final _colorKey = GlobalKey();
  final _backupKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _guide();
    });
  }

  Future<void>
  _guide() => runGuide(context, widget.progress, GuideSection.settings, [
    GuideStep(
      _voiceKey,
      'Тест голосу',
      'Шість коротких слів, щоб точніше перевіряти тони саме в тебе.',
    ),
    GuideStep(
      _micKey,
      'Перевірка мікрофона',
      'Десять секунд, щоб запис сам зупинявся навіть у шумі.',
    ),
    GuideStep(
      _lookKey,
      'Вигляд',
      'Світлий, темний або такий самий, як у телефоні.',
    ),
    GuideStep(
      _autoKey,
      'Автозапис після еталону',
      'Після еталона мікрофон вмикається сам. Вимкни, якщо хочеш починати запис кнопкою.',
    ),
    GuideStep(
      _checkKey,
      'Перевірка вимови',
      'Показує, які склади й тони почув телефон. Зараховуєш слово все одно ти.',
    ),
    GuideStep(
      _pinyinKey,
      'Піньїнь над ієрогліфами',
      'Підпис, як читати ієрогліф. Вимкни, коли захочеш читати без нього.',
    ),
    GuideStep(
      _colorKey,
      'Колір і значок',
      'З кожним рівнем відкривається новий колір і нове визначне місце на головному екрані.',
    ),
    GuideStep(
      _backupKey,
      'Зберегти прогрес у файл',
      'Копія, щоб перенести прогрес на інший телефон.',
    ),
  ]);

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _saveProgress() async {
    final now = DateTime.now();
    try {
      final saved = await BackupFiles.save(
        Backup.fileName(now),
        Backup.encode(widget.progress, now),
      );
      if (saved) _say('Прогрес збережено у файл.');
    } on PlatformException {
      _say('Не вдалося зберегти файл. Спробуй іншу папку.');
    }
  }

  Future<void> _restoreProgress() async {
    try {
      final text = await BackupFiles.open();
      if (text == null) return;
      final backup = Backup.decode(text);
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Замінити прогрес?'),
          content: Text(
            'У файлі від ${_date(backup.saved)} слів: ${backup.words}.\n\n'
            'Прогрес, який зараз на цьому телефоні, буде замінено. '
            'Якщо він потрібен, спершу збережи його у файл.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Скасувати'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Замінити'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      await widget.progress.importData(backup.data);
      themeNotifier.value = activeTheme(widget.progress);
      lookNotifier.value = activeLook(widget.progress);
      if (mounted) setState(() {});
      _say('Прогрес відновлено.');
    } on BackupException catch (e) {
      _say(e.message);
    } on PlatformException {
      _say('Не вдалося прочитати файл.');
    }
  }

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.'
      '${d.month.toString().padLeft(2, '0')}.${d.year}';

  @override
  Widget build(BuildContext context) {
    final p = widget.progress;
    return Scaffold(
      appBar: AppBar(title: const Text('Налаштування')),
      body: ListView(
        // Усі рядки одразу: підказки мають знайти й нижні.
        scrollCacheExtent: const ScrollCacheExtent.pixels(5000),
        children: [
          ListTile(
            key: _voiceKey,
            leading: const Icon(Icons.record_voice_over),
            title: const Text('Тест голосу'),
            subtitle: Text(
              p.voice == null
                  ? 'Ще не пройдено. З ним тони перевіряються точніше.'
                  : 'Пройдено. Повтори, якщо змінився телефон чи голос.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      VoiceTestScreen(audio: widget.audio, progress: p),
                ),
              );
              if (mounted) setState(() {});
            },
          ),
          ListTile(
            key: _micKey,
            leading: const Icon(Icons.mic_none),
            title: const Text('Перевірка мікрофона'),
            subtitle: Text(
              p.mic == null
                  ? 'Десять секунд, щоб запис сам зупинявся і в шумі.'
                  : 'Пройдено. Повтори, якщо змінився телефон чи кімната.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      MicTestScreen(audio: widget.audio, progress: p),
                ),
              );
              if (mounted) setState(() {});
            },
          ),
          const Divider(),
          Column(
            key: _lookKey,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                leading: Icon(Icons.dark_mode_outlined),
                title: Text('Вигляд'),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text('Світлий'),
                    ),
                    ButtonSegment(value: ThemeMode.dark, label: Text('Темний')),
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('Як у телефоні'),
                    ),
                  ],
                  selected: {activeLook(p)},
                  onSelectionChanged: (v) async {
                    await p.setLook(v.first.name);
                    lookNotifier.value = v.first;
                    setState(() {});
                  },
                ),
              ),
            ],
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.timer_outlined),
            title: const Text('Час на день'),
            subtitle: Text(
              '${p.dailyMinutes} хв'
              '${p.dailyMinutes == recommendedMinutes ? ' (радимо)' : ''}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await chooseDailyGoal(context, p);
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            key: _autoKey,
            title: const Text('Автозапис після еталону'),
            subtitle: const Text('Запис вмикається сам через 1 секунду'),
            value: p.autoRecord,
            onChanged: (v) async {
              await p.setAutoRecord(v);
              setState(() {});
            },
          ),
          SwitchListTile(
            key: _checkKey,
            title: const Text('Перевірка вимови'),
            subtitle: const Text(
              'Після запису показує, які склади почув розпізнавач і чи '
              'правильні тони (офлайн). Це підказка: зараховуєш слово ти.',
            ),
            value: p.checkPronunciation,
            onChanged: (v) async {
              await p.setCheckPronunciation(v);
              setState(() {});
            },
          ),
          SwitchListTile(
            key: _pinyinKey,
            title: const Text('Піньїнь над ієрогліфами'),
            subtitle: const Text('Вимкни, коли захочеш читати самі ієрогліфи'),
            value: p.showPinyin,
            onChanged: (v) async {
              await p.setShowPinyin(v);
              hanziStyle.value = HanziStyle.of(p);
              setState(() {});
            },
          ),
          SwitchListTile(
            title: const Text('Кольори тонів'),
            value: p.toneColours,
            onChanged: (v) async {
              await p.setToneColours(v);
              hanziStyle.value = HanziStyle.of(p);
              setState(() {});
            },
          ),
          const Divider(),
          ListTile(
            key: _colorKey,
            leading: Icon(brandIcon(context)),
            title: const Text('Колір і значок'),
            subtitle: const Text(
              'Новий колір відкривається з кожним новим рівнем.',
            ),
          ),
          RadioGroup<String>(
            groupValue: p.chosenTheme ?? 'auto',
            onChanged: (v) async {
              await p.setChosenTheme(v == 'auto' ? null : v);
              themeNotifier.value = activeTheme(p);
              setState(() {});
            },
            child: Column(
              children: [
                const RadioListTile<String>(
                  value: 'auto',
                  title: Text('Автоматично'),
                  subtitle: Text('Колір найвищого відкритого рівня'),
                ),
                for (final t in levelThemes)
                  p.unlockedThemes.contains(t.levelId)
                      ? RadioListTile<String>(
                          value: t.levelId,
                          title: Text(t.name),
                          subtitle: Text(
                            'Значок «${t.badge}» · HSK ${t.levelId}',
                          ),
                          secondary: CircleAvatar(
                            backgroundColor: t.light,
                            child: Icon(t.icon, color: t.seed),
                          ),
                        )
                      : ListTile(
                          enabled: false,
                          leading: const SizedBox(
                            width: 48,
                            child: Icon(Icons.lock_outline),
                          ),
                          title: Text(t.name),
                          subtitle: Text(
                            'Відкриється на рівні HSK ${t.levelId}',
                          ),
                          trailing: CircleAvatar(
                            backgroundColor: t.light.withValues(alpha: 0.4),
                            child: Icon(t.icon, color: Colors.grey),
                          ),
                        ),
              ],
            ),
          ),
          const Divider(),
          ListTile(
            key: _backupKey,
            leading: const Icon(Icons.save_alt),
            title: const Text('Зберегти прогрес у файл'),
            subtitle: const Text(
              'Слова, тести, статистика й налаштування. Наприклад, '
              'щоб перенести їх на новий телефон.',
            ),
            onTap: _saveProgress,
          ),
          ListTile(
            leading: const Icon(Icons.settings_backup_restore),
            title: const Text('Відновити прогрес із файлу'),
            onTap: _restoreProgress,
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.graphic_eq),
            title: const Text('Останній запис (діагностика)'),
            subtitle: Text(widget.audio.pronunciation.lastInfo),
          ),
          const ListTile(
            leading: Icon(Icons.lock_outline),
            title: Text('Приватність'),
            subtitle: Text(
              'Записи голосу лишаються лише на телефоні і стираються після кожного слова. Зберігаються тільки висота й гучність голосу, числами.',
            ),
          ),
        ],
      ),
    );
  }
}

class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key, required this.progress});

  final Progress progress;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Досягнення')),
      body: ListView(
        children: [
          for (final g in groups)
            ListTile(
              leading: Text(
                rewards[g.id]?.$1 ?? '⭐',
                style: TextStyle(
                  fontSize: 28,
                  color: groupFinished(progress, g) ? null : Colors.grey,
                ),
              ),
              title: Text(rewards[g.id]?.$2 ?? g.title),
              subtitle: Text(
                groupFinished(progress, g)
                    ? 'Відкрито'
                    : 'Вивчи групу «${g.title}»',
              ),
              trailing: Icon(
                groupFinished(progress, g) ? Icons.lock_open : Icons.lock,
              ),
            ),
        ],
      ),
    );
  }
}

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key, required this.progress});

  final Progress progress;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final theme = Theme.of(context);
    final ids = allWords.map((w) => w.id).toList();
    final learned = p.learnedCount(ids);
    final inWork = ids
        .where((id) => p.isStarted(id) && !p.isLearned(id))
        .length;
    final due = ids.where(p.isDue).length;
    final finished = groups.where((g) => groupFinished(p, g)).length;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final week = [
      for (var i = 6; i >= 0; i--)
        DateTime(today.year, today.month, today.day - i),
    ];
    final wordsToday = p.studyWords[Progress.dayKey(today)] ?? 0;
    final weekMinutes = week.fold(0, (a, d) => a + p.minutesOn(d));
    final passedTests = [
      for (final l in levels)
        if (p.levelTestBest(l.id) case final best?) '${l.id}: $best%',
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Статистика')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              _StatTile(
                icon: Icons.local_fire_department,
                iconColor: Colors.deepOrange,
                value: '${p.currentStreak()}',
                label: 'днів поспіль',
                detail: 'рекорд ${p.bestStreak}',
              ),
              const SizedBox(width: 8),
              _StatTile(
                icon: Icons.check_circle_outline,
                iconColor: theme.colorScheme.primary,
                value: '$learned',
                label: 'слів вивчено',
                detail: 'з ${ids.length}',
              ),
              const SizedBox(width: 8),
              _StatTile(
                icon: Icons.timer_outlined,
                iconColor: theme.colorScheme.primary,
                value: '${p.minutesOn(today)}',
                label: 'хв сьогодні',
                detail: 'ціль ${p.dailyMinutes}, слів $wordsToday',
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Хвилини за тиждень · разом $weekMinutes',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          _WeekChart(
            days: week,
            minutes: [for (final d in week) p.minutesOn(d)],
          ),
          const SizedBox(height: 8),
          Text(
            'Рахується час на екранах тренування, речень, букв, '
            'граматики й тесту. День іде в серію, якщо тренувався '
            'хоча б хвилину або вимовив хоч одне слово.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          const Divider(),
          _StatRow('Усього хвилин', '${p.totalMinutes}'),
          _StatRow('Днів із заняттями', '${p.activeDays.length}'),
          _StatRow('Слова, які вчиш зараз', '$inWork'),
          _StatRow('Чекають повторення', '$due'),
          _StatRow('Пройдено груп', '$finished / ${groups.length}'),
          _StatRow(
            'Вивчено картками',
            '${extraGroups.fold(0, (n, g) => n + p.learnedCount(g.words.map((w) => w.id)))}',
          ),
          _StatRow(
            'Речення та діалоги',
            '${p.talksDone.length} / ${allTalks.length}',
          ),
          _StatRow(
            'Піньїнь і тони',
            '${p.lettersDone.length} / ${letters.length}',
          ),
          _StatRow(
            'Ієрогліфів умієш писати',
            '${writingItems().where((i) => p.isWritingLearned(i.char)).length}',
          ),
          _StatRow(
            'Тести вимови',
            passedTests.isEmpty ? 'ще не було' : passedTests.join(', '),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
    required this.detail,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: iconColor),
            const SizedBox(height: 4),
            Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            Text(
              detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow(this.title, this.value);

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    title: Text(title),
    trailing: Text(value, style: Theme.of(context).textTheme.titleSmall),
  );
}

/// Стовпчики хвилин за 7 днів; сьогодні справа і з підписом.
class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.days, required this.minutes});

  final List<DateTime> days;
  final List<int> minutes;

  static const _names = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Нд'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final top = minutes.fold(0, (a, b) => b > a ? b : a);
    const height = 110.0;
    return SizedBox(
      height: height + 44,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < days.length; i++)
            Expanded(
              child: Tooltip(
                message: '${minutes[i]} хв',
                triggerMode: TooltipTriggerMode.tap,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SizedBox(
                      height: 16,
                      child: i == days.length - 1 || minutes[i] == top
                          ? Text(
                              '${minutes[i]}',
                              style: theme.textTheme.labelSmall,
                            )
                          : null,
                    ),
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      height: top == 0
                          ? 2
                          : (minutes[i] / top * height).clamp(2, height),
                      decoration: BoxDecoration(
                        color: minutes[i] == 0
                            ? scheme.outlineVariant
                            : scheme.primary,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      i == days.length - 1
                          ? 'Сьогодні'
                          : _names[days[i].weekday - 1],
                      maxLines: 1,
                      overflow: TextOverflow.visible,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: i == days.length - 1
                            ? FontWeight.bold
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Як працює навчання: повтори, коли слово вивчене, як перейти на рівень.
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key, required this.progress});

  final Progress progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget section(IconData icon, String title, String text) => ListTile(
      leading: Icon(icon, color: theme.colorScheme.primary),
      title: Text(title, style: theme.textTheme.titleSmall),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(text, style: theme.textTheme.bodyMedium),
      ),
    );
    final later = Progress.intervals.skip(Progress.daysToLearn - 1).join(', ');
    return Scaffold(
      appBar: AppBar(title: const Text('Як вчитися')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          ListTile(
            leading: Icon(
              Icons.tips_and_updates_outlined,
              color: theme.colorScheme.primary,
            ),
            title: const Text('Показати підказки знову'),
            subtitle: const Text('Що за що відповідає на кожному екрані'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await progress.resetGuide();
              if (context.mounted) Navigator.pop(context);
            },
          ),
          const Divider(),
          section(
            Icons.today_outlined,
            'Заняття на сьогодні',
            'Щодня застосунок сам складає заняття: розминка тонів, старі '
                'слова, нові слова, правило, речення або діалог. Можна '
                'зупинитися і продовжити пізніше того самого дня. Якщо '
                'повторень назбиралося на половину твого часу, нових слів '
                'того дня немає. Іншу тему можна обрати внизу головного '
                'екрана.',
          ),
          section(
            Icons.record_voice_over_outlined,
            'Те саме слово щодня інакше',
            'День 1: чуєш, бачиш усе й повторюєш $requiredRepeats рази. '
                'День 2: бачиш переклад і згадуєш сам. День 3: читаєш самі '
                'ієрогліфи без піньїню. Після кожного запису ти сам '
                'вирішуєш, чи звучить правильно: підказка розпізнавача '
                'лише допомагає.',
          ),
          section(
            Icons.graphic_eq,
            'Тони',
            'Колір ієрогліфа підказує тон: 1-й червоний, 2-й зелений, 3-й '
                'синій, 4-й фіолетовий, легкий сірий. Після запису слова з '
                'одного чи двох складів видно лінію висоти твого голосу поруч '
                'з еталоном. Якщо тон не вийшов, слово повернеться завтра в '
                'розминці тонів. У довших словах і реченнях тони поки не '
                'перевіряються.',
          ),
          section(
            Icons.event_repeat,
            'Коли слово вивчене',
            'Слово треба вимовити ${Progress.daysToLearn} різні дні '
                'поспіль. Перші дні воно з\'являється щодня. '
                'На ${Progress.daysToLearn}-й день слово вивчене ✓. Повтор '
                'того самого дня не рахується.',
          ),
          section(
            Icons.schedule,
            'Далі все рідше',
            'Вивчене слово повертається через $later днів. '
                'Якщо пропустити повторення більше ніж на '
                '${Progress.graceDays} дні, слово відступає на крок назад, '
                'а далі ще на крок кожні ${Progress.forgetDays} днів. '
                'Слово, яке вчиш лише перший день, тоді почнеться спочатку.',
          ),
          section(
            Icons.timelapse,
            'Значки в словнику',
            '○ ще не вчили, ◔ вчиш зараз, ✓ вивчене. Гучномовець стоїть '
                'біля додаткових слів, яких нема в уроках.',
          ),
          section(
            Icons.style_outlined,
            'Картки',
            'Додаткові слова словника без уроку: нове слово спершу '
                'бачиш і чуєш, потім обираєш відповідь із чотирьох. Першого '
                'дня впізнаєш за ієрогліфами, другого на слух, третього сам '
                'обираєш ієрогліфи. Розклад повторень той самий, що й у '
                'словах уроку, а після помилки слово приходить завтра.',
          ),
          section(
            Icons.timer_outlined,
            'Час на день',
            'Радимо $recommendedMinutes хвилин: 5–7 нових слів і одне '
                'правило. Інше число можна обрати на головному екрані або в '
                'налаштуваннях. Це лише ціль: нічого не блокується, якщо '
                'сьогодні вийшло менше.',
          ),
          section(
            Icons.military_tech_outlined,
            'Військовий курс',
            'Окремий розділ із меню: звання, техніка, команди, радіообмін, '
                'скорочення. До основного плану не входить. Групи можна '
                'позначити і в меню вибору слів.',
          ),
          section(
            Icons.flag_outlined,
            'Перехід на наступний рівень',
            'Рівень пройдено, коли вивчені всі слова всіх його груп. '
                'Тоді «Далі за планом» веде до наступного рівня. Групи '
                'будь-якого рівня можна обрати й раніше в меню вибору слів.',
          ),
          section(
            Icons.emoji_events_outlined,
            'Нагороди',
            'За кожну повністю вивчену групу відкривається можливість, '
                'наприклад «Замовиш каву й суп у кафе».',
          ),
          section(
            Icons.forum_outlined,
            'Речення та діалоги',
            'Говориш цілі фрази. У діалозі співрозмовник (чоловічий голос) '
                'каже свою репліку, а ти свою. Після проходження можна '
                'помінятися ролями або повторити без тексту, '
                'з пам\'яті. Слова тут не зараховуються: це практика.',
          ),
          section(
            Icons.headphones,
            'Живі голоси',
            'Діалоги й речення, які записали носії мови. Спершу '
                'просто послухай із текстом перед очима, потім повторюй. Люди '
                'говорять не так рівно, як синтезатор: склади зливаються, '
                'легкі тони майже зникають. До цього вухо й звикає.',
          ),
          section(
            Icons.draw_outlined,
            'Писати ієрогліфи',
            'Спершу дивишся, як ведуть риски, потім обводиш зразок, потім '
                'пишеш з пам\'яті. Застосунок перевіряє порядок, напрям і '
                'місце кожної риски, а після двох промахів показує, як треба. '
                'Знак вивчено, коли написав його з пам\'яті '
                '${Progress.daysToLearn} різні дні. На слова це не впливає.',
          ),
          section(
            Icons.spellcheck,
            'Граматика',
            'Після слів групи йде правило з прикладами, потім вправи й '
                'діалог. Усі правила завжди є в розділі «Граматика».',
          ),
        ],
      ),
    );
  }
}

void showAbout(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(appName),
      content: Text(
        'Версія $appVersion (прототип).\n\n'
        'Безкоштовно, без реклами, працює без інтернету. '
        'Відкритий код (GPL-3.0).\n\n'
        'Слова й склади: записи носіїв із проєкту Audio Cmn, читають '
        'Yue Tan і Chen Wang (CC BY-SA 4.0). Додаткові слова: Yue Tan, '
        'Shtooka і Канський університет (CC BY-SA 3.0 US), переклад '
        'додано. Окремі слова: Association Shtooka (CC BY 3.0) і Luilui6666, '
        'Lingua Libre (CC BY-SA 4.0). '
        'Речення й частина слів: синтез Qwen3-TTS (Apache-2.0), '
        'кілька десятків із них: Kokoro (Apache-2.0). '
        'Розпізнавання: sherpa-onnx, модель icefall (Apache-2.0). '
        'Живі діалоги: Chinese Dialogues Podcast, Wen-Hua Teng, COERLL, '
        'University of Texas at Austin (CC BY), поділено на репліки, додано '
        'переклад. '
        'Живі речення: AISHELL-3, Beijing Shell Shell '
        'Technology (Apache-2.0). '
        'Риски ієрогліфів: Make Me a Hanzi, шрифти Arphic '
        '(Arphic Public License).\n\n'
        'Матеріали ще не перевіряв носій мови.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Добре'),
        ),
      ],
    ),
  );
}
