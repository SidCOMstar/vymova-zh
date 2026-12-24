import 'package:material_ui/material_ui.dart';

/// Рівні, де дослівний переклад видно завжди. Далі його відкривають дотиком.
bool literalAlwaysShown(String levelId) => levelId == '1' || levelId == '2';

/// Дослівний переклад речення: одразу або після дотику.
class LiteralText extends StatefulWidget {
  const LiteralText(
    this.text, {
    super.key,
    required this.shown,
    this.align = TextAlign.start,
  });

  final String text;
  final bool shown;
  final TextAlign align;

  @override
  State<LiteralText> createState() => _LiteralTextState();
}

class _LiteralTextState extends State<LiteralText> {
  bool _open = false;

  @override
  void didUpdateWidget(LiteralText old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _open = false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (widget.shown || _open) {
      return Text(
        'дослівно: ${widget.text}',
        textAlign: widget.align,
        style: theme.textTheme.bodySmall,
      );
    }
    return InkWell(
      onTap: () => setState(() => _open = true),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          'Показати дослівно',
          textAlign: widget.align,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}
