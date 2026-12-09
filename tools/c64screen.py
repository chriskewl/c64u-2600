"""C64U 2600 Loader - renders mockups of C64 text screens to PNG.
by Chris Kewl

Uses the SIDAmp C64 Mono font (github.com/chriskewl/sidamp-android,
app/src/main/res/font/c64_mono.ttf), whose private-use glyphs U+E000 +
screen code are the C64's own uppercase character set. Each character is
an 8x8 cell, the screen 40x25 cells (320x200) in a border, scaled up.

usage: c64screen.py FONT.ttf OUTDIR    (writes the loader mockups)
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

# C64 palette (Pepto)
PAL = [(0, 0, 0), (255, 255, 255), (104, 55, 43), (112, 164, 178), (111, 61, 134), (88, 141, 67),
       (53, 40, 121), (184, 199, 111), (111, 79, 37), (67, 57, 0), (154, 103, 89), (68, 68, 68),
       (108, 108, 108), (154, 210, 132), (108, 94, 181), (149, 149, 149)]
BLACK, WHITE, YELLOW, DGREY, MGREY, LGREY = 0, 1, 7, 11, 12, 15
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
    if 32 <= o <= 63:
        return o
    return 32


class Screen:
    def __init__(self, border=BLACK, bg=BLACK):
        self.cells = [[(32, LGREY, None) for _ in range(40)] for _ in range(25)]
        self.border, self.bg = border, bg

    def put(self, row, col, text, fg=LGREY, bg=None):
        for i, ch in enumerate(text):
            if 0 <= col + i < 40:
                self.cells[row][col + i] = (screen_code(ch), fg, bg)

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
        for r in range(25):
            for c in range(40):
                code, fg, bg = self.cells[r][c]
                x, y = BORDER + c * 8, BORDER + r * 8
                if bg is not None:
                    d.rectangle([x, y, x + 7, y + 7], fill=PAL[bg])
                if code != 32:
                    d.text((x, y + 7), chr(0xE000 + code), font=font, fill=PAL[fg], anchor='ls')
        im.resize((w * SCALE, h * SCALE), Image.NEAREST).save(path)


def keys(s, row, items):
    """F-key line: key names medium grey, words light grey"""
    col = 0
    for k, word in items:
        s.put(row, col, k, MGREY)
        s.put(row, col + len(k) + 1, word, LGREY)
        col += len(k) + len(word) + 2


def header(s):
    s.put(0, 1, 'C64U 2600 LOADER', YELLOW)
    s.put(0, 26, 'BY CHRIS KEWL', DGREY)


def game_list():
    s = Screen()
    header(s)
    s.bar(2, 'GAME LIST')
    s.put(3, 0, ' QB                         2001  PAL   ', BLACK, YELLOW)
    s.put(4, 0, '   ANDREW DAVIE', MGREY)
    s.put(5, 1, 'STRIKE ZONE XMAS', WHITE)
    s.put(5, 28, '----  PAL60', LGREY)
    s.put(6, 3, 'EDWARD SMITH, KEVIN MOSLEY', MGREY)
    s.center(21, '2 GAMES', DGREY)
    s.bar(22)
    keys(s, 23, [('F1', 'SELECT'), ('F2', 'DISK'), ('F3', 'RANDOM'), ('F4', 'FAVS')])
    keys(s, 24, [('F5', 'HELP'), ('F6', 'ABOUT'), ('F7', 'CONFIG'), ('F8', 'QUIT')])
    return s


def game_dialog():
    s = Screen()
    header(s)
    s.bar(2, 'QB')
    rows = [('AUTHOR', 'ANDREW DAVIE', WHITE), ('PUBLISHER', 'XYPE', LGREY), ('RELEASED', '2001', LGREY),
            ('VERSION', '2.15', LGREY), ('GENRE', 'PUZZLE', LGREY), ('PLAYERS', '1', LGREY),
            ('REGION', 'PAL', LGREY), ('CONTROLS', 'JOYSTICK', LGREY)]
    for i, (k, v, c) in enumerate(rows):
        s.put(4 + i, 2, k, MGREY)
        s.put(4 + i, 13, v, c)
    s.bar(13)
    s.put(14, 0, '   RUN GAME' + ' ' * 29, BLACK, YELLOW)
    for i, t in enumerate(('CONFIGURE GAME', 'INSTRUCTIONS', 'SCREENSHOTS')):
        s.put(15 + i, 3, t, LGREY)
    s.bar(18)
    s.put(21, 2, 'IN A GAME: ← ASKS EXIT TO MENU', DGREY)
    s.put(22, 2, 'RUN/STOP+RESTORE EXITS AT ONCE', DGREY)
    keys(s, 24, [('←', 'BACK'), ('RETURN', 'CHOOSE'), ('*', 'FAVORITE')])
    return s


if __name__ == '__main__':
    font = ImageFont.truetype(sys.argv[1], 8)
    out = sys.argv[2]
    os.makedirs(out, exist_ok=True)
    game_list().render(font, os.path.join(out, 'loader-list.png'))
    game_dialog().render(font, os.path.join(out, 'loader-dialog.png'))
    print('written', out)
