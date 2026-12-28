import 'package:material_ui/material_ui.dart';

/// Картки поверх силуету трохи прозорі, щоб його було видно.
Color cardColor(ColorScheme scheme) => scheme.surface.withValues(alpha: 0.75);

/// Силует визначного місця країни позаду [child]. На кожному рівні своє.
/// Малюнок білий і напівпрозорий, колір бере з теми рівня.
class LandmarkBackground extends StatelessWidget {
  const LandmarkBackground({
    super.key,
    required this.levelId,
    this.bottom = 0,
    required this.child,
  });

  final String levelId;

  /// Відступ силуету від низу.
  final double bottom;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          bottom: bottom,
          child: ExcludeSemantics(
            // Низ малюнка плавно зникає під кнопками.
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black, Colors.black, Colors.transparent],
                stops: [0, 0.94, 1],
              ).createShader(r),
              child: Image.asset(
                'assets/landmarks/$levelId.webp',
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                color: theme.colorScheme.primary.withValues(
                  alpha: dark ? 0.38 : 0.30,
                ),
                colorBlendMode: BlendMode.srcIn,
                errorBuilder: (_, _, _) => const SizedBox(),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
