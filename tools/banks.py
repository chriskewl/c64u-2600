"""C64U 2600 Loader - bank layout for 32K F4 games (8 banks of 4K).
by Chris Kewl

Bank 0 is translated to native code (recomp.py, given bank0.rom). The other
banks run in the interpreter (src/interp.asm):
  - resident banks (small routines called every frame) stay in C64 memory,
    packed under the I/O area at $D000 where they fit, else in the code
    segment; their last 128 bytes ($F80-$FFF: the bank-switch stubs) are
    merged into one shared 128-byte block
  - window banks (whole-screen kernels, used one at a time) wait in the REU
    and are copied to the window at $F000 when called

usage: banks.py ROM OUTDIR --resident 1,2,6 --window 3,4,5,7
writes OUTDIR/bank0.rom, resio.bin, resmain.bin, tail.bin, reu.bin,
banks.asm (tables for interp.asm and main.asm), exits.txt (bank-0
addresses execution returns to from the other banks).
"""
import argparse
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lz

HOT0, HOT1 = 0x1FF4, 0x1FFB
TAILOFF = 0xF80
WINLEN = 0xFFA            # $F000-$FFF9: the C64 vectors stay
IOBASE, IOLEN = 0xD000, 0x1000


def content_len(img):
    """bytes up to the last non-$FF byte below the stub area"""
    n = TAILOFF
    while n > 0 and img[n - 1] == 0xFF:
        n -= 1
    return n


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('rom')
    ap.add_argument('out')
    ap.add_argument('--resident', default='1,2,6')
    ap.add_argument('--window', default='3,4,5,7')
    ap.add_argument('--code', action='append', default=[],
                    help='BANK=FILE: converted code of a window bank (copied to OVL)')
    a = ap.parse_args()
    rom = open(a.rom, 'rb').read()
    if len(rom) != 32768:
        raise SystemExit("banks.py: needs a 32K (F4) ROM")
    banks = [rom[i * 4096:(i + 1) * 4096] for i in range(8)]
    res = [int(x) for x in a.resident.split(',') if x]
    win = [int(x) for x in a.window.split(',') if x]
    if sorted([0] + res + win) != list(range(8)):
        raise SystemExit("banks.py: resident + window must be banks 1-7, each once")
    os.makedirs(a.out, exist_ok=True)
    open(os.path.join(a.out, 'bank0.rom'), 'wb').write(banks[0])

    # shared tail of the resident banks
    tail = [None] * 128
    for b in res:
        for i, v in enumerate(banks[b][TAILOFF:]):
            if v == 0xFF:
                continue
            if tail[i] is not None and tail[i] != v:
                raise SystemExit(f"banks.py: resident bank tails clash at ${TAILOFF + i:03x}")
            tail[i] = v
    tail = bytes(0xFF if v is None else v for v in tail)
    open(os.path.join(a.out, 'tail.bin'), 'wb').write(tail)

    # resident banks: under I/O while they fit, the rest in the code segment
    resio, resmain = b'', b''
    place = {}                       # bank -> ('io', offset) | ('main', offset)
    for b in sorted(res, key=lambda b: -content_len(banks[b])):
        n = content_len(banks[b])
        if len(resio) + n <= IOLEN:
            place[b] = ('io', len(resio))
            resio += banks[b][:n]
        else:
            place[b] = ('main', len(resmain))
            resmain += banks[b][:n]
    open(os.path.join(a.out, 'resio.bin'), 'wb').write(resio)
    open(os.path.join(a.out, 'resio.lz'), 'wb').write(lz.pack(resio))
    open(os.path.join(a.out, 'resmain.bin'), 'wb').write(resmain)

    # window banks in the REU: content, then the stub area ($F80-$FF9)
    # (packed in the .prg, one stream per bank, unpacked into the REU at start)
    code = {}
    for c in a.code:
        b, f = c.split('=', 1)
        code[int(b)] = open(f, 'rb').read()
    reu = b''
    packed = b''
    wseg = {}
    zoff = []
    for b in win:
        n = content_len(banks[b])
        cb = code.get(b, b'')
        wseg[b] = (len(reu), n, len(cb), n + (WINLEN - TAILOFF) + len(cb))
        seg = banks[b][:n] + banks[b][TAILOFF:WINLEN] + cb
        reu += seg
        zoff.append(len(packed))
        packed += lz.pack(seg)
    open(os.path.join(a.out, 'reu.bin'), 'wb').write(reu)
    open(os.path.join(a.out, 'reu.lz'), 'wb').write(packed)

    # where execution comes back to bank 0: after each stub's switch to bank 0
    exits = set()
    for b in range(1, 8):
        img = banks[b]
        for off in range(0, 0xFFD):
            if img[off] in (0xAD, 0xAE, 0xAC, 0x2C, 0x8D, 0x8E, 0x8C, 0x0C):
                t = img[off + 1] | img[off + 2] << 8
                if t & 0x1FFF == HOT0:
                    exits.add(0xF000 | ((off + 3) & 0xFFF))
    open(os.path.join(a.out, 'exits.txt'), 'w').write(' '.join('%04x' % x for x in sorted(exits)) + '\n')

    # tables for the interpreter: low base (C64 address of bank offset 0),
    # tail base, under-I/O flag, window index
    lo, tb, io, wi = [], [], [], []
    for b in range(8):
        if b == 0:
            lo.append('$1000'); tb.append('$1f80'); io.append('0'); wi.append('$ff')
        elif b in place:
            kind, off = place[b]
            lo.append(f'RESIO+{off}' if kind == 'io' else f'RESMAIN+{off}')
            tb.append('ITAIL'); io.append('1' if kind == 'io' else '0'); wi.append('$ff')
        else:
            lo.append('$f000'); tb.append('$ff80'); io.append('0'); wi.append(str(win.index(b)))
    L = []
    L.append("; generated by banks.py: bank layout for the interpreter")
    L.append("RESIO   = $%04x" % IOBASE)
    L.append("RESIOLEN = %d" % len(resio))
    L.append("REULEN  = %d" % len(reu))
    L.append("REUZLEN = %d" % len(packed))
    L.append("NWIN    = %d" % len(win))
    L.append("bk_lol  !byte " + ", ".join(f"<({x})" for x in lo))
    L.append("bk_loh  !byte " + ", ".join(f">({x})" for x in lo))
    L.append("bk_tbl  !byte " + ", ".join(f"<({x})" for x in tb))
    L.append("bk_tbh  !byte " + ", ".join(f">({x})" for x in tb))
    L.append("bk_io   !byte " + ", ".join(io))
    L.append("bk_win  !byte " + ", ".join(wi))
    # per window bank: REU offset (24-bit), content length, stub length
    for name, f in (('wn_ol', lambda s: s[0] & 0xFF), ('wn_om', lambda s: (s[0] >> 8) & 0xFF),
                    ('wn_oh', lambda s: s[0] >> 16), ('wn_ll', lambda s: s[1] & 0xFF),
                    ('wn_lh', lambda s: s[1] >> 8)):
        L.append(f"{name:8s}!byte " + ", ".join(str(f(wseg[b])) for b in win))
    for name, f in (('wn_cl', lambda s: s[2] & 0xFF), ('wn_ch', lambda s: s[2] >> 8),
                    ('wn_tl', lambda s: s[3] & 0xFF), ('wn_th', lambda s: s[3] >> 8)):
        L.append(f"{name:8s}!byte " + ", ".join(str(f(wseg[b])) for b in win))
    L.append("wn_zl   !byte " + ", ".join(str(z & 0xFF) for z in zoff))
    L.append("wn_zh   !byte " + ", ".join(str(z >> 8) for z in zoff))
    L.append('        !source "natdef.asm"     ; native code for these banks (tools/native.py prep)')
    open(os.path.join(a.out, 'banks.asm'), 'w').write("\n".join(L) + "\n")
    print(f"banks: resident {res} ({len(resio)} bytes under I/O, {len(resmain)} in main), "
          f"window {win} ({len(reu)} bytes in the REU, {len(packed)} packed; code {sorted((b, len(c)) for b, c in code.items())}), exits {sorted(hex(x) for x in exits)}")


if __name__ == '__main__':
    main()
