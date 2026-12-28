"""Малює силуети визначних місць Китаю для тла головного екрана.

Усі малюнки власні (прості фігури, без чужих фото й контурів), по одному на
кожен рівень HSK. Допоміжний клас узято з Vymova.

    python3 tools/landmarks/draw.py svg /tmp/lm      # лише SVG і PNG, щоб подивитися
    python3 tools/landmarks/draw.py webp assets/landmarks

У SVG чорне = суцільне, сіре = напівпрозоре, біле = прозоре. Для webp потрібні
node з playwright (Chromium) і Pillow: яскравість стає прозорістю, а колір
додає застосунок (lib/src/landmark.dart).
"""

import os
import subprocess
import sys

W, H, GROUND = 900, 1200, 1120
K, D, M, L, O = '#000', '#444', '#888', '#c4c4c4', '#fff'


class Art:
    def __init__(self):
        self.s = []

    def raw(self, x):
        self.s.append(x)

    def rect(self, x, y, w, h, c=K, r=0):
        self.raw(f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{r}" fill="{c}"/>')

    def poly(self, pts, c=K):
        self.raw('<polygon points="%s" fill="%s"/>' % (' '.join(f'{x:.1f},{y:.1f}' for x, y in pts), c))

    def circle(self, x, y, r, c=K):
        self.raw(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="{c}"/>')

    def ell(self, x, y, rx, ry, c=K):
        self.raw(f'<ellipse cx="{x:.1f}" cy="{y:.1f}" rx="{rx:.1f}" ry="{ry:.1f}" fill="{c}"/>')

    def path(self, d, c=K):
        self.raw(f'<path d="{d}" fill="{c}"/>')

    def line(self, d, w=4, c=K):
        self.raw(f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>')

    def arch(self, x, y, w, h, c=O):
        """Кругла арка: x, y — лівий верх, h разом із дугою."""
        r = w / 2
        self.path(f'M{x:.1f} {y + h:.1f}V{y + r:.1f}A{r:.1f} {r:.1f} 0 0 1 {x + w:.1f} {y + r:.1f}V{y + h:.1f}Z', c)

    def gothic(self, x, y, w, h, c=O):
        k = min(w * .95, h)
        self.path(f'M{x:.1f} {y + h:.1f}V{y + k:.1f}Q{x:.1f} {y + k * .4:.1f} {x + w / 2:.1f} {y:.1f}'
                  f'Q{x + w:.1f} {y + k * .4:.1f} {x + w:.1f} {y + k:.1f}V{y + h:.1f}Z', c)

    def spire(self, x, base, w, h, c=K):
        self.poly([(x - w / 2, base), (x + w / 2, base), (x, base - h)], c)

    def teeth(self, x, y, w, n, h=16, c=K):
        s = w / (2 * n - 1)
        for i in range(n):
            self.rect(x + 2 * i * s, y - h, s, h + 1, c)

    def mirror(self, fn):
        fn()
        self.raw(f'<g transform="matrix(-1 0 0 1 {W} 0)">')
        fn()
        self.raw('</g>')

    def ground(self, c=M):
        self.path(f'M0 {GROUND}Q450 {GROUND - 14} 900 {GROUND}V{H}H0Z', c)

    def water(self, y=GROUND, c=L):
        self.rect(0, y, W, H - y, c)
        for i, x in enumerate((60, 330, 640, 180, 500, 760)):
            yy = y + 18 + 22 * (i // 3)
            self.line(f'M{x} {yy}q25 -10 50 0t50 0', 4, O)

    def tree(self, x, y, h, c=D):
        self.ell(x, y - h / 2, h * .16, h / 2, c)

    def fir(self, x, y, h, c=D):
        for i in range(3):
            self.spire(x, y - i * h * .22, h * (.5 - i * .1), h * .52, c)

    def sun(self, x, y, r=70):
        self.circle(x, y, r, L)

    def svg(self):
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}">'
                f'<rect width="{W}" height="{H}" fill="#fff"/>' + ''.join(self.s) + '</svg>')


def roof(a, x, y, w, h, top, c=K, up=26):
    """Китайський дах: x — середина, y — край, w — ширина краю, top — ширина гребеня."""
    b, t = w / 2, top / 2
    a.path(f'M{x - b - 8} {y - up}Q{x - b + 14} {y - 6} {x - b + 40} {y - 8}H{x + b - 40}Q{x + b - 14} {y - 6} {x + b + 8} {y - up}'
           f'Q{x + b * .62 + t * .3} {y - h * .32} {x + t} {y - h}H{x - t}Q{x - b * .62 - t * .3} {y - h * .32} {x - b - 8} {y - up}Z', c)


def great_wall(a):
    """Велика китайська стіна."""
    a.sun(690, 330, 80)
    a.path('M0 700Q110 560 210 600Q300 480 400 560Q520 430 640 560Q760 500 900 640V1200H0Z', L)
    a.path('M0 860Q160 700 330 770Q470 640 620 740Q770 690 900 800V1200H0Z', M)
    # Далека стіна по хребту
    far = [(900, 742), (790, 700), (700, 716), (610, 664), (530, 690), (455, 742)]
    for (x1, y1), (x2, y2) in zip(far, far[1:]):
        a.poly([(x1, y1), (x2, y2), (x2, y2 + 38), (x1, y1 + 38)], D)
        for i in range(5):
            t = i / 5
            a.rect(x1 + (x2 - x1) * t - 10, y1 + (y2 - y1) * t - 9, 9, 14, D)
    for x, y, s in ((790, 706, .62), (610, 672, .75)):
        a.rect(x - 52 * s, y - 92 * s, 104 * s, 140 * s, D)
        a.teeth(x - 60 * s, y - 92 * s, 120 * s, 4, 18 * s, D)
        a.arch(x - 14 * s, y - 60 * s, 28 * s, 44 * s, O)
    a.path('M0 1010Q220 880 430 930Q640 900 900 1000V1200H0Z', D)
    # Ближня стіна вниз до глядача
    a.path('M430 752Q520 800 560 850Q640 940 900 1010V1200H330Q470 1060 440 960Q420 860 392 790Z')
    a.path('M452 806Q520 860 552 910Q640 1010 860 1080L820 1150Q600 1060 520 960Q470 900 440 830Z', L)
    for t in range(7):
        x, y = 560 + t * 50, 846 + t * 25 - (t > 3) * (t - 3) * 5
        a.rect(x, y - 16, 26, 44)
    for x, y in ((470, 880), (510, 950), (580, 1020), (680, 1075)):
        a.line(f'M{x} {y}l70 -34', 4, M)
    # Вежа
    a.path('M206 640H450L470 1010H186Z')
    a.rect(190, 610, 276, 38)
    a.teeth(190, 612, 276, 7, 34)
    for x in (236, 306, 376):
        a.arch(x, 700, 44, 84, O)
    a.rect(196, 830, 264, 8, O)
    a.rect(262, 520, 132, 92)
    a.arch(312, 552, 32, 60, O)
    roof(a, 328, 530, 190, 60, 90)
    a.path('M0 1130Q200 1010 420 1090T900 1130V1200H0Z', M)
    for x, y, h in ((60, 1120, 130), (130, 1100, 100), (800, 1150, 110), (870, 1150, 140)):
        a.fir(x, y, h, K)


def temple_of_heaven(a):
    """Храм Неба, Пекін."""
    a.sun(720, 330, 74)
    x = 450
    for y, w, h, top in ((520, 330, 150, 60), (690, 500, 130, 250), (860, 660, 130, 400)):
        roof(a, x, y, w, h, top, K, 16)
        for i in range(-6, 7):
            x1, x2 = x + i * top / 14, x + i * (w - 90) / 14
            a.line(f'M{x1:.0f} {y - h + 12}Q{(x1 + x2) / 2:.0f} {y - h * .4:.0f} {x2:.0f} {y - 20}', 3, L)
    a.rect(425, 350, 50, 26)
    a.circle(450, 330, 28)
    a.spire(450, 312, 20, 50)
    a.rect(330, 516, 240, 48, D)
    a.rect(262, 686, 376, 48, D)
    for i in range(11):
        a.rect(340 + i * 21, 524, 10, 28, O)
    for i in range(15):
        a.rect(272 + i * 24.6, 694, 12, 28, O)
    a.rect(190, 856, 520, 100, D)
    for i in range(9):
        a.rect(186 + i * 64.5, 856, 14, 100)
        if i < 8 and i not in (3, 4):
            a.rect(208 + i * 64.5, 872, 34, 56, O)
    a.rect(396, 868, 108, 88, O)
    # Три мармурові тераси
    for i, (w, y) in enumerate(((620, 956), (730, 1010), (840, 1064))):
        a.rect(450 - w / 2, y + 16, w, 40, (D, M, D)[i])
        a.rect(450 - w / 2 - 6, y, w + 12, 8)
        for j in range(int(w / 28) + 1):
            a.rect(450 - w / 2 + j * 28 - 3, y - 12, 7, 30)
    a.poly([(400, 956), (500, 956), (540, 1122), (360, 1122)], L)
    for i in range(8):
        a.line(f'M{398 - i * 5} {966 + i * 20}H{502 + i * 5}', 4, K)
    a.ground()
    for px in (40, 860):
        a.tree(px, 1130, 150, K)


def forbidden_city(a):
    """Заборонене місто, Пекін: Зал найвищої гармонії."""
    a.sun(180, 380, 74)
    # Бічні павільйони
    for x in (95, 805):
        a.rect(x - 85, 860, 170, 150, D)
        roof(a, x, 868, 250, 90, 120, D)
        for i in range(4):
            a.rect(x - 70 + i * 38, 890, 24, 60, O)
    # Верхній ярус
    roof(a, 450, 610, 610, 170, 400)
    a.rect(238, 424, 424, 20)
    for x, d in ((238, 1), (662, -1)):
        a.path(f'M{x} 444Q{x - 26 * d} 424 {x - 10 * d} 396Q{x + 8 * d} 410 {x + 24 * d} 426V444Z')
    for i in range(-9, 10):
        a.line(f'M{450 + i * 20} 452Q{450 + i * 22} 530 {450 + i * 27} 586', 3, L)
    a.rect(210, 606, 480, 56, D)
    for i in range(16):
        a.rect(222 + i * 29.4, 616, 14, 26, O)
    a.rect(405, 560, 90, 96)
    a.rect(416, 571, 68, 74, O)
    a.rect(432, 584, 36, 10)
    a.rect(432, 604, 36, 10)
    a.rect(432, 624, 36, 10)
    roof(a, 450, 760, 780, 104, 560)
    for i in range(-11, 12):
        a.line(f'M{450 + i * 23.5} 668L{450 + i * 29} 738', 3, L)
    a.rect(110, 756, 680, 190, D)
    a.rect(110, 756, 680, 26)
    for i in range(11):
        a.rect(106 + i * 67, 756, 18, 190)
    for i in range(10):
        if i in (4, 5):
            a.rect(130 + i * 67, 800, 40, 146, O)
        else:
            a.rect(131 + i * 67, 800, 38, 74, O)
            a.line(f'M{150 + i * 67} 800V874M{131 + i * 67} 836H{169 + i * 67}', 4)
    # Тераси і сходи
    for i, (w, y) in enumerate(((760, 946), (830, 1004), (900, 1062))):
        a.rect(450 - w / 2, y + 14, w, 46, (M, D, M)[i])
        a.rect(450 - w / 2, y, w, 9)
        for j in range(int(w / 30) + 1):
            a.rect(450 - w / 2 + j * 30 - 3, y - 14, 7, 34)
    a.poly([(370, 946), (530, 946), (600, 1124), (300, 1124)], L)
    a.poly([(428, 946), (472, 946), (490, 1124), (410, 1124)], M)
    for i in range(9):
        a.line(f'M{364 - i * 7} {956 + i * 19}H{536 + i * 7}', 4)
    a.ground(D)


def pagoda(a):
    """Велика пагода диких гусей, Сіань."""
    a.sun(690, 360, 84)
    a.path('M0 960Q200 880 420 930T900 900V1200H0Z', L)
    y, w = 1040, 330
    for i in range(7):
        h = 112 - i * 6
        a.poly([(450 - w / 2, y), (450 + w / 2, y), (450 + w / 2 - 8, y - h), (450 - w / 2 + 8, y - h)])
        for j in range(3):
            a.rect(450 - w / 2 - 20 + j * 7, y - h - 8 + j * 8, w + 40 - j * 14, 9)
        aw = 46 - i * 3
        a.arch(450 - aw / 2, y - h + 34, aw, h - 46, O)
        n = 2 if i < 4 else 1
        for s in (-1, 1):
            for j in range(n):
                xx = 450 + s * (w * .2 + 14 + j * w * .16)
                a.rect(xx - 3, y - h + 26, 6, h - 34, L)
        y -= h
        w -= 32
    a.poly([(450 - w / 2 - 22, y - 4), (450 + w / 2 + 22, y - 4), (466, y - 70), (434, y - 70)])
    a.circle(450, y - 84, 18)
    a.spire(450, y - 94, 16, 54)
    a.rect(240, 1040, 420, 30, D)
    a.rect(210, 1070, 480, 56, D)
    for i in range(17):
        a.rect(212 + i * 29, 1052, 7, 30)
    a.poly([(410, 1040), (490, 1040), (510, 1126), (390, 1126)], L)
    # Брама й дерева
    for x in (110, 790):
        a.rect(x - 70, 1010, 140, 116, D)
        roof(a, x, 1020, 210, 70, 100)
        a.arch(x - 22, 1048, 44, 78, O)
    for x, h in ((26, 210), (212, 170), (690, 180), (878, 220)):
        a.tree(x, 1130, h, K)
    a.ground()


def guilin(a):
    """Гори над річкою Лі, Гуйлінь."""
    a.sun(610, 330, 92)
    a.path('M0 960V640Q50 520 100 600Q150 480 210 560Q260 700 300 780Q340 600 400 540Q460 500 500 620Q540 760 580 790Q620 640 680 600Q740 560 780 660Q820 560 900 600V960Z', L)
    a.path('M0 980V760Q60 560 120 620Q190 690 220 860Q250 930 300 940Q330 720 385 690Q440 680 470 830Q500 930 560 940Q590 760 640 700Q700 660 740 760Q770 860 800 880Q830 780 900 740V980Z', M)
    a.path('M0 1000V880Q30 760 80 740Q140 760 170 900Q190 970 260 984H620Q700 980 720 880Q750 720 810 690Q870 690 900 760V1000Z', D)
    a.rect(0, 984, 900, 216, L)
    for x, y, w in ((40, 1010, 180), (320, 1004, 240), (650, 1014, 210), (90, 1160, 200), (560, 1170, 260)):
        a.line(f'M{x} {y}h{w}', 5, O)
    # Пліт, рибалка в брилі, баклан і ліхтар
    a.path('M210 1096Q240 1112 300 1112H620Q690 1110 730 1080Q700 1130 620 1132H300Q230 1130 210 1096Z')
    a.path('M400 1112L410 1010Q412 960 446 952Q486 958 488 1010L500 1112H462L448 1040L436 1112Z')
    a.circle(448, 932, 20)
    a.path('M388 934Q430 912 448 880Q466 912 508 934Z')
    a.line('M470 980L548 1010', 15)
    a.line('M566 760L532 1160', 8)
    a.path('M640 1110Q622 1060 650 1034Q656 1010 676 1012L700 1022L678 1028Q690 1070 664 1110Z')
    a.line('M300 1112V1010Q300 990 322 992', 6)
    a.rect(308, 994, 30, 40, K, 6)
    a.rect(316, 1002, 14, 24, O)
    # Бамбук
    for x, h, d in ((60, 470, 1), (20, 560, 1), (850, 520, -1)):
        a.line(f'M{x} 1200Q{x + 10 * d} {1200 - h * .6:.0f} {x + 60 * d} {1200 - h}', 10)
        for t in (.45, .6, .75, .88, 1):
            px, py = x + 60 * d * t * t, 1200 - h * t
            for dx, dy in ((70, 34), (52, 58), (-46, 40)):
                a.path(f'M{px:.0f} {py:.0f}Q{px + dx * d * .6:.0f} {py + dy * .2:.0f} {px + dx * d:.0f} {py + dy:.0f}Q{px + dx * d * .3:.0f} {py + dy * .8:.0f} {px:.0f} {py:.0f}Z')


def shanghai(a):
    """Шанхай, набережна Пудуна."""
    a.sun(170, 330, 76)
    for x, y, w in ((0, 800, 90), (96, 740, 70), (360, 790, 70), (440, 730, 60), (820, 760, 80)):
        a.rect(x, y, w, 330, L)
    # Перлина Сходу
    a.spire(250, 420, 14, 230)
    a.rect(243, 380, 14, 120)
    a.circle(250, 452, 26)
    a.rect(236, 470, 28, 420)
    a.circle(250, 590, 62)
    a.rect(184, 582, 132, 9, O)
    a.rect(184, 598, 132, 5, O)
    for x in (214, 278):
        a.rect(x, 630, 9, 220)
    for y in (690, 740, 790):
        a.ell(250, y, 46, 13)
    a.circle(250, 890, 88)
    a.rect(160, 876, 180, 11, O)
    a.rect(160, 896, 180, 6, O)
    for x1, x2 in ((214, 120), (286, 380), (236, 220), (264, 280)):
        a.poly([(x1 - 11, 940), (x1 + 11, 940), (x2 + 13, 1070), (x2 - 13, 1070)])
    a.rect(90, 1062, 320, 30)
    # Шанхайська вежа
    a.path('M596 1090Q584 700 610 300Q640 236 688 224Q704 262 706 330Q730 720 724 1090Z')
    a.path('M676 236Q664 620 700 1090H690Q650 640 668 240Z', O)
    for i in range(1, 9):
        a.line(f'M{606 - i * 1.4:.0f} {300 + i * 88}L{664 + i * 2:.0f} {290 + i * 88}', 4, L)
    # Світовий фінансовий центр
    a.path('M760 1090L752 470L800 400H838L858 520V1090Z', D)
    a.path('M786 448L800 418H830L838 448L830 474H794Z', O)
    for i in range(6):
        a.line(f'M764 {570 + i * 84}H850', 4, O)
    # Цзіньмао
    for y, w in ((1090, 116), (900, 104), (760, 90), (660, 72), (590, 54), (540, 34)):
        a.rect(520 - w / 2, y - 200 if y == 1090 else y - 150, w, 1090 - y + (200 if y == 1090 else 150))
        a.rect(520 - w / 2 - 5, y - 200 if y == 1090 else y - 150, w + 10, 9)
    a.spire(520, 392, 16, 110)
    for x in (492, 512, 532):
        a.rect(x, 780, 7, 280, L)
    for x, y, w in ((410, 960, 60), (0, 980, 80), (840, 900, 60)):
        a.rect(x, y, w, 140, D)
        for i in range(3):
            a.rect(x + 8, y + 16 + i * 34, w - 16, 10, O)
    a.rect(0, 1082, 900, 16)
    a.water(1098)


# Рівень HSK: малюнок.
ALL = {
    '1': great_wall,
    '2': temple_of_heaven,
    '3': forbidden_city,
    '4': pagoda,
    '5': guilin,
    '6': shanghai,
}

SHOT = r'''
const {chromium} = require('playwright');
const fs = require('fs');
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({viewport: {width: %d, height: %d}});
  for (const f of process.argv.slice(2)) {
    await p.setContent('<body style="margin:0">' + fs.readFileSync(f, 'utf8') + '</body>');
    await p.screenshot({path: f.replace(/svg$/, 'png')});
  }
  await b.close();
})();
''' % (W, H)


def main():
    kind, out = sys.argv[1], sys.argv[2]
    tmp = out if kind == 'svg' else '/tmp/landmarks'
    os.makedirs(tmp, exist_ok=True)
    files = []
    for level, fn in ALL.items():
        a = Art()
        fn(a)
        f = f'{tmp}/{level}.svg'
        with open(f, 'w') as h:
            h.write(a.svg())
        files.append(f)
    js = f'{tmp}/shot.js'
    with open(js, 'w') as h:
        h.write(SHOT)
    subprocess.run(['node', js, *files], check=True)
    if kind != 'webp':
        return
    from PIL import Image, ImageOps
    os.makedirs(out, exist_ok=True)
    for f in files:
        alpha = ImageOps.invert(Image.open(f[:-3] + 'png').convert('L')).resize((720, 960), Image.LANCZOS)
        im = Image.new('RGBA', alpha.size, (255, 255, 255, 0))
        im.putalpha(alpha)
        # exact: колір прозорих точок лишається білим, краї без облямівки.
        im.save(f'{out}/{os.path.basename(f)[:-4]}.webp', quality=80, alpha_quality=80, method=6, exact=True)


if __name__ == '__main__':
    main()
