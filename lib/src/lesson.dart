import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'themes.dart';

import 'audio.dart';
import 'guide.dart';
import 'grammar.dart';
import 'group_picture.dart';
import 'grammar_screen.dart';
import 'hanzi_text.dart';
import 'literal_text.dart';
import 'military.dart';
import 'phrases.dart';
import 'pinyin.dart';
import 'pron_score.dart';
import 'progress.dart';
import 'tone_graph.dart';
import 'tone_refs.dart';
import 'words.dart';
import 'study_time.dart';
import 'voice_take.dart';

const requiredRepeats = 3;

/// Що робимо зі словами уроку.
enum LessonMode {
  /// Слово [requiredRepeats] рази, потім у реченні. Для тем поза заняттям.
  full,

  /// Нове слово: слухаєш і кажеш [requiredRepeats] рази.
  learn,

  /// Старе слово: згадуєш з перекладу або читаєш ієрогліф, один раз.
  recall,

  /// Речення зі словом, один раз. Слово тут не зараховується.
  sentences,

  /// Слова, де минулого разу не вийшов тон. Слово тут не зараховується.
  tones,
}

enum _Stage { word, sentence }

enum _Phase { idle, reference, getReady, recording, playback, review }

/// Урок: слова по черзі, як саме, каже [LessonMode].
///
/// Цикл одного повтору: еталон → через 1 с сам вмикається запис →
/// запис зупиняється після паузи в мовленні (або кнопкою «Готово») →
/// одразу звучить мій запис і еталон → «Так, звучить» або «Ще раз».
class LessonScreen extends StatefulWidget {
  const LessonScreen({
    super.key,
    required this.title,
    required this.words,
    required this.audio,
    required this.progress,
    this.mode = LessonMode.full,
    this.reading = const {},
    this.groupId,
    this.onDone,
  });

  final String title;
  final List<Word> words;
  final AudioService audio;
  final Progress progress;
  final LessonMode mode;

  /// Які слова в [LessonMode.recall] читаємо за ієрогліфом (id).
  final Set<String> reading;

  /// Тема, картинку якої показуємо над новим словом.
  final String? groupId;

  /// Урок є кроком заняття: замість вікна «Слова пройдено» кажемо, що далі.
  /// Отримує слова, які лишилися без вимови.
  final ValueChanged<List<Word>>? onDone;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen>
    with StudyTime<LessonScreen> {
  @override
  Progress? get studyProgress => widget.progress;

  late List<Word> _words = widget.words;
  int _index = 0;
  late _Stage _stage = _firstStage;
  int _repeats = 0;
  _Phase _phase = _Phase.idle;

  /// Згадування: слово вже показано (після запису або еталона).
  bool _revealed = false;
  final List<Word> _skipped = [];

  /// Кожен новий цикл збільшує лічильник; старий цикл бачить це і зупиняється.
  int _cycle = 0;
  late final _take = VoiceTake(widget.audio);
  final _taps = TapGuard();

  // Що підсвічує знайомство з першим тренуванням.
  final _cardKey = GlobalKey();
  final _listenKey = GlobalKey();
  final _speakKey = GlobalKey();
  final _acceptKey = GlobalKey();
  final _skipKey = GlobalKey();

  /// Підказка розпізнавача для останнього запису.
  PronResult? _result;
  bool _checking = false;

  LessonMode get _mode => widget.mode;
  bool get _isRecall => _mode == LessonMode.recall;
  _Stage get _firstStage =>
      _mode == LessonMode.sentences ? _Stage.sentence : _Stage.word;

  /// Скільки разів кажемо слово.
  int get _times => switch (_mode) {
    LessonMode.full || LessonMode.learn => requiredRepeats,
    _ => 1,
  };

  Word get _word => _words[_index];
  String get _target => _stage == _Stage.sentence ? _word.sentence : _word.zh;

  /// Вбудований запис для поточного слова чи речення.
  String get _targetAsset =>
      'assets/audio/${_stage == _Stage.sentence ? 's' : 'w'}_${_word.id}.ogg';

  @override
  void initState() {
    super.initState();
    widget.audio.hidden.addListener(_onHidden);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _guide();
      if (mounted) await _start();
    });
  }

  /// Перше тренування: спершу пояснюємо кнопки.
  Future<void> _guide() =>
      runGuide(context, widget.progress, GuideSection.lesson, [
        GuideStep(
          _cardKey,
          'Слово',
          'Як пишеться, як читається і що означає. Після запису тут '
              'з\'явиться, що почув телефон і чи правильні тони.',
        ),
        GuideStep(
          _listenKey,
          'Еталон',
          'Зразок вимови. Він звучить сам, а тут можна послухати ще раз.',
        ),
        GuideStep(
          _speakKey,
          'Говорити',
          'Після еталона мікрофон вмикається сам. Скажи слово і '
              'помовч: запис зупиниться, і ти почуєш себе та еталон.',
        ),
        GuideStep(
          _acceptKey,
          'Правильно',
          'Звучить схоже? Торкнись, і підемо далі. Нове слово кажемо '
              '$requiredRepeats рази.',
        ),
        GuideStep(
          _skipKey,
          'Не можу говорити',
          'Пропускає слово. Воно не зарахується і повернеться пізніше.',
        ),
      ]);

  /// Застосунок згорнули: вправу зупиняємо, після повернення
  /// користувач сам натисне кнопку.
  void _onHidden() {
    if (!widget.audio.hidden.value) return;
    if (_phase == _Phase.idle || _phase == _Phase.review) return;
    _cancelCycle();
    _setPhase(_Phase.idle);
  }

  /// Сьогодні слово вже пройдене, наступне повторення пізніше.
  bool _done(Word w) => widget.progress.isDoneForNow(w.id);

  /// Якщо частину групи вже вивчено, питаємо: продовжити чи почати спочатку.
  /// У занятті не питаємо: пройдені сьогодні слова просто пропускаємо.
  Future<void> _start() async {
    if (_mode != LessonMode.full) {
      if (_mode == LessonMode.learn || _isRecall) {
        final left = widget.words.where((w) => !_done(w)).toList();
        if (left.isNotEmpty) setState(() => _words = left);
      }
      await _runCycle();
      return;
    }
    final left = widget.words.where((w) => !_done(w)).toList();
    final done = widget.words.length - left.length;
    if (done > 0 && left.isNotEmpty) {
      final again = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Продовжимо?'),
          content: Text(
            'Сьогодні вже пройдено $done з ${widget.words.length} слів. '
            'Лишилося ${left.length}.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Почати з початку'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Продовжити далі'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (again == false) setState(() => _words = left);
    }
    await _runCycle();
  }

  bool _alive(int cycle) => mounted && cycle == _cycle;

  void _setPhase(_Phase phase) {
    if (mounted) setState(() => _phase = phase);
  }

  Future<void> _cancelCycle() async {
    _cycle++;
    await Future.wait([_take.cancel(), widget.audio.stopAll()]);
  }

  /// Еталон, потім (якщо ввімкнено) автоматичний запис.
  Future<void> _runCycle() async {
    await _cancelCycle();
    final cycle = _cycle;
    await widget.audio.deleteLast();
    _clearResult();
    if (_isRecall) {
      // Спершу згадати: мікрофон людина вмикає сама, коли готова.
      _setPhase(_Phase.idle);
      return;
    }
    _setPhase(_Phase.reference);
    await widget.audio.speakReference(_target, asset: _targetAsset);
    if (!_alive(cycle)) return;
    if (!widget.progress.autoRecord) {
      _setPhase(_Phase.idle);
      return;
    }
    _setPhase(_Phase.getReady);
    await Future<void>.delayed(const Duration(seconds: 1));
    if (!_alive(cycle)) return;
    await _record(cycle);
  }

  Future<void> _record(int cycle) async {
    if (!await micAllowed(context, widget.audio)) {
      if (_alive(cycle)) _setPhase(_Phase.idle);
      return;
    }
    if (!_alive(cycle)) return;
    _clearResult();
    final path = await _take.record(
      max: Duration(seconds: _stage == _Stage.sentence ? 8 : 4),
      silentTicks: 12,
      onStarted: () => _setPhase(_Phase.recording),
    );
    if (!_alive(cycle)) return;
    if (path == null) {
      _setPhase(_Phase.idle);
      return;
    }
    unawaited(_check(path));
    await _playback(cycle);
  }

  int _checkId = 0;

  void _clearResult() {
    _checkId++;
    if (_result == null && !_checking) return;
    if (mounted) {
      setState(() {
        _result = null;
        _checking = false;
      });
    }
  }

  /// Розпізнавання йде паралельно з програванням запису й еталону.
  Future<void> _check(String path) async {
    if (!widget.progress.checkPronunciation) return;
    setState(() => _checking = true);
    final take = ++_checkId;
    final word = _word;
    final isSentence = _stage == _Stage.sentence;
    final result = await widget.audio.pronunciation.check(
      path,
      _target,
      isSentence ? word.sentencePinyin : word.pinyin,
    );
    // Де не вийшов тон, з того почнемо наступне заняття.
    if (!isSentence && result != null && result.tones.isNotEmpty) {
      await widget.progress.noteTone(
        word.id,
        wrong: result.toneWrong,
        contour: result.contour,
      );
    }
    // Перевірка належить запису, а не програванню: якщо тим часом натиснули
    // «Послухати ще раз», підказку все одно показуємо.
    if (!mounted || take != _checkId) return;
    setState(() {
      _checking = false;
      _result = result;
    });
  }

  Future<void> _playback(int cycle) async {
    _revealed = true;
    _setPhase(_Phase.playback);
    await widget.audio.playMineThenReference(_target, asset: _targetAsset);
    if (!_alive(cycle)) return;
    _setPhase(_Phase.review);
  }

  /// Велика кнопка: почати запис, закінчити запис або послухати ще раз.
  Future<void> _mainButton() async {
    switch (_phase) {
      case _Phase.recording:
        _take.finish();
      case _Phase.idle:
      case _Phase.reference:
      case _Phase.getReady:
        await _cancelCycle();
        await _record(_cycle);
      case _Phase.review:
      case _Phase.playback:
        await _cancelCycle();
        await _playback(_cycle);
    }
  }

  /// Згадане слово сказати ще раз, без нового «згадай».
  Future<void> _again() async {
    if (!_isRecall) return _runCycle();
    await _cancelCycle();
    await _record(_cycle);
  }

  /// Еталон ще раз. Після нього вертаємося туди, де були: якщо запис уже
  /// є, його й далі можна зарахувати.
  Future<void> _reference() async {
    final back = _phase;
    if (back != _Phase.idle && back != _Phase.review) return;
    await _cancelCycle();
    final cycle = _cycle;
    _revealed = true;
    _setPhase(_Phase.reference);
    await widget.audio.speakReference(_target, asset: _targetAsset);
    if (_alive(cycle)) _setPhase(back);
  }

  Future<void> _accept() => _taps.run(() async {
    if (_phase != _Phase.review) return;
    _setPhase(_Phase.reference);
    await _cancelCycle();
    await widget.audio.deleteLast();
    if (!mounted) return;
    if (_stage == _Stage.word) {
      final more = _repeats + 1 < _times;
      if (more || _mode == LessonMode.full) {
        setState(() {
          _repeats++;
          if (!more) _stage = _Stage.sentence;
        });
        unawaited(_runCycle());
        return;
      }
    }
    switch (_mode) {
      case LessonMode.full || LessonMode.learn || LessonMode.recall:
        await widget.progress.markLearned(_word.id);
      case LessonMode.tones:
        // Без перевірки телефоном віримо людині, інакше слово лишилося б
        // у розминці назавжди.
        if (!widget.progress.checkPronunciation) {
          await widget.progress.noteTone(_word.id, wrong: false);
        }
      case LessonMode.sentences:
        break;
    }
    await _next();
  });

  Future<void> _cantSpeakNow() => _taps.run(() async {
    await _cancelCycle();
    _skipped.add(_word);
    await _next();
  });

  /// Групи, усі слова яких були в цьому уроці (повторення мішає різні).
  List<WordGroup> get _lessonGroups {
    final ids = widget.words.map((w) => w.id).toSet();
    return allGroups
        .where((g) => g.words.every((w) => ids.contains(w.id)))
        .toList();
  }

  static bool _literalShown(Word word) => allGroups.any(
    (g) => literalAlwaysShown(g.level) && g.words.contains(word),
  );

  /// Діалог, для якого слова цих груп головні.
  static Talk? _talkFor(List<WordGroup> gs) {
    final ids = gs.map((g) => g.id).toSet();
    for (final t in [...dialogues, ...militaryTalks]) {
      if (ids.contains(t.groups.first)) return t;
    }
    return null;
  }

  Future<void> _next() async {
    await widget.audio.deleteLast();
    if (!mounted) return;
    if (_index + 1 >= _words.length) {
      final onDone = widget.onDone;
      if (onDone != null) {
        onDone(_skipped);
        return;
      }
      final rules = [
        for (final g in _lessonGroups) ...[
          ...rulesOfGroup(g.id),
          ...militaryRules.where((r) => r.group == g.id),
        ],
      ];
      final talk = _talkFor(_lessonGroups);
      final next = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Слова пройдено ↺'),
          content: Text(
            _skipped.isEmpty
                ? 'Усі слова вимовлені. Повторення завтра.'
                : 'Без вимови лишилося: ${_skipped.map((w) => w.zh).join(', ')}. '
                      'Вони не зараховані — повернись до них, коли зможеш говорити.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(rules.isEmpty ? 'Добре' : 'На сьогодні досить'),
            ),
            if (rules.isNotEmpty)
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('До граматики'),
              ),
          ],
        ),
      );
      if (!mounted) return;
      if (next != true) {
        Navigator.pop(context);
        return;
      }
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) => RuleScreen(
            queue: rules,
            audio: widget.audio,
            progress: widget.progress,
            dialogue: talk,
          ),
        ),
      );
      return;
    }
    setState(() {
      _index++;
      _stage = _firstStage;
      _revealed = false;
      _repeats = 0;
    });
    unawaited(_runCycle());
  }

  @override
  void dispose() {
    widget.audio.hidden.removeListener(_onHidden);
    _cancelCycle();
    widget.audio.deleteLast();
    super.dispose();
  }

  /// Лінія голосу з минулого разу, коли тон не вийшов.
  List<double>? _lastTone(Word word) {
    final line = widget.progress.toneFix[word.id];
    return line == null || line.length < 2 ? null : line;
  }

  String get _status => switch (_phase) {
    _Phase.reference => 'Слухай еталон…',
    _Phase.getReady => 'Приготуйся…',
    _Phase.recording => 'Говори! Запис зупиниться сам після паузи',
    _Phase.playback => 'Твій запис, потім еталон',
    _Phase.review => 'Звучить як еталон?',
    _Phase.idle =>
      _isRecall && !_revealed
          ? 'Не пам\'ятаєш? Торкнись картки'
          : 'Натисни мікрофон і говори',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final word = _word;
    final isSentence = _stage == _Stage.sentence;
    final hidden = _isRecall && !_revealed;
    final reading = widget.reading.contains(word.id);
    final groupId = widget.groupId;
    // Картинка лише там, де слову й підказці не стане тісно.
    final roomy = MediaQuery.sizeOf(context).height >= 740;
    final canListen = _phase == _Phase.idle || _phase == _Phase.review;
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('${widget.title} ${_index + 1}/${_words.length}'),
        ),
        actions: [
          IconButton(
            key: _skipKey,
            tooltip: 'Не можу зараз говорити',
            onPressed: _cantSpeakNow,
            icon: const Icon(Icons.skip_next),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LinearProgressIndicator(
                value:
                    (_index +
                        (_mode != LessonMode.full
                            ? _repeats / _times
                            : isSentence
                            ? 0.75
                            : _repeats / 4)) /
                    _words.length,
              ),
              const SizedBox(height: 16),
              // Картка слова (стопка карток, як на ескізі)
              Expanded(
                key: _cardKey,
                child: Stack(
                  children: [
                    Positioned.fill(
                      top: 10,
                      left: 8,
                      right: 8,
                      child: Card(color: scheme.surfaceContainerHigh),
                    ),
                    Positioned.fill(
                      bottom: 10,
                      child: Card(
                        elevation: 2,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: hidden && canListen ? _reference : null,
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: _Centered(
                              children: [
                                if (hidden) ...[
                                  Text(
                                    reading
                                        ? 'Прочитай уголос'
                                        : 'Як це китайською?',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.labelLarge,
                                  ),
                                  const SizedBox(height: 12),
                                  if (reading)
                                    HanziText(
                                      word.zh,
                                      word.pinyin,
                                      size: 64,
                                      showPinyin: false,
                                      colours: false,
                                    )
                                  else
                                    Text(
                                      word.uk,
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.displaySmall,
                                    ),
                                ] else if (!isSentence) ...[
                                  if (_mode == LessonMode.tones) ...[
                                    Text(
                                      'Минулого разу тон пішов не туди',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.labelLarge,
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  if (groupId != null && roomy) ...[
                                    Center(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(16),
                                        child: SizedBox.square(
                                          dimension: 130,
                                          child: GroupPicture(groupId: groupId),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  HanziText(word.zh, word.pinyin, size: 56),
                                  const SizedBox(height: 12),
                                  Text(
                                    word.uk,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ] else ...[
                                  Text(
                                    _mode == LessonMode.sentences
                                        ? 'Скажи речення'
                                        : 'Тепер у реченні',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.labelLarge,
                                  ),
                                  const SizedBox(height: 12),
                                  HanziText(
                                    word.sentence,
                                    word.sentencePinyin,
                                    size: 32,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    word.sentenceUk,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  if (word.literal != null)
                                    LiteralText(
                                      word.literal!,
                                      shown: _literalShown(word),
                                      align: TextAlign.center,
                                    ),
                                ],
                                if (_checking || _result != null) ...[
                                  const SizedBox(height: 16),
                                  HeardLine(
                                    checking: _checking,
                                    result: _result,
                                    reference: isSentence
                                        ? null
                                        : toneRefs['w_${word.id}'],
                                  ),
                                ],
                                if (_mode == LessonMode.tones &&
                                    _result == null &&
                                    !_checking)
                                  if (_lastTone(word) case final mine?) ...[
                                    const SizedBox(height: 16),
                                    ToneGraph(
                                      mine: mine,
                                      reference: toneRefs['w_${word.id}'],
                                      wrong: true,
                                    ),
                                  ],
                                if (_isRecall && !hidden) ...[
                                  const SizedBox(height: 16),
                                  DayDots(
                                    word: word,
                                    progress: widget.progress,
                                  ),
                                ],
                                if (word.tip != null && !hidden) ...[
                                  const SizedBox(height: 16),
                                  Text(
                                    'Підказка: ${word.tip}',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (!isSentence && _times > 1)
                Text(
                  'Повтори: $_repeats з $_times',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              const SizedBox(height: 4),
              SizedBox(
                height: 48,
                child: _phase == _Phase.recording
                    ? TextButton.icon(
                        onPressed: _mainButton,
                        style: TextButton.styleFrom(
                          foregroundColor: scheme.error,
                        ),
                        icon: const Icon(Icons.fiber_manual_record),
                        label: const Text('Говори! Торкнись, щоб закінчити'),
                      )
                    : _phase == _Phase.review
                    ? TextButton.icon(
                        onPressed: _mainButton,
                        icon: const Icon(Icons.hearing),
                        label: const Text(
                          'Звучить як еталон? Послухати ще раз',
                        ),
                      )
                    : Center(
                        child: Text(
                          _status,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Flexible(
                    child: RoundButton(
                      key: _listenKey,
                      icon: Icons.volume_up,
                      label: 'Еталон',
                      onPressed: canListen ? _reference : null,
                    ),
                  ),
                  Flexible(
                    child: RoundButton(
                      key: _speakKey,
                      icon: _phase == _Phase.idle ? Icons.mic : Icons.replay,
                      label: _phase == _Phase.idle ? 'Говорити' : 'Ще раз',
                      onPressed: switch (_phase) {
                        _Phase.idle => _mainButton,
                        _Phase.review => _again,
                        _ => null,
                      },
                    ),
                  ),
                  Flexible(
                    child: RoundButton(
                      key: _acceptKey,
                      icon: Icons.check,
                      label: 'Правильно',
                      big: true,
                      onPressed: _phase == _Phase.review ? _accept : null,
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

/// Три кружечки: скільки різних днів слово вже вимовлено.
class DayDots extends StatelessWidget {
  const DayDots({super.key, required this.word, required this.progress});

  final Word word;
  final Progress progress;

  @override
  Widget build(BuildContext context) {
    // Сьогоднішній раз додаємо одразу: він зарахується кнопкою «Правильно».
    final days =
        progress.daysDone(word.id) + (progress.isDoneForNow(word.id) ? 0 : 1);
    final text = days == Progress.daysToLearn
        ? 'вивчене!'
        : days > Progress.daysToLearn
        ? 'вивчене, повторюємо'
        : 'день $days з ${Progress.daysToLearn}';
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: [
        for (var i = 0; i < Progress.daysToLearn; i++)
          Icon(
            i < days ? Icons.circle : Icons.circle_outlined,
            size: 14,
            color: goodColor(context),
          ),
        const SizedBox(width: 2),
        Text(text),
      ],
    );
  }
}

class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.big = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final size = big ? 72.0 : 64.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: IconButton.filledTonal(
            onPressed: onPressed,
            iconSize: big ? 40 : 28,
            icon: Icon(icon),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, textAlign: TextAlign.center),
      ],
    );
  }
}

/// Вміст картки: по центру, а якщо не вміщається, прокручується.
class _Centered extends StatelessWidget {
  const _Centered({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

/// «Почуто: …», тони й графік висоти голосу. Це підказка, а не вирок.
class HeardLine extends StatelessWidget {
  const HeardLine({
    super.key,
    required this.checking,
    required this.result,
    this.reference,
  });

  final bool checking;
  final PronResult? result;

  /// Крива тону еталона, якщо вона є.
  final List<double>? reference;

  /// Лише тон одного складу, без розпізнавання.
  static bool _toneOnly(PronResult r) => r.heard.isEmpty && r.score > 0;

  static String? toneText(PronResult r) {
    if (r.tones.isEmpty) return null;
    if (!r.toneWrong) {
      return r.tones.length == 1 ? 'Тон правильний' : 'Тони правильні';
    }
    return [
      for (final (i, t) in r.tones.indexed)
        if (t.wrong)
          '${r.tones.length > 1 ? 'Склад ${i + 1}: т' : 'Т'}реба '
              '${toneName(t.expected)}, а схоже на ${toneName(t.heard)}',
    ].join('. ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = result;
    if (checking || r == null) {
      return Text(
        'Перевіряю вимову…',
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium,
      );
    }
    final (icon, color, label) = switch (r.verdict) {
      PronVerdict.good => (Icons.check_circle, goodColor(context), 'Зрозуміло'),
      PronVerdict.close => (Icons.help, almostColor(context), 'Майже'),
      PronVerdict.bad => (Icons.cancel, theme.colorScheme.error, 'Не схоже'),
    };
    final toneOnly = _toneOnly(r);
    final tones = toneText(r);
    final text = toneOnly
        ? tones ?? ''
        : r.heard.isEmpty
        ? 'Слів не почуто. Скажи голосніше'
        : '$label ${r.score}%. Почуто: «${r.heard}»';
    // Якщо слова не розібрати, говорити про тони зарано.
    final showTones =
        !toneOnly && tones != null && r.verdict != PronVerdict.bad;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              toneOnly && r.toneWrong ? Icons.help : icon,
              color: toneOnly && r.toneWrong ? almostColor(context) : color,
              size: 22,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: toneOnly && r.toneWrong ? almostColor(context) : color,
                ),
              ),
            ),
          ],
        ),
        if (showTones)
          Text(
            tones,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: r.toneWrong ? almostColor(context) : null,
            ),
          ),
        if (r.contour != null && (showTones || toneOnly)) ...[
          const SizedBox(height: 4),
          ToneGraph(mine: r.contour!, reference: reference, wrong: r.toneWrong),
        ],
      ],
    );
  }
}
