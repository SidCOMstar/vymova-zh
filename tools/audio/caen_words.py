"""Звук додаткових слів: w_x_*.ogg із записів збірки cmn-caen-tan.

Yue Tan, Copyright (c) 2009, проєкт Shtooka і Канський університет, Creative
Commons Attribution Share Alike 3.0 United States,
https://fsi-languages.yojik.eu/audiocollections/archives/cmn-caen-tan_flac.tar.xz

    python caen_words.py <тека cmn-caen-tan/flac>
"""
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from make_audio import OUT, ROOT, load, save

if __name__ == '__main__':
    src = Path(sys.argv[1])
    rows = [line.split('\t') for line in
            (ROOT / 'tools/extra_words.tsv').read_text(encoding='utf8').splitlines()]

    def one(row):
        if not (OUT / f'w_{row[0]}.ogg').exists():
            save(f'w_{row[0]}', *load(src / f'cmn-{row[5]}.flac'), bitrate='24k')

    with ThreadPoolExecutor(4) as pool:
        list(pool.map(one, rows))
