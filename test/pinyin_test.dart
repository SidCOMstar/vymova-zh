import 'package:flutter_test/flutter_test.dart';
import 'package:vymova_zh/src/pinyin.dart';
import 'package:vymova_zh/src/search.dart';
import 'package:vymova_zh/src/words.dart';

void main() {
  test('tones and plain syllables', () {
    expect(toneOf('nǐ'), 3);
    expect(toneOf('ma'), 5);
    expect(plainSyllable('nǚ'), 'nü');
    expect(withTone('hao', 3), 'hǎo');
    expect(withTone('gui', 4), 'guì');
    expect(withTone('liu', 4), 'liù');
    expect(withTone('gou', 3), 'gǒu');
    expect(joinedPinyin('nǐ hǎo'), 'nǐhǎo');
    expect(joinedPinyin('nǚ ér'), "nǚ'ér");
  });

  test('tone changes', () {
    expect(spokenTones('你好', 'nǐ hǎo'), [2, 3]);
    expect(spokenTones('不是', 'bù shì'), [2, 4]);
    expect(spokenTones('不喝', 'bù hē'), [4, 1]);
    expect(spokenTones('一个', 'yī gè'), [2, 4]);
    expect(spokenTones('一天', 'yī tiān'), [4, 1]);
    expect(spokenTones('一二', 'yī èr'), [1, 4]);
    expect(spokenTones('老师', 'lǎo shī'), [3, 1]);
  });

  test('erhua is not a separate syllable for checking', () {
    expect(withoutErhua('你去哪儿？', 'nǐ qù nǎ r'), ('你去哪', 'nǐ qù nǎ'));
    expect(withoutErhua('女儿', 'nǚ ér'), ('女儿', 'nǚ ér'));
  });

  test('search by hanzi, pinyin without tones, ukrainian, wrong layout', () {
    final w = [for (final g in groups) ...g.words]
        .firstWhere((w) => w.id == 'nihao');
    for (final q in ['你好', 'nihao', 'ni hao', 'nǐ hǎo', 'привіт', 'ghbdsn']) {
      expect(wordMatches(w, q), isTrue, reason: q);
    }
    expect(wordMatches(w, 'xyzq'), isFalse);
    expect(wordMatches(w, ' '), isTrue);
  });

  test('the closest match comes first', () {
    const door = Word('a', '门', 'mén', 'двері', '开门。', 'kāi mén', 'Відчини.');
    const ticket = Word('b', '门票', 'mén piào', 'вхідний квиток', '', '', '');
    expect(matchRank(door, 'двері'), 0);
    expect(matchRank(door, 'men'), 0);
    expect(matchRank(ticket, '门'), 1);
    expect(matchRank(ticket, 'квиток'), 2);
    expect(matchRank(door, 'відчини'), 3);
    expect(matchRank(ticket, 'двері'), isNull);
  });
}
