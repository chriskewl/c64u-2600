"""C64U 2600 Loader - builds c64u-2600.prg (src/loader) with the engine
images saved by tools/engine.py (out/engine/v0.bin, v1.bin).
by Chris Kewl
usage: build_loader.py OUTDIR"""
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import engine  # noqa: E402

ROOT = os.path.join(HERE, '..')
B = os.path.join(ROOT, 'build', 'loader')
os.makedirs(B, exist_ok=True)
for f in ('loader.asm', 'lzdec.asm', 'ui.asm', 'shots.asm', 'screens.asm', 'screens2.asm', 'startup.asm'):
    shutil.copy(os.path.join(ROOT, 'src', 'loader', f), B)
for v in (0, 1):
    base = engine.load_base(v)
    if base is None:
        raise SystemExit(f'build_loader: no engine image v{v}: build the reference games first')
    data = engine.base_chunks(base)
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
print('built', os.path.join(out, 'c64u-2600.prg'), os.path.getsize(os.path.join(B, 'c64u-2600.prg')), 'bytes')
