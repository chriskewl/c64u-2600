; what oscillator 3 reads on $d400 and $d420 (1 MHz). by Chris Kewl's C64U 2600 project
        !to "sidprobe.prg", cbm
        *= $0801
        !byte $0b,$08,$0a,0,$9e,$32,$30,$36,$31,0,0,0
        sei
        lda #0
        sta $d031
        lda #$93
        jsr $ffd2
        lda #$d4
        sta $fc
        sta $fe
        lda #0
        sta $fb
        jsr one                  ; $d400 runs, $d420 held
        lda #$20
        sta $fb
        jsr one                  ; $d420 runs, $d400 held
        ldx #0
-       lda txt,x
        beq *
        jsr $ffd2
        inx
        bne -
txt     !text 13, "PROBE DONE", 0
; one: SID at $fb runs; the other is at $fb eor $20
one     lda $fb
        eor #$20
        sta $fd
        lda $fb
        jsr hex
        lda #13
        jsr $ffd2
        ldx #5
-       ldy reg,x
        lda val,x
        sta ($fb),y
        sta ($fd),y
        dex
        bpl -
        jsr wait
        lda $fb                  ; held: 12 reads, each
        sta $f9
        lda $fc
        sta $fa
        jsr row
        ldy #18
        lda #$20
        sta ($fb),y
        jsr rowlong              ; running: 36 looks, 200 cycles apart
        lda $fd
        sta $f9
        jsr row                  ; the other one meanwhile
        ldy #18
        lda #$28
        sta ($fb),y
        jsr wait
        lda $fb
        sta $f9
        jsr row                  ; held again
        ldx #5
        lda #0
-       ldy reg,x
        sta ($fb),y
        sta ($fd),y
        dex
        bpl -
        rts
row     ldx #0
-       ldy #27
        lda ($f9),y
        sta buf,x
        inx
        cpx #12
        bne -
        stx n
        jmp show
rowlong ldx #0
-       ldy #27
        lda ($fb),y
        sta buf,x
        ldy #36
--      dey
        bne --
        inx
        cpx #36
        bne -
        stx n
show    ldx #0
-       lda buf,x
        stx sx
        jsr hex
        lda #$20
        jsr $ffd2
        ldx sx
        inx
        cpx n
        bne -
        lda #13
        jmp $ffd2
wait    ldx #0
-       dex
        bne -
        rts
hex     pha
        lsr
        lsr
        lsr
        lsr
        jsr h1
        pla
        and #15
h1      cmp #10
        bcc +
        adc #6
+       adc #$30
        jmp $ffd2
reg     !byte 18, 15, 14, 11, 4, 24
val     !byte $28, 1, 0, 0, 0, $80
n       !byte 0
sx      !byte 0
buf     !fill 40, 0
