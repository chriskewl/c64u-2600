; C64U timing probe 2 - each test under $D031 = $8F and $0F, display off
        * = $0801
        !byte $0b,$08,$0a,$00,$9e,$32,$30,$36,$31,$00,$00,$00
        * = $080d
cnt     = $fb
sp      = $fd
NT      = 10
start   sei
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #0
        sta $d01a
        lda #$ff
        sta $d019
        lda $d031
        sta d31
        cmp #$ff
        bne +
        jmp show
+       lda #$0b
        sta $d011
        lda #$8f
        sta spd
        jsr all
        lda #$0f
        sta spd
        jsr all
        lda #$1b
        sta $d011
        lda d31
        sta $d031
        jmp show

all     lda spd
        sta $d031
        ldx #0                   ; settle: wait a few frames at the new speed
        jsr wait50
        jsr wait50
        jsr wait50
        ldx #0
-       txa
        pha
        jsr runtest
        pla
        tax
        ldy slot
        lda cnt
        sta reslo,y
        lda cnt+1
        sta reshi,y
        inc slot
        inx
        cpx #NT
        bne -
        rts

wait50
-       bit $d011
        bmi -
-       jsr rdl
        cmp #50
        bne -
-       jsr rdl
        cmp #50
        beq -
        rts

runtest lda tlo,x
        sta jv+1
        lda thi,x
        sta jv+2
        jsr wait50
-       jsr rdl
        cmp #50
        bne -
        lda #0
        sta cnt
        sta cnt+1
        ldx #0
jv      jmp $ffff

t0      ldy #0                   ; 3 nops
l0
        nop
        nop
        nop
        dey
        bne l0
        jsr bump
        bcc l0
        rts
t1      ldy #0                   ; bit zp
l1
        bit $02
        nop
        dey
        bne l1
        jsr bump
        bcc l1
        rts
t2      ldy #0                   ; lda zp
l2
        lda $fb
        nop
        dey
        bne l2
        jsr bump
        bcc l2
        rts
t3      ldy #0                   ; bit abs ram
l3
        bit $0802
        nop
        dey
        bne l3
        jsr bump
        bcc l3
        rts
t4      ldy #0                   ; sta d020
l4
        sta $d020
        nop
        dey
        bne l4
        jsr bump
        bcc l4
        rts
t5      ldy #0                   ; lda d012
l5
        lda $d012
        nop
        dey
        bne l5
        jsr bump
        bcc l5
        rts
t6      ldy #0                   ; 10 nops
l6
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        dey
        bne l6
        jsr bump
        bcc l6
        rts
t7      ldy #0                   ; bit zp+10nop
l7
        bit $02
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        dey
        bne l7
        jsr bump
        bcc l7
        rts
t8      ldy #0                   ; lda abs,x ram
l8
        lda $8000,x
        nop
        dey
        bne l8
        jsr bump
        bcc l8
        rts
t9      ldy #0                   ; sta abs ram
l9
        sta $c000
        nop
        dey
        bne l9
        jsr bump
        bcc l9
        rts
bump    inc cnt
        bne +
        inc cnt+1
+       jsr rdl
        cmp #250
        rts
rdl     lda $d012                ; read until three reads agree
        cmp $d012
        bne rdl
        cmp $d012
        bne rdl
        rts

tlo     !byte <t0,<t1,<t2,<t3,<t4,<t5,<t6,<t7,<t8,<t9
thi     !byte >t0,>t1,>t2,>t3,>t4,>t5,>t6,>t7,>t8,>t9
names
        !scr "3 nops        ", 0
        !scr "bit zp        ", 0
        !scr "lda zp        ", 0
        !scr "bit abs ram   ", 0
        !scr "sta d020      ", 0
        !scr "lda d012      ", 0
        !scr "10 nops       ", 0
        !scr "bit zp+10nop  ", 0
        !scr "lda abs,x ram ", 0
        !scr "sta abs ram   ", 0

show    lda #0
        sta $d020
        sta $d021
        ldx #0
        lda #$20
-       sta $0400,x
        sta $0500,x
        sta $0600,x
        sta $06e8,x
        inx
        bne -
        ldx #0
        lda #1
-       sta $d800,x
        sta $d900,x
        sta $da00,x
        sta $dae8,x
        inx
        bne -
        lda #255
        sta rowv
        jsr nl
        lda #<title
        ldy #>title
        jsr puts
        jsr nl
        lda #<hdr
        ldy #>hdr
        jsr puts
        lda #<names
        sta np
        lda #>names
        sta np+1
        ldx #0
row     txa
        pha
        jsr nl
        lda np
        ldy np+1
        jsr puts
        lda np
        clc
        adc #15
        sta np
        bcc +
        inc np+1
+       pla
        pha
        tax
        lda reshi,x
        jsr hex
        lda reslo,x
        jsr hex
        lda #$20
        jsr putc
        lda #$20
        jsr putc
        pla
        pha
        clc
        adc #NT
        tax
        lda reshi,x
        jsr hex
        lda reslo,x
        jsr hex
        pla
        tax
        inx
        cpx #NT
        bne row
        jsr nl
        jsr nl
        lda #<d31t
        ldy #>d31t
        jsr puts
        lda d31
        jsr hex
-       jmp -

puts    sta pp+1
        sty pp+2
        ldx #0
pp      lda $ffff,x
        beq +
        stx px
        jsr putc
        ldx px
        inx
        bne pp
+       rts
hex     pha
        lsr
        lsr
        lsr
        lsr
        tay
        lda hexd,y
        jsr putc
        pla
        and #15
        tay
        lda hexd,y
putc    ldy #0
        sta (sp),y
        inc sp
        bne +
        inc sp+1
+       rts
nl      inc rowv
        lda #0
        sta sp
        lda #4
        sta sp+1
        ldx rowv
        beq ++
-       lda sp
        clc
        adc #40
        sta sp
        bcc +
        inc sp+1
+       dex
        bne -
++      rts

rowv    !byte 0
px      !byte 0
np      !word 0
spd     !byte 0
slot    !byte 0
d31     !byte 0
hexd    !scr "0123456789abcdef"
title   !scr "c64u timing probe 3 - photo please", 0
hdr     !scr "test           $8f   $0f", 0
d31t    !scr "d031 at start: ", 0
reslo   !fill 32,0
reshi   !fill 32,0
