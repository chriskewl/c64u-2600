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
F_BANKED, F_COLL, F_TWO, F_MULTI = 1, 2, 4, 8      # F_MULTI, with F_BANKED: 8K and 16K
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


def help_code(ch):
    """the menu's own font (ck.fnt), and the C64's lower case set: both cases"""
    if 'a' <= ch <= 'z':
        return ord(ch) - 96
    return ord(ch) if 'A' <= ch <= 'Z' else screen_code(ch)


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
    return ''.join(f'{k}={v}\r' for k, v in lines).encode('ascii', 'replace')


# ---------------------------------------------------------------- sections
# 2x2 pixels (top left, top right, bottom left, bottom right) -> the C64
# screen code (upper case set, reversed ones included) that draws them
QUAD = {(0, 0, 0, 0): 32, (0, 0, 0, 1): 108, (0, 0, 1, 0): 123, (0, 0, 1, 1): 98,
        (0, 1, 0, 0): 124, (0, 1, 0, 1): 225, (0, 1, 1, 0): 255, (0, 1, 1, 1): 254,
        (1, 0, 0, 0): 126, (1, 0, 0, 1): 127, (1, 0, 1, 0): 97, (1, 0, 1, 1): 252,
        (1, 1, 0, 0): 226, (1, 1, 0, 1): 251, (1, 1, 1, 0): 236, (1, 1, 1, 1): 160}
# "ORDER" in big letters (the C64 font at twice the size, in quarter blocks)
BIG_ORDER = [[108, 236, 251, 123, 225, 236, 251, 123, 225, 236, 252, 32, 225, 236, 226, 126, 225, 236, 251, 123],
             [225, 97, 225, 97, 225, 252, 254, 126, 225, 97, 225, 97, 225, 252, 123, 32, 225, 252, 254, 126],
             [225, 97, 225, 97, 225, 236, 252, 32, 225, 97, 254, 126, 225, 97, 32, 32, 225, 236, 252, 32],
             [32, 226, 226, 32, 124, 126, 124, 126, 124, 226, 126, 32, 124, 226, 226, 126, 124, 126, 124, 126]]
WHITE, RED, CYAN, GREEN, YELLOW, LRED, LGREEN, LGREY = 1, 2, 3, 5, 7, 10, 13, 15


def qr_codes(url):
    """the QR code of url as rows of screen codes: light modules lit, two
    modules a character each way, a 2-module quiet zone (19 x 19 characters
    for a long store link, 15 x 15 for a short one). The smallest code, with
    as much error correction as fits in it. A link all in capitals (if its
    site takes it that way) packs smaller: the QR alphanumeric mode."""
    try:
        import segno
    except ImportError:
        raise SystemExit('c26: a BUY page needs the segno module (pip install segno)')
    m = segno.make(url, error='l', boost_error=True, micro=False).matrix
    bq = 2
    n = len(m) + 2 * bq
    light = [[int(x < n and y < n) for x in range(n + 1)] for y in range(n + 1)]
    for y, r in enumerate(m):
        for x, v in enumerate(r):
            light[y + bq][x + bq] = 0 if v else 1
    return [[QUAD[(light[2 * r][2 * c], light[2 * r][2 * c + 1], light[2 * r + 1][2 * c], light[2 * r + 1][2 * c + 1])]
             for c in range((n + 1) // 2)] for r in range((n + 1) // 2)]


def wrap(text, width, before='', after=' '):
    """text in lines of at most width, broken before a character in before or
    after one in after (a space is dropped), as late as it fits"""
    lines = []
    while len(text) > width:
        cuts = [k for k in range(1, width + 1) if k < len(text) and
                (text[k] in before or text[k - 1] in after or text[k] == ' ')]
        cut = max(cuts) if cuts else width
        lines.append(text[:cut].rstrip())
        text = text[cut:].lstrip(' ')
    return lines + ([text] if text else [])


def order_page(fields):
    """a game still for sale (BUY: its store page): the first Help page, as
    docs/mockups/v0.2/10-buy.png. The QR code on rows 0-14 (the C64's font is on
    there: quarter blocks), next to it ORDER in big letters, what it's for
    (BUYFOR), what it is (BUYNAME, BUYWHAT); the store's link (BUYLINK, or BUY: a
    space starts a line) under it"""
    url = fields['BUY']
    qr = qr_codes(url)
    if len(qr) > 15:
        raise SystemExit(f'c26: BUY link too long for the QR code ({len(qr)} rows, 15 at most): use a short link')
    col = 17
    width = 39 - col
    right = {r: (17, LGREEN, c) for r, c in enumerate(BIG_ORDER)}
    txt = lambda c, t: (col, c, [help_code(x) for x in t])
    r = 5
    for t in wrap(fields.get('BUYFOR', ''), width):
        right[r] = txt(YELLOW, t)
        r += 1
    r += 1
    for t in wrap(fields.get('BUYNAME', fields.get('TITLE', '')), width):
        right[r] = txt(WHITE, t)
        r += 1
    for t in wrap(fields.get('BUYWHAT', ''), width):
        right[r] = txt(LGREY, t)
        r += 1
    if r > 12:
        raise SystemExit('c26: the Order page is too long: shorten BUYNAME / BUYWHAT')
    right[12], right[13] = txt(LGREY, 'Scan the code'), txt(LGREY, 'or visit:')
    link = fields.get('BUYLINK') or re.sub(r'^https?://', '', url, flags=re.I)
    under = [t for part in link.split() for t in wrap(part, 38, '/', '-')]
    if len(under) > 3:
        raise SystemExit('c26: the Order page is too long: shorten BUYLINK')
    under_col = (40 - max(len(t) for t in under)) // 2
    out = bytearray([0xFD])

    def run(c, color, codes):
        if 0 in codes:
            raise SystemExit("c26: Order page text can't have @")
        out.extend(bytes([2, c, color]) + bytes(codes) + b'\0')
    for r in range(15):
        if r < len(qr):
            run(1, WHITE, qr[r])
        if r in right:
            run(*right[r])
        out.append(3)
    out.append(3)
    for t in under:
        run(under_col, CYAN, [help_code(x) for x in t])
        out.append(3)
    out.append(0xFF)
    return bytes(out)


def sec_help(instr, fields=None):
    """the H section, Help's pages for this game: a line is 0 (text, column 3, 36
    letters at most) or 1 (a heading, column 1; a blank row goes under it), its
    codes and a 0; $ff ends a page, $fe the lot"""
    out = bytearray(order_page(fields) if fields and fields.get('BUY') else b'')
    if not instr.strip():
        return bytes(out + bytes([0xFE]))
    for page in instr.split('----'):
        rows = 0
        for line in page.strip('\n').split('\n'):
            head = line.startswith('#')
            t = line[1:] if head else line
            if len(t) > (38 if head else 36):
                raise SystemExit(f'c26: Help line too long ({len(t)}): {t!r}')
            out.append(1 if head else 0)
            out += bytes(help_code(c) for c in t) + b'\0'
            rows += 1
            if head:
                out += b'\0\0'
                rows += 1
        if rows > 19:
            raise SystemExit(f'c26: a Help page has {rows} rows (19 at most)')
        out.append(0xFF)
    out.append(0xFE)
    if len(out) > 2048:
        raise SystemExit(f'c26: Help pages take {len(out)} bytes (2048 at most)')
    return bytes(out)


def capture(rom, frames, top, hz, region, seed=7, inputs=None, coll_top=None):
    """2600 frames from the reference model, as C64 color numbers 160 x 192;
    the joysticks played by inputs (a JSON file of runs: frames, SWCHA, SWCHB,
    INPT4, INPT5) when there is one, else by the random test script"""
    import ref2600
    import tia
    import palette
    import scripts
    lpf = 312 if hz == 50 else 262
    nf = max(frames) + 2
    script = scripts.make(seed)
    if inputs:
        import json
        plan = [r[1:] for r in json.load(open(inputs))['runs'] for _ in range(r[0])]
        script = lambda f: tuple(plan[min(f, len(plan) - 1)])  # noqa: E731
    log = ref2600.run(open(rom, 'rb').read(), 10 ** 9, 76 * lpf * (nf + 2),
                      script=script, lpf=lpf, coll_top=coll_top)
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


def fpi_picture(path):
    """a screenshot the loader wrote (.fpi: 384 x 256, the picture at row 32,
    column 32, each pixel twice) -> a game picture (160 x 192, row by row,
    left pixel in the high nibble)"""
    b = open(path, 'rb').read()
    if b[:4] != b'FPIC' or len(b) != 16 + 49152:
        raise SystemExit(f'c26: {path}: not a C64U 2600 screenshot (.fpi)')
    px = b[16:]
    return bytes((px[(32 + r) * 192 + 16 + 2 * x] & 0xF0) | (px[(32 + r) * 192 + 17 + 2 * x] >> 4)
                 for r in range(192) for x in range(80))


def sec_pictures(pics, seed):
    blobs = [scramble(lz.pack(p), seed) for p in pics]
    if len(blobs) > 32 or any(len(b) > 0x1100 for b in blobs):
        raise SystemExit('c26: at most 32 pictures, each packing to 4352 bytes at most')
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


def pack(rom, bdir, gdir, out, loader='0.2', seed=0x2600):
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
    kind = {8192: 2, 16384: 2, 32768: 1}.get(os.path.getsize(rom), 0)
    flags = (0, F_BANKED, F_BANKED | F_MULTI)[kind] | (F_COLL if os.path.exists(os.path.join(gdir, 'collisions')) else 0)
    if '2 JOYSTICKS' in fields.get('CONTROLS', '').upper() or fields.get('PLAYERS', '1') != '1':
        flags |= F_TWO

    meta = kv([(k, fields[k]) for k in META_KEYS if k in fields and not fields[k].upper().startswith('TODO')])
    eng = [('TOPLINE', top), ('GSUB', gsub.group(1) if gsub else ''), ('HZ', hz)]
    if hmask:
        eng.append(('HMASK', '$' + hmask.group(1)))
    eng = kv(eng)

    frames = [int(x) for x in re.findall(r'\d+', fields.get('SCREENSHOT', ''))] \
        if not fields.get('SCREENSHOT', 'TODO').upper().startswith('TODO') else []
    shots = os.path.join(gdir, 'shots.json')
    pics = capture(rom, frames, top, hz, region, inputs=shots if os.path.exists(shots) else None,
                   coll_top=top if flags & F_COLL else None) if frames else []
    for name in fields.get('PICTUREFILE', '').split():   # screenshots (.fpi) as game pictures too
        pics.append(fpi_picture(os.path.join(gdir, name)))
    if pics:                                     # (the loader's F5 SHOTS: how many)
        meta += kv([('PICTURES', len(pics))])

    import engine
    prg = open(os.path.join(bdir, 'game.prg'), 'rb').read()
    variant = engine.VARIANTS.get((kind, bool(flags & F_COLL)))
    base = engine.load_base(variant) if variant is not None else None
    if base is None:
        raise SystemExit(f'c26: no engine image for this kind of game (variant {variant}): '
                         'build the loader first (tools/release.sh)')
    secs = [(b'M', 0, meta), (b'E', 0, eng),
            (b'H', S_PACKED | S_SCRAMBLED, scramble(lz.pack(sec_help(instr, fields)), seed)),  # (to v0.11: I, capitals)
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
    fl = [n for b, n in ((1, 'bank-switched'), (2, 'collisions'), (4, 'two joysticks'), (8, '8K or 16K')) if h['flags'] & b]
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
        d = pack(a[1], a[2], a[3], a[4], opts.get('--loader', '0.2'), int(opts.get('--seed', '9728')))
        print(f'wrote a .c26 ({len(d)} bytes) to {a[4]}')
    elif a[0] == 'info':
        info(a[1])
    elif a[0] == 'unpack':
        unpack(a[1], a[2])
    else:
        raise SystemExit(__doc__)
