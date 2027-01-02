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
    if n == 16384 and not hot(0x1FF6, 0x1FF9) and hot(0x1FE0, 0x1FE7):
        return 'E7 (16K, 2K of RAM)'
    if n in (8448, 16896, 25344, 33792):
        return 'Supercharger (from tape)'
    names = {8192: 'F8 (8K)', 12288: 'FA (12K)', 16384: 'F6 (16K)', 32768: 'F4 (32K)', 65536: 'EF or F0 (64K)'}
    k = names.get(n, f'{n} bytes')
    if n == 8192 and not hot(0x1FF8, 0x1FF9):
        k = 'E0 (8K)' if hot(0x1FE0, 0x1FF7) else '3F (8K)' if rom.count(b'\x85\x3f') > 1 else 'FE (8K)'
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
    vis = []
    for n in (30, 300):                  # (Maze Craze builds its maze first, California Games starts black)
        log = ref2600.run(rom, 10**9, 76 * 312 * n)
        vs, on = [], 0
        for e in log:
            if e[2] == 0:
                if e[3] & 2 and not on:
                    vs.append(e[0])
                on = e[3] & 2
        if len(vs) > 9:
            fr = tia.render(log)
            for F in fr[len(fr) * 2 // 3:]:
                vis = [i for i, x in enumerate(F) if any(c is not None for c in x)]
                if vis:
                    break
        if vis:
            break
    gaps = sorted(b - a for a, b in zip(vs, vs[1:]))[:]
    if len(gaps) < 5:
        print(json.dumps({'err': f'no steady picture ({len(vs)} frames started)'}))
        return
    r['lines'] = gaps[len(gaps) // 2]
    r['steady'] = gaps[1] == gaps[-2]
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
    if True:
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
    ap.add_argument('-c', metavar='FOLDER', help='pack each game that matches the 2600 as a .c26 there (your own games: keep them private)')
    ap.add_argument('-r', action='store_true', help='reuse what an earlier run found (build/try/NAME)')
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
        if len(rom) > 4096 and (not k.startswith(('F8', 'F6')) or 'ARM' in k):
            print(f'{name:24} {k}: not tried')
            continue
        if len(rom) > 4096 and superchip(rom):
            k += ' + RAM'
        W = os.path.join(ROOT, 'build', 'try', name)
        os.makedirs(W, exist_ok=True)
        if len(rom) <= 4096:
            rom = (rom * 4)[:4096] if len(rom) in (1024, 2048) else rom.ljust(4096, b'\xff')
        R = os.path.join(W, 'rom4k.bin')
        open(R, 'wb').write(rom)
        found = os.path.join(W, 'probe.json')
        again = a.r and os.path.exists(found) and os.path.exists(os.path.join(W, 'profile.json'))
        if not again:
            open(found, 'w').write('{}')
        out = subprocess.CompletedProcess([], 0, open(found).read(), '') if again else subprocess.run(['pypy3', os.path.abspath(__file__), '--probe', R, '3', '1500'], capture_output=True, text=True)
        try:
            r = json.loads(out.stdout.strip().split('\n')[-1])
        except (ValueError, IndexError):
            r = {'err': 'the reference stopped: ' + (out.stderr.strip().split('\n') or ['?'])[-1][:80]}
        if 'err' in r:
            print(f'{name:24} {k}: FAILED, {r["err"]}')
            continue
        open(found, 'w').write(json.dumps(r))
        pal = r['lpf'] == 312 or re.search(r'\bPAL', os.path.basename(p), re.I)
        for f in ('collisions',):
            if os.path.exists(os.path.join(W, f)):
                os.remove(os.path.join(W, f))
        open(os.path.join(W, 'options'), 'w').write(f'--topline {r["top"]} --region {"pal" if pal else "ntsc"} --hz {50 if r["lpf"] == 312 else 60}\n')
        if r['coll']:
            open(os.path.join(W, 'collisions'), 'w').write('')
        sys.stdout.flush()
        notes = [f'{r["lines"]} lines, top {r["top"]}, {r["height"]} high']
        notes += ['collisions'] * r['coll'] + ['PADDLES'] * r['paddles'] + ['lines a frame change'] * (not r['steady']) + [f'code in RAM ({r["ram"]})'] * (r['ram'] > 0)
        again or subprocess.run(['pypy3', os.path.join(ROOT, 'test', 'bankprof.py'), R, os.path.join(W, 'profile.json'), '4', '3000', str(r['lpf'])], check=True)
        q = json.load(open(os.path.join(W, 'profile.json')))
        notes += [f'UNKNOWN OPCODES {" ".join(sorted(q["odd"]))}'] * bool(q['odd'])
        b = subprocess.run([os.path.join(ROOT, 'build.sh'), R, 'try-' + name, W], capture_output=True, text=True)
        for e in ('prg', 'cfg'):
            if os.path.exists(os.path.join(ROOT, 'out', f'try-{name}.{e}')):
                os.remove(os.path.join(ROOT, 'out', f'try-{name}.{e}'))
        if b.returncode:
            notes.append('DOES NOT FIT: ' + ([x for x in (b.stderr + b.stdout).split('\n') if 'rror' in x] or ['?'])[0][-90:])
        x = re.search(r'(\S+)% of what runs', b.stdout)
        notes += [f'{x[1]}% native'] if x else []
        try:
            c = subprocess.run([os.path.join(ROOT, 'test', 'checkm.sh'), R, 'try-' + name, W, str(a.f), '7'], capture_output=True, text=True, timeout=1500)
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
        if re.search(r'bad pixels \d+ in 1 frames', m[0] + c.stdout[m.end(2):m.end(2) + 20]) and first and first[1] == '0':
            bad = 0                      # only the very first picture, before the game is set up
            notes.append('first picture differs')
        # the C64U does about 32 million cycles a second beside the picture (measured: Catch, Qb, Bank Test), with
        # every other picture skipped (the check's second part)
        hz = 50 if r['lpf'] == 312 else 60
        half = re.findall(r'C64 cycles per 2600 frame avg\s+(\d+)', c.stdout)
        speed = min(hz, int(32e6 / int(half[-1]))) if half and int(half[-1]) else 0
        print(f'{name:24} {k}: ' + ('pixel perfect' if not bad else f'{bad / n:.0f} wrong pixels a frame (first: frame {first[1]}, lines {first[3]})')
              + f', {n} frames, about {speed} of {hz} frames a second ({avg // 1000}K cycles drawn, {(2 * int(half[-1]) - avg) // 1000}K skipped); ' + ', '.join(notes))
        if a.c and not bad and b.returncode == 0:
            title = re.sub(r'\s*\([^)]*\)', '', os.path.splitext(os.path.basename(p))[0]).split(' ~ ')[0].strip()
            title = re.sub(r'^(.*), (The|A|An)\b', r'\2 \1', title)
            more = [x for x in re.findall(r'\(([^)]*)\)', os.path.basename(p)) if re.match(r'v\d|rev|alt|proto', x, re.I)]
            title += ''.join(f' ({x})' for x in more)
            open(os.path.join(W, 'game.txt'), 'w').write(f'TITLE: {title}\nREGION: {"PAL" if pal else "NTSC"}\nPLAYERS: ?\nCONTROLS: Joystick\nDIFFICULTY: B B\nTV: COLOR\nSCREENSHOT: 25 260\n\nINSTRUCTIONS:\n#{title[:30]}\nNo instructions yet.\n')
            d = os.path.join(a.c, 'paddles') if r['paddles'] else a.c     # (reads the paddles: not supported yet)
            os.makedirs(d, exist_ok=True)
            for _ in 1, 2:               # with two pictures, or without if they don't fit
              t = subprocess.run(['pypy3', os.path.join(HERE, 'c26.py'), 'pack', R, os.path.join(ROOT, 'build', 'try-' + name), W,
                                os.path.join(d, name.upper()[:20] + '.C26')], capture_output=True, text=True)
              if not t.returncode:
                break
              g = open(os.path.join(W, 'game.txt')).read()
              open(os.path.join(W, 'game.txt'), 'w').write(re.sub('SCREENSHOT.*\n', '', g))
            if t.returncode:
                print(name, 'not packed:', (t.stderr.strip().split('\n') or ['?'])[-1])
        sys.stdout.flush()


if __name__ == '__main__':
    if sys.argv[1] == '--probe':
        probe(sys.argv[2], int(sys.argv[3]), int(sys.argv[4]))
    else:
        main()
