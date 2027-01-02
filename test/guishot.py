"""The menu's screens in the simulator, drawn as the C64 does: its own font
(from memory at $2000) or the C64's, and sprites.
usage: guishot.py SDDIR PRG CHARGEN OUTPREFIX KEYS...   (keys as loadershot.py;
NAME:KEY names the picture after it, NAME!:KEY while it's down; j2fire@20: a
joystick in port 2, 20 million cycles (an interrupt every 200000: 60 = 1 s); the first picture is NAME 'start')"""
import os, subprocess, sys
H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, '..', 'tools')]
K = {'down': [(0, 7)], 'up': [(0, 7), (1, 7)], 'ret': [(0, 1)], 'f1': [(0, 4)], 'f3': [(0, 5)], 'f5': [(0, 6)],
     'f7': [(0, 3)], 'f2': [(0, 4), (1, 7)], 'f4': [(0, 5), (1, 7)], 'f6': [(0, 6), (1, 7)], 'f8': [(0, 3), (1, 7)],
     'back': [(7, 1)], 'star': [(6, 1)], 'plus': [(5, 0)], 'minus': [(5, 3)], 'right': [(0, 2)], 'left': [(0, 2), (1, 7)], 'stop': [(7, 7)], 'at': [(5, 6)], 'up2': [(6, 6)], 'z': [(1, 4)], 'm': [(4, 4)], 'i': [(4, 1)]}
if sys.argv[1] == '--render':
    from PIL import Image
    import gui20 as G
    for f in sys.argv[3:]:
        b = open(f, 'rb').read(); ram, io, own = b[:0x800], b[0x800:0x1800], b[0x1800:0x2000]
        rom = open(sys.argv[2], 'rb').read(); font = own if io[0x18] & 0x0E == 8 else rom[2048:] if io[0x18] & 0x0E == 6 else rom
        sp, se = b[-2], b[-1]                    # gui3.asm's rsplit: rows 3 to spend in a C64 font
        fonts = [(rom[2048:] if sp == 0x17 else rom) if sp and 51 + r * 8 < se and r > 2 else own if sp else font for r in range(25)]
        im = Image.new('RGB', (384, 272), G.PAL[io[0x20] & 15]); px = im.load()
        for r in range(25):
            font = fonts[r]
            for c in range(40):
                ch, col = ram[0x400 + r * 40 + c], io[0x800 + r * 40 + c] & 15
                for y in range(8):
                    for x in range(8):
                        px[32 + c * 8 + x, 35 + r * 8 + y] = G.PAL[col if font[ch * 8 + y] & 0x80 >> x else io[0x21] & 15]
        im.resize((768, 544), 0).save(f[:-4] + '.png')
    sys.exit()
import ucisim, ref2600
sd, prg, rom, pre = sys.argv[1:5]
mem = ucisim.UCIMem(sd); d = open(prg, 'rb').read(); la = d[0] | d[1] << 8
mem.ram[la:la + len(d) - 2] = d[2:]
cpu = ref2600.CPU(memory=mem); mem.cpu = cpu; cpu.cur_cycles = 0; cpu.pc = 0x080D; cpu.sp = 0xff
files = []
lbl = {l.split('=')[0].strip(): int(l.split('$')[1].split()[0], 16)
       for l in open(os.path.join(H, '..', 'build', 'loader', 'loader.lbl')) if '= $' in l.replace('\t', ' ')}
# the menu's timer interrupt (look.asm): every IRQ cycles (fewer: time goes faster, for the screensaver)
irqc, irqn, irqs = int(os.environ.get('IRQ', '200000')), 0, 0
def run(c):
    global irqn, irqs
    end = cpu.processorCycles + c
    while cpu.processorCycles < end:
        if cpu.processorCycles >= irqn and not cpu.p & 4 and mem.ram[lbl['idlem']]==0 and mem.ram[0xFFFF] * 256 + mem.ram[0xFFFE] == lbl['irq']:
            irqn = cpu.processorCycles + irqc; irqs += 1
            for b in (cpu.pc >> 8, cpu.pc & 255, cpu.p & ~0x10 | 0x20):
                mem.ram[0x100 + cpu.sp] = b; cpu.sp = (cpu.sp - 1) & 255
            cpu.p |= 4; cpu.pc = lbl['irq']
        if mem.ram[cpu.pc] == 0 and cpu.pc < 0xD000:           # BRK
            for b in ((cpu.pc + 2) >> 8, (cpu.pc + 2) & 255, cpu.p | 0x30):
                mem.ram[0x100 + cpu.sp] = b; cpu.sp = (cpu.sp - 1) & 255
            cpu.p |= 4; cpu.pc = mem.ram[0xFFFE] | mem.ram[0xFFFF] << 8
            continue
        cpu.step()
def shot(n):
    f = f'{pre}-{n}.bin'; files.append(f)
    open(f, 'wb').write(bytes(mem.ram[:0x800]) + bytes(mem.io) + bytes(mem.ram[0x2000:0x2800]) + bytes([mem.ram[lbl['spfont']], mem.ram[lbl['spend']]]))
run(int(os.environ.get('LONG', '12000000'))); shot('start')
mem.uciwait = int(os.environ.get('SLOWUCI', mem.uciwait))     # from here on, cycles a command takes
for i, k in enumerate(sys.argv[5:]):
    n, _, k = k.rpartition(':')
    k, _, h = k.partition('@')
    hold = float(h) * 1e6 if h else int(os.environ.get('HOLD', '2500000'))
    if k[0] == 'j':                                            # the joystick: j1up j2fire+left j2b2 ...
        p = int(k[1]); v = 0xFF
        for d in k[2:].split('+'):
            if d in ('b2', 'b3'): mem.pots[p * 2 - 2 + (d == 'b3')] = 0
            elif d != 'none': v &= ~(1 << ('up', 'down', 'left', 'right', 'fire').index(d))
        setattr(mem, f'joy{p}', v)
    else:
        for x in K[k]: mem.keys.add(x)
    run(hold)
    if n.endswith('!'): shot(n[:-1]); n = ''                  # NAME!:KEY: while it's down
    mem.joy1 = mem.joy2 = 0xFF; mem.pots = [0xFF] * 4
    if k[0] != 'j':
        for x in K[k]: mem.keys.discard(x)
    run(int(os.environ.get('GAP', '9000000')))
    if n: shot(n)
subprocess.run(['python3', os.path.abspath(__file__), '--render', rom] + files, check=True)
