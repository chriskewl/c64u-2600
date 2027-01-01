"""Play a game, <- back, then F5: Config has to work (its code shares memory with the
screenshots and comes back from the REU). usage: roundtrip2.py SDDIR PRG CHARGEN OUTPREFIX"""
import os, subprocess, sys
H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, '..', 'tools')]
import c64sim, ucisim, ref2600
c64sim.C64Mem.TURBO = True
sd, prg, rom, pre = sys.argv[1:5]
mem = ucisim.UCIMem(sd); d = open(prg, 'rb').read(); mem.ram[0x801:0x801 + len(d) - 2] = d[2:]
cpu = ref2600.CPU(memory=mem); mem.cpu = cpu; cpu.cur_cycles = 0; cpu.pc = 0x80D; cpu.sp = 0xff
lbl = {l.split('=')[0].strip(): int(l.split('$')[1].split()[0], 16)
       for l in open(os.path.join(H, '..', 'build', 'loader', 'loader.lbl')) if '= $' in l.replace('\t', ' ')}
files = []
def run(c, until=None):
    end = cpu.processorCycles + c
    while cpu.processorCycles < end:
        if until is not None and cpu.pc == until: return True
        c64sim.step_irq(mem, cpu); cpu.step()
def tap(k, c=10_000_000):
    mem.keys.add(k); run(c); mem.keys.discard(k); run(c)
def shot(n):
    f = f'{pre}-{n}.bin'; files.append(f)
    open(f, 'wb').write(bytes(mem.ram[:0x800]) + bytes(mem.io) + bytes(mem.ram[0x2000:0x2800]) + bytes([mem.ram[lbl['spfont']], mem.ram[lbl['spend']]]))
run(200_000_000); tap((0, 1)); mem.keys.add((0, 1)); run(3_000_000); mem.keys.discard((0, 1)); run(3_000_000); shot('card')
print('game runs:', run(900_000_000, 0x80D)); run(150_000_000)
mem.keys.add((7, 3)); run(8_000_000); mem.keys.discard((7, 3)); run(8_000_000)
mem.keys.add((7, 1)); print('back:', run(200_000_000, 0x810)); mem.keys.discard((7, 1)); run(60_000_000); shot('back')
tap((0, 6)); shot('config'); tap((0, 7)); tap((0, 1)); shot('radio')
subprocess.run(['python3', os.path.join(H, 'guishot.py'), '--render', rom] + files, check=True)
