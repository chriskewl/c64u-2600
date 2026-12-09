"""C64U 2600 Loader - simple LZ packer for data stored in the .prg
by Chris Kewl

Stream of tokens:
  $00-$7f  literal run: (t + 1) bytes follow
  $80-$fe  match: (t - $80 + 3) bytes copied from 'distance' bytes back;
           the distance follows (2 bytes, low first, 1-65535)
  $ff      end
Unpacked by lzdec in src/interp.asm.
"""

MINM, MAXM = 3, 0x7E + 3
MAXLIT = 0x80


def pack(data):
    out = bytearray()
    lit = bytearray()
    heads = {}
    i, n = 0, len(data)

    def flush():
        nonlocal lit
        while lit:
            chunk = lit[:MAXLIT]
            out.append(len(chunk) - 1)
            out.extend(chunk)
            lit = lit[MAXLIT:]

    while i < n:
        best_len, best_dist = 0, 0
        if i + MINM <= n:
            key = bytes(data[i:i + MINM])
            for j in reversed(heads.get(key, [])[-64:]):
                k = 0
                while k < MAXM and i + k < n and data[j + k] == data[i + k]:
                    k += 1
                if k > best_len:
                    best_len, best_dist = k, i - j
                    if k == MAXM:
                        break
        if best_len >= MINM:
            flush()
            out.append(0x80 + best_len - MINM)
            out.append(best_dist & 0xFF)
            out.append(best_dist >> 8)
            step = best_len
        else:
            lit.append(data[i])
            step = 1
        for k in range(step):
            if i + k + MINM <= n:
                heads.setdefault(bytes(data[i + k:i + k + MINM]), []).append(i + k)
        i += step
    flush()
    out.append(0xFF)
    return bytes(out)


def unpack(stream):
    out = bytearray()
    i = 0
    while True:
        t = stream[i]
        i += 1
        if t == 0xFF:
            return bytes(out)
        if t < 0x80:
            out.extend(stream[i:i + t + 1])
            i += t + 1
        else:
            d = stream[i] | stream[i + 1] << 8
            i += 2
            for _ in range(t - 0x80 + MINM):
                out.append(out[-d])


if __name__ == '__main__':
    import sys
    d = open(sys.argv[1], 'rb').read()
    p = pack(d)
    assert unpack(p) == d
    print(len(d), '->', len(p))
