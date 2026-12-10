"""C64U 2600 Loader - checks the cycle-counted code for branches that cross a
page (they take a cycle more, which throws the picture's timing off: the
right edge slants). Run on a build: timingcheck.py BUILDDIR; exits 1 if any.
by Chris Kewl"""
import re
import sys

RANGES = [('test', 'tdlyend'), ('tpage', 'tpage1'), ('tpage2', 'tpend')]


def oplen(op):
    if op in (0x00, 0x40, 0x60):
        return 1
    if op == 0x20 or op in (0x4c, 0x6c):
        return 3
    if op & 0x1f == 0x10:
        return 2
    t = op & 0x1f
    if t in (0x01, 0x03, 0x11, 0x13, 0x04, 0x05, 0x06, 0x07, 0x14, 0x15, 0x16, 0x17, 0x09, 0x0b):
        return 2
    if t in (0x0c, 0x0d, 0x0e, 0x0f, 0x19, 0x1b, 0x1c, 0x1d, 0x1e, 0x1f):
        return 3
    if t in (0x00, 0x02):
        return 2 if op & 0x80 else 1
    return 1


def labels(p):
    L = {}
    for line in open(p):
        m = re.match(r'\s*\.?([A-Za-z_]\w*)\s*=\s*\$([0-9a-fA-F]+)', line)
        if m:
            L[m.group(1)] = int(m.group(2), 16)
    return L


def check(bdir):
    d = open(bdir + '/game.prg', 'rb').read()
    la = d[0] | d[1] << 8
    mem = bytearray(65536)
    mem[la:la + len(d) - 2] = d[2:]
    L = labels(bdir + '/game.lbl')
    bad = []
    for a, b in RANGES:
        if a not in L or b not in L:
            bad.append(f'{a}..{b}: labels missing')
            continue
        pc = L[a]
        while pc < L[b]:
            op = mem[pc]
            if op & 0x1f == 0x10:
                off = mem[pc + 1] - (256 if mem[pc + 1] > 127 else 0)
                if (pc + 2) >> 8 != (pc + 2 + off) >> 8:
                    bad.append(f'{a}+{pc - L[a]} (${pc:04x})')
            pc += oplen(op)
    return bad


if __name__ == '__main__':
    bad = check(sys.argv[1])
    if bad:
        print('timing: branches across a page in cycle-counted code:', ', '.join(bad))
        sys.exit(1)
