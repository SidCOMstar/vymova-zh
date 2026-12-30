/// «Заняття на сьогодні»: що і в якому порядку робити. Без екранів, лише план.
///
/// День: розминка тонів → згадати старі слова → нові слова → правило →
/// речення або діалог. Скільки нових слів, залежить від часу на день.
/// Розпочатий план зберігається, тож заняття можна продовжити пізніше.
library;

import 'dart:convert';
import 'dart:math';

import 'grammar.dart';
import 'letters.dart';
import 'menu_screens.dart' show planGroups;
import 'military.dart';
import 'phrases.dart';
import 'progress.dart';
import 'words.dart';

enum StepKind { tone, recall, learn, rule, sentences, talk }

/// Стільки пропущених слів теми не затримують план: вони приєднуються
/// до наступної теми.
const maxLeftovers = 2;

/// Скільки слів, де не вийшов тон, беремо в розминку.
const maxToneWords = 4;

/// Найперше заняття коротке: лише кілька слів.
const firstDayWords = 4;

/// Якщо нових слів менше, того дня вистачає правила без окремих речень.
const _wordsForSentences = 4;

/// Приблизно скільки секунд забирає слово: еталон, запис і прослуховування.
const _recallSeconds = 15;
const _learnSeconds = 35;

/// 11–99 окремо не вчимо: їх складає правило «Складаємо числа».
const numbersRule = 'num';
const numbersByRule = {
  'shiyi', 'shier', 'shisan', 'shisi', 'shiwu', 'shiliu', 'shiqi', //
  'shiba', 'shijiu', 'ershi', 'sanshi', 'sishi', 'wushi', 'liushi',
  'qishi', 'bashi', 'jiushi',
};

/// Скільки нових слів щонайбільше за заняття: 10 хв — 4–5, 15 хв — 6–7,
/// 30 хв — 12–13.
int maxNewWords(int minutes) => ((minutes * 0.4).round() + 1).clamp(2, 20);

/// Скільки старих слів займають половину заняття. Якщо їх назбиралося
/// більше, це день повторення: нових слів не беремо.
int recallBeforeNew(int minutes) => minutes * 60 ~/ 2 ~/ _recallSeconds;

/// Більше старих слів за одне заняття не згадуємо, решта почекає.
int maxRecall(int minutes) => minutes * 45 ~/ _recallSeconds;

const _letterTitles = {
  'ā á ǎ à': 'Чотири тони',
  'b p': 'Звуки b і p',
  'd t': 'Звуки d і t',
  'g k h': 'Звуки g, k, h',
  'j q x': 'Звуки j, q, x',
  'zh ch': 'Звуки zh, ch, sh, r',
  'z c s': 'Звуки z, c, s',
  'ü n ng': 'Звуки ü, n, ng',
};

class DayStep {
  const DayStep(
    this.kind, {
    this.words = const [],
    this.reading = const {},
    this.group,
    this.letter,
    this.rule,
    this.talk,
  });

  final StepKind kind;
  final List<Word> words;

  /// Які зі старих слів читаємо за ієрогліфом; решту згадуємо з перекладу.
  final Set<String> reading;

  /// Тема нових слів.
  final WordGroup? group;

  /// Сторінка звуків.
  final Letter? letter;
  final Rule? rule;
  final Talk? talk;

  String get title => switch (kind) {
    StepKind.tone =>
      letter == null ? 'Розминка тонів' : _letterTitles[letter!.char]!,
    StepKind.recall => _recallTitle,
    StepKind.learn => 'Нові слова: ${lowerFirst(group!.title)}',
    StepKind.rule => 'Правило: ${lowerFirst(rule!.title)}',
    StepKind.sentences => 'Речення з новими словами',
    StepKind.talk =>
      talk!.isDialogue ? 'Діалог «${talk!.title}»' : 'Речення «${talk!.title}»',
  };

  String get about => switch (kind) {
    StepKind.tone =>
      letter == null
          ? '${countWords(words.length)}, де не вийшов тон'
          : words.isEmpty
          ? 'Слухаєш і повторюєш голосом'
          : 'І ${countWords(words.length)}, де не вийшов тон',
    StepKind.recall =>
      reading.isEmpty
          ? '${countWords(words.length)}, з перекладу'
          : reading.length == words.length
          ? '${countWords(words.length)}, ієрогліфи без піньїню'
          : '${countWords(reading.length)} ієрогліфами, '
                '${words.length - reading.length} з перекладу',
    StepKind.learn => countWords(words.length),
    StepKind.rule =>
      'Приклади і ${rule!.exercises.length} '
          '${countForm(rule!.exercises.length, 'вправа', 'вправи', 'вправ')}',
    StepKind.sentences => countSentences(words.length),
    StepKind.talk => talk!.about,
  };

  String get _recallTitle {
    if (reading.length == words.length) {
      return 'Прочитай ${countWords(words.length)}';
    }
    if (reading.isNotEmpty) return 'Прочитай і згадай';
    final ids = {for (final w in words) w.id};
    final titles = [
      for (final g in allGroups)
        if (g.words.any((w) => ids.contains(w.id))) lowerFirst(g.title),
    ];
    return titles.length > 2
        ? 'Згадай старі слова'
        : 'Згадай: ${titles.join(', ')}';
  }

  /// Приблизно скільки секунд.
  int get seconds => switch (kind) {
    StepKind.tone =>
      (letter?.sounds.length ?? 0) * 45 + words.length * _recallSeconds,
    StepKind.recall => words.length * _recallSeconds,
    StepKind.learn => words.length * _learnSeconds,
    StepKind.rule => 150,
    StepKind.sentences => words.length * 12,
    StepKind.talk => talk!.lines.length * 10,
  };

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'words': [for (final w in words) w.id],
    'reading': [...reading],
    'group': group?.id,
    'letter': letter?.char,
    'rule': rule?.id,
    'talk': talk?.id,
  };

  /// null, якщо слова чи діалогу вже немає (оновили застосунок).
  static DayStep? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final kind = StepKind.values.asNameMap()[json['kind']];
    final ids = json['words'];
    final reading = json['reading'];
    if (kind == null || ids is! List || reading is! List) return null;
    final words = _wordsById(ids);
    if (words.length != ids.length) return null;
    final step = DayStep(
      kind,
      words: words,
      reading: reading.whereType<String>().toSet(),
      group: allGroups.where((g) => g.id == json['group']).firstOrNull,
      letter: letters.where((l) => l.char == json['letter']).firstOrNull,
      rule: _allRules.where((r) => r.id == json['rule']).firstOrNull,
      talk: _talks.where((t) => t.id == json['talk']).firstOrNull,
    );
    final whole = switch (kind) {
      StepKind.tone => step.letter != null || words.isNotEmpty,
      StepKind.recall || StepKind.sentences => words.isNotEmpty,
      StepKind.learn => words.isNotEmpty && step.group != null,
      StepKind.rule => step.rule != null,
      StepKind.talk => step.talk != null,
    };
    return whole ? step : null;
  }
}

class DayPlan {
  const DayPlan(
    this.steps,
    this.day, {
    this.done = 0,
    this.number = 1,
    this.review = false,
    this.did = const {},
    this.choice = '',
    this.minutesGoal = 0,
  });

  final List<DayStep> steps;

  /// День, коли заняття почали. Закінчене після півночі не займає новий день.
  final String day;

  /// Скільки кроків уже пройдено.
  final int done;

  /// Котрий це день занять.
  final int number;

  /// Повторень назбиралося багато, тому нових слів сьогодні немає.
  final bool review;

  /// Що вже було сьогодні в попередніх заняттях: друга сторінка звуків чи
  /// друге правило того самого дня не потрібні.
  final Set<StepKind> did;

  /// Обрані теми й час, для яких складено план.
  final String choice;
  final int minutesGoal;

  bool get finished => done >= steps.length;
  int get minutes =>
      (steps.skip(done).fold(0, (a, s) => a + s.seconds) / 60).ceil();

  Set<StepKind> get allDid => {
    ...did,
    for (final s in steps.take(done)) s.kind,
  };

  DayPlan _at(int done, {String? choice}) => DayPlan(
    steps,
    day,
    done: done,
    number: number,
    review: review,
    did: did,
    choice: choice ?? this.choice,
    minutesGoal: minutesGoal,
  );

  Map<String, Object?> toJson() => {
    'day': day,
    'done': done,
    'number': number,
    'review': review,
    'did': [for (final k in did) k.name],
    'choice': choice,
    'minutes': minutesGoal,
    'steps': steps,
  };
}

List<Talk> get _talks => [...dialogues, ...militaryTalks, ...sentenceSets];
List<Rule> get _allRules => [...rules, ...militaryRules];

List<Word> _wordsById(Iterable<Object?> ids) {
  final wanted = ids.toSet();
  if (wanted.isEmpty) return const [];
  final byId = {
    for (final g in allGroups)
      for (final w in g.words)
        if (wanted.contains(w.id)) w.id: w,
  };
  return [for (final id in ids) ?byId[id]];
}

String _choice(Progress p) =>
    '${p.startLevel ?? ''}|${(p.selectedGroups.toList()..sort()).join(',')}';

/// План на сьогодні: розпочатий або новий. Якщо людина обрала іншу тему
/// або, ще не почавши, інший час, план складаємо заново.
DayPlan todayPlan(Progress p) {
  final saved = _saved(p);
  if (saved == null || saved.choice != _choice(p)) return buildPlan(p);
  if (saved.done == 0 && saved.minutesGoal != p.dailyMinutes) {
    return buildPlan(p);
  }
  return saved;
}

DayPlan? _saved(Progress p) {
  final raw = p.dayPlan;
  if (raw == null) return null;
  try {
    final json = jsonDecode(raw);
    if (json is! Map<String, dynamic>) return null;
    if (json['day'] != Progress.dayKey(DateTime.now())) return null;
    if (json
        case {
          'day': final String day,
          'done': final int done,
          'number': final int number,
          'review': final bool review,
          'did': final List<dynamic> did,
          'choice': final String choice,
          'minutes': final int minutes,
          'steps': final List<dynamic> list,
        }
        when done >= 0 && list.isNotEmpty) {
      final steps = [for (final s in list) ?DayStep.fromJson(s)];
      if (steps.length != list.length) return null;
      return DayPlan(
        steps,
        day,
        done: done,
        number: number,
        review: review,
        did: {for (final k in did) ?StepKind.values.asNameMap()[k]},
        choice: choice,
        minutesGoal: minutes,
      );
    }
    return null;
  } on FormatException {
    return null;
  }
}

Future<void> savePlan(Progress p, DayPlan plan) =>
    p.setDayPlan(jsonEncode(plan));

/// Складає нове заняття. [on]: на який день (для «Завтра»).
DayPlan buildPlan(Progress p, {DateTime? on}) {
  final time = on ?? DateTime.now();
  final earlier = on == null ? _saved(p) : null;
  final did = earlier?.allDid ?? const <StepKind>{};
  final minutes = p.dailyMinutes;

  // Розминка: нова сторінка звуків і слова, де не вийшов тон.
  final lettersDone = p.lettersDone;
  final letter = did.contains(StepKind.tone)
      ? null
      : letters.where((l) => !lettersDone.contains(l.char)).firstOrNull;
  final toneWords = did.contains(StepKind.tone)
      ? const <Word>[]
      : _wordsById(p.toneFix.keys).take(maxToneWords).toList();

  final seen = <String>{};
  final due = [
    for (final g in allGroups)
      for (final w in g.words)
        if (p.isDue(w.id, time) && seen.add(w.id)) w,
  ]..sort((a, b) => p.dueDate(a.id)!.compareTo(p.dueDate(b.id)!));
  // Спершу ті, що чекають найдовше.
  final recall = due.take(maxRecall(minutes)).toList();
  final reading = {
    for (final w in recall)
      if (_reads(p, w)) w.id,
  };

  final review = due.length > recallBeforeNew(minutes);
  final (group, fresh) = _newWords(p, minutes, review: review);
  final (rule, waiting) = did.contains(StepKind.rule)
      ? (null, false)
      : _nextRule(p, group, fresh);
  final talk = _nextTalk(p, group, fresh);
  // Діалог і нове правило разом лише тоді, коли правила вже чекають.
  final ruleToday = talk != null && talk.isDialogue && !waiting ? null : rule;

  final steps = [
    if (letter != null || toneWords.isNotEmpty)
      DayStep(StepKind.tone, letter: letter, words: toneWords),
    if (recall.isNotEmpty)
      DayStep(
        StepKind.recall,
        words: [
          ...recall.where((w) => reading.contains(w.id)),
          ...recall.where((w) => !reading.contains(w.id)),
        ],
        reading: reading,
      ),
    if (group != null) DayStep(StepKind.learn, words: fresh, group: group),
    if (ruleToday != null) DayStep(StepKind.rule, rule: ruleToday),
    if (talk != null && (talk.isDialogue || fresh.isEmpty))
      DayStep(StepKind.talk, talk: talk)
    else if (group != null &&
        (ruleToday == null || fresh.length >= _wordsForSentences))
      DayStep(StepKind.sentences, words: fresh, group: group),
  ];
  // Усе вивчено, і повторювати нічого: речення останньої теми.
  if (steps.isEmpty) {
    final last = planGroups(p).lastWhere(
      (g) => g.words.any((w) => p.isStarted(w.id)),
      orElse: () => groups.first,
    );
    steps.add(
      DayStep(
        StepKind.sentences,
        words: last.words.take(maxNewWords(minutes)).toList(),
        group: last,
      ),
    );
  }
  return DayPlan(
    steps,
    Progress.dayKey(time),
    // Наступного дня рахуємо, ніби сьогоднішнє заняття пройдено.
    number: earlier?.number ?? p.dayCount + 1,
    review: review && group == null,
    did: did,
    choice: _choice(p),
    minutesGoal: minutes,
  );
}

/// День 2: згадуємо з перекладу, день 3: читаємо без піньїню. Далі способи
/// чергуються.
bool _reads(Progress p, Word w) {
  final days = p.daysDone(w.id);
  if (days > Progress.intervals.length - 1) return p.dueDate(w.id)!.day.isEven;
  return days.isEven;
}

List<Word> _unstarted(Progress p, WordGroup g) => [
  for (final w in g.words)
    if (!p.isStarted(w.id) && !numbersByRule.contains(w.id)) w,
];

/// Тема і слова на сьогодні. Довгу тему ділимо на рівні частини.
(WordGroup?, List<Word>) _newWords(
  Progress p,
  int minutes, {
  required bool review,
}) {
  final picked = p.selectedGroups;
  final chosen = allGroups.where((g) => picked.contains(g.id)).firstOrNull;
  final WordGroup? group;
  if (chosen != null) {
    group = chosen;
  } else if (review) {
    group = null;
  } else {
    final open = planGroups(p).where((g) => _unstarted(p, g).isNotEmpty);
    group =
        open.where((g) => _unstarted(p, g).length > maxLeftovers).firstOrNull ??
        open.firstOrNull;
  }
  if (group == null) return (null, const []);

  final left = <Word>[];
  if (chosen == null) {
    // Пропущені слова попередніх тем.
    for (final g in planGroups(p)) {
      if (g.id == group.id || left.length >= maxLeftovers) break;
      left.addAll(_unstarted(p, g));
    }
  }
  final own = _unstarted(p, group);
  final fresh = [...left.take(maxLeftovers), ...own];
  // Обрана тема, яку вже вчили: повторюємо її.
  if (fresh.isEmpty) fresh.addAll(group.words);
  final most = p.hasStarted ? maxNewWords(minutes) : firstDayWords;
  if (fresh.length <= most) return (group, fresh);
  final parts = (fresh.length / most).ceil();
  return (group, fresh.take((fresh.length / parts).ceil()).toList());
}

/// Перше непройдене правило теми, слова якої вже знайомі. Друге значення:
/// чи чекає воно ще з попередніх днів.
(Rule?, bool) _nextRule(Progress p, WordGroup? today, List<Word> fresh) {
  final now = {for (final w in fresh) w.id};
  Rule? soon;
  final plan = planGroups(p);
  final order = [if (today != null && !plan.contains(today)) today, ...plan];
  for (final g in order) {
    final unstarted = _unstarted(p, g);
    final before = unstarted.isEmpty;
    if (unstarted.length == g.words.length && !now.contains(g.words.first.id)) {
      continue;
    }
    final isToday = g.id == today?.id;
    if (!unstarted.every((w) => now.contains(w.id))) {
      if (isToday) continue;
      // Кілька пропущених слів правилу не заважають.
      if (unstarted.length > maxLeftovers) continue;
    }
    final open = _allRules
        .where((r) => r.group == g.id && p.ruleBest(r.id) == null)
        .toList();
    if (open.isEmpty) continue;
    // Без «Складаємо числа» 11–99 не з'являться, тож воно перше.
    final rule =
        open.where((r) => r.id == numbersRule).firstOrNull ?? open.first;
    if (before || !isToday) return (rule, true);
    // Тему щойно закінчено: правило одразу, якщо слів сьогодні небагато.
    if (fresh.length <= firstDayWords) soon ??= rule;
  }
  return (soon, false);
}

/// Діалог або набір речень, слова якого вже знайомі: щонайменше половина
/// кожної теми, а сьогоднішню тему закінчено. Спершу діалоги.
Talk? _nextTalk(Progress p, WordGroup? today, List<Word> fresh) {
  final done = p.talksDone;
  final now = {for (final w in fresh) w.id};
  bool known(Word w) =>
      now.contains(w.id) || p.isStarted(w.id) || numbersByRule.contains(w.id);
  bool ready(Talk t) {
    if (done.contains(t.id)) return false;
    final gs = allGroups.where((g) => t.groups.contains(g.id));
    return gs.isNotEmpty &&
        gs.every((g) {
          final n = g.words.where(known).length;
          return g.id == today?.id
              ? n == g.words.length
              : n * 2 >= g.words.length;
        });
  }

  final military = militaryGroups.any((g) => g.id == today?.id);
  final all = [
    for (final t in _talks)
      if ((military || !militaryTalks.contains(t)) && ready(t)) t,
  ];
  return all.where((t) => t.groups.contains(today?.id)).firstOrNull ??
      all.firstOrNull;
}

/// Крок пройдено. Обрана вручну тема після цього відпускає план далі.
Future<DayPlan> finishStep(Progress p, DayPlan plan) async {
  final step = plan.steps[plan.done];
  final g = step.group;
  if (step.kind == StepKind.learn &&
      g != null &&
      _unstarted(p, g).length <= maxLeftovers) {
    await p.setSelectedGroups(p.selectedGroups..remove(g.id));
  }
  if (step.rule?.id == numbersRule) {
    for (final id in numbersByRule) {
      await p.introduce(id);
    }
  }
  final next = plan._at(plan.done + 1, choice: _choice(p));
  if (next.finished) await p.setDayCount(plan.number);
  await savePlan(p, next);
  return next;
}

/// Що буде завтра, одним-двома реченнями.
String tomorrowText(Progress p) {
  final now = DateTime.now();
  final plan = buildPlan(p, on: DateTime(now.year, now.month, now.day + 1));
  final parts = [
    for (final s in plan.steps)
      switch (s.kind) {
        StepKind.tone =>
          s.letter == null
              ? 'розминка тонів'
              : lowerFirst(_letterTitles[s.letter!.char]!),
        StepKind.recall => 'повторення: ${countWords(s.words.length)}',
        StepKind.learn =>
          s.group!.words.any((w) => p.isStarted(w.id))
              ? 'ще ${countWords(s.words.length)} з теми «${s.group!.title}»'
              : 'нова тема «${s.group!.title}»',
        StepKind.rule => 'правило «${s.rule!.title}»',
        StepKind.sentences => null,
        StepKind.talk =>
          s.talk!.isDialogue
              ? 'діалог «${s.talk!.title}»'
              : 'речення «${s.talk!.title}»',
      },
  ].nonNulls.toList();
  if (parts.isEmpty) return 'Повторимо речення.';
  final last = parts.removeLast();
  final text = parts.isEmpty ? last : '${parts.join(', ')} і $last';
  return '${text[0].toUpperCase()}${text.substring(1)}.';
}

/// «Тварини» → «тварини», але «IT: код» лишається.
String lowerFirst(String s) {
  if (s.length < 2 || s[1] != s[1].toLowerCase()) return s;
  return s[0].toLowerCase() + s.substring(1);
}

/// 1 слово, 2 слова, 5 слів.
String countWords(int n) => '$n ${countForm(n, 'слово', 'слова', 'слів')}';
String countSentences(int n) =>
    '$n ${countForm(n, 'речення', 'речення', 'речень')}';
String countMinutes(int n) =>
    '$n ${countForm(n, 'хвилина', 'хвилини', 'хвилин')}';

String countForm(int n, String one, String few, String many) {
  final tens = n % 100;
  if (tens >= 11 && tens <= 14) return many;
  return switch (n % 10) {
    1 => one,
    2 || 3 || 4 => few,
    _ => many,
  };
}

/// Найбільше число нових слів для підказки «Час на день».
String newWordsText(int minutes) {
  final most = maxNewWords(minutes);
  return '${max(2, most - 2)}–$most нових слів';
}
