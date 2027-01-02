"""C64U 2600 Loader - the engine image and a game's difference from it.
by Chris Kewl

Every game program is the same engine with the game's own parts in it. The
engine image of a build is the program with the game's parts cleared:
  $1000-$1fff        the 2600 ROM the game runs from
  gamebeg-codeend    the converted game code, its tables and banks
  ROMTMP ($9000)     the ROM copy (single-bank games)
  TAILTMP-tmpend     the packed banks and stubs (bank-switched games)
The loader carries one engine image per kind of game (variant); a .c26
carries only the bytes where its program differs from that image.

Chunks: (address, raw length <= CHUNK, packed bytes); the loader unpacks a
chunk into a 4K buffer and stores it in its REU copy of memory.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import lz  # noqa: E402

LO, HI = 0x0801, 0xD000          # the program's span: $0801-$cfff
CHUNK = 0x1000                   # the loader unpacks a chunk into a 4K buffer
GAP = 24                         # equal bytes that may sit inside one run
# Engine variants. 0 and 1 were v0.1's (single bank; banked with collisions). A game file
# holds what differs from its engine, so an engine that files were released for never changes:
# 1 is kept in engines/v1.img (its game parts are cleared: no game data in it). Nothing was
# released for 0. Files that need v0.2 use 4-6 (2 and 3 were for 2K and 4K games, before 5 and 6
# ran those too). (kind, collisions); kinds: 1 32K (F4), 2 all others (tools/multi.py)
VARIANTS = {(1, True): 4, (2, False): 5, (2, True): 6}
IN_LOADER = (1, 4)         # in ENGINE.OBJ, in this order (loader.asm: engine)
IN_LOADER2 = (5, 6)              # in ENGINE2.OBJ


def labels(path):
    L = {}
    for line in open(path):
        m = re.match(r'\s*\.?([A-Za-z_]\w*)\s*=\s*\$([0-9a-fA-F]+)', line)
        if m:
            L[m.group(1)] = int(m.group(2), 16)
    return L


def image(prg):
    mem = bytearray(0x10000)
    a = prg[0] | prg[1] << 8
    mem[a:a + len(prg) - 2] = prg[2:]
    return mem


def game_regions(L, banked):
    r = [(0x1000, 0x2000), (L['gamebeg'], 0x8000 if banked == 2 else L['codeend']), (L['t_game'], L['t_game'] + 41)]
    if banked:
        r.append((L['TAILTMP'], L['tmpend']))
    else:
        r.append((0x9000, 0xA000))
    return r


def engine_image(bdir, banked):
    mem = image(open(os.path.join(bdir, 'game.prg'), 'rb').read())
    for a, b in game_regions(labels(os.path.join(bdir, 'game.lbl')), banked):
        mem[a:b] = bytes(b - a)
    return mem


def runs(diff_at, lo=LO, hi=HI):
    """address ranges where diff_at(a) holds, small gaps merged, cut to CHUNK"""
    out, a = [], lo
    while a < hi:
        if not diff_at(a):
            a += 1
            continue
        b, last = a, a
        while b < hi and b - last <= GAP:
            if diff_at(b):
                last = b
            b += 1
        end = last + 1
        while end - a > CHUNK:
            out.append((a, a + CHUNK))
            a += CHUNK
        out.append((a, end))
        a = end
    return out


PACKMAX = 0x1000                 # the loader's buffer for one packed chunk


def chunks(mem, ranges):
    parts = []
    todo = list(ranges)
    while todo:
        a, b = todo.pop(0)
        p = lz.pack(bytes(mem[a:b]))
        if len(p) > PACKMAX:                     # doesn't pack: halve it
            m = (a + b) // 2
            todo[:0] = [(a, m), (m, b)]
            continue
        parts.append((a, b, p))
    out = bytearray(len(parts).to_bytes(2, 'little'))
    for a, b, p in parts:
        out += a.to_bytes(2, 'little') + (b - a).to_bytes(2, 'little') + len(p).to_bytes(2, 'little') + p
    return bytes(out)


def apply(mem, data):
    """the loader's work, in Python: unpack each chunk into place"""
    n = data[0] | data[1] << 8
    i = 2
    for _ in range(n):
        a = data[i] | data[i + 1] << 8
        ln = data[i + 2] | data[i + 3] << 8
        pl = data[i + 4] | data[i + 5] << 8
        raw = lz.unpack(data[i + 6:i + 6 + pl])
        assert len(raw) == ln, 'chunk length'
        mem[a:a + ln] = raw
        i += 6 + pl
    return i


def base_chunks(base):
    return chunks(base, runs(lambda a: base[a] != 0))


def game_chunks(full, base):
    return chunks(full, runs(lambda a: full[a] != base[a]))


def start_address(prg):
    """the SYS address in the program's BASIC line"""
    m = re.search(rb'\x9e(\d+)', prg[:40])
    return int(m.group(1))


ENGDIR = os.path.join(HERE, '..', 'out', 'engine')


def save(bdir, banked, coll):
    """keep this build's engine image as the loader's image for its variant"""
    os.makedirs(ENGDIR, exist_ok=True)
    v = VARIANTS[(banked, coll)]
    open(os.path.join(ENGDIR, f'v{v}.bin'), 'wb').write(engine_image(bdir, banked))
    return v


def load_base(variant):
    p = os.path.join(HERE, '..', 'engines', f'v{variant}.img')
    if not os.path.exists(p):
        p = os.path.join(ENGDIR, f'v{variant}.bin')
    return bytearray(open(p, 'rb').read()) if os.path.exists(p) else None


if __name__ == '__main__':
    if sys.argv[1] == 'save':                    # engine.py save BUILDDIR KIND(0-2) COLLISIONS(0/1)
        print('engine variant', save(sys.argv[2], int(sys.argv[3]), sys.argv[4] == '1'), 'saved')
        raise SystemExit
    # engine.py BUILDDIR KIND(0-2) [OTHERBUILDDIR]: sizes; with a second
    # build of the same variant, how many engine bytes differ between them
    bdir, banked = sys.argv[1], int(sys.argv[2])
    base = engine_image(bdir, banked)
    full = image(open(os.path.join(bdir, 'game.prg'), 'rb').read())
    bc, gc = base_chunks(base), game_chunks(full, base)
    print(f'engine image: {len(bc)} bytes packed; game: {len(gc)} bytes packed')
    if len(sys.argv) > 3:
        other = sys.argv[3]
        ofull = image(open(os.path.join(other, 'game.prg'), 'rb').read())
        obase = engine_image(other, banked)
        d = [a for a in range(LO, HI) if base[a] != obase[a]]
        print(f'engine bytes that differ from {other}: {len(d)}', [hex(x) for x in d[:24]])
        g2 = game_chunks(ofull, base)
        m = bytearray(base)
        apply(m, g2)
        print(f'{other} against this engine: {len(g2)} bytes packed; rebuilt exactly:',
              m[LO:HI] == ofull[LO:HI])
