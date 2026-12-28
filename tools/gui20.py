"""C64U 2600 - the menu's screens for v0.2, drawn to the Chris Kewl CBM
Text-Based GUI Standard v1.0 with the real characters (ck.fnt; the C64's own
uppercase font on the boot screen). Mockups only: nothing here is built yet.
The games in the list, except Strike Zone Xmas, are made-up samples.
by Chris Kewl

usage: gui20.py CHARGEN OUTDIR     (CHARGEN: the C64 character ROM, 4 KB)
"""
import os
import sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PAL = [(0, 0, 0), (247, 247, 247), (141, 47, 52), (106, 212, 205), (152, 53, 164), (76, 180, 66),
       (44, 41, 177), (239, 239, 93), (152, 78, 32), (91, 56, 0), (209, 103, 109), (74, 74, 74),
       (123, 123, 123), (159, 239, 147), (109, 106, 239), (178, 178, 178)]
BLACK, WHITE, RED, CYAN, GREEN, BLUE, YELLOW, ORANGE, LRED, DK, MD, LGREEN, LBLUE, LT = \
    0, 1, 2, 3, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15
PURPLE = 4
LINE, VLINE, CHECK, BALL, CHECKER, BLOCK = 0x40, 0x5D, 0x7A, 0xC0, 0x66, 0xA0
SPECIAL = {'←': 0x1F, '→': 0x5B, '↑': 0x1E, '↓': 0x60, '♥': 0x74, '✓': 0x7A, '●': 0xC0, '…': 0xEB,
           '@': 0, '[': 0x1B, ']': 0x1D}


class Scr:
    def __init__(self, rom=False):
        self.rom = rom
        self.c = [[(0x20, BLACK)] * 40 for _ in range(25)]

    def ch(self, r, c, code, col):
        assert 0 <= r < 25 and 0 <= c < 40, (r, c)
        self.c[r][c] = (code, col)

    def put(self, r, c, text, col, rev=False):
        for i, x in enumerate(text):
            if x in SPECIAL and not (self.rom and x not in '[]←@↑'):
                code = SPECIAL[x]
            elif self.rom or x.islower():
                code = ord(x.upper()) & 0x3F if x.isalpha() else ord(x)
            else:
                code = ord(x)
            self.ch(r, c + i, (code | 0x80) if rev else code, col)

    def fill(self, r, c, n, code, col):
        for i in range(n):
            self.ch(r, c + i, code, col)

    def dim(self):
        for r in range(25):
            for c in range(40):
                self.c[r][c] = (self.c[r][c][0], DK)

    def save(self, fonts, path):
        f = fonts[1 if self.rom else 0]
        im = Image.new('P', (384, 272), 0)
        im.putpalette([v for p in PAL for v in p])
        px = im.load()
        for r in range(25):
            for c in range(40):
                code, col = self.c[r][c]
                for y in range(8):
                    b = f[code * 8 + y]
                    for x in range(8):
                        if b & (0x80 >> x):
                            px[32 + c * 8 + x, 35 + r * 8 + y] = col
        im.convert('RGB').resize((768, 544), Image.NEAREST).save(path)


ROLE = {'Title': WHITE, 'Info': LBLUE, 'Alert': YELLOW, 'Warn': LRED, 'Done': LGREEN}


def bar(s, row, *items):
    """the standard's bar: up to 3 (text, role) items, the line glowing round them"""
    n = len(items)
    w = [len(t) + 2 for t, _ in items]
    pos = [(40 - w[0]) // 2] if n == 1 else [3, 37 - w[1]] if n == 2 else [3, (40 - w[1]) // 2, 37 - w[2]]
    glow = [DK] * 40
    for x, ww in zip(pos, w):
        for d, k in ((4, MD), (3, MD), (2, LT), (1, LT)):
            for j in (x - d, x + ww - 1 + d):
                if 1 <= j <= 38:
                    glow[j] = k
    for x in range(1, 39):
        s.ch(row, x, LINE, glow[x])
    for (t, role), x in zip(items, pos):
        s.put(row, x, f' {t} ', ROLE[role], rev=True)


def top(s):
    s.put(0, 1, '64 MHz', DK)
    s.put(0, 13, 'C64U', WHITE)
    s.put(0, 18, '2600', YELLOW)
    s.put(0, 23, 'v0.2', WHITE)
    s.put(0, 31, 'REU 16MB', DK)


def keys(s, odd, even, off=()):
    for r, base, row in ((23, 1, odd), (24, 2, even)):
        for i, t in enumerate(row):
            if t:
                assert len(t) <= 7 or i == 3
                s.put(r, 1 + 10 * i, f'F{base + 2 * i}', CYAN, rev=True)
                s.put(r, 4 + 10 * i, t, DK if t in off else WHITE)


def hint(s, main, fact='', details=False):
    s.put(21, 1, main, WHITE if details else LT)
    if fact:
        s.put(21, 39 - len(fact), fact, LT)


def scrollbar(s, col, r0, h, total, shown, t):
    th = max(1, (h * shown + total // 2) // total)
    tp = h - th if t + shown >= total else (h - th) * t // (total - shown)
    for y in range(h):
        on = tp <= y < tp + th
        s.ch(r0 + y, col, BLOCK if on else CHECKER, LT if on else MD)


def box(s, r, h, title, col):
    """a standard dialog box: 34 wide at column 3, everything else dimmed"""
    s.dim()
    for y in range(h):
        s.fill(r + y, 3, 34, 0x20, BLACK)
        s.ch(r + y, 3, VLINE, col)
        s.ch(r + y, 36, VLINE, col)
    s.fill(r, 4, 32, LINE, col)
    s.fill(r + h - 1, 4, 32, LINE, col)
    for (rr, cc, k) in ((r, 3, 0x70), (r, 36, 0x6E), (r + h - 1, 3, 0x6D), (r + h - 1, 36, 0x7D)):
        s.ch(rr, cc, k, col)
    s.put(r, 20 - (len(title) + 2) // 2, f' {title} ', col, rev=True)


def button(s, r, c, w, text, on):
    s.put(r, c, text.center(w), CYAN if on else LT, rev=True)


GAMES = [('Strike Zone Xmas', 'Sports', '2023', 1)] + [(n, g, y, 0) for n, g, y in (
    ('Asteroid Alley', 'Shooter', '2019'), ('Beam Runner', 'Action', '2021'), ('Block Party', 'Puzzle', '2018'),
    ('Canyon Cars', 'Racing', '2022'), ('Dungeon Dash', 'Maze', '2020'), ('Egg Drop', 'Action', '2017'),
    ('Frost Fighter', 'Shooter', '2024'), ('Gem Miner', 'Puzzle', '2021'), ('Harbor Patrol', 'Shooter', '2016'),
    ('Ice Hockey Duel', 'Sports', '2022'), ('Jungle Jumper', 'Platform', '2023'), ('Kite Chase', 'Action', '2019'),
    ('Laser Lanes', 'Shooter', '2025'), ('Moon Lift', 'Action', '2020'), ('Night Drive', 'Racing', '2018'),
    ('Orbit Four', 'Puzzle', '2024'), ('Pixel Pinball', 'Pinball', '2021'))]


def game_list(total=54):
    s = Scr()
    top(s)
    bar(s, 1, ('Games', 'Title'))
    for i, (n, g, y, fav) in enumerate(GAMES):
        r = 2 + i
        if i == 0:
            s.fill(r, 1, 38, 0xA0, CYAN)
        rev, a, b = i == 0, CYAN if i == 0 else LT, CYAN if i == 0 else MD
        if fav:
            s.ch(r, 1, 0xF4 if rev else 0x74, CYAN if rev else RED)
        s.put(r, 3, n, a, rev)
        s.put(r, 23, g, b, rev)
        s.put(r, 33, y, b, rev)
    scrollbar(s, 39, 2, 18, total, 18, 0)
    hint(s, 'Strike Zone Xmas', '1-2 Players', details=True)
    bar(s, 22, ('All Games', 'Info'), ('Page 1/3', 'Info'))
    keys(s, ('Select', 'Random', 'Config', 'Help'), ('Disk', 'Favs', 'About', 'Quit'))
    return s


def game_page():
    s = Scr()
    top(s)
    bar(s, 1, ('Strike Zone Xmas', 'Title'))
    s.put(3, 1, 'by Edward Smith, Kevin Mosley', WHITE)
    rows = (('Released', 'December 8, 2023'), ('Publisher', 'Homebrew (AtariAge)'), ('Version', 'Xmas (December 2023)'),
            ('Genre', 'Sports'), ('Players', '1-2'), ('Controls', 'Joystick'), ('Region', 'PAL50'),
            ('License', 'Shared with permission'))
    for i, (a, b) in enumerate(rows):
        s.put(5 + i, 3, a, MD)
        s.put(5 + i, 15, b, LT)
    s.put(14, 1, 'This Game Starts With', WHITE)
    for i, (a, b) in enumerate((('TV', 'Color'), ('Difficulty', 'B / B'), ('Player 1', 'Joystick Port 2'))):
        s.put(15 + i, 3, a, MD)
        s.put(15 + i, 15, b, LT)
    s.put(19, 1, '♥', RED)
    s.put(19, 3, 'A favorite', LT)
    hint(s, 'RETURN plays. ← goes back to the list.')
    bar(s, 22, ('7 Pictures', 'Info'), ('Game 1/54', 'Info'))
    keys(s, ('Play', 'Shots', 'Config', 'Help'), (None, 'Unfav', 'About', 'Quit'))
    return s


def options(s, rows, sel, col=20, w=16):
    r = 3
    n = 0
    for row in rows:
        if row is None:
            r += 1
            continue
        if isinstance(row, str):
            s.put(r, 1, row, WHITE)
            r += 1
            continue
        name, kind, val, changed = row
        on = n == sel
        n += 1
        if changed:
            s.put(r, 1, '*', YELLOW)
        s.put(r, 3, name, WHITE if on else LT)
        if kind == 'check':
            s.put(r, col, '[' + ('✓' if val else ' ') + ']', CYAN if on else MD, rev=on)
            if val and not on:
                s.ch(r, col + 1, CHECK, GREEN)
        elif kind == 'num':
            s.put(r, col, f'< {val} >', CYAN if on else MD, rev=on)
            if not on:
                s.put(r, col + 2, val, LT)
        else:
            t = '[' + val.ljust(w - 3) + '↓]'
            s.put(r, col, t, CYAN if on else MD, rev=on)
            if on:
                s.ch(r, col + w - 2, 0xE0, CYAN)
            else:
                s.put(r, col + 1, val, LT)
                s.ch(r, col + w - 2, 0x60, DK)
        r += 1


def config():
    s = Scr()
    top(s)
    bar(s, 1, ('Config', 'Title'))
    options(s, ('Menu', ('Title Card', 'check', 1, 0), ('Random Game', 'drop', 'Show It', 0),
                ('Screensaver', 'num', '2 Min', 0), ('Sounds', 'drop', 'Alerts', 0), None,
                'New Games Start With', ('TV', 'drop', 'B & W', 1), ('Left Difficulty', 'drop', 'B (Easy)', 0),
                ('Right Difficulty', 'drop', 'B (Easy)', 0), None,
                'Joystick', ('Player 1', 'drop', 'Port 2', 0), ('Buttons', 'drop', '1 Button', 0),
                ('Hold To Go Back', 'num', '2 Sec', 0)), 4)
    s.put(19, 20, ' Test Joystick ', LT, rev=True)
    hint(s, 'A game\'s own Config wins over this.')
    bar(s, 22, ('Unsaved Changes', 'Warn'), ('Group 2/3', 'Info'))
    keys(s, ('Save', 'Undo', 'Back', 'Help'), (None, None, 'About', 'Quit'))
    return s


def help_page():
    s = Scr()
    top(s)
    bar(s, 1, ('Help: Strike Zone Xmas', 'Title'))
    s.put(3, 1, 'Keys While You Play', WHITE)
    for i, (k, t) in enumerate((('F1', 'Game Reset'), ('F3', 'Game Select'), ('F5', 'Play With the Keyboard'),
                                ('F7', 'Take a Screenshot'), ('F8 or ←', 'Back to the Menu'))):
        s.put(5 + i, 3, k, YELLOW)
        s.put(5 + i, 13, t, LT)
    s.put(11, 1, 'On the Keyboard', WHITE)
    for i, (k, t) in enumerate((('W A S D', 'Player 1 Moves'), ('SPACE', 'Player 1 Button'), ('O K L ;', 'Player 2 Moves'),
                                ('R SHIFT', 'Player 2 Button'))):
        s.put(13 + i, 3, k, YELLOW)
        s.put(13 + i, 13, t, LT)
    hint(s, '+ and - or cursor keys turn the page.')
    bar(s, 22, ('Page 2/4', 'Info'))
    keys(s, (None, None, None, 'Back'), (None, None, None, None))
    s.put(23, 1, '←', YELLOW)
    s.put(23, 4, 'Back', WHITE)
    return s


def quit_box():
    s = game_list()
    box(s, 8, 7, 'Quit', WHITE)
    s.put(10, 5, 'Quit C64U 2600?', WHITE)
    s.put(11, 5, 'The C64 will reset to BASIC.', LT)
    button(s, 13, 6, 13, 'Quit', False)
    button(s, 13, 21, 13, 'Stay', True)
    return s


def searching():
    s = Scr()
    top(s)
    bar(s, 1, ('Games', 'Title'))
    bar(s, 22, ('Looking For Games', 'Alert'))
    keys(s, ('Select', 'Random', 'Config', 'Help'), ('Disk', 'Favs', 'About', 'Quit'))
    box(s, 7, 10, 'Looking For Games', YELLOW)
    s.put(9, 5, '…/NTSC & PAL/Bomberland/', WHITE)
    for i in range(30):
        s.ch(11, 5 + i, CHECKER, LGREEN)
    s.put(12, 5, 'Folders 117', LGREEN)
    button(s, 14, 13, 13, 'Cancel', True)
    return s


def boot(fail=False):
    s = Scr(rom=True)
    # the logo: the beam drawing a picture, a line at a time
    for i, (k, n) in enumerate(((PURPLE, 6), (BLUE, 6), (GREEN, 6), (YELLOW, 6), (ORANGE, 3))):
        s.fill(1 + i, 2, n, 0xA0, k)
    s.ch(5, 5, 0xA0, WHITE)
    s.put(1, 10, 'C64U', WHITE)
    s.put(1, 15, '2600', YELLOW)
    s.put(1, 20, 'V0.2', LT)
    s.put(2, 10, 'ATARI 2600 GAMES ON A C64U', LBLUE)
    s.put(3, 10, 'BY CHRIS KEWL', LT)
    s.put(5, 10, 'BUILD 01 2026-12-28 05:00', DK)
    ok = [('OK', 'C64 ULTIMATE, PAL'), ('OK', 'COMMAND INTERFACE')]
    if fail:
        steps = [('OK', 'ULTIMATE 64-II, PAL'), ('OK', 'COMMAND INTERFACE'), ('OK', 'REU: 16 MB'),
                 ('FAILED', 'NEEDS TURBO, IT IS OFF'), ('', 'SET TURBO CONTROL TO'),
                 ('', 'U64 TURBO REGISTERS'), ('', 'OR KEEP C64U-2600.CFG NEXT TO'), ('', 'C64U-2600.PRG')]
    else:
        steps = ok + [('OK', 'REU: 16 MB'), ('OK', 'TURBO: 64 MHZ'), ('OK', 'FOLDER /SD/C64U-2600/'),
                      ('OK', 'LOADED MENU.OBJ (MENU)'), ('OK', 'LOADED ENGINE.OBJ (GAMES)'),
                      ('OK', 'FOUND 54 GAMES'), ('OK', 'CPU: 64 MHZ')]
    for i, (k, t) in enumerate(steps):
        r = 7 + i
        if k:
            s.put(r, 0, '[', LT)
            s.put(r, 7, ']', LT)
            s.put(r, 1, k.center(6), LGREEN if k == 'OK' else RED)
        s.put(r, 9, t, WHITE if k else LT)
    if fail:
        s.put(16, 0, "THIS PROGRAM CAN'T RUN HERE.", WHITE)
        s.put(17, 0, 'NOTHING WAS LOADED.', WHITE)
        s.put(19, 0, 'PRESS ANY KEY TO RESET', WHITE)
    return s


def main():
    rom = open(sys.argv[1], 'rb').read()
    ck = open(os.path.join(HERE, 'fonts', 'ck.fnt'), 'rb').read()[2:]
    fonts, out = (ck, rom[:2048]), sys.argv[2]
    os.makedirs(out, exist_ok=True)
    for name, s in (('1-boot', boot()), ('2-halt', boot(True)), ('3-list', game_list()), ('4-game', game_page()),
                    ('5-config', config()), ('6-help', help_page()), ('7-quit', quit_box()), ('8-searching', searching())):
        s.save(fonts, os.path.join(out, name + '.png'))


main()
