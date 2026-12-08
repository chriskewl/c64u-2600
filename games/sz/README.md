# Strike Zone Xmas (PAL60)

32K F4 bank-switched game (8 banks of 4K), PAL60: 262 lines, picture at
lines 44-234. The ROM is not included. Build with:

    ./build.sh Strike_Zone_Xmas_PAL60.bin sz games/sz

- `banks`: bank 0 is translated; banks 1, 2 and 6 (small routines called
  every frame) stay in C64 memory; banks 3, 4, 5 and 7 (whole-screen
  kernels, one at a time) live in the REU and are copied to $F000 when used.
- Every bank calls into the others through stubs at $1F80-$1FEF:
  `LDX $1FF4+n` switches, `JSR $1000`-style entry, `LDX $1FF4` back.

Check: `test/check3.sh ROM sz games/sz 700 7` (pixel-exact against the
reference model with the color-clash shades off).
