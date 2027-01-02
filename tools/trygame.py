"""C64U 2600 - tries ROMs on the engine, with no settings made by hand: finds
the frame size, the picture's top line and the region, plays each one with
random input to find its code, translates it and compares every pixel with the
reference 2600. by Chris Kewl
usage: trygame.py [-f FRAMES] [-k] ROM or FOLDER ...
-k: keep what it found as a game folder in build/try/NAME (extra.txt, rts.txt, options...)
What can be tried: 2K and 4K games, 8K F8 and 16K F6 (with the Superchip's RAM too). Others are
only listed, with their kind."""
import argparse
import os
import re
import subprocess
import sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, '..')
sys.path[:0] = [os.path.join(ROOT, 'test'), HERE]


def kind(rom):
    n = len(rom)
    hot = lambda lo, hi: sum(rom.count(bytes([op, a & 255, hb])) for op in (0xAD, 0x8D, 0x2C, 0x4C, 0xCD, 0xEA)
                             for a in range(lo, hi + 1) for hb in (0x1F, 0x3F, 0x5F, 0x7F, 0x9F, 0xBF, 0xDF, 0xFF))
    if n <= 4096:
        return f'{max(1, n // 1024)}K'
    names = {8192: 'F8 (8K)', 12288: 'FA (12K)', 16384: 'F6 (16K)', 32768: 'F4 (32K)', 65536: 'EF or F0 (64K)'}
    k = names.get(n, f'{n} bytes')
    if n == 8192 and not hot(0x1FF8, 0x1FF9):
        k = '8K, not F8 (E0, FE or 3F)'
    if 10240 <= n <= 10496:
        k = 'DPC (Pitfall II)'
    if b'ARM' in rom[:4096] or b'DPC+' in rom:
        k += ', ARM chip'
    if n in (8192, 16384, 32768) and rom.count(rom[:128]) == 0:
        pass
    return k


def probe(path, seeds, frames):
    """runs in pypy: what the ROM does on the reference 2600"""
    import json
    import ref2600
    import scripts
    import tia
    rom = open(path, 'rb').read()
    r = {}
    log = ref2600.run(rom, 10**9, 76 * 312 * 30)
    vs, on = [], 0
    for e in log:
        if e[2] == 0:
            if e[3] & 2 and not on:
                vs.append(e[0])
            on = e[3] & 2
    gaps = sorted(b - a for a, b in zip(vs, vs[1:]))[:]
    if len(gaps) < 5:
        print(json.dumps({'err': f'no steady picture ({len(vs)} frames started)'}))
        return
    r['lines'] = gaps[len(gaps) // 2]
    r['steady'] = gaps[1] == gaps[-2]
    fr = tia.render(log)
    F = fr[len(fr) * 2 // 3]
    vis = [i for i, x in enumerate(F) if any(c is not None for c in x)]
    if not vis:
        print(json.dumps({'err': 'the picture stays black'}))
        return
    r['top'], r['height'] = vis[0], vis[-1] - vis[0] + 1
    if r['height'] > 192:
        r['top'] += (r['height'] - 192) // 2
    lpf = 312 if r['lines'] > 290 else 262
    pcs, rts = set(), set()
    regs, ports = set(), set()
    get = ref2600.Mem.__getitem__

    def g(self, a):
        b = a & 0x1FFF
        if not b & 0x1000 and not b & 0x80:
            regs.add(b & 15)
        elif not b & 0x1000 and b & 0x280 == 0x280 and not b & 4:
            ports.add(b & 3)
        return get(self, a)
    ref2600.Mem.__getitem__ = g

    class NL(list):
        def append(self, x):
            pass
    init = ref2600.Mem.__init__

    def i(self, *a, **k):
        init(self, *a, **k)
        self.log = NL()
    ref2600.Mem.__init__ = i
    if len(rom) > 4096:
        seeds = 1                    # (bankprof.py does the rest)
    for s in range(1, seeds + 1):
        ref2600.run(rom, 10**12, 76 * lpf * frames, pcs=pcs, rts=rts, script=scripts.make(s, frames + 100), lpf=lpf)
    r.update(lpf=lpf, pcs=sorted(0xF000 | p & 0xFFF for p in pcs if p & 0x1000), ram=sum(1 for p in pcs if not p & 0x1000),
             rts=sorted(rts), coll=any(x < 8 for x in regs), paddles=any(8 <= x < 12 for x in regs))
    print(json.dumps(r))


def main():
    import json
    from ref2600 import superchip
    ap = argparse.ArgumentParser()
    ap.add_argument('-f', type=int, default=300)
    ap.add_argument('-k', action='store_true')
    ap.add_argument('roms', nargs='+')
    a = ap.parse_args()
    files = []
    for p in a.roms:
        files += sorted(os.path.join(d, f) for d, _, fs in os.walk(p) for f in fs
                        if f.lower().endswith(('.a26', '.bin', '.rom'))) if os.path.isdir(p) else [p]
    for p in files:
        rom = open(p, 'rb').read()
        name = re.sub(r'[^a-z0-9]', '', os.path.splitext(os.path.basename(p))[0].lower())[:24] or 'game'
        k = kind(rom)
        banked = k.startswith(('F8', 'F6')) and 'ARM' not in k
        if len(rom) > 4096 and not banked:
            print(f'{name:24} {k}: not tried')
            continue
        if banked and superchip(rom):
            k += ' + RAM'
        W = os.path.join(ROOT, 'build', 'try', name)
        os.makedirs(W, exist_ok=True)
        if not banked:
            rom = (rom * 4)[:4096] if len(rom) in (1024, 2048) else rom.ljust(4096, b'\xff')
        R = os.path.join(W, 'rom4k.bin')
        open(R, 'wb').write(rom)
        out = subprocess.run(['pypy3', os.path.abspath(__file__), '--probe', R, '3', '1500'], capture_output=True, text=True)
        try:
            r = json.loads(out.stdout.strip().split('\n')[-1])
        except (ValueError, IndexError):
            r = {'err': 'the reference stopped: ' + (out.stderr.strip().split('\n') or ['?'])[-1][:80]}
        if 'err' in r:
            print(f'{name:24} {k}: FAILED, {r["err"]}')
            continue
        pal = r['lpf'] == 312 or re.search(r'\bPAL', os.path.basename(p), re.I)
        for f in ('collisions',):
            if os.path.exists(os.path.join(W, f)):
                os.remove(os.path.join(W, f))
        open(os.path.join(W, 'options'), 'w').write(f'--topline {r["top"]} --region {"pal" if pal else "ntsc"} --hz {50 if r["lpf"] == 312 else 60}\n')
        open(os.path.join(W, 'rts.txt'), 'w').write(' '.join(f'{x:x}' for x in r['rts']))
        open(os.path.join(W, 'extra.txt'), 'w').write(' '.join(f'{x:x}' for x in r['rts']))
        if r['coll']:
            open(os.path.join(W, 'collisions'), 'w').write('')
        # code the translator can't see by itself (jumps through RAM): every first address of it
        sys.stdout.flush()
        for _ in range(0 if banked else 6):
            t = subprocess.run([sys.executable, os.path.join(HERE, 'recomp.py'), R, os.path.join(W, 'probe.asm'), '--extra', os.path.join(W, 'extra.txt'),
                                '--rts', os.path.join(W, 'rts.txt')], capture_output=True, text=True)
            if t.returncode:
                break
            got = {int(x, 16) for x in re.findall(r'^L_([0-9a-f]{4})', open(os.path.join(W, 'probe.asm')).read(), re.M | re.I)}
            miss = [x for x in r['pcs'] if x not in got]
            if not miss:
                break
            open(os.path.join(W, 'extra.txt'), 'a').write(f' {miss[0]:x}')
        notes = [f'{r["lines"]} lines, top {r["top"]}, {r["height"]} high']
        notes += ['collisions'] * r['coll'] + ['PADDLES'] * r['paddles'] + ['lines a frame change'] * (not r['steady']) + [f'code in RAM ({r["ram"]})'] * (r['ram'] > 0)
        if banked:
            subprocess.run(['pypy3', os.path.join(ROOT, 'test', 'bankprof.py'), R, os.path.join(W, 'profile.json'), '4', '3000', str(r['lpf'])], check=True)
            q = json.load(open(os.path.join(W, 'profile.json')))
            notes += [f'UNKNOWN OPCODES {" ".join(sorted(q["odd"]))}'] * bool(q['odd'])
        # does it fit in the real program? (--compact: smaller code, a bit slower)
        for opt in ('',) if banked else ('', ' --compact'):
            if opt:
                o = open(os.path.join(W, 'options')).read().strip()
                open(os.path.join(W, 'options'), 'w').write(o + opt + '\n')
            b = subprocess.run([os.path.join(ROOT, 'build.sh'), R, 'try-' + name, W], capture_output=True, text=True)
            if b.returncode == 0:
                break
        for e in ('prg', 'cfg'):
            if os.path.exists(os.path.join(ROOT, 'out', f'try-{name}.{e}')):
                os.remove(os.path.join(ROOT, 'out', f'try-{name}.{e}'))
        if b.returncode:
            notes.append('DOES NOT FIT: ' + ([x for x in (b.stderr + b.stdout).split('\n') if 'rror' in x] or ['?'])[0][-90:])
        elif opt:
            notes.append('compact')
        x = re.search(r'(\S+)% of what runs', b.stdout)
        notes += [f'{x[1]}% native'] if x else []
        try:
            c = subprocess.run([os.path.join(ROOT, 'test', 'checkm.sh' if banked else 'check.sh'), R, 'try-' + name, W, str(a.f), '7'], capture_output=True, text=True, timeout=900)
        except subprocess.TimeoutExpired:
            print(f'{name:24} {k}: FAILED, the check took too long; ' + ', '.join(notes))
            continue
        m = re.search(r'checked (\d+) frames, bad pixels (\d+).*?C64 cycles per 2600 frame avg\s+(\d+)', c.stdout)
        trap = re.search(r'TRAP.*', c.stdout)
        if not m or trap:
            e = trap.group(0) if trap else (c.stderr.strip().split('\n') or ['?'])[-1][:100]
            print(f'{name:24} {k}: FAILED, {e}; ' + ', '.join(notes))
            continue
        n, bad, avg = int(m[1]), int(m[2]), int(m[3])
        first = re.search(r'frame (\d+) bad pixels (\d+) lines (\[.*?\])', c.stdout)
        budget = 64e6 / (50 if r['lpf'] == 312 else 60)
        print(f'{name:24} {k}: ' + ('pixel perfect' if not bad else f'{bad / n:.0f} wrong pixels a frame (first: frame {first[1]}, lines {first[3]})')
              + f', {n} frames, {avg * 100 // int(budget)}% of the time a frame has; ' + ', '.join(notes))
        sys.stdout.flush()


if __name__ == '__main__':
    if sys.argv[1] == '--probe':
        probe(sys.argv[2], int(sys.argv[3]), int(sys.argv[4]))
    else:
        main()
