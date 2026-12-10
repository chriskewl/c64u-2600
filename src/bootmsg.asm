; C64U 2600 LOADER - start-up only: the loading screen text
; by Chris Kewl

; ctext: X = row, A/Y = address of a 0-terminated !scr string, centered
ctext   sta dsp
        sty dsp+1
        ldy #0
-       lda (dsp),y
        beq +
        iny
        bne -
+       sty dcol
        lda #40
        sec
        sbc dcol
        lsr
        clc
        adc rowlo,x
        sta dsc
        lda rowhi,x
        adc #0
        sta dsc+1
        ldy #0
-       lda (dsp),y
        beq +
        sta (dsc),y
        iny
        bne -
+       lda dsc+1                ; color RAM: white (the screen clear may
        clc                      ; fill it with the background color)
        adc #$d4
        sta dsc+1
        lda #1
-       dey
        bmi +
        sta (dsc),y
        jmp -
+       rts
t_load  !scr "loading", 0

        !source "title.asm"      ; t_game: name and region (from build.sh)

