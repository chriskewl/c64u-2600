"""Pixel check for a bank-switched (F4, 32K) game: runs m3.bin (translated
bank 0 + interpreter) in a flat 64K memory with an REU and compares each
picture with the 2600 reference model.
usage (in build/check-NAME): m3test.py FRAMES [SEED]
env: REGION, LPF, TOPLINE, ROM (the 32K image), M3BIN, M3LBL, SKIPTEST,
NOREF (no picture check), SCRIPTJSON (inputs per frame), RAMDUMP (RAM per frame),
VSYNCIN=1000 (inputs change at the game's own frame starts, as in Stella),
PROFILE=1 (C64 time by routine; redrawn lines that came out the same),
HOTLOG (interpreted 2600 instructions, for tools/native.py), READLOG"""
import os, sys, re, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, '..', 'tools'))
import ref2600, tia, palette, scripts

NF = int(sys.argv[1]); SEED = int(sys.argv[2]) if len(sys.argv) > 2 else 0
script = scripts.make(SEED) if SEED else None
if os.environ.get('SCRIPTJSON'):
    import json
    _plan = json.load(open(os.environ['SCRIPTJSON']))
    script = lambda f: tuple(_plan[f]) if f < len(_plan) else tuple(_plan[-1])
RAMDUMP = open(os.environ['RAMDUMP'], 'wb') if os.environ.get('RAMDUMP') else None
L = {}
for line in open(os.environ.get('M3LBL', 'm3.lbl')):
    m = re.match(r'\s*\.?(\w+)\s*=\s*\$([0-9a-fA-F]+)', line)
    if m: L[m.group(1)] = int(m.group(2), 16)


class Flat:
    """64K RAM; writes to $df01 run an REU transfer"""
    def __init__(self):
        self.ram = bytearray(65536)
        self.reu = bytearray(1 << 19)
        self.loads = 0
        self.reg = {x: 0 for x in range(0xDF00, 0xDF0B)}
    def __getitem__(self, a):
        return self.ram[a]
    def __setitem__(self, a, v):
        if 0xDF00 <= a <= 0xDF0A:          # (the REU's registers; a bank's image is in the RAM under them)
            self.reg[a] = v
        else:
            self.ram[a] = v
        if a == 0xDF01 and v & 0x80:
            r = self.reg
            c = r[0xDF02] | r[0xDF03] << 8
            e = r[0xDF04] | r[0xDF05] << 8 | r[0xDF06] << 16
            n = (r[0xDF07] | r[0xDF08] << 8) or 0x10000
            if v & 3 == 1:
                self.ram[c:c + n] = self.reu[e:e + n]
                self.loads += 1
            elif v & 3 == 0:
                self.reu[e:e + n] = self.ram[c:c + n]


READLOG = os.environ.get('READLOG')     # file: bank 0 image addresses read as data
if READLOG:
    class Flat(Flat):
        rd = set()
        def __getitem__(self, a):
            if 0x1000 <= a < 0x2000:
                self.rd.add(a)
            return self.ram[a]
mem = Flat()
HOTLOG = os.environ.get('HOTLOG')       # file: interpreted instructions (bank, 2600 address, count)
HOT = {}
PROFILE = bool(os.environ.get('PROFILE'))
PROF = {}; PK = {}
VSYNCIN = int(os.environ.get('VSYNCIN', '0'))   # 1000 + frame offset: inputs by the game's frames
IDEC, IBANK, IPC = L.get("idec"), L.get("ibank"), L.get("ipc")
img = open(os.environ.get('M3BIN', 'm3.bin'), 'rb').read()
mem.ram[0x1000:0x1000 + len(img)] = img
resio = open('resio.bin', 'rb').read()
mem.ram[0xD000:0xD000 + len(resio)] = resio
reu = open('reu.bin', 'rb').read()
mem.reu[0:len(reu)] = reu
cpu = ref2600.CPU(memory=mem); cpu.cur_cycles = 0; cpu.pc = L['rt_start']
REGION = os.environ.get('REGION', 'pal'); LPF = int(os.environ.get('LPF', '262'))
TOP = int(os.environ.get('TOPLINE', '44'))
pal = palette.c64_table(REGION)
NOREF = os.environ.get('NOREF')          # no picture check: only run (for RAMDUMP)
if not NOREF:
    log = ref2600.run(open(os.environ['ROM'], 'rb').read(), 10**9, int(76 * LPF * (NF + 2) * 1.5),
                      script=script, lpf=LPF, coll_top=TOP if os.environ.get('COLL') else None)
    frames = tia.render(log)


FO = 0; ROLL = False


def expect(fi):
    fi += FO
    e = [[0 if c is None else pal[c >> 1] for c in row] for row in frames[fi][TOP:TOP + 192]]
    return e + [[0] * 160] * (192 - len(e))


def imgnow():
    out = []
    for y in range(192):
        row = []
        for c in range(80):
            b = mem.ram[0x8000 + c * 256 + y]; row += [b & 15, b >> 4]
        out.append(row)
    return out


LINE0 = int(os.environ.get('LINE0', '0'), 0); shifted = False
j = 0; prev = None; t0 = time.time(); lastf = -1; cyc = []; fstart = None
bad_total = 0; checked = 0; nbad = 0
inint = 0; steps = 0
while j < NF:
    if script:
        line = mem.ram[8] | mem.ram[9] << 8 | mem.ram[10] << 16
        f = ((line - LINE0) & 0xFFFFFF) // LPF if LINE0 else line // LPF
        if VSYNCIN:                       # inputs change at the game's own frame starts (as Stella)
            f = max(0, j + VSYNCIN - 1000)
        if f != lastf:
            lastf = f; v = script(f); mem.ram[0x24], mem.ram[0x25], mem.ram[0x26] = v[:3]
            if len(v) > 3: mem.ram[L['inpt5']] = v[3]        # right controller's fire
    pc = cpu.pc
    if L['ienter'] <= pc < L['iwbank']:
        inint += 1
    if PROFILE:
        _pc, _c0 = cpu.pc, cpu.processorCycles
        if _pc == L['pack']:            # a redrawn line: was it the same as before?
            y = cpu.y
            same = all(mem.ram[0x2c0 + c] == mem.ram[0x8000 + c * 256 + y] for c in range(80))
            PK[same] = PK.get(same, 0) + 1
    if HOTLOG and cpu.pc == IDEC:
        k = (mem.ram[IBANK], mem.ram[IPC] | mem.ram[IPC + 1] << 8)
        HOT[k] = HOT.get(k, 0) + 1
    cpu.step(); steps += 1
    if PROFILE:
        PROF[_pc] = PROF.get(_pc, 0) + cpu.processorCycles - _c0
    if cpu.pc == L['rt_trap']:
        print('TRAP at 2600', hex(mem.ram[0x1a] << 8 | mem.ram[0x19]), 'bank', mem.ram[L['ibank']] if 'ibank' in L else '?',
              'line', mem.ram[8] | mem.ram[9] << 8)
        break
    fl = mem.ram[0x42] | mem.ram[0x43] << 8
    if fl == 1 and prev == 0:
        if j == 0 and LINE0 and not shifted:
            # start the 2600 clock near a high count (LINE0 env): the
            # runtime must keep time across its line counter's range
            shifted = True
            v = ((mem.ram[8] | mem.ram[9] << 8 | mem.ram[10] << 16) + LINE0) & 0xFFFFFF
            tt = (int.from_bytes(bytes(mem.ram[0x0b:0x0f]), 'little') + LINE0 * 76) & 0xFFFFFFFF
            mem.ram[0x0b:0x0f] = tt.to_bytes(4, 'little')
            mem.ram[8] = v & 255; mem.ram[9] = v >> 8 & 255; mem.ram[10] = v >> 16 & 255
        j += 1
        if RAMDUMP:                                   # the 2600's RAM at each frame start
            RAMDUMP.write(bytes(mem.ram[0x80:0x100])); RAMDUMP.flush()
        if fstart is not None: cyc.append(cpu.processorCycles - fstart)
        fstart = cpu.processorCycles
        drawn = mem.ram[L['rskip']] == 0x80 or not os.environ.get('SKIPTEST')
        if not NOREF and j - 2 + FO >= len(frames) - 1:
            break                                     # (the reference didn't run any longer)
        if j >= 2 and drawn and not NOREF:
            got = imgnow(); exp = expect(j - 2)
            bad = sum(1 for y in range(192) for x in range(160) if got[y][x] != exp[y][x])
            if bad and len(frames[j - 2 + FO]) < 150:         # VSYNCs all over the place (the picture rolls on a TV too)
                ROLL = True; exp = got; bad = 0
            near = sorted(range(-25, 26), key=abs)[1:] if ROLL else (1, -1, 2, -2, 3)
            for d in near if bad else ():        # (two VSYNCs close together can be counted another way)
                if 0 <= j - 2 + FO + d < len(frames) and expect(j - 2 + d) == got:
                    FO += d; bad = 0; exp = got
                    break
            badl = [y for y in range(192) if got[y] != exp[y]]
            checked += 1; bad_total += bad
            if bad:
                nbad += 1
                print([(y,x,got[y][x],exp[y][x]) for y in range(192) for x in range(160) if got[y][x]!=exp[y][x]][:30])
                L1=[e for e in log if e[2]==0 and e[3]&2 and 1]
                if nbad <= 12: print('frame', j - 2, 'bad pixels', bad, 'lines', badl[:10])
    prev = fl
print('line now', hex(mem.ram[8] | mem.ram[9] << 8 | mem.ram[10] << 16), 'shifted', shifted)
print(f'checked {checked} frames, bad pixels {bad_total} in {nbad} frames; window loads {mem.loads}; '
      f'interpreter {100 * inint // max(1, steps)}% of steps; C64 cycles per 2600 frame avg '
      f'{sum(cyc[2:]) // max(1, len(cyc[2:]))}; {time.time() - t0:.0f}s')
if READLOG:
    open(READLOG, 'w').write(' '.join('%04x' % a for a in sorted(mem.rd)) + '\n')
if HOTLOG:
    with open(HOTLOG, 'w') as f:
        for (b, p), c in sorted(HOT.items()):
            f.write(f'{b} {p:04x} {c}\n')
if PROFILE:
    import bisect
    labs = sorted((v, k) for k, v in L.items() if 0x3000 <= v < 0x10000 and not re.match(r'(L_|T_|IOS_|rh_)', k))
    vals = [v for v, k in labs]
    tot = sum(PROF.values()) or 1
    agg = {}
    for a, c in PROF.items():
        i = bisect.bisect_right(vals, a) - 1
        n = labs[i][1] if i >= 0 else '?'
        agg[n] = agg.get(n, 0) + c
    for k, c in sorted(agg.items(), key=lambda x: -x[1])[:40]:
        print(f'{k:20s} {100 * c / tot:5.1f}%')
    for g, (a, b) in {'runtime': (0x3000, L['rinit']), 'render': (L['rinit'], L['rebase']),
                      'interp': (L.get('ienter', 0), L['game_reset'] - 0x200),
                      'game+banks': (L['game_reset'] - 0x200, 0x8000)}.items():
        print(f'{g:12s} {100 * sum(c for p, c in PROF.items() if a <= p < b) / tot:5.1f}%')
    print(f'{"below $3000":12s} {100 * sum(c for p, c in PROF.items() if p < 0x3000) / tot:5.1f}%')
    print('redrawn lines: same as before', PK.get(True, 0), 'changed', PK.get(False, 0))
