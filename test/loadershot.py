"""Runs the loader in the simulator and saves what's on the screen as PNG
(as the mockups are drawn), after each step of a key script.
usage: loadershot.py SDDIR FONT OUTPREFIX KEYS...
KEYS: down up ret f1 f3 f5 f7 f2 f4 f6 f8 back star plus minus left right stop
LONG=n: cycles before the first picture (60000000)"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'tools'))
import ucisim, ref2600
K = {'down': [(0, 7)], 'up': [(0, 7), (1, 7)], 'ret': [(0, 1)], 'f1': [(0, 4)], 'f3': [(0, 5)],
     'f5': [(0, 6)], 'f7': [(0, 3)], 'f2': [(0, 4), (1, 7)], 'f4': [(0, 5), (1, 7)], 'f6': [(0, 6), (1, 7)],
     'f8': [(0, 3), (1, 7)], 'back': [(7, 1)], 'star': [(6, 1)], 'plus': [(5, 0)], 'minus': [(5, 3)],
     'right': [(0, 2)], 'left': [(0, 2), (1, 7)], 'stop': [(7, 7)]}
if sys.argv[1] == '--render':                 # (CPython: PIL)
    import c64screen as C
    from PIL import Image, ImageFont
    fontp, p = sys.argv[2], sys.argv[3]
    font = ImageFont.truetype(fontp, 8); font.path = fontp
    b = open(p, 'rb').read(); ram, io = b[:0x800], b[0x800:]
    s = C.Screen()
    for r in range(25):
        for c in range(40):
            code = ram[0x400 + r * 40 + c]; col = io[0x800 + r * 40 + c] & 15
            s.cells[r + 3][c] = (code & 0x7F, 0, col) if code & 0x80 else (code, col, None)
    out = p[:-4] + '.png'
    s.render(font, out)
    en = io[0x15]
    if en:                                   # sprites (the ornaments): on top
        im = Image.open(out)
        for i in range(8):
            if not en >> i & 1:
                continue
            x = io[2 * i] | (256 if io[0x10] >> i & 1 else 0); y = io[2 * i + 1]
            blk = ram[0x7f8 + i] * 64
            for yy in range(21):
                for xx in range(24):
                    if ram[blk + yy * 3 + xx // 8] >> (7 - xx % 8) & 1:
                        px, py = C.BORDER + x - 24 + xx, C.BORDER + y - 50 + yy
                        for a in range(C.SCALE):
                            for bb in range(C.SCALE):
                                im.putpixel((px * C.SCALE + a, py * C.SCALE + bb), C.PAL[io[0x27 + i] & 15])
        im.save(out)
    print('saved', out)
    sys.exit(0)
sd, fontp, prefix = sys.argv[1], sys.argv[2], sys.argv[3]
prg = os.environ.get('LOADER', os.path.join(sd, 'c64u-2600', 'c64u-2600.prg'))
mem = ucisim.UCIMem(sd)
d = open(prg, 'rb').read(); la = d[0] | d[1] << 8
mem.ram[la:la + len(d) - 2] = d[2:]
cpu = ref2600.CPU(memory=mem); mem.cpu = cpu; cpu.cur_cycles = 0; cpu.pc = 0x080D; cpu.sp = 0xff
def run(c):
    end = cpu.processorCycles + c
    while cpu.processorCycles < end:
        cpu.step()
def shot(name):
    p = f'{prefix}-{name}.bin'               # RAM $0000-$07ff, then I/O $d000-$dfff
    open(p, 'wb').write(bytes(mem.ram[0:0x800]) + bytes(mem.io))
    os.system(f'python3 {os.path.abspath(__file__)} --render {fontp} {p}')


run(int(os.environ.get('LONG', '60000000')))
shot('0')
for i, k in enumerate(sys.argv[4:]):
    for key in K[k]: mem.keys.add(key)
    run(800_000)
    for key in K[k]: mem.keys.discard(key)
    run(int(os.environ.get('WAIT', '40000000')))
    shot(f'{i + 1}-{k}')
