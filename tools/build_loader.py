"""C64U 2600 - builds c64u-2600.prg and the files next to it: MENU.OBJ, CONFIG.OBJ,
LOOK.OBJ (src/loader), ENGINE.OBJ and ENGINE2.OBJ (the engine images saved by
tools/engine.py, out/engine/v2.bin..., and engines/). Each .OBJ: a load address, the data, version, build.
by Chris Kewl
usage: build_loader.py OUTDIR
A test build: the startup screen says BUILD n and when it was made; n is kept
in build-number.txt (from 1 for each version). PUBLIC=1: a release, only when."""
import datetime
import os
import shutil
import subprocess
import sys
from zoneinfo import ZoneInfo

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import engine  # noqa: E402

ROOT = os.path.join(HERE, '..')
B = os.path.join(ROOT, 'build', 'loader')
os.makedirs(B, exist_ok=True)
for f in ('loader.asm', 'lzdec.asm', 'ui.asm', 'wait.asm', 'gui.asm', 'gui2.asm', 'gui3.asm', 'gui4.asm', 'gui5.asm', 'gui6.asm', 'gui7.asm', 'qrbase.asm', 'look.asm', 'bodies.asm', 'ck.ct', 'shots.asm', 'screens.asm', 'logo.asm', 'startup.asm'):
    shutil.copy(os.path.join(ROOT, 'src', 'loader', f), B)
shutil.copy(os.path.join(ROOT, 'tools', 'fonts', 'ck.fnt'), B)
public = os.environ.get('PUBLIC') == '1'
nfile = os.path.join(ROOT, 'build-number.txt')
number = int(open(nfile).read()) + (not public) if os.path.exists(nfile) else 1
made = datetime.datetime.now(ZoneInfo('America/Chicago')).strftime('%Y-%m-%d %H:%M')
VERTAG = 20                      # the version in the .OBJ files' last two bytes, then the build: v0.2 = 20
ENG = []
for v in engine.IN_LOADER + engine.IN_LOADER2:
    base = engine.load_base(v)
    if base is None:
        raise SystemExit(f'build_loader: no engine image v{v}: build the reference games first')
    ENG.append(engine.base_chunks(base))
    print(f'engine v{v}: {len(ENG[-1])} bytes')
N1 = len(engine.IN_LOADER)
eng, eng2 = b''.join(ENG[:N1]), b''.join(ENG[N1:])
for e in eng, eng2:
    if len(e) > 65500:
        raise SystemExit(f'build_loader: the engines need {len(e)} bytes, more than an REU bank')
with open(os.path.join(B, 'build.asm'), 'w') as f:
    f.write(f'PUBLIC  = {int(public)}\nBUILDNO = {number}\nVERTAG  = {VERTAG}\n' + ''.join(f'BASE{i}   = {sum(len(x) for x in ENG[N1 * (i >= N1):i])}\n' for i in range(len(ENG))) + f'ENGLEN  = {len(eng)}\nENGLEN2 = {len(eng2)}\nENG2    = {N1}\n')
with open(os.path.join(B, 'buildtext.asm'), 'w') as f:
    f.write(f't_build !scr "{"" if public else f"build {number} "}{made}", 0\n')
with open(os.path.join(B, 'buildtext2.asm'), 'w') as f:          # (the screensaver's copies of both)
    f.write(f'        !scr "{"" if public else f"build {number} "}{made}", 0\n')
open(os.path.join(B, 'logo2.asm'), 'w').write(open(os.path.join(B, 'logo.asm')).read().replace('logo\n', 'logo2\n', 1))
with open(os.path.join(B, 'buildmade.asm'), 'w') as f:
    f.write(f't_made  !text "{made}", 0\n')
subprocess.run(['acme', '-l', 'loader.lbl', 'loader.asm'], cwd=B, check=True)
lbl = {}
for line in open(os.path.join(B, 'loader.lbl')):
    k, _, v = line.partition('=')
    v = v.split(';')[0].strip()
    lbl[k.strip()] = int(v[1:], 16) if v.startswith('$') else None
img = open(os.path.join(B, 'c64u-2600.prg'), 'rb').read()[2:]        # one assembly, from $0801: cut into the files


def cut(a, b):
    return img[a - 0x0801:b - 0x0801]


n = lbl['BOOTEND'] - lbl['BOOTAT']
tail = bytes([VERTAG, number & 255])
m = lbl['OVLEND'] - lbl['OVL']


def obj(at, d):
    """load address, data, two check bytes, version, build: the sum of all bytes after the address and the sum
    of those sums both end at 0 (startup.asm: psum)"""
    for c in range(65536):
        s1, s2 = base_sums(d)
        for b in (c & 255, c >> 8) + tuple(tail):
            s1 = (s1 + b) & 255
            s2 = (s2 + s1) & 255
        if not s1 | s2:
            return bytes([at & 255, at >> 8]) + d + bytes([c & 255, c >> 8]) + tail


SUMS = {}


def base_sums(d):
    if d not in SUMS:
        s1 = s2 = 0
        for b in d:
            s1 = (s1 + b) & 255
            s2 = (s2 + s1) & 255
        SUMS[d] = s1, s2
    return SUMS[d]


parts = {'c64u-2600.prg': b'\x01\x08' + cut(0x0801, lbl['MENUAT']) + cut(lbl['bootsrc'], lbl['bootsrc'] + n),
         'MENU.OBJ': obj(lbl['MENUAT'], cut(lbl['MENUAT'], lbl['MENUEND'])),
         'CONFIG.OBJ': obj(lbl['OVL'], cut(lbl['ovsrc'], lbl['ovsrc'] + m)),
         'LOOK.OBJ': obj(lbl['OVL'], cut(lbl['lksrc'], lbl['lksrc'] + lbl['LKEND'] - lbl['OVL'])),
         'ENGINE.OBJ': obj(0, eng), 'ENGINE2.OBJ': obj(0, eng2)}
out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'out', 'c64u-2600')
os.makedirs(out, exist_ok=True)
for name, d in parts.items():
    open(os.path.join(out, name), 'wb').write(d)
open(nfile, 'w').write(f'{number}\n')
print('built', out, ', '.join(f'{k} {len(d)}' for k, d in parts.items()))
