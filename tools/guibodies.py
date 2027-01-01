"""C64U 2600 - the fixed part (rows 3-21) of the menu's text pages, taken from
the approved drawings (gui20.py), packed (lz.py) into src/loader/bodies.asm.
The bars, keys and everything that changes is drawn by gui3.asm.
by Chris Kewl
usage: guibodies.py CHARGEN"""
import os
import sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gui20 as G  # noqa: E402
import lz  # noqa: E402


def blank(s, r, c, n):
    for i in range(c, c + n):
        s.c[r][i] = (0x20, G.BLACK)


def pages():
    a = G.about()
    for r in (7, 8):
        blank(a, r, 17, 22)
    y = G.system_page()
    for r in range(3, 22):
        if any(y.c[r][c][0] != 0x20 for c in range(20, 38)) and y.c[r][3][0] != 0x20:
            t = ''.join(chr(x[0] + 96 if 1 <= x[0] <= 26 else x[0] & 127) for x in y.c[r][3:19]).strip()
            if t.split(' ')[0] in ('SID', 'Games', 'Video'):    # how many SIDs: gui3.asm draws these
                blank(y, r, 3, 16)
            if t not in ('Program', 'Version', 'REU'):
                blank(y, r, 20, 19)
    return a, y


def main():
    total = 0
    a, y = pages()
    P = [('b_list', G.help_list()), ('b_game', G.help_gamepage()), ('b_play', G.help_page()), ('b_conf', G.help_config()),
         ('b_about', a), ('b_thanks', G.thanks()), ('b_system', y)]
    with open(os.path.join(HERE, '..', 'src', 'loader', 'bodies.asm'), 'w') as f:
        f.write('; written by tools/guibodies.py from the drawings - do not edit\n')
        for name, s in P:
            code = bytes(s.c[r][c][0] for r in range(3, 22) for c in range(40))
            col = bytearray(s.c[r][c][1] for r in range(3, 22) for c in range(40))
            for i in range(1, 760):                  # a space's color: as the one before (packs better)
                if code[i] == 0x20:
                    col[i] = col[i - 1]
            d = lz.pack(code + bytes(col))
            total += len(d)
            f.write(name + '\n')
            for i in range(0, len(d), 24):
                f.write('        !byte ' + ', '.join(f'${b:02x}' for b in d[i:i + 24]) + '\n')
    print(f'page bodies: {total} bytes packed')


main()
