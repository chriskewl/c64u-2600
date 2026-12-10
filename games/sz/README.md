# Strike Zone Xmas (PAL60)

By Edward Smith and Kevin Mosley (the Xmas edition by Kevin Mosley),
released December 8, 2023 on AtariAge, shared here with permission. The
original game and its ROMs:
https://forums.atariage.com/topic/348959-strike-zone-bowling-formerly-pro-bowling-2/?do=findComment&comment=5363362

`STRIKEZONEXMAS.C26` in this folder is the game converted for the C64U 2600
loader (see [docs/c26.md](../../docs/c26.md)). The ROM itself is not
included: get it from the link above.

32K F4 bank-switched game (8 banks of 4K), PAL60: 262 lines, picture at
lines 44-234. Build with:

    ./build.sh Strike_Zone_Xmas_PAL60.bin sz games/sz

- `banks`: bank 0 is translated; banks 1, 2 and 6 (small routines called
  every frame) are interpreted from C64 memory; banks 3, 4, 5 and 7
  (whole-screen kernels, one at a time) are converted too, kept in the REU
  and copied in (code to OVL, data to $F000) when used.
- `collisions`: turns collision detection on.
- Every bank calls into the others through stubs at $1F80-$1FEF:
  `LDX $1FF4+n` switches, `JSR $1000`-style entry, `LDX $1FF4` back.

Check: `test/check3.sh ROM sz games/sz 700 7` (pixel-exact against the
reference model with the color-clash shades off).

Full write-up: [docs/strikezone.md](../../docs/strikezone.md).
