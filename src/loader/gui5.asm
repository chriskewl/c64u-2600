; C64U 2600 - LOOK.OBJ: the screensaver, and the crash screen (gui6.asm). by Chris Kewl
; Runs at OVL while it's needed (saver in look.asm): what it changes there is
; gone after. The screen waits in the RAM under the KERNAL, $e000-$e7ff
SVSCR   = $e000
        jmp s5run                ; (saver in look.asm)
        jmp crash                ; (brk_ there)
        jmp jmenu                ; (getkey: gui7.asm)
        jmp jtest                ; (Config)
s5run   jsr s5key                ; (the key that started it: let go first)
        bne s5run
        ldx #0
-       lda $0400,x
        sta SVSCR,x
        lda $0500,x
        sta SVSCR + $100,x
        lda $0600,x
        sta SVSCR + $200,x
        lda $0700,x
        sta SVSCR + $300,x
        lda $d800,x
        sta SVSCR + $400,x
        lda $d900,x
        sta SVSCR + $500,x
        lda $da00,x
        sta SVSCR + $600,x
        lda $db00,x
        sta SVSCR + $700,x
        inx
        bne -
        lda $d018
        sta s5v
        lda romf
        sta s5v+1
        lda spfont
        sta s5v+2
        jsr s5wait
        jsr cls                  ; (the C64's font)
        lda xv + X_SAVER
        beq s5logo
        lda #$0b                 ; Blank: nothing at all
        sta $d011
-       jsr s5key
        beq -
        jmp s5end
s5logo  ldx #0                   ; Logo: the startup screen's, build line and all
-       lda logo2,x
        sta LOGOBLK * 64,x
        lda logo2 + 256,x
        sta LOGOBLK * 64 + 256,x
        inx
        bne -
        ldx #7
-       txa
        clc
        adc #LOGOBLK
        sta $07f8,x
        lda s5col,x
        sta $d027,x
        dex
        bpl -
        lda #0
        sta $d010
        sta $d017
        sta $d01d
        sta $d01b
        lda #$fc
        sta $d01c
        lda #8
        sta $d025
        lda #6
        sta $d026
s5place lda $dc04                ; a new place, whole on the screen
        eor $d012
        eor idl
-       cmp #40 - S5WIDE + 1
        bcc +
        sbc #40 - S5WIDE + 1
        bcs -
+       sta s5x
        lda $dc04
        lsr
        eor $d012
-       cmp #21
        bcc +
        sbc #21
        bcs -
+       sta s5y
        jsr s5wait
        lda #0
        sta $d015
        sta idl                  ; (the clock for the 10 seconds)
        sta idl+1
        jsr cls
        ldy #0                   ; the sprites
        ldx #0
-       lda s5x
        asl
        asl
        asl
        clc
        adc s5pos,x
        sta $d000,x
        lda s5y
        asl
        asl
        asl
        clc
        adc s5pos+1,x
        sta $d001,x
        inx
        inx
        cpx #16
        bne -
        lda #$ff
        sta $d015
        lda #0
        sta s5n
-       ldx s5n                  ; the words
        lda s5tl,x
        sta sp
        lda s5th,x
        sta sp+1
        lda s5ty,x
        pha
        lda s5tx,x
        clc
        adc s5x
        tay
        lda s5tc,x
        sta s5c
        pla
        clc
        adc s5y
        tax
        lda s5c
        jsr print
        inc s5n
        lda s5n
        cmp #6
        bne -
-       jsr s5key
        bne s5end
        lda idl+1                ; 10 seconds
        cmp #>600
        bcc -
        lda idl
        cmp #<600
        bcc -
        jmp s5place
s5end   jsr s5key                ; the key that wakes it only wakes it
        bne s5end
        jsr s5wait
        jsr s5key
        bne s5end
        lda #0
        sta $d015
        ldx #0
-       lda SVSCR,x
        sta $0400,x
        lda SVSCR + $100,x
        sta $0500,x
        lda SVSCR + $200,x
        sta $0600,x
        lda SVSCR + $300,x
        sta $0700,x
        lda SVSCR + $400,x
        sta $d800,x
        lda SVSCR + $500,x
        sta $d900,x
        lda SVSCR + $600,x
        sta $da00,x
        lda SVSCR + $700,x
        sta $db00,x
        inx
        bne -
        lda s5v
        sta $d018
        lda s5v+1
        sta romf
        lda s5v+2
        sta spfont
        lda #$1b
        sta $d011
        rts
; s5key: Z clear if any key is down, or the stick is moved
s5key   lda #$ff
        sta $dc00
        lda $dc00
        and #$1f
        eor #$1f
        bne +
        sta $dc00
        lda $dc01
        eor #$ff
+       rts
s5wait  lda $d011                ; the bottom of the screen
        bpl s5wait
        rts
s5v     !byte 0, 0, 0
s5x     !byte 0
s5y     !byte 0
s5n     !byte 0
s5c     !byte 0
s5pos   !byte 44, 50, 44, 71, 24, 50, 24, 66, 24, 74, 64, 50, 64, 66, 64, 74     ; (startup.asm's)
s5col   !byte 1, 1, 2, 7, 5, 2, 7, 5
s5tl    !byte <s5t1, <s5t2, <s5t3, <s5t4, <s5t5, <s5t6
s5th    !byte >s5t1, >s5t2, >s5t3, >s5t4, >s5t5, >s5t6
s5ty    !byte 0, 0, 0, 1, 2, 4
s5tx    !byte 9, 14, 19, 9, 9, 9
s5tc    !byte WHITE, YELLOW, LGREY, LBLUE, LGREY, DGREY
s5t1    !scr "c64u", 0
s5t2    !scr "2600", 0
s5t3    !scr "v0.2", 0
s5t4    !scr "atari 2600 player", 0
s5t5    !scr "by chris kewl", 0
s5t6    !source "buildtext2.asm"
S5WIDE  = 9 + * - s5t6 - 1       ; (the build line is the longest)
        !source "logo2.asm"
        !source "gui6.asm"
        !source "gui7.asm"
