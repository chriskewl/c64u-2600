; A 2K Atari 2600 game of our own, to test the engine: Catch. by Chris Kewl
; GPL-3.0-or-later. Joystick moves the man, fire a missile; touching the block
; (player 1) flashes the background and beeps. Playfield walls, ball bounces.
; Uses: 2K mirrored, collisions, missile, ball, VDELP0, REFP0, NUSIZ, HMOVE, the timer
; acme -f plain -o test2k.a26 test2k.asm
VSYNC=0
VBLANK=1
WSYNC=2
NUSIZ0=4
NUSIZ1=5
COLUP0=6
COLUP1=7
COLUPF=8
COLUBK=9
CTRLPF=10
REFP0=11
PF0=13
PF1=14
PF2=15
RESP0=16
RESP1=17
RESM0=18
RESBL=20
AUDC0=21
AUDF0=23
AUDV0=25
GRP0=27
GRP1=28
ENAM0=29
ENABL=31
HMP0=32
HMP1=33
HMBL=36
HMOVE=42
HMCLR=43
CXCLR=44
CXM0P=$30
CXP0FB=$32
CXPPMM=$37
INPT4=$3c
SWCHA=$280
INTIM=$284
TIM64T=$296
y0=$80
dir=$81
my=$82
mon=$83
by=$84
bdy=$85
fr=$86
hit=$87
score=$88
cx=$90                   ; all eight collision registers, each frame (test/stellaram.py)
ENAM1=30
RESM1=19
HMM0=34
HMM1=35
        * = $f800
start   sei
        cld
        ldx #0
        txa
-       sta 0,x
        dex
        bne -
        dex
        txs
        lda #90
        sta y0
        lda #40
        sta by
        lda #1
        sta bdy
        lda #$31
        sta CTRLPF
        sta WSYNC                ; where they start
        ldx #5
-       dex
        bne -
        nop
        sta RESP0
        ldx #3
-       dex
        bne -
        sta RESP1
        sta RESBL
        sta RESM1
        lda #$20
        sta NUSIZ0
        lda #5
        sta NUSIZ1
frame   lda #2
        sta VBLANK
        sta VSYNC
        sta WSYNC
        sta WSYNC
        sta WSYNC
        lda #0
        sta VSYNC
        lda #43
        sta TIM64T
        inc fr
        jsr move
-       lda INTIM
        bne -
        sta WSYNC
        sta HMOVE
        sta VBLANK
        ldy #192
line    sta WSYNC
        tya                      ; the man
        sec
        sbc y0
        cmp #8
        bcs +
        tax
        lda man,x
        jmp ++
+       lda #0
        nop
++      sta GRP0
        tya
        and #$18
        sta COLUP1
        ldx #0
        cpy #120
        bcs +
        cpy #70
        bcc +
        ldx #$ff
+       stx GRP1
        ldx #0
        cpy my
        bne +
        ldx mon
+       stx ENAM0
        stx ENAM1
        sta WSYNC                ; (two lines each)
        dey
        ldx #0
        cpy by
        bne +
        ldx #2
+       stx ENABL
        ldx #$10
        cpy #184
        bcs wall
        cpy #8
        bcs +
wall    ldx #$ff
+       stx PF0
        txa
        and #$ef
        sta PF1
        sta PF2
        dey
        bne line
        lda #2
        sta WSYNC
        sta VBLANK
        ldx #29
-       sta WSYNC
        dex
        bne -
        jmp frame

move    lda #0
        sta HMP0
        sta AUDV0
        lda #$10                 ; the block goes across, again and again
        sta HMP1
        lda #$20
        sta HMM1
        lda #$f0
        sta HMM0
        sta HMBL
        lda #$1e
        sta COLUP0
        lda #$84
        sta COLUPF
        lda SWCHA
        asl
        bcs +
        ldx #$f0
        stx HMP0
        ldx #0
        stx REFP0
+       asl
        bcs +
        ldx #$10
        stx HMP0
        ldx #8
        stx REFP0
+       asl
        bcs +
        ldx y0
        cpx #16
        bcc +
        dec y0
+       asl
        bcs +
        ldx y0
        cpx #170
        bcs +
        inc y0
+       lda INPT4
        bmi +
        lda y0
        and #$fe
        clc
        adc #4
        sta my
        lda #2
        sta mon
        sta RESM0
+       lda by                   ; the ball up and down
        clc
        adc bdy
        adc bdy
        sta by
        cmp #3                   ; (into the walls)
        bcc +
        cmp #188
        bcc ++
+       lda bdy
        eor #$fe
        sta bdy
++      ldx #7                   ; keep them, show them: the walls' color
-       lda $30,x
        and #$c0
        sta cx,x
        dex
        bpl -
        lda cx+6
        lsr
        ora cx+5
        lsr
        lsr
        ora cx+4
        sta COLUPF
        lda cx+7
        lsr
        lsr
        lsr
        lsr
        eor #$84
        eor cx+4
        eor cx+6
        sta COLUPF
        ldx #0
        lda CXPPMM               ; touching?
        bpl +
        ldx #$46
        lda #4
        sta AUDC0
        lda fr
        and #15
        sta AUDF0
        lda #8
        sta AUDV0
        inc hit
+       lda CXM0P
        bpl +
        ldx #$c4
        inc score
+       stx COLUBK
        sta CXCLR
        rts
man     !byte $24, $24, $3c, $99, $ff, $18, $3c, $38
        * = $fffc
        !word start, start
