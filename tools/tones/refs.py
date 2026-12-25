#!/usr/bin/env python3
"""Криві тонів еталонів для графіка: python3 tools/tones/refs.py [dart]

Бере assets/audio/w_*.ogg і y_*.ogg, пише lib/src/tone_refs.dart. Запускати
після make_audio.py. Слова, озвучені синтезом, пропускаємо (NO_REF): тони
окремого слова Kokoro вимовляє неточно. Слова Qwen беремо з двох складів: їхні
тони перевірено, а в довших ні.
"""
import json
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).parent))
sys.path.insert(0, str(ROOT / 'tools/audio'))
from make_audio import numbered, plan  # noqa: E402
from train import features  # noqa: E402

NO_REF = {'w_xizao', 'w_xiatian', 'w_binguan',  # вимір збився
          'w_pengyou', 'w_xiaopengyou', 'w_nanpengyou', 'w_nvpengyou',  # yǒu замість легкого you
          'w_nihao', 'w_bukeqi', 'w_zhongguo', 'w_xingqitian', 'w_dehua', 'w_shoudao_get', 'w_jihua', 'w_guanli', 'w_qingkuang', 'w_jiaozuo', 'w_chewei', 'w_ke_cough', 'w_diandongche', 'w_laoshi_always', 'w_diao', 'w_kuaidi', 'w_hanjia', 'w_zhide', 'w_putonghua', 'w_laji', 'w_laoban', 'w_shidai', 'w_xuanshou', 'w_wudao', 'w_sikao', 'w_qidai', 'w_qiangdiao', 'w_duidai', 'w_weida', 'w_hefa', 'w_luoji', 'w_juda', 'w_lingdao', 'w_nvzi', 'w_zhongyao_herb', 'w_woshou', 'w_jiedai', 'w_kanwang', 'w_yinliang', 'w_chengshou', 'w_hua_turn', 'w_shouduan', 'w_chuangzao', 'w_yuanyou', 'w_ke_grain', 'w_shan_delete', 'w_zhonghuaminzu', 'w_pinzhong', 'w_rengjiu', 'w_buliao_e', 'w_yijiu', 'w_nadaoshi', 'w_weideshi', 'w_henbude',
          'w_juede'}  # у записі «dé» чітко другим тоном, а вчимо легкий


def lost_fall(curve, syllables):
    """Четвертий тон у кінці часто хрипить, і вимір бачить лише рівний початок.
    Така крива показала б учневі не той тон."""
    if not syllables or numbered(syllables[-1])[-1] != '4':
        return False
    part = curve[-(24 // len(syllables)):]
    return part.max() - part[-1] < 2.5


def main():
    audio = ROOT / 'assets/audio'
    whole = json.loads((ROOT / 'tools/audio/whole_words.json').read_text(encoding='utf8'))
    synthetic = {n for n, zh, *_ in plan() if n.startswith('w_') and
                 (whole.get(zh, [''])[0] == 'kokoro' or (whole.get(zh, [''])[0] == 'qwen' and len(zh) > 2))}
    files = [(f, f.stem) for p in ('w_*.ogg', 'y_*.ogg') for f in sorted(audio.glob(p))
             if f.stem not in NO_REF | synthetic and not f.stem.startswith('w_x_')]
    with tempfile.TemporaryDirectory() as tmp:
        names, _, x = features(files, sys.argv[1] if len(sys.argv) > 1 else 'dart', tmp)
    # Скрипучий голос збиває вимірювання на октаву: такий графік лише заплутає.
    pinyin = {name: p.split() for name, _, p, *_ in plan()}
    good = [k for k, r in enumerate(x) if abs(r[1:24] - r[:23]).max() < 6
            and not lost_fall(r[:24], pinyin.get(names[k]))]
    names, x = [names[k] for k in good], x[good]
    rows = ''.join(f"  '{n}': [{', '.join(f'{v:.1f}' for v in r[:24])}],\n"
                   for n, r in zip(names, x))
    (ROOT / 'lib/src/tone_refs.dart').write_text(
        '// Згенеровано tools/tones/refs.py, не редагувати.\n\n'
        '/// Висота голосу еталона: 24 точки, півтони від середини.\n'
        'const toneRefs = <String, List<double>>{\n' + rows + '};\n', encoding='utf8')
    print(len(names), 'кривих, без кривої:', {s for _, s in files} - set(names))


if __name__ == '__main__':
    main()
