import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vymova_zh/src/articles.dart';
import 'package:vymova_zh/src/extra_words.dart';
import 'package:vymova_zh/src/grammar.dart';
import 'package:vymova_zh/src/letters.dart';
import 'package:vymova_zh/src/menu_screens.dart';
import 'package:vymova_zh/src/military.dart';
import 'package:vymova_zh/src/native_talks.dart';
import 'package:vymova_zh/src/phrases.dart';
import 'package:vymova_zh/src/pictures.dart';
import 'package:vymova_zh/src/pinyin.dart';
import 'package:vymova_zh/src/words.dart';

void main() {
  final lessons = [...rules, ...articles, ...militaryRules];
  final talks = [...allTalks, ...militaryTalks];
  final words = [for (final g in allGroups) ...g.words];
  final course = [for (final g in groups) ...g.words];
  final extra = [for (final g in extraGroups) ...g.words];

  test('ids are unique and safe for file names', () {
    final ids = [
      // Частина слів військового курсу спільна з додатковими.
      for (final w in words) 'w_${w.id}',
      for (final w in extra)
        if (!words.any((o) => o.id == w.id)) 'w_${w.id}',
      for (final t in talks)
        for (final s in t.lines) 'p_${s.id}',
      for (final r in lessons) 'r_${r.id}',
      for (final g in allGroups) 'group_${g.id}',
    ];
    expect(ids.toSet().length, ids.length);
    for (final id in ids) {
      expect(id, matches(RegExp(r'^[a-z0-9_]+$')));
    }
  });

  test('every hanzi has exactly one syllable of pinyin', () {
    final texts = [
      for (final w in words) ...[
        (w.zh, w.pinyin),
        (w.sentence, w.sentencePinyin),
      ],
      for (final w in extra) (w.zh, w.pinyin),
      for (final t in talks)
        for (final s in t.lines) (s.zh, s.pinyin),
      for (final r in lessons)
        for (final e in r.allExamples) (e.zh, e.pinyin),
    ];
    for (final (zh, py) in texts) {
      expect(syllables(py).length, hanziOf(zh).length, reason: '$zh / $py');
      expect(py, matches(RegExp(r'^[a-zāáǎàēéěèīíǐìōóǒòūúǔùüǖǘǚǜ ]+$')));
    }
  });

  test('extra words do not repeat the lessons', () {
    final zh = [for (final w in extra) w.zh];
    expect(zh.toSet().length, zh.length);
    expect(zh.toSet().intersection({for (final w in course) w.zh}), isEmpty);
    expect(extra.where((w) => w.uk.length < 2), isEmpty);
  });

  test('military words shared with the dictionary are the same words', () {
    final byId = {for (final w in extra) w.id: w};
    for (final g in militaryGroups) {
      expect(g.level, 'mil');
      for (final w in g.words.where((w) => w.id.startsWith('x_'))) {
        expect(byId[w.id]?.zh, w.zh);
        expect(byId[w.id]?.pinyin, w.pinyin);
      }
    }
    expect(groups.any((g) => g.level == 'mil'), isFalse);
  });

  test('sentences contain their word', () {
    for (final w in words) {
      expect(w.sentence, contains(w.zh), reason: w.id);
    }
  });

  test('groups have a level, a reward and a picture', () {
    for (final g in groups) {
      expect(levels.map((l) => l.id), contains(g.level));
      expect(rewards.containsKey(g.id), isTrue, reason: g.id);
      expect(
        pictureIds(g.id).any((i) => File('assets/images/$i.webp').existsSync()),
        isTrue,
        reason: g.id,
      );
    }
  });

  test('talks and rules point to real groups; dialogues have both sides', () {
    final ids = groups.map((g) => g.id).toSet();
    for (final t in allTalks) {
      expect(ids, containsAll(t.groups), reason: t.id);
    }
    final military = militaryGroups.map((g) => g.id).toSet();
    for (final t in militaryTalks) {
      expect(military, containsAll(t.groups), reason: t.id);
      expect(t.lines.map((s) => s.partner).toSet(), hasLength(2));
    }
    for (final r in militaryRules) {
      expect(military, contains(r.group), reason: r.id);
    }
    for (final d in [...dialogues, ...nativeTalks]) {
      expect(d.lines.any((s) => s.partner), isTrue);
      expect(d.lines.any((s) => !s.partner), isTrue);
    }
    for (final g in ids) {
      expect(rulesOfGroup(g), isNotEmpty, reason: g);
    }
  });

  test('links to articles work', () {
    final ids = articles.map((a) => a.id).toSet();
    for (final r in rules.where((r) => r.article != null)) {
      expect(ids, contains(r.article), reason: r.id);
    }
  });

  test('time may stand before or after the subject', () {
    const e = Arrange('', ['我', '今天', '不', '去'], '');
    expect(e.accepts(['今天', '我', '不', '去']), isTrue);
    expect(e.accepts(['我', '不', '今天', '去']), isFalse);
  });

  test('exercises have a sane answer', () {
    for (final r in lessons) {
      expect(r.exercises.length, greaterThanOrEqualTo(2), reason: r.id);
      for (final e in r.exercises) {
        switch (e) {
          case Arrange():
            expect(e.words.length, greaterThan(1), reason: e.uk);
          case Gap():
            expect('＿'.allMatches(e.sentence).length, 1, reason: e.uk);
            expect(e.options.toSet().length, e.options.length);
          case FindError():
            expect(e.wrong, lessThan(e.words.length), reason: e.uk);
            expect(
              e.words.join(),
              isNot(e.right.replaceAll(RegExp('[。？！]'), '')),
            );
        }
      }
    }
  });

  test('everything has audio', () {
    final files = [
      for (final w in words) ...[
        'assets/audio/w_${w.id}.ogg',
        'assets/audio/s_${w.id}.ogg',
      ],
      for (final w in extra) 'assets/audio/w_${w.id}.ogg',
      for (final t in talks)
        for (final s in t.lines) s.asset,
      for (final r in lessons)
        for (var i = 0; i < r.allExamples.length; i++) r.asset(i),
      for (final l in letters)
        for (final s in l.sounds)
          for (final w in s.words) w.asset,
    ];
    expect(files.where((f) => !File(f).existsSync()).toList(), isEmpty);
  });
}
