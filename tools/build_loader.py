"""C64U 2600 Loader - builds c64u-2600.prg (src/loader) with the engine
images saved by tools/engine.py (out/engine/v0.bin, v1.bin).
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
for f in ('loader.asm', 'lzdec.asm', 'ui.asm', 'gui.asm', 'gui2.asm', 'gui3.asm', 'gui4.asm', 'bodies.asm', 'ck.ct', 'shots.asm', 'screens.asm', 'logo.asm', 'startup.asm'):
    shutil.copy(os.path.join(ROOT, 'src', 'loader', f), B)
shutil.copy(os.path.join(ROOT, 'tools', 'fonts', 'ck.fnt'), B)
public = os.environ.get('PUBLIC') == '1'
nfile = os.path.join(ROOT, 'build-number.txt')
number = int(open(nfile).read()) + (not public) if os.path.exists(nfile) else 1
made = datetime.datetime.now(ZoneInfo('America/Chicago')).strftime('%Y-%m-%d %H:%M')
# Until the engines are .OBJ files (stage 3) both don't fit next to the new menu: test
# builds leave v0 (single-bank games: Qb) out, and those games show gray. ENGINE0=1: in
engine0 = public or os.environ.get('ENGINE0') == '1'
with open(os.path.join(B, 'build.asm'), 'w') as f:
    f.write(f'PUBLIC  = {int(public)}\nBUILDNO = {number}\nENGINE0 = {int(engine0)}\n')
with open(os.path.join(B, 'buildtext.asm'), 'w') as f:
    f.write(f't_build !scr "{"" if public else f"build {number} "}{made}", 0\n')
with open(os.path.join(B, 'buildmade.asm'), 'w') as f:
    f.write(f't_made  !text "{made}", 0\n')
for v in (0, 1):
    base = engine.load_base(v)
    if base is None:
        raise SystemExit(f'build_loader: no engine image v{v}: build the reference games first')
    data = engine.base_chunks(base) if v or engine0 else b'\0\0'
    open(os.path.join(B, f'base{v}.bin'), 'wb').write(data)
    biggest = 0
    i = 2
    for _ in range(data[0] | data[1] << 8):
        pl = data[i + 4] | data[i + 5] << 8
        biggest = max(biggest, pl)
        i += 6 + pl
    print(f'engine v{v}: {len(data)} bytes, biggest chunk {biggest}')
subprocess.run(['acme', '-l', 'loader.lbl', 'loader.asm'], cwd=B, check=True)
out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'out', 'c64u-2600')
os.makedirs(out, exist_ok=True)
shutil.copy(os.path.join(B, 'c64u-2600.prg'), out)
open(nfile, 'w').write(f'{number}\n')
print('built', os.path.join(out, 'c64u-2600.prg'), os.path.getsize(os.path.join(B, 'c64u-2600.prg')), 'bytes')
