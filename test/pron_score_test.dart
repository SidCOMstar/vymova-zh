import 'package:flutter_test/flutter_test.dart';
import 'package:vymova_zh/src/pron_score.dart';
import 'package:vymova_zh/src/words.dart';

void main() {
  int score(String pinyin, String heard) =>
      scorePronunciation(pinyin, heard).score;

  test('the word itself and homophones score 100', () {
    expect(score('nǐ hǎo', '你好'), 100);
    expect(score('tā', '她'), 100);
    expect(score('hē chá', '喝查'), 100);
  });

  test('every word and sentence scores 100 against itself', () {
    for (final g in groups) {
      for (final w in g.words) {
        expect(score(w.pinyin, w.zh), 100, reason: w.zh);
        expect(score(w.sentencePinyin, w.sentence), 100, reason: w.sentence);
      }
    }
  });

  test('close sounds are almost right, other words are wrong', () {
    expect(score('sì', '是'), inInclusiveRange(60, 84)); // s / sh
    expect(score('nǐ hǎo', '再见'), lessThan(60));
    expect(score('nǐ hǎo', ''), 0);
    expect(score('nǐ hǎo', '你'), lessThan(60));
  });

  test('order matters', () {
    expect(score('wǒ ài mā ma', '妈妈爱我'), lessThan(85));
  });

  test('one stray syllable is forgiven, many are not', () {
    expect(score('lǎo shī', '不老师'), 100);
    expect(score('lǎo shī', '他说这个不是老师'), lessThan(85));
  });

  test('tone is wrong only when the model is sure', () {
    expect(judgeTone(1, [.02, .01, .02, .95], limit: .03).wrong, isTrue);
    expect(judgeTone(1, [.3, .1, .1, .5], limit: .03).wrong, isFalse);
    expect(judgeTone(4, [.02, .01, .02, .95], limit: .03).wrong, isFalse);
    final r = const PronResult(
      heard: '是',
      score: 100,
    ).withTones(const [ToneCheck(4, 1, true)], null);
    expect(r.verdict, PronVerdict.close);
  });
}
