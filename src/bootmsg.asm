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

; ldrchk: A = 1 (Z clear) when the loader started this game: its title card
; is on the screen already. (REU LDRFLAG "C26": the loader leaves it there;
; ldrflag clears it later.) No REU: A = 0.
ldrchk  lda #0
        sta $02
        ldx #6
-       lda lcq,x
        sta $df02,x
        dex
        bpl -
        lda #0
        sta $df0a
        lda #$91
        sta $df01
        lda #0
        ldx $02
        cpx #"C"
        bne +
        ldx $03
        cpx #"2"
        bne +
        ldx $04
        cpx #"6"
        bne +
        lda #1
+       sta ldrsk
        rts
lcq     !byte $02, $00, <LDRFLAG, >LDRFLAG, ^LDRFLAG, 3, 0
ldrsk   !byte 0                  ; 1: started by the loader

        !source "title.asm"      ; t_game: name and region (from build.sh)

