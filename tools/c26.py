"""C64U 2600 Loader - makes and reads .c26 game files (format: docs/c26.md).
by Chris Kewl

usage:
  c26.py pack ROM BUILDDIR GAMEDIR OUT.c26 [--loader 0.1] [--seed N]
  c26.py info FILE.c26
  c26.py unpack FILE.c26 OUTDIR     (sections as files, pictures as PNG)
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, '..', 'test'))
import lz  # noqa: E402

FORMAT = 1
META_KEYS = ['TITLE', 'VERSION', 'AUTHOR', 'PUBLISHER', 'RELEASED', 'GENRE', 'PLAYERS',
             'REGION', 'CONTROLS', 'DIFFICULTY', 'TV', 'LICENSE']
F_BANKED, F_COLL, F_TWO = 1, 2, 4
S_PACKED, S_SCRAMBLED = 1, 2


# ---------------------------------------------------------------- helpers
def lfsr_stream(seed, n):
    """16-bit Galois LFSR (taps $B400), one byte (the low byte) per step"""
    v = seed or 1
    out = bytearray(n)
    for i in range(n):
        lsb = v & 1
        v >>= 1
        if lsb:
            v ^= 0xB400
        out[i] = v & 0xFF
    return out


def scramble(data, seed):
    return bytes(a ^ b for a, b in zip(data, lfsr_stream(seed, len(data))))


def screen_code(ch):
    o = ord(ch)
    if ch == '@':
        return 0
    if 'A' <= ch <= 'Z':
        return o - 64
    if ch == '[':
        return 27
    if ch == ']':
        return 29
    if 32 <= o <= 63:
        return o
    if ch in '’‘':
        return 39
    return 32


def read_game_txt(path):
    """KEY: value fields and the INSTRUCTIONS text"""
    fields, instr = {}, ''
    text = open(path).read()
    if 'INSTRUCTIONS:' in text:
        text, instr = text.split('INSTRUCTIONS:', 1)
    for line in text.split('\n'):
        if line.startswith(';') or ':' not in line:
            continue
        k, v = line.split(':', 1)
        fields[k.strip().upper()] = v.strip()
    return fields, instr.strip('\n')


def kv(lines):
    return ''.join(f'{k}={v}\r' for k, v in lines).upper().encode('ascii', 'replace')


# ---------------------------------------------------------------- sections
def sec_instructions(instr):
    out = bytearray()
    if not instr.strip():
        return bytes([0xFE])
    for page in instr.split('----'):
        lines = page.strip('\n').split('\n')
        if len(lines) > 16:
            raise SystemExit(f'c26: a HOW TO page has {len(lines)} lines (16 at most)')
        for line in lines:
            head = line.startswith('#')
            t = line[1:] if head else line
            if len(t) > 38:
                raise SystemExit(f'c26: HOW TO line over 38 characters: {t!r}')
            out.append(1 if head else 0)
            out += bytes(screen_code(c) for c in t.upper())
            out.append(0)
        out.append(0xFF)
    out.append(0xFE)
    return bytes(out)


def capture(rom, frames, top, hz, region, seed=7):
    """2600 frames from the reference model, as C64 color numbers 160 x 192"""
    import ref2600
    import tia
    import palette
    import scripts
    lpf = 312 if hz == 50 else 262
    nf = max(frames) + 2
    log = ref2600.run(open(rom, 'rb').read(), 10 ** 9, 76 * lpf * (nf + 2),
                      script=scripts.make(seed), lpf=lpf)
    fr = tia.render(log)
    pal = palette.c64_table(region)
    pics = []
    for f in frames:
        if f >= len(fr):
            raise SystemExit(f'c26: SCREENSHOT frame {f} past the {len(fr)} frames run')
        rows = [[0 if c is None else pal[c >> 1] for c in row] for row in fr[f][top:top + 192]]
        rows += [[0] * 160] * (192 - len(rows))
        pics.append(bytes(r[x] << 4 | r[x + 1] for r in rows for x in range(0, 160, 2)))
    return pics


def sec_pictures(pics, seed):
    blobs = [scramble(lz.pack(p), seed) for p in pics]
    head = 1 + 3 * len(blobs)
    out = bytearray([len(blobs)])
    off = head
    for b in blobs:
        out += off.to_bytes(3, 'little')
        off += len(b)
    for b in blobs:
        out += b
    return bytes(out)


def sec_game(prg, base):
    """the start address, then the chunks where the program differs from the
    loader's engine image (tools/engine.py)"""
    import engine
    full = engine.image(prg)
    return engine.start_address(prg).to_bytes(2, 'little') + engine.game_chunks(full, base)


# ---------------------------------------------------------------- pack
def file_name(title):
    """the game's file name: its title's letters and digits, at most 16"""
    return re.sub(r'[^A-Z0-9]', '', title.upper())[:16] + '.C26'


def pack(rom, bdir, gdir, out, loader='0.1', seed=0x2600):
    fields, instr = read_game_txt(os.path.join(gdir, 'game.txt'))
    if os.path.isdir(out):                       # a folder: name the file after the title
        out = os.path.join(out, file_name(fields.get('TITLE', 'GAME')))
    opts = open(os.path.join(gdir, 'options')).read() if os.path.exists(os.path.join(gdir, 'options')) else ''
    top = int(re.search(r'--topline (\d+)', opts).group(1)) if '--topline' in opts else 32
    hz = int(re.search(r'--hz (\d+)', opts).group(1)) if '--hz' in opts else 60
    region = 'pal' if '--region pal' in opts else 'ntsc'
    gasm = open(os.path.join(bdir, 'game.asm')).read()
    gsub = re.search(r'^GSUB = (\d+)', gasm, re.M)
    hmask = re.search(r'^HMASK = \$([0-9a-fA-F]+)', gasm, re.M)
    banked = os.path.getsize(rom) == 32768
    flags = (F_BANKED if banked else 0) | (F_COLL if os.path.exists(os.path.join(gdir, 'collisions')) else 0)
    if '2 JOYSTICKS' in fields.get('CONTROLS', '').upper() or fields.get('PLAYERS', '1') != '1':
        flags |= F_TWO

    meta = kv([(k, fields[k]) for k in META_KEYS if k in fields and not fields[k].upper().startswith('TODO')])
    eng = [('TOPLINE', top), ('GSUB', gsub.group(1) if gsub else ''), ('HZ', hz)]
    if hmask:
        eng.append(('HMASK', '$' + hmask.group(1)))
    eng = kv(eng)

    frames = [int(x) for x in re.findall(r'\d+', fields.get('SCREENSHOT', ''))] \
        if not fields.get('SCREENSHOT', 'TODO').upper().startswith('TODO') else []
    pics = capture(rom, frames, top, hz, region) if frames else []

    import engine
    prg = open(os.path.join(bdir, 'game.prg'), 'rb').read()
    variant = engine.VARIANTS.get((bool(flags & F_BANKED), bool(flags & F_COLL)))
    base = engine.load_base(variant) if variant is not None else None
    if base is None:
        raise SystemExit(f'c26: no engine image for this kind of game (variant {variant}): '
                         'build the loader first (tools/release.sh)')
    secs = [(b'M', 0, meta), (b'E', 0, eng),
            (b'I', S_PACKED | S_SCRAMBLED, scramble(lz.pack(sec_instructions(instr)), seed)),
            (b'P', S_PACKED | S_SCRAMBLED, sec_pictures(pics, seed)),
            (b'G', S_SCRAMBLED, scramble(sec_game(prg, base), seed))]   # chunks packed one by one
    major, minor = (int(x) for x in loader.split('.'))
    head = bytearray(b'C26') + bytes([FORMAT, major, minor, flags]) + seed.to_bytes(2, 'little') + bytes([len(secs)])
    off = len(head) + 8 * len(secs)
    table, body = bytearray(), bytearray()
    for sid, sf, data in secs:
        table += sid + bytes([sf]) + (off + len(body)).to_bytes(3, 'little') + len(data).to_bytes(3, 'little')
        body += data
    data = bytes(head + table + body)
    if len(head) + len(table) + len(meta) + len(eng) > 512:
        print('c26: warning: header and metadata run past the first 512 bytes')
    open(out, 'wb').write(data)
    return data


# ---------------------------------------------------------------- read
def parse(data):
    if data[:3] != b'C26':
        raise SystemExit('not a .c26 file')
    h = dict(format=data[3], loader=f'{data[4]}.{data[5]}', flags=data[6],
             seed=data[7] | data[8] << 8, n=data[9])
    secs = {}
    for i in range(h['n']):
        e = data[10 + 8 * i: 18 + 8 * i]
        off = int.from_bytes(e[2:5], 'little')
        ln = int.from_bytes(e[5:8], 'little')
        secs[chr(e[0])] = (e[1], data[off:off + ln])
    return h, secs


def section(h, secs, sid):
    sf, raw = secs[sid]
    if sid == 'P':
        return raw
    if sf & S_SCRAMBLED:
        raw = scramble(raw, h['seed'])
    if sf & S_PACKED:
        raw = lz.unpack(raw)
    return raw


def pictures(h, raw):
    n = raw[0]
    offs = [int.from_bytes(raw[1 + 3 * i:4 + 3 * i], 'little') for i in range(n)] + [len(raw)]
    return [lz.unpack(scramble(raw[offs[i]:offs[i + 1]], h['seed'])) for i in range(n)]


def info(path):
    data = open(path, 'rb').read()
    h, secs = parse(data)
    fl = [n for b, n in ((1, 'bank-switched'), (2, 'collisions'), (4, 'two joysticks')) if h['flags'] & b]
    print(f'{os.path.basename(path)}: {len(data)} bytes, format {h["format"]}, needs loader {h["loader"]}, '
          f'{", ".join(fl) or "no flags"}')
    for sid, (sf, raw) in secs.items():
        full = section(h, secs, sid)
        note = ''
        if sid == 'P':
            note = f', {raw[0]} pictures'
        elif sf & S_PACKED:
            note = f', unpacks to {len(full)}'
        print(f'  {sid}: {len(raw)} bytes{note}')
    for line in section(h, secs, 'M').decode('ascii').split('\r'):
        if line:
            print('   ', line)


def unpack(path, outdir):
    data = open(path, 'rb').read()
    h, secs = parse(data)
    os.makedirs(outdir, exist_ok=True)
    for sid in secs:
        raw = section(h, secs, sid)
        if sid == 'P':
            from PIL import Image
            from c64screen import PAL
            for i, p in enumerate(pictures(h, raw)):
                im = Image.new('RGB', (160, 192))
                im.putdata([PAL[(b >> s) & 15] for b in p for s in (4, 0)])
                im.resize((320, 192), Image.NEAREST).save(os.path.join(outdir, f'picture{i + 1}.png'))
        else:
            open(os.path.join(outdir, f'{sid}.bin'), 'wb').write(raw)
    print('unpacked to', outdir)


if __name__ == '__main__':
    a = sys.argv[1:]
    if not a:
        raise SystemExit(__doc__)
    if a[0] == 'pack':
        opts = dict(zip(a[5::2], a[6::2]))
        d = pack(a[1], a[2], a[3], a[4], opts.get('--loader', '0.1'), int(opts.get('--seed', '9728')))
        print(f'wrote a .c26 ({len(d)} bytes) to {a[4]}')
    elif a[0] == 'info':
        info(a[1])
    elif a[0] == 'unpack':
        unpack(a[1], a[2])
    else:
        raise SystemExit(__doc__)
