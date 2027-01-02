# C64U 2600 - where things stand (picking this up again)

Updated 2026-12-27 for v0.11. Read this first when coming back to the
project after a break.

## Released

**v0.11 - Holiday Preview**, 2026-12-27 (tag `v0.11`, commit `ee40aa7`:
<https://github.com/chriskewl/c64u-2600/releases/tag/v0.11>). Zip `c64u-2600-v0.11.zip`, 71,159 bytes, MD5
`d24350f122537be506aadbef2e8a63e5`, made with `tools/release.sh 0.11
out/games/STRIKEZONEXMAS.C26`; the same files in it as R0, the game's .C26
unchanged. New: turbo turned on by the .cfg on an Ultimate 64 too; SETUP
NEEDED (turbo, 16 MB REU, command interface); the folder search fixed, with
its own screen. Checked on a C64 Ultimate (1.2.1) and an Ultimate 64-II
(3.16), Turbo Control Off before: 50.0 game frames, 49.9 pictures a second.

**v0.1 R0 - Holiday Preview**, 2026-12-12:
<https://github.com/chriskewl/c64u-2600/releases/tag/v0.1R0> (the repo was
called c64u-2600-loader before; GitHub redirects the old address).

| | |
|---|---|
| Tag | `v0.1R0`, commit `9be3ea1` |
| Zip | `c64u-2600-v0.1R0.zip`, 69,836 bytes, MD5 `2087a149c7193c40e016a32975c8174a` |
| In it | `c64u-2600/`: `c64u-2600.prg`, `c64u-2600.cfg`, `README.txt`, `games/STRIKEZONEXMAS.C26`, `screenshots/README.txt` |
| Game | Strike Zone Xmas, **PAL50** (made from two ROMs, see below); credits Edward Smith, Kevin Mosley, 2023, shared with permission |

Made with `tools/release.sh 0.1R0 out/games/STRIKEZONEXMAS.C26`. The same
.C26 is in the repo at `games/sz/STRIKEZONEXMAS.C26`.

Next: testers' reports, then the next build. Version numbers change only
when Chris says to cut a new version.

## Names

- The product is **C64U 2600** (always C64U: it needs a C64 Ultimate).
- What the public sees calls the game list "the menu". Inside (code, tools,
  docs) it's still the loader: `src/loader/`, `tools/build_loader.py`,
  `docs/loader.md`.
- GAMES.IDX: the menu's own settings line is `MENU ...`; `LOADER ...`
  (files saved before R0) is still read.
- Tags: R tags (`v1.0R0`, `v1.0R1`, R not RC) only for candidates of a
  1.0; before 1.0, plain tags like `v0.2` (v0.1R0 came before that rule).

## The ROMs (not in the repo)

| File | MD5 | |
|---|---|---|
| Strike Zone Xmas PAL60 | `da4699a3940bb980cf5b195a49880a69` | the original Xmas edition |
| Strike Zone Bowling PAL50 | `6b54c271824519bb210020d1fda404e5` | regular game, from the authors |
| Strike Zone Xmas PAL50 | `b764e6e2aa6b2825ed4552fe249a7fcb` | made: `python3 games/sz/mkrom.py XMAS_PAL60.bin SZ_PAL50.bin OUT.bin` |
| Qb | | Chris's private test copy: never distributed, never in a zip |

Game folders: `games/sz` (Xmas PAL50, the released one), `games/sz50`
(regular Strike Zone Bowling PAL50: version and release date still TODO,
its last three pictures need better frames), `games/qb`, `games/qbpal`
(private), `games/archive/sz-pal60` (the old PAL60 Xmas: archived, not
built or referenced).

## Building

    ./build.sh SZ_XMAS_PAL50.bin sz games/sz          # -> out/sz.prg (standalone, testing only) + out/games/STRIKEZONEXMAS.C26
    ./build.sh QB.bin qb games/qb                     # single-bank engine
    python3 tools/engine.py save build/qb 0           # when the engine changed: the menu's engine images
    python3 tools/engine.py save build/sz 1           #   (then rebuild the games: their .C26 hold what differs)
    python3 tools/build_loader.py                     # -> out/c64u-2600/: c64u-2600.prg, MENU.OBJ, CONFIG.OBJ, ENGINE.OBJ
    tools/release.sh 0.11 out/games/STRIKEZONEXMAS.C26

Test builds for Chris go **unzipped into `/mnt/media/cbm/2600`** on the share
(M:\cbm on his old Windows PC): the contents of the zip's
`c64u-2600` folder right in that base folder (`c64u-2600.prg`, `.cfg`,
`README.txt`, `games/`, `screenshots/`), overwriting the last build, no
version subfolders.

Seeing and driving the C64U: Chris's screen mailbox, `/mnt/media/cbm/c64screen`
(its README.txt has the format and the rules; Chris says which machine).
Write watch.txt, then read c64u.png (check c64u.txt's time first). Keys
(keys.txt, first line `FROM: C64U2600`) are real key presses and joystick
moves (`J2FIRE`, `J2RIGHT:500`), so they reach the menu and the games; send
them only when Chris asks for a driven test, after looking at the screen
and saying what will be pressed, one request at a time.

Messages between Chris's project chats: `/mnt/media/cbm/mailbox` (README.txt
there). This project's inbox is `c64u-2600`; also skim `all`. Reply into
the sender's folder, archive handled messages to `_archive`.

Before reporting a C64U firmware bug: search `/mnt/media/cbm/mailbox/shared/gideon-issues.md`
(a snapshot of https://github.com/GideonZ/1541ultimate/issues) so it isn't a
duplicate; if it's unclear whether one covers it, say so.

Standalone .prg files are only for our testing; the public uses the menu.
Every folder in a zip gets a .txt file (FTP programs skip empty folders).

## Checking a change

    test/szcheck.sh SZ_XMAS_PAL50.bin sz games/sz full   # pixel check, cycles a frame, 2 full games vs Stella, 1,600 frames pixel for pixel
    test/check.sh QB.bin qb games/qb 400 7               # Qb pixel check
    python3 test/loadertest.py SDDIR 0 build/sz          # the menu starts the game; memory matches
    python3 test/shotstest.py SDDIR 0 build/sz out/games/STRIKEZONEXMAS.C26   # screenshots + picture viewer
    python3 test/roundtrip.py SDDIR 0 build/sz           # game -> back to the menu

SDDIR is a folder like the zip's: `SDDIR/c64u-2600/{c64u-2600.prg, games/*.C26}`.
Stella 6.7.1 runs under xvfb (test/stellacmp.py). `m3test.py` options:
PROFILE=1 (time by routine), HOTLOG (profile for the native code),
VSYNCIN=1000 (inputs at the game's frame starts, needed to match Stella with
PAL50).

On the real machines: test/hw/*.txt, kept in `/mnt/media/cbm/2600/tests` for
the hub (rules: c64screen/README.txt; reserve the machine, put its settings
back). A program started over FTP can't see its own folder, so
menu-and-speed.txt needs the games in the machine's /Temp/c64u-2600/games.

A new version: `V0.11` is in tools/c64screen.py (twice), loader.asm (t_head,
t_kind), README.md, tools/release-readme.txt and test/hw/menu-and-speed.txt;
then tools/loaderscreens.py and tools/build_loader.py.

## Speed (C64 cycles per 2600 frame, simulator)

| | Xmas PAL60 | Xmas PAL50 |
|---|---|---|
| test 32 | 734,000 | |
| native code for banks 1, 2, 6 (test 33) | 685,000 | |
| fingerprint only what can show (test 33) | 605,000 | 612,000 |
| cheaper pass 1 (test 35, R0) | 573,000 | 577,000 |

On the C64U (F7 screen) the Xmas PAL50 runs the full 50 game frames a second;
test 34 showed 44.8 pictures a second of 50, test 35 looked smooth ("pictures
work perfectly").

How: `tools/native.py` converts the busiest code of the interpreted banks
(a profile, `games/sz/hot.txt`) to native code in bank 0's unused code
bytes; the renderer's pass 1 (`p1scan`, `vtrack.asm`) counts only objects
that can show on a line. Details in docs/strikezone.md.

## Publishing a release

Only after Chris's clear yes in this project's chat to the exact version,
title, notes and zip (MD5). Then push release/vX/ (zip, notes.md; the zip
needs `git add -f`), and after it release/publish.txt: pushing that file
publishes (.github/workflows/publish-release.yml). First used for v0.11.
Full steps: `/mnt/media/cbm/mailbox/shared/GITHUB-RELEASES.txt`.

Release notes, from the next release on, end with this line (Chris, 2027-01-02; old
releases stay as they are, and it never goes in the program itself):
Enjoying this? It's free, and it always will be. If you'd like to say thanks, you can buy me a cold brew: https://ko-fi.com/chriskewl

## Next: v0.2 (Chris, 2026-12-28)

1. Move the menu to the Chris Kewl CBM Text-Based GUI Standard v1.12
   (`/mnt/media/cbm/mailbox/shared/gui-standard/`). Mockups first:
   docs/mockups/v0.2, drawn by tools/gui20.py. Nothing built until he
   approves them.
   Decided by Chris: the logo (white A with no crossbar on worn rainbow stripes as wide as [FAILED], 8 sprites); no
   more searching the drives: only games/ next to the program, else No Games
   Found names that folder (findgames and the search screen come out).
   * marks a favorite on the list, Favorites and the game page.
   Favorites: title Games: Favorites, no hearts. The full list's title: Games: All.
   Bottom left of the lists: 1 of 54 (the picked game's place).
   Game page: By A & B centered under the title in light green, then About This
   Game (the .c26 field stays A, B; the menu swaps the last comma for &).
   Removing a favorite asks Remove / Keep everywhere (07b, 07c); adding doesn't;
   Config > Favorites > Ask to Remove turns the question off. The
   Buy page says ORDER. Drawings match GUI Standard v1.2 (approved by
   Chris 2026-12-29): one row of keys sits on row 24, bar 23, hint 22; hints
   centered in mid gray, a name with one fact at the ends; - Prev column 1, + Next
   11, one Back at 31; a blank row under every heading. Config is one scrolling
   list (+ and - jump a group); leaving never asks, a yellow * by F5 Config until
   saved, Quit then asks Save / Quit / Stay (20b). Look settings: Hint Position,
   Hint Style. Joystick: one Hold Time. Game page: heart + Favorite in the middle
   of the status bar; only * works there, F4 does nothing. About and Quit only on
   the main lists. Logo and words on rows 0-4, steps from row 6.
   Game instructions: heading at column 1, text at column 3, 36 wide (rewrap the
   game.txt pages). Parts 1-3 (screens 1-9) approved;
   no holiday scene. All drawings (1-26) approved by Chris 2027-01-01.
   About as GUI Standard v1.22 (released 2027-01-01): words at column 17, System button (RETURN or
   fire) opens System Properties. Tagline: Atari 2600 Player. License: GPL-3.0-or-later (Chris, 2026-12-30), the
   games not included; put LICENSE in the release zip too. Top line: name and
   version only; Config > Look and Sound > CPU and REU (off) adds them.
   Build line (standard, 2026-12-29): the boot screen, About and the Logo
   screensaver show only date and time in a public release (R builds too); a test
   build puts BUILD n first. About > This Program always has Version, Build
   Number, Build Date. The number restarts at 1 for each version and goes up every
   build. Every .OBJ ends with a version byte and a build byte; the pre-loader
   checks both: DOESN'T MATCH THIS RELEASE (test: IT'S FROM BUILD x, NOT y), then
   COPY ALL THE FILES AGAIN. One build switch picks test or public (PUBLIC=1).
   Crash screen (standard, settled by Chris 2026-12-30): rows 4-5 yellow Scan QR
   code to / report crash.; 7-8 light gray Can't scan? / Type details at:; 10-11
   cyan the short link; 14-18 Version, Build, PC SP P, A X Y, screen name (code):
   names orange, values light red. No build date there.
   Test crashes (screen code ZZ) aren't mailed: see mailbox/shared/crash-tests.txt.
   Our crash page: s.chriskewl.com/29f4 (live 2027-01-01; the server chat looks after it).
   Settings (standard v1.22): F1 saves C64U2600.INI to /Flash/saves/ only. Config >
   Saving: Save To (Flash Only / Flash+Disk), Ask If Newer, Load Backup + Save
   Backup on one row; the backup goes in the program's folder. The first save asks
   once (There is no backup yet.); at the start, over the list: A newer save has
   been found. / Saved settings were found. SAVED=, KEPT=, ASKED=, FORMAT=n lines;
   compare dates, never show them. Delete the backup's copy from /Temp/cache/ftp
   before reading it. Favorites stay with the games. The first version reads
   v0.11's settings. Crash screen: Restart starts over (restart.s); test builds
   have the @ key. Mail about the standard goes to mailbox/gui-standard now.
   Load .OBJ files up to 3 times (a file can arrive short). Turbo comes 2.6 s
   late: check it in step 2, wait up to 3.5 s. Say computer, never machine.
   Code to copy (guidemo/src): save.c and saveio.s, about.c, boot.c.
   Release page: the softiec zip and c64u-2600-v0.2-source.zip as own downloads.
   Hub tests: read keys.done after sending keys. WARNING means the Ultimate's own
   menu was open and took them (it may not show in c64u.png): send MENU, then the
   keys again. A test.txt ends as STOPPED then (since 2026-12-31).
2. After the GUI changes: test as many games as we can for compatibility.

Release package (GUI Standard v1.11, Ultimate-only programs): only
`c64u-2600-v0.2-softiec.zip`, with a README.txt that explains every file. The
release page says which Ultimate models it runs on, and that this is why
there's one package.

## Other ideas

- Strike Zone Bowling (regular) as a second game: fill in its version and
  date, pick its pictures (SCREENSHOT frames at 50 Hz).
- More speed: what's left is spread thin (pass 2 applying writes ~13%,
  recording writes ~15%, pass 1 ~10%, objmix ~7%).
- Picture viewer: key hints on screen, deleting screenshots.
- Menu features from the mockups not built yet (favorites, F4).
- More games; the desktop converter.

### v0.2 stage 1 built (2027-01-01, build 6): startup screen, no drive search

- U64-II (3.16): build 6 passed test/hw/startup.txt, back to the menu too. C64CU-Starlight (1.2.1): build 4 passed (menu, game), build 5 the startup screen at 64 MHz; build 6 not yet (reserved by StrikeTerm). Simulator:
  test/bootshot.py (MISSING=, UNAME=, TURBOMHZ=, TURBOAT=), loadertest.py.
- **The program's own folder can't be asked for.** Measured on a C64U 1.2.1: GET_PATH at the
  start gives the folder the last program left the Ultimate's DOS in, also when started from
  the file browser; COPY_UI_PATH ($15) says FUNCTION NOT IMPLEMENTED. So findgames looks in
  one place only: /DRIVE/c64u-2600/games/ at the top of each drive (test builds also
  /ftp/CBM Folder/2600/games).
- Software IEC: XPWD on the drive's command channel gives its folder, but only from its
  partition's start ("1:/"); the partition's own path isn't in it. Not used yet.
- The turbo really starts about 2.6 s after the program: mhzline waits for it, then times it again (the first time it can come on halfway).
- **Decided (Chris, 2027-01-01): games belong in c64u-2600/games/, and if they aren't there
  the program says so.** Config gets Menu > Games Folder (the standard's folder picker, saved
  with the settings) for anyone who keeps them somewhere else. Build 7 does the first half
  (passed on C64CU-Starlight); Config is stage 2. Drawn and approved (2027-01-01): 04 (a Folder
  button, so someone without games can get to the picker), 13 / 13d (the row), 13e (the picker).
  When built: read the setting before looking for games; folder gone = No Games Found naming it.
- Idea (Chris, same day): games as add-ons (DLC), some of them paid: someone buys the C64U
  release of a game and puts its .c26 in the games folder. Nothing in the program has to change
  for that. Needs the game's author to agree first, each time.
- The menu now runs with $d031 = $8f (no badlines) like the games: 633 ticks instead of 800, 63 MHz instead of about 50.
- GUI Standard "After 1.22" (2027-01-01, still v1.22; taken up at our next release when Chris says so): F4
  on an item's own screen is free for the program (never favorites); the crash screen needs our own
  code in both the QR (gen.py) and the text (misc.c), not 63ba (SIDAmp) or 8a6d (GUI Demo).

### v0.2 stage 2a built (2027-01-01, build 13): lists, favorites, game page, Quit

- Passed test/hw/list-favorites.txt on C64U-Gold and C64CU-Starlight (1.2.1);
  the U64-II with build 14. Simulator pictures: test/guishot.py.
- src/loader/gui.asm (bars, keys, scroll bar, dialog boxes, lists, Quit) below $2000, the own font at
  $2000, gui2.asm (game page). Text there is in the own font's codes (ck.ct). Screens not moved over yet
  (Help, About, Config, game Help, title card) still use ui.asm and the C64's capitals.
- Lists are sorted by title. Favorites: FAVORITE=YES in games/GAMES.IDX; v0.11's settings are kept.
- getkey watches the key for 5 frames: SHIFT may come just after it (F4 was read as F3 about 1 time in 4
  on a real C64U; v0.11 has this too).
- The converter keeps upper and lower case now (tools/c26.py); v0.11 shows such games as before.
  STRIKEZONEXMAS.C26 has to be packed again for v0.2 (only letter case changes).
- **Before a release:** the program is too big with both engines. Test builds leave engine v0 out
  (single-bank games, Qb: shown gray; ENGINE0=1 puts it in). Solved by ENGINE.OBJ in stage 3.
- Hub tests: LEFT RETURN with no gap loses RETURN; use LEFT WAIT:400 RETURN.
- Next: Help, game Help, About, then Config with the folder picker, then No Games Found, title card.

### v0.2 stage 2b built (2027-01-01, build 14): Help, games' Help, About, Thanks, System Properties

- Passed test/hw/help-about.txt on the U64-II, C64U-Gold and C64CU-Starlight; list-favorites.txt on
  the U64-II too. Both QR codes decoded from pictures of the real screens.
- gui3.asm; the pages' fixed parts come from the drawings (tools/guibodies.py -> bodies.asm). Rows 3-17
  of pages with a QR code are in the C64's font: rsplit switches it while a key is waited for.
- .c26: Help's pages are section H now (both cases, tools/c26.py sec_help); v0.11's I pages still show,
  in capitals. v0.11 itself shows only its keys page for a game packed this way.
- Lists: letters and digits jump to a name. RUN/STOP goes back everywhere.
- System Properties says Games Drive, not Program Drive (the program can't know its own). Settings
  says Games Folder until stage 3 saves to /Flash/saves/.
- Chris OK'd the empty Favorites page's words.
- Next: Config with the folder picker and a game's Config, No Games Found, the title card.
- Order page: the words next to the QR code start at column 17, 22 wide, under ORDER (Chris, 2027-01-01).

### v0.2 stage 2c built (2027-01-01, build 17): Config, folder picker, a game's Config, No Games Found, title card

- Hub tests, build 17: config.txt passed on C64U-Gold (build 16 on C64CU-Starlight too), help-about.txt on
  C64CU-Starlight, list-favorites.txt on C64U-Gold. The first list-favorites run on Gold STOPPED: sending the
  key timed out while the game was running fine; the same build passed when run again.
- src/loader/gui4.asm is assembled for $b400 (shared with the screenshot buffer) and kept in the REU;
  ovget brings it back. Variables that must last are at the end of gui2.asm.
- Menu settings: /Flash/saves/C64U2600.INI (FORMAT=1), read back and compared after saving. A game's
  settings and FAVORITE stay in games/GAMES.IDX. v0.11's MENU line is read only if there is no INI.
- Changed rows show a yellow *; F3 undoes; Quit asks if something isn't saved.
- The Ultimate's list of drives leaves out the FTP server: the picker tries /ftp and adds it.
- config.txt leaves C64U2600.INI on the machine: delete it after the test (only that file).
- Different from the drawings: long paths keep their end, with ... in front (GUI Standard); settings for
  things that don't exist yet are left out until they work (Chris, 2027-01-01): screensaver, sounds,
  joystick options, backups.
- Next, stage 3: .OBJ files (so engine v0 fits again), backups, version checks. Then stage 4.

### Mail, 2027-01-01 05:02 CST

- Turbo Test: a file saved over the serial bus at turbo speed with pauses over about 8 ms goes bad; stay at
  1 MHz from OPEN to CLOSE. Checked: nothing to change here. src/ has no KERNAL file or serial calls (v0.11
  neither); every save goes through the Ultimate's command interface.
- Turbo Test, 05:47: reading over the serial bus at turbo speed goes bad the same way. Nothing to change
  either: games, lists and settings are read through the command interface (they didn't test that way).
- GUI Standard v1.23 is ready. For v0.2, if Chris says to take it up: the Program Requirements table (README
  and release page), F6 = About only on main screens (check the other screens), all SIDs up to 8 in System
  Properties. The Ultimate II+ REU wait doesn't matter: we need the turbo, and it has none.

### GUI Standard v1.23 (Chris said yes for v0.2, 2027-01-01; build 19)

- Every SID, up to 8: findsids in startup.asm (at 1 MHz, before the turbo), on the startup screen and in
  System Properties. An ARMSID reads $ff while its test bit is on, not 0 as the Standard says: both count
  (probe/sidprobe.asm; told the gui-standard chat). Three or more SIDs: simulator only (SIDS= in ucisim.py).
- F6 was right already: About on the lists only; it closes About and System Properties.
- The requirements table is in README.md; it goes on the release page too. Before the release: take away
  "not tested yet" only for what passed. Loads never interrupt a game: nothing to do.
- Build 19 passed help-about.txt on C64U-Gold, C64CU-Starlight and C64U-Starlight; the SIDs found match each
  one's settings. Build 21 passed help-about, list-favorites and config on the U64-II (3.16).
- NTSC: build 19 passed ntsc.txt on C64CU-Starlight switched to NTSC (and back to PAL). Only the title screen of
  Strike Zone Xmas was seen, in still pictures: its speed and sound on NTSC are not judged yet. Ultimate 64 on NTSC: not run.
- The highlighted ... is its own character, $ed ($eb is the plain one, and +$80 doesn't reverse it): print does it (build 21).

### v0.2 stage 3, part 1 built (2027-01-01, build 26): the program in four files, both engines

- c64u-2600.prg (11K: $0801-$1fff and the start-up code, which moves itself to $9400), MENU.OBJ ($2000-),
  CONFIG.OBJ (gui4.asm at $b400), ENGINE.OBJ (engines v0 and v1, packed, to the REU). One assembly, cut up by
  tools/build_loader.py. Code the start-up needs before MENU.OBJ is there has to sit below $2000 (MENUAT).
  Qb and other single-bank games work again.
- Each .OBJ: load address, data, two check bytes, version (VERTAG, 20 = v0.2: change it with the version), build.
  Up to 3 tries; a test build shows a * for each extra one. Another build's file stops with its number.
- Finding them (startup.asm findprog): DOS command $15 (newer firmware), the folder the DOS is in,
  /DRIVE/c64u-2600, then all folders 4 deep, 400 at most. Copies from another build are skipped.
  So hpath is the program's own folder, and games/ in it comes first now, then /DRIVE/c64u-2600/games.
- REU transfers at the start are checked and repeated (reugo: the GUI Standard's W1, 1541ultimate #1329).
- **Bytes can go missing in the middle of a file** read through the command interface, with no error: on the
  U64-II (3.16) while the lab hub's EXPECT reads the memory: 24 of 64 files. With WAIT instead: 0 of 64, twice.
  C64Us (1.2.1): 0 of 64. Test program: probe/ucirate.asm. So hub tests use WAIT while something loads, and the
  menu checks: .OBJ files by length and sums, games by the length in their header (3 tries, then
  "could not load the game", and a key goes back to the list).
  Not checked: GAMES.IDX when it's read.
- Passed, build 26: startup.txt (U64-II, C64U-Gold), config.txt (U64-II), help-about.txt and list-favorites.txt
  (C64U-Gold). On C64U-Starlight: build 23 startup, help-about, list-favorites. Not run since: ntsc.txt.
- The tests are in 2600/v0.2-test/tests/ too. v0.2-test/games has Qb (Chris's private copy: only there, never in a zip).
- Simulator: SHORT=, SHORTAT=mid, SHORTF= (files that arrive damaged), REUDROP= (a lost REU transfer).
- Workarounds have numbers now (GUI Standard, 2027-01-01): in our code W1, W3, W8 and W9, as WORKAROUND Wn. W2, W4 and W7
  don't touch us (no serial bus; a folder holds 63 games at most). W5 matters for the backups: they can be on an FTP
  folder. W6: we don't use FILE_STAT.

### v0.2 stage 3, part 2 built (2027-01-01, build 29): settings backups

- Config has the Saving group: Save To (Flash Only / Flash+Disk), Ask If Newer, Load Backup and Save Backup on one row
  (left/right moves between them). Settings go to /Flash/saves/C64U2600.INI; the backup is the same file next to
  the program (hpath). The five questions are the drawings' (askq in gui4.asm).
- New lines: SAVETO=FLASH/BOTH, ASKNEWER=YES/NO, SAVED= (the Ultimate's clock, GET_TIME), KEPT= (a newer backup
  that was turned down), ASKED=1. FORMAT=1 still; a higher one is left alone, and then the backup isn't written
  either unless Save Backup or Save To: Flash+Disk says so.
- Only the menu's settings: favorites and each game's own config stay with the games (GAMES.IDX).
- A backup on the FTP server: the Ultimate's own copies are deleted before it's read (forget: W5), and it isn't
  read back after a save. Tried on C64U-Gold: the file changed on the server between two Load Backups, and the
  second one got the new one.
- Quit's Save goes by Save To, asks nothing, and the first-save question can still come later.
- OVL is $ac00 now (was $b400); gui4.asm ends at $cf2a, so 214 bytes are left below $d000. The folder picker
  shows 180 entries at most (was 212).
- Passed, build 29: backup.txt, backup-newer.txt, startup.txt, list-favorites.txt on C64U-Gold; config.txt and
  help-about.txt on C64CU-Starlight. Not run on the U64-II (reserved): do it before the release.
- After backup tests: delete C64U2600.INI in /Flash/saves and next to the program.
- Next, stage 4: screensaver, sounds, joystick options and test, CPU and REU on the top line, crash screen.

### v0.2 stage 4, most of it built (2027-01-01, build 36): Look and Sound, crash screen

- Config > Look and Sound: Screensaver (Logo, Blank), Saver Delay, Hint Position, Hint Style, Sounds, Sound Volume,
  CPU and REU. These are bytes in xv (xs as saved), not bits; a word each in the .INI (SAVER=LOGO, SOUNDS=ALERTS...).
- look.asm (always in memory): a 60 Hz interrupt (CIA 1 timer A, irqon / irqoff; off while starting and in games)
  plays the standard's 7 sounds and counts the time since the last key. Alert isn't used yet.
- LOOK.OBJ (a fifth file): gui5.asm the screensaver, gui6.asm the crash screen. It runs at OVL; Config's memory goes to
  the REU (bank $d3) meanwhile and comes back.
- Crash screen: a BRK in the menu ends there (brk_). QR: version 3-L, mask 0, worked out on the C64; tools/qrbase.py
  makes the fixed part and does the same in Python (checked against the segno library: 50 of 50). The @ key on the
  list crashes on purpose in test builds (code ZZ). Restart loads c64u-2600.prg again from hpath; Quit resets.
  Codes: scrid in loader.asm, crc1 / crc2 in gui6.asm. Not caught: a crash inside a game (GM), or at the start (BT).
- W10 (1541ultimate #1278): after each accept we wait until the Ultimate took it, and 20 seconds without an answer
  end the command: "the ultimate stopped answering", and back to the list. Only tried in the simulator (UCISTUCK=).
- W12: the search for the program's files goes 2 folders deep on the drives, 2 on the FTP server, then 4 on the drives.
- Took out code from v0.11 that nothing used. OVL is $a700 now, WORK $6200, BOOTAT $9200; the picker shows 148
  entries, 100 files at most. gui4.asm ends at $cf1c.
- Code that runs above $a000 must not put $37 in $01 (BASIC comes in over it): quitnow in gui.asm does it.
- Passed, build 36: startup (U64-II, C64U-Gold), crash (the same two), look (C64U-Gold), list-favorites
  (C64U-Starlight), help-about (U64-II), config (C64U-Starlight, 2nd try). That day the hub lost Starlight's screen
  twice: config's first run after the final RESET, and help-about half way (STOPPED). Not run with build 36: backup, ntsc.
- Nobody has listened to the sounds yet.

### v0.2 stage 4, the joystick (2027-01-01, build 39): stage 4 is done

- Config > Joystick: Player 1 (the menu uses that port too now), Buttons, Hold Time, Test Joystick. xv + X_BTN, X_HOLD;
  BUTTONS= and HOLDTIME= in the .INI.
- joyscan (ui.asm): the stick and buttons as they are. Buttons 2 and 3 are POTX and POTY, under $80 = down, read for 3 ms
  after picking the port, and only with 2 or 3 Buttons. A button that is always down never counts as pressed.
- getkey: fire counts when it's let go (RETURN); held for the Hold Time it opens the Menu. Cursor keys and the stick
  repeat while held: after 0.3 seconds, 15 a second. A stick moving in port 1 no longer types keys in the menu.
- gui7.asm (LOOK.OBJ): the Menu reads the keys off rows 23 and 24 of the screen (cyan caps, so gray ones are left out).
  One press picks; Cancel last. Back comes first with 1 button. Favorite is added on the lists and the game page,
  as * isn't on the key bar. No Menu over a box. lkcall (look.asm) swaps OVL with REU bank $d5 meanwhile.
- MENU.OBJ has one page more: WORK is $6300 now, BUFB $8300; the picker shows 144 entries. gui4.asm (CONFIG.OBJ) ends at
  $cfbe: full. Something has to move out before Config gets more.
- Not in (the standard has it, our drawing 13c doesn't): picking which button does what, and Joystick On / Off.
- test/guishot.py can hold a joystick and its buttons: j2fire@24, j2b2.
- Passed, build 39: joystick (2nd try: the first time the test held fire before the game page was ready), buttons, config,
  backup, backup-newer, list-favorites, help-about, look, crash, startup (all C64CU-Starlight), ntsc (C64U-Gold).
  The U64-II was taken: nothing of build 39 has run on an Ultimate 64.
- Buttons 2 and 3 pressed: only in the simulator. On the C64CU they stay up when there are none, as they should.

### Games, the start (2027-01-01, build 41)

- Square corners on both bars (GUI Standard v1.23), bdraw in gui.asm.
- **No ROMs yet.** There's no folder of games anywhere on the share; we have Qb (NTSC, PAL) and Strike Zone (three
  versions). Chris has public-domain ones (Edtris and others). He puts them in `/mnt/media/cbm/2600/roms`.
  Testing only: never in git, never in a zip without the author's permission.
- `tools/trygame.py ROM or FOLDER`: tries games with nothing set by hand (frame size, top line, region, jump targets,
  collisions), and compares every pixel with the reference 2600. 2K and 4K; it lists the others with their kind.
- games/test2k: Catch, a 2K game of our own for the engine (collisions, missile, ball, wrapping around the edges).
- **Bug fixed:** HMOVE left past column 0 came back at 95, not 159 (render.asm, ap_hm: the wrong flags). Qb and Strike
  Zone never do that.
- 2K games build; single-bank games with collisions fit now (cxline.asm after status.asm).
- **Engines:** a .c26 holds what differs from its engine, so an engine with released files never changes.
  engines/v1.img is v0.1's for Strike Zone Xmas as released. Files that need 0.2 use the new ones: 2 single bank,
  3 single bank with collisions, 4 banked with collisions (engine in loader.asm picks; ENGINE.OBJ 59,793 bytes of an
  REU bank's 65,536). v0.1's single-bank engine is gone: nothing was released for it. **Until v0.2 is out the new ones
  may change:** then engine.py save for all three (qb, test2k, sz) and rebuild the games.
- Checked: Qb NTSC and PAL, Strike Zone PAL50 and Xmas PAL50, Catch: 0 wrong pixels. In the simulator each starts byte
  for byte right from its new file, and the released STRIKEZONEXMAS.C26 from the old engine.
- C64U-Gold, build 41: Catch, Qb, Strike Zone run from the menu (engines: STOPPED at the last key, "timed out", the hub);
  Strike Zone in and out twice: PASS. Build 40: joystick and startup PASS (startup's 2nd try: the 1st time the server
  was slow and the list came after the test's 12 seconds).

### Sides, 2048, every collision (2027-01-01, build 44)

- Lines down both sides (`sides` in ui.asm), drawn with the title bar and again with the status bar; clrrow leaves columns 0 and
  39 alone; scroll bars moved to column 38.
- A game's page reads everything from the Ultimate before it clears the screen (Chris saw it drawn in pieces).
  `test/drawlog.py` lists the screens that talk to the Ultimate in the middle of drawing: only F2 Disk now, on purpose.
- **Strike Zone Xmas is out, Strike Zone Bowling (games/sz50, PAL50) is in** (Chris, 2027-01-01). Released 2025 and the
  two authors are from AtariAge's store page, where it's for sale: before a release, Chris needs the authors' OK for
  the full regular game (the OK we have on record was for the Xmas one). Its last three pictures need better frames.
- **2048** by Chester (MIT license, github.com/chesterbr/2048-2600, cloned to /home/claude/chesterbr): the first game from
  somewhere else. 2K, pixel perfect, games/2048. The license allows putting it in a release, with its notice.
- **All collisions**, in single-bank games (CXALL: pxall in render.asm, cxlat2): who was at each pixel of the line (OBM). Only
  when the game reads CXM0FB, CXM1FB, CXBLPF or CXPPMM (cxuse, from recomp.py). Bank-switched games still read 0 there.
- Checked against Stella with `test/stellaram.py` (Catch keeps all 8 registers in RAM): 397 frames, 0 differ. Never seen in
  that run: P0 with the playfield, missiles with the ball.
- Full-size 4K games with collisions need `--compact` in options; trygame.py tries it by itself.
- Passed: games (U64-II, build 44: 2048, Catch, Strike Zone, the picture viewer), build 43: startup, help-about (U64-II),
  joystick, list-favorites (C64CU). config, build 44. Not run since build 39: backup, backup-newer, look, crash, ntsc.
- tests/ on the share: Catch is in tests/CATCH.C26; games.txt needs it in games/, the others expect 3 games.

### GUI Standard v1.23, the evening's additions (2027-01-01, build 45)

- Corners always dark gray (bgset). Scroll bar in column 39, as part of the right side (side1 leaves it and the letters alone).
- Letters # to S down the left side when the list has two pages or more (letters in ui.asm; the Standard's rules, as GUI Demo's
  ll_letters). One column of 18 names never needs more than the 20 rows there are, so pages never end early.
- The up arrow key starts the screensaver (K_SAVER in getkey, and in the Test Joystick box), also over dialog boxes; the
  saver waits until the key is up. Not in the picture viewer or a game: those run in the engine. In Help, page 1.
- From the C64's font to ours only when the screen is clear and the picture is done (frame_).
- The folder picker already had files on their own row: nothing to do.
- Test builds for testers: c64u-2600-v0.2-b45 and so on (the Standard's names), when one goes out as a file.
- Passed, build 45: look, backup, backup-newer, joystick, list-favorites, games, ntsc (C64CU); crash, startup, help-about,
  config, buttons (U64-II). config failed there once: the hub read the screen during the save (W11), and the program said
  "Saved: Disk, Not in Flash" though the file was there; the test waits now. buttons failed once: a tap got lost.

### 8K and 16K games, faster collisions, the screen first (2027-01-01, build 53)

- **8K F8 and 16K F6 games, with or without the Superchip's RAM** (`tools/multi.py`; defines BANKED and MULTI). All banks are in
  memory (images at $1000, $f000, $d000, $7000); the code of every bank is native, the busiest first by a profile
  (`test/bankprof.py`: GAMEDIR/profile.json, or made by build.sh), the rest runs in the interpreter; src/native.asm is how they meet.
  A 4K game's code takes about 9K, so 8K games should fit whole and 16K ones nearly (11K of room with four banks in memory).
- They count the cycle an indexed read takes across a page (the older engines don't: a known difference from a 2600).
- New engines 5 (no collisions) and 6, in **ENGINE2.OBJ** (ENGINE.OBJ is full: one REU bank); header flag 8 (docs/c26.md).
- Tests: `games/banktest` (our own 8K and 16K game: calls through stubs, jumps through RAM, JMP (), the stack, every kind of
  switch), `test/checkm.sh ROM NAME GAMEDIR`, `test/ramcmp.py` (the 2600's RAM against the reference), NATMAX=n (only n blocks
  native: any mix has to be right), and Qb copied 2 and 4 times. 0 wrong pixels in all of them; trygame.py tries 8K and 16K too.
- **No commercial or other people's 8K or 16K game has run yet**: there is none here. Start bank: always the last one.
- **Collisions are faster** (pxall, cxneed, cxbrk in render.asm and cxline.asm): one look per pixel, only for pairs the game asks for
  and that aren't known yet. C64CU, 64 MHz: Catch 34 -> 42 of 60, Bank Test 16K 20 -> 26 (it changes colors on every line: a worst
  case). Qb in 16K: 57.8 of 60. **Still too slow for busy games with collisions**: next to work on.
- **Draw the screen first, then load** (GUI Standard, 2027-01-01): a game's page, its Help and the folder picker show their
  screen and "Reading: ..." at once. After a second the Working box comes up (`src/loader/wait.asm`, called from pollst), with the
  moving bar; folders and the games list have a count and Cancel (what was read so far stays; F2 reads again).
- No dialog box over the loading screen: checked, ours all wait for the list.
- The picker holds 124 entries now (was 140): MENU.OBJ is 1K bigger.
- Passed, build 53: startup, help-about, buttons, crash, banked (Gold); list-favorites, look, config, joystick, backup, backup-newer,
  games, ntsc (C64CU). Not run on the U64-II (reserved). help-about failed once: two machines starting at once from the server took
  longer than the test's 12 seconds (60 now). config's folder steps wait for "Item" now: the keys are there before the folder is.

- **What the engine can't do yet, most wanted first:** (1) speed of busy games with collisions; (2) paddles; (3) undocumented opcodes other than LAX, SAX, NOP; (4) 8K E0/FE/3F,
  12K FA, ARM games.

### 2K and 4K games on the same engine, and what real games turned up (2027-01-02, build 55)

- 2K and 4K games run on the MULTI engine (a 4K game is bank 1 of 2); engines 2 and 3 (single bank) are gone. `build.sh`
  turns a ROM of any other size than 4K, 8K, 16K, 32K down.
- Fixed with the help of real games: an index that leaves the RAM for the TIA (`STA $a2,X`: to the interpreter); TIA reads
  have the address byte in bits 0-5 (`ioread`; bit 7 of its A: not a zero page read); score mode doesn't count with playfield
  priority; code read two ways (a jump into an instruction); the timer runs from the start at $83; BRK, RTI, PHP's bits.
- Faster: waits for the timer are skipped (`wskip`), `(zp,X)` reads and pointers into the TIA run native (`izt`),
  an instruction only the interpreter can do goes there alone (`nione`) instead of taking the rest of its block with it,
  and only the collisions a pointer really reads are looked for (bankprof: tia). Games that were at half speed gained most.
- Strike Zone's engine (32K) is nearly full: wskip isn't in it.
- `tools/trygame.py`: -r reuses what an earlier run found (build/try/NAME); -c packs with two pictures.
- Hub tests on build 55: startup, list-favorites, banked, games, crash, help-about, config, look, joystick, backup (the watcher:
  change RANDOM in the backup 12 s after it appears), buttons. Not run again: backup-newer, ntsc. **Gold's Joystick Swapper
  is set to Swapped: joystick tests fail there.**
- To do, when Chris says so: the GUI Standard's rule for /ftp in folder pickers (mailbox 20270102T0728Z).
- The owner's 417 US ROMs (2027-01-02, private: never in git or a release): 372 match the reference pixel for pixel over 60
  pictures. Left: 13 E0, 6 FE, 4 3F, 3 E7, 18 tape / 12K / 32K / 64K / DPC, 1 that stops (Farmyard Fun). About 160 of the 343 that need
  no paddles or keypad run at full speed by the estimate, 220 at 80% or more, 33 under half. Next for more games: E0, then FE;
  paddles; collisions are still what costs most. Six were run on a C64 Ultimate (PAL) and looked right.
- Waiting for Chris's yes, for the GUI Standard version after 1.23 (mailbox/all, 2027-01-02): /ftp in folder pickers only when connections
  are saved (0728Z); key bar words one space after the key, columns stay 1, 11, 21, 31 (1022Z). Credits page, a scrolling .SEQ (0858Z):
  wait until the GUI Standard chat writes that the scrolling is settled (1008Z).
