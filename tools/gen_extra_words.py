#!/usr/bin/env python3
"""Додаткові слова словника: python3 tools/gen_extra_words.py

tools/extra_words.tsv → lib/src/extra_words.dart. Стовпці: id, ієрогліфи,
піньїнь (один склад на ієрогліф, 儿 наприкінці — «r»), переклад, рівень
(1–4, від найуживаніших), запис у збірці cmn-caen-tan.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HEAD = '''/// Додаткові слова словника, яких нема в уроках: збірка Yue Tan і
/// Канського університету. Створює tools/gen_extra_words.py з
/// tools/extra_words.tsv; руками не правити.
library;

import 'words.dart';

'''


def quoted(s):
    s = s.replace('\\', '\\\\')
    return f'"{s}"' if "'" in s and '"' not in s else "'" + s.replace("'", "\\'") + "'"


def main():
    rows = [line.split('\t') for line in
            (ROOT / 'tools/extra_words.tsv').read_text(encoding='utf8').splitlines()]
    titles = {'1': 'Ще слова: найуживаніші', '2': 'Ще слова: уживані',
              '3': 'Ще слова: рідші', '4': 'Ще слова: книжні та спеціальні'}
    out = [HEAD, 'const extraGroups = <WordGroup>[\n']
    for level, title in titles.items():
        out.append(f"  WordGroup('extra{level}', '{title}', [\n")
        for i, zh, py, uk, lv, _ in rows:
            if lv == level:
                out.append(f"    Word({quoted(i)}, {quoted(zh)}, {quoted(py)}, {quoted(uk)}, '', '', ''),\n")
        out.append("  ], level: 'extra'),\n")
    out.append('];\n')
    (ROOT / 'lib/src/extra_words.dart').write_text(''.join(out), encoding='utf8')
    print(len(rows), 'слів')


if __name__ == '__main__':
    main()
