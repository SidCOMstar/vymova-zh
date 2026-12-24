#!/usr/bin/env python3
"""Риски ієрогліфів застосунку: python3 tools/gen_strokes.py <тека hanzi-writer-data>

Дані: npm-пакет hanzi-writer-data (із Make Me a Hanzi, шрифти Arphic,
ліцензія Arphic Public License). Беремо лише знаки, які є в словах, реченнях
і граматиці. Додали нові слова: запустити ще раз.

Рядок файлу: знак TAB риски TAB серединні лінії. Риски (SVG-контури)
розділено «|», точки серединної лінії записано «x,y x,y».
"""
import json
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
NOTICE = '''# Stroke data for Vymova ZH. Derived from the Arphic PL fonts via Make Me a
# Hanzi and hanzi-writer-data 2.0.1; licensed under the ARPHIC PUBLIC LICENSE,
# see ARPHICPL.TXT next to this file. No warranty.
# Changed 2026-12-24 by tools/gen_strokes.py: only the characters used in the
# app are kept, radical data removed, JSON turned into tab-separated text.
'''


def main():
    src = Path(sys.argv[1])
    text = ''.join((ROOT / 'lib/src' / f).read_text(encoding='utf8') for f in
                   ('words.dart', 'grammar.dart', 'phrases.dart', 'articles.dart', 'writing_rules.dart',
                    'extra_words.dart'))
    rows, missing = [], []
    for c in sorted({c for c in text if '\u4e00' <= c <= '\u9fff'}):
        f = src / f'{c}.json'
        if not f.exists():
            missing.append(c)
            continue
        d = json.loads(f.read_text(encoding='utf8'))
        assert len(d['strokes']) == len(d['medians']), c
        strokes = '|'.join(re.sub(r'\s+', ' ', s).strip() for s in d['strokes'])
        medians = '|'.join(' '.join(f'{x:.0f},{y:.0f}' for x, y in m) for m in d['medians'])
        rows.append(f'{c}\t{strokes}\t{medians}\n')
    out = ROOT / 'assets/strokes'
    out.mkdir(exist_ok=True)
    (out / 'strokes.txt').write_text(NOTICE + ''.join(rows), encoding='utf8')
    shutil.copy(src / 'ARPHICPL.TXT', out / 'ARPHICPL.TXT')
    print(len(rows), 'знаків; без даних:', missing)


if __name__ == '__main__':
    main()
