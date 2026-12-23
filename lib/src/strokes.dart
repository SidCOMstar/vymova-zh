import 'dart:math';
import 'dart:ui';

import 'package:flutter/services.dart' show rootBundle;

/// Одна риска: контур для малювання і серединна лінія (як її вести).
/// Координати на полотні [strokeBox]×[strokeBox], вісь y донизу.
class StrokeShape {
  StrokeShape(this.outline, this.median);

  final Path outline;
  final List<Offset> median;
}

/// Сторона квадрата, у якому описано ієрогліфи.
const strokeBox = 1024.0;

/// Риски ієрогліфів з assets/strokes/strokes.txt (див. tools/gen_strokes.py).
class StrokeBook {
  StrokeBook(String text) {
    for (final line in text.split('\n')) {
      if (line.isEmpty || line.startsWith('#')) continue;
      final tab = line.indexOf('\t');
      _lines[line.substring(0, tab)] = line;
    }
  }

  static StrokeBook? _loaded;

  static Future<StrokeBook> load() async => _loaded ??= StrokeBook(
    await rootBundle.loadString('assets/strokes/strokes.txt', cache: false),
  );

  /// Рядки розбираємо лише тоді, коли знак справді показують.
  final _lines = <String, String>{};
  final _parsed = <String, List<StrokeShape>>{};

  Iterable<String> get characters => _lines.keys;
  bool has(String char) => _lines.containsKey(char);

  List<StrokeShape> of(String char) => _parsed[char] ??= _parse(char);

  List<StrokeShape> _parse(String char) {
    final line = _lines[char];
    if (line == null) return const [];
    final cells = line.split('\t');
    final outlines = cells[1].split('|');
    final medians = cells[2].split('|');
    return [
      for (final (i, o) in outlines.indexed)
        StrokeShape(_path(o), [
          for (final p in medians[i].trim().split(' '))
            _point(p.split(',').map(double.parse).toList(), 0),
        ]),
    ];
  }

  /// У шрифті вісь y догори, а базова лінія на 124 вище від низу.
  static Offset _point(List<double> n, int i) => Offset(n[i], 900 - n[i + 1]);

  static Path _path(String svg) {
    final path = Path();
    final parts = svg.split(' ');
    var i = 0;
    List<double> take(int n) => [
      for (var k = 0; k < n; k++) double.parse(parts[i++]),
    ];
    while (i < parts.length) {
      switch (parts[i++]) {
        case 'M':
          final p = _point(take(2), 0);
          path.moveTo(p.dx, p.dy);
        case 'L':
          final p = _point(take(2), 0);
          path.lineTo(p.dx, p.dy);
        case 'Q':
          final n = take(4);
          final (a, b) = (_point(n, 0), _point(n, 2));
          path.quadraticBezierTo(a.dx, a.dy, b.dx, b.dy);
        case 'C':
          final n = take(6);
          final (a, b, c) = (_point(n, 0), _point(n, 2), _point(n, 4));
          path.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
        case 'Z':
          path.close();
      }
    }
    return path;
  }
}

/// Що вийшло з риски учня.
enum StrokeVerdict {
  good,

  /// Та сама лінія, але від кінця до початку.
  backwards,

  /// Схоже на іншу риску, яку пишуть пізніше.
  wrongOrder,
  miss,
}

double polylineLength(List<Offset> p) {
  var sum = 0.0;
  for (var i = 1; i < p.length; i++) {
    sum += (p[i] - p[i - 1]).distance;
  }
  return sum;
}

/// [n] точок на однаковій відстані вздовж лінії.
List<Offset> resample(List<Offset> p, [int n = 24]) {
  final total = polylineLength(p);
  if (p.length < 2 || total == 0) return List.filled(n, p.first);
  final out = <Offset>[p.first];
  final step = total / (n - 1);
  var walked = 0.0;
  var next = step;
  for (var i = 1; i < p.length && out.length < n - 1; i++) {
    final d = (p[i] - p[i - 1]).distance;
    while (d > 0 && walked + d >= next && out.length < n - 1) {
      out.add(Offset.lerp(p[i - 1], p[i], (next - walked) / d)!);
      next += step;
    }
    walked += d;
  }
  while (out.length < n) {
    out.add(p.last);
  }
  return out;
}

/// Наскільки риска [mine] не схожа на [target]; null: зовсім не вона.
/// Враховує місце, напрям, довжину й вигин.
double? _mismatch(List<Offset> mine, List<Offset> target, double slack) {
  final a = resample(mine);
  final b = resample(target);
  final length = polylineLength(target);

  // Місце: у середньому і на кінцях. Короткій рисці місця менше.
  final room = (110 + length * 0.18).clamp(130, 230) * slack;
  var mean = 0.0;
  for (var i = 0; i < a.length; i++) {
    mean += (a[i] - b[i]).distance;
  }
  mean /= a.length;
  if (mean > room) return null;
  if ((a.first - b.first).distance > room * 1.45) return null;
  if ((a.last - b.last).distance > room * 1.45) return null;

  // Довжина.
  final ratio = (polylineLength(mine) + 60) / (length + 60);
  if (ratio < 0.45 / slack || ratio > 1.9 * slack) return null;

  // Напрям і вигин: куди дивиться кожен шматок лінії.
  var turn = 0.0;
  const k = 4;
  for (var i = 0; i + k < a.length; i++) {
    final u = a[i + k] - a[i];
    final v = b[i + k] - b[i];
    final d = u.distance * v.distance;
    turn += d == 0 ? 0 : (u.dx * v.dx + u.dy * v.dy) / d;
  }
  turn /= a.length - k;
  // Коротку риску пальцем рівно не проведеш.
  final straight = length < 180 ? 0.35 : 0.6;
  if (turn < straight / slack) return null;
  return mean / room + (1 - turn);
}

/// Перевіряє риску [mine] (на полотні [strokeBox]) як риску номер [index].
/// [slack] більший за 1 робить перевірку м'якшою.
StrokeVerdict checkStroke(
  List<Offset> mine,
  List<StrokeShape> strokes,
  int index, {
  double slack = 1,
}) {
  final own = _mismatch(mine, strokes[index].median, slack);
  double? later;
  for (var i = index + 1; i < strokes.length; i++) {
    final m = _mismatch(mine, strokes[i].median, min(slack, 1));
    if (m != null && (later == null || m < later)) later = m;
  }
  // Сусідні схожі риски: зараховуємо, лише якщо чужа не явно ближча.
  if (own != null && (later == null || own <= later + 0.25)) {
    return StrokeVerdict.good;
  }
  if (later != null) return StrokeVerdict.wrongOrder;
  if (_mismatch(mine.reversed.toList(), strokes[index].median, slack) != null) {
    return StrokeVerdict.backwards;
  }
  return StrokeVerdict.miss;
}
