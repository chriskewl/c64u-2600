"""Strike Zone: a whole game of bowling (1 or 2 players) on the reference
2600, played by a simple bot that watches the game's RAM (start screens,
aim, approach, shot meter, roll). Writes the inputs it gave, one
[SWCHA, SWCHB, INPT4, INPT5] per frame (OUT.plan.json, for stellacmp.py's
PLAN), and the RAM each frame (OUT.ram).
RAM: $8f screen (3 = playing), $88 players-1, $8b player up, $82 frame,
$81 ball, $cb throw state (0 = aiming), $a4-$ad pins.
usage: bowlbot.py NPLAYERS FRAMES SEED OUT
by Chris Kewl"""
import sys, json, random
import os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ref2600, tia
NP, NF, SEED, OUT = int(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
rom = open(os.environ.get('ROM', '/home/claude/sz/in/sz.bin'), 'rb').read()
rng = random.Random(SEED)
mem = ref2600.Mem(rom); mem.lpf = int(os.environ.get('LPF', '262')); mem.coll = tia.Collisions(int(os.environ.get('TOPLINE', '44')))
plan = []; rams = []
st = {'phase': 'title', 't': 0, 'wait': 0, 'fireat': 0, 'aim': 0}
def decide(f):
    r = mem.ram
    if f < 60: return (0xFF, 0x0B, 0x80, 0x80)
    if r[0x0f] != 3:
        if r[0x0f] == 2 and r[0x08] != NP - 1:
            return (0xDF, 0x0B, 0x80, 0x80)                     # down: players
        return (0xFF, 0x0B, 0x00 if f % 16 < 4 else 0x80, 0x80)  # fire pulses
    p = r[0x0b]; cb = r[0x4b]
    s = st
    if s['phase'] == 'idle':
        if cb == 0:
            s['phase'] = 'aim'; s['t'] = f; s['aim'] = rng.choice([0, 0, 0, 1, 2]) * rng.randrange(0, 20)
            s['dir'] = rng.choice(['L', 'R'])
        return (0xFF, 0x0B, 0x80, 0x80)
    if s['phase'] == 'title':
        s['phase'] = 'idle'; return (0xFF, 0x0B, 0x80, 0x80)
    if s['phase'] == 'aim':
        k = f - s['t']
        if k < 30: return (0xFF, 0x0B, 0x80, 0x80)
        if k < 30 + s['aim']:
            d = {'L': (0x40, 0x04), 'R': (0x80, 0x08)}[s['dir']][p]
            return (0xFF ^ d, 0x0B, 0x80, 0x80)
        if cb == 0:
            d = (0x10, 0x01)[p]
            return (0xFF ^ d, 0x0B, 0x80, 0x80)
        s['phase'] = 'meter'; s['t'] = f; s['fireat'] = rng.randrange(25, 90)
        return (0xFF, 0x0B, 0x80, 0x80)
    if s['phase'] == 'meter':
        k = f - s['t']
        if s['fireat'] <= k < s['fireat'] + 4:
            return (0xFF, 0x0B, 0x00, 0x80) if p == 0 else (0xFF, 0x0B, 0x80, 0x00)
        if k >= s['fireat'] + 4:
            s['phase'] = 'roll'; s['t'] = f
        return (0xFF, 0x0B, 0x80, 0x80)
    if s['phase'] == 'roll':
        if cb == 0 and f - s['t'] > 20:
            s['phase'] = 'aim'; s['t'] = f; s['aim'] = rng.choice([0, 0, 0, 1, 2]) * rng.randrange(0, 20)
            s['dir'] = rng.choice(['L', 'R'])
        return (0xFF, 0x0B, 0x80, 0x80)
cur = [-1, None]
def script(f):
    if f != cur[0]:
        cur[0] = f
        while len(rams) <= f:
            rams.append(bytes(mem.ram))
        cur[1] = decide(f)
        while len(plan) <= f:
            plan.append(list(cur[1]))
    return cur[1]
mem.script = script
cpu = ref2600.CPU(memory=mem); mem.cpu = cpu; cpu.cur_cycles = 0; cpu.reset()
cpu.pc = rom[0xFFC] | rom[0xFFD] << 8; cpu.processorCycles = 0
end = 76 * mem.lpf * (NF + 1)
while cpu.processorCycles < end:
    cpu.step()
    if mem.wsync:
        mem.wsync = False
        cpu.processorCycles = ((cpu.processorCycles - 1) // 76 + 1) * 76
    if len(mem.log) > 5000:
        del mem.log[:]
json.dump(plan, open(OUT + '.plan.json', 'w'))
open(OUT + '.ram', 'wb').write(b''.join(rams))
print('frames', len(rams))
