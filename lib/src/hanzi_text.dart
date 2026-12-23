import 'package:material_ui/material_ui.dart';

import 'pinyin.dart';
import 'progress.dart';

/// Як показувати китайський текст. Змінюється в Налаштуваннях.
class HanziStyle {
  const HanziStyle({this.pinyin = true, this.colours = true});

  /// Піньїнь над ієрогліфами.
  final bool pinyin;

  /// Колір за тоном.
  final bool colours;

  static HanziStyle of(Progress p) =>
      HanziStyle(pinyin: p.showPinyin, colours: p.toneColours);
}

final hanziStyle = ValueNotifier<HanziStyle>(const HanziStyle());

/// Китайські форми ієрогліфів: без цього телефон може показати японські.
const zhLocale = Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans');

/// Колір тону: 1 червоний, 2 зелений, 3 синій, 4 фіолетовий, легкий сірий.
Color toneColor(int tone, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return switch (tone) {
    1 => dark ? const Color(0xFFFF8A80) : const Color(0xFFC62828),
    2 => dark ? const Color(0xFF81C784) : const Color(0xFF2E7D32),
    3 => dark ? const Color(0xFF90CAF9) : const Color(0xFF1E5BB8),
    4 => dark ? const Color(0xFFCE93D8) : const Color(0xFF7B1FA2),
    _ => dark ? const Color(0xFFBDBDBD) : const Color(0xFF616161),
  };
}

/// Ієрогліфи з піньїнем над кожним і кольором тону.
class HanziText extends StatelessWidget {
  const HanziText(
    this.zh,
    this.pinyin, {
    super.key,
    this.size = 28,
    this.align = WrapAlignment.center,
    this.showPinyin,
    this.colours,
  });

  final String zh;
  final String pinyin;
  final double size;
  final WrapAlignment align;

  /// null: як у Налаштуваннях.
  final bool? showPinyin;

  /// null: як у Налаштуваннях. У тесті колір підказав би тон.
  final bool? colours;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<HanziStyle>(
    valueListenable: hanziStyle,
    builder: (context, style, _) {
      final theme = Theme.of(context);
      final base = theme.colorScheme.onSurface;
      final syl = syllables(pinyin);
      final withPinyin = showPinyin ?? style.pinyin;
      final cells = <(String, String?)>[];
      var k = 0;
      for (final r in zh.runes) {
        final ch = String.fromCharCode(r);
        if (isHanzi(ch)) {
          cells.add((ch, k < syl.length ? syl[k] : ''));
          k++;
        } else if (cells.isNotEmpty) {
          // Розділовий знак тримаємо біля попереднього ієрогліфа.
          final last = cells.removeLast();
          cells.add((last.$1 + ch, last.$2));
        } else {
          cells.add((ch, ''));
        }
      }
      return Semantics(
        label: zh,
        excludeSemantics: true,
        child: Wrap(
          alignment: align,
          crossAxisAlignment: WrapCrossAlignment.end,
          runSpacing: 4,
          children: [
            for (final (ch, s) in cells)
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: withPinyin ? size * 0.07 : 0,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (withPinyin)
                      Text(
                        s ?? '',
                        style: TextStyle(
                          fontSize: size < 24 ? 12 : size * 0.5,
                          height: 1.2,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    Text(
                      ch,
                      locale: zhLocale,
                      style: TextStyle(
                        fontSize: size,
                        height: 1.25,
                        color:
                            (colours ?? style.colours) &&
                                s != null &&
                                s.isNotEmpty
                            ? toneColor(toneOf(s), theme.brightness)
                            : base,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );
}
