"""The startup screen in the simulator, drawn as the C64 does (sprites too).
usage: bootshot.py SDDIR PRG CHARGEN OUT.png [CYCLES]   (MISSING=, UNAME= as ucisim)
Stops at CYCLES, or when the menu is about to come up (bootend)."""
import os, subprocess, sys
H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, '..', 'tools')]
if sys.argv[1] == '--render':
    from PIL import Image
    import gui20 as G
    b = open(sys.argv[2], 'rb').read(); ram, io = b[:0x800], b[0x800:]
    rom = open(sys.argv[3], 'rb').read()
    im = Image.new('RGB', (384, 272), G.PAL[14 if 0 else io[0x20] & 15]); px = im.load()
    bg = lambda x, y: None
    for r in range(25):
        for c in range(40):
            ch, col = ram[0x400 + r * 40 + c], io[0x800 + r * 40 + c] & 15
            for y in range(8):
                for x in range(8):
                    px[32 + c * 8 + x, 35 + r * 8 + y] = G.PAL[col if rom[ch * 8 + y] & 0x80 >> x else io[0x21] & 15]
    for i in range(7, -1, -1):
        if not io[0x15] >> i & 1: continue
        d = ram[ram[0x7F8 + i] * 64:][:63]
        for y in range(21):
            for x in range(24):
                if io[0x1C] >> i & 1:
                    v = d[y * 3 + x // 8] >> (6 - (x % 8 // 2) * 2) & 3
                    col = (None, io[0x25], io[0x27 + i], io[0x26])[v]
                else:
                    col = io[0x27 + i] if d[y * 3 + x // 8] & 0x80 >> x % 8 else None
                if col is not None: px[32 + io[i * 2] - 24 + x, 35 + io[i * 2 + 1] - 50 + y] = G.PAL[col & 15]
    im.resize((768, 544), 0).save(sys.argv[4]); sys.exit()
import ucisim, ref2600
sd, prg, rom, out = sys.argv[1:5]; lim = int(sys.argv[5]) if len(sys.argv) > 5 else 60_000_000
lbl = {l.split('=')[0].strip(): int(l.split('=')[1].split(';')[0].strip().lstrip('$'), 16)
       for l in open(os.path.join(H, '..', 'build', 'loader', 'loader.lbl')) if '= $' in l.replace('\t', ' ')}
mem, cpu = ucisim.run_loader(prg, sd, [], lim, stop_pc=lbl['bootend'])
print(f"{cpu.processorCycles / 1e6:.1f}M cycles, {'at bootend' if cpu.pc == lbl['bootend'] else 'waiting'}")
print(ucisim.screen(mem))
open(out + '.bin', 'wb').write(bytes(mem.ram[:0x800]) + bytes(mem.io))
subprocess.run(['python3', os.path.abspath(__file__), '--render', out + '.bin', rom, out], check=True)
