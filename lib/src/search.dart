import 'pinyin.dart';
import 'words.dart';

/// Українська розкладка ЙЦУКЕН на тих самих клавішах, що й QWERTY.
const _enKeys = "qwertyuiop[]asdfghjkl;'zxcvbnm,.";
const _ukKeys = 'йцукенгшщзхїфівапролджєячсмитьбю';

String _swap(String q, String from, String to) {
  final b = StringBuffer();
  for (final ch in q.split('')) {
    final i = from.indexOf(ch);
    b.write(i < 0 ? ch : to[i]);
  }
  return b.toString();
}

/// Варіанти запиту: як набрано, а також якщо забув перемкнути розкладку
/// («вщп» → «dog», «rsn» → «кіт»).
List<String> searchVariants(String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  return {q, _swap(q, _ukKeys, _enKeys), _swap(q, _enKeys, _ukKeys)}.toList();
}

/// «nǐ hǎo», «nihao», «ni hao» → «nihao»: шукаємо без тонів і пробілів.
/// ü можна набрати як v.
String _plain(String s) =>
    syllables(s.toLowerCase())
        .map(plainSyllable)
        .join()
        .replaceAll('ü', 'v')
        .replaceAll("'", '');

/// Наскільки точно слово відповідає запиту: 0 — саме воно, 1 — починається
/// з запиту, 2 — запит усередині, 3 — лише в реченні, null — не підходить.
int? matchRank(Word w, String query) {
  if (!wordMatches(w, query)) return null;
  final plain = _plain(w.pinyin);
  final uk = w.uk.toLowerCase();
  final meanings = uk
      .replaceAll(RegExp(r'\([^)]*\)'), '')
      .split(RegExp('[,;:]'))
      .map((m) => m.trim());
  var best = 3;
  for (final v in searchVariants(query)) {
    final p = _plain(v);
    final latin = RegExp('^[a-zü]').hasMatch(plainSyllable(v));
    final rank = w.zh == v || (latin && plain == p) || meanings.contains(v)
        ? 0
        : w.zh.startsWith(v) ||
              (latin && plain.startsWith(p)) ||
              meanings.any((m) => m.startsWith(v))
        ? 1
        : w.zh.contains(v) || uk.contains(v) || (latin && plain.contains(p))
        ? 2
        : 3;
    if (rank < best) best = rank;
  }
  return best;
}

/// Чи підходить слово під запит: ієрогліфами, піньїнем (тони необов'язкові),
/// українською, з будь-якою розкладкою. Шукає і в реченні з цим словом.
bool wordMatches(Word w, String query) {
  final variants = searchVariants(query);
  if (variants.isEmpty) return true;
  final fields = [
    w.zh,
    w.uk.toLowerCase(),
    w.sentence,
    w.sentenceUk.toLowerCase(),
  ];
  final plain = _plain(w.pinyin);
  return variants.any(
    (v) =>
        fields.any((f) => f.contains(v)) ||
        (RegExp('^[a-zü]').hasMatch(plainSyllable(v)) &&
            plain.contains(_plain(v))),
  );
}
