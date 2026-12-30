import 'package:material_ui/material_ui.dart';

import 'themes.dart';

import 'audio.dart';
import 'letters.dart';
import 'letters_screen.dart';
import 'military.dart';
import 'menu_screens.dart' show currentLevel, groupFinished, planGroups;
import 'progress.dart';
import 'search.dart';
import 'words.dart';

/// Меню вибору слів: пошук і галочки біля груп. Вибір зберігається одразу,
/// екран закривається стрілкою вгорі або кнопкою «назад» телефону.
class SelectScreen extends StatefulWidget {
  const SelectScreen({super.key, required this.audio, required this.progress});

  final AudioService audio;
  final Progress progress;

  @override
  State<SelectScreen> createState() => _SelectScreenState();
}

class _SelectScreenState extends State<SelectScreen> {
  final _search = TextEditingController();
  late Set<String> _selected = widget.progress.selectedGroups;

  bool _matches(WordGroup g, String q) {
    if (q.isEmpty) return true;
    if (g.title.toLowerCase().contains(q)) return true;
    return g.words.any((w) => wordMatches(w, q));
  }

  Future<void> _toggle(String id, bool on) async {
    setState(() {
      _selected = {..._selected};
      on ? _selected.add(id) : _selected.remove(id);
    });
    await widget.progress.setSelectedGroups(_selected);
  }

  Widget _tile(WordGroup g, String q) {
    final p = widget.progress;
    return CheckboxListTile(
      value: _selected.contains(g.id),
      onChanged: (v) => _toggle(g.id, v ?? false),
      title: Text(g.title),
      subtitle: Text(
        q.isEmpty
            ? 'Вивчено ${p.learnedCount(g.words.map((w) => w.id))} з ${g.words.length}'
            : g.words
                  .where((w) => wordMatches(w, q))
                  .map((w) => '${w.zh} ${w.pinyin} — ${w.uk}')
                  .join(', '),
      ),
    );
  }

  /// Частина рівня, яка згортається, щоб довгий список не заважав.
  /// Розгорнута та, де вчишся зараз, і та, де є вибрані групи.
  Widget _part(String levelId, int part) {
    final p = widget.progress;
    final gs = [
      for (final g in groupsOfLevel(levelId))
        if (g.part == part) g,
    ];
    final ids = [for (final g in gs) ...g.words.map((w) => w.id)];
    final learned = p.learnedCount(ids);
    final current = planGroups(p)
        .firstWhere((g) => !groupFinished(p, g), orElse: () => groups.last);
    final open =
        (current.level == levelId && current.part == part) ||
        gs.any((g) => _selected.contains(g.id));
    return ExpansionTile(
      key: PageStorageKey('part_${levelId}_$part'),
      initiallyExpanded: open,
      leading: learned == ids.length
          ? Icon(Icons.check_circle, color: goodColor(context))
          : const Icon(Icons.layers_outlined),
      title: Text('Частина $part'),
      subtitle: Text('${gs.length} груп · вивчено $learned з ${ids.length}'),
      children: [for (final g in gs) _tile(g, '')],
    );
  }

  /// Окремий курс: сам до плану не входить, лише якщо позначити групи.
  Widget _military() {
    final ids = [
      for (final g in militaryGroups)
        for (final w in g.words) w.id,
    ];
    return ExpansionTile(
      key: const PageStorageKey('military'),
      initiallyExpanded: militaryGroups.any((g) => _selected.contains(g.id)),
      leading: const Icon(Icons.military_tech_outlined),
      title: const Text('Військовий курс'),
      subtitle: Text(
        'Окремий, за бажанням · вивчено '
        '${widget.progress.learnedCount(ids)} з ${ids.length}',
      ),
      children: [for (final g in militaryGroups) _tile(g, '')],
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.progress;
    final q = _search.text.trim().toLowerCase();
    final shown = allGroups.where((g) => _matches(g, q)).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Меню вибору слів')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Група або слово',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  if (q.isEmpty)
                    ListTile(
                      leading: const Icon(Icons.graphic_eq),
                      title: const Text('Піньїнь і тони'),
                      subtitle: Text(
                        'Почни звідси · пройдено ${p.lettersDone.length}/${letters.length}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                LettersScreen(audio: widget.audio, progress: p),
                          ),
                        );
                        if (mounted) setState(() {});
                      },
                    ),
                  if (q.isEmpty)
                    CheckboxListTile(
                      value: _selected.isEmpty,
                      onChanged: (_) async {
                        setState(() => _selected = {});
                        await p.setSelectedGroups({});
                      },
                      title: const Text('Далі за планом'),
                      subtitle: Text(
                        'Застосунок сам обирає тему на кожен день'
                        '${p.startLevel == null ? '' : ' (зараз ${currentLevel(p).title})'}',
                      ),
                    ),
                  if (q.isEmpty && p.startLevel != null)
                    ListTile(
                      leading: const Icon(Icons.undo),
                      title: Text(
                        'Повернутися до плану з ${levels.first.title}',
                      ),
                      subtitle: const Text(
                        'Ти перейшов на вищий рівень після тесту. '
                        'Вивчене не зникне.',
                      ),
                      onTap: () async {
                        await p.setStartLevel(null);
                        if (mounted) setState(() {});
                      },
                    ),
                  if (q.isEmpty && _selected.isNotEmpty)
                    const ListTile(
                      leading: Icon(Icons.info_outline),
                      title: Text(
                        'Обрана тема буде в наступному занятті. '
                        'Потім план піде далі сам.',
                      ),
                    ),
                  const Divider(height: 1),
                  if (q.isNotEmpty)
                    for (final g in shown) _tile(g, q)
                  else
                    for (final level in levels) ...[
                      _LevelHeader(level: level, progress: p),
                      if (partsOfLevel(level.id).length == 1)
                        for (final g in groupsOfLevel(level.id)) _tile(g, q)
                      else
                        for (final part in partsOfLevel(level.id))
                          _part(level.id, part),
                    ],
                  if (q.isEmpty) _military(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LevelHeader extends StatelessWidget {
  const _LevelHeader({required this.level, required this.progress});

  final Level level;
  final Progress progress;

  @override
  Widget build(BuildContext context) {
    final words = [for (final g in groupsOfLevel(level.id)) ...g.words];
    final learned = progress.learnedCount(words.map((w) => w.id));
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${level.title} · ${level.about}',
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          Text('$learned/${words.length}', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
