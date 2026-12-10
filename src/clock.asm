; C64U 2600 LOADER - the 2600 clock
; by Chris Kewl

; rebase (nextline, when line+2 goes up): keep the clock (line * 76 + pos,
; 32-bit) a straight count: at 4M lines take 2M off the line counter and
; the timer start alike. (Before, the 24-bit line counter ran over after
; 64035 frames, about 18 minutes; a timer running across it then read as
; 2^32 cycles late and the game stopped drawing.)
rebase  lda line+2
        cmp #$40
        bcc +
        sbc #$20                 ; (C = 1)
        sta line+2
        lda t0+2                 ; t0 -= $200000 * 76 = $09800000
        sbc #$80
        sta t0+2
        lda t0+3
        sbc #$09
        sta t0+3
+       rts
