"""C64U 2600 Loader - recompiler (milestone 1).

Turns a 4K Atari 2600 ROM into 6502 source (ACME) that runs on the C64
with the runtime in runtime.asm:
  - every instruction gets a label L_xxxx (2600 address)
  - TIA/RIOT accesses become runtime calls; reads go through 'tval'
  - the 2600 stack is emulated in 2600 RAM (fsp), so the C64 stack
    belongs to the runtime; JSR/RTS/PHA/PLA/PHP/PLP/TXS/TSX translated
  - 2600 cycles are counted per instruction and added before every
    I/O access, branch, jump and block start
  - an RTS dispatch table maps every 2600 code address to its label
Indexed page-crossing extra cycles are not counted (static counting).
"""
import sys

MODES = {'imp': 1, 'acc': 1, 'imm': 2, 'zp': 2, 'zpx': 2, 'zpy': 2, 'izx': 2,
         'izy': 2, 'rel': 2, 'abs': 3, 'abx': 3, 'aby': 3, 'ind': 3}
TABLE = """ADC 69imm2 65zp3 75zpx4 6Dabs4 7Dabx4 79aby4 61izx6 71izy5
AND 29imm2 25zp3 35zpx4 2Dabs4 3Dabx4 39aby4 21izx6 31izy5
ASL 0Aacc2 06zp5 16zpx6 0Eabs6 1Eabx7
BCC 90rel2
BCS B0rel2
BEQ F0rel2
BIT 24zp3 2Cabs4
BMI 30rel2
BNE D0rel2
BPL 10rel2
BRK 00imp7
BVC 50rel2
BVS 70rel2
CLC 18imp2
CLD D8imp2
CLI 58imp2
CLV B8imp2
CMP C9imm2 C5zp3 D5zpx4 CDabs4 DDabx4 D9aby4 C1izx6 D1izy5
CPX E0imm2 E4zp3 ECabs4
CPY C0imm2 C4zp3 CCabs4
DEC C6zp5 D6zpx6 CEabs6 DEabx7
DEX CAimp2
DEY 88imp2
EOR 49imm2 45zp3 55zpx4 4Dabs4 5Dabx4 59aby4 41izx6 51izy5
INC E6zp5 F6zpx6 EEabs6 FEabx7
INX E8imp2
INY C8imp2
JMP 4Cabs3 6Cind5
JSR 20abs6
LDA A9imm2 A5zp3 B5zpx4 ADabs4 BDabx4 B9aby4 A1izx6 B1izy5
LDX A2imm2 A6zp3 B6zpy4 AEabs4 BEaby4
LDY A0imm2 A4zp3 B4zpx4 ACabs4 BCabx4
LSR 4Aacc2 46zp5 56zpx6 4Eabs6 5Eabx7
NOP EAimp2
ORA 09imm2 05zp3 15zpx4 0Dabs4 1Dabx4 19aby4 01izx6 11izy5
PHA 48imp3
PHP 08imp3
PLA 68imp4
PLP 28imp4
ROL 2Aacc2 26zp5 36zpx6 2Eabs6 3Eabx7
ROR 6Aacc2 66zp5 76zpx6 6Eabs6 7Eabx7
RTI 40imp6
RTS 60imp6
SBC E9imm2 E5zp3 F5zpx4 EDabs4 FDabx4 F9aby4 E1izx6 F1izy5
SEC 38imp2
SED F8imp2
SEI 78imp2
STA 85zp3 95zpx4 8Dabs4 9Dabx5 99aby5 81izx6 91izy6
STX 86zp3 96zpy4 8Eabs4
STY 84zp3 94zpx4 8Cabs4
TAX AAimp2
TAY A8imp2
TSX BAimp2
TXA 8Aimp2
TXS 9Aimp2
TYA 98imp2
LAX A7zp3 B7zpy4 AFabs4 BFaby4 A3izx6 B3izy5
SAX 87zp3 97zpy4 8Fabs4 83izx6
NOP 04zp3 44zp3 64zp3 14zpx4 34zpx4 54zpx4 74zpx4 D4zpx4 F4zpx4 80imm2 82imm2 89imm2 C2imm2 E2imm2 0Cabs4 1Cabx4 3Cabx4 5Cabx4 7Cabx4 DCabx4 FCabx4 1Aimp2 3Aimp2 5Aimp2 7Aimp2 DAimp2 FAimp2"""
OPS = {}
ZPOP = {}          # mnemonic -> zero-page opcode (for rewriting reads to tval)
for line in TABLE.splitlines():
    p = line.split()
    for t in p[1:]:
        op = int(t[:2], 16)
        md = t[2:-1]
        OPS[op] = (p[0], md, int(t[-1]))
        if md == 'zp' and p[0] not in ZPOP:
            ZPOP[p[0]] = op
BRANCH_INV = {'BCC': 'BCS', 'BCS': 'BCC', 'BEQ': 'BNE', 'BNE': 'BEQ',
              'BMI': 'BPL', 'BPL': 'BMI', 'BVC': 'BVS', 'BVS': 'BVC'}
STORES = {'STA', 'STX', 'STY', 'SAX'}
RMW = {'ASL', 'LSR', 'ROL', 'ROR', 'INC', 'DEC'}


BADOPS = []
ROMBASE = 0xF000          # where the 2600 ROM copy sits on the C64
BANKED = False            # F4 bank 0: hotspot accesses hand over to the interpreter
OVERLAY = False           # a converted screen bank: ROM pointers read the window
CURBANK = 0               # the bank being translated
HOT0, HOT1 = 0x1FF4, 0x1FFB
ROMHOOK = None            # native.py: f(op, mnemonic, value, comment) -> line, for ROM accesses
RTSJMP = 'rt_rts'         # where a translated RTS goes
CROSS = ()                # multi.py: instructions whose indexed read can go across a page
ONE = ()                 # multi.py: instructions the interpreter runs, one at a time
MULTI = None              # multi.py (8K and 16K games): the high bits of this bank's addresses ($f000, $d000...)


def trace(rom, entries):
    def rd(a):
        return rom[a & 0xFFF]
    insts = {}
    work = list(entries)
    while work:
        a = work.pop()
        while True:
            a = 0xF000 | (a & 0xFFF)
            if a in insts:
                break
            op = rd(a)
            if op not in OPS:
                # data reached through a guessed entry point (jump-table
                # expansion): stop here with a trap, like BRK
                insts[a] = (op, 'BRK', 'imp', 7, [])
                BADOPS.append(a)
                break
            m, md, cyc = OPS[op]
            L = MODES[md]
            opd = [rd(a + i) for i in range(1, L)]
            insts[a] = (op, m, md, cyc, opd)
            if md == 'rel':
                off = opd[0] - 256 if opd[0] > 127 else opd[0]
                work.append(a + 2 + off)
            if MULTI is not None and md == 'abs':
                w = (opd[0] | opd[1] << 8) & 0x1FFF
                if m in ('JMP', 'JSR'):
                    if not w & 0x1000:       # into the 2600's RAM: the interpreter
                        if m == 'JMP':
                            break
                        a += L
                        continue
                elif HOT0 <= w <= HOT1 and w - HOT0 != CURBANK:
                    break                    # the next instruction is another bank's
            if m == 'JSR':
                work.append(opd[0] | opd[1] << 8)
            if m == 'JMP' and md == 'abs':
                a = opd[0] | opd[1] << 8
                continue
            if m in ('RTS', 'RTI', 'BRK') or (m == 'JMP'):
                break
            a += L
    return insts


def classify(addr):
    """2600 address -> ('rom'|'tia'|'riot'|'ram', value)"""
    a = addr & 0x1FFF
    if a & 0x1000:
        return 'rom', ROMBASE | (a & 0xFFF)
    if a & 0x80 == 0:
        return 'tia', a & 0x7F
    if a & 0x200:
        return 'riot', a & 0x1F
    return 'ram', a & 0xFF


A_READS = {'ADC', 'AND', 'CMP', 'EOR', 'ORA', 'SBC', 'STA', 'BIT', 'PHA', 'TAX',
           'TAY', 'SAX'}
A_WRITES = {'LDA', 'PLA', 'TXA', 'TYA', 'LAX'}


def live_a(insts):
    """Backward dataflow: is the 2600 accumulator live on entry to each
    instruction? Unknown successors (RTS, gaps, indirect jumps) count as live."""
    succ = {}
    for a, (op, m, md, cyc, opd) in insts.items():
        L = MODES[md]
        nxt = a + L
        ss = []
        unknown = False
        if m in BRANCH_INV:
            off = opd[0] - 256 if opd[0] > 127 else opd[0]
            ss = [nxt, 0xF000 | ((a + 2 + off) & 0xFFF)]
        elif m == 'JMP' and md == 'abs':
            ss = [0xF000 | ((opd[0] | opd[1] << 8) & 0xFFF)]
        elif m == 'JSR':
            ss = [0xF000 | ((opd[0] | opd[1] << 8) & 0xFFF)]
        elif m in ('JMP', 'RTS', 'RTI', 'BRK'):
            unknown = True
        else:
            ss = [nxt]
        if any(t not in insts for t in ss):
            unknown = True
        succ[a] = ([t for t in ss if t in insts], unknown)
    live = {a: False for a in insts}
    changed = True
    while changed:
        changed = False
        for a in sorted(insts, reverse=True):
            op, m, md, cyc, opd = insts[a]
            if m in A_READS or (md == 'acc'):
                v = True
            elif m in A_WRITES:
                v = False
            else:
                ss, unk = succ[a]
                v = unk or any(live[t] for t in ss)
            if v and not live[a]:
                live[a] = True
                changed = True
    return live


def addc_lines(n, live):
    out = []
    while n > 0:
        k = min(n, 64)
        out.append(f"        +{'ADDC' if live or OVERLAY or MULTI is not None else 'ADDCF'} {k}")   # (smaller in screen banks)
        n -= k
    return out


def wait_loop(insts, a, cyc, flag, e):
    """a loop at a that waits for the timer (or its flag): runtime.asm's wskip
    takes the clock most of the way"""
    n, per, c = a + 3, cyc, None
    if n in insts and insts[n][1] in ('CMP', 'CPX', 'CPY') and insts[n][2] == 'imm' and not flag:
        c = insts[n][4][0]
        n, per = n + 2, per + 2
    if n not in insts or insts[n][2] != 'rel':
        return
    b, d = insts[n][1], insts[n][4][0]
    if 0xF000 | ((n + 2 + d - 256 * (d > 127)) & 0xFFF) != a:
        return
    per += 3 + (((n + 2) ^ a) & 0xFF00 != 0)
    if flag:
        m, f = (0, 0) if b == 'BPL' else (None, 0)
    elif c is not None:
        m, f = (c + 1, 0) if b in ('BNE', 'BCS') and c < 255 else (None, 0)
    else:
        m, f = {'BNE': (1, 0), 'BPL': (0, 0x80), 'BMI': (0x80, 0)}.get(b, (None, 0))
    if m is not None:
        e('        jsr wskip')
        e(f'        !byte {m}, {per | f}')


def translate(rom, insts, extra_starts=()):
    starts = set(extra_starts)
    starts.add(0xF000 | ((rom[0xFFC] | rom[0xFFD] << 8) & 0xFFF))
    for a, (op, m, md, cyc, opd) in insts.items():
        if md == 'rel':
            off = opd[0] - 256 if opd[0] > 127 else opd[0]
            starts.add(0xF000 | ((a + 2 + off) & 0xFFF))
        if m in ('JMP', 'JSR') and md == 'abs':
            starts.add(0xF000 | ((opd[0] | opd[1] << 8) & 0xFFF))
        if m == 'JSR':
            starts.add(a + 3)
    out = []
    tramp = []
    skip = set()
    pend = 0
    e = out.append
    LIVE = live_a(insts)

    def lv(t):
        return LIVE.get(t, True)

    def flush(live=True):
        nonlocal pend
        out.extend(addc_lines(pend, live))
        pend = 0

    addrs = sorted(insts)
    for a, b in zip(addrs, addrs[1:]):       # code read two ways (a jump into the middle of an instruction):
        if b != a + MODES[insts[a][2]]:      # where the ways meet again
            starts.add(a + MODES[insts[a][2]])
    for i, a in enumerate(addrs):
        op, m, md, cyc, opd = insts[a]
        L = MODES[md]
        if a in starts:
            flush(lv(a))
        e(f"L_{a:04x}")
        val = opd[0] if L == 2 else (opd[0] | opd[1] << 8 if L == 3 else None)
        if a in ONE:                     # this one in the interpreter (multi.py)
            flush(lv(a))
            e(f"        jsr nione   ; ${a:04x} {m} {md}")
            e(f"        !word ${CURBANK << 13 | 0x1000 | (a & 0xFFF):04x}")
            if i + 1 >= len(addrs) or addrs[i + 1] != a + L:
                e(f"        jmp L_{0xF000 | ((a + L) & 0xFFF):04x}   ; fall through")
            continue
        if a in CROSS:
            e(f"        jsr XC_{ {'abx': 'x', 'aby': 'y', 'izy': 'z'}[md]}{opd[0]:02x}")
        src = f"; ${a:04x} {m} {md} {val if val is None else hex(val)}"

        def plain(bytes_):
            nonlocal pend
            e("        !byte " + ", ".join(f"${b:02x}" for b in bytes_) + "   " + src)
            pend += cyc

        # timer spin-wait: L: LDA INTIM / BNE L
        nxt0 = a + L
        if (a in starts and m == 'LDA' and md in ('abs', 'zp') and nxt0 in insts
                and classify(val)[0] == 'riot' and classify(val)[1] & 0x05 == 0x04):
            op2, m2, md2, cyc2, opd2 = insts[nxt0]
            if m2 == 'BNE':
                off2 = opd2[0] - 256 if opd2[0] > 127 else opd2[0]
                if 0xF000 | ((nxt0 + 2 + off2) & 0xFFF) == a:
                    per = cyc + 3 + (1 if ((nxt0 + 2) & 0xFF00) != (a & 0xFF00) else 0)
                    e(f"        +SPIN {cyc}, {per}   {src} (timer wait)")
                    skip.add(nxt0)
                    continue
        if MULTI is not None and a in starts and m in ('LDA', 'LDX', 'LDY', 'BIT') and md == 'abs' and classify(val)[0] == 'riot' and classify(val)[1] & 4:
            wait_loop(insts, a, cyc, classify(val)[1] & 1, e)
        if a in skip:
            e(f"        ; ${a:04x} (part of the timer wait above)")
            if i + 1 >= len(addrs) or addrs[i + 1] != a + L:
                e(f"        jmp L_{0xF000 | ((a + L) & 0xFFF):04x}   ; fall through")
            continue
        if m in BRANCH_INV:
            off = opd[0] - 256 if opd[0] > 127 else opd[0]
            t = 0xF000 | ((a + 2 + off) & 0xFFF)
            extra = 1 + (1 if ((a + 2) & 0xFF00) != (t & 0xFF00) else 0)
            pend += 2
            cnt = pend               # count after the branch, on each path
            pend = 0
            k = len(tramp)
            e(f"        {BRANCH_INV[m]} +   {src}")
            e(f"        jmp T_{k}")
            e("+")
            out.extend(addc_lines(cnt, lv(a + 2)))
            tramp.append((k, cnt + extra, t))
        elif m == 'JMP' and md == 'abs':
            pend += 3
            flush(lv(0xF000 | (val & 0xFFF)))
            e(f"        jmp L_{0xF000 | (val & 0xFFF):04x}   {src}")
        elif m == 'JMP':
            raise SystemExit(f"JMP indirect at ${a:04x} not supported yet")
        elif m == 'JSR':
            pend += 6
            r = a + 2
            if MULTI is not None:
                while pend > 128:
                    e("        +ADDC 64")
                    pend -= 64
                e(f"        jsr ncall   {src}")
                e(f"        !byte {pend}")
                e(f"        !word ${MULTI | (r & 0xFFF):04x}, L_{0xF000 | (val & 0xFFF):04x}")
                pend = 0
                continue
            flush(lv(0xF000 | (val & 0xFFF)))
            e(f"        +EPUSHW ${r:04x}   {src}")
            e(f"        jmp L_{0xF000 | (val & 0xFFF):04x}")
        elif m == 'RTS':
            pend += 6
            flush()
            e(f"        jmp {RTSJMP}   {src}")
        elif m in ('RTI', 'BRK'):
            pend += cyc
            flush()
            e(f"        jmp rt_trap   {src}")
        elif m in ('SEI', 'CLI'):
            pend += 2
            e(f"        ; {src} (dropped)")
        elif m == 'TXS':
            pend += 2
            e(f"        stx fsp   {src}")
        elif m == 'TSX':
            pend += 2
            e(f"        ldx fsp   {src}")
        elif m == 'PHA':
            pend += 3
            flush(lv(a))
            e(f"        +EPHA   {src}")
        elif m == 'PHP':
            pend += 3
            flush(lv(a))
            e(f"        +EPHP   {src}")
        elif m == 'PLA':
            pend += 4
            flush(lv(a))
            e(f"        +EPLA   {src}")
        elif m == 'PLP':
            pend += 4
            flush(lv(a))
            e(f"        +EPLP   {src}")
        elif OVERLAY and md == 'izy' and m not in STORES and op & 3 == 1:
            # (zp),y read: the pointer may hold a $1xxx ROM address
            pend += cyc
            e(f"        +IZYR ${op:02x}, ${opd[0]:02x}   ; {src}")
        elif MULTI is not None and md == 'izy':
            pend += cyc
            e(f"        jsr IZ_{op:02x}_{opd[0]:02x}   {src}")
        elif MULTI is not None and md == 'izx':
            pend += cyc
            e(f"        jsr IX_{op:02x}_{opd[0]:02x}   {src}")
        elif md in ('imp', 'acc', 'imm', 'rel', 'izx', 'izy') or (
                md in ('zp', 'zpx', 'zpy') and val >= 0x80):
            plain([op] + opd)
        elif BANKED and md == 'abs' and HOT0 <= (val & 0x1FFF) <= HOT1:
            # bank switch: do the access, then continue in the interpreter
            nb = (val & 0x1FFF) - HOT0
            if m not in STORES and ROMHOOK:
                pend += cyc
                e(ROMHOOK(op, m, val, src))
            elif m not in STORES:
                plain([op, (ROMBASE | (val & 0xFFF)) & 0xFF, (ROMBASE | (val & 0xFFF)) >> 8])
            else:
                pend += cyc
                e(f"        ; {src} (store to a bank hotspot)")
            if nb != CURBANK:
                flush()
                if MULTI is not None:
                    e(f"        jmp N{nb}_{0xF000 | ((a + L) & 0xFFF):04x}   ; to bank {nb}")
                    continue
                e(f"        +BANKGO {nb}, ${0x1000 | ((a + L) & 0xFFF):04x}   ; to bank {nb}")
                continue
        else:
            kind, v = classify(val)
            # indexed read from just below a 4K block, landing in the ROM
            # (e.g. LDY $EFFF,X): keep it pointing below the ROM copy at $F000
            if (MULTI is None and ROMBASE == 0xF000 and md in ('abx', 'aby') and kind != 'rom' and m not in STORES
                    and (val & 0xFFF) >= 0xF00 and ((val + 0x100) & 0x1000)):
                kind, v = 'rom', 0xE000 | (val & 0xFFF)
            if (MULTI is not None and md in ('abx', 'aby') and kind != 'rom' and m not in STORES
                    and (val & 0xFFF) >= 0xF00 and ((val + 0x100) & 0x1000)):
                kind, val = 'rom', -0x1000 | (val & 0xFFF)     # (a negative offset)
            if md in ('zp', 'zpx', 'zpy'):
                kind, v = ('tia', val) if val < 0x80 else ('ram', val)
            if kind == 'rom' and ROMHOOK:
                pend += cyc
                e(ROMHOOK(op, m, val, src))
            elif kind == 'rom':
                plain([op, v & 0xFF, v >> 8])
            elif kind == 'ram':
                plain([op, v & 0xFF, 0])
            else:
                rid = (v & 0x3F) if kind == 'tia' else (0x40 | v)
                if m in RMW:
                    raise SystemExit(f"read-modify-write on I/O at ${a:04x}")
                idx = ''
                if kind == 'tia' and md not in ('zp', 'abs'):
                    rid = v & 0x7F       # (an index can take it on into the RAM: $6c,Y)
                if md in ('zpx', 'abx'):
                    idx = 'X'
                elif md in ('zpy', 'aby'):
                    idx = 'Y'
                if m in STORES:
                    zop = {'STA': 0x85, 'STX': 0x86, 'STY': 0x84, 'SAX': 0x87}[m]
                    e(f"        !byte ${zop:02x}, tval   {src}")
                    pend += cyc
                    e(f"        +IOWR{idx} {pend}, ${rid:02x}")
                    pend = 0
                else:
                    if m not in ZPOP:
                        raise SystemExit(f"can't redirect {m} at ${a:04x}")
                    pend += cyc
                    if MULTI is not None and kind == 'tia' and md == 'abs':
                        rid |= 0x80      # (runtime.asm, ioread)
                    e(f"        +IORD{idx} {pend}, ${rid:02x}   {src}")
                    pend = 0
                    e(f"        !byte ${ZPOP[m]:02x}, tval")
        # falling through into a gap (data) or past the end?
        nxt = a + L
        if m not in ('JMP', 'RTS', 'RTI', 'BRK') and (i + 1 >= len(addrs) or addrs[i + 1] != nxt):
            flush(lv(nxt))
            e(f"        jmp L_{0xF000 | (nxt & 0xFFF):04x}   ; fall through")
    flush()
    for k, n, t in tramp:
        e(f"T_{k}")
        out.extend(addc_lines(n, lv(t)))
        e(f"        jmp L_{t:04x}")
    lo = hi = None
    return out, lo, hi, starts


def cx_wanted(insts):
    """the bits of cxl and cxl2 (render.asm) of the collision registers these instructions read"""
    w1 = w2 = 0
    for _, m, md, _, opd in insts:
        if m in STORES or md not in ('zp', 'zpx', 'zpy', 'abs', 'abx', 'aby'):
            continue
        t = opd[0] | (opd[1] << 8 if len(opd) > 1 else 0)
        if t & 0x1080:
            continue
        for r in [t & 15] if md in ('zp', 'abs') else range(8):
            if r < 8:
                w1 |= (0x44, 0x88, 0x03, 0x30, 0, 0, 0, 0)[r]
                w2 |= (0, 0, 0, 0, 0x03, 0x0C, 0x10, 0x60)[r]
    return w1, w2


def compact_io(out):
    """Replace each I/O macro call with a JSR to one shared copy per
    (macro, cycles, register): 3 bytes a site instead of about 13."""
    import re
    pat = re.compile(r'^\s+\+(IOWR|IOWRX|IOWRY|IORD|IORDX|IORDY) (\d+), (\$[0-9a-f]+)(.*)$')
    if MULTI is not None:    # the stack's too
        pat = re.compile(r'^\s+\+(IOWRX?Y?|IORDX?Y?|EPHA|EPLA|EPHP|EPLP)(?: (\d+), (\$[0-9a-f]+))?(.*)$')
    stubs = {}
    res = []
    for line in out:
        m = pat.match(line)
        if not m:
            res.append(line)
            continue
        key = (m.group(1), m.group(2), m.group(3))
        if key not in stubs:
            stubs[key] = f"IOS_{len(stubs)}"
        res.append(f"        jsr {stubs[key]}{m.group(4)}")
    for (mac, n, r), lab in stubs.items():
        res.append(lab)
        res.append(f"        +{mac} {n}, {r}" if n else f"        +{mac}")
        res.append("        rts")
    return res


def rts_hash(rts_targets, insts, size=256):
    """size-slot hash: slot = (lo ^ (hi << 4)) & (size - 1), linear probing."""
    mask = size - 1
    slots = [None] * size
    for a in sorted(rts_targets):
        if a not in insts:
            continue
        lo, hi = a & 0xFF, (a >> 8) & 0x0F
        k = (lo ^ (hi << 4)) & mask
        n = 0
        while slots[k] is not None:
            k = (k + 1) & mask
            n += 1
            if n >= size:
                raise SystemExit("too many return addresses for the table")
        slots[k] = a
    if sum(1 for x in slots if x) > size * 4 // 5:
        raise SystemExit("return-address table too full")
    out = [f"HMASK = ${mask:02x}"]
    for name, f in (('rh_klo', lambda a: f"${a & 0xFF:02x}"),
                    ('rh_khi', lambda a: f"${((a >> 8) & 0x0F) + 0x10:02x}"),
                    ('rh_jlo', lambda a: f"<L_{a:04x}"),
                    ('rh_jhi', lambda a: f">L_{a:04x}")):
        out.append(name)
        vals = [f(a) if a is not None else "0" for a in slots]
        for i in range(0, size, 16):
            out.append("        !byte " + ", ".join(vals[i:i + 16]))
    return out


def main():
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument('rom')
    ap.add_argument('out')
    ap.add_argument('--extra', help='file of extra code addresses (hex)')
    ap.add_argument('--rts', help='file of observed RTS targets (hex)')
    ap.add_argument('--topline', type=int, default=32)
    ap.add_argument('--region', choices=('ntsc', 'pal'), default='ntsc',
                    help='2600 palette the game was made for')
    ap.add_argument('--hz', type=int, choices=(50, 60), default=60,
                    help='the game\'s frame rate (PAL 50, NTSC and PAL60 60)')
    ap.add_argument('--rombase', default='f000',
                    help='C64 address of the 2600 ROM copy (hex): f000, or 1000')
    ap.add_argument('--banked', action='store_true',
                    help='bank 0 of an F4 game: bank switches go to the interpreter')
    ap.add_argument('--hashsize', type=int, default=256, choices=(16, 32, 64, 128, 256))
    ap.add_argument('--overlay', action='store_true',
                    help='a screen bank of an F4 game, converted to run at OVL (implies --banked)')
    ap.add_argument('--noreset', action='store_true', help='don\'t start the trace at the reset vector')
    ap.add_argument('--bank', type=int, default=0, help='which bank this is (F4)')
    ap.add_argument('--compact', action='store_true',
                    help='share TIA/RIOT access code between call sites (smaller, a bit slower)')
    args = ap.parse_args()
    global ROMBASE, BANKED, OVERLAY
    ROMBASE = int(args.rombase, 16)
    BANKED = args.banked or args.overlay
    OVERLAY = args.overlay
    global CURBANK
    CURBANK = args.bank
    rom = open(args.rom, 'rb').read()
    entries = [] if args.noreset else [rom[0xFFC] | rom[0xFFD] << 8]
    extra = set()
    if args.extra:
        extra = {int(x, 16) for x in open(args.extra).read().split()}
        entries += list(extra)
    insts = trace(rom, entries)
    out, lo, hi, starts = translate(rom, insts, extra)
    if args.compact:
        out = compact_io(out)
    rts = {a + 3 for a, v in insts.items() if v[1] == 'JSR'}
    if args.rts:
        rts |= {int(x, 16) for x in open(args.rts).read().split()}
    import palette
    pal = palette.c64_table(args.region)
    if OVERLAY:
        with open(args.out, 'w') as f:
            f.write("; generated by recomp.py: converted screen bank, runs at OVL\n")
            f.write("        * = OVL\n")
            f.write("        !word rh_khi, rh_klo, rh_jlo, rh_jhi   ; for rtovl\n")
            f.write("        !byte HMASK\n")
            f.write("\n".join(out) + "\n")
            f.write("\n".join(rts_hash(rts, insts, args.hashsize)) + "\n")
            f.write("ovlend\n")
        print(f"{len(insts)} instructions, {len(starts)} block starts, {len(rts)} return points")
        return
    with open(args.out, 'w') as f:
        f.write("; generated by recomp.py\n")
        f.write(f"TOPLINE = {args.topline}\n")
        f.write(f"GSUB = {6 if args.hz == 50 else 5}   ; game frame in pacing units ({args.hz} Hz)\n")
        f.write("game_reset = L_%04x\n" % (0xF000 | ((rom[0xFFC] | rom[0xFFD] << 8) & 0xFFF)))
        if not BANKED:           # the collisions it can ask for
            f.write("cxw1    !byte $%02x\ncxw2    !byte $%02x\n" % cx_wanted(insts.values()))
        f.write("\n".join(out) + "\n")
        if not args.compact:
            f.write("\n        !align $ff, 0\n")
        f.write("\n".join(rts_hash(rts, insts, args.hashsize)) + "\n")
        f.write("C64COL\n")
        for i in range(0, 128, 16):
            f.write("        !byte " + ", ".join(str(c) for c in pal[i:i + 16]) + "\n")
        alt = palette.c64_alt_table(args.region)
        f.write("C64ALT\n")
        for i in range(0, 128, 16):
            f.write("        !byte " + ", ".join(str(c) for c in alt[i:i + 16]) + "\n")
    print(f"{len(insts)} instructions, {len(starts)} block starts, {len(rts)} return points"
          + (f", {len(BADOPS)} invalid-opcode traps" if BADOPS else ""))


if __name__ == "__main__":
    main()
