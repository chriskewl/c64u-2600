; An Atari 2600 test game of our own for bank switching. by Chris Kewl
; GPL-3.0-or-later. Joystick moves the man up, down, left and right, fire: a missile.
;   8K  (F8):  acme -f plain -DBANKS=2 -o bank8k.a26 banktest.asm
;   16K (F6):  acme -f plain -DBANKS=4 -o bank16k.a26 banktest.asm
;   -DSC=1: with the Superchip's 128 bytes of RAM, where the picture's blocks then are
; The ways games use banks, on purpose: a call through a stub that is in every bank, a jump
; through code in RAM, JMP (), a jump table on the stack, switches by LDA, STA, BIT, CMP and
; through an index, pointers into the bank's own data, banks at different addresses.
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
CXCLR=44
CXP0FB=$32
CXM0FB=$34
CXPPMM=$37
INPT4=$3c
SWCHA=$280
INTIM=$284
TIM64T=$296
y0=$80
fr=$81
my=$82
mon=$83
p0=$84                   ; pointer to the man, in the bank that draws
col=$86                  ; pointer to the lines' colors
by=$88
hit=$89
vec=$8a
t=$8c
state=$8d
bdy=$8e
rcode=$90                ; 6 bytes: LDA hotspot, JMP
!ifdef SC {
WBUF=$f000               ; (written here, read 128 up)
RBUF=$f080
} else {
WBUF=$a0
RBUF=$a0
}
NB=24                    ; blocks: one row for each 8 lines
man=$80                  ; the man's pictures: at $x480 in the bank that draws
LAST=BANKS-1
!if BANKS = 2 { HOT=$fff8 } else { HOT=$fff6 }
        !initmem $ff
        * = $0000
!ifdef SC {
        !byte $ff
} else {
        !text "BANKS"            ; (the first 256 bytes all the same would mean: Superchip)
}
; the same in every bank, at the same place
ORG0=$f000-LAST*$2000    ; where each bank thinks it is: $d000 $f000, or $9000 $b000 $d000 $f000
COM=$f40
boot=ORG0+COM            ; (the addresses in bank 0: the other banks' are $2000 apart)
!macro common .b {
        * = .b*$1000+COM
        !pseudopc ORG0+.b*$2000+COM {
        sta HOT+LAST             ; $00: any bank can be the one that starts
        jmp start
        nop
        nop
        sta HOT                  ; $08: the frame's work, in bank 0
        jsr logic
        cmp HOT+LAST
        rts
        nop
        nop
        bit HOT+(BANKS-1)/3      ; $14: the sound, in bank 1 of 4, else 0
        jsr sound
        ldx #LAST
        lda HOT,x                ; (through an index)
        rts
        nop
        sta HOT+LAST             ; $20: back from drawing in bank 2
        rts
        }
        * = .b*$1000+$ff6
        !byte $ea, $ea, $ea, $ea
        !word ORG0+.b*$2000+COM, ORG0+.b*$2000+COM, ORG0+.b*$2000+COM
}
!macro kernel .k, .block, .cols {
        ldy #191
.line   sta WSYNC
        lda (col),y
        sta COLUBK
        tya
        sec
        sbc y0
        cmp #16
        bcs +
        sty t
        tay
        lda (p0),y
        ldy t
        sta GRP0
        jmp ++
+       lda #0
        sta GRP0
++      lda .block,y
        sta GRP1
        ldx #0
        cpy my
        bne +
        ldx mon
+       stx ENAM0
        tya
        lsr
        lsr
        lsr
        tax
        lda RBUF,x
        dey
        sta WSYNC
        sta PF1
        eor #.k
        sta PF2
        nop                      ; (into the picture)
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        lda .block,y             ; (across a page on half of the lines: a cycle more)
        lda .cols,x
        sta COLUPF
        ldx #0
        cpy by
        bne +
        ldx #2
+       stx ENABL
        dey
        cpy #255
        bne .line
        lda #2
        sta WSYNC
        sta VBLANK
}

; ------------------------------------------------------------ bank 0: the work of a frame
        * = $0100
        !pseudopc ORG0+$100 {
logic   lda state                ; through a table of addresses on the stack
        and #3
        asl
        tax
        lda tab+1,x
        pha
        lda tab,x
        pha
        rts
tab     !word move-1, move-1, blocks-1, move-1
blocks  jsr makebuf
move    lda #0
        sta HMP0
        sta HMBL
        lda #$10
        sta HMP1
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
        cpx #8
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
        ora #1
        clc
        adc #4
        sta my
        lda #2
        sta mon
        sta RESM0
+       lda by
        clc
        adc bdy
        sta by
        cmp #4
        bcc +
        cmp #186
        bcc ++
+       lda #0
        sec
        sbc bdy
        sta bdy
++      ldx state                ; JMP () through RAM
        lda fr
        lsr
        lsr
        and #1
        asl
        tax
        lda jt,x
        sta vec
        lda jt+1,x
        sta vec+1
        jmp (vec)
jt      !word one, two
one     lda #$1e
        sta COLUP0
        lda #0
        beq +
two     lda #$2a
        sta COLUP0
        lda #16
+       clc
        adc #<man
        sta p0
        lda CXP0FB
        asl
        bpl +
        inc hit
+       lda CXPPMM
        bpl +
        lda #$46
        sta COLUP0
        inc hit
+       lda CXM0FB
        bpl +
        dec my                   ; (drawn on another line, out of step: gone)
+       sta CXCLR
        inc state
        rts
makebuf ldx #NB-1
-       txa
        clc
        adc fr
        and #31
        tay
        lda shapes,y
        sta WBUF,x
        dex
        bpl -
        rts
shapes  !for .i, 0, 31 { !byte (.i*37) & 255 }
!if BANKS = 2 {
sound   lda fr                   ; a tune from a table, louder when something was hit
        lsr
        lsr
        lsr
        and #15
        tax
        lda notes,x
        sta AUDF0
        lda #4
        sta AUDC0
        lda hit
        beq +
        dec hit
        lda #4
+       clc
        adc #2
        sta AUDV0
        rts
notes   !byte 31, 27, 24, 20, 18, 20, 24, 27, 29, 24, 21, 18, 15, 18, 21, 24
}
        }
        +common 0
; ------------------------------------------------------------ banks 1 and 2 of 4: sound; another way to draw
!if BANKS = 4 {
        * = $1100
        !pseudopc ORG0+$2100 {
sound   lda fr                   ; a tune from a table, louder when something was hit
        lsr
        lsr
        lsr
        and #15
        tax
        lda notes,x
        sta AUDF0
        lda #4
        sta AUDC0
        lda hit
        beq +
        dec hit
        lda #4
+       clc
        adc #2
        sta AUDV0
        rts
notes   !byte 31, 27, 24, 20, 18, 20, 24, 27, 29, 24, 21, 18, 15, 18, 21, 24
        }
        +common 1
        * = $2100
        !pseudopc ORG0+$4100 {
draw2   +kernel $ff, blk2, cols2
        jmp ORG0+$4000+COM+$20
cols2   !for .i, 0, NB-1 { !byte $30+.i }
        }
        * = $2380
        !pseudopc ORG0+$4380 {
blk2    !for .i, 0, 191 { !byte (.i & 64) * 2 | (.i & 7) }
        }
        * = $2480                ; (the man's pictures run over the page's end with the second)
        !byte $24, $24, $3c, $99, $ff, $18, $3c, $38, $ff, $81, $bd, $a5, $a5, $bd, $81, $ff
        !byte $18, $18, $3c, $3c, $7e, $7e, $ff, $ff, $c3, $c3, $db, $db, $24, $24, $66, $66
        * = $2500
        !for .i, 0, 191 { !byte $80 + ((.i >> 4) & 15) }
        +common 2
}
; ------------------------------------------------------------ the last bank: start, frames, drawing
        * = LAST*$1000+$100
        !pseudopc $f100 {
start   sei
        cld
        ldx #0
        txa
-       sta 0,x
        dex
        bne -
        dex
        txs
        ldx #5                   ; the code in RAM
-       lda rimg,x
        sta rcode,x
        dex
        bpl -
        ldx #127
        lda #0
-
!ifdef SC {
        sta WBUF,x
}
        dex
        bpl -
        lda #90
        sta y0
        lda #40
        sta by
        lda #2
        sta bdy
        lda #$31
        sta CTRLPF
        sta WSYNC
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
        lda #$10
        sta NUSIZ0
        lda #$c8
        sta COLUP1
frame   lda #2
        sta VBLANK
        sta VSYNC
        sta WSYNC
        sta WSYNC
        sta WSYNC
        lda #0
        sta VSYNC
        lda #44
        sta TIM64T
        inc fr
        jsr $f000+COM+$08
        jsr $f000+COM+$14
-       lda INTIM
        bne -
        sta WSYNC
        sta HMOVE
        sta VBLANK
!if BANKS = 4 {
        lda fr
        and #$20
        beq +
        lda #>(ORG0+$4480)
        sta p0+1
        lda #>(ORG0+$4500)
        sta col+1
        jsr rcode
        jmp over
+
}
        lda #$f4
        sta p0+1
        lda #$f5
        sta col+1
        jsr draw
over    ldx #30
-       sta WSYNC
        dex
        bne -
        jmp frame
!if BANKS = 4 {
rimg    lda HOT+2
        jmp draw2
} else {
rimg    !fill 6, 0
}
draw    +kernel 0, blk1, cols1
        rts
cols1   !for .i, 0, NB-1 { !byte $90+.i*3 }
        }
        * = LAST*$1000+$380
        !pseudopc $f380 {
blk1    !for .i, 0, 191 { !byte (.i & 32) * 4 | (.i & 15) }
        }
        * = LAST*$1000+$480
        !byte $24, $24, $3c, $99, $ff, $18, $3c, $38, $ff, $81, $bd, $a5, $a5, $bd, $81, $ff
        !byte $18, $18, $3c, $3c, $7e, $7e, $ff, $ff, $c3, $c3, $db, $db, $24, $24, $66, $66
        * = LAST*$1000+$500
        !for .i, 0, 191 { !byte (.i >> 3) & 14 }
        +common LAST
