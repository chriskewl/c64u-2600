# C64U 2600

Runs Atari 2600 games on the **Commodore 64 Ultimate (C64U)**: each 2600 ROM
is translated ahead of time into native 6502 code for the C64, and a runtime
recreates the 2600's graphics by racing the C64's raster beam with the C64U's
turbo CPU.

by Chris Kewl - <https://chriskewl.com>

> Status: v0.11 Holiday Preview. Its menu runs .c26 games from the SD card,
> with game pages, pictures, screenshots and config. Strike Zone Xmas (32K,
> bank-switched, PAL50) runs at the full 50 game frames a second on a PAL
> C64U; Qb (4K) at full speed too. How they were built:
> [docs/qb.md](docs/qb.md), [docs/strikezone.md](docs/strikezone.md). The
> desktop converter is still to come. Where things stand and how to pick
> the work up again: [docs/status.md](docs/status.md).

## What it needs

v0.2 (in the works) needs a turbo CPU, a 16 MB REU and the Ultimate's command
interface. The `.cfg` file next to the program turns all three on.

| Setup | What it gets |
|---|---|
| C64 Ultimate, PAL or NTSC | Everything |
| Ultimate 64 Elite-II, PAL | Everything |
| Other Ultimate 64 models (not tested yet) | Everything |
| Ultimate 64, NTSC (not tested yet) | Everything |
| C64 with an Ultimate II+ | Nothing: it has no turbo CPU |
| Stock C64, with or without an REU or SD2IEC | Nothing |

## How it works

1. **Translate** (`tools/recomp.py`): every 2600 instruction becomes C64 code
   with a label for its 2600 address. Reads and writes to the 2600's TIA
   (graphics) and RIOT (timer, inputs) chips become runtime calls. The 2600
   stack and JSR/RTS are emulated in 2600 RAM, with a hash table mapping
   return addresses to code. 2600 CPU cycles are counted statically per block
   so every graphics write lands at the right pixel.
2. **Render** (`src/render.asm`): each 2600 scanline's graphics writes are
   collected, fingerprinted, and only redrawn when the line changed since the
   last frame. Lines are composed into a 160-pixel picture table.
3. **Display** (`src/main.asm`): a raster interrupt draws the picture by
   changing the border color in step with the beam, two dots per 2600 pixel.
   Start-up calibration times the real drawing code against the raster, and
   the per-line sync tunes itself every frame, so the picture stays straight
   regardless of the turbo CPU's exact timing.

Colors map from the 2600 NTSC palette to the C64's 16 by CIE Lab distance
(`tools/palette.py`), with a fallback shade when two 2600 colors would land
on the same C64 color.

## Converting a game

Needs `python3` and the [ACME](https://sourceforge.net/projects/acme-crossass/)
assembler.

```
./build.sh path/to/game.a26 mygame [games/mygame]
```

This writes `out/mygame.prg` and `out/mygame.cfg`. Put both on the C64U; the
`.cfg` switches on the turbo registers while the game runs. 2K and 4K
ROMs, 8K F8, 16K F6 and 32K F4 bank-switched ROMs are supported, with the
Superchip's RAM too. They all need the REU.

## Testing

`test/` holds a 2600 reference model (`ref2600.py` + `tia.py`, matched against
Stella) and a C64 simulator with C64U turbo and raster-interrupt behavior
(`c64sim.py`, needs the VICE C64 ROMs; set `C64ROMS` if they aren't in
`/usr/share/vice/C64`).

```
test/check.sh path/to/game.a26 mygame [games/mygame]   # pixel check vs the reference
python3 test/c64run.py build/mygame 20000000           # run the .prg in the simulator
```

`probe/timing_probe.asm` is a small C64U timing test used while tuning the
beam racing. `probe/sidprobe.asm` prints what the SIDs at $D400 and $D420
answer, used for the SID search.

## Layout

| Folder | What's in it |
|---|---|
| `src/` | the C64 program: display and start-up, runtime, renderer, tables |
| `tools/` | the translator, palette conversion, C64U config template |
| `test/` | reference model, pixel check, profilers, C64 simulator |
| `games/` | per-game options, titles and code-address lists (no ROMs) |
| `docs/` | write-ups: [Qb](docs/qb.md), [Strike Zone Xmas](docs/strikezone.md) |
| `probe/` | hardware timing probe |

## Game files (.c26)

`build.sh` also writes `out/games/TITLE.C26` when the game's folder has a
`game.txt`: the game for the loader, with its metadata, HOW TO pages and
game pictures. Format: [docs/c26.md](docs/c26.md); look inside one with
`python3 tools/c26.py info FILE.C26` or `unpack FILE.C26 DIR`.

## Credits

- Screenshot format: .fpi, from Run Stop Restored's C64U remake of the
  Commodore 64 Christmas Album (youtube.com/@RunStopRestored).
- Mockup font: SIDAmp C64 Mono (chriskewl/sidamp-android).

Enjoying this? It's free, and it always will be. If you'd like to
say thanks, you can buy me a cold brew: https://ko-fi.com/chriskewl

## License

C64U 2600 is free software: you can use, change and share it under the
[GPL version 3](LICENSE) or any later version. Copyright (C) 2026 Chris Kewl.

The games are not part of that. Each one belongs to its authors, and so do
its pictures and text; `games/` holds what they gave permission to share.
