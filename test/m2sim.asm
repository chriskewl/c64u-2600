; flat test image for the pixel check (no C64 hardware: frame_hook returns)
; assembled in build/check-NAME/ next to game.asm and rom.bin
        !to "m2.bin", plain
        !initmem 0
        !source "../../src/renderzp.asm"
!ifdef COLL {
!ifndef BANKED {
CXALL   = 1                      ; every collision (render.asm)
}
}
IMG     = $8000
COLSTEP = 208
        * = $1000
        !binary "rom.bin"
        * = $3000
        !source "../../src/runtime.asm"
        !source "../../src/render.asm"
        !source "vtrack.asm"     ; (main.asm: at $2100)
        !source "../../src/clock.asm"
!ifdef COLL {
        !source "../../src/cxline.asm"
}
        !source "game.asm"
snd_write rts                    ; (no SID in the test image)
frame_hook
!ifdef SKIPTEST {
        lda rskip                ; test: draw every other frame
        eor #$80
        sta rskip
        bne +
        jsr zrecalc              ; drawing resumes: rebuild the state hash
+
}
        rts
codeend
        !if codeend > IMG { !error "code too big" }
        * = $e800
        !source "../../src/render_tab.asm"
        * = $f000
        !binary "rom.bin"
