import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'progress.dart';

/// Розділи знайомства з застосунком. Кожен показується раз, коли людина
/// вперше відкриває цей екран.
enum GuideSection { today, menu, lesson, settings }

/// Одна підказка: що підсвітити ([target] = null: нічого) і що сказати.
class GuideStep {
  const GuideStep(this.target, this.title, this.text);

  final GlobalKey? target;
  final String title;
  final String text;
}

enum _GuideEnd { finished, section, all }

/// Показує [section], якщо його ще не бачили. true = пройдено до кінця.
Future<bool> runGuide(
  BuildContext context,
  Progress progress,
  GuideSection section,
  List<GuideStep> steps,
) async {
  if (progress.guideDone.contains(section.name)) return false;
  await _screenArrived(context);
  if (!context.mounted) return false;
  final shown = [
    for (final s in steps)
      if (s.target == null || s.target!.currentContext != null) s,
  ];
  if (shown.isEmpty) return false;
  final end = await Navigator.of(context).push(_GuideRoute(shown));
  await progress.markGuideDone(
    end == _GuideEnd.all
        ? [for (final s in GuideSection.values) s.name]
        : [section.name],
  );
  return end == _GuideEnd.finished;
}

/// Чекає, поки екран перестане виїжджати збоку: доти кнопки ще не на місці.
Future<void> _screenArrived(BuildContext context) async {
  final animation = ModalRoute.of(context)?.animation;
  if (animation == null || !animation.isAnimating) return;
  final done = Completer<void>();
  void listen(AnimationStatus status) {
    if (!status.isAnimating && !done.isCompleted) done.complete();
  }

  animation.addStatusListener(listen);
  await done.future;
  animation.removeStatusListener(listen);
}

/// Хто вже вчився, того після оновлення спершу питаємо, чи потрібні підказки.
/// false = не потрібні.
Future<bool> askGuide(BuildContext context, Progress progress) async {
  if (progress.guideDone.contains('asked')) return true;
  if (progress.guideDone.length >= GuideSection.values.length) return true;
  if (progress.hasStudied) {
    final show = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Показати, що де?'),
        content: const Text(
          'У застосунку з\'явилися короткі підказки про кнопки й розділи. '
          'Їх завжди можна ввімкнути в меню «Як вчитися».',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Ні, я вже знаю'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Показати'),
          ),
        ],
      ),
    );
    if (show != true) {
      await progress.markGuideDone([
        'asked',
        for (final s in GuideSection.values) s.name,
      ]);
      return false;
    }
  }
  await progress.markGuideDone(['asked']);
  return true;
}

/// Затемнення поверх екрана. Кнопка «Назад» пропускає розділ.
class _GuideRoute extends PopupRoute<_GuideEnd> {
  _GuideRoute(this.steps);

  final List<GuideStep> steps;

  @override
  Color? get barrierColor => null;
  @override
  bool get barrierDismissible => false;
  @override
  String? get barrierLabel => 'Підказки';
  @override
  Duration get transitionDuration => const Duration(milliseconds: 200);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondary,
  ) => FadeTransition(
    opacity: animation,
    child: _GuideView(steps: steps),
  );
}

class _GuideView extends StatefulWidget {
  const _GuideView({required this.steps});

  final List<GuideStep> steps;

  @override
  State<_GuideView> createState() => _GuideViewState();
}

class _GuideViewState extends State<_GuideView> {
  int _index = 0;
  Rect? _hole;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _locate());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Поворот екрана: кнопка вже в іншому місці.
    MediaQuery.sizeOf(context);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  /// Прокручує список до потрібного рядка і знаходить його на екрані.
  Future<void> _locate() async {
    final c = widget.steps[_index].target?.currentContext;
    if (c != null && Scrollable.maybeOf(c) != null) {
      await Scrollable.ensureVisible(c, alignment: 0.3);
      await WidgetsBinding.instance.endOfFrame;
    }
    // Кнопка може ще рухатися (меню виїжджає, повільний телефон): йдемо за
    // нею, доки вона не простоїть на місці кілька кадрів.
    final index = _index;
    var still = 0;
    for (var i = 0; i < 90 && still < 5; i++) {
      if (!mounted || index != _index) return;
      final before = _hole;
      _measure();
      still = before == _hole ? still + 1 : 0;
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  void _measure() {
    if (!mounted) return;
    final c = widget.steps[_index].target?.currentContext;
    final box = c?.findRenderObject();
    final hole = box is RenderBox && box.hasSize
        ? (box.localToGlobal(Offset.zero) & box.size).inflate(6)
        : null;
    if (hole != _hole) setState(() => _hole = hole);
  }

  void _next() {
    if (_index + 1 >= widget.steps.length) {
      Navigator.pop(context, _GuideEnd.finished);
      return;
    }
    setState(() => _index++);
    _locate();
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.steps[_index];
    final media = MediaQuery.of(context);
    final screen = media.size;
    final hole = _hole;
    final above = (hole?.top ?? 0) - media.padding.top;
    final below = screen.height - (hole?.bottom ?? 0) - media.padding.bottom;
    // Картка там, де більше місця; коли підсвічено майже весь екран — внизу.
    final roomy = max(above, below) >= 230;
    final under = below >= above;
    return Stack(
      fit: StackFit.expand,
      children: [
        TweenAnimationBuilder<Rect?>(
          tween: RectTween(end: hole ?? Rect.zero),
          duration: const Duration(milliseconds: 250),
          builder: (context, r, _) => CustomPaint(
            painter: _Spotlight(
              hole == null ? null : r,
              Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          top: hole != null && roomy && under
              ? hole.bottom + 12
              : media.padding.top + 12,
          bottom: hole != null && roomy && !under
              ? screen.height - hole.top + 12
              : media.padding.bottom + 12,
          child: Align(
            alignment: hole == null
                ? Alignment.center
                : roomy && under
                ? Alignment.topCenter
                : Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: _card(context, step),
            ),
          ),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, GuideStep step) {
    final theme = Theme.of(context);
    final total = widget.steps.length;
    final last = _index + 1 == total;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 6,
      color: theme.colorScheme.surfaceContainerHigh,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(step.title, style: theme.textTheme.titleMedium),
                ),
                Text(
                  '${_index + 1} з $total',
                  style: theme.textTheme.labelMedium,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(step.text, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: _next,
                child: Text(last ? 'Зрозуміло' : 'Далі'),
              ),
            ),
            if (!last)
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, _GuideEnd.section),
                    child: const Text('Пропустити розділ'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, _GuideEnd.all),
                    child: const Text('Пропустити все'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Темне тло з вирізом навколо потрібної кнопки.
class _Spotlight extends CustomPainter {
  const _Spotlight(this.hole, this.ring);

  final Rect? hole;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = Colors.black.withValues(alpha: 0.72);
    final all = Path()..addRect(Offset.zero & size);
    final h = hole;
    if (h == null) {
      canvas.drawPath(all, dim);
      return;
    }
    final r = RRect.fromRectAndRadius(h, const Radius.circular(16));
    canvas.drawPath(
      Path.combine(PathOperation.difference, all, Path()..addRRect(r)),
      dim,
    );
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = ring,
    );
  }

  @override
  bool shouldRepaint(_Spotlight old) => old.hole != hole || old.ring != ring;
}
