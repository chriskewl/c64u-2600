# How Qb was built (reference)

Qb (by Retroactive) was the first game brought up on the C64U 2600 Loader.
These notes record exactly how the working builds were made and tested, so the
same steps can be repeated for the next game. The state described here is
**test build 40** (commit `c985e55`), December 2026.

The Qb ROMs are private test copies and are **not** in this repository.

## The ROMs

| Version | Region | Size | MD5 | SHA-1 |
|---|---|---|---|---|
| Qb 2.14 | NTSC | 4K | `6e5d5ba193d2540aec2e847aafb2a5fb` | `fc182ae815e1ebe1beca2bc9c958ff6f4f7c2a2a` |
| Qb 2.15 | PAL  | 4K | `9281eccd7f6ef4b3ebdcfd2204c9763a` | `87466657b6573ae2a1395a75d6c8c1b8a8e63f4b` |

Check a copy with `md5sum` before building. A different revision needs its own
coverage run (step 2).

## 1. Per-game folder

Each version has a folder under `games/`:

| File | games/qb (NTSC) | games/qbpal (PAL) |
|---|---|---|
| `options` | `--topline 32 --region ntsc --hz 60` | `--topline 67 --region pal --hz 50` |
| `title` | `QB` | `QB` |
| `extra.txt` | extra code entry points | same, PAL addresses |
| `rts.txt` | RTS / jump-table targets | same, PAL addresses |

- `--topline`: the first 2600 frame line shown. That's the first line of
  the game's picture after VSYNC/VBLANK, read off the reference model.
- `--region`: picks the 2600 palette (NTSC or PAL) that gets mapped to
  the C64's 16 colors.
- `--hz`: the game's own frame rate, used for pacing (frames skipped to
  keep game speed right).
- `title`: the name shown on the loading screen. The region in brackets
  is added from `--region`.

## 2. Coverage (finding all the code)

A static trace can't see code reached through jump tables. That code is
found by playing the game on the 2600 reference model:

```
test/coverage.sh "Qb (2.14).a26" games/qb          # 8 random-play runs, 8000 frames
test/coverage.sh "Qb (2.15) (PAL).a26" games/qbpal # 312 lines a frame (from --hz 50)
```

- The script writes `rts.txt` from every RTS target seen in play.
- `tools/jtexpand.py` adds the rest of each jump table those targets came
  from.
- Invalid opcodes the trace runs into become traps: the border turns red
  instead of the game running garbage.

Missing targets were the cause of every "random freeze after a while" in
development. If a game freezes, press RESTORE: the dump shows the 2600
address it was trying to reach. Add that address and rebuild.

## 3. Build

```
./build.sh "Qb (2.14).a26"        qb    games/qb
./build.sh "Qb (2.15) (PAL).a26"  qbpal games/qbpal
```

The build writes `out/NAME.prg` and `out/NAME.cfg`. The `.cfg` (from
`tools/c64u.cfg`) sets two things while the game runs; neither is saved to
flash:

- `Turbo Control=C64U Turbo Registers` (Ultimate 64: `U64 Turbo Registers`; the .cfg has both)
- `Bus Operation Mode=Quiet`

The test zips (`qb-c64u-testNN.zip`) hold one folder each for PAL and NTSC,
with the `.prg`, the `.cfg` and a README.

## 4. Checks before hardware

```
test/check.sh "Qb (2.14).a26" qb games/qb   # pixels vs the 2600 reference, normal + frame-skip
python3 test/c64run.py build/qb 20000000    # run the .prg in the C64U simulator
```

`check.sh` compares every rendered line with the reference model. It does
this both with every picture drawn and with pictures skipped (the
catch-up path).

## 5. Results on real C64U hardware

| | PAL Qb 2.15 | NTSC Qb 2.14 |
|---|---|---|
| Game speed | full 50 frames/s | about 47.5 of 60 frames/s |
| Picture | straight and stable | straight and stable |
| Sound | yes (TIA → SID voices 1–2) | yes (pitch scaled for NTSC clock) |
| Long play | no freezes after the coverage fixes | same |

Chris played the PAL build for a long session with sound and colors judged
good. The build 39 status messages were also confirmed on hardware.

Policy that came out of this: **the loader plays PAL versions**. NTSC is
used only when no PAL release of a game exists.

## Controls

| Key | Does |
|---|---|
| Joystick port 2 | the 2600 joystick (default) |
| F5 | switch joystick / keyboard |
| F1 / F3 | Reset / Select (console switches) |
| 1 / 2 | raster mode / timer mode (timer is the default) |
| + / − | move the picture sideways |
| F7 | diagnostics screen; F7 again goes back to the game |
| RESTORE | crash dump (where the CPU was) |
| ← or RUN/STOP | quit |

Changing a setting shows a yellow message under the picture for about two
seconds. The messages are JOYSTICK / KEYBOARD, TIMER MODE / RASTER MODE,
POSITION nnn, RESET and SELECT.

## Settings that were tuned on hardware

- **Picture position:** timer mode 101 on PAL and 85 on NTSC; raster mode
  123. The +/− keys change it live.
- **Two dots per 2600 pixel:** any stretching gave uneven pixel widths.
- **Calibration:** at start-up the real drawing code is timed against the
  raster, starting from line 20. It must run with the display off, which
  is why the screen goes black for about a second before the game.
- **Timer mode:** the CIA1 timer A latch is set to cycles-per-line − 1. The
  interrupt catches the line at tick 58, and a line that comes in late is
  drawn immediately. Without that, a race left the timer stopped and the
  screen black.

## What went wrong along the way (so it isn't repeated)

- **Jagged / combed lines:** the line-catch phase drifted. Fixed with a
  self-tuning fine delay that scans the six settings once and locks.
- **Wrong speed on some boots:** single-shot calibration was unreliable.
  Fixed with `calib2`, which times 128 draws, plus a check for the raster
  wrapping at line 276.
- **Freezes after minutes of play:** missing jump-table targets. Fixed by
  the coverage step above.
- **PAL bottom lines missing:** PAL pictures run past frame line 255.
  Fixed with a 16-bit visibility check.
- **NTSC raster mode:** the frame has only 263 lines. Nothing drawn,
  status text included, may go past raster line 262, or raster mode hangs.

## Not done yet

- The shared loader: one core (renderer, sound, input, timing, measured
  once) plus small per-game code files picked from a menu.
- The desktop converter.
- Checking the PAL palette against Stella.
- Dithering for 2600 colors the C64 doesn't have.
- Bank-switched games (Strike Zone Xmas PAL60, 32K F4).
