import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'strokes.dart';

/// Малює ієрогліф у клітинці з пунктирними лініями, як у китайському зошиті.
class HanziPainter extends CustomPainter {
  HanziPainter({
    required this.strokes,
    required this.done,
    required this.ink,
    required this.grid,
    this.ghost,
    this.moving = 0,
    this.movingColor,
    this.finger = const [],
    this.fingerColor,
  });

  final List<StrokeShape> strokes;

  /// Скільки перших рисок уже написано.
  final int done;
  final Color ink;
  final Color grid;

  /// Колір блідого зразка всього знака; null: не показувати.
  final Color? ghost;

  /// Частка риски номер [done], яку вже «проведено» в анімації, 0–1.
  final double moving;
  final Color? movingColor;

  /// Лінія під пальцем, у координатах полотна.
  final List<Offset> finger;
  final Color? fingerColor;

  void _dashed(Canvas canvas, Offset a, Offset b, Paint paint) {
    final d = b - a;
    final n = (d.distance / 34).round();
    for (var i = 0; i < n; i++) {
      canvas.drawLine(a + d * (i / n), a + d * ((i + 0.5) / n), paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / strokeBox);
    const s = strokeBox;
    final line = Paint()
      ..color = grid
      ..strokeWidth = 4;
    _dashed(canvas, const Offset(0, s / 2), const Offset(s, s / 2), line);
    _dashed(canvas, const Offset(s / 2, 0), const Offset(s / 2, s), line);
    _dashed(canvas, Offset.zero, const Offset(s, s), line);
    _dashed(canvas, const Offset(s, 0), const Offset(0, s), line);

    if (ghost case final color?) {
      final paint = Paint()..color = color;
      for (final stroke in strokes.skip(done)) {
        canvas.drawPath(stroke.outline, paint);
      }
    }
    final paint = Paint()..color = ink;
    for (final stroke in strokes.take(done)) {
      canvas.drawPath(stroke.outline, paint);
    }
    if (moving > 0 && done < strokes.length) {
      final stroke = strokes[done];
      final path = Path()..addPolygon(stroke.median, false);
      final metric = path.computeMetrics().first;
      canvas.save();
      canvas.clipPath(stroke.outline);
      canvas.drawPath(
        metric.extractPath(0, metric.length * min(moving, 1)),
        Paint()
          ..color = movingColor ?? ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 190
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.restore();
    }
    if (finger.length > 1) {
      canvas.drawPath(
        Path()..addPolygon(finger, false),
        Paint()
          ..color = fingerColor ?? ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 36
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(HanziPainter oldDelegate) => true;
}

/// Клітинка-квадрат найбільшого розміру, що вміщається.
class HanziCell extends StatelessWidget {
  const HanziCell({super.key, required this.child, this.radius = 12});

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(radius),
          ),
          foregroundDecoration: BoxDecoration(
            border: Border.all(color: scheme.outline, width: 1.5),
            borderRadius: BorderRadius.circular(radius),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Анімація: як пишеться ієрогліф, риска за рискою. Дотик: спочатку.
class HanziAnimation extends StatefulWidget {
  const HanziAnimation({
    super.key,
    required this.strokes,
    this.only,
    this.loop = false,
    this.onDone,
  });

  final List<StrokeShape> strokes;

  /// Показати рух лише цієї риски; решта знака бліда.
  final int? only;
  final bool loop;
  final VoidCallback? onDone;

  @override
  State<HanziAnimation> createState() => HanziAnimationState();
}

class HanziAnimationState extends State<HanziAnimation>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this)
    ..addStatusListener(_onStatus);

  /// Коли починається й закінчується кожна риска, у секундах.
  final _times = <(double, double)>[];

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void didUpdateWidget(HanziAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.strokes != widget.strokes || oldWidget.only != widget.only) {
      _prepare();
    }
  }

  List<StrokeShape> get _moving =>
      widget.only == null ? widget.strokes : [widget.strokes[widget.only!]];

  void _prepare() {
    _times.clear();
    var t = 0.25;
    for (final s in _moving) {
      final d = 0.25 + polylineLength(s.median) / 1500;
      _times.add((t, t + d));
      t += d + 0.22;
    }
    _controller.duration = Duration(milliseconds: ((t + 0.3) * 1000).round());
    replay();
  }

  void replay() => _controller.forward(from: 0);

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    widget.onDone?.call();
    if (widget.loop) {
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (mounted) replay();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: replay,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final now =
              _controller.value * _controller.duration!.inMilliseconds / 1000;
          final done = _times.where((t) => t.$2 <= now).length;
          final moving = done < _times.length
              ? ((now - _times[done].$1) / (_times[done].$2 - _times[done].$1))
                    .clamp(0.0, 1.0)
              : 0.0;
          final ghost = scheme.onSurface.withValues(alpha: 0.12);
          final only = widget.only;
          final one = CustomPaint(
            size: Size.infinite,
            painter: HanziPainter(
              strokes: _moving,
              done: done,
              moving: moving,
              ink: only == null ? scheme.onSurface : scheme.primary,
              movingColor: scheme.primary,
              ghost: ghost,
              grid: scheme.outlineVariant,
            ),
          );
          if (only == null) return one;
          return Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: HanziPainter(
                  strokes: widget.strokes,
                  done: 0,
                  ink: scheme.onSurface,
                  ghost: ghost,
                  grid: scheme.outlineVariant,
                ),
              ),
              one,
            ],
          );
        },
      ),
    );
  }
}

/// Полотно для пальця. Перехоплює дотик одразу, щоб коротка крапка
/// не загубилася, а екран не прокручувався.
class WritingPad extends StatefulWidget {
  const WritingPad({
    super.key,
    required this.strokes,
    required this.done,
    required this.showGhost,
    required this.onStroke,
    this.hint = false,
    this.enabled = true,
  });

  final List<StrokeShape> strokes;
  final int done;

  /// Блідий зразок усього знака.
  final bool showGhost;

  /// Показати, як вести наступну риску.
  final bool hint;
  final bool enabled;

  /// Точки риски на полотні [strokeBox].
  final ValueChanged<List<Offset>> onStroke;

  @override
  State<WritingPad> createState() => _WritingPadState();
}

class _WritingPadState extends State<WritingPad>
    with SingleTickerProviderStateMixin {
  final _finger = <Offset>[];
  int? _pointer;
  late final _hint = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    _updateHint();
  }

  @override
  void didUpdateWidget(WritingPad oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateHint();
  }

  void _updateHint() {
    final on = widget.hint && widget.done < widget.strokes.length;
    if (on && !_hint.isAnimating) _hint.repeat();
    if (!on) {
      _hint
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _hint.dispose();
    super.dispose();
  }

  Offset _at(Offset local, double side) => local * (strokeBox / side);

  void _end(int pointer, {bool cancelled = false}) {
    if (pointer != _pointer) return;
    final line = List.of(_finger);
    setState(() {
      _pointer = null;
      _finger.clear();
    });
    // Випадковий дотик без руху рискою не вважаємо.
    if (cancelled || line.length < 2 || polylineLength(line) < 25) return;
    widget.onStroke(line);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final side = box.biggest.shortestSide;
        return RawGestureDetector(
          gestures: {
            EagerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                  EagerGestureRecognizer.new,
                  (_) {},
                ),
          },
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) {
              if (!widget.enabled || _pointer != null) return;
              setState(() {
                _pointer = e.pointer;
                _finger
                  ..clear()
                  ..add(_at(e.localPosition, side));
              });
            },
            onPointerMove: (e) {
              if (e.pointer != _pointer) return;
              setState(() => _finger.add(_at(e.localPosition, side)));
            },
            onPointerUp: (e) => _end(e.pointer),
            onPointerCancel: (e) => _end(e.pointer, cancelled: true),
            child: AnimatedBuilder(
              animation: _hint,
              builder: (context, _) => CustomPaint(
                size: Size.infinite,
                painter: HanziPainter(
                  strokes: widget.strokes,
                  done: widget.done,
                  ink: scheme.onSurface,
                  grid: scheme.outlineVariant,
                  ghost: widget.showGhost
                      ? scheme.onSurface.withValues(alpha: 0.14)
                      : null,
                  moving: _finger.isEmpty ? (_hint.value * 1.3).clamp(0, 1) : 0,
                  movingColor: scheme.primary.withValues(alpha: 0.55),
                  finger: _finger,
                  fingerColor: scheme.primary,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
