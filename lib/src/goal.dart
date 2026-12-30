import 'package:material_ui/material_ui.dart';

import 'daily.dart' show newWordsText;
import 'progress.dart';

/// Скільки хвилин на день радимо.
const recommendedMinutes = 15;

const _choices = [10, recommendedMinutes, 20, 30, 45, 60];

/// Вікно «Час на день»: готові варіанти або своє число.
Future<void> chooseDailyGoal(BuildContext context, Progress progress) async {
  final now = progress.dailyMinutes;
  var picked = await showDialog<int>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Скільки часу на день?'),
      children: [
        for (final n in _choices)
          ListTile(
            title: Text('$n хв'),
            subtitle: Text(
              '${n == recommendedMinutes ? 'Радимо: ' : ''}${newWordsText(n)}',
            ),
            trailing: n == now ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(context, n),
          ),
        ListTile(
          leading: const Icon(Icons.edit_outlined),
          title: Text(
            _choices.contains(now) ? 'Свій час' : 'Свій час: $now хв',
          ),
          trailing: _choices.contains(now) ? null : const Icon(Icons.check),
          onTap: () => Navigator.pop(context, 0),
        ),
      ],
    ),
  );
  if (picked == 0 && context.mounted) {
    picked = await showDialog<int>(
      context: context,
      builder: (_) => _OwnGoal(start: now),
    );
  }
  if (picked != null && picked > 0) await progress.setDailyMinutes(picked);
}

class _OwnGoal extends StatefulWidget {
  const _OwnGoal({required this.start});

  final int start;

  @override
  State<_OwnGoal> createState() => _OwnGoalState();
}

class _OwnGoalState extends State<_OwnGoal> {
  late final _text = TextEditingController(text: '${widget.start}');

  int? get _value {
    final n = int.tryParse(_text.text.trim());
    return n != null && Progress.validGoal(n) ? n : null;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Свій час'),
    content: TextField(
      controller: _text,
      autofocus: true,
      keyboardType: TextInputType.number,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: 'Хвилин на день',
        errorText: _value == null
            ? 'Від ${Progress.minGoal} до ${Progress.maxGoal}'
            : null,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Скасувати'),
      ),
      FilledButton(
        onPressed: _value == null ? null : () => Navigator.pop(context, _value),
        child: const Text('Зберегти'),
      ),
    ],
  );
}
