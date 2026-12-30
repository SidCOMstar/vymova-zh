import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'themes.dart';

import 'audio.dart';
import 'edition.dart';
import 'hanzi_text.dart';
import 'lesson.dart';
import 'military.dart';
import 'native_sentences.dart';
import 'native_talks.dart';
import 'phrases.dart';
import 'pron_score.dart';
import 'progress.dart';
import 'words.dart';
import 'study_time.dart';
import 'voice_take.dart';

/// Список: набори речень і діалоги за рівнями.
class TalkListScreen extends StatefulWidget {
  const TalkListScreen({
    super.key,
    required this.audio,
    required this.progress,
  });

  final AudioService audio;
  final Progress progress;

  @override
  State<TalkListScreen> createState() => _TalkListScreenState();
}

class _TalkListScreenState extends State<TalkListScreen> {
  Future<void> _open(Talk talk, {bool listen = false}) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => TalkScreen(
          talk: talk,
          audio: widget.audio,
          progress: widget.progress,
          listen: listen,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _list(List<Talk> talks) {
    final theme = Theme.of(context);
    final p = widget.progress;
    final done = p.talksDone;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        for (final level in levels)
          for (final part in partsOfLevel(level.id)) ...[
            if (talks.any((t) => t.level == level.id && t.part == part))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text(
                  partsOfLevel(level.id).length > 1
                      ? '${level.title} · частина $part'
                      : level.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            for (final t in talks.where(
              (t) => t.level == level.id && t.part == part,
            ))
              _TalkTile(
                talk: t,
                done: done.contains(t.id),
                progress: p,
                onTap: () => _open(t),
              ),
          ],
      ],
    );
  }

  /// Живий запис можна спершу просто послухати.
  Future<void> _openNative(Talk talk) async {
    final listen = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.headphones),
              title: const Text('Послухати'),
              subtitle: Text(
                talk.isDialogue
                    ? 'Увесь діалог підряд, з текстом'
                    : 'Усі речення підряд, з текстом',
              ),
              onTap: () => Navigator.pop(context, true),
            ),
            ListTile(
              leading: const Icon(Icons.mic),
              title: Text(
                talk.isDialogue ? 'Говорити за ролями' : 'Повторювати',
              ),
              subtitle: Text(
                talk.isDialogue
                    ? 'Повторюєш репліки за живим голосом'
                    : 'Кажеш кожне речення за живим голосом',
              ),
              onTap: () => Navigator.pop(context, false),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (listen == null || !mounted) return;
    await _open(talk, listen: listen);
  }

  Widget _nativeList() {
    final theme = Theme.of(context);
    final done = widget.progress.talksDone;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(
            'Тут говорять люди, а не синтезатор. Діалоги записано повільно й '
            'чітко, від простих до довгих, а окремі речення звичайним темпом. '
            'Букву r у піньїні (哪儿 nǎr) вимовляй як «р» у кінці '
            'попереднього складу.',
            locale: zhLocale,
            style: theme.textTheme.bodyMedium,
          ),
        ),
        for (final (i, title) in nativeParts.indexed) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          for (final t in [
            ...nativeTalks,
            ...nativeSentences,
          ].where((t) => t.part == i + 1))
            ListTile(
              leading: Icon(
                Icons.record_voice_over_outlined,
                color: theme.colorScheme.primary,
              ),
              title: Text(t.title),
              subtitle: Text(
                '${t.about} · ${t.isDialogue ? 'реплік' : 'речень'}:\u00A0'
                '${t.lines.length}',
              ),
              trailing: done.contains(t.id)
                  ? Icon(Icons.check_circle, color: goodColor(context))
                  : const Icon(Icons.chevron_right),
              onTap: () => _openNative(t),
            ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Речення та діалоги'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Речення'),
              Tab(text: 'Діалоги'),
              Tab(text: 'Живі голоси'),
            ],
          ),
        ),
        body: TabBarView(
          children: [_list(sentenceSets), _list(dialogues), _nativeList()],
        ),
      ),
    );
  }
}

class _TalkTile extends StatelessWidget {
  const _TalkTile({
    required this.talk,
    required this.done,
    required this.progress,
    required this.onTap,
  });

  final Talk talk;
  final bool done;
  final Progress progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gs = allGroups.where((g) => talk.groups.contains(g.id)).toList();
    final ids = [for (final g in gs) ...g.words.map((w) => w.id)];
    final started = ids.where(progress.isStarted).length;
    final ready = ids.isEmpty || started * 2 >= ids.length;
    return ListTile(
      leading: Icon(
        talk.isDialogue ? Icons.forum_outlined : Icons.short_text,
        color: theme.colorScheme.primary,
      ),
      title: Text(talk.title),
      subtitle: Text(
        '${talk.about}\n'
        'Слова: ${gs.map((g) => g.title).join(', ')}'
        '${ready ? '' : ' (ще мало вивчено)'}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      isThreeLine: true,
      trailing: done
          ? Icon(Icons.check_circle, color: goodColor(context))
          : const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

enum _Phase { partner, idle, reference, getReady, recording, playback, review }

/// Говоримо цілі фрази. Твоя репліка: еталон → запис → твій запис
/// і еталон → «Правильно» або «Ще раз». Репліку співрозмовника
/// застосунок просто програє.
///
/// [swapped]: помінятися ролями в діалозі. [hideText]: китайський текст
/// твоїх реплік прихований, говориш з пам'яті за перекладом.
/// [listen]: лише слухаємо, обидві ролі грає запис.
class TalkScreen extends StatefulWidget {
  const TalkScreen({
    super.key,
    required this.talk,
    required this.audio,
    required this.progress,
    this.swapped = false,
    this.hideText = false,
    this.listen = false,
    this.onDone,
  });

  /// Діалог є кроком заняття: замість вікна «Готово» кажемо, що далі.
  final VoidCallback? onDone;
  final Talk talk;
  final AudioService audio;
  final Progress progress;
  final bool swapped;
  final bool hideText;
  final bool listen;

  @override
  State<TalkScreen> createState() => _TalkScreenState();
}

class _TalkScreenState extends State<TalkScreen> with StudyTime<TalkScreen> {
  @override
  Progress? get studyProgress => widget.progress;

  int _index = 0;
  _Phase _phase = _Phase.idle;
  int _cycle = 0;
  late final _take = VoiceTake(widget.audio);
  final _taps = TapGuard();
  PronResult? _result;
  bool _checking = false;
  final _scroll = ScrollController();

  List<Say> get _lines => widget.talk.lines;
  Say get _line => _lines[_index];
  bool _mine(Say s) => !widget.listen && s.partner == widget.swapped;

  /// Текст репліки видно: не режим «без тексту» або вже після запису.
  bool get _showText =>
      !widget.hideText || _phase == _Phase.playback || _phase == _Phase.review;

  @override
  void initState() {
    super.initState();
    widget.audio.hidden.addListener(_onHidden);
    WidgetsBinding.instance.addPostFrameCallback((_) => _runLine());
  }

  /// Застосунок згорнули: вправу зупиняємо. Після повернення репліку
  /// співрозмовника програємо знову, а свою користувач почне кнопкою.
  void _onHidden() {
    if (!widget.audio.hidden.value) {
      if (_phase == _Phase.idle && !_mine(_line)) _runLine();
      return;
    }
    if (_phase == _Phase.idle || _phase == _Phase.review) return;
    _cancelCycle();
    _setPhase(_Phase.idle);
  }

  bool _alive(int cycle) => mounted && cycle == _cycle;

  void _setPhase(_Phase phase) {
    if (mounted) setState(() => _phase = phase);
  }

  Future<void> _cancelCycle() async {
    _cycle++;
    await Future.wait([_take.cancel(), widget.audio.stopAll()]);
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// Поточна репліка: співрозмовника програємо, свою говоримо.
  Future<void> _runLine() async {
    await _cancelCycle();
    final cycle = _cycle;
    await widget.audio.deleteLast();
    _clearResult();
    _scrollDown();
    if (!_mine(_line)) {
      _setPhase(_Phase.partner);
      await widget.audio.speakReference(_line.zh, asset: _line.asset);
      if (!_alive(cycle)) return;
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (!_alive(cycle)) return;
      await _next();
      return;
    }
    if (!widget.hideText) {
      _setPhase(_Phase.reference);
      await widget.audio.speakReference(_line.zh, asset: _line.asset);
      if (!_alive(cycle)) return;
    }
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
    // Довша фраза — більше часу. З пам'яті говорять повільніше.
    final words = syllableCount(_line.zh);
    final seconds = (4 + words * (widget.hideText ? 0.7 : 0.45)).clamp(5, 15);
    final path = await _take.record(
      max: Duration(milliseconds: (seconds * 1000).round()),
      // 1,5 с тиші після мовлення: у фразі бувають паузи між словами.
      silentTicks: 15,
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

  Future<void> _check(String path) async {
    if (!widget.progress.checkPronunciation) return;
    setState(() => _checking = true);
    final take = ++_checkId;
    final result = await widget.audio.pronunciation.check(
      path,
      _line.zh,
      _line.pinyin,
    );
    if (!mounted || take != _checkId) return;
    setState(() {
      _checking = false;
      _result = result;
    });
  }

  Future<void> _playback(int cycle) async {
    _setPhase(_Phase.playback);
    await widget.audio.playMineThenReference(_line.zh, asset: _line.asset);
    if (!_alive(cycle)) return;
    _setPhase(_Phase.review);
  }

  Future<void> _mainButton() async {
    switch (_phase) {
      case _Phase.recording:
        _take.finish();
      case _Phase.idle:
      case _Phase.reference:
      case _Phase.getReady:
        // Репліку співрозмовника не записуємо: її програємо знову.
        if (!_mine(_line)) {
          await _runLine();
          return;
        }
        await _cancelCycle();
        await _record(_cycle);
      case _Phase.review:
      case _Phase.playback:
        await _cancelCycle();
        await _playback(_cycle);
      case _Phase.partner:
        break;
    }
  }

  /// Еталон ще раз. Після нього вертаємося туди, де були: якщо запис уже
  /// є, його й далі можна зарахувати.
  Future<void> _reference() async {
    final back = _phase;
    if (back != _Phase.idle && back != _Phase.review) return;
    await _cancelCycle();
    final cycle = _cycle;
    _setPhase(_Phase.reference);
    await widget.audio.speakReference(_line.zh, asset: _line.asset);
    if (_alive(cycle)) _setPhase(back);
  }

  /// Кнопки «Правильно» і «Пропустити фразу».
  Future<void> _nextTapped() => _taps.run(_next);

  Future<void> _next() async {
    await _cancelCycle();
    await widget.audio.deleteLast();
    if (!mounted) return;
    if (_index + 1 < _lines.length) {
      setState(() => _index++);
      unawaited(_runLine());
      return;
    }
    if (widget.listen) {
      await _listened();
      return;
    }
    await widget.progress.markTalkDone(widget.talk.id);
    if (!mounted) return;
    final onDone = widget.onDone;
    if (onDone != null) {
      onDone();
      return;
    }
    final again = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          widget.talk.isDialogue ? 'Діалог пройдено ↺' : 'Речення пройдено ↺',
        ),
        content: const Text(
          'Щоб закріпити, спробуй ще раз без тексту $langInstr: '
          'бачиш лише переклад і говориш з пам\'яті.',
        ),
        actions: [
          if (widget.talk.isDialogue)
            TextButton(
              onPressed: () => Navigator.pop(context, 'swap'),
              child: const Text('Помінятися ролями'),
            ),
          if (!widget.hideText)
            TextButton(
              onPressed: () => Navigator.pop(context, 'hide'),
              child: const Text('Без тексту'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Готово'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (again == null) {
      Navigator.pop(context);
      return;
    }
    await Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => TalkScreen(
          talk: widget.talk,
          audio: widget.audio,
          progress: widget.progress,
          swapped: again == 'swap' ? !widget.swapped : widget.swapped,
          hideText: again == 'hide' || widget.hideText,
        ),
      ),
    );
  }

  /// Діалог прослухано: ще раз або говорити самому.
  Future<void> _listened() async {
    final next = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Прослухано'),
        content: const Text(
          'Послухай ще раз, поки не почнеш розуміти на слух, '
          'а тоді спробуй говорити.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ще раз'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Говорити'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Готово'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (next == null) {
      Navigator.pop(context);
      return;
    }
    await Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => TalkScreen(
          talk: widget.talk,
          audio: widget.audio,
          progress: widget.progress,
          listen: next,
        ),
      ),
    );
  }

  @override
  void dispose() {
    widget.audio.hidden.removeListener(_onHidden);
    _cancelCycle();
    widget.audio.deleteLast();
    _scroll.dispose();
    super.dispose();
  }

  String get _status => switch (_phase) {
    _Phase.partner =>
      widget.listen ? 'Слухай діалог…' : 'Слухай співрозмовника…',
    _Phase.reference => 'Слухай еталон…',
    _Phase.getReady =>
      widget.hideText ? 'Скажи $langInstr з пам\'яті…' : 'Приготуйся…',
    _Phase.recording => 'Говори! Запис зупиниться сам після паузи',
    _Phase.playback => 'Твій запис, потім еталон',
    _Phase.review => 'Звучить як еталон?',
    _Phase.idle => 'Натисни мікрофон і говори',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canListen = _phase == _Phase.idle || _phase == _Phase.review;
    final mode = [
      if (widget.swapped) 'ролі навпаки',
      if (widget.hideText) 'без тексту',
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.talk.title} ${_index + 1}/${_lines.length}',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Пропустити фразу',
            onPressed: _phase == _Phase.partner ? null : _nextTapped,
            icon: const Icon(Icons.skip_next),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LinearProgressIndicator(value: (_index + 1) / _lines.length),
              const SizedBox(height: 8),
              Text(
                [widget.talk.about, ...mode].join(' · '),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              Expanded(child: widget.talk.isDialogue ? _chat() : _card(theme)),
              if (_checking || _result != null) ...[
                const SizedBox(height: 8),
                HeardLine(checking: _checking, result: _result),
              ],
              const SizedBox(height: 8),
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
                      icon: Icons.volume_up,
                      label: 'Еталон',
                      onPressed: canListen ? _reference : null,
                    ),
                  ),
                  Flexible(
                    child: RoundButton(
                      icon: _phase == _Phase.idle ? Icons.mic : Icons.replay,
                      label: _phase == _Phase.idle ? 'Говорити' : 'Ще раз',
                      onPressed: switch (_phase) {
                        _Phase.idle => _mainButton,
                        _Phase.review => _runLine,
                        _ => null,
                      },
                    ),
                  ),
                  Flexible(
                    child: RoundButton(
                      icon: Icons.check,
                      label: 'Правильно',
                      big: true,
                      onPressed: _phase == _Phase.review ? _nextTapped : null,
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

  /// Набір речень: одна велика картка.
  Widget _card(ThemeData theme) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_showText)
              HanziText(_line.zh, _line.pinyin, size: 32)
            else
              Text(
                '…',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium,
              ),
            const SizedBox(height: 12),
            Text(
              _line.uk,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );
  }

  /// Діалог: репліки як у месенджері, твої праворуч.
  Widget _chat() {
    return ListView.builder(
      controller: _scroll,
      itemCount: _index + 1,
      itemBuilder: (context, i) {
        final s = _lines[i];
        final current = i == _index;
        final mine = _mine(s);
        return _Bubble(
          say: s,
          mine: widget.listen ? s.partner : mine,
          who: widget.listen
              ? (s.partner ? 'Б' : 'А')
              : (mine ? 'Ти' : 'Співрозмовник'),
          current: current,
          showText: !mine || !current || _showText,
          onTap: current
              ? null
              : () => widget.audio.speakReference(s.zh, asset: s.asset),
        );
      },
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.say,
    required this.mine,
    required this.who,
    required this.current,
    required this.showText,
    required this.onTap,
  });

  final Say say;
  final bool mine;

  /// Чия репліка.
  final String who;
  final bool current;
  final bool showText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = mine ? scheme.primaryContainer : scheme.surfaceContainerHigh;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.8,
        ),
        child: Opacity(
          opacity: current ? 1 : 0.6,
          child: Material(
            color: color,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: current
                  ? BorderSide(color: scheme.primary, width: 2)
                  : BorderSide.none,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: mine
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  children: [
                    Text(who, style: theme.textTheme.labelSmall),
                    if (showText)
                      HanziText(
                        say.zh,
                        say.pinyin,
                        size: current ? 26 : 22,
                        align: WrapAlignment.start,
                      )
                    else
                      Text('…', style: theme.textTheme.titleLarge),
                    Text(say.uk, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            ),
          ),
        ),
      ).padded(mine),
    );
  }
}

extension on Widget {
  Widget padded(bool mine) => Padding(
    padding: EdgeInsets.only(
      top: 4,
      bottom: 4,
      left: mine ? 32 : 0,
      right: mine ? 0 : 32,
    ),
    child: this,
  );
}
