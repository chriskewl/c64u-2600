"""Screenshots and the picture viewer, in the simulator (turbo, raster
interrupt): loader -> game N, F7 twice, <- back (the loader writes the two
.fpi files to screenshots/), then F5 SHOTS on the game page: the engine shows
the game's pictures and the screenshots, joystick right steps through them,
<- goes back to the game page. Checks every picture against what it should be.
usage: shotstest.py SDDIR N BUILDDIR GAME.C26
by Chris Kewl"""
import os, sys, glob, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'tools'))
import c64sim, ucisim, engine, ref2600, c26
c64sim.C64Mem.TURBO = True
sd, n, bdir, c26file = sys.argv[1], int(sys.argv[2]), sys.argv[3], sys.argv[4]
prg = os.environ.get('LOADER', os.path.join(sd, 'c64u-2600', 'c64u-2600.prg'))
L = engine.labels(os.path.join(bdir, 'game.lbl'))
shots_dir = [p for p in glob.glob(os.path.join(sd, '**', 'screenshots'), recursive=True)][0]
for f in glob.glob(os.path.join(shots_dir, '*.FPI')):
    os.remove(f)
mem = ucisim.UCIMem(sd)
d = open(prg, 'rb').read(); la = d[0] | d[1] << 8
mem.ram[la:la + len(d) - 2] = d[2:]
cpu = ref2600.CPU(memory=mem); mem.cpu = cpu; cpu.cur_cycles = 0; cpu.pc = 0x080D; cpu.sp = 0xff
t0 = time.time()
fails = []


def run(until, maxc, every=1):
    end = cpu.processorCycles + maxc
    nxt = 0
    while cpu.processorCycles < end:
        if every == 1 or cpu.processorCycles >= nxt:
            if until():
                return True
            nxt = cpu.processorCycles + every
        c64sim.step_irq(mem, cpu); cpu.step()
    return False


def tap(key, c=8_000_000):
    mem.keys.add(key); run(lambda: False, c); mem.keys.discard(key); run(lambda: False, c)


def img():
    """the picture on screen: 80 columns x 192 (engine order)"""
    return bytes(mem.ram[0x8000 + c * 256 + r] for c in range(80) for r in range(192))


def check(what, ok):
    print(('ok   ' if ok else 'FAIL ') + what, flush=True)
    if not ok:
        fails.append(what)


want = bytes(engine.image(open(os.path.join(bdir, 'game.prg'), 'rb').read())[0x0801:0xD000])
run(lambda: False, 40_000_000)
for i in range(n):
    tap((0, 7))
tap((0, 1), 8_000_000)                                   # RETURN: the game page
print(ucisim.screen(mem).split('\n')[23:25])
mem.keys.add((0, 1))                                     # RETURN: play
run(lambda: cpu.pc == 0x080D and bytes(mem.ram[0x0801:0x0810]) == want[0:15], 900_000_000)
mem.keys.discard((0, 1))
check('game started', run(lambda: cpu.pc == L['game_reset'], 200_000_000))
run(lambda: False, 150_000_000)
taken = []
for k in range(2):                                       # F7 twice
    mem.keys.add((0, 3))
    run(lambda: mem.ram[L['fromldr'] + 6] == k + 1, 20_000_000)
    pic = img()
    run(lambda: False, 2_000_000)
    mem.keys.discard((0, 3))
    check(f'screenshot {k + 1} taken', mem.ram[L['fromldr'] + 6] == k + 1)
    slot = 0x200000 + k * 0x8000
    got = bytes(mem.reu[slot + c * 256 + r] for c in range(80) for r in range(192))
    check(f'screenshot {k + 1} in the REU is the picture', got == pic)
    taken.append(pic)
    run(lambda: False, 60_000_000)
mem.keys.add((7, 1))                                     # <-: back, the shots saved
back = run(lambda: cpu.pc == 0x0810, 100_000_000)
mem.keys.discard((7, 1))
check('back at the loader', back)
run(lambda: False, 120_000_000)
files = sorted(os.listdir(shots_dir))
print('screenshots/:', files, f'{time.time() - t0:.0f}s')
base = os.path.basename(c26file).rsplit('.', 1)[0]
for k, pic in enumerate(taken):
    p = os.path.join(shots_dir, f'{base[:16 - len(str(k + 1))]}{k + 1}.FPI')
    ok = os.path.exists(p)
    check(f'{os.path.basename(p)} written', ok)
    if ok:
        b = open(p, 'rb').read()
        check(f'{os.path.basename(p)}: 16 + 49152 bytes, FPIC', len(b) == 16 + 49152 and b[:4] == b'FPIC')
        px = b[16:]
        same = all(px[(32 + r) * 192 + 16 + 2 * c] == (pic[c * 192 + r] & 15) * 0x11 and
                   px[(32 + r) * 192 + 17 + 2 * c] == (pic[c * 192 + r] >> 4) * 0x11
                   for c in range(80) for r in range(192))
        check(f'{os.path.basename(p)} is the picture', same)
check('the shot count is back to 0', mem.reu[0xd80006] == 0)

# F5 SHOTS: the game's pictures, then the two screenshots
h, secs = c26.parse(open(c26file, 'rb').read())
gp = c26.pictures(h, c26.section(h, secs, 'P')) if 'P' in secs else []
pics = [bytes(((p[r * 80 + c] >> 4) | (p[r * 80 + c] << 4)) & 0xFF for c in range(80) for r in range(192)) for p in gp]
pics += taken
run(lambda: False, 30_000_000)
for i in range(n):
    tap((0, 7))
tap((0, 1), 8_000_000)                                   # the game page
print(ucisim.screen(mem).split('\n')[23:25])
mem.keys.add((1, 6) if False else (0, 6))                # F5
run(lambda: cpu.pc == 0x080D, 900_000_000)
mem.keys.discard((0, 6))
if os.environ.get('DEBUG2'):
    run(lambda: img() == pics[0], 400_000_000, 500_000)
    c0 = cpu.processorCycles
    for i in range(60):
        if i == 10: mem.joy2 = 0xF7
        if i == 40: mem.joy2 = 0xFF
        run(lambda: False, 300_000)
        print(f'  {(cpu.processorCycles - c0)/1e6:5.1f}M joy {mem.ram[L["joy"]]:02x} vcur {mem.ram[L["vcur"]]} pc {cpu.pc:04x} msgt {mem.ram[L["msgt"]]}')
    sys.exit()
for k, pic in enumerate(pics):
    if os.environ.get('DEBUG'):
        sl = 0x100000 + k * 0x8000
        got = bytes(mem.reu[sl + c * 256 + r] for c in range(80) for r in range(192))
        print('  slot', k, 'matches', got == pic, sum(a != b for a, b in zip(got, pic)))
    ok = run(lambda: img() == pic, 400_000_000 if k == 0 else 60_000_000, 500_000)
    check(f'viewer picture {k + 1} of {len(pics)} on screen', ok)
    run(lambda: False, 4_000_000)                        # (it waits for a key after drawing)
    if os.environ.get('PNGDIR'):                         # the screen (picture + text rows)
        open(os.path.join(os.environ['PNGDIR'], f'view{k + 1}.bin'), 'wb').write(
            bytes(mem.ram[0x8000 + c * 256 + r] for r in range(208) for c in range(80)))
    how = ['joy', (0, 2), (5, 0), (0, 5), 'fire', (0, 7)][k % 6]   # right, CRSR right, +, F3, fire, CRSR down
    if how == 'joy':
        mem.joy2 = 0xF7
    elif how == 'fire':
        mem.joy2 = 0xEF
    else:
        mem.keys.add(how)
    run(lambda: False, 6_000_000)
    mem.keys.discard(how) if how not in ('joy', 'fire') else None
    if os.environ.get('DEBUG'):
        cur = img()
        print('  img is slot', [j for j, q in enumerate(pics) if q == cur], 'diff to next', sum(a != b for a, b in zip(cur, pics[(k + 1) % len(pics)])))
        print('  joy', hex(mem.ram[L['joy']]), 'vcur', mem.ram[L['vcur']], 'pc', hex(cpu.pc), 'swchb', hex(mem.ram[0x25]))
    mem.joy2 = 0xFF
    run(lambda: False, 6_000_000)
for k, how in enumerate([(5, 3), ((0, 2), (1, 7)), ((0, 7), (6, 4)), (0, 4), 'joy']):  # back: -, CRSR left, up, F1, left
    want_pic = pics[(-1 - k) % len(pics)]
    keys = how if isinstance(how, tuple) and isinstance(how[0], tuple) else ((how,) if how != 'joy' else ())
    if how == 'joy':
        mem.joy2 = 0xFB
    for kk in keys:
        mem.keys.add(kk)
    run(lambda: False, 6_000_000)
    for kk in keys:
        mem.keys.discard(kk)
    mem.joy2 = 0xFF
    check(f'back a picture with {how}', run(lambda: img() == want_pic, 60_000_000, 500_000))
    run(lambda: False, 4_000_000)
mem.keys.add((7, 1))                                     # <-: back to the game page
back = run(lambda: cpu.pc == 0x0810, 100_000_000)
mem.keys.discard((7, 1))
run(lambda: False, 60_000_000)
check('back from the viewer', back)
print('\n'.join(ucisim.screen(mem).split('\n')[0:3]))
print('FAILED:' if fails else 'all passed', fails, f'{time.time() - t0:.0f}s')
