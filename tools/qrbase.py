"""C64U 2600 - the fixed part of the crash screen's QR code (src/loader/qrbase.asm):
version 3 (29 x 29), level L, mask 0: which squares are fixed, and the dark ones among
them, 29 rows of 4 bytes each. code(text) is the whole QR in Python, the way gui6.asm
makes it, to check that against. by Chris Kewl"""
import os
N = 29
AL = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:'


def base():
    f = [[0] * N for _ in range(N)]
    d = [[0] * N for _ in range(N)]

    def put(r, c, v):
        if 0 <= r < N and 0 <= c < N:
            f[r][c], d[r][c] = 1, v
    for r0, c0 in ((0, 0), (0, N - 7), (N - 7, 0)):
        for r in range(-1, 8):
            for c in range(-1, 8):
                m = max(abs(r - 3), abs(c - 3))
                put(r0 + r, c0 + c, int(m != 2 and m != 4))
    for r in range(-2, 3):
        for c in range(-2, 3):
            put(22 + r, 22 + c, int(max(abs(r), abs(c)) != 1))
    for i in range(8, N - 8):
        put(6, i, 1 - i % 2)
        put(i, 6, 1 - i % 2)
    x = 0b01000                                   # level L, mask 0
    v = x << 10
    for i in range(14, 9, -1):
        if v >> i & 1:
            v ^= 0x537 << (i - 10)
    v = (x << 10 | v) ^ 0x5412
    for i in range(15):
        b = v >> i & 1
        put(*((i, 8) if i < 6 else (i + 1, 8) if i < 8 else (N - 15 + i, 8)), b)
        put(*((8, N - 1 - i) if i < 8 else (8, 7) if i == 8 else (8, 14 - i)), b)
    put(N - 8, 8, 1)
    return f, d


def gmul(a, b):
    r = 0
    while b:
        if b & 1:
            r ^= a
        a = a << 1 ^ (0x11D if a & 128 else 0)
        b >>= 1
    return r


def gen(n=15):
    g, a = [1], 1
    for _ in range(n):
        g = [x ^ gmul(y, a) for x, y in zip(g + [0], [0] + g)]
        a = gmul(a, 2)
    return g[1:]


def code(url, e):
    bits = f'0100{len(url):08b}' + ''.join(f'{ord(c):08b}' for c in url) + f'0010{len(e):09b}'
    for i in range(0, len(e) - 1, 2):
        bits += f'{AL.index(e[i]) * 45 + AL.index(e[i + 1]):011b}'
    if len(e) % 2:
        bits += f'{AL.index(e[-1]):06b}'
    bits = (bits + '0000')[:440]
    bits += '0' * (-len(bits) % 8)
    w = [int(bits[i:i + 8], 2) for i in range(0, len(bits), 8)]
    while len(w) < 55:
        w.append((0xEC, 0x11)[(len(w) - len(bits) // 8) % 2])
    r, g = [0] * 15, gen()
    for x in w:
        fb = x ^ r[0]
        r = [a ^ gmul(b, fb) for a, b in zip(r[1:] + [0], g)]
    s = ''.join(f'{x:08b}' for x in w + r) + '0' * 7
    f, d = base()
    k, c, up = 0, N - 1, True
    while c > 0:
        if c == 6:
            c -= 1
        for r0 in (range(N - 1, -1, -1) if up else range(N)):
            for cc in (c, c - 1):
                if not f[r0][cc]:
                    d[r0][cc] = int(s[k]) ^ ((r0 + cc) % 2 == 0)
                    k += 1
        up = not up
        c -= 2
    return d


if __name__ == '__main__':
    f, d = base()
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'src', 'loader', 'qrbase.asm'), 'w') as o:
        o.write('; written by tools/qrbase.py - do not edit\n')
        for name, m in (('qrfix', f), ('qrval', d)):
            o.write(name + '\n')
            for r in m:
                v = int(''.join(map(str, r)) + '000', 2)
                o.write('        !byte ' + ', '.join(f'${v >> s & 255:02x}' for s in (24, 16, 8, 0)) + '\n')
        o.write('qrgen   !byte ' + ', '.join(f'${x:02x}' for x in gen()) + '\n')
