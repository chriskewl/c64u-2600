"""C64U 2600 Loader - the loader's screens, from the mockups (c64screen.py).
by Chris Kewl

Each screen is drawn by the same functions as its mockup, the parts the
loader fills in at run time are cleared, and the result is written as screen
codes (1000 bytes) then colors (1000 bytes), packed (tools/lz.py), into
OUTDIR/screens.asm with a label each. A cell with a background color becomes
the reversed character in that color (its own color must be black, as the
C64 can't show both); the ornaments on the tree, which need both, become
sprites (their places and colors are in screens.asm too).

usage: loaderscreens.py FONT.ttf OUTDIR
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import c64screen as C  # noqa: E402
import lz  # noqa: E402

GREEN = 5


def cells(s, sprites=None):
    """(screen codes, colors) of rows 0-24"""
    scr, col = bytearray(), bytearray()
    for r in range(25):
        for c in range(40):
            code, fg, bg = s.cells[r + 3][c]
            if bg is None or bg == C.BLACK:      # (black: the screen's own)
                scr.append(code)
                col.append(fg)
                continue
            if code == 0x51 and bg == GREEN and sprites is not None:
                sprites.append((r, c, fg))          # an ornament: sprite over a green cell
                code, fg = 0x20, 0
            elif code != 0x20 and fg != C.BLACK:
                code, fg = 0x20, 0                  # (a ribbon on a present: the present only)
            scr.append((code | 0x80) & 0xFF if code < 0x80 else code & 0x7F)
            col.append(bg)
    return scr, col


def clear(s, row, c0=0, c1=39):
    for c in range(c0, c1 + 1):
        s.cells[row + 3][c] = (32, C.LGREY, None)


def emit(f, name, s, sprites=None):
    scr, col = cells(s, sprites)
    data = lz.pack(bytes(scr + col))
    f.write(f'{name}\n')
    for i in range(0, len(data), 32):
        f.write('        !byte ' + ', '.join(f'${b:02x}' for b in data[i:i + 32]) + '\n')
    return len(data)


def keys_page():
    """the HOW TO keys page (F7 saves a screenshot: the loader writes it to
    screenshots/ when the game is left)"""
    return list(C.KEYS_PAGE)


def main():
    font, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    f = open(os.path.join(out, 'screens.asm'), 'w')
    f.write('; written by tools/loaderscreens.py from the mockups - do not edit\n')
    total = 0

    # front page with the holiday scene: list rows, details and status left for the loader
    s = C.holiday()
    for r in (3, 4, 22):
        clear(s, r)
    for r in (17, 18, 19):
        clear(s, r, 1, 38)
    orn = []
    total += emit(f, 'sc_holiday', s, orn)
    f.write(f'NORN = {len(orn)}\n')
    f.write('orn_x   !byte ' + ', '.join(str((24 + c * 8 + 1) & 255) for r, c, k in orn) + '\n')
    f.write('orn_xh  !byte ' + ', '.join(str((24 + c * 8 + 1) >> 8) for r, c, k in orn) + '\n')
    f.write('orn_y   !byte ' + ', '.join(str(50 + r * 8 + 1) for r, c, k in orn) + '\n')
    f.write('orn_c   !byte ' + ', '.join(str(k) for r, c, k in orn) + '\n')
    dots = s.dots                               # small sprites (the reindeer's eye)
    assert all(w <= 8 and h <= 8 for x, y, w, h, k in dots) and len(orn) + len(dots) <= 8
    f.write(f'NDOT = {len(dots)}\n')
    f.write('dot_x   !byte ' + ', '.join(str(24 + x) for x, y, w, h, k in dots) + '\n')
    f.write('dot_y   !byte ' + ', '.join(str(50 + y) for x, y, w, h, k in dots) + '\n')
    f.write('dot_c   !byte ' + ', '.join(str(k) for x, y, w, h, k in dots) + '\n')
    f.write('dot_s   !byte ' + ', '.join(str(((0xff00 >> w) & 0xff)) + ', ' + str(h) for x, y, w, h, k in dots) + '\n')

    # the plain list (3 or more games)
    s = C.Screen()
    C.header(s)
    C.sbar(s, 1, [('GAME LIST', 'TITLE')])
    C.box(s, 16, 0, 5, 40)
    C.fkeys(s, [('F1', 'SELECT'), ('F3', 'RANDOM'), ('F5', 'HELP'), ('F7', 'CONFIG')],
            [('F2', 'DISK'), ('F4', 'FAVS'), ('F6', 'ABOUT'), ('F8', 'QUIT')], off=('F4',))
    total += emit(f, 'sc_list', s)

    # the game page: title, author, values, config values, status for the loader
    g = dict(C.SZ)
    s = C.game_page(g)
    for r in (1, 3, 22):
        clear(s, r)
    for r in range(6, 14):
        clear(s, r, 15, 39)
    for r in (18, 19):
        clear(s, r, 2, 11)
        clear(s, r, 12, 21)
        clear(s, r, 33, 38)
    C.fkeys(s, [('F1', 'PLAY'), ('F3', 'HOW TO'), ('F5', 'SHOTS'), ('F7', 'CONFIG')],
            [('*', 'FAVORITE'), ('', ''), ('', ''), ('←', 'BACK')], off=('*',))
    total += emit(f, 'sc_game', s)

    # a game's CONFIG: its title bar, the settings and the status for the loader
    s = C.game_config(g)
    for r in [1, 22] + list(range(4, 17)):
        clear(s, r)
    total += emit(f, 'sc_config', s)

    # HOW TO: page 1 (keys) and the frame of the game's own pages
    kp = keys_page()
    s = C.how_to(g, [kp], 0)
    for r in (1, 22):
        clear(s, r)
    total += emit(f, 'sc_keys', s)
    s = C.how_to(g, [[]], 0)
    for r in (1, 22):
        clear(s, r)
    total += emit(f, 'sc_howto', s)

    # HELP, ABOUT, THANKS: all fixed
    hp = C.HELP_PAGES + [kp]
    for n in range(len(hp)):
        total += emit(f, f'sc_help{n + 1}', C.how_to(g, hp, n, 'HELP'))
    f.write(f'NHELP = {len(hp)}\n')
    total += emit(f, 'sc_about', C.about(font))
    total += emit(f, 'sc_thanks', C.thanks())

    # QUIT: the pop-up's rows (8-15) with NO, then with YES chosen
    for sel in (0, 1):
        s = C.Screen()
        C.dialog(s, 'QUIT TO BASIC', 'YOU SURE YOU WISH TO QUIT?', ['NO', 'YES'], sel)
        total += emit(f, f'sc_quit{sel}', s)
    # start-up only (after the engine images, startonly in loader.asm):
    # SETUP NEEDED without the answers and the hint, the folder search
    # without the folder and the count
    g2 = open(os.path.join(out, 'screens2.asm'), 'w')
    g2.write('; written by tools/loaderscreens.py from the mockups - do not edit\n')
    s = C.needs(True, True, True)
    for r in (9, 10, 11):
        clear(s, r, 26, 33)
    for r in (15, 16, 17):
        clear(s, r)
    total += emit(g2, 'sc_needs', s)
    s = C.searching('', 0)
    total += emit(g2, 'sc_search', s)
    g2.close()
    # big letters for the title card (as c64screen.big_text): screen codes
    # 0-63, each 4x4 characters made of quarter blocks
    q = C.quad_chars(font)
    f.write('bigfont\n')
    for code in range(64):
        b = C.glyph_bits(font, code)
        cells = []
        for cy in range(4):
            for cx in range(4):
                pat = (b[2 * cy][2 * cx], b[2 * cy][2 * cx + 1], b[2 * cy + 1][2 * cx], b[2 * cy + 1][2 * cx + 1])
                cells.append(q[tuple(int(x) for x in pat)])
        f.write('        !byte ' + ', '.join(f'${x:02x}' for x in cells) + '\n')
    f.close()
    print(f'loader screens: {total} bytes packed')


if __name__ == '__main__':
    main()
