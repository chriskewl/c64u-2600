"""Loader -> game -> <- back to the loader -> the game again, in the
simulator (turbo, raster interrupt). usage: roundtrip.py SDDIR N BUILDDIR"""
import os, sys, re, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'tools'))
import c64sim, ucisim, engine, ref2600
c64sim.C64Mem.TURBO = True
sd, n, bdir = sys.argv[1], int(sys.argv[2]), sys.argv[3]
prg = os.environ.get('LOADER', os.path.join(sd, 'c64u-2600', 'c64u-2600.prg'))
L = engine.labels(os.path.join(bdir, 'game.lbl'))
mem = ucisim.UCIMem(sd)
d = open(prg, 'rb').read(); la = d[0] | d[1] << 8
mem.ram[la:la + len(d) - 2] = d[2:]
cpu = ref2600.CPU(memory=mem); mem.cpu = cpu; cpu.cur_cycles = 0; cpu.pc = 0x080D; cpu.sp = 0xff
t0 = time.time()
def run(until, maxc):
    end = cpu.processorCycles + maxc
    while cpu.processorCycles < end:
        if mem.ram[1] & 7 == 7 and cpu.pc == 0xffd2:
            cpu.pc = (mem.ram[0x101 + cpu.sp] | mem.ram[0x102 + cpu.sp] << 8) + 1; cpu.sp = (cpu.sp + 2) & 255; continue
        if until(): return True
        c64sim.step_irq(mem, cpu); cpu.step()
    return False
def tap(key, c=8_000_000):
    mem.keys.add(key); run(lambda: False, c); mem.keys.discard(key); run(lambda: False, c)
def at_menu(): return cpu.pc == 0x080D + 0 and False
want = bytes(engine.image(open(os.path.join(bdir, 'game.prg'), 'rb').read())[0x0801:0xD000])
for rnd in range(2):
    run(lambda: False, 200_000_000 if rnd == 0 else 20_000_000)
    print(ucisim.screen(mem).split('\n')[0:6])
    for i in range(n): tap((0, 7))
    tap((0, 1), 8_000_000)                               # RETURN: the game page
    mem.keys.add((0, 1))                                 # RETURN again: play
    ok = run(lambda: cpu.pc == 0x080D and mem.ram[0x0801:0x0810] == want[0:15], 900_000_000)
    mem.keys.discard((0, 1))
    print('round', rnd, 'game started:', ok, 'memory matches:', bytes(mem.ram[0x0801:0xD000]) == want, f'{time.time()-t0:.0f}s', flush=True)
    started = run(lambda: cpu.pc == L['game_reset'], 200_000_000)
    run(lambda: False, 150_000_000)
    fr = mem.ram[L['frames2']] | mem.ram[L['frames2'] + 1] << 8
    print('  game running: reset', started, 'frames', fr, 'from loader', bytes(mem.ram[L['fromldr']:L['fromldr'] + 3]), flush=True)
    mem.keys.add((7, 1))                                 # <-
    back = run(lambda: cpu.pc == 0x0810, 100_000_000)
    mem.keys.discard((7, 1))
    print('  back at the loader:', back, f'{time.time()-t0:.0f}s', flush=True)
run(lambda: False, 30_000_000)
print(ucisim.screen(mem))
