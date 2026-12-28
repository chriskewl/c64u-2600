"""Logo ideas for the v0.2 boot screen: a rainbow of five stripes with an A.
usage: logos.py CHARGEN OUT.png"""
import random, sys, os
from PIL import Image, ImageDraw, ImageFont
import gui20 as g

STR = [g.RED, g.ORANGE, g.YELLOW, g.GREEN, g.BLUE]
A = ["....XX....", "...XXXX...", "...XXXX...", "..XX..XX..", "..XX..XX..",
     ".XX....XX.", ".XXXXXXXX.", ".XXXXXXXX.", "XX......XX", "XX......XX"]
# screen codes by quarter: upper left 1, upper right 2, lower left 4, lower right 8
Q = {0: 0x20, 1: 0x7E, 2: 0x7C, 4: 0x7B, 8: 0x6C, 5: 0x61, 12: 0x62, 9: 0x7F}
for k in list(Q):
    Q[15 - k] = Q[k] | 0x80


def chars(s, white):
    for r in range(5):
        for c in range(9):
            m = 0
            for i, (y, x) in enumerate(((0, 0), (0, 1), (1, 0), (1, 1))):
                xx = c * 2 + x - 4
                if 0 <= xx < 10 and A[r * 2 + y][xx] == 'X':
                    m |= 1 << i
            if white and m:
                s.ch(1 + r, c, Q[m], g.WHITE)
            else:
                s.ch(1 + r, c, Q[15 - m], STR[r])


def sprites(im):
    """five wide sprites (one a stripe, 24 double-width dots) and two for the A"""
    px, ox, oy = im.load(), 32 + 12, 35 + 8
    rnd = random.Random(2600)
    big = Image.new('L', (24 * 8, 38 * 8), 0)
    d = ImageDraw.Draw(big)
    P = lambda *v: [(x * 8, y * 8) for x, y in v]
    d.polygon(P((9, 0), (15, 0), (24, 38), (18, 38), (16, 29), (8, 29), (6, 38), (0, 38)), fill=255)
    d.polygon(P((12, 7), (15.5, 23), (8.5, 23)), fill=0)
    a = big.resize((24, 38), Image.BOX).point(lambda v: 255 if v > 127 else 0).load()
    on = lambda x, y: 0 <= x < 24 and 0 <= y < 38 and a[min(x, 23 - x), y]
    for i, col in enumerate(STR):
        for y in range(6):
            for w in range(24):
                if not 8 <= w < 16 and rnd.random() < (.30 if y in (0, 5) else .05):
                    continue
                X, Y = w * 2, i * 8 + y
                if any(on(X - 12 + dx, Y + dy) for dx in range(-2, 4) for dy in (-1, 0, 1)):
                    continue
                px[ox + X, oy + Y] = px[ox + X + 1, oy + Y] = g.PAL[col]
    for y in range(38):
        for x in range(24):
            if on(x, y):
                px[ox + 12 + x, oy + y] = g.PAL[g.WHITE]


def main():
    rom = open(sys.argv[1], 'rb').read()[:2048]
    F = lambda n: ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', n)
    sheet = Image.new('RGB', (1500, 1560), (27, 28, 34))
    d = ImageDraw.Draw(sheet)
    for n, title in enumerate(('A. Black A cut out of the stripes', 'B. White A on the stripes',
                               'C. White A, worn stripes with gaps, like your picture')):
        s = g.boot()
        for r in range(1, 6):
            for c in range(9):
                s.ch(r, c, 0x20, 0)
        if n < 2:
            chars(s, n == 1)
        s.save((rom, rom), '/tmp/l.png')
        im = Image.open('/tmp/l.png').resize((384, 272), Image.NEAREST)
        if n == 2:
            sprites(im)
        y = 20 + n * 512
        d.text((24, y), title, font=F(26), fill=(255, 255, 255))
        sheet.paste(im.crop((24, 35, 112, 91)).resize((704, 448), Image.NEAREST), (24, y + 42))
        sheet.paste(im.crop((16, 27, 376, 251)).resize((720, 448), Image.NEAREST), (752, y + 42))
    sheet.save(sys.argv[2])


main()
