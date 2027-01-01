"""C64U 2600 - the startup logo's 8 sprites, from the mockup's drawing
(gui20.sprites), into src/loader/logo.asm. by Chris Kewl
Sprites 0, 1: the A (one color). 2-4 the stripes left of it, 5-7 right
(multicolor: red + orange, yellow, green + blue)."""
import os
import sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gui20 as G  # noqa: E402
from PIL import Image  # noqa: E402

im = Image.new('RGB', (384, 272))
G.sprites(im)
px = im.load()
at = lambda x, y: px[32 + x, 35 + y]
WH = G.PAL[G.WHITE]
out = []
for y0 in (0, 21):
    b = bytearray(63)
    for y in range(21):
        for x in range(24):
            if y0 + y < 38 and at(20 + x, y0 + y) == WH:
                b[y * 3 + x // 8] |= 0x80 >> (x % 8)
    out.append(b)
for x0 in (0, 40):
    for y0, rows in ((0, ((0, G.RED, 2), (8, G.ORANGE, 1))), (16, ((0, G.YELLOW, 2),)), (24, ((0, G.GREEN, 2), (8, G.BLUE, 3)))):
        b = bytearray(63)
        for r0, col, bits in rows:
            for y in range(r0, r0 + 6):
                for w in range(12):
                    if at(x0 + w * 2, y0 + y) == G.PAL[col]:
                        b[y * 3 + w // 4] |= bits << (6 - 2 * (w % 4))
        out.append(b)
with open(os.path.join(HERE, '..', 'src', 'loader', 'logo.asm'), 'w') as f:
    f.write('; written by tools/logo.py from the mockup - do not edit\nlogo\n')
    for b in out:
        b += b'\0'
        for i in range(0, 64, 16):
            f.write('        !byte ' + ', '.join(f'${v:02x}' for v in b[i:i + 16]) + '\n')
