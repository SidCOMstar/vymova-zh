import 'package:material_ui/material_ui.dart';

import 'level_test.dart' show passScore;
import 'menu_screens.dart' show currentLevel;
import 'progress.dart';
import 'words.dart';

/// Кольорова тема і значок, які відкриваються з кожним рівнем.
class LevelTheme {
  const LevelTheme({
    required this.levelId,
    required this.name,
    required this.seed,
    required this.light,
    required this.icon,
    required this.badge,
  });

  /// Рівень, на якому тема відкривається.
  final String levelId;
  final String name;

  /// Основний колір (кнопки, смужки прогресу).
  final Color seed;

  /// Світлий колір верхньої панелі й нагород.
  final Color light;

  /// Значок рівня в заголовку і меню.
  final IconData icon;

  /// Назва значка.
  final String badge;
}

/// Кольори рівнів, що є в цьому виданні.
List<LevelTheme> get levelThemes => [
  for (final t in _allLevelThemes)
    if (levels.any((l) => l.id == t.levelId)) t,
];

const _allLevelThemes = <LevelTheme>[
  LevelTheme(
    levelId: '1',
    name: 'Червона',
    seed: Color(0xFFB3261E),
    light: Color(0xFFF6CFC8),
    icon: Icons.spa_outlined,
    badge: 'Паросток',
  ),
  LevelTheme(
    levelId: '2',
    name: 'Зелена',
    seed: Color(0xFF2E7D32),
    light: Color(0xFFB2DFB4),
    icon: Icons.eco,
    badge: 'Листок',
  ),
  LevelTheme(
    levelId: '3',
    name: 'Помаранчева',
    seed: Color(0xFFE0700A),
    light: Color(0xFFFFD49A),
    icon: Icons.park,
    badge: 'Дерево',
  ),
  LevelTheme(
    levelId: '4',
    name: 'Фіолетова',
    seed: Color(0xFF7B3FB0),
    light: Color(0xFFDCC4F0),
    icon: Icons.terrain,
    badge: 'Гора',
  ),
  LevelTheme(
    levelId: '5',
    name: 'Нічна синя',
    seed: Color(0xFF1F4E8C),
    light: Color(0xFFF2C94C),
    icon: Icons.rocket_launch,
    badge: 'Ракета',
  ),
  LevelTheme(
    levelId: '6',
    name: 'Бірюзова',
    seed: Color(0xFF00696E),
    light: Color(0xFFB4E4E2),
    icon: Icons.workspace_premium,
    badge: 'Медаль',
  ),
];

LevelTheme themeById(String id) => levelThemes.firstWhere(
  (t) => t.levelId == id,
  orElse: () => levelThemes.first,
);

/// Колір теми, що зараз увімкнена. Застосунок перемальовується, коли він змінюється.
final themeNotifier = ValueNotifier<LevelTheme>(levelThemes.first);

/// Світлий колір поточної теми (верхня панель, смужка нагород).
Color brandLight(BuildContext context) =>
    Theme.of(context).extension<BrandColors>()?.light ??
    levelThemes.first.light;

/// Значок поточної теми.
IconData brandIcon(BuildContext context) =>
    Theme.of(context).extension<BrandColors>()?.icon ?? levelThemes.first.icon;

class BrandColors extends ThemeExtension<BrandColors> {
  const BrandColors({required this.light, required this.icon});

  final Color light;
  final IconData icon;

  @override
  BrandColors copyWith({Color? light, IconData? icon}) =>
      BrandColors(light: light ?? this.light, icon: icon ?? this.icon);

  @override
  BrandColors lerp(BrandColors? other, double t) => other == null
      ? this
      : BrandColors(
          light: Color.lerp(light, other.light, t)!,
          icon: t < 0.5 ? icon : other.icon,
        );
}

ThemeData buildTheme(LevelTheme t, [Brightness brightness = Brightness.light]) {
  final scheme = ColorScheme.fromSeed(
    seedColor: t.seed,
    brightness: brightness,
  );
  // На темному тлі світла панель різала б очі: беремо приглушений колір рівня.
  final light = brightness == Brightness.dark
      ? Color.alphaBlend(t.seed.withValues(alpha: 0.45), scheme.surface)
      : t.light;
  return ThemeData(
    colorScheme: scheme,
    extensions: [BrandColors(light: light, icon: t.icon)],
  );
}

/// Світлий, темний чи як у телефоні.
final lookNotifier = ValueNotifier<ThemeMode>(ThemeMode.system);

/// Вигляд, обраний у Налаштуваннях.
ThemeMode activeLook(Progress p) => ThemeMode.values.firstWhere(
  (m) => m.name == p.look,
  orElse: () => ThemeMode.system,
);

bool _dark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

/// Колір «правильно», читабельний на світлому й темному тлі.
Color goodColor(BuildContext context) =>
    _dark(context) ? Colors.green.shade300 : Colors.green.shade800;

/// Колір «майже».
Color almostColor(BuildContext context) =>
    _dark(context) ? Colors.orange.shade300 : Colors.orange.shade900;

/// Тема для рівня розблокована: рівень досягнуто (поточний рівень
/// не нижчий) або тест вимови цього рівня чи попереднього здано.
Set<String> reachedThemes(Progress p) {
  final ids = levels.map((l) => l.id).toList();
  final current = ids.indexOf(currentLevel(p).id);
  final reached = <String>{};
  for (var i = 0; i < ids.length; i++) {
    final passedBefore =
        i > 0 && (p.levelTestBest(ids[i - 1]) ?? 0) >= passScore;
    if (i <= current || passedBefore) reached.add(ids[i]);
  }
  return reached;
}

/// Тема, яку зараз показувати: обрана або найвища відкрита.
LevelTheme activeTheme(Progress p) {
  final unlocked = p.unlockedThemes;
  final chosen = p.chosenTheme;
  if (chosen != null && unlocked.contains(chosen)) return themeById(chosen);
  return levelThemes.lastWhere(
    (t) => unlocked.contains(t.levelId),
    orElse: () => levelThemes.first,
  );
}

/// Відкриває нові теми і оновлює колір застосунку.
/// Повертає щойно відкриту тему (найвищу), якщо така є.
Future<LevelTheme?> refreshThemes(Progress p) async {
  final before = p.unlockedThemes;
  final fresh = reachedThemes(p).difference(before);
  if (fresh.isNotEmpty) await p.unlockThemes(fresh);
  themeNotifier.value = activeTheme(p);
  if (fresh.isEmpty) return null;
  return levelThemes.lastWhere((t) => fresh.contains(t.levelId));
}
