# Генерує lib/src/char_pinyin.dart: pip install pypinyin; python3 tools/gen_char_pinyin.py
from collections import defaultdict
from pypinyin import pinyin, Style

d = defaultdict(str)
for a in range(0xB0, 0xF8):
    for b in range(0xA1, 0xFF):
        try:
            c = bytes([a, b]).decode('gb2312')
        except UnicodeDecodeError:
            continue
        for s in dict.fromkeys(pinyin(c, style=Style.NORMAL, heteronym=True, v_to_u=True)[0]):
            d[s] += c
d['en'] += '嗯'  # pypinyin знає лише n, ng
head = open('lib/src/char_pinyin.dart', encoding='utf8').read().split('const charsBySyllable')[0]
rows = ''.join(f"  '{k}': '{v}',\n" for k, v in sorted(d.items()) if k.isalpha())
open('lib/src/char_pinyin.dart', 'w', encoding='utf8').write(
    head + 'const charsBySyllable = <String, String>{\n' + rows + '};\n')
