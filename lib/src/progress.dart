import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'backup.dart';
import 'mic_levels.dart';
import 'tone.dart';
import 'voice_profile.dart';

/// Прогрес зберігається лише на телефоні.
/// Для кожного слова: коли вивчене і на якому кроці повторення воно зараз.
class Progress {
  Progress(this._prefs);

  final SharedPreferences _prefs;

  static Future<Progress> load() async =>
      Progress(await SharedPreferences.getInstance());

  /// Через скільки днів слово з'явиться знову після кожного вдалого дня.
  /// Перші 3 дні поспіль слово вчимо щодня, на 3-й день воно вивчене,
  /// далі повторюємо все рідше. Без пауз 90 і 180 днів давно вивчені слова
  /// поступово забирали б увесь час заняття.
  static const intervals = [1, 1, 4, 10, 21, 45, 90, 180];

  /// Скільки днів поспіль треба вимовити слово, щоб воно стало вивченим.
  static const daysToLearn = 3;

  /// Скільки днів можна прострочити повторення без наслідків.
  static const graceDays = 3;

  /// Потім слово відступає на крок назад, і ще на крок за кожні стільки днів.
  static const forgetDays = 14;

  DateTime? _date(String key) {
    final ms = _prefs.getInt(key);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// Крок слова з урахуванням забування: прострочене слово поволі відступає
  /// назад, а не скидається одразу. -1: не вчили або зовсім забуте.
  int _step(String wordId) {
    final due = dueDate(wordId);
    if (due == null) return -1;
    final step = _prefs.getInt('step_$wordId') ?? 0;
    final late = DateTime.now().difference(due).inDays - graceDays;
    if (late <= 0) return step;
    final left = step - 1 - (late - 1) ~/ forgetDays;
    return left < 0 ? -1 : left;
  }

  /// Слово вже почали вчити і ще не забули.
  bool isStarted(String wordId) => _step(wordId) >= 0;

  /// Скільки вдалих днів у слова (0, якщо ще не вчили або закинули).
  int daysDone(String wordId) => _step(wordId) + 1;

  /// Вивчене: вимовлене щонайменше [daysToLearn] різні дні.
  bool isLearned(String wordId) => daysDone(wordId) >= daysToLearn;

  DateTime? dueDate(String wordId) => _date('due_$wordId');

  /// Слово сьогодні (або на час [on]) чекає на повторення.
  bool isDue(String wordId, [DateTime? on]) {
    final due = dueDate(wordId);
    return due != null &&
        !due.isAfter(on ?? DateTime.now()) &&
        isStarted(wordId);
  }

  /// Сьогодні слово вже пройдене, наступний раз пізніше.
  bool isDoneForNow(String wordId) => isStarted(wordId) && !isDue(wordId);

  /// Слово вдало вимовлене сьогодні. Повтор того самого дня не рахується.
  Future<void> markLearned(String wordId) async {
    if (isDoneForNow(wordId)) return;
    await _advance(wordId);
    await _addToDay('study_words', 1);
  }

  /// Відповідь на картку. Якщо сьогодні була помилка ([missed]), слово
  /// відступає на крок назад і повертається завтра.
  Future<void> markCard(String wordId, {bool missed = false}) async {
    if (!missed) return markLearned(wordId);
    if (isDoneForNow(wordId)) return;
    await _setStep(wordId, max(0, _step(wordId) - 1), 1);
    await _addToDay('study_words', 1);
  }

  /// Слово з правила (числа 11–99): окремо не вчимо, але з завтрашнього дня
  /// повторюємо, як слово першого дня.
  Future<void> introduce(String wordId) async {
    if (!isStarted(wordId)) await _setStep(wordId, 0, 1);
  }

  /// Наступний крок повторення.
  Future<void> _advance(String wordId) {
    final next = (_step(wordId) + 1).clamp(0, intervals.length - 1);
    return _setStep(wordId, next, intervals[next]);
  }

  Future<void> _setStep(String wordId, int next, int days) async {
    await _prefs.setInt('step_$wordId', next);
    final day = _today();
    await _prefs.setInt(
      'due_$wordId',
      DateTime(day.year, day.month, day.day + days).millisecondsSinceEpoch,
    );
  }

  int learnedCount(Iterable<String> ids) => ids.where(isLearned).length;

  // Писання ієрогліфів повторюється так само, як слова, але окремо від них.

  /// Приставка, щоб ієрогліф не сплутався з id слова.
  static const writingPrefix = 'hz_';

  bool isWritingStarted(String char) => isStarted('$writingPrefix$char');
  bool isWritingLearned(String char) => isLearned('$writingPrefix$char');
  bool isWritingDue(String char) => isDue('$writingPrefix$char');

  /// Знак написано з пам'яті. Повтор того самого дня не рахується.
  Future<void> markWritten(String char) async {
    final id = '$writingPrefix$char';
    if (!isDoneForNow(id)) await _advance(id);
  }

  /// Нагороди, які користувач уже бачив (щоб нову показати першою).
  Set<String> get seenRewards =>
      (_prefs.getStringList('seen_rewards') ?? const []).toSet();
  Future<void> markRewardsSeen(Iterable<String> ids) =>
      _prefs.setStringList('seen_rewards', {...seenRewards, ...ids}.toList());

  /// Пройдені сторінки розділу «Піньїнь і тони».
  Set<String> get lettersDone =>
      (_prefs.getStringList('letters_done') ?? const []).toSet();
  Future<void> markLetterDone(String char) =>
      _prefs.setStringList('letters_done', {...lettersDone, char}.toList());

  /// Пройдені набори речень і діалоги (розділ «Речення та діалоги»).
  Set<String> get talksDone =>
      (_prefs.getStringList('talks_done') ?? const []).toSet();
  Future<void> markTalkDone(String id) =>
      _prefs.setStringList('talks_done', {...talksDone, id}.toList());

  /// Найкращий результат тесту вимови рівня (0–100), null = не проходив.
  int? levelTestBest(String levelId) => _prefs.getInt('level_test_$levelId');
  Future<void> saveLevelTest(String levelId, int score) async {
    if (score > (levelTestBest(levelId) ?? -1)) {
      await _prefs.setInt('level_test_$levelId', score);
    }
  }

  /// Найкращий результат вправ до правила граматики (0–100).
  int? ruleBest(String ruleId) => _prefs.getInt('rule_$ruleId');
  Future<void> saveRuleBest(String ruleId, int score) async {
    if (score > (ruleBest(ruleId) ?? -1)) {
      await _prefs.setInt('rule_$ruleId', score);
    }
  }

  /// Піньїнь над ієрогліфами.
  bool get showPinyin => _prefs.getBool('show_pinyin') ?? true;
  Future<void> setShowPinyin(bool value) =>
      _prefs.setBool('show_pinyin', value);

  /// Колір ієрогліфа за тоном.
  bool get toneColours => _prefs.getBool('tone_colours') ?? true;
  Future<void> setToneColours(bool value) =>
      _prefs.setBool('tone_colours', value);

  /// Рівень, з якого йде план (після зданого тесту можна перейти далі).
  /// null = за планом з першого рівня.
  String? get startLevel => _prefs.getString('start_level');
  Future<void> setStartLevel(String? id) => id == null
      ? _prefs.remove('start_level')
      : _prefs.setString('start_level', id);

  /// Обрані групи слів (порожньо = далі за планом).
  Set<String> get selectedGroups =>
      (_prefs.getStringList('selected_groups') ?? const []).toSet();
  Future<void> setSelectedGroups(Set<String> ids) =>
      _prefs.setStringList('selected_groups', ids.toList());

  // ---------- Заняття на сьогодні (daily.dart) ----------

  /// Розпочате заняття. У файл прогресу не потрапляє.
  String? get dayPlan => _prefs.getString('day_plan');
  Future<void> setDayPlan(String json) => _prefs.setString('day_plan', json);

  /// Скільки занять по днях уже пройдено до кінця.
  int get dayCount => _prefs.getInt('day_count') ?? 0;
  Future<void> setDayCount(int value) => _prefs.setInt('day_count', value);

  static const _maxToneFix = 30;

  /// Слова, де не вийшов тон: id і висота мого голосу (півтони). Найдавніші
  /// спереду, вони перші в розминці.
  Map<String, List<double>> get toneFix => {
    for (final s in _prefs.getStringList('tone_fix') ?? const <String>[])
      if (s.indexOf(':') case final i when i > 0)
        s.substring(0, i): [
          for (final v in s.substring(i + 1).split(' '))
            if (int.tryParse(v) case final n?) n / 10,
        ],
  };

  /// Результат перевірки тону слова: хибний запам'ятовуємо, правильний
  /// прибирає слово з розминки.
  Future<void> noteTone(
    String wordId, {
    required bool wrong,
    List<double>? contour,
  }) async {
    final map = toneFix;
    if (map.remove(wordId) == null && !wrong) return;
    if (wrong) map[wordId] = contour ?? const [];
    final all = [
      for (final MapEntry(:key, :value) in map.entries)
        '$key:${value.map((v) => (v * 10).round()).join(' ')}',
    ];
    await _prefs.setStringList(
      'tone_fix',
      all.skip(max(0, all.length - _maxToneFix)).toList(),
    );
  }

  /// Скільки хвилин на день хоче займатися людина.
  static const minGoal = 5, maxGoal = 240;
  static bool validGoal(int n) => n >= minGoal && n <= maxGoal;
  int get dailyMinutes => _prefs.getInt('daily_minutes') ?? 15;
  Future<void> setDailyMinutes(int value) =>
      _prefs.setInt('daily_minutes', value.clamp(minGoal, maxGoal));

  /// Скільки нових карток за раз.
  static const cardPortions = [10, 20, 50, 100];
  int get cardPortion {
    final n = _prefs.getInt('card_portion');
    return cardPortions.contains(n) ? n! : cardPortions.first;
  }

  Future<void> setCardPortion(int value) =>
      _prefs.setInt('card_portion', value);

  /// Автоматичний запис через секунду після еталону.
  bool get autoRecord => _prefs.getBool('auto_record') ?? true;
  Future<void> setAutoRecord(bool value) =>
      _prefs.setBool('auto_record', value);

  /// Підказка розпізнавача після запису («Почуто: …»).
  bool get checkPronunciation => _prefs.getBool('check_pronunciation') ?? true;
  Future<void> setCheckPronunciation(bool value) =>
      _prefs.setBool('check_pronunciation', value);

  // ---------- Статистика ----------

  /// Ключ дня: 2026-12-14.
  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Map<String, int> _dayMap(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, (v as num).toInt()),
      );
    } on FormatException {
      return {};
    }
  }

  Future<void> _addToDay(String key, int amount, [DateTime? day]) async {
    if (amount <= 0) return;
    final map = _dayMap(key);
    final k = dayKey(day ?? DateTime.now());
    map[k] = (map[k] ?? 0) + amount;
    // Зберігаємо лише останній рік.
    if (map.length > 400) {
      final keys = map.keys.toList()..sort();
      for (final old in keys.take(map.length - 400)) {
        map.remove(old);
      }
    }
    await _prefs.setString(key, jsonEncode(map));
  }

  /// Секунди тренувань по днях.
  Map<String, int> get studySeconds => _dayMap('study_secs');

  /// Скільки слів вдало вимовлено по днях (повтор того самого дня не рахується).
  Map<String, int> get studyWords => _dayMap('study_words');

  /// Додати час тренування (секунди) до сьогоднішнього дня.
  Future<void> addStudyTime(int seconds, [DateTime? day]) =>
      _addToDay('study_secs', seconds, day);

  /// Скільки хвилин тренувань було в цей день.
  int minutesOn(DateTime day) =>
      ((studySeconds[dayKey(day)] ?? 0) / 60).round();

  int get totalMinutes =>
      (studySeconds.values.fold(0, (a, b) => a + b) / 60).round();

  /// День зараховується в серію, якщо тренувався хоча б хвилину
  /// або вимовив хоч одне слово.
  static const streakSeconds = 60;

  Set<String> get activeDays => {
    for (final e in studySeconds.entries)
      if (e.value >= streakSeconds) e.key,
    for (final e in studyWords.entries)
      if (e.value > 0) e.key,
  };

  /// Скільки днів поспіль займаєшся. Якщо сьогодні ще не займався,
  /// серія від учора ще жива.
  int currentStreak([DateTime? now]) {
    final days = activeDays;
    final today = now ?? DateTime.now();
    var d = DateTime(today.year, today.month, today.day);
    if (!days.contains(dayKey(d))) {
      d = DateTime(d.year, d.month, d.day - 1);
    }
    var n = 0;
    while (days.contains(dayKey(d))) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  /// Найдовша серія днів за весь час.
  int get bestStreak {
    final days = activeDays.toList()..sort();
    var best = 0;
    var run = 0;
    DateTime? prev;
    for (final k in days) {
      final d = DateTime.parse(k);
      run = prev != null && DateTime(prev.year, prev.month, prev.day + 1) == d
          ? run + 1
          : 1;
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }

  // ---------- Збереження у файл ----------

  static final _wordKey = RegExp(r'^(step|due)_.{1,80}$');
  static final _scoreKey = RegExp(r'^(level_test|rule)_.{1,80}$');
  static final _dayKey = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static const _listKeys = {
    'seen_rewards',
    'letters_done',
    'talks_done',
    'selected_groups',
    'themes_unlocked',
  };
  static const _boolKeys = {
    'auto_record',
    'check_pronunciation',
    'show_pinyin',
    'tone_colours',
    'voice_asked',
  };
  static const _textKeys = {'start_level', 'theme', 'look'};
  static final _curve = RegExp(r'^-?\d{1,3}( -?\d{1,3}){23}$');
  static final _toneFix = RegExp(r'^[^:]{1,80}:(-?\d{1,4}( -?\d{1,4})*)?$');
  static const _dayMapKeys = {'study_secs', 'study_words'};

  /// Значення з файлу, якщо воно справді може бути в прогресі, інакше null.
  static Object? validValue(String key, Object? value) {
    if (_wordKey.hasMatch(key)) {
      if (value is! int || value < 0) return null;
      final max = key.startsWith('step_')
          ? intervals.length - 1
          : DateTime(2100).millisecondsSinceEpoch;
      return value <= max ? value : null;
    }
    if (_scoreKey.hasMatch(key)) {
      return value is int && value >= 0 && value <= 100 ? value : null;
    }
    if (key == 'daily_minutes') {
      return value is int && validGoal(value) ? value : null;
    }
    if (key == 'day_count') {
      return value is int && value >= 0 && value < 100000 ? value : null;
    }
    if (key == 'tone_fix') {
      return value is List &&
              value.every((e) => e is String && _toneFix.hasMatch(e))
          ? value.cast<String>()
          : null;
    }
    if (key == 'card_portion') {
      return cardPortions.contains(value) ? value : null;
    }
    if (_boolKeys.contains(key)) return value is bool ? value : null;
    if (_textKeys.contains(key)) return value is String ? value : null;
    if (key == 'voice_words') {
      return value is List &&
              value.every((e) => e is String && _curve.hasMatch(e))
          ? value.cast<String>()
          : null;
    }
    if (_listKeys.contains(key)) {
      return value is List && value.every((e) => e is String)
          ? value.cast<String>()
          : null;
    }
    if (_dayMapKeys.contains(key) && value is String) {
      try {
        final map = jsonDecode(value);
        final ok =
            map is Map<String, dynamic> &&
            map.entries.every(
              (e) =>
                  _dayKey.hasMatch(e.key) &&
                  e.value is int &&
                  (e.value as int) >= 0,
            );
        return ok ? value : null;
      } on FormatException {
        return null;
      }
    }
    return null;
  }

  Map<String, Object> exportData() => {
    for (final key in _prefs.getKeys()) key: ?validValue(key, _prefs.get(key)),
  };

  /// Замінює весь прогрес на [data] (уже перевірені [validValue]).
  Future<void> importData(Map<String, Object> data) async {
    final old = exportData().keys.toList();
    await BackupFiles.replaceInts(old, {
      for (final MapEntry(:key, :value) in data.entries)
        if (value is int) key: value,
    });
    await _prefs.reload();
    // Розпочате заняття належало попередньому прогресу.
    await _prefs.remove('day_plan');
    for (final MapEntry(:key, :value) in data.entries) {
      switch (value) {
        case bool():
          await _prefs.setBool(key, value);
        case String():
          await _prefs.setString(key, value);
        case List<String>():
          await _prefs.setStringList(key, value);
      }
    }
  }

  // ---------- Голос ----------

  /// Тест голосу вже пропонували (пройдено чи відкладено).
  bool get voiceAsked => _prefs.getBool('voice_asked') ?? false;
  Future<void> setVoiceAsked() => _prefs.setBool('voice_asked', true);

  /// Криві останніх слів, півтони від 100 Гц (зберігаємо в десятих).
  List<List<double>> get voiceWords => [
    for (final w in _prefs.getStringList('voice_words') ?? const <String>[])
      [for (final v in w.split(' ')) (int.tryParse(v) ?? 0) / 10],
  ];
  Future<void> setVoiceWords(List<List<double>> words) =>
      _prefs.setStringList('voice_words', [
        for (final w in words.skip(max(0, words.length - VoiceProfile.keep)))
          w.map((v) => (v * 10).round()).join(' '),
      ]);

  VoiceProfile? get voice => VoiceProfile.of(voiceWords);

  /// Уточнює профіль словом з уроку. Чужий голос поруч (далеко за межами
  /// діапазону) не рахуємо.
  Future<void> addVoiceWord(ToneContour c) async {
    final known = voice;
    if (known == null) return;
    if (c.mean < known.low - 5 || c.mean > known.high + 5) return;
    await setVoiceWords([...voiceWords, c.absolute]);
  }

  // ---------- Кольори ----------

  /// Відкриті кольорові теми (id рівнів). Раз відкрита тема не зникає.
  Set<String> get unlockedThemes => {
    '1',
    ...?_prefs.getStringList('themes_unlocked'),
  };
  Future<void> unlockThemes(Iterable<String> ids) => _prefs.setStringList(
    'themes_unlocked',
    {...unlockedThemes, ...ids}.toList(),
  );

  /// Обрана тема. null = автоматично: колір найвищого відкритого рівня.
  String? get chosenTheme => _prefs.getString('theme');
  Future<void> setChosenTheme(String? id) =>
      id == null ? _prefs.remove('theme') : _prefs.setString('theme', id);

  /// Вигляд: 'system' (як у телефоні), 'light' або 'dark'.
  String get look => _prefs.getString('look') ?? 'system';
  Future<void> setLook(String value) => _prefs.setString('look', value);

  // ---------- Мікрофон ----------

  /// Перевірка мікрофона. Стосується цього телефона, тому у файл прогресу
  /// не потрапляє.
  MicLevels? get mic {
    final noise = _prefs.getInt('mic_noise');
    final voice = _prefs.getInt('mic_voice');
    return noise == null || voice == null
        ? null
        : MicLevels(noise: noise, voice: voice);
  }

  Future<void> setMic(MicLevels mic) async {
    await _prefs.setInt('mic_noise', mic.noise);
    await _prefs.setInt('mic_voice', mic.voice);
  }

  // ---------- Підказки ----------

  /// Розділи знайомства із застосунком (guide.dart), які вже показано.
  /// У файл прогресу не потрапляють.
  Set<String> get guideDone =>
      (_prefs.getStringList('guide_done') ?? const []).toSet();
  Future<void> markGuideDone(Iterable<String> ids) =>
      _prefs.setStringList('guide_done', {...guideDone, ...ids}.toList());

  /// Показати всі підказки знову. Запитання про них не повторюємо.
  Future<void> resetGuide() => _prefs.setStringList('guide_done', ['asked']);

  /// Чи є хоч одне почате слово.
  bool get hasStarted => _prefs.getKeys().any(
    (k) => k.startsWith('step_') && !k.startsWith('step_$writingPrefix'),
  );

  /// Чи людина вже щось учила (не перший запуск).
  bool get hasStudied =>
      lettersDone.isNotEmpty ||
      activeDays.isNotEmpty ||
      _prefs.getKeys().any((k) => k.startsWith('step_'));
}
