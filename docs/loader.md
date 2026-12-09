# The loader: design (draft for discussion)

Goal: one disk image with a menu program and one file per game. The shared
engine (renderer, runtime, sound, interpreter, status messages, timing) lives
in the loader. Each game file holds only that game's converted code, its data
and its metadata. Examples: `games/qb/game.txt`, `games/sz/game.txt`.

## Disk

A .d81 (800K; a .d64 is too small for more than a game or two):

| File | What it is |
|---|---|
| `LOADER` | the menu and the engine (the one you load and run) |
| `LOADER.CFG` | the loader's settings |
| `GAMES.IDX` | the game list for the menu: file name, title, author, year, region, players, genre. Written by the converter, so the menu doesn't open every game file to build its list |
| `FAVORITES` | favorite games, written by the menu |
| `GAMESET` | per-game saved settings (Configure Game) |
| `QB.C26`, `STRIKEZONE.C26`, ... | one file per game (USR files on the disk) |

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

1. **Header:** file type and format version, then where each part starts.
2. **Metadata:** the `game.txt` fields, plus INSTRUCTIONS as C64 screen
   codes, already wrapped to 38 columns and split into pages.
3. **Screenshots:** pictures captured by the converter. It runs the game in
   its 2600 model to the frame numbers listed in SCREENSHOT. They're packed in
   the engine's own picture format, so the loader shows them full screen with
   the game renderer, in the game's real colors.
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
| REGION | PAL, PAL60, NTSC | list tag; the engine's pacing |
| CONTROLS | JOYSTICK or KEYBOARD | default for Configure Game |
| DIFFICULTY | B B | default left/right difficulty switches |
| TV | COLOR or BW | default TV switch |
| LICENSE | free, with permission, ... | dialog, About |
| SCREENSHOT | frame numbers | the converter captures these |
| INSTRUCTIONS | text to the end of the file | paged instructions |

## Menu (SIDAmp's key layout)

| Key | Does |
|---|---|
| cursor up/down | move through the game list |
| F1 / RETURN | select: opens the game dialog |
| F2 | read the disk again |
| F3 | random game |
| F4 | favorites list / all games |
| F5 | help |
| F6 | about |
| F7 | loader settings |
| F8 | quit |
| * | add or remove a favorite |
| ← | back (never quits from the list) |

**Game dialog:** title, author, year, region, players, genre, then RUN GAME,
CONFIGURE GAME, INSTRUCTIONS, SCREENSHOTS. ← goes back.

**Configure Game:**
- controls (joystick port 2 / keyboard);
- left and right difficulty (A/B);
- TV (color/BW);
- picture position.

Ends with SAVE or BACK. Saved settings go to `GAMESET`.

**In a game:**
- ← pauses and asks EXIT TO MENU? Y/N.
- RUN/STOP + RESTORE exits at once.
- F1, F3, F5 and the status messages work as now.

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

- Whether screenshots come only from the converter's captures, or whether
  you'd also want to supply your own.
- Whether the loader runs from the .d81 only, or also from a folder on the
  C64U's SD card or USB stick (the Software IEC drive).
- How the list looks: one line per game, or two (title + author/year), like
  SIDAmp's playlist.
