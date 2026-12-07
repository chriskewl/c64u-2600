; flat test image for the pixel check (no C64 hardware: frame_hook returns)
; assembled in build/check-NAME/ next to game.asm and rom.bin
        !to "m2.bin", plain
        !initmem 0
IMG     = $8000
        * = $1000
        !binary "rom.bin"
        * = $3000
        !source "../../src/runtime.asm"
        !source "../../src/render.asm"
        !source "game.asm"
frame_hook rts
codeend
        !if codeend > IMG { !error "code too big" }
        * = $e800
        !source "../../src/render_tab.asm"
        * = $f000
        !binary "rom.bin"
