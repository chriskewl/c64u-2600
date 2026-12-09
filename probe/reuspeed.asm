; C64U 2600 Loader - REU speed probe
; by Chris Kewl
; Times a 16K REU -> C64 copy and a 16K C64 -> REU copy with CIA 1 timer A
; (1 MHz ticks), with turbo off and with turbo on ($d031 = $8f), and
; prints the four times in hex.
        !to "reuspeed.prg", cbm
        * = $0801
        !word +, 10
        !byte $9e
        !text "2061"
        !byte 0
+       !word 0
        * = $080d
start   sei
        lda #0
        sta $d020
        sta $d021
        lda #$93
        jsr $ffd2
        ldx #0
-       lda title,x
        beq +
        jsr $ffd2
        inx
        bne -
+       sei
        lda #$55                 ; REU there?
        sta $df02
        cmp $df02
        beq +
        ldx #0
-       lda noreu,x
        beq done
        jsr $ffd2
        inx
        bne -
+       lda #0                   ; turbo off
        sta $d031
        lda #$91
        jsr timeit
        lda #$90
        jsr timeit
        lda #$8f                 ; turbo on
        sta $d031
        lda #$91
        jsr timeit
        lda #$90
        jsr timeit
        lda #0
        sta $d031
done    cli
-       jmp -

; timeit: A = REU command; prints the ticks taken
timeit  sta cmd
        lda #0
        sta $df02
        sta $df04
        sta $df05
        sta $df06
        sta $df07
        sta $df0a
        lda #$40                 ; C64 $4000, 16K
        sta $df03
        sta $df08
        lda #$ff
        sta $dc04
        sta $dc05
        lda #$19                 ; load latch, start, one-shot
        sta $dc0e
        lda cmd
        sta $df01                ; the copy
        lda $dc04
        ldx $dc05
        stx th
        sta tl
        lda #0
        sta $dc0e
        lda #$ff                 ; ticks = $ffff - timer
        sec
        sbc tl
        sta tl
        lda #$ff
        sbc th
        jsr hex
        lda tl
        jsr hex
        lda #13
        jmp $ffd2

hex     pha
        lsr
        lsr
        lsr
        lsr
        jsr nyb
        pla
        and #$0f
nyb     tax
        lda digits,x
        jmp $ffd2

cmd     !byte 0
tl      !byte 0
th      !byte 0
digits  !text "0123456789ABCDEF"
title   !byte 5
        !text "REU SPEED, 16K COPIES (HEX 1MHZ TICKS)", 13
        !text "TURBO OFF: FETCH, STASH", 13
        !text "TURBO ON:  FETCH, STASH", 13, 13, 0
noreu   !text "NO REU", 13, 0
