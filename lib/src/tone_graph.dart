import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'themes.dart';

/// Лінія висоти голосу: сіра — еталон, кольорова — твій запис.
class ToneGraph extends StatelessWidget {
  const ToneGraph({
    super.key,
    required this.mine,
    this.reference,
    this.wrong = false,
    this.height = 64,
  });

  final List<double> mine;
  final List<double>? reference;
  final bool wrong;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = wrong ? almostColor(context) : goodColor(context);
    Widget key(Color c, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 14, height: 4, color: c),
        const SizedBox(width: 4),
        Text(text, style: theme.textTheme.bodySmall),
      ],
    );
    return Semantics(
      label: 'Графік висоти голосу: еталон і твій запис',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: height,
            width: double.infinity,
            child: CustomPaint(
              painter: _Lines(mine, reference, color, scheme.outline),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (reference != null) ...[
                key(scheme.outline, 'еталон'),
                const SizedBox(width: 16),
              ],
              key(color, 'ти'),
            ],
          ),
        ],
      ),
    );
  }
}

/// Сама лінія, без підписів: як має рухатися голос.
class ToneLine extends StatelessWidget {
  const ToneLine(this.points, {super.key, required this.color});

  final List<double> points;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 44,
      width: double.infinity,
      child: CustomPaint(painter: _Lines(points, null, color, color)),
    ),
  );
}

class _Lines extends CustomPainter {
  _Lines(this.mine, this.reference, this.color, this.refColor);

  final List<double> mine;
  final List<double>? reference;
  final Color color;
  final Color refColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Однаковий масштаб для обох ліній, щонайменше ±5 півтонів: інакше
    // рівний перший тон виглядав би хвилею.
    final all = [...mine, ...?reference];
    final top = max(5.0, all.reduce(max));
    final low = min(-5.0, all.reduce(min));
    Path line(List<double> ys) {
      final p = Path();
      for (var i = 0; i < ys.length; i++) {
        final x = 4 + (size.width - 8) * i / (ys.length - 1);
        final y = 4 + (size.height - 8) * (top - ys[i]) / (top - low);
        i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
      }
      return p;
    }

    Paint pen(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final r = reference;
    if (r != null && r.length > 1) {
      canvas.drawPath(line(r), pen(refColor.withValues(alpha: 0.6), 6));
    }
    if (mine.length > 1) canvas.drawPath(line(mine), pen(color, 3));
  }

  @override
  bool shouldRepaint(_Lines old) =>
      old.mine != mine || old.reference != reference || old.color != color;
}
