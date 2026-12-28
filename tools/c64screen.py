"""C64U 2600 Loader - renders mockups of C64 text screens to PNG.
by Chris Kewl

Uses the SIDAmp C64 Mono font (github.com/chriskewl/sidamp-android,
app/src/main/res/font/c64_mono.ttf), whose private-use glyphs U+E000 +
screen code are the C64's own uppercase character set. Each character is
an 8x8 cell, the screen 40x25 cells (320x200) in a border, scaled up.

usage: c64screen.py FONT.ttf OUTDIR    (writes the loader mockups)
"""
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFont
from fontTools.ttLib import TTFont
from fontTools.pens.pointInsidePen import PointInsidePen

_GLYPHS = {}


def glyph_bits(fontpath, code):
    """8x8 bitmap of a screen code, read from the font's outlines (100 units
    a pixel, rows from y=700 down to -100): exact, unlike rasterizing at 8 pt"""
    key = (fontpath, code)
    if key not in _GLYPHS:
        if fontpath not in _GLYPHS:
            t = TTFont(fontpath)
            _GLYPHS[fontpath] = (t.getGlyphSet(), t.getBestCmap())
        gs, cmap = _GLYPHS[fontpath]
        gl = gs[cmap[0xE000 + code]]
        rows = []
        for r in range(8):
            row = []
            for x in range(8):
                pen = PointInsidePen(gs, (50 + 100 * x, 650 - 100 * r))
                gl.draw(pen)
                row.append(pen.getResult())
            rows.append(row)
        _GLYPHS[key] = rows
    return _GLYPHS[key]

# C64 palette (Pepto)
PAL = [(0, 0, 0), (255, 255, 255), (104, 55, 43), (112, 164, 178), (111, 61, 134), (88, 141, 67),
       (53, 40, 121), (184, 199, 111), (111, 79, 37), (67, 57, 0), (154, 103, 89), (68, 68, 68),
       (108, 108, 108), (154, 210, 132), (108, 94, 181), (149, 149, 149)]
BLACK, WHITE, CYAN, YELLOW, DGREY, MGREY, LGREY = 0, 1, 3, 7, 11, 12, 15
SCALE, BORDER = 3, 32


def screen_code(ch):
    o = ord(ch)
    if ch == '@':
        return 0
    if 'A' <= ch <= 'Z':
        return o - 64
    if 'a' <= ch <= 'z':
        return o - 96
    if ch == '[':
        return 27
    if ch == '£':
        return 28
    if ch == ']':
        return 29
    if ch == '↑':
        return 30
    if ch == '←':
        return 31
    if ch == '♥':
        return 0x53                              # PETSCII heart: favorites
    if 32 <= o <= 63:
        return o
    return 32


def put_code(s, row, col, code, fg, bg=None):
    s.cells[row + 3][col] = (code, fg, bg)


class Screen:
    def __init__(self, border=BLACK, bg=BLACK):
        self.cells = [[(32, LGREY, None) for _ in range(40)] for _ in range(31)]   # rows -3..27: borders too
        self.border, self.bg = border, bg
        self.pic = None                          # (PIL 'L' image of C64 color numbers, x, y)
        self.wide = []                           # engine text: (y, [(text, color)]), y in pixels
        self.dots = []                           # small sprites: (x, y, w, h, color) in pixels

    def put(self, row, col, text, fg=LGREY, bg=None):
        for i, ch in enumerate(text):
            if 0 <= col + i < 40:
                self.cells[row + 3][col + i] = (screen_code(ch), fg, bg)

    def center(self, row, text, fg=LGREY, bg=None):
        self.put(row, (40 - len(text)) // 2, text, fg, bg)

    def bar(self, row, text='', fg=BLACK, bg=MGREY):
        self.put(row, 0, ' ' * 40, fg, bg)
        if text:
            self.center(row, text, fg, bg)

    def render(self, font, path):
        w, h = 320 + 2 * BORDER, 200 + 2 * BORDER
        im = Image.new('RGB', (w, h), PAL[self.border])
        d = ImageDraw.Draw(im)
        d.fontmode = '1'                         # no smoothing: real pixels
        d.rectangle([BORDER, BORDER, BORDER + 319, BORDER + 199], fill=PAL[self.bg])
        if self.pic:                             # a picture under the text
            src, px, py = self.pic
            rgb = Image.new('RGB', src.size)
            rgb.putdata([PAL[v] for v in src.get_flattened_data()])
            im.paste(rgb, (BORDER + px, BORDER + py))
        for y0, parts in self.wide:              # the engine's own text: double-wide pixels,
            n = sum(len(t) for t, _ in parts)    # 20 characters across, under the picture
            x0 = BORDER + (320 - 16 * n) // 2
            for t, colr in parts:
                for ch in t:
                    bits = glyph_bits(font.path, screen_code(ch))
                    for gy in range(8):
                        for gx in range(8):
                            if bits[gy][gx]:
                                for dx in (0, 1):
                                    im.putpixel((x0 + 2 * gx + dx, BORDER + y0 + gy), PAL[colr])
                    x0 += 16
        for r in range(-3, 28):                  # rows outside 0-24 are drawn in the border
            for c in range(40):
                code, fg, bg = self.cells[r + 3][c]
                x, y = BORDER + c * 8, BORDER + r * 8
                if bg is not None:
                    d.rectangle([x, y, x + 7, y + 7], fill=PAL[bg])
                if code != 32:
                    bits = glyph_bits(font.path, code)
                    for gy in range(8):
                        for gx in range(8):
                            if bits[gy][gx]:
                                im.putpixel((x + gx, y + gy), PAL[fg])
        for x, y, dw, dh, colr in self.dots:     # (sprites: over the text)
            d.rectangle([BORDER + x, BORDER + y, BORDER + x + dw - 1, BORDER + y + dh - 1], fill=PAL[colr])
        im.resize((w * SCALE, h * SCALE), Image.NEAREST).save(path)


def fkeys(s, top, bottom, starts=(0, 11, 22), off=()):
    """two rows of F keys in four columns; the last column right-justified to
    the screen's edge, the others left-justified at even spacing"""
    for row, items in ((23, top), (24, bottom)):
        for i, (k, word) in enumerate(items):
            if not k:
                continue                                  # unused key: left blank
            text = f'{k} {word}'
            col = starts[i] if i < 3 else 40 - len(text)
            if k in off:                                  # not available: dark grey (as SIDAmp)
                s.put(row, col, k, BLACK, DGREY)
                s.put(row, col + len(k) + 1, word, DGREY)
                continue
            s.put(row, col, k, BLACK, CYAN)               # SIDAmp: key in reverse cyan
            s.put(row, col + len(k) + 1, word, LGREY)


def keys(s, row, items, width=10):
    """F-key line in columns: key names medium grey, words light grey"""
    for i, (k, word) in enumerate(items):
        col = i * width
        s.put(row, col, k, MGREY)
        s.put(row, col + len(k) + 1, word, LGREY)


def box(s, top, left, height, width, color=MGREY):
    """rounded PETSCII frame"""
    right, bottom = left + width - 1, top + height - 1
    put_code(s, top, left, 0x55, color)          # rounded corners
    put_code(s, top, right, 0x49, color)
    put_code(s, bottom, left, 0x4A, color)
    put_code(s, bottom, right, 0x4B, color)
    for c in range(left + 1, right):
        put_code(s, top, c, 0x40, color)         # horizontal line
        put_code(s, bottom, c, 0x40, color)
    for r in range(top + 1, bottom):
        put_code(s, r, left, 0x5D, color)        # vertical line
        put_code(s, r, right, 0x5D, color)


ROLE = {'TITLE': WHITE, 'ALERT': YELLOW, 'INFO': 14, 'WARN': 10, 'PLAIN': LGREY}


def sbar(s, row, items):
    """a SIDAmp bar (sidamp-cbm build_screen.py bar2): horizontal line in
    columns 1-38, labels reversed in their role color with a space each side
    (one centered; two left/right; three left/center/right), the line lit
    light grey within 2 characters of a label, medium grey within 4"""
    for c in range(40):
        s.cells[row + 3][c] = (32, LGREY, None)
    w = [len(t) + 2 for t, _ in items]
    n = len(items)
    pos = [(40 - w[0]) // 2] if n == 1 else ([3, 37 - w[1]] if n == 2 else [3, (40 - w[1]) // 2, 37 - w[2]])
    lv = [0] * 40
    for (t, role), p, wd in zip(items, pos, w):
        for d in (1, 2, 3, 4):
            for x in (p - d, p + wd - 1 + d):
                if 1 <= x <= 38:
                    lv[x] = max(lv[x], 2 if d <= 2 else 1)
    for c in range(1, 39):
        put_code(s, row, c, 0x40, (DGREY, MGREY, LGREY)[lv[c]])
    for (t, role), p in zip(items, pos):
        s.put(row, p, ' ' + t + ' ', BLACK, ROLE[role])     # reverse video


def header(s):
    """SIDAmp-style name line, centered (C64U white, 2600 yellow, version light grey)"""
    s.put(0, 13, 'C64U', WHITE)
    s.put(0, 18, '2600', YELLOW)
    s.put(0, 23, 'V0.11', LGREY)


def needs(turbo=False, reu=False, cmd=False):
    """shown instead of the list when the machine can't run the games (all
    three are required): each with OK (green) or MISSING (yellow), and where
    to turn on the first one missing"""
    s = Screen()
    header(s)
    sbar(s, 1, [('SETUP NEEDED', 'ALERT')])
    s.center(4, 'THE GAMES NEED A C64 ULTIMATE OR', LGREY)
    s.center(5, 'ULTIMATE 64 WITH ALL OF THESE ON:', LGREY)
    box(s, 7, 4, 7, 32)
    for i, (name, ok) in enumerate((('TURBO', turbo), ('REU (16 MB)', reu), ('COMMAND INTERFACE', cmd))):
        s.put(9 + i, 7, name, LGREY)
        s.put(9 + i, 33 - (2 if ok else 7), 'OK' if ok else 'MISSING', 5 if ok else YELLOW)
    if not turbo:
        s.center(15, 'SET TURBO CONTROL TO:', LGREY)
        s.put(16, 4, 'C64U', LGREY)
        s.put(16, 10, 'C64U TURBO REGISTERS', WHITE)
        s.put(17, 4, 'U64', LGREY)
        s.put(17, 10, 'U64 TURBO REGISTERS', WHITE)
    else:
        s.center(15, 'TURN ON IN THE ULTIMATE MENU:', LGREY)
        s.center(16, 'RAM EXPANSION UNIT, 16 MB' if not reu else 'COMMAND INTERFACE', WHITE)
    s.center(20, 'OR KEEP C64U-2600.CFG NEXT TO', LGREY)
    s.center(21, 'C64U-2600.PRG: IT TURNS THEM ON', LGREY)
    sbar(s, 24, [('PRESS ANY KEY TO RESET', 'INFO')])
    return s


def searching(path, looked):
    """start-up, when games/ isn't next to the program: the folder being
    looked in, so a big card doesn't look like a hang"""
    s = Screen()
    header(s)
    sbar(s, 1, [('LOOKING FOR GAMES', 'TITLE')])
    s.center(6, 'NO GAMES FOLDER NEXT TO THE PROGRAM,', LGREY)
    s.center(7, 'SO THE DRIVES ARE BEING SEARCHED FOR', LGREY)
    s.center(8, 'C64U-2600/GAMES', WHITE)
    box(s, 11, 1, 5, 38)
    s.put(13, 3, path[:34], WHITE)
    s.put(18, 8, f'FOLDERS SEARCHED: {looked:4d}', LGREY)
    sbar(s, 24, [('RUN/STOP: STOP LOOKING', 'INFO')])
    return s


FAVS = {'QB', 'STRIKE ZONE XMAS', 'EXAMPLE GAME 05', 'EXAMPLE GAME 21'}


def game_list(extra=22, first=0, sel=0, favs=False, hearts=None, bar=None):
    """one line per game, scroll bar in column 39 (only when the list is longer
    than a page), details of the chosen game in a rounded box below the list"""
    s = Screen()
    header(s)
    sbar(s, 1, [('FAVORITES' if favs else 'GAME LIST', 'TITLE')])
    games = [('QB', '2001', 'PAL', 'ANDREW DAVIE', 'XYPE', '1 PLAYER', 'PUZZLE'),
             ('STRIKE ZONE XMAS', '2023', 'PAL60', 'E. SMITH & K. MOSLEY', 'HOMEBREW', '1-2 PLAYERS', 'SPORTS')]
    games += [(f'EXAMPLE GAME {i:02d}', '20XX', 'PAL', '', '', '', '') for i in range(3, 3 + extra)]
    hearts = FAVS if hearts is None else hearts
    if favs:                                         # the curated list: same screen, favorites only
        games = [g for g in games if g[0] in hearts]
    page, top = 12, 3
    for i in range(min(page, len(games))):
        g = games[first + i]
        r = top + i
        fg, bg, fg2 = (BLACK, WHITE, BLACK) if first + i == sel else (LGREY, None, LGREY)   # SIDAmp cursor
        if bg is not None:
            s.put(r, 0, ' ' * 39, fg, bg)
        if g[0] in hearts and not favs:                # favorite: a heart (not needed in FAVORITES)
            s.put(r, 0, '♥', BLACK if bg is not None else 10, bg)
        s.put(r, 1, g[0], fg, bg)
        s.put(r, 28, f'{g[1]}  {g[2]}', fg2, bg)
    n = len(games)
    if n > page:                                     # scroll bar only when needed
        tsize = max(1, page * page // n)
        tpos = top + (page - tsize) * first // max(1, n - page)
        for r in range(top, top + page):
            put_code(s, r, 39, 0x66, DGREY)          # track: checkerboard (screen code $66)
        for r in range(tpos, tpos + tsize):
            put_code(s, r, 39, 0x20, MGREY, MGREY)   # marker
    g = games[sel]                                   # details box
    if not g[3]:
        g = g[:3] + ('AUTHOR NAME', 'PUBLISHER', '1 PLAYER', 'GENRE')
    box(s, 16, 0, 5, 40)
    s.put(17, 2, g[0], WHITE)
    if len(g[0]) + 4 + len(g[3]) <= 36:              # title BY author on one line
        s.put(17, 3 + len(g[0]), 'BY', MGREY)
        s.put(17, 6 + len(g[0]), g[3], LGREY)
        s.put(18, 2, g[1], LGREY)
        s.put(18, 8, g[4], LGREY)
        s.put(19, 2, g[2], LGREY)
        s.put(19, 9, g[5], LGREY)
        s.put(19, 22, g[6], LGREY)
    else:                                            # too long: the author gets line 2
        s.put(18, 2, 'BY', MGREY)
        s.put(18, 5, g[3], LGREY)
        s.put(19, 2, '  '.join(x for x in (g[1], g[2], g[5], g[6]) if x), LGREY)
    what = 'FAVORITES' if favs else 'GAMES'
    sbar(s, 22, bar or [(f'{first + 1}-{min(first + page, n)} OF {n} {what}', 'INFO')])
    fkeys(s, [('F1', 'SELECT'), ('F3', 'RANDOM'), ('F5', 'HELP'), ('F7', 'CONFIG')],
             [('F2', 'DISK'), ('F4', 'ALL' if favs else 'FAVS'), ('F6', 'ABOUT'), ('F8', 'QUIT')],
          off=() if hearts else ('F4',))                 # no favorites yet: FAVS greyed out
    return s


RED, GREEN, BLUE, PURPLE, ORANGE, BROWN, LRED, LGREEN, LBLUE = 2, 5, 6, 4, 8, 9, 10, 13, 14
def holiday():
    """first release (one game): the list with a holiday scene in the rows
    the other games would take (original PETSCII art)"""
    s = Screen()
    header(s)
    sbar(s, 1, [('HAPPY HOLIDAYS', 'TITLE')])
    # the one game, as the list shows it (cursor on it)
    s.put(3, 0, ' ' * 39, BLACK, WHITE)
    s.put(3, 1, 'STRIKE ZONE XMAS', BLACK, WHITE)
    # snow falling
    rnd = random.Random(26)
    for r in range(5, 14):
        for c in range(40):
            if rnd.random() < 0.13 and not ((r >= 6 and 0 <= c <= 11) or (15 <= c <= 24) or (r >= 12 and 12 <= c <= 27) or (r >= 8 and 29 <= c <= 35)):
                put_code(s, r, c, 0x2E if rnd.random() < 0.7 else 0x2A, WHITE if rnd.random() < 0.5 else LGREY)
    # garland across the top of the scene
    cols = [RED, YELLOW, LGREEN, CYAN, PURPLE]
    for c in range(40):
        put_code(s, 5, c, 0x40 if c % 2 else 0x51, DGREY if c % 2 else cols[(c // 2) % 5])
    # the tree
    cx = 19
    put_code(s, 6, cx, 0x5A, YELLOW)                         # star
    orn = {(8, 0): RED, (9, -1): YELLOW, (10, 1): CYAN, (11, -1): PURPLE, (11, 2): RED,
           (12, -2): LBLUE, (12, 1): YELLOW}
    for i, r in enumerate(range(7, 13)):
        w = (0, 0, 1, 1, 2, 2)[i]
        put_code(s, r, cx - w, 0x69 - 0x69 + 0x5F if False else 0xE9 - 0x80, GREEN)   # placeholder
        for c in range(cx - w, cx + w + 1):
            put_code(s, r, c, 0x20, GREEN, GREEN)
        put_code(s, r, cx - w - 1, 0x5F, GREEN)             # slopes
        put_code(s, r, cx + w + 1, 0x69, GREEN)
        for (rr, dc), colr in orn.items():
            if rr == r:
                put_code(s, r, cx + dc, 0x51, colr, GREEN)
    put_code(s, 13, cx - 1, 0x20, BROWN, BROWN)
    put_code(s, 13, cx, 0x20, BROWN, BROWN)
    put_code(s, 13, cx + 1, 0x20, BROWN, BROWN)
    # presents
    for c0, w, colr, rib in ((cx - 6, 3, RED, YELLOW), (cx - 3, 2, BLUE, WHITE), (cx + 2, 2, PURPLE, LGREEN), (cx + 4, 3, LGREEN, RED)):
        for c in range(c0, c0 + w):
            put_code(s, 13, c, 0x20, colr, colr)
        put_code(s, 13, c0 + w // 2, 0x5D, rib, colr)
        put_code(s, 12, c0 + w // 2, 0x56, rib)               # bow
    # snowman
    sx = 32
    put_code(s, 9, sx, 0x20, DGREY, DGREY)                   # hat, its brim on the head
    put_code(s, 10, sx - 1, 0x64, DGREY); put_code(s, 10, sx, 0x20, DGREY, DGREY); put_code(s, 10, sx + 1, 0x64, DGREY)
    put_code(s, 11, sx, 0x51, WHITE)                         # head
    put_code(s, 12, sx - 1, 0x5F, WHITE); put_code(s, 12, sx, 0x51, BLACK, WHITE); put_code(s, 12, sx + 1, 0x69, WHITE)
    for c in (sx - 1, sx, sx + 1):
        put_code(s, 13, c, 0x20, WHITE, WHITE)
    put_code(s, 13, sx, 0x51, BLACK, WHITE)
    put_code(s, 11, sx - 2, 0x4D, BROWN); put_code(s, 11, sx + 2, 0x4E, BROWN)   # arms
    # reindeer, facing the tree
    def p(r, c, code, fg, bg=None): put_code(s, r, c - 2, code, fg, bg)
    p(9, 9, 0x4D, MGREY); p(9, 10, 0x4E, MGREY)              # antlers: two beams from the
    p(8, 8, 0x4D, MGREY); p(8, 11, 0x4E, MGREY)              # middle of the head, going
    p(7, 7, 0x4D, MGREY); p(7, 12, 0x4E, MGREY)              # out and up,
    p(8, 9, 0x5D, MGREY); p(8, 10, 0x5D, MGREY)              # a point straight up
    p(7, 8, 0x5D, MGREY); p(7, 11, 0x5D, MGREY)              # from each bend
    p(8, 7, 0x63, MGREY); p(8, 12, 0x63, MGREY)              # and one out to the side
    p(10, 9, 0x20, ORANGE, ORANGE); p(10, 10, 0x20, ORANGE, ORANGE)  # head
    s.dots.append(((9 - 2) * 8 + 6, 10 * 8 + 2, 2, 2, BLACK))    # eye (a sprite), above the snout
    p(10, 11, 0x51, RED)                                     # nose
    p(11, 8, 0x5F, ORANGE)                                    # neck
    for c in range(4, 9):
        p(11 if c < 8 else 11, c, 0x20, ORANGE, ORANGE)
        p(12, c, 0x20, ORANGE, ORANGE)
    p(11, 8, 0x20, ORANGE, ORANGE); p(11, 9, 0x69, ORANGE)
    p(10, 4, 0x62, ORANGE); p(10, 5, 0x62, ORANGE); p(10, 6, 0x62, ORANGE); p(10, 7, 0x62, ORANGE)
    p(11, 3, 0x69, ORANGE)                                    # tail
    for c in (4, 5, 7, 8):
        p(13, c, 0x65 if c in (4, 7) else 0x67, ORANGE)       # legs
    # more snow around the reindeer: in the empty cells, none right next to it
    rnd2 = random.Random(1225)
    def empty(r, c):
        return not (0 <= c < 40) or (s.cells[r + 3][c][0] == 32 and s.cells[r + 3][c][2] is None)
    for r in range(6, 14):
        for c in range(0, 13):
            if all(empty(r, cc) for cc in (c - 1, c, c + 1)) and empty(r - 1, c) and empty(r + 1, c) and rnd2.random() < 0.4:
                put_code(s, r, c, 0x2E if rnd2.random() < 0.7 else 0x2A, WHITE if rnd2.random() < 0.5 else LGREY)
    # ground
    for c in range(40):
        put_code(s, 14, c, 0x20, WHITE, WHITE) if False else put_code(s, 14, c, 0x63, WHITE)
    s.center(15, "SEASON'S GREETINGS FROM CHRIS KEWL", LRED)
    # details box, as on the list
    box(s, 16, 0, 5, 40)
    s.put(17, 2, 'STRIKE ZONE XMAS', WHITE)
    s.put(18, 2, 'BY', MGREY); s.put(18, 5, 'E. SMITH & K. MOSLEY', LGREY)
    s.put(19, 2, '2023  PAL60  1-2 PLAYERS  SPORTS', LGREY)
    sbar(s, 22, [('1 GAME', 'INFO')])
    fkeys(s, [('F1', 'SELECT'), ('F3', 'RANDOM'), ('F5', 'HELP'), ('F7', 'CONFIG')],
             [('F2', 'DISK'), ('F4', 'FAVS'), ('F6', 'ABOUT'), ('F8', 'QUIT')], off=('F4',))
    return s

def game_page(g):
    """what opens when a game is chosen: everything from its metadata, the
    2600 console switches, then F keys (SIDAmp style)"""
    s = Screen()
    header(s)
    sbar(s, 1, [(('♥ ' if g.get('FAV') else '') + g['TITLE'], 'TITLE')])
    s.center(3, 'BY ' + g['AUTHOR'], WHITE)
    rows = [('PUBLISHER', 'PUBLISHER'), ('RELEASED', 'RELEASED'), ('VERSION', 'VERSION'),
            ('GENRE', 'GENRE'), ('PLAYERS', 'PLAYERS'), ('CONTROLS', 'CONTROLS'),
            ('REGION', 'REGION'), ('LICENSE', 'LICENSE')]
    for i, (k, key) in enumerate(rows):
        s.put(6 + i, 4, k, MGREY)
        s.put(6 + i, 15, g.get(key, '----'), LGREY)
    box(s, 17, 0, 4, 40)                                   # two lines, a blank row, then the bar
    s.put(17, 2, ' CONFIG ', MGREY)
    for r, (k1, v1, k2, v2) in enumerate((
            ('TV', 'COLOR', 'DIFFICULTY', 'B/B'),
            ('JOYSTICKS' if g['TWO'] else 'JOYSTICK', 'PORT 2+1' if g['TWO'] else 'PORT 2', '', ''))):
        s.put(18 + r, 2, k1, MGREY)                         # setting: medium grey
        s.put(18 + r, 12, v1, LGREY)                        # its value: light grey
        s.put(18 + r, 22, k2, MGREY)
        s.put(18 + r, 33, v2, LGREY)
    needs = g.get('NEEDS')                          # made for a newer loader: can't start
    sbar(s, 22, [(f'REQUIRES C64U 2600 V{needs} OR ABOVE', 'ALERT')] if needs else [(g['STATUS'], 'INFO')])
    off = [] if g['SHOTS'] else ['F5']
    if needs:
        off += ['F1', 'F7']
    fkeys(s, [('F1', 'PLAY'), ('F3', 'HOW TO'), ('F5', 'SHOTS'), ('F7', 'CONFIG')],
             [('*', 'FAVORITE'), ('', ''), ('', ''), ('←', 'BACK')], off=tuple(off))
    return s


def game_config(g, unsaved=False):
    """F7 on the game page: this game's own settings (SIDAmp config style)"""
    s = Screen()
    header(s)
    sbar(s, 1, [(g['TITLE'] + ' CONFIG', 'TITLE')])
    items = [('TV', 'COLOR'), ('LEFT DIFFICULTY', 'B'), ('RIGHT DIFFICULTY', 'B'),
             ('LEFT JOYSTICK', 'PORT 2')]
    if g['TWO']:                                           # 2600's right controller
        items.append(('RIGHT JOYSTICK', 'PORT 1'))
    items.append(('SPEED', 'FULL'))
    for i, (k, v) in enumerate(items):
        line = ' ' + (k + ' ' * 17)[:17] + '< ' + v + ' >'
        line = (line + ' ' * 30)[:30]
        if i == 1:
            s.put(5 + i * 2, 5, line, BLACK, WHITE)          # SIDAmp cursor
        else:
            s.put(5 + i * 2, 5, line[:18], MGREY)            # setting: medium grey
            s.put(5 + i * 2, 23, line[18:], LGREY)           # value: light grey
    s.center(18, 'CRSR UP/DOWN PICKS, LEFT/RIGHT CHANGES', DGREY)
    s.center(19, 'SAVED FOR THIS GAME ONLY', DGREY)
    if unsaved:
        sbar(s, 22, [('NOT SAVED YET', 'WARN')])
    else:
        sbar(s, 22, [('SAVED', 'INFO')])
    fkeys(s, [('F1', 'SAVE'), ('F3', 'DEFAULTS'), ('', ''), ('←', 'BACK')],   # one row: only 3 keys
             [('', ''), ('', ''), ('', ''), ('', '')])
    return s


def shot_view(pic, parts=None, items=None, keys=True, can_delete=True):
    """F5 on the game page. A still picture can be shown pixel by pixel on the
    C64U, as Run Stop Restored's Christmas demo does (unrolled color writes,
    one per pixel at 64 MHz), so the viewer's text is normal size: a SIDAmp
    bar in the border above the picture (items) and the keys in the border
    under it, each a blank row clear of the picture. parts: the game
    engine's own double-wide text under the picture instead (in a game)."""
    s = Screen()
    if parts:                                       # in a game: the picture where the engine puts it
        s.pic = (Image.open(pic).resize((320, 192), Image.NEAREST), 0, 0)
        s.wide.append((200, parts))                 # 8 blank rows, then the text (MSGPAL)
        return s
    s.pic = (Image.open(pic).resize((320, 192), Image.NEAREST), 0, 8)   # rows 1-24
    if items:
        sbar(s, -1, items)
    if keys:
        r = 26
        s.put(r, 1, 'CRSR', BLACK, CYAN); s.put(r, 6, 'PREV / NEXT', LGREY)
        dk, dw = (BLACK, CYAN), LGREY
        if not can_delete:                          # game pictures can't be deleted: greyed out
            dk, dw = (BLACK, DGREY), DGREY
        s.put(r, 19, 'DEL', *dk); s.put(r, 23, 'DELETE', dw)
        s.put(r, 32, '←', BLACK, CYAN); s.put(r, 34, 'BACK', LGREY)
    return s


def loader_config(sel=0, unsaved=False):
    """F7 on the main list: settings for the whole loader (same look as a
    game's config). Per-game config starts from the DEFAULT ones."""
    s = Screen()
    header(s)
    sbar(s, 1, [('CONFIG', 'TITLE')])
    groups = [('LIST', [('START ON', 'ALL GAMES'), ('SORT BY', 'TITLE'), ('SHOW', 'ALL REGIONS')]),
              ('NEW GAMES START WITH', [('PLAYER 1', 'PORT 2'), ('SPEED', 'FULL')]),
              ('PLAYING', [('TITLE CARD', 'ON'), ('RANDOM GAME', 'SHOW PAGE')])]
    r, i = 3, 0
    for head, items in groups:
        s.put(r, 3, head, WHITE)
        r += 2                                           # blank row under the heading
        for k, v in items:
            line = ' ' + (k + ' ' * 16)[:16] + '< ' + v + ' >'
            line = (line + ' ' * 34)[:34]
            if i == sel:
                s.put(r, 3, line, BLACK, WHITE)              # SIDAmp cursor
            else:
                s.put(r, 3, line[:17], MGREY)                # setting: medium grey
                s.put(r, 20, line[17:], LGREY)               # value: light grey
            r += 1
            i += 1
        r += 1
    s.center(20, 'CRSR UP/DOWN PICKS, LEFT/RIGHT CHANGES', DGREY)
    sbar(s, 22, [('NOT SAVED YET', 'WARN')] if unsaved else [('SAVED', 'INFO')])
    fkeys(s, [('F1', 'SAVE'), ('F3', 'DEFAULTS'), ('', ''), ('←', 'BACK')],
             [('', ''), ('', ''), ('', ''), ('', '')])
    return s


def dialog(s, title, text, choices, sel=0, top=9):
    """sidamp-cbm's pop-up (build_xplus.py QUIT TO BASIC): a 32-wide square
    box, the title reversed in the top line, a message, then the choices;
    left/right moves the reversed cursor, RETURN picks"""
    left, w = 4, 30
    for r in range(top - 1, top + 7):                     # a black margin all round, so it stands out
        s.put(r, left - 1, ' ' * (w + 4), LGREY, BLACK)   # solid black, even over a picture
    put_code(s, top, left, 0x70, LGREY, BLACK)
    put_code(s, top, left + w + 1, 0x6E, LGREY, BLACK)
    put_code(s, top + 5, left, 0x6D, LGREY, BLACK)
    put_code(s, top + 5, left + w + 1, 0x7D, LGREY, BLACK)
    for c in range(1, w + 1):
        put_code(s, top, left + c, 0x40, LGREY, BLACK)
        put_code(s, top + 5, left + c, 0x40, LGREY, BLACK)
    for r in range(1, 5):
        put_code(s, top + r, left, 0x5D, LGREY, BLACK)
        put_code(s, top + r, left + w + 1, 0x5D, LGREY, BLACK)
        s.put(top + r, left + 1, ' ' * w, LGREY, BLACK)   # the box hides what's under it
    t = ' ' + title + ' '
    s.put(top, left + 1 + (w - len(t)) // 2, t, BLACK, WHITE)
    s.put(top + 2, left + 1 + (w - len(text)) // 2, text, WHITE, BLACK)
    if len(choices) == 2:                                 # sidamp-cbm: NO at 8, YES at 18
        slots = [left + 1 + 9, left + 1 + 19]
    else:
        slots = [left + 1 + 5 + 10 * i for i in range(len(choices))]
    for i, (ch, x) in enumerate(zip(choices, slots)):
        lab = ' ' + ch + ' '
        if i == sel:
            s.put(top + 4, x - len(lab) // 2, lab, BLACK, WHITE)
        else:
            s.put(top + 4, x - len(lab) // 2, lab, LGREY, BLACK)


_QUAD = {}


def quad_chars(fontpath):
    """2x2-pixel patterns -> screen code, from the font itself (codes 0-255,
    so the reversed ones count too)"""
    if fontpath not in _QUAD:
        m = {}
        for code in range(256):
            b = glyph_bits(fontpath, code)
            q = []
            for qy in (0, 4):
                for qx in (0, 4):
                    v = {b[y][x] for y in range(qy, qy + 4) for x in range(qx, qx + 4)}
                    q.append(v.pop() if len(v) == 1 else None)
            if None not in q:
                m.setdefault(tuple(int(x) for x in q), code)
        _QUAD[fontpath] = m
    return _QUAD[fontpath]


def big_text(s, fontpath, row, text, colors, col0=None):
    """text at twice the C64's size: each letter's 8x8 pixels become 4x4
    cells of quarter-block characters (the C64 font itself, so no new art).
    colors: one per cell row (4)"""
    q = quad_chars(fontpath)
    if col0 is None:
        col0 = (40 - 4 * len(text)) // 2
    for i, ch in enumerate(text):
        b = glyph_bits(fontpath, screen_code(ch))
        for cy in range(4):
            for cx in range(4):
                pat = (b[2 * cy][2 * cx], b[2 * cy][2 * cx + 1], b[2 * cy + 1][2 * cx], b[2 * cy + 1][2 * cx + 1])
                code = q[tuple(int(x) for x in pat)]
                if code != 32:
                    put_code(s, row + cy, col0 + 4 * i + cx, code, colors[cy])


def title_card(g, fontpath):
    """shown while a game loads (TITLE CARD ON): its name in big letters,
    then who made it and how it's set up"""
    s = Screen()
    words, lines = g['TITLE'].split(), ['']
    for w in words:                                   # 10 big letters a line
        if lines[-1] and len(lines[-1]) + 1 + len(w) > 10:
            lines.append(w)
        else:
            lines[-1] = (lines[-1] + ' ' + w).strip()
    top = max(1, (16 - 4 * len(lines)) // 2)
    for i, line in enumerate(lines):
        big_text(s, fontpath, top + 4 * i, line, (WHITE, WHITE, LGREY, MGREY))
    r = top + 4 * len(lines) + 1
    s.center(r, 'BY ' + g['AUTHOR'], WHITE)
    info = [('', g['REGION']), ('', g['PLAYERS'] + (' PLAYERS' if g['PLAYERS'] != '1' else ' PLAYER'))]
    line = '   '.join(v for _, v in info)
    s.center(r + 2, line, LGREY)
    ports = [('PLAYER 1', 'PORT 2')] + ([('PLAYER 2', 'PORT 1')] if g['TWO'] else [])
    text = '   '.join(f'{k} {v}' for k, v in ports)
    c = (40 - len(text)) // 2
    for k, v in ports:
        s.put(r + 4, c, k, MGREY)
        s.put(r + 4, c + len(k) + 1, v, LGREY)
        c += len(k) + len(v) + 4
    s.center(23, 'LOADING', YELLOW)
    return s


def qr_cells(s, fontpath, row, col, url, color=WHITE, error='m', bq=2):
    """sidamp-cbm's About QR code (build_help.py): light modules drawn in
    quarter blocks, two modules a character, with a quiet zone"""
    import segno
    m = [list(r) for r in segno.make(url, error=error, boost_error=False, micro=False).matrix]
    n = len(m) + 2 * bq + 1
    light = [[0] * n for _ in range(n)]
    for y in range(1, n):
        for x in range(1, n):
            light[y][x] = 1
    for y, r in enumerate(m):
        for x, v in enumerate(r):
            light[y + bq + 1][x + bq + 1] = 0 if v else 1
    q = quad_chars(fontpath)
    for r in range(n // 2):
        for c in range(n // 2):
            code = q[(light[2 * r][2 * c], light[2 * r][2 * c + 1], light[2 * r + 1][2 * c], light[2 * r + 1][2 * c + 1])]
            put_code(s, row + r, col + c, code, color)
    return n // 2


def buy_page(g, fontpath, n, total):
    """HOW TO page 1 of a game still for sale (BUY in game.txt): the QR code
    on the left (the short link), BUY NOW (green, red right-justified), what
    it's for and what it is on the right, the store link centered under it"""
    s = Screen()
    header(s)
    sbar(s, 1, [('HOW TO: ' + g['TITLE'], 'TITLE')])
    col = qr_cells(s, fontpath, 3, 0, g['BUY'], error='q') + 1
    big_text(s, fontpath, 3, 'BUY', (LGREEN, LGREEN, GREEN, GREEN), col)
    big_text(s, fontpath, 7, 'NOW', (LRED, LRED, RED, RED), 39 - 12)
    r = 11
    for t, c in [(g['BUYFOR'], YELLOW), ('', 0)] + [(t, WHITE) for t in g['BUYNAME']] + \
            [(t, LGREY) for t in g['BUYWHAT']] + [('', 0), ('SCAN THE CODE OR VISIT:', LGREY)]:
        if t:
            assert len(t) <= 39 - col, t
            s.put(r, col, t, c)
        r += 1
    for t in g['BUYLINK']:
        r += 1
        s.center(r, t, CYAN)
    sbar(s, 22, [(f'PAGE {n}/{total}', 'PLAIN')])
    s.put(24, 1, '+', BLACK, CYAN); s.put(24, 3, 'NEXT PAGE', LGREY)
    s.put(24, 15, '-', BLACK, CYAN); s.put(24, 17, 'PREV PAGE', LGREY)
    s.put(24, 32, '←', BLACK, CYAN); s.put(24, 34, 'BACK', LGREY)
    return s


def about(fontpath):
    """F6 page 1, like sidamp-cbm's About: QR code to chriskewl.com on the
    left, the name in big letters on the right and the details under it"""
    s = Screen()
    header(s)
    sbar(s, 1, [('ABOUT', 'TITLE')])
    size = qr_cells(s, fontpath, 4, 1, 'https://chriskewl.com')
    big_text(s, fontpath, 4, 'C64U', (WHITE,) * 4, 20)
    big_text(s, fontpath, 8, '2600', (YELLOW,) * 4, 20)
    s.put(13, 19, 'V0.11 BY CHRIS KEWL', WHITE)
    s.put(15, 19, 'ATARI 2600 GAMES', LGREY)
    s.put(16, 19, 'ON THE C64 ULTIMATE', LGREY)
    s.put(3 + size, 19, 'INFO AND UPDATES:', LGREY)
    s.put(4 + size, 19, 'CHRISKEWL.COM', CYAN)
    sbar(s, 22, [('PAGE 1/2', 'PLAIN')])
    s.put(24, 1, '+', BLACK, CYAN); s.put(24, 3, 'NEXT PAGE', LGREY)
    s.put(24, 32, '←', BLACK, CYAN); s.put(24, 34, 'BACK', LGREY)
    return s


def thanks():
    """F6 page 2, like sidamp-cbm's GREETZ: a name in its own color, what
    they did under it"""
    s = Screen()
    header(s)
    sbar(s, 1, [('THANKS', 'TITLE')])
    e = [('THE GAMES\' AUTHORS', 14, ['EVERY GAME IS THEIRS: SEE ITS PAGE']),
         ('GIDEON ZWEIJTZER', 3, ['THE ULTIMATE 64, THE C64U AND THE', 'COMMAND INTERFACE']),
         ('RUN STOP RESTORED', 13, ['THE .FPI PICTURE FORMAT']),
         ('SIDAMP', 10, ['THE LOOK AND FEEL OF THE MENUS']),
         ('ATARIAGE', 7, ['THE ATARI 2600 COMMUNITY'])]
    r = 3
    for name, c, lines in e:
        s.put(r, 2, name, c)
        r += 1
        for t in lines:
            s.put(r, 4, t, LGREY)
            r += 1
        r += 1
    s.put(r, 2, '...AND YOU, FOR PLAYING!', WHITE)
    sbar(s, 22, [('PAGE 2/2', 'PLAIN')])
    s.put(24, 15, '-', BLACK, CYAN); s.put(24, 17, 'PREV PAGE', LGREY)
    s.put(24, 32, '←', BLACK, CYAN); s.put(24, 34, 'BACK', LGREY)
    return s


KEYS_PAGE = [('#IN-GAME KEYS', None), None, ('F1', 'GAME RESET'), ('F3', 'GAME SELECT'),
             ('F5', 'JOYSTICKS / KEYBOARD'), ('F7', 'SAVE A SCREENSHOT'),
             ('F8 ←', 'BACK TO THE MENU'), None,
             ('#KEYBOARD (TOGGLE WITH F5)', None), None, ('', 'PLAYER 1     PLAYER 2'),
             ('MOVE', 'W A S D      O K L ;'), ('FIRE', 'SPACE        RIGHT SHIFT')]


def how_to_pages(path):
    """the INSTRUCTIONS pages of a game.txt, after the loader's own keys page"""
    t = open(path).read()
    t = t[t.index('INSTRUCTIONS:') + len('INSTRUCTIONS:'):].strip('\n')
    return [KEYS_PAGE] + [p.strip('\n').split('\n') for p in t.split('----')]


def how_to(g, pages, n, title=None):
    """F3 on the game page, laid out like SIDAmp's help pages: F keys reversed
    cyan, other keys yellow, words light grey, headings white"""
    s = Screen()
    header(s)
    sbar(s, 1, [(title or 'HOW TO: ' + g['TITLE'], 'TITLE')])
    for i, line in enumerate(pages[n]):
        r = 3 + i
        if line is None:
            continue
        if isinstance(line, tuple):                       # keys page
            k, v = line
            if v is None:
                s.put(r, 1, k[1:], WHITE)
            elif k in ('', 'MOVE', 'FIRE'):                  # keyboard table
                if k:
                    s.put(r, 2, k, MGREY)
                for j, part in enumerate((v[:13].strip(), v[13:].strip())):
                    s.put(r, 13 + 13 * j, part, MGREY if not k else YELLOW)
                continue
            else:                                         # keys: F keys and ← reversed cyan, others yellow,
                c = 12 - len(k)                           # right-justified against the words (as SIDAmp)
                for tok in k.split(' '):
                    if (tok.startswith('F') and len(tok) == 2) or tok == '←':
                        s.put(r, c, tok, BLACK, CYAN)
                    else:
                        s.put(r, c, tok, YELLOW)
                    c += len(tok) + 1
            if v:
                s.put(r, 13, v, LGREY)
        elif line.startswith('#'):
            s.put(r, 1, line[1:], WHITE)
        else:
            s.put(r, 1, line, LGREY)
    sbar(s, 22, [(f'PAGE {n + 1}/{len(pages)}', 'PLAIN')])
    s.put(24, 1, '+', BLACK, CYAN); s.put(24, 3, 'NEXT PAGE', LGREY)
    s.put(24, 15, '-', BLACK, CYAN); s.put(24, 17, 'PREV PAGE', LGREY)
    s.put(24, 32, '←', BLACK, CYAN); s.put(24, 34, 'BACK', LGREY)
    return s


HELP_PAGES = [
    [('#GAME LIST', None), None, ('CRSR', 'MOVE'), ('RETURN F1', 'OPEN THE GAME'),
     ('*', 'FAVORITE ON / OFF'), None, ('F3', 'RANDOM GAME'), ('F4', 'FAVORITES / ALL'),
     ('F2', 'READ THE DISK AGAIN'), ('F6', 'ABOUT'), ('F7', 'CONFIG'), ('F8', 'QUIT')],
    [('#GAME PAGE', None), None, ('RETURN F1', 'PLAY'), ('F3', 'HOW TO PLAY'), ('F5', 'SCREENSHOTS'),
     ('F7', 'THIS GAME\'S CONFIG'), ('*', 'FAVORITE ON / OFF'), ('F8 ←', 'BACK TO THE LIST')],
]


QB = {'TITLE': 'QB', 'AUTHOR': 'ANDREW DAVIE', 'PUBLISHER': 'XYPE', 'RELEASED': '2001',
      'VERSION': '2.15', 'GENRE': 'PUZZLE', 'PLAYERS': '1', 'CONTROLS': 'JOYSTICK',
      'REGION': 'PAL', 'LICENSE': 'PRIVATE TEST COPY', 'TV': 'COLOR', 'STATUS': '3 PICTURES', 'TWO': False, 'SHOTS': 3, 'FAV': True}
SZ = {'TITLE': 'STRIKE ZONE XMAS', 'AUTHOR': 'E. SMITH & K. MOSLEY', 'PUBLISHER': 'HOMEBREW', 'RELEASED': 'DEC 8, 2023',
      'VERSION': 'XMAS', 'GENRE': 'SPORTS / BOWLING', 'PLAYERS': '1-2', 'CONTROLS': '2 JOYSTICKS',
      'REGION': 'PAL60', 'LICENSE': 'FREE TO SHARE', 'TV': 'COLOR', 'STATUS': 'NO PICTURES', 'TWO': True, 'SHOTS': 0}


if __name__ == '__main__':
    font = ImageFont.truetype(sys.argv[1], 8)
    out = sys.argv[2]
    os.makedirs(out, exist_ok=True)
    holiday().render(font, os.path.join(out, 'loader-holiday.png'))
    game_list().render(font, os.path.join(out, 'loader-list.png'))
    game_list(0).render(font, os.path.join(out, 'loader-list-short.png'))
    game_list(38, 0, 1, favs=True).render(font, os.path.join(out, 'loader-favorites.png'))
    game_list(38, 0, 1).render(font, os.path.join(out, 'loader-main-40.png'))
    q = game_list(38, 0, 1)
    dialog(q, 'QUIT TO BASIC', 'YOU SURE YOU WISH TO QUIT?', ['NO', 'YES'])
    q.render(font, os.path.join(out, 'loader-quit.png'))
    q = game_list(38, 0, 1)
    dialog(q, 'QUIT TO BASIC', 'SAVE THE CONFIG FIRST?', ['CANCEL', 'NO', 'YES'], 2)
    q.render(font, os.path.join(out, 'loader-quit-save.png'))
    game_list(38, 0, 0, hearts=set()).render(font, os.path.join(out, 'loader-main-nofavs.png'))
    game_list(38, 0, 0).render(font, os.path.join(out, 'loader-scroll-top.png'))
    game_list(38, 12, 19).render(font, os.path.join(out, 'loader-scroll-middle.png'))
    game_list(38, 28, 39).render(font, os.path.join(out, 'loader-scroll-bottom.png'))
    game_page(QB).render(font, os.path.join(out, 'loader-game-qb.png'))
    game_page(SZ).render(font, os.path.join(out, 'loader-game-sz.png'))
    game_page(dict(QB, NEEDS='8.0')).render(font, os.path.join(out, 'loader-game-newer.png'))
    game_config(QB, True).render(font, os.path.join(out, 'loader-game-config.png'))
    game_config(SZ).render(font, os.path.join(out, 'loader-game-config-sz.png'))
    loader_config(1, True).render(font, os.path.join(out, 'loader-config.png'))
    about(font.path).render(font, os.path.join(out, 'loader-about.png'))
    thanks().render(font, os.path.join(out, 'loader-thanks.png'))
    title_card(SZ, font.path).render(font, os.path.join(out, 'loader-card-sz.png'))
    title_card(QB, font.path).render(font, os.path.join(out, 'loader-card-qb.png'))
    here = os.path.dirname(os.path.abspath(__file__))
    hp = HELP_PAGES + [KEYS_PAGE]
    for n in range(len(hp)):
        how_to(QB, hp, n, 'HELP').render(font, os.path.join(out, f'loader-help-{n + 1}.png'))
    for g, name in ((QB, 'qb'), (SZ, 'sz')):
        pages = how_to_pages(os.path.join(here, '..', 'games', name, 'game.txt'))
        for n in range(len(pages)):
            how_to(g, pages, n).render(font, os.path.join(out, f'loader-howto-{name}-{n + 1}.png'))
    g = dict(SZ, BUY='HTTPS://S.CHRISKEWL.COM/8EE1', BUYFOR='FOR THE ATARI 2600/7800',
             BUYNAME=['STRIKE ZONE BOWLING'], BUYWHAT=['CARTRIDGE, BOX, MANUAL', 'AND POSTER AT ATARIAGE'],
             BUYLINK=['STORE.ATARIAGE.COM/PRODUCTS/', 'STRIKE-ZONE-BOWLING-ATARI-2600'])
    buy_page(g, sys.argv[1], 1, len(how_to_pages(os.path.join(here, '..', 'games', 'sz', 'game.txt'))) + 1) \
        .render(font, os.path.join(out, 'loader-howto-sz-buy.png'))
    if len(sys.argv) > 3:                        # 2600 frames (C64 color numbers) for the viewer
        shots = sys.argv[3].split(',')
        shot_view(shots[0], items=[('GAME PICTURE', 'TITLE'), ('1 OF 4', 'INFO')], can_delete=False).render(
            font, os.path.join(out, 'loader-shots-game.png'))
        shot_view(shots[1], items=[('SCREENSHOT 1', 'TITLE'), ('2 OF 4', 'INFO')]).render(
            font, os.path.join(out, 'loader-shots-view.png'))
        d = shot_view(shots[1])
        d.put(-1, 0, 'DELETE STRIKEZONEXMAS1.FPI?', YELLOW)
        d.put(-1, 30, ' NO ', BLACK, WHITE)
        d.put(-1, 36, 'YES', LGREY)
        d.render(font, os.path.join(out, 'loader-shots-delete.png'))
        for name, parts in (('saved', [('STRIKEZONEXMAS1.FPI', YELLOW)]),
                            ('full', [('NOT SAVED: CARD FULL', 10)]),
                            ('locked', [('CARD WRITE-PROTECTED', 10)])):
            shot_view(shots[1], parts).render(font, os.path.join(out, f'loader-ingame-{name}.png'))
    needs(False, True, True).render(font, os.path.join(out, 'loader-needs-turbo.png'))
    needs(True, False, True).render(font, os.path.join(out, 'loader-needs-reu.png'))
    searching('/SD/NTSC & PAL/BOMBERLAND', 117).render(font, os.path.join(out, 'loader-searching.png'))
    print('written', out)
