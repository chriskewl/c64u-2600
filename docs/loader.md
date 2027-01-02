# The loader: design (draft for discussion)

Goal: one loader program and one file per game, in a folder on the C64U. The shared
engine (renderer, runtime, sound, interpreter, status messages, timing) lives
in the loader. Each game file holds only that game's converted code, its data
and its metadata. Examples: `games/qb/game.txt`, `games/sz/game.txt`.

## Where it runs

C64U only: the games need its turbo (Ultimate-II+ cartridges and other
Ultimates don't have it). Main setup: a folder on the SD card or USB stick:

    c64u-2600/          (the folder in the zip; it can go anywhere on the card)
        c64u-2600.prg   the loader (the one you run)
        c64u-2600.cfg   C64U firmware settings: turbo, REU (16 MB), command interface
        c64u-2600.ini   the loader's own CONFIG (KEY=VALUE text, like SIDAMP.CFG)
        games/          the .c26 files and GAMES.IDX
        screenshots/    the player's F7 screenshots (.fpi)

Files are read and written through the C64U's command interface ("Ultimate
DOS", $DF1C-$DF1F, by Gideon's Logic): a game is opened and loaded straight
into the REU in one command (DOS_CMD_LOAD_REU), then unpacked from there;
screenshots are built in the REU and written with DOS_CMD_SAVE_REU. No
serial bus, no slowdown. No .d81 version: loading through the emulated
drive's serial bus would be far slower and need separate code.

| File | What it is |
|---|---|
| `c64u-2600.prg` | the start: checks the computer, finds and loads the rest (the one you run) |
| `MENU.OBJ`, `CONFIG.OBJ`, `LOOK.OBJ`, `ENGINE.OBJ`, `ENGINE2.OBJ` | the menu, Config, the screensaver and crash screen, the engines (v0.2; they belong next to it) |
| `c64u-2600.cfg` | C64U settings applied when it starts |
| `games/GAMES.IDX` | written by the loader: one entry per game (file name, size and date; title, author, year, region, players, genre; the favorite heart; its saved config). Read at start-up so the list doesn't open every game; new or changed .c26 files are read and added, missing ones dropped (also on F2 DISK). Deleted, it's rebuilt from the games, losing only hearts and configs |
| `games/QB.C26`, ... | one file per game |

`.c26` (Commodore 2600) is the game file type.

## Game file (.c26)

Not runnable on its own:
- **USR, not PRG.** It's a USR file on the disk image, so the C64U doesn't
  offer to run it. In a folder, the `.c26` ending does the same.
- **No load address or BASIC line.** The file starts with the marker `C26`
  and a format version.
- **Needs the loader.** The game's code calls the engine inside the loader at
  fixed addresses; the engine isn't in the file.
- **Packed and scrambled,** so the ROM isn't readable with a hex viewer.

This stops casual running and copying. It isn't strong protection: the
loader must unscramble a game to play it.

Made by the converter from a ROM and its `games/NAME` folder:

1. **Header:** the C26 marker, the format version, the loader version it
   needs (see Versions), then where each part starts.
2. **Metadata:** the `game.txt` fields, plus INSTRUCTIONS as C64 screen
   codes, already wrapped to 38 columns and split into pages.
3. **Game pictures:** stored at the 2600's size (160 x 192 colors, packed,
   far smaller than a 48 KB .fpi), captured by the converter at the frames
   listed in SCREENSHOT. The player's F7 screenshots are full .fpi files in
   screenshots/, never in the .c26.
4. **The game:** converted code assembled against the engine's fixed
   addresses, the ROM image, packed bank data for the REU, and settings
   (top line, frame rate, palette).

## Metadata fields

| Field | Example | Used for |
|---|---|---|
| TITLE | Qb | list, dialog |
| VERSION | 2.15 | dialog |
| AUTHOR | Andrew Davie | list (second line), dialog |
| PUBLISHER | XYPE | dialog |
| RELEASED | 2001 | list, dialog |
| GENRE | Puzzle | dialog |
| PLAYERS | 1, 1-2 | dialog |
| REGION | PAL, PAL50, PAL60, NTSC | list tag; the engine's pacing |
| CONTROLS | JOYSTICK or KEYBOARD | default for Configure Game |
| DIFFICULTY | B B | default left/right difficulty switches |
| TV | COLOR or BW | default TV switch |
| LICENSE | free, with permission, ... | dialog, About |
| SCREENSHOT | frame numbers | the converter captures these (played by the game folder's shots.json when it has one: runs of frames, SWCHA, SWCHB, INPT4, INPT5, as test/bowlbot.py makes) |
| PICTUREFILE | .fpi files in the game folder | screenshots taken on the C64U (F7) as game pictures too, after the SCREENSHOT frames |
| PICTURES | (the converter adds it) | how many game pictures: F5 SHOTS |
| BUY | the store page's link (a short one makes a smaller QR code; all capitals smaller still, if the site takes it) | a game still for sale: HOW TO page 1 is BUY NOW with a QR code to it |
| BUYFOR | what it plays on | BUY page, under BUY NOW |
| BUYNAME | what it's sold as | BUY page (default: TITLE) |
| BUYLINK | the link as shown, a space starting a line | BUY page, centered under the QR code (default: BUY) |
| BUYWHAT | what comes with it | BUY page |
| INSTRUCTIONS | text to the end of the file | paged instructions |

## Menu (SIDAmp's key layout)

| Key | Does |
|---|---|
| cursor up/down, joystick | move through the game list |
| + / − | next / previous page |
| F1 / RETURN / fire | select: opens the game dialog |
| F2 | read the disk again (after swapping the SD card or USB stick, or copying games on) |
| F3 | random game |
| F4 | favorites list / all games |
| F5 | help |
| F6 | about |
| F7 | loader settings |
| F8 | quit |
| * | add or remove a favorite |
| ← | back (never quits from the list) |

**Game list:** one line per game (title, year, region), 12 games a page,
with a scroll bar in the right-hand column (track: the checkerboard
character, screen code $66; a solid block marks the page; no bar, just black, when all
games fit on one page). Below the
list, a rounded box shows the chosen game's details (QB BY ANDREW DAVIE; year
and publisher; region, players and genre), with a blank line between it and
the status bar. The status bar says which games are shown (1-12 OF 40 GAMES).
Colors follow SIDAmp wherever it has a rule (from sidamp-cbm's own mockup
tools): top line is just the name, centered (C64U white, 2600 yellow, version light grey); list
entries light grey, the cursor a reversed white bar; F keys as reversed cyan
blocks with light grey words. Title and status bars are SIDAmp's (sidamp-cbm build_screen.py, bar2): a
dark grey line that lights up next to its labels, labels in reverse video in
their role's color (title white, info light blue, alert yellow, warning light
red). GAME LIST is the title bar on row 1; the game count is the status bar
on row 22.
F keys: F1 F3 F5 F7 on the top row, F2 F4 F6 F8 below; F7 and F8 right-
justified to the screen's edge, the other columns evenly spaced.

**Game dialog:** title, author, year, region, players, genre, then RUN GAME,
CONFIGURE GAME, INSTRUCTIONS, SCREENSHOTS. ← goes back.

**Configure Game:**
- controls (joystick port 2 / keyboard);
- left and right difficulty (A/B);
- TV (color/BW);
- picture position.

Ends with SAVE or BACK. Saved settings go to the game's entry in `GAMES.IDX`.

**In a game:**
- ← pauses and asks EXIT TO MENU? Y/N.
- RUN/STOP + RESTORE exits at once.
- F7 saves a screenshot (below); C= + F7 shows the diagnostics screen.
- F1, F3, F5 and the status messages work as now.

## Screenshots (.fpi)

F7 saves the picture on screen exactly as the C64U shows it, every pixel in
any of the 16 colors. The format is .fpi ("FPIC"), the full-screen picture
format of Run Stop Restored's C64U remake of the Commodore 64 Christmas Album
(youtube.com/@RunStopRestored), used here with credit:

- **Header:** 16 bytes: `FPIC`, version 1, flags 0, width 384, height 256
  (16-bit, low byte first), then `01 C0` and zeros, as in its pictures.
- **Pixels:** 384 x 256, the whole frame including the border, 4 bits per
  pixel (C64 color 0-15), two pixels per byte, first pixel in the high
  nibble; 49,152 bytes.
- **The game picture:** 320 x 192 C64 pixels (each 2600 pixel is two wide),
  placed where it appears on the screen, with the border color around it.

Saving (v0.1): F7 copies the picture on screen to the REU (a slot of 80
columns x 192 at $200000 + n x $8000, up to 16 a game; REU LDRFLAG + 6
counts them) and the status line says SCREENSHOT n; the game goes on at
once. The game has no room for file code, so the loader writes the files
when the game is left (← or F8): SAVING SCREENSHOTS in its status bar, one
.fpi each, the picture at row 32 and column 32 of the frame, black around
it. A shot taken while the C64U is switched off before going back is lost.
The engine's part (ovl.asm) is an overlay: kept in the REU from start-up,
brought in over the renderer's buffers ($0400-$07ff) only while it works.

File names: the game's file name, then the screenshot's number (no
padding: 1, 2, ... 10, 11), then .FPI, with at most 16 characters before
the .FPI (the length C64 file lists show):

- The name is cut to fit and the number always stays at the end:
  QB.C26 -> QB1.FPI; STRIKEZONEXMAS.C26 -> STRIKEZONEXMAS1.FPI;
  SUPERLONGGAMENAME.C26 -> SUPERLONGGAMENA1.FPI (15 + 1). A longer number
  takes another character off the name when it needs it.
- The loader reads the number as everything after the game's (cut) name,
  so a game whose name ends in a digit still works, and it sorts by the
  number itself (2 before 10), whatever order a file browser shows.
- The number is one more than the highest already in screenshots/ for that game
  (read with OPEN_DIR/READ_DIR once, when the game starts), so a picture is
  never written over, even after deleting some.
The same pictures, packed, are the menu's screenshots.

## Memory plan

- The engine stays at fixed addresses. Each game's code is assembled against
  them, the same way the screen banks of bank-switched games already are.
- The menu doesn't need to stay in memory while a game runs. It waits in the
  REU (the C64U has one; bank-switched games need it anyway) and comes back
  when you exit.
- Loading a game: read its file, unpack the parts to their places (REU data
  to the REU), measure the timing (once per loader start, not per game),
  then run.

## Mockups

`tools/c64screen.py` renders C64 text screens to PNG with the SIDAmp C64 Mono
font from chriskewl/sidamp-android (pass the font's path):

    python3 tools/c64screen.py ../sidamp-android/app/src/main/res/font/c64_mono.ttf docs/mockups

![Game list](mockups/loader-list.png)
![Game dialog](mockups/loader-dialog.png)

## Open questions

- Custom palettes: firmware 1.2.1 gives each picture its own 16 colors
  (per the Christmas Album remake). If games can set it too, each game could
  get its own 16 colors close to the real 2600 ones.

## Setup check

The top line shows no CPU speed or REU size. At start-up the loader checks
the machine instead (needchk, src/loader/startup.asm). All three are required:

- Turbo: $D031 doesn't read $FF.
- REU, 16 MB: a byte in bank $f8 survives writes to the banks a smaller REU
  would wrap around to.
- Command interface: $DF1D reads $C9.

If anything is missing it shows SETUP NEEDED (docs/mockups/loader-needs-*.png)
with OK or MISSING for each and how to turn on the first one missing. Any key
resets; the menu never appears. (v0.1 R0 only checked the command interface:
without turbo a game stayed black.)

When games/ isn't where the loader starts it searches the drives for
c64u-2600/games: the top of every drive first, then 3 folders deep, with
LOOKING FOR GAMES (loader-searching.png) showing the folder and a count.
RUN/STOP or ← ends the search.

## Ultimate 64 too

The loader is for Gideon's Ultimate 64 family as well as the C64 Ultimate:
Ultimate 64, Ultimate 64 Elite, Elite-II and C64U all have the turbo
registers ($D031), the REU and the command interface. (The Ultimate-II+
cartridge has no turbo, so it stays out.) What differs:

- Top speed: 48 MHz on the Ultimate 64 / Elite, 64 MHz on the Elite-II and
  C64U. The engine asks for the fastest speed and measures it (calib), so it
  paces itself either way; heavy games like Strike Zone may show fewer
  pictures a second on a 48 MHz board. Needs a hardware test.
- The .cfg: on the C64U the setting is "Turbo Control=C64U Turbo Registers";
  on the Ultimate 64 the same option is called "U64 Turbo Registers". The
  .cfg has both lines: a machine skips the value it doesn't know. Tested
  2026-12-27 on an Ultimate 64-II (3.16) and a C64 Ultimate (1.2.1), starting
  with Turbo Control Off; v0.1 R0 has only the C64U line, so it gets no turbo
  on an Ultimate 64 unless it's already on (the game stays black then).
- Hardware check: the command interface's identify answer, plus $D031 not
  reading $FF, instead of looking for a C64U specifically.

## Game page

Choosing a game (RETURN or F1 in the list) opens its page
(docs/mockups/loader-game-*.png):

- Title bar: the game's title. Under it, BY AUTHOR in white.
- Metadata: PUBLISHER, RELEASED, VERSION, GENRE, PLAYERS, CONTROLS, REGION,
  LICENSE; labels medium grey, values light grey, ---- when not known.
- CONFIG box: this game's settings at a glance (they're changed with F7).
- Status bar: how many pictures the viewer has, game pictures and the
  player's screenshots together (3 PICTURES), or NO PICTURES.
- F1 PLAY (or RETURN), F3 HOW TO (the game's instructions; its first page
  lists the in-game keys: F1 RESET, F3 SELECT, F5 KEYBOARD, F7 SCREENSHOT,
  F8/← MENU; not C= F7 or the tuning keys), F5 SHOTS (view the screenshots full screen), F7 CONFIG (this game's own
  settings, saved per game); * FAVORITE (under F1, where F2 would be),
  ← BACK (F8 too). F2 is
  unused. HELP and QUIT are on the main list only.

## Game config (F7 on the game page)

Per-game settings, saved per game (docs/mockups/loader-game-config.png),
SIDAmp config style: cursor up/down picks, left/right changes.

- TV: COLOR / B&W (the 2600 switch)
- LEFT DIFFICULTY, RIGHT DIFFICULTY: A / B
- LEFT JOYSTICK: PORT 2 / PORT 1 (the 2600's left controller, player 1)
- RIGHT JOYSTICK: PORT 1 / PORT 2 (the 2600's right controller; only shown
  for games with PLAYERS over 1 that use it). Setting one moves the other.
- Paddles: later, only for games that use them.
- SPEED: FULL / ORIGINAL

F1 SAVE, F3 DEFAULTS (the game's own defaults from its metadata), F8 or ←
BACK. (v0.1: TV, the difficulties and the two joysticks; SPEED later.)

GAMES.IDX (v0.1) is plain text, a line for each game with a saved config,
so lines can be copied between copies of the loader:

    STRIKEZONEXMAS.C26 TV=COLOR LEFT=B RIGHT=B PORTS=2+1

PORTS=1+2: player 1 on port 1, player 2 on port 2. Lines for games that
aren't in the folder are kept when the loader writes the file again.
The loader passes the config to the game with the "C26" tag in the REU
(two more bytes: SWCHB and the port swap). Unsaved changes show NOT SAVED YET in the status bar (SIDAmp's WARN).

## Two players

Done in the engine (port 1 = right controller; the config's port swap is
still to come). Before, the engine read only the 2600's left controller: C64 port 2 (or the
keyboard) -> SWCHA bits 4-7 and INPT4. Two-player games need the right
controller too: the other C64 port ($DC01 with $DC00 = $FF) -> SWCHA bits
0-3 and INPT5, following the RIGHT JOYSTICK setting. Port 1 shares lines
with the keyboard, so the F-key scan must not run while it's read.
Games where players take turns on one joystick work as they are.

## Screenshots viewer (F5 on the game page)

v0.1: the engine shows the pictures, the way it shows a game: the loader
builds the game as to play, puts the pictures in the REU (slots of 80
columns x 192 from $100000, up to 32: the game's own GAME PICTUREs, then
its screenshots from screenshots/) and starts it with the count (REU
LDRFLAG + 5) so the overlay (ovl.asm) shows them instead of running the
game. Its one line of text, under the picture: GAME PICTURE n OF m /
SCREENSHOT n OF m. Joystick right, fire or F3: next; left or F1: back a
picture; ← or F8: back to the game page. Deleting and the full design
below wait for a later version.

The plan:

A still picture can be shown pixel by pixel on the C64U: Run Stop Restored's
Christmas demo does it (its .fpi pictures have single-pixel detail, and its
code is unrolled color-register writes, one per pixel, which 64 MHz has time
for). The viewer does the same, so its text is normal size, in the borders,
each a blank row clear of the picture and never over it: a SIDAmp bar above
the picture (name and count) and the keys under it (CRSR PREV / NEXT, DEL
DELETE, ← BACK; DEL greyed out on game pictures) (docs/mockups/loader-shots-*.png).
(A running game is different: the engine works the picture out live, at the
2600's 160 pixels, so its own text stays double-wide.)

- GAME PICTURE: the game's own pictures, packed in its .c26 (what the game
  looks like; can't be deleted). SCREENSHOT n: the player's own F7 shots
  from screenshots/ (STRIKEZONEXMAS1.FPI is SCREENSHOT 1), oldest first, after
  the game pictures; the count runs over both (2 OF 4).
- Cursor left/right: previous / next. F8 or ←: back to the game page.
- DEL on a player's shot: the top bar reads DELETE STRIKEZONEXMAS1.FPI?
  NO YES; left/right picks, RETURN does it. Game pictures can't be deleted.
- No pictures at all: F5 SHOTS is greyed out on the game page.
- Ultimate 64 at 48 MHz: one write per pixel may not fit (6 cycles); there
  the viewer can fall back to the engine's 2600-resolution drawing.

## HOW TO (F3 on the game page)

Laid out like SIDAmp's help pages (docs/mockups/loader-howto-*.png): title
bar HOW TO: GAME, text in light grey with white headings (# lines in
game.txt), PAGE n/m in the bar, + NEXT PAGE, - PREV PAGE, ← BACK (F8 works too).

- A game that is still for sale (BUY in game.txt) gets a BUY NOW page
  first (docs/mockups/loader-howto-sz-buy.png): a QR code to the store page
  on the left (white quarter blocks, two modules a character; 15 x 15 for a
  short link), BUY NOW in big letters (BUY green, NOW red and right
  justified), what it plays on, what it's sold as and what comes with it on
  the right, then SCAN THE CODE OR VISIT: and the store link centered under
  it all. Any product that's still for sale gets one, so players can
  buy the real thing.
- Then the loader's own page: the in-game keys (F keys reversed cyan, other
  keys yellow, as SIDAmp).
- Then the game's INSTRUCTIONS from game.txt, written in our own words from
  the game's manual; ---- starts a page; at most 16 lines of 38 columns.
- No INSTRUCTIONS: F3 HOW TO still shows the keys page.

## Keyboard for two players

F5 in a game switches both controllers between the joysticks and the
keyboard (the keyboard can't be read while a joystick is moving: they share
wires). Keyboard keys:

- Player 1: W A S D move, SPACE fires (as now).
- Player 2: O K L ; move (O up, K left, L down, ; right), RIGHT SHIFT fires.

The C64 keyboard has no diodes, so three keys held in a rectangle of the
key matrix make a fourth look pressed (ghosting). These keys were picked by
checking every one-or-two-direction-plus-fire combination of both players
against the matrix: none makes a phantom player key, F key, ← or RUN/STOP.
(I J K L was the obvious choice but ghosts with W A S D, e.g. W + K + RETURN
makes S and F3.) Engine work: read the player 2 keys in kbdjoy.

In a game, F8 or ← goes back to the menu (both listed on the keys page).

## Tuning keys (hidden)

The engine's tuning keys move behind the Commodore key so they can't be hit
by accident: C= + 1 / C= + 2 (display mode), C= + + / C= + - (timing
offset), next to C= + F7 (diagnostics). Neither they nor C= + F7 are on the HOW TO keys page;
the diagnostics screen and the README list them. None of them can be made by
keyboard ghosting from the two players' keys (checked with tools/kbghost.py).
Engine work: require C= (row 7, bit 5) for these.

## Loader config (F7 on the main list)

v0.1 has the settings that already do something, on a game config's page
(F1 SAVE, F3 DEFAULTS, ← BACK): TITLE CARD (ON / OFF), RANDOM GAME (SHOW
IT / PLAY IT: what F3 on the list does), then what a game starts with
until it has its own config: TV, LEFT and RIGHT DIFFICULTY, PLAYER 1 (PORT
2 / PORT 1). A setting the game's own header gives (TV, DIFFICULTY in its
game.txt) stays the game's. Saved as GAMES.IDX's MENU line (files from
before v0.1 R0 call it LOADER; it's still read):

    MENU TITLECARD=SHOW RANDOM=PAGE TV=COLOR LEFT=B RIGHT=B PORTS=2+1

(TITLECARD=SKIP, RANDOM=START for the others.) The full design:

Same look as a game's config (docs/mockups/loader-config.png), in groups:

- LIST: START ON (ALL GAMES / FAVORITES / LAST PLAYED), SORT BY (TITLE /
  YEAR / AUTHOR / GENRE), SHOW (ALL REGIONS / PAL / NTSC).
- NEW GAMES START WITH: PLAYER 1 (PORT 2 / PORT 1), SPEED (FULL /
  ORIGINAL). A game's own config starts from these until it's saved.
- PLAYING: TITLE CARD (ON / OFF): the game's name for a second before it
  starts. RANDOM GAME (SHOW PAGE / PLAY NOW): what F3 RANDOM does.

F1 SAVE (to c64u-2600.ini next to the loader, with DOS_CMD_SAVE_REU),
F3 DEFAULTS, F8 or ← BACK; NOT SAVED YET in the status bar until saved.

## Title card (TITLE CARD ON)

Shown while a game loads (docs/mockups/loader-card-*.png): the title in big
letters, then BY AUTHOR (white), REGION / PLAYERS / SPEED and the joystick
ports (setting medium grey, value light grey), LOADING in yellow at the
bottom.

Big letters: each letter of the C64's own font drawn twice the size, its
8x8 pixels as 4x4 cells of quarter-block characters, so they need no new
character set and match the rest of the screens. Up to 10 letters a line,
wrapped at spaces; the four cell rows shade white, white, light grey,
medium grey.

(The mockup renderer now reads glyphs from the font's outlines instead of
rasterizing at 8 pt, which put some block characters a row off.)

## Favorites

* is the favorite toggle everywhere: on a game's page (shown there as
* FAVORITE) and on
the game list, where it marks or unmarks the game under the cursor without
opening it. Pressing it again takes the heart off. A favorite shows a heart (PETSCII $53, light red) in the title bar
on its page and in column 0 of the game list, reversed with the cursor bar.
F4 FAVS on the list opens the favorites list (docs/mockups/
loader-favorites.png): the same screen, titled FAVORITES, only the hearted
games (no hearts there: they're all favorites), counted 1-4 OF 4
FAVORITES; F4 there reads ALL and goes back. CONFIG's
START ON can open on it.

Making a game a favorite also saves its config (the game's current
settings, even if never saved with F1), so a favorite always starts the way
it was set up when it was hearted. Hearts and configs are kept in each
game's GAMES.IDX entry; taking the heart off keeps any config saved with F1.

Details box: when title + BY + author won't fit on one line, the author
moves to line 2 and year, region, players and genre share line 3.

No favorites yet: F4 FAVS is greyed out (dark grey, does nothing), and
START ON FAVORITES opens the full list instead. Taking the last heart off
while in FAVORITES goes back to the full list.

## Keys at a glance (for the manual and the F5 HELP page)

Game list:
- Cursor up/down (or joystick): move; RETURN or F1: open the game's page
- * : favorite on/off for the game under the cursor (heart shows)
- F3 RANDOM, F4 FAVS (ALL in the favorites list), F5 HELP, F6 ABOUT,
  F7 CONFIG, F2 DISK, F8 QUIT

Game page:
- F1 or RETURN: play; F3 HOW TO; F5 SHOTS; F7 CONFIG
- *: favorite on/off (saves the game's config with it); F4 does the same,
  as a backup, but isn't shown
- ← (or F8): back to the list

In a game:
- F1 GAME RESET, F3 GAME SELECT, F5 joysticks / keyboard, F7 screenshot,
  F8 or ←: back to the menu
- Keyboard players: W A S D + SPACE, and O K L ; + RIGHT SHIFT
- Hidden (README only): C= + F7 diagnostics; C= + 1 / 2 / + / - tuning

## HELP (F5 on the game list)

Same layout as HOW TO (docs/mockups/loader-help-*.png), titled HELP:
page 1 the game list's keys (with * for favorites), page 2 the game page's,
page 3 the in-game keys page that every HOW TO starts with.

## One help object (as sidamp-cbm)

All help text lives in one HELP.OBJ, built by a tools/build_help.py like
sidamp-cbm's: each page is a title, then items (row, column, color, length,
screen codes), ending with 255, plus an index of page addresses. At start-up
it goes into the REU; a screen that needs help (F5 HELP, page 1 of every
HOW TO, the setup check) copies just its page in and draws it, so no help
text takes room in C64 memory while a game or the list runs.

Pages: 0 game list keys, 1 game page keys, 2 in-game keys (also every HOW
TO's page 1), 3 setup check text. A game's own INSTRUCTIONS stay in its .c26.
Keys are right-justified against the words, as in sidamp-cbm's help.

## F3 RANDOM

Picks a game at random (from the list being shown: all games, or only the
favorites) and, as CONFIG's RANDOM GAME says:
- SHOW PAGE (default): opens that game's page, ready for F1 PLAY; F3 again
  there is still HOW TO, ← goes back to the list with the cursor on it.
- PLAY NOW: goes straight to its title card and starts it.

## F8 QUIT (game list only)

sidamp-cbm's pop-up (its build_xplus.py QUIT TO BASIC box): a 32-wide box,
with one black character of space all round it so it stands out,
over the list, title reversed in the top line, YOU SURE YOU WISH TO QUIT?,
then NO and YES; left/right moves the reversed cursor (it starts on NO),
RETURN picks, ← is NO (docs/mockups/loader-quit.png). With unsaved loader
config it asks SAVE THE CONFIG FIRST? with CANCEL / NO / YES
(loader-quit-save.png). Quitting: turbo back to what it was, sound off,
the C64 resets to BASIC. Other yes/no questions (DELETE a screenshot) can
use the same box.

## ABOUT (F6)

Two pages, like sidamp-cbm's About and Greetz (+ / - to turn, ← back):

1. docs/mockups/loader-about.png: a QR code to chriskewl.com on the left
   (built as sidamp-cbm's build_help.py does: segno, two modules a quarter-
   block character; checked that it scans), C64U 2600 in big letters on the
   right (C64U white, 2600 yellow), V0.1 BY CHRIS KEWL, what it is, INFO AND
   UPDATES: CHRISKEWL.COM.
2. docs/mockups/loader-thanks.png: THANKS, a name in its own color and what
   they did under it: the games' authors, Gideon Zweijtzer, Run Stop
   Restored, SIDAmp, AtariAge (the Atari 2600 community); ...AND YOU, FOR
   PLAYING! The loader is for any 2600 game: people's own private
   ones, released ones and, one day, licensed ones. A game's own PUBLISHER
   field says what it is.

## Screenshot messages in a game (F7)

The engine's own double-wide text under the picture, 20 characters, for
about two seconds (docs/mockups/loader-ingame-*.png): the file name in
yellow when saved (STRIKEZONEXMAS1.FPI); NOT SAVED: CARD FULL or CARD
WRITE-PROTECTED (or the Ultimate's own reason, cut to 20) in light red.
The game pauses only for the save itself.

Back is always shown as ← BACK (the back arrow left of the 1, as SIDAmp);
F8 still works as back on those screens but isn't printed there.

The game page has no F6 ABOUT: ABOUT, HELP and QUIT are on the main list only.

## Versions

Each .c26 says which loader version it needs: the loader version it was
converted for (e.g. 2.0). A loader runs every game that needs its own
version or older. A game that needs a newer one shows on its page as
REQUIRES C64U 2600 V8.0 OR ABOVE (ALERT, docs/mockups/loader-game-newer.png),
with F1 PLAY and F7 CONFIG greyed out; HOW TO, the pictures and favorites
still work.

How old games keep working on new loaders: the games reach the engine only
through a table of entry points at a fixed address (like the KERNAL's $FFD2).
A new loader version may change anything behind the table, and only adds
entries at its end, never moving or removing one.

## Decided for the first release

- Converter: stays the scripts in this repo for now; more games of different
  kinds get converted first to widen compatibility.
- No .d81 version.
- Folders next to c64u-2600.prg: games/ and screenshots/.
- One .cfg for the C64U and the Ultimate 64 (same firmware), with both
  names of the turbo setting (see "Ultimate 64 too").
- First release packages Strike Zone Xmas only, as v0.1 (the holiday
  preview).
- The game list rows show the title only for v0.1 (the year and region are
  in the details box under the list). For the full release, revisit what
  goes at the right end of each row.
- Releases ship the loader only. The standalone game .prg files (build.sh's
  out/NAME.prg) are for testing and are never in a public zip.

Settings files: the program's name with .ini (c64u-2600.prg -> c64u-2600.ini)
holds the loader's CONFIG as KEY=VALUE text
(readable on a PC, like SIDAmp's SIDAMP.CFG). It doesn't end in .cfg: the
C64U treats .cfg files as firmware settings (one named like the .prg is
applied when it starts, and its file browser offers any .cfg as settings),
so the only .cfg in the folder is c64u-2600.cfg, the C64U's own. Same name,
two endings: c64u-2600.cfg for the machine, c64u-2600.ini for the program.

## First run (v0.1)

src/loader/loader.asm, built by tools/build_loader.py with the engine
images that tools/engine.py saves from the reference builds (Qb: single
bank; Strike Zone Xmas: bank-switched with collisions). It finds
c64u-2600/games (where it starts, then /VOLUME/c64u-2600/games, then one
folder deeper), lists the .c26 files by title, and starts the chosen one
(see docs/c26.md, section G). No menus yet: just the list. Checked in the
simulator with an Ultimate DOS emulation (test/ucisim.py, test/loadertest.py):
memory at the start jump equals the game's own program, byte for byte.
