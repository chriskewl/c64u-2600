"""Runs the loader in the simulator against a card folder (like the zip):
SD/c64u-2600/{c64u-2600.prg, games/*.C26}. Shows the list, picks game N
(0 = first), and checks that memory at the start jump is the game program.
usage: loadertest.py SDDIR N BUILDDIR"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'tools'))
import ucisim, engine

sd, n, bdir = sys.argv[1], int(sys.argv[2]), sys.argv[3]
prg = os.environ.get('LOADER', os.path.join(sd, 'c64u-2600', 'c64u-2600.prg'))
t0 = time.time()
acts = []
t = 30_000_000                       # list should be up by then
for i in range(n):                   # cursor down n times
    acts.append((t, lambda m: m.keys.add((0, 7))))
    acts.append((t + 400_000, lambda m: m.keys.discard((0, 7))))
    t += 2_000_000
acts.append((t, lambda m: m.keys.add((0, 1))))          # RETURN: the game page
acts.append((t + 400_000, lambda m: m.keys.discard((0, 1))))
t += 30_000_000
acts.append((t, lambda m: m.keys.add((0, 1))))          # RETURN: play
acts.append((t + 400_000, lambda m: m.keys.discard((0, 1))))
shown = {}
acts.append((t - 1, lambda m: shown.setdefault('list', ucisim.screen(m))))
mem, cpu = ucisim.run_loader(prg, sd, acts, max_cycles=t + 600_000_000, stop_pc=0x080D)
print(shown.get('list', ucisim.screen(mem)))
print('commands sent:', len(mem.log), [c[:2].hex() for c in mem.log[:12]])
print(f'stopped at ${cpu.pc:04x} after {cpu.processorCycles/1e6:.1f} M cycles ({time.time()-t0:.0f} s)')
if cpu.pc == 0x080D:
    full = engine.image(open(os.path.join(bdir, 'game.prg'), 'rb').read())
    got = bytes(mem.ram[0x0801:0xD000])
    want = bytes(full[0x0801:0xD000])
    bad = [i + 0x0801 for i in range(len(got)) if got[i] != want[i]]
    print('memory at the start matches the game program:', not bad, (len(bad), [hex(x) for x in bad[:8]]) if bad else '')
else:
    print(ucisim.screen(mem))
