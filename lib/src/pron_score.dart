/// Оцінка вимови: які склади почув розпізнавач і чи правильні тони.
///
/// Розпізнавач пише ієрогліфи й часто обирає не той з однаковим звучанням
/// (他 / 她), тому порівнюємо не знаки, а склади без тонів. Тони
/// перевіряє tone.dart за висотою голосу.
library;

import 'dart:math';

import 'char_pinyin.dart';
import 'pinyin.dart';

enum PronVerdict { good, close, bad }

/// Перевірка тону одного складу.
class ToneCheck {
  const ToneCheck(this.expected, this.heard, this.wrong);

  /// Який тон має звучати (з урахуванням сусідів).
  final int expected;

  /// На який тон найбільше схоже.
  final int heard;

  /// Впевнено не той тон. Якщо модель вагається, помилкою не вважаємо.
  final bool wrong;
}

class PronResult {
  const PronResult({
    required this.heard,
    required this.score,
    this.tones = const [],
    this.contour,
  });

  /// Що почув розпізнавач (порожньо, якщо нічого).
  final String heard;

  /// 0–100.
  final int score;

  /// Тони складів; порожньо, якщо тони не перевірялись.
  final List<ToneCheck> tones;

  /// Крива висоти мого голосу для графіка.
  final List<double>? contour;

  bool get toneWrong => tones.any((t) => t.wrong);

  PronVerdict get verdict => score >= 85
      ? PronVerdict.good
      : score >= 60
      ? PronVerdict.close
      : PronVerdict.bad;

  /// Додає перевірку тонів. Хибний тон: не вище за «майже».
  PronResult withTones(List<ToneCheck> tones, List<double>? contour) {
    final wrong = tones.any((t) => t.wrong);
    return PronResult(
      heard: heard,
      score: wrong && score > 75 ? 75 : score,
      tones: tones,
      contour: contour,
    );
  }
}

final Map<String, Set<String>> _readings = () {
  final m = <String, Set<String>>{};
  charsBySyllable.forEach((s, chars) {
    for (final r in chars.runes) {
      m.putIfAbsent(String.fromCharCode(r), () => {}).add(s);
    }
  });
  return m;
}();

/// Скільки складів у китайському тексті.
int syllableCount(String zh) => hanziOf(zh).length;

const _initials = [
  'zh', 'ch', 'sh', 'b', 'p', 'm', 'f', 'd', 't', 'n', 'l', 'g', 'k', //
  'h', 'j', 'q', 'x', 'r', 'z', 'c', 's', 'y', 'w',
];

(String, String) splitSyllable(String s) {
  for (final i in _initials) {
    if (s.startsWith(i)) return (i, s.substring(i.length));
  }
  return ('', s);
}

/// Пари, які легко сплутати, але які близькі за звучанням.
const _near = {
  'zh|z', 'ch|c', 'sh|s', 'j|zh', 'ch|q', 'sh|x', 'b|p', 'd|t', 'g|k', //
  'c|z', 'l|n', 'l|r', 'an|ang', 'en|eng', 'in|ing', 'o|uo', 'u|ü',
};

bool _isNear(String a, String b) =>
    _near.contains('$a|$b') || _near.contains('$b|$a');

/// Схожість складів без тонів, 0–1.
double syllableSimilarity(String a, String b) {
  if (a == b) return 1;
  final (ai, af) = splitSyllable(a);
  final (bi, bf) = splitSyllable(b);
  double part(String x, String y) => x == y
      ? 1
      : _isNear(x, y)
      ? 0.4
      : 0;
  final i = part(ai, bi);
  final f = part(af, bf);
  if (i + f < 1) return 0;
  return i * 0.5 + f * 0.5;
}

/// Наскільки почуті ієрогліфи [heard] схожі на склади [pinyin].
/// Порядок складів важливий; зайві склади трохи знижують оцінку.
PronResult scorePronunciation(String pinyin, String heard) {
  final t = syllables(pinyin).map(plainSyllable).toList();
  final h = [for (final c in hanziOf(heard)) _readings[c] ?? const <String>{}];
  final text = hanziOf(heard).join();
  if (t.isEmpty || h.isEmpty) return PronResult(heard: text, score: 0);
  double sim(int i, int j) =>
      h[j].fold(0, (m, r) => max(m, syllableSimilarity(t[i], r)));
  // Вирівнювання: найкраща сума схожостей зі збереженням порядку.
  final d = List.generate(
    t.length + 1,
    (_) => List<double>.filled(h.length + 1, 0),
  );
  for (var i = 1; i <= t.length; i++) {
    for (var j = 1; j <= h.length; j++) {
      d[i][j] = max(
        d[i - 1][j - 1] + sim(i - 1, j - 1),
        max(d[i - 1][j], d[i][j - 1]),
      );
    }
  }
  final sum = d[t.length][h.length];
  final extra = max(0, h.length - t.length);
  // Один зайвий склад розпізнавач часто вигадує сам: його прощаємо.
  final penalty = max(0, extra - 1) * 0.15 / t.length;
  var score = ((sum / t.length - penalty) * 100).round().clamp(0, 100);
  // Хоч один склад не той: не вище за «майже».
  if (sum < t.length - 0.01 && score > 84) score = 84;
  return PronResult(heard: text, score: score);
}

/// Рішення про один склад. [p] — імовірність кожного тону (індекс 0 = тон 1).
/// Помилка лише тоді, коли потрібний тон майже неможливий: краще
/// промовчати, ніж даремно виправити. [limit] — поріг моделі (ToneNet.limit).
ToneCheck judgeTone(int expected, List<double> p, {required double limit}) {
  var best = 0;
  for (var i = 1; i < p.length; i++) {
    if (p[i] > p[best]) best = i;
  }
  final mine = expected <= p.length ? p[expected - 1] : 1.0;
  return ToneCheck(expected, best + 1, best + 1 != expected && mine < limit);
}
