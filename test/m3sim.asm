; flat test image for the pixel check of a bank-switched (F4) game
; assembled in build/check-NAME/ next to game.asm and the banks.py files;
; m3test.py puts resio.bin at $d000 and reu.bin in its REU
!ifdef SKIPTEST {
        !to "m3s.bin", plain
} else {
        !to "m3.bin", plain
}
        !initmem 0
        !source "../../src/renderzp.asm"
IMG     = $8000
COLSTEP = 256
BANKED  = 1
REUTMP  = 0
OVL     = $2100              ; converted screen bank (as in main.asm)
OVLEND  = $3000
        * = $1000
        !binary "bank0.rom"
        * = $3000
        !source "../../src/runtime.asm"
        !source "../../src/render.asm"
        !source "../../src/clock.asm"
!ifdef COLL {
        !source "../../src/cxline.asm"
}
        !source "../../src/interp.asm"
        !source "interp_tab.asm"
        !source "game.asm"
        !source "banks.asm"
        !align 127, 0
ITAIL   !binary "tail.bin"
RESMAIN !binary "resmain.bin"
snd_write rts                    ; (no SID in the test image)
ctext   rts
frame_hook
!ifdef SKIPTEST {                ; test: skip SKIPTEST pictures, draw one, ... (as pace)
        inc skc
        lda skc
        cmp #SKIPTEST + 1
        bcc +
        lda #0
        sta skc
        sta rskip
        jsr zrecalc              ; drawing resumes: rebuild the state hash
        rts
+       lda #$80
        sta rskip
        rts
skc     !byte 0
}
        rts
codeend
        !if codeend > IMG { !error "code too big" }
        * = $e800
        !source "../../src/render_tab.asm"
