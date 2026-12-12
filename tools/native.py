"""C64U 2600 Loader - native code for the busiest parts of interpreted banks.
by Chris Kewl

Bank-switched games run their small helper banks (Strike Zone: 1, 2 and 6,
called every frame) in the 2600 CPU interpreter, about 100 C64
instructions per 2600 instruction. This converts the code those banks
spend their time in (a profile: GAMEDIR/hot.txt, from test/m3test.py
HOTLOG) to native code, as recomp.py does for bank 0, and puts it in the
bank 0 image's code bytes. Bank 0 runs as converted code from elsewhere,
so only its data is read there (checked: the code bytes it lists are
never read as data).

The interpreter asks the native code at every jump, branch, call and
return (interp.asm inewpc -> NATLOOK -> nlook in src/native.asm); a place
the native code doesn't cover goes back to the interpreter (nexit).

usage:
  native.py prep BUILDDIR GAMEDIR
      before the first assembly: where the native code goes (natdef.asm:
      NATIVE, NATEND, NATLOOK); without GAMEDIR/hot.txt everything stays
      in the interpreter
  native.py build ROM BUILDDIR LABELFILE GAMEDIR ROMFILE [--resident 1,2,6]
      converts against LABELFILE's labels and writes the code into
      ROMFILE (the bank 0 image assembled at $1000)
"""
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import recomp  # noqa: E402

SKIP = re.compile(r'^(L_|T_|IOS_|rh_|HMASK$|C64COL$|C64ALT$)')
MINRUN = 512                      # smallest stretch of code bytes worth using


def labels(path):
    L = {}
    for line in open(path):
        m = re.match(r'\s*\.?([A-Za-z_]\w*)\s*=\s*\$([0-9a-fA-F]+)', line)
        if m:
            L[m.group(1)] = int(m.group(2), 16)
    return L


def free_runs(game_asm):
    """bank 0 code bytes no instruction reads as data (offsets in the 4K
    image): stretches of them, largest first"""
    code, read = set(), set()
    for line in open(game_asm):
        m = re.search(r'; \$([0-9a-f]{4}) (\w+) (\w+) (\S+)', line)
        if not m:
            continue
        a, mn, md = int(m.group(1), 16), m.group(2), m.group(3)
        for i in range(recomp.MODES[md]):
            code.add((a + i) & 0xFFF)
        if md in ('abs', 'abx', 'aby') and m.group(4) != 'None' and mn not in ('JMP', 'JSR'):
            v = int(m.group(4), 16)
            if v & 0x1000:
                read |= {v & 0xFFF} if md == 'abs' else {(v + i) & 0xFFF for i in range(256)}
    free = sorted(x for x in code - read if x < 0xF80)
    runs, s, p = [], None, None
    for x in free:
        if p is not None and x == p + 1:
            p = x
            continue
        if s is not None:
            runs.append((s, p + 1))
        s = p = x
    if s is not None:
        runs.append((s, p + 1))
    return sorted(runs, key=lambda r: r[0] - r[1])


def prep(bdir, gdir):
    with open(os.path.join(bdir, 'natdef.asm'), 'w') as f:
        hot = os.path.join(gdir, 'hot.txt')
        runs = free_runs(os.path.join(bdir, 'game.asm')) if os.path.exists(hot) else []
        if runs and runs[0][1] - runs[0][0] >= MINRUN:
            a, b = runs[0]
            f.write("; native code for the interpreted banks (tools/native.py), in bank 0's code bytes\n")
            f.write(f"NATIVE  = ${0x1000 + a:04x}\nNATEND  = ${0x1000 + b:04x}\nNATLOOK = NATIVE\n")
        else:
            f.write("NATIVE  = 0\nNATLOOK = inewpc0                ; (no native code: all interpreted)\n")


def bank_entries(rom, b):
    """where the other banks' switches to bank b land in it"""
    ent = set()
    for sb in range(8):
        img = rom[sb * 4096:(sb + 1) * 4096]
        for off in range(0x1000 - 3):
            if img[off] in (0xAD, 0xAE, 0xAC, 0x2C) and (img[off + 1] | img[off + 2] << 8) & 0x1FFF == 0x1FF4 + b:
                ent.add(0xF000 | (off + 3))
    return ent


def all_starts(insts, extra):
    s = set(extra)
    for a, (op, m, md, cyc, opd) in insts.items():
        if md == 'rel':
            off = opd[0] - 256 if opd[0] > 127 else opd[0]
            s.add(0xF000 | ((a + 2 + off) & 0xFFF))
        if m in ('JMP', 'JSR') and md == 'abs':
            s.add(0xF000 | ((opd[0] | opd[1] << 8) & 0xFFF))
        if m == 'JSR':
            s.add(a + 3)
    return s


def unsuited(a, inst):
    """instructions left to the interpreter"""
    op, m, md, cyc, opd = inst
    if md in ('izx', 'izy', 'ind') or m in ('RTI', 'BRK'):
        return True                         # pointers may lead into the bank's ROM
    if md in ('abs', 'abx', 'aby') and m not in ('JMP', 'JSR'):
        v = opd[0] | opd[1] << 8
        kind, _ = recomp.classify(v)
        if kind in ('tia', 'riot') and m in recomp.RMW:
            return True
        if kind == 'rom' and md != 'abs' and (v & 0xFFF) + 255 >= 0xFF4 and (v & 0xFFF) <= 0xFFB:
            return True                     # indexed: might switch banks
    if md in ('zp', 'zpx', 'zpy') and opd[0] < 0x80 and m in recomp.RMW:
        return True
    return False


def blocks(insts, starts, counts):
    """straight runs of instructions, each with its run count; cut where
    the interpreter must take over"""
    out, cur = [], []
    for a in sorted(insts):
        inst = insts[a]
        if cur and (a in starts or a != cur[-1] + recomp.MODES[insts[cur[-1]][2]]):
            out.append(cur)
            cur = []
        if unsuited(a, inst):
            if cur:
                out.append(cur)
            cur = []
            continue
        cur.append(a)
        if inst[1] in recomp.BRANCH_INV or inst[1] in ('JMP', 'JSR', 'RTS'):
            out.append(cur)
            cur = []
    if cur:
        out.append(cur)
    return [(max(counts.get(a, 0) for a in bl), bl) for bl in out]


def convert(rom, b, hot, starts, base, io, itail):
    """bank b's chosen instructions as ACME lines (labels N<b>_xxxx)"""
    img = rom[b * 4096:(b + 1) * 4096]
    full = recomp.trace(img, [])
    recomp.ROMBASE = 0x1000
    recomp.BANKED, recomp.OVERLAY, recomp.CURBANK = True, False, b
    recomp.RTSJMP = 'nrts'

    def hook(op, m, val, src):
        off = val & 0xFFF
        if m in recomp.STORES:
            return f"        ; {src} (a store to ROM: nothing)"
        if off >= 0xF80:
            ad = itail + off - 0xF80
            return f"        !byte ${op:02x}, ${ad & 0xFF:02x}, ${ad >> 8:02x}   {src}"
        ad = base + off
        if io:
            return f"        +NIOR ${op:02x}, ${ad:04x}   {src}"
        return f"        !byte ${op:02x}, ${ad & 0xFF:02x}, ${ad >> 8:02x}   {src}"

    recomp.ROMHOOK = hook
    out, _, _, st = recomp.translate(img, hot, starts)
    out = recomp.compact_io(out)
    txt = "\n".join(out)
    txt = re.sub(r'\bL_([0-9a-f]{4})\b', rf'N{b}_\1', txt)
    txt = re.sub(r'\bT_(\d+)\b', rf'N{b}T_\1', txt)
    txt = re.sub(r'\bIOS_(\d+)\b', rf'N{b}S_\1', txt)
    defined = set(re.findall(rf'^(N{b}_[0-9a-f]{{4}})\s*$', txt, re.M))
    used = set(re.findall(rf'\b(N{b}_[0-9a-f]{{4}})\b', txt))
    stubs = []
    for lab in sorted(used - defined):
        a = int(lab[-4:], 16)
        stubs += [lab, "        jsr nexit", f"        !word ${0x1000 | (a & 0xFFF):04x}"]
    entries = sorted(a for a in hot if a in st)
    return txt + "\n" + "\n".join(stubs) + "\n", entries


def nat_table(entries, mask):
    """hash: key hi = bank * 16 + address bits 8-11, slot = (hi ^ lo) & mask"""
    n = mask + 1
    slots = [None] * n
    for b, a in entries:
        kh, kl = b << 4 | (a >> 8 & 15), a & 255
        k = (kh ^ kl) & mask
        while slots[k] is not None:
            k = (k + 1) & mask
        slots[k] = (b, a, kh, kl)
    out = []
    for name, f in (('natkh', lambda s: f"${s[2]:02x}"), ('natkl', lambda s: f"${s[3]:02x}"),
                    ('natjl', lambda s: f"<N{s[0]}_{s[1]:04x}"), ('natjh', lambda s: f">N{s[0]}_{s[1]:04x}")):
        out.append(name)
        vals = [f(s) if s else "0" for s in slots]
        for i in range(0, n, 16):
            out.append("        !byte " + ", ".join(vals[i:i + 16]))
    return out


def bank_layout(bdir):
    """per bank: (C64 address expression of its image, under I/O?) from banks.asm"""
    s = open(os.path.join(bdir, 'banks.asm')).read()
    lol = re.search(r'^bk_lol\s+!byte (.*)$', s, re.M).group(1).split(',')
    bio = [int(x) for x in re.search(r'^bk_io\s+!byte (.*)$', s, re.M).group(1).split(',')]
    exprs = [re.match(r'\s*<\((.*)\)', x).group(1) for x in lol]
    return exprs, bio


def build(rom_path, bdir, lblfile, gdir, romfile, res):
    L = labels(lblfile)
    if not L.get('NATIVE'):
        return
    rom = open(rom_path, 'rb').read()
    counts = {}
    for line in open(os.path.join(gdir, 'hot.txt')):
        if line.startswith('#') or not line.strip():
            continue
        b, p, c = line.split()
        counts.setdefault(int(b), {})[0xF000 | (int(p, 16) & 0xFFF)] = int(c)
    exprs, bio = bank_layout(bdir)
    with open(os.path.join(bdir, 'syms.asm'), 'w') as f:
        f.write("; main program labels for the native code\n")
        for k in sorted(L):
            if not SKIP.match(k):
                f.write(f"{k} = ${L[k]:02x}\n" if L[k] < 256 else f"{k} = ${L[k]:04x}\n")
    banks = {}
    for b in res:
        img = rom[b * 4096:(b + 1) * 4096]
        ent = bank_entries(rom, b)
        cb = counts.get(b, {})
        full = recomp.trace(img, list(ent | set(cb)))
        st = all_starts(full, ent)
        base = eval(re.sub(r'[A-Za-z_]\w*', lambda m: str(L[m.group(0)]), exprs[b]))
        banks[b] = (full, st, base, bio[b], blocks(full, st, cb))
    allbl = sorted(((c, b, bl) for b in banks for c, bl in banks[b][4] if c > 0), key=lambda x: -x[0])
    total = sum(sum(counts.get(b, {}).values()) for b in res) or 1

    def attempt(k, write=False):
        chosen = allbl[:k]
        parts, ents = [], []
        for b in res:
            full, st, base, io, _ = banks[b]
            hot = {a: full[a] for c, bb, bl in chosen if bb == b for a in bl}
            if not hot:
                continue
            txt, e = convert(rom, b, hot, st, base, io, L['ITAIL'])
            parts.append(f"; ---- bank {b}\n" + txt)
            ents += [(b, a) for a in e]
        mask = 15
        while (mask + 1) * 3 // 4 < len(ents):
            mask = mask * 2 + 1
        src = ['        !to "native.bin", plain', '        !source "syms.asm"', '        !source "macros.asm"',
               f'NATMASK = ${mask:02x}', '        * = NATIVE', '        !source "native.asm"']
        src += nat_table(ents, mask) + parts + ['natend',
                                                '        !if natend > NATEND { !error "native code too big" }']
        open(os.path.join(bdir, 'natw.asm'), 'w').write("\n".join(src) + "\n")
        r = subprocess.run(['acme', '-l', 'native.lbl', 'natw.asm'], cwd=bdir, capture_output=True, text=True)
        errs = [x for x in (r.stdout + r.stderr).splitlines() if 'Error' in x]
        if errs and not any('too big' in x for x in errs):
            raise SystemExit("native: " + "\n".join(errs[:10]))
        ok = not errs and r.returncode == 0
        cov = sum(counts[b].get(a, 0) for c, b, bl in chosen for a in bl)
        return ok, cov, len(ents), mask

    lo, hi = 0, len(allbl)          # largest k that fits
    while lo < hi:
        mid = (lo + hi + 1) // 2
        if attempt(mid)[0]:
            lo = mid
        else:
            hi = mid - 1
    ok, cov, nent, mask = attempt(lo)
    if not ok:
        raise SystemExit("native: nothing fits")
    data = open(os.path.join(bdir, 'native.bin'), 'rb').read()
    img = bytearray(open(romfile, 'rb').read())
    at = L['NATIVE'] - 0x1000
    img[at:at + len(data)] = data
    open(romfile, 'wb').write(img)
    print(f"native: {lo} of {len(allbl)} blocks, {100 * cov / total:.1f}% of the interpreted instructions, "
          f"{len(data)} bytes at ${L['NATIVE']:04x} (room {L['NATEND'] - L['NATIVE']}), {nent} ways in")


def main():
    a = sys.argv[1:]
    if a and a[0] == 'prep':
        prep(a[1], a[2])
    elif a and a[0] == 'build':
        opts = dict(zip(a[6::2], a[7::2]))
        res = [int(x) for x in opts.get('--resident', '1,2,6').split(',') if x]
        build(a[1], a[2], a[3], a[4], a[5], res)
    else:
        raise SystemExit(__doc__)


if __name__ == '__main__':
    main()
