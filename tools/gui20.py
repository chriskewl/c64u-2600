"""C64U 2600 - the menu's screens for v0.2, drawn to the Chris Kewl CBM
Text-Based GUI Standard v1.0 with the real characters (ck.fnt; the C64's own
uppercase font on the boot screen). Mockups only: nothing here is built yet.
The games in the list, except Strike Zone Xmas, are made-up samples.
by Chris Kewl

usage: gui20.py CHARGEN OUTDIR     (CHARGEN: the C64 character ROM, 4 KB)
"""
import os
import random
import sys
from PIL import Image, ImageDraw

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
        self.logo = False
        self.romrows = set()            # rows in the C64's own font, lowercase set (one font a row)

    def ch(self, r, c, code, col):
        assert 0 <= r < 25 and 0 <= c < 40, (r, c)
        self.c[r][c] = (code, col)

    def put(self, r, c, text, col, rev=False):
        for i, x in enumerate(text):
            rom = self.rom
            low = r in self.romrows     # the C64's own font, its lowercase set
            if x in SPECIAL and not ((rom or low) and x not in '[]←@↑'):
                code = SPECIAL[x]
            elif rom or x.islower():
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
        im = Image.new('P', (384, 272), 0)
        im.putpalette([v for p in PAL for v in p])
        px = im.load()
        for r in range(25):
            f = fonts[1 if self.rom else 2 if r in self.romrows else 0]
            for c in range(40):
                code, col = self.c[r][c]
                for y in range(8):
                    b = f[code * 8 + y]
                    for x in range(8):
                        if b & (0x80 >> x):
                            px[32 + c * 8 + x, 35 + r * 8 + y] = col
        im = im.convert('RGB')
        if self.logo:
            sprites(im)
        im.resize((768, 544), Image.NEAREST).save(path)


STRIPES = [RED, ORANGE, YELLOW, GREEN, BLUE]


LOGO = 'open'           # the A: 'bar', 'open' (no crossbar), 'split' (two strokes)


def sprites(im):
    """all 8 sprites, no raster tricks: 64 dots wide, like [FAILED]. Two for the A. The
    stripes are three multicolor sprites a side (24 dots wide, double-width dots): red
    own + orange shared, yellow own, green own + blue shared"""
    px, ox, oy = im.load(), 32, 35
    rnd = random.Random(2600)
    big = Image.new('L', (24 * 8, 38 * 8), 0)
    d = ImageDraw.Draw(big)
    P = lambda *v: [(x * 8, y * 8) for x, y in v]
    if LOGO == 'bar':
        d.polygon(P((9, 0), (15, 0), (24, 38), (18, 38), (16, 29), (8, 29), (6, 38), (0, 38)), fill=255)
        d.polygon(P((12, 7), (15.5, 23), (8.5, 23)), fill=0)
    elif LOGO == 'open':
        d.polygon(P((9, 0), (15, 0), (24, 38), (18, 38), (12, 10), (6, 38), (0, 38)), fill=255)
    else:
        d.polygon(P((6, 0), (11, 0), (6, 38), (0, 38)), fill=255)
    a = big.resize((24, 38), Image.BOX).point(lambda v: 255 if v > 127 else 0).load()
    on = lambda x, y: 0 <= x < 24 and 0 <= y < 38 and a[min(x, 23 - x), y]
    for i, col in enumerate(STRIPES):
        for y in range(6):
            for w in range(32):
                if not 12 <= w < 20 and rnd.random() < (.30 if y in (0, 5) else .05):
                    continue
                X, Y = w * 2, i * 8 + y
                if 24 <= X < 40:
                    continue        # behind the A: no sprite there
                if any(on(X - 20 + dx, Y + dy) for dx in range(-2, 4) for dy in (-1, 0, 1)):
                    continue
                px[ox + X, oy + Y] = px[ox + X + 1, oy + Y] = PAL[col]
    for y in range(38):
        for x in range(24):
            if on(x, y):
                px[ox + 20 + x, oy + y] = PAL[WHITE]


ROLE = {'Title': WHITE, 'Info': LBLUE, 'Alert': YELLOW, 'Warn': LRED, 'Done': LGREEN}


def bar(s, row, *items):
    """the standard's bar: up to 3 (text, role) items, the line glowing round them"""
    n = len(items)
    w = [len(t) + 2 for t, _ in items]
    pos = [(40 - w[0]) // 2] if n == 1 else [3, 37 - w[1]] if n == 2 else [3, (40 + w[0] - w[2] - w[1]) // 2, 37 - w[2]]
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
    s.put(0, 13, 'C64U', WHITE)
    s.put(0, 18, '2600', YELLOW)
    s.put(0, 23, 'v0.2', WHITE)


def keys(s, odd, even, off=()):
    for r, base, row in ((23, 1, odd), (24, 2, even)):
        for i, t in enumerate(row):
            if t:
                assert len(t) <= 7 or i == 3
                s.put(r, 1 + 10 * i, f'F{base + 2 * i}', DK if t in off else CYAN, rev=True)
                s.put(r, 4 + 10 * i, t, DK if t in off else WHITE)


def hint(s, text, fact=''):
    """row 21 (settle moves it down): a name and its one fact at the ends, or a centered hint"""
    if fact:
        s.put(21, 2, text, LT)
        s.put(21, 38 - len(fact), fact, MD)
    else:
        assert len(text) <= 36, text
        s.put(21, 2 + (36 - len(text)) // 2, text, MD)


def settle(s):
    """one row of keys: the hint, the status bar and the keys sit on rows 22-24"""
    s.c[21:25] = [[(0x20, BLACK)] * 40] + s.c[21:24]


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


def game_list(total=54, games=None, name='All Games'):
    s = Scr()
    top(s)
    favs = name == 'Favorites'
    bar(s, 1, ('Games: Favorites' if favs else 'Games: All', 'Title'))
    games = games or GAMES
    for i, (n, g, y, fav) in enumerate(games):
        r = 2 + i
        if i == 0:
            s.fill(r, 1, 38, 0xA0, CYAN)
        rev, a, b = i == 0, CYAN if i == 0 else LT, CYAN if i == 0 else MD
        if fav and not favs:
            s.ch(r, 1, 0xF4 if rev else 0x74, CYAN if rev else RED)
        s.put(r, 3, n, a, rev)
        s.put(r, 23, g, b, rev)
        s.put(r, 33, y, b, rev)
    if total > 18:
        scrollbar(s, 39, 2, 18, total, 18, 0)
    hint(s, 'Strike Zone Xmas', '1-2 Players')
    bar(s, 22, (f'1 of {total}', 'Info'), (f'Page 1/{(total + 17) // 18}', 'Info'))
    keys(s, ('Select', 'Random', 'Config', 'Help'), ('Disk', 'List' if favs else 'Favs', 'About', 'Quit'))
    return s


def game_page():
    s = Scr()
    top(s)
    bar(s, 1, ('Strike Zone Xmas', 'Title'))
    s.put(2, 5, 'By Edward Smith & Kevin Mosley', LGREEN)
    s.put(4, 1, 'About This Game', WHITE)
    rows = (('Released', 'December 8, 2023'), ('Publisher', 'Homebrew (AtariAge)'), ('Version', 'Xmas (December 2023)'),
            ('Genre', 'Sports'), ('Players', '1-2'), ('Controls', 'Joystick'), ('Region', 'PAL50'),
            ('License', 'Shared with permission'))
    for i, (a, b) in enumerate(rows):
        s.put(6 + i, 3, a, MD)
        s.put(6 + i, 15, b, LT)
    s.put(15, 1, 'This Game Starts With', WHITE)
    for i, (a, b) in enumerate((('TV', 'Color'), ('Difficulty', 'B / B'), ('Player 1', 'Joystick Port 2'))):
        s.put(17 + i, 3, a, MD)
        s.put(17 + i, 15, b, LT)
    hint(s, 'RETURN plays. ← goes to the list.')
    bar(s, 22, ('7 Shots', 'Info'), ('♥ Favorite', 'Info'), ('1 of 54', 'Info'))
    keys(s, ('Play', 'Shots', 'Config', 'Help'), (None, None, None, None))
    settle(s)
    return s


def options(s, rows, sel, first=0, h=18, col=20, w=16):
    """settings from row 3, h rows from line `first`; a blank row under each heading"""
    lines = []
    for row in rows:
        lines += [row, None] if isinstance(row, str) else [row]
    n = 0
    for i, row in enumerate(lines):
        r = 3 + i - first
        shown = 0 <= i - first < h
        if row is None or isinstance(row, str):
            if row and shown:
                s.put(r, 1, row, WHITE)
            continue
        name, kind, val, changed = row
        on = n == sel
        n += 1
        if not shown:
            continue
        if kind == 'act':
            s.put(r, col, f' {name} ', CYAN if on else LT, rev=True)
            continue
        if kind == 'act2':          # two buttons that belong together
            s.put(r, 3, name.center(15), LT, rev=True)
            s.put(r, 20, val.center(15), CYAN if on else LT, rev=True)
            continue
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
        elif kind == 'path':        # goes to the folder picker
            v = val if len(val) < w - 3 else val[:w - 5] + '…'
            s.put(r, col, '[' + v.ljust(w - 3) + '→]', CYAN if on else MD, rev=on)
            if not on:
                s.put(r, col + 1, v, LT)
                s.put(r, col + w - 2, '→', DK)
        else:
            t = '[' + val.ljust(w - 3) + '↓]'
            s.put(r, col, t, CYAN if on else MD, rev=on)
            if on:
                s.ch(r, col + w - 2, 0xE0, CYAN)
            else:
                s.put(r, col + 1, val, LT)
                s.ch(r, col + w - 2, 0x60, DK)
    if len(lines) > h:
        scrollbar(s, 39, 3, h, len(lines), h, first)


CONFIG = ('Menu', ('Title Card', 'check', 1, 0), ('Random Game', 'drop', 'Show It', 0),
          ('Games Folder', 'path', '/SD/c64u-2600/games/', 0), None,
          ('Default Settings', 'act', 0, 0), None,
          'Favorites', ('Ask to Remove', 'check', 1, 0), None,
          'New Games Start With', ('TV', 'drop', 'B & W', 1), ('Left Difficulty', 'drop', 'B (Easy)', 0),
          ('Right Difficulty', 'drop', 'B (Easy)', 0), None,
          'Look and Sound', ('Screensaver', 'drop', 'Logo', 0), ('Saver Delay', 'num', '2 Min', 0),
          ('Hint Position', 'drop', 'Centered', 0), ('Hint Style', 'drop', 'Plain', 0), ('Sounds', 'drop', 'Alerts', 0),
          ('Sound Volume', 'drop', 'Medium', 0), ('CPU and REU', 'check', 0, 0), None,
          'Saving', ('Save To', 'drop', 'Flash Only', 0), ('Ask If Newer', 'check', 1, 0), None,
          ('Load Backup', 'act2', 'Save Backup', 0), None,
          'Joystick', ('Player 1', 'drop', 'Port 2', 0), ('Buttons', 'drop', '1 Button', 0), ('Hold Time', 'num', '2 Sec', 0), None,
          ('Test Joystick', 'act', 0, 0))


def config(part=0):
    """part 0: the top of the list, 1: + to Look and Sound, 2: the end, 3: Games Folder"""
    s = Scr()
    top(s)
    bar(s, 1, ('Config', 'Title'))
    total = sum(2 if isinstance(r, str) else 1 for r in CONFIG)
    sel, first, group, n, tip = ((5, 0, 'New Games Start With', 3, "A game's own Config comes first."),
                                 (15, 18, 'Saving', 5, 'Where F1 puts your settings.'),
                                 (19, total - 18, 'Joystick', 6, 'RETURN or fire opens the list.'),
                                 (2, 0, 'Menu', 1, '/SD/c64u-2600/games/'))[part]
    options(s, CONFIG, sel, first)
    hint(s, tip)
    bar(s, 22, (group, 'Info'), (f'Group {n}/6', 'Info'))
    keys(s, ('Save', 'Undo', 'Back', 'Help'), (None, None, None, None), off=('Undo',) if part in (1, 2) else ())
    settle(s)
    return s


def help_page(title='Help: Strike Zone Xmas', page=2, of=5):
    s = Scr()
    pages(s, title, page, of)
    back_key(s, 31, 'F7')
    s.put(3, 1, 'Keys While You Play', WHITE)
    for i, (k, t) in enumerate((('F1', 'Game Reset'), ('F3', 'Game Select'), ('F5', 'Joysticks / Keyboard'),
                                ('F7', 'Take a Screenshot'), ('F8 or ←', 'Back to the Menu'))):
        s.put(5 + i, 3, k, YELLOW)
        s.put(5 + i, 13, t, LT)
    s.put(11, 1, 'On the Keyboard (F5)', WHITE)
    for i, row in enumerate((('', 'Player 1', 'Player 2'), ('Move', 'W A S D', 'O K L ;'),
                             ('Fire', 'SPACE', 'RIGHT SHIFT'))):
        for c, t in zip((3, 13, 26), row):
            s.put(13 + i, c, t, YELLOW if i and c > 3 else MD)
    return s


QUART = {0: 0x20, 1: 0x7E, 2: 0x7C, 4: 0x7B, 8: 0x6C, 5: 0x61, 10: 0xE1, 3: 0xE2, 12: 0x62, 9: 0x7F, 6: 0xFF,
         7: 0xEC, 11: 0xFB, 13: 0xFC, 14: 0xFE, 15: 0xA0}     # bits: UL UR LL LR, the ROM font's quarter blocks


def cells(s, r, c, bits, col):
    """a bitmap (rows of 0/1) as quarter blocks; col: a color or one per cell row"""
    h, w = len(bits), len(bits[0])
    get = lambda y, x: bits[y][x] if y < h and x < w else 0
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            k = get(y, x) | get(y, x + 1) << 1 | get(y + 1, x) << 2 | get(y + 1, x + 1) << 3
            s.ch(r + y // 2, c + x // 2, QUART[k], col if isinstance(col, int) else col[y // 2])


def qr(s, r, c, text, half=0):
    import segno
    m = [[1 - v for v in row] for row in segno.make(text, micro=False, error='l').matrix]
    n = len(m)
    m = [[1] * (n + 4)] * 2 + [[1, 1] + row + [1, 1] for row in m] + [[1] * (n + 4)] * 2
    cells(s, r, c, [[0] * (n + 4)] * half + m, WHITE)


def big(s, r, c, text, col):
    rom = open(sys.argv[1], 'rb').read()
    for i, x in enumerate(text):
        g = rom[(ord(x) & 0x3F) * 8:][:8]
        cells(s, r, c + 4 * i, [[b >> (7 - k) & 1 for k in range(8)] for b in g], col)


def pages(s, title, page, of):
    top(s)
    bar(s, 1, (title, 'Title'))
    bar(s, 23, (f'Page {page}/{of}', 'Info'))
    for c, k, t, on in ((1, '-', 'Prev', page > 1), (11, '+', 'Next', page < of)):
        s.put(24, c, k, CYAN if on else DK, rev=True)
        s.put(24, c + 3, t, WHITE if on else DK)


def back_key(s, col, cap):
    s.put(24, col, cap, CYAN, rev=True)
    s.put(24, col + 3, 'Back', WHITE)


def key_page(title, page, of, groups):
    s = Scr()
    pages(s, title, page, of)
    back_key(s, 31, 'F7')
    r = 3
    for head, rows in groups:
        s.put(r, 1, head, WHITE)
        r += 2              # a blank row under each Help heading
        for k, t in rows:
            s.put(r, 3, k, YELLOW)
            s.put(r, 14, t, LT)
            r += 1
        r += 1
    return s


def help_list():
    return key_page('Help', 1, 4, (
        ('Game List', (('CRSR', 'Move Up and Down'), ('RETURN F1', 'Open the Game'), ('+ -', 'Turn the Page'),
                       ('A-Z 0-9', 'Jump to a Name'), ('*', 'Favorite On / Off'))),
        ('More Keys', (('F3', 'Pick a Random Game'), ('F5', 'Config'), ('F7', 'Help'), ('F2', 'Read the Disk Again'),
                       ('F4', 'Favorites / All Games'), ('F6', 'About'), ('F8', 'Quit'), ('↑', 'Screensaver')))))


def help_gamepage():
    return key_page('Help', 2, 4, (
        ('Game Page', (('RETURN F1', 'Play'), ('F3', 'Pictures and Screenshots'), ('F5', "This Game's Config"),
                       ('F7', "This Game's Help"), ('*', 'Favorite On / Off'), ('← RUN/STOP', 'Back to the List'))),))


def help_config():
    return key_page('Help', 4, 4, (
        ('Config', (('CRSR', 'Pick or Change a Setting'), ('RETURN', 'Change or Open It'), ('+ -', 'Next / Last Group'),
                    ('F1', 'Save Settings'), ('F3', 'Undo This One'), ('*', 'Changed, Not Saved'), ('F5', 'Back'),
                    ('← RUN/STOP', 'Back'))),))


def text_page():
    s = Scr()
    pages(s, 'Help: Strike Zone Xmas', 3, 5)
    back_key(s, 31, 'F7')
    s.put(3, 1, 'Throwing', WHITE)
    for i, t in enumerate(('Push left or right to line up your', 'bowler, then up to start the', 'approach.', '',
                           'Press fire once the shot meter has', 'filled up and begins to shrink:', '',
                           '  At 0   Straight (tiny hook left)',
                           '  Early  Spin right', '  Late   Spin left', '',
                           'The further from 0, the more spin.', 'Every ball rolls at the same speed.')):
        assert len(t) <= 36, t
        s.put(5 + i, 3, t, LT)
    return s


def buy_page():
    s = Scr()
    pages(s, 'Help: Strike Zone Xmas', 1, 5)
    back_key(s, 31, 'F7')
    s.romrows = set(range(3, 18))
    qr(s, 3, 1, 'HTTPS://S.CHRISKEWL.COM/8EE1')
    big(s, 3, 17, 'ORDER', LGREEN)
    s.put(8, 17, 'For Atari 2600 & 7800', YELLOW)
    s.put(10, 17, 'Strike Zone Bowling', WHITE)
    s.put(11, 17, 'Cartridge, box, manual', LT)
    s.put(12, 17, 'and poster at AtariAge', LT)
    s.put(15, 17, 'Scan the code', LT)
    s.put(16, 17, 'or visit:', LT)
    s.put(19, 5, 'store.atariage.com/products/', CYAN)
    s.put(20, 5, 'strike-zone-bowling-atari-2600', CYAN)
    return s


def about():
    """as GUI Demo v1.21: the QR code half a row down, the words from column 17, a System button"""
    s = Scr()
    pages(s, 'About', 1, 2)
    back_key(s, 31, 'F6')
    s.romrows = set(range(3, 18))
    qr(s, 3, 1, 'https://chriskewl.com', half=1)
    s.put(4, 17, 'C64U', WHITE)
    s.put(4, 22, '2600', YELLOW)
    s.put(4, 27, 'v0.2', LT)
    s.put(5, 17, 'Atari 2600 Player', LBLUE)
    s.put(6, 17, 'by Chris Kewl', LT)
    s.put(7, 17, 'Build 1', DK)
    s.put(8, 17, '2026-12-28 05:00', DK)
    s.put(10, 17, 'Free Software:', DK)
    s.put(11, 17, 'GPL-3.0', LT)
    s.put(13, 17, '   System    ', CYAN, rev=True)
    s.put(16, 17, 'Info and Updates:', LT)
    s.put(17, 17, 'chriskewl.com', CYAN)
    s.put(19, 1, 'Scan with your', DK)
    s.put(20, 2, 'phone camera', DK)
    s.put(19, 17, '128 bytes of RAM', LRED)
    s.put(20, 17, 'is plenty.', LRED)
    return s


def system_page():
    s = Scr()
    top(s)
    bar(s, 1, ('System Properties', 'Title'))
    r = 3
    for head, rows in (('This Program', (('Program', 'C64U 2600'), ('Version', '0.2'), ('Build Number', '1'),
                                         ('Build Date', '2026-12-28 05:00'), ('Settings', '/Flash/saves'))),
                       ('This Computer', (('Computer', 'C64 Ultimate'), ('CPU', '64 MHz Turbo'), ('REU', '16 MB'),
                                          ('SID 1', '$D400  8580'), ('Games Drive', 'SD Card'), ('Video', 'PAL')))):
        s.put(r, 1, head, WHITE)
        r += 2
        for a, b in rows:
            s.put(r, 3, a, LT)
            s.put(r, 20, b, WHITE)
            r += 1
        r += 1
    bar(s, 23, ('System', 'Info'))
    s.put(24, 33, '←', CYAN, rev=True)
    s.put(24, 35, 'Back', WHITE)
    return s


def thanks():
    s = Scr()
    pages(s, 'Thanks', 2, 2)
    back_key(s, 31, 'F6')
    r = 3
    for n, t, c in (("The Games' Authors", 'Every game is theirs: see its page', LBLUE),
                    ('Gideon Zweijtzer', 'The Ultimate 64 and C64 Ultimate', CYAN),
                    ('Aleksi Eeben', 'Upic, the full-color picture mode', YELLOW),
                    ('Run Stop Restored', 'The .fpi picture format', LGREEN), ('SIDAmp', 'The look and feel of the menus', LRED),
                    ('AtariAge', 'The Atari 2600 community', YELLOW)):
        s.put(r, 1, n, c)
        s.put(r + 1, 3, t, LT)
        r += 3
    s.put(21, 1, '...and you, for playing!', WHITE)
    return s


def game_config():
    s = Scr()
    top(s)
    bar(s, 1, ('Config: Strike Zone Xmas', 'Title'))
    options(s, ('The 2600\'s Switches', ('TV', 'drop', 'Color', 0), ('Left Difficulty', 'drop', 'B (Easy)', 0),
                ('Right Difficulty', 'drop', 'B (Easy)', 0), None,
                'Joysticks', ('Player 1', 'drop', 'Port 2', 0), ('Player 2', 'drop', 'Port 1', 0), None,
                ('Default Settings', 'act', 0, 0)), 0)
    hint(s, 'For this game only.')
    bar(s, 22, ('The 2600\'s Switches', 'Info'), ('Group 1/2', 'Info'))
    keys(s, ('Save', 'Undo', 'Back', 'Help'), (None, None, None, None), off=('Undo',))
    settle(s)
    return s


def dropdown():
    s = config()
    box(s, 7, 9, 'TV', WHITE)
    s.put(9, 5, '( )', MD)
    s.put(9, 9, 'Color', LT)
    s.put(10, 5, '(', CYAN, rev=True)
    s.ch(10, 6, 0xDD, CYAN)
    s.put(10, 7, ')', CYAN, rev=True)
    s.put(10, 9, 'B & W', WHITE)
    button(s, 13, 6, 13, 'OK', False)
    button(s, 13, 21, 13, 'Cancel', False)
    s.fill(22, 0, 40, 0x20, BLACK)
    s.put(22, 11, 'RETURN Picks One.', MD)
    return s


def no_games():
    s = Scr()
    top(s)
    bar(s, 1, ('Games', 'Title'))
    bar(s, 22, ('No Games', 'Warn'))
    keys(s, ('Select', 'Random', 'Config', 'Help'), ('Disk', 'Favs', 'About', 'Quit'))
    box(s, 6, 11, 'No Games Found', LRED)
    s.put(8, 5, 'No games in this folder:', LT)
    s.put(9, 5, '/SD/c64u-2600/games/', WHITE)
    s.put(11, 5, 'Copy .c26 games there, or pick', LT)
    s.put(12, 5, 'Folder to use another one.', LT)
    button(s, 14, 5, 12, 'Look Again', True)
    button(s, 14, 19, 8, 'Folder', False)
    button(s, 14, 29, 6, 'Quit', False)
    return s


def pick_folder():
    """the standard's folder picker"""
    s = Scr()
    top(s)
    bar(s, 1, ('Games Folder', 'Title'))
    s.put(3, 1, 'Drive', LT)
    s.put(3, 20, '[' + 'SD Card'.ljust(13) + '↓]', MD)
    s.put(3, 21, 'SD Card', LT)
    s.ch(3, 34, 0x60, DK)
    s.put(5, 1, '/SD/Atari/', LT)
    for i, (t, c) in enumerate((('← UP', YELLOW), ('Homebrew', LBLUE), ('My Games', LBLUE), ('readme.txt', DK))):
        s.put(7 + i, 1, t.ljust(18) if i == 2 else t, CYAN if i == 2 else c, rev=i == 2)
    hint(s, 'F1 uses the folder you are in.')
    bar(s, 22, ('4 Items', 'Info'), ('Page 1/1', 'Info'))
    s.put(23, 1, 'F1', CYAN, rev=True)
    s.put(23, 4, 'Use This Folder', WHITE)
    s.put(23, 31, '←', CYAN, rev=True)
    s.put(23, 34, 'Back', WHITE)
    settle(s)
    return s


def unfav_box(s):
    box(s, 7, 10, 'Remove Favorite', WHITE)
    s.put(9, 5, 'Strike Zone Xmas', WHITE)
    s.put(11, 5, 'Are you sure you wish to', LT)
    s.put(12, 5, 'remove this from Favorites?', LT)
    button(s, 14, 6, 13, 'Remove', False)
    button(s, 14, 21, 13, 'Keep', True)
    return s


def quit_box():
    s = game_list()
    box(s, 8, 8, 'Quit', WHITE)
    s.put(10, 5, 'Quit C64U 2600?', WHITE)
    s.put(11, 5, 'The C64 will reset to BASIC.', LT)
    button(s, 13, 6, 13, 'Quit', False)
    button(s, 13, 21, 13, 'Stay', True)
    return s


def asks(s, title, what, text, a, b, safe):
    """a question about the backup, in the standard's words (guidemo/src/save.c)"""
    import textwrap
    lines = textwrap.wrap(text, 30)
    box(s, 7, 7 + len(lines), title, WHITE)
    s.put(9, 5, what, WHITE)
    for i, t in enumerate(lines):
        s.put(10 + i, 5, t, LT)
    r = 11 + len(lines)
    button(s, r, 6, 13, a, safe == 0)
    button(s, r, 21, 13, b, safe == 1)
    return s


def quit_unsaved():
    s = game_list()
    s.put(23, 23, '*', YELLOW)
    box(s, 8, 8, 'Quit', WHITE)
    s.put(10, 5, 'Quit C64U 2600?', WHITE)
    s.put(11, 5, "Some settings aren't saved.", LT)
    for c, t, on in ((5, 'Save', 0), (15, 'Quit', 0), (25, 'Stay', 1)):
        button(s, 13, c + 1, 8, t, on)
    return s


def boot(fail=False):
    s = Scr(rom=True)
    s.logo = True               # see sprites()
    s.put(1, 9, 'C64U', WHITE)
    s.put(1, 14, '2600', YELLOW)
    s.put(1, 19, 'V0.2', LT)
    s.put(2, 9, 'ATARI 2600 PLAYER', LBLUE)
    s.put(3, 9, 'BY CHRIS KEWL', LT)
    s.put(5, 9, '2026-12-28 05:00', DK)      # a test build says BUILD 1 first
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
    s.c = s.c[1:] + s.c[:1]     # the logo and its words on rows 0-4, the steps from row 6
    return s


def main():
    rom = open(sys.argv[1], 'rb').read()
    ck = open(os.path.join(HERE, 'fonts', 'ck.fnt'), 'rb').read()[2:]
    fonts, out = (ck, rom[:2048], rom[2048:4096]), sys.argv[2]
    os.makedirs(out, exist_ok=True)
    one = [GAMES[0]]
    favs = [(n, g, y, 1) for n, g, y, _ in (GAMES[0], GAMES[4], GAMES[7], GAMES[13])]
    for name, s in (
            ('01-boot', boot()), ('02-halt', boot(True)), ('04-no-games', no_games()),
            ('05-one-game', game_list(1, one)), ('06-list', game_list()), ('07-favorites', game_list(4, favs, 'Favorites')),
            ('07b-remove', unfav_box(game_list(4, favs, 'Favorites'))), ('07c-remove-all', unfav_box(game_list())),
            ('08-game', game_page()), ('09-game-config', game_config()), ('10-buy', buy_page()), ('11-game-keys', help_page()),
            ('12-game-text', text_page()), ('13-config', config()), ('13b-config', config(1)), ('13d-games-folder', config(3)), ('13e-folder-picker', pick_folder()), ('13c-config', config(2)),
            ('14-drop-down', dropdown()),
            ('15-help-list', help_list()), ('16-help-game', help_gamepage()), ('16b-help-playing', help_page('Help', 3, 4)),
            ('16c-help-config', help_config()), ('17-about', about()),
            ('18-system', system_page()), ('19-thanks', thanks()), ('20-quit', quit_box()), ('20b-quit-unsaved', quit_unsaved()),
            ('22-first-save', asks(config(1), 'First Save', 'There is no backup yet.',
                                   "Save one too? You're only asked this once.", 'Save Backup', 'Flash Only', 0)),
            ('23-newer', asks(game_list(), 'Newer Settings', 'A newer save has been found.',
                              'Use it, or keep your current settings?', 'Use Newer', 'Keep Current', 1)),
            ('24-found', asks(game_list(), 'Settings Found', 'Saved settings were found.',
                              'Use them, or start with the defaults?', 'Use Saved', 'Use Defaults', 0)),
            ('25-save-backup', asks(config(1), 'Save Backup', 'Replace the backup settings?',
                                    'Your current settings take their place.', 'Replace', 'Cancel', 1)),
            ('26-load-backup', asks(config(1), 'Load Backup', 'Load the backup settings?',
                                    'They replace your current settings.', 'Load', 'Cancel', 1))):
        s.save(fonts, os.path.join(out, name + '.png'))


if __name__ == '__main__':
    main()
