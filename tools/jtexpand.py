"""Jump-table expansion: for each observed RTS target t, find the words
t-1 stored in the ROM, then walk the surrounding table both ways while the
words look like code addresses (high byte $F0-$FF or $10-$1F) or are empty
($0000), and return every entry's target. Used on top of the random-play
coverage runs, so one observed entry covers its whole table.

usage: jtexpand.py ROM RTS_FILE  -> prints the extra targets (hex)"""
import sys

def is_addr(w):
    return (w >> 8) in range(0xF0, 0x100) or (w >> 8) in range(0x10, 0x20)

def expand(rom, targets, maxgap=6):
    out = set()
    words = {}
    for i in range(len(rom) - 1):
        words.setdefault(rom[i] | rom[i + 1] << 8, []).append(i)
    for t in targets:
        for i in words.get((t - 1) & 0xFFFF, []) + words.get(((t - 1) & 0xFFF) | 0x1000, []):
            for step in (2, -2):
                j, gaps = i, 0
                while 0 <= j < len(rom) - 1:
                    w = rom[j] | rom[j + 1] << 8
                    if w == 0:
                        gaps += 1
                        if gaps > maxgap:
                            break
                    elif is_addr(w):
                        gaps = 0
                        out.add(0xF000 | ((w + 1) & 0xFFF))
                    else:
                        break
                    j += step
    return out

if __name__ == '__main__':
    rom = open(sys.argv[1], 'rb').read()
    known = set(int(x, 16) for x in open(sys.argv[2]).read().split())
    new = sorted(expand(rom, known) - known)
    print(' '.join('%04x' % a for a in new))
