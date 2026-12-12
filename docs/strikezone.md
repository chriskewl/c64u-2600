# How Strike Zone Xmas was built (reference)

The released Strike Zone Xmas is **PAL50** (`games/sz`): the Xmas PAL60
ROM with the regular Strike Zone PAL50 ROM's timing, made with the authors'
permission by `games/sz/mkrom.py`. On a PAL C64U it runs at the full 50
game frames a second (test 34/35). The PAL60 version was the first
bank-switched game on the loader (59.9 of 60 frames during play at test
build 4, commit `a2d5543`, before the late slowdown fixes); it's archived in
`games/archive/sz-pal60`. The regular Strike Zone Bowling PAL50 is
`games/sz50`.

The ROMs are not in this repository.

## The ROMs

| Version | Size | MD5 | SHA-1 |
|---|---|---|---|
| Strike Zone Xmas PAL60 (archived) | 32K, F4 | `da4699a3940bb980cf5b195a49880a69` | `0234d346560885d1722a652a3b294488539340d1` |
| Strike Zone Bowling PAL50 | 32K, F4 | `6b54c271824519bb210020d1fda404e5` | `5ca6537e7234e73c976ad68dd8a4c57437544a57` |
| Strike Zone Xmas PAL50 (made from the two) | 32K, F4 | `b764e6e2aa6b2825ed4552fe249a7fcb` | `22b74d5fba7137f49cae94ca4d0098a0a6a1db7f` |

PAL60 means PAL colors with 60 Hz timing: 262 lines a frame, picture on lines
44-234. PAL50: 312 lines, picture on lines 69-260.

Making the Xmas PAL50:

    python3 games/sz/mkrom.py Strike_Zone_Xmas_PAL60.bin StrikeZone_PAL50.bin Strike_Zone_Xmas_PAL50.bin

The two ROMs' main banks (0 and 2) have the same code, differing only in
constants: from the PAL50 come the frame timers (vertical blank and
overscan) and the counts in frames (e.g. 120 frames is 100); the colors stay
Xmas. The Xmas-only screen animations and sound effects count frames too
(timers $95 and $ce): their thresholds are scaled by 5/6 as the regular
PAL50 does its own. Checked: 312 lines every frame, full 1- and 2-player
games run to the end and our engine matches Stella on them.

## The game's structure

F4 bank switching: 8 banks of 4K, selected by reading $1FF4-$1FFB. Every
bank has small stubs at $1F80-$1FEF: bank 0 calls bank N with
`JSR $1Fx0`; the stub does `LDX $1FF4+N`, then in bank N `JSR` to the
routine, then `LDX $1FF4` back to bank 0 and `RTS`.

| Bank | What it does | How it runs on the C64U |
|---|---|---|
| 0 | main game, gameplay screen, 92% of the time | converted code, always in memory |
| 1, 2, 6 | small routines called every frame | 2600 CPU interpreter |
| 3, 4, 5, 7 | whole screens (title, between-frame screens) | converted code, copied from the REU when its screen comes up |

Collisions it reads: CXM0P, CXM1P, CXP0FB, CXP1FB (pin hits and gutter balls).

## Memory layout (C64)

| Area | Holds |
|---|---|
| $0380-$03FF | stub area shared by banks 1, 2, 6 |
| $0640-$067F | sound queue |
| $1000-$1FFF | bank 0 image (its data, read by the converted code) |
| $3000-$7FE2 | runtime, renderer, status text, interpreter, bank 0 code, bank 2 image |
| $8000-$C0FF | picture: 80 columns, 208 bytes apart |
| $C100-$CFFF | OVL: the converted screen bank in use (largest: bank 3, 3,707 bytes) |
| $D000-$DF7F | banks 1 and 6 images, under the I/O area (interpreter reads with $01 = $34) |
| $F000-$FFF9 | window: the screen bank's 2600 data |
| REU | screen banks: data, stubs and converted code (24,938 bytes) |

At start-up the .prg's temporary area ($8000-$CFFF, before the picture and
OVL are in use) holds the renderer tables, the start-up code and the packed
banks (`tools/lz.py`). They're unpacked into the REU and to $D000 before the
game starts.

## Build

    ./build.sh Strike_Zone_Xmas_PAL50.bin sz games/sz

`games/sz` holds:
- `options` (`--topline 44 --region pal --hz 60`);
- `title`;
- `banks` (`--resident 1,2,6 --window 3,4,5,7`);
- `collisions` (turns collision detection on).

For a 32K ROM, build.sh does the following:

1. `tools/banks.py` splits the banks and packs the resident and window data.
2. `tools/recomp.py --banked --rombase 1000 --compact` converts bank 0.
3. ACME assembles the main program.
4. `tools/ovlbuild.py` converts each screen bank (`recomp.py --overlay`) at
   OVL against the main program's labels. It then calls banks.py again with
   that code.
5. ACME assembles a second time with the final tables, and checks that no
   label moved.

The .cfg adds `RAM Expansion Unit=Enabled` to the usual turbo and bus
settings.

## Checks

    test/check3.sh Strike_Zone_Xmas_PAL50.bin sz games/sz 700 7

This runs the whole game (bank 0 + interpreter + converted screen banks + REU)
and compares every picture with the 2600 reference model, collisions
included. The color-clash fallback shades are switched off for the
comparison. Three play sessions, the longest 1,500 frames, matched on every
pixel.

## Results on the PAL C64U, test by test

| Build | Change | Title speed | Play speed | Notes |
|---|---|---|---|---|
| 1 | bank 0 converted, all other banks interpreted | slow | slow | pins not detected |
| 2 | TIA collisions | 26.9 / 60, 6.7 pictures | 35.5 / 60, 9.6 pictures | pins work; music slow |
| 3 | screen banks converted, loaded from the REU | 59.8 / 60, 39.8 pictures | | music tempo right, some skips |
| 4 | sound queue at the game's frame rate | | **59.9 / 60, 48.7 pictures** | music clean |

## What we learned

- **The REU copies at 1 byte per microsecond, turbo or not.** The
  `probe/reuspeed.asm` result was 16K in $400A ticks. So banks can only be
  swapped when a screen changes, never every frame.
- **Interpreting a whole screen is too slow.** About 100 C64 instructions per
  2600 instruction. Fine for the small per-frame helpers, not for a screen.
- **Music needs its own clock.** A 60 Hz game on a 50 Hz C64 runs two game
  frames back to back now and then. Writing sound straight to the SID cut
  notes short. The queue plays one frame's sound settings per 1/60 second,
  at the frame start and the end of the picture.
- **Collisions are needed by real games.** P0/P1 against the playfield,
  ball and missiles are detected per drawn pixel and kept per line, so lines
  that aren't redrawn still count.
- **Gameplay has to match a 2600 move for move, not just look right.**
  `test/stellacmp.py` runs Stella and our engine with the same joystick
  inputs and compares the 2600's RAM every frame; `test/bowlbot.py` plays
  whole games (1 or 2 players, both joysticks) to feed it. Three things made
  our Strike Zone play differently (December 2026, after test 21):
  a double- or quad-width player starts a pixel later; a GRP0/GRP1 write
  shows 4 pixels after it lands, not 1 (Stella's timing); and, the big one,
  **collisions in skipped pictures**. A PAL C64 shows 50 pictures a second
  of a 60 Hz game, so at least 10 a second are skipped, and a skipped
  picture used each line's collisions from the last drawn one. The ball hit
  where it had been up to 3 frames before, so pins fell differently, balls
  and frames went differently, and in 2-player games turns came out of
  step. Now a skipped picture records its writes too, and `cxline`
  (src/cxline.asm, in the resident helpers) works out the collisions of
  every visible line that changed since it was drawn, with only the players
  drawn. Full 2-player games (9,500 frames) now match Stella on every frame
  with every picture drawn, every other one, and 3 of 4 skipped.
- **Memory is the hard limit.** These are what made room: picture columns
  208 bytes apart, packed start-up data, start-up code in the temporary area,
  shared I/O-access stubs, and the stub area moved to $0380.

## Not done yet

- Banks 1, 2 and 6 still run in the interpreter. There's no room to convert
  them.
- Collisions not detected: P0-P1, M0-M1, and missile or ball against the
  playfield.
- The shared loader on a disk image, with games as separate files.
