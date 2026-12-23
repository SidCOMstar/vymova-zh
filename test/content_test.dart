import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vymova_zh/src/grammar.dart';
import 'package:vymova_zh/src/letters.dart';
import 'package:vymova_zh/src/menu_screens.dart';
import 'package:vymova_zh/src/phrases.dart';
import 'package:vymova_zh/src/pictures.dart';
import 'package:vymova_zh/src/pinyin.dart';
import 'package:vymova_zh/src/words.dart';

void main() {
  final words = [for (final g in groups) ...g.words];

  test('ids are unique and safe for file names', () {
    final ids = [
      for (final w in words) 'w_${w.id}',
      for (final t in allTalks)
        for (final s in t.lines) 'p_${s.id}',
      for (final r in rules) 'r_${r.id}',
      for (final g in groups) 'group_${g.id}',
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
      for (final t in allTalks)
        for (final s in t.lines) (s.zh, s.pinyin),
      for (final r in rules)
        for (final e in r.examples) (e.zh, e.pinyin),
    ];
    for (final (zh, py) in texts) {
      expect(syllables(py).length, hanziOf(zh).length, reason: '$zh / $py');
      expect(py, matches(RegExp(r'^[a-zāáǎàēéěèīíǐìōóǒòūúǔùüǖǘǚǜ ]+$')));
    }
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
    for (final d in dialogues) {
      expect(d.lines.any((s) => s.partner), isTrue);
      expect(d.lines.any((s) => !s.partner), isTrue);
    }
    for (final g in ids) {
      expect(rulesOfGroup(g), isNotEmpty, reason: g);
    }
  });

  test('exercises have a sane answer', () {
    for (final r in rules) {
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
      for (final n in ['low', 'high']) 'assets/audio/notes_$n.ogg',
      for (final w in words) ...[
        'assets/audio/w_${w.id}.ogg',
        'assets/audio/s_${w.id}.ogg',
      ],
      for (final t in allTalks)
        for (final s in t.lines) s.asset,
      for (final r in rules)
        for (var i = 0; i < r.examples.length; i++) r.asset(i),
      for (final l in letters)
        for (final s in l.sounds)
          for (final w in s.words) w.asset,
    ];
    expect(files.where((f) => !File(f).existsSync()).toList(), isEmpty);
  });
}
