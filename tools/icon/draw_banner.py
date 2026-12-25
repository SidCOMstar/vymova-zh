"""Банер для Google Play, 1024×500: python3 tools/icon/draw_banner.py ТЕКСТ.ttf ЖИРНИЙ.ttf ІЄРОГЛІФИ.ttc ПІНЬЇНЬ.ttf"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

from draw_icon import BG, BY, art

W, H = 1024, 500
regular, bold, han, pinyin = sys.argv[1:5]
im = Image.new('RGB', (W, H), BG)
icon = art(430, 0.94, bg=False)
im.paste(icon, (30, 35), icon)
d = ImageDraw.Draw(im)
x = 500
d.text((x, 84), 'Vymova ZH', font=ImageFont.truetype(bold, 82), fill=BY)
d.text((x, 200), 'Китайська українською', font=ImageFont.truetype(regular, 42), fill=BY)
pin, big = ImageFont.truetype(pinyin, 32), ImageFont.truetype(han, 92)
for i, (p, z) in enumerate([('nǐ', '你'), ('hǎo', '好')]):
    cx = x + 48 + i * 112
    d.text((cx, 306), p, font=pin, fill=(255, 205, 84), anchor='mm')
    d.text((cx, 378), z, font=big, fill=(255, 205, 84), anchor='mm')
im.save(Path(__file__).resolve().parents[2] / 'docs/play/banner-1024x500.png')
