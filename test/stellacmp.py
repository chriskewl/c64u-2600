"""Strike Zone (or any game) in Stella and in our engine with the same inputs:
the 2600's RAM frame by frame, side by side, and where they part.

usage: stellacmp.py ROM BUILDDIR FRAMES [SEED]   (needs stella, xvfb-run, pypy3)
env PLAN=file.json: the inputs from a file instead, one [SWCHA, SWCHB, INPT4
(, INPT5)] per frame (test/bowlbot.py writes one: a whole game of bowling).
Inputs: nothing for 60 frames, fire held for 5 (start), then a random
direction and fire every 12 frames (as scripts.py, with fire for reset).
Stella runs in its debugger: each frame the joystick is set, one frame is
run and RAM $80-$ff is dumped. Our side: test/m3test.py (the converted code
and the interpreter, as on the C64) with SCRIPTJSON / RAMDUMP.
by Chris Kewl
"""
import glob
import json
import os
import random
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
rom, bdir, nf = sys.argv[1], sys.argv[2], int(sys.argv[3])
seed = int(sys.argv[4]) if len(sys.argv) > 4 else 7
work = '/tmp/stellacmp'
os.makedirs(work, exist_ok=True)

rng = random.Random(seed)
dirs = [0xFF, 0xEF, 0xDF, 0xBF, 0x7F, 0xFF]          # none, up, down, left, right (P0: bits 4-7)
plan = []
blk = None
for f in range(nf + 10):
    if f < 60:
        plan.append((0xFF, 0x0B, 0x80))
    elif f < 65:
        plan.append((0xFF, 0x0B, 0x00))              # fire: start
    else:
        if f % 12 == 0 or blk is None:
            blk = (rng.choice(dirs), 0x00 if rng.random() < 0.3 else 0x80)
        plan.append((blk[0], 0x0B, blk[1]))
if os.environ.get('PLAN'):
    plan = json.load(open(os.environ['PLAN']))
    nf = min(nf, len(plan))
json.dump(plan, open(f'{work}/plan.json', 'w'))

# Stella
cmds = []
last = None
for f in range(nf):
    a, b, c = plan[f][:3]
    d = plan[f][3] if len(plan[f]) > 3 else 0x80
    st = (a & 0x10 == 0, a & 0x20 == 0, a & 0x40 == 0, a & 0x80 == 0, c & 0x80 == 0,
          a & 0x01 == 0, a & 0x02 == 0, a & 0x04 == 0, a & 0x08 == 0, d & 0x80 == 0)
    if st != last:
        for name, v in zip(('joy0Up', 'joy0Down', 'joy0Left', 'joy0Right', 'joy0Fire',
                            'joy1Up', 'joy1Down', 'joy1Left', 'joy1Right', 'joy1Fire'), st):
            cmds.append(f'{name} {int(not v)}')   # (Stella: the pin's level, 0 = pressed)
        last = st
    cmds += ['frame 1', 'dump 80 ff 1']
cmds.append('exitRom')
cfg = os.path.expanduser('~/.config/stella')
os.makedirs(cfg, exist_ok=True)
open(os.path.join(cfg, 'autoexec.script'), 'w').write('\n'.join(cmds) + '\n')
for d in glob.glob(os.path.expanduser('~/*_dbg_*.dump')):
    os.remove(d)
subprocess.run(['xvfb-run', '-a', 'stella', '-debug', '-audio.enabled', '0', '-plr.ramrandom', '0',
                '-plr.tiarandom', '0', '-plr.bankrandom', '0', os.path.abspath(rom)],
               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3000)
os.remove(os.path.join(cfg, 'autoexec.script'))
dumps = sorted(glob.glob(os.path.expanduser('~/*_dbg_*.dump')), key=lambda p: (os.path.getmtime(p), p))
stella = []
for p in dumps:
    b = bytearray()
    for line in open(p):
        if ':' in line:
            b += bytes(int(x, 16) for x in line.split(':', 1)[1].replace('-', ' ').split())
    stella.append(bytes(b))
open(f'{work}/stella.bin', 'wb').write(b''.join(stella))
print(f'stella: {len(stella)} frames', flush=True)

# ours
env = dict(os.environ, NOREF='1', SCRIPTJSON=f'{work}/plan.json', RAMDUMP=f'{work}/ours.bin', ROM=os.path.abspath(rom))
subprocess.run(['pypy3', os.path.join(HERE, 'm3test.py'), str(nf), '0'], cwd=bdir, env=env,
               stdout=subprocess.DEVNULL)
d = open(f'{work}/ours.bin', 'rb').read()
ours = [d[i:i + 128] for i in range(0, len(d), 128)]
print(f'ours: {len(ours)} frames', flush=True)

def same_ram(a, b):
    """equal, but for return addresses on the stack: our engine's 2600 code
    pushes the $fxxx mirror of a bank's address where the 2600 has $1xxx"""
    return all(x == y or (x ^ y == 0xE0 and x >> 4 in (1, 15)) for x, y in zip(a, b))


# line them up (the first frame each counts may differ by a frame or two)
best = None
for off in range(-4, 5):
    n = same = 0
    for i in range(60, 120):
        j = i + off
        if 0 <= j < len(ours) and i < len(stella):
            n += 1
            same += same_ram(ours[j], stella[i])
    if best is None or same > best[1]:
        best = (off, same, n)
off = best[0]
print(f'ours frame = stella frame {off:+d} ({best[1]} of {best[2]} frames identical at the start)')
first = None
for i in range(len(stella)):
    j = i + off
    if not 0 <= j < len(ours):
        continue
    if not same_ram(ours[j], stella[i]):
        diff = [(0x80 + k, stella[i][k], ours[j][k]) for k in range(128) if not same_ram([stella[i][k]], [ours[j][k]])]
        if first is None:
            first = i
        if i - first < 6:
            print(f'frame {i}: {len(diff)} bytes differ (address stella ours):',
                  ' '.join(f'{a:02x}:{x:02x}/{y:02x}' for a, x, y in diff[:12]))
same = sum(1 for i in range(len(stella)) if 0 <= i + off < len(ours) and same_ram(ours[i + off], stella[i]))
print(f'identical frames: {same} of {len(stella)}; first difference: frame {first}')
