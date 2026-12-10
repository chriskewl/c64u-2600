"""Mockup helper: 2600 frames from the reference model as C64 color numbers.
usage: mockshot.py ROM FRAMES TOPLINE OUTPREFIX SEED F1,F2,...  -> OUTPREFIX_F.idx.png"""
import sys, os
H='/home/claude/c64u-2600-loader'
sys.path.insert(0, H+'/test'); sys.path.insert(0, H+'/tools')
import ref2600, tia, palette, scripts
from PIL import Image
rom, nf, top, out = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
seed = int(sys.argv[5]) if len(sys.argv) > 5 else 7
log = ref2600.run(open(rom,'rb').read(), 10**9, 76*262*(nf+2), script=scripts.make(seed), lpf=262)
fr = tia.render(log)
pal = palette.c64_table('pal')
for fi in [int(x) for x in sys.argv[6].split(',')]:
    rows = [[0 if c is None else pal[c >> 1] for c in row] for row in fr[fi][top:top+192]]
    im = Image.new('L', (160, 192)); im.putdata([v for r in rows for v in r])
    im.save(f'{out}_{fi}.idx.png')
print(len(fr))
