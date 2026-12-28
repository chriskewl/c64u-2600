; C64U 2600 LOADER - start-up only: the setup check, the folder search's
; screen, and what's shown when there are no games. It sits after the engine
; images; the buffers (pictures) go over it once the menu is up.
; by Chris Kewl

; needchk: turbo, REU (16 MB: the games sit in its top banks) and command
; interface are all required. All there: returns. If not: SETUP NEEDED, then
; a key resets. (Before the engine images go to the REU: nothing lost.)
needchk ldx #0
        stx nturbo
        stx nreu
        stx nuci
        lda $d031                ; no turbo registers: $ff
        cmp #$ff
        beq +
        inc nturbo
+       lda UCMD
        and #$7f
        cmp #$49
        bne +
        inc nuci
+       lda #$5a                 ; REU: a byte in bank $f8 has to survive writes
        sta rbyte                ; where a smaller REU would wrap around to
        ldy #$f8
        jsr rput
        lda #$a5
        sta rbyte
        ldx #NWRAP - 1
-       ldy rwrap,x
        jsr rput
        dex
        bpl -
        lda #0
        sta rbyte
        ldy #$f8
        lda #$91                 ; REU -> C64
        jsr rgo
        lda rbyte
        cmp #$5a
        bne +
        inc nreu
+       lda nturbo
        and nreu
        and nuci
        beq +
        rts
+       jsr setup
        lda #<sc_needs
        ldy #>sc_needs
        jsr scrn
        ldx #2
-       stx nrow
        lda nturbo,x
        bne +
        txa
        clc
        adc #9
        tax
        ldy #26
        lda #YELLOW
        jsr text
        !scr "missing", 0
        jmp ++
+       txa
        clc
        adc #9
        tax
        ldy #31
        lda #5
        jsr text
        !scr "ok", 0
++      ldx nrow
        dex
        bpl -
        lda nturbo               ; how to turn on the first one missing
        bne +
        ldx #15
        ldy #9
        lda #LGREY
        jsr text
        !scr "set turbo control to:", 0
        ldx #16
        ldy #4
        lda #LGREY
        jsr text
        !scr "c64u", 0
        ldx #16
        ldy #10
        lda #WHITE
        jsr text
        !scr "c64u turbo registers", 0
        ldx #17
        ldy #4
        lda #LGREY
        jsr text
        !scr "u64", 0
        ldx #17
        ldy #10
        lda #WHITE
        jsr text
        !scr "u64 turbo registers", 0
        jmp waitreset
+       ldx #15
        ldy #5
        lda #LGREY
        jsr text
        !scr "turn on in the ultimate menu:", 0
        lda nreu
        bne +
        ldx #16
        ldy #7
        lda #WHITE
        jsr text
        !scr "ram expansion unit, 16 mb", 0
        jmp waitreset
+       ldx #16
        ldy #11
        lda #WHITE
        jsr text
        !scr "command interface", 0
        jmp waitreset

rput    lda #$90                 ; C64 -> REU: rbyte to bank Y, offset 0
rgo     pha
        lda #<rbyte
        sta $df02
        lda #>rbyte
        sta $df03
        lda #0
        sta $df04
        sta $df05
        sty $df06
        sta $df08
        sta $df0a
        lda #1
        sta $df07
        pla
        sta $df01
        rts
rwrap   !byte $78, $38, $18, $08, $00
NWRAP   = * - rwrap
rbyte   !byte 0
nrow    !byte 0
nturbo  !byte 0                  ; (this order: the screen's rows)
nreu    !byte 0
nuci    !byte 0

; askreset: the bar, then waitreset: every key up, any key, a reset
askreset
        lda #<t_reset
        sta sp
        lda #>t_reset
        sta sp+1
        ldx #24
        lda #LBLUE
        jsr sbar
waitreset
        lda #0
        sta $dc00
-       lda $dc01
        cmp #$ff
        bne -
-       lda $dc01
        cmp #$ff
        beq -
        jsr slowdown
        lda #$37
        sta $01
        jmp ($fffc)
t_reset !scr "press any key to reset", 0

; srchscr: the games aren't next to the program: LOOKING FOR GAMES
srchscr lda #<sc_search
        ldy #>sc_search
        jsr scrn
        lda #0
        sta stopk
        rts

; srchnow: the folder being looked in (pstack, depth) and one more counted
SRCHN   = $0400 + 18 * 40 + 26   ; the count: 4 digits, on the screen
SRCHP   = $0400 + 13 * 40 + 3    ; the folder: 34 columns
srchnow ldx #3
-       lda SRCHN,x
        cmp #$39                 ; 9: 0 and carry on to the left
        beq ++
        cmp #$20
        bne +
        lda #$30
+       clc
        adc #1
        sta SRCHN,x
        bne +++
++      lda #$30
        sta SRCHN,x
        dex
        bpl -
+++     ldx #0                   ; X = column, pi2 = level
        stx pi2
--      lda pi2
        cmp depth
        beq ++
        jsr name32
        clc
        adc #<pstack
        sta sp
        tya
        adc #>pstack
        sta sp+1
        lda #'/'
        ldy #$ff
-       cpx #34
        bcs ++
        sta SRCHP,x
        inx
        iny
        lda (sp),y
        beq +
        jsr asc2scr
        jmp -
+       inc pi2
        bne --
++      lda #$20                 ; the rest blank
-       cpx #34
        bcs +
        sta SRCHP,x
        inx
        bne -
+       rts
pi2     !byte 0

; nofolder: no games folder: say so, and show what the search saw (the
; volumes and the last status text), to help find out why
nofolder
        jsr cls
        ldx #0
        ldy #13
        lda #<t_head
        sta sp
        lda #>t_head
        sta sp+1
        lda #1
        jsr print
        lda #<t_nogames
        sta sp
        lda #>t_nogames
        sta sp+1
        ldx #10
        ldy #1
        lda #7
        jsr print
        lda #<t_started
        sta sp
        lda #>t_started
        sta sp+1
        ldx #12
        ldy #1
        lda #11
        jsr print
        lda #<startp
        sta sp
        lda #>startp
        sta sp+1
        jsr toscr
        ldx #13
        ldy #3
        lda #15
        jsr print
        lda #<t_drives
        sta sp
        lda #>t_drives
        sta sp+1
        ldx #15
        ldy #1
        lda #11
        jsr print
        lda #0
        sta depth
        sta ivol
-       lda ivol
        cmp lvln
        bcs +
        cmp #6
        bcs +
        jsr name32
        clc
        adc #<lists
        sta sp
        tya
        adc #>lists
        sta sp+1
        jsr toscr
        lda ivol
        clc
        adc #16
        tax
        ldy #3
        lda #15
        jsr print
        inc ivol
        jmp -
+       lda #<stat
        sta sp
        lda #>stat
        sta sp+1
        jsr toscr
        ldx #23
        ldy #1
        lda #11
        jsr print
        jmp askreset

t_nogames !scr "no c64u-2600/games folder found", 0
t_started !scr "started in:", 0
t_drives !scr "drives:", 0

