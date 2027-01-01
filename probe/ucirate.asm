; reads F00..F63 in FOLDER (each once: a first read from the network), 512-byte packets as they come,
; and prints the bytes that arrived and the sum for each wrong one. Every file: 30000 bytes, 16-bit word i/2 at even i.
UCTL=$df1c
UCMD=$df1d
UDAT=$df1e
USTA=$df1f
        *=$0801
        !byte $0b,$08,$0a,0,$9e,$32,$30,$36,$31,0,0,0
        sei
        lda #$93
        jsr $ffd2
        lda #SPEED
        sta $d031
        lda #0
        sta fn
        sta bad
        ldx #<c_cd
        ldy #>c_cd
        lda #c_cdn
        jsr cmd
        jsr drain
next    lda fn
        lsr
        lsr
        lsr
        ora #$30
        sta c_opn
        lda fn
        and #7
        ora #$30
        sta c_opn+1
        ldx #<c_op
        ldy #>c_op
        lda #c_opl
        jsr cmd
        jsr drain
        lda #0
        sta len
        sta len+1
        sta exp
        sta exp+1
        sta pk
        sta nerr
        ldx #<c_rd
        ldy #>c_rd
        lda #c_rdl
        jsr cmd
pkt     jsr rdpkt
        inc pk
        lda UCTL
        and #$30
        pha
        lda #2
        sta UCTL
        pla
        cmp #$30
        bne done
        jsr wnext
        jmp pkt
done    ldx #<c_cl
        ldy #>c_cl
        lda #c_cll
        jsr cmd
        jsr drain
        lda len                  ; 30000 = $7530?
        cmp #<30000
        bne wrong
        lda len+1
        cmp #>30000
        bne wrong
        lda nerr
        beq good
wrong   inc bad
        lda fn
        jsr hex
        lda #':'
        jsr $ffd2
        lda len+1
        jsr hex
        lda len
        jsr hex
        lda #' '
        jsr $ffd2
        lda pk
        jsr hex
        lda #' '
        jsr $ffd2
        ldx #0
-       stx sx
        cpx nerr
        beq +
        cpx #12
        bcs +
        lda errs,x
        jsr hex
        ldx sx
        inx
        txa
        and #1
        bne -
        lda #' '
        jsr $ffd2
        ldx sx
        inx
        bne -
+       lda #13
        jsr $ffd2
good    inc fn
        lda fn
        cmp #64
        beq +
        jmp next
+       ldx #0
-       lda t,x
        beq +
        jsr $ffd2
        inx
        bne -
+       lda bad
        jsr hex
        lda #13
        jsr $ffd2
        jmp *
t       !text "RATE DONE, BAD ",0
; each pair of bytes is its own number (hi, lo): a jump is noted
rdpkt   lda UCTL
        bpl rdst
        ldx UDAT
        lda len
        lsr
        bcs odd
        cpx exp+1
        beq ok
        lda nerr                 ; where (len) and what came
        cmp #10
        bcs resy
        tay
        lda len+1
        sta errs,y
        lda len
        sta errs+1,y
        inc nerr
        inc nerr
resy    stx exp+1
        jmp ok
odd     stx exp
        inc exp
        bne ok
        inc exp+1
ok      inc len
        bne rdpkt
        inc len+1
        jmp rdpkt
rdst    bit UCTL
        bvc +
        lda USTA
        jmp rdst
+       rts
cmd     stx $fb
        sty $fc
        sta n
        lda UCTL
        and #$30
        beq +
        lda #4
        sta UCTL
-       lda UCTL
        and #$30
        bne -
+       ldy #0
-       lda ($fb),y
        sta UCMD
        iny
        cpy n
        bne -
        lda #1
        sta UCTL
-       lda UCTL
        and #1
        bne -
wnext   lda UCTL
        bmi +
        and #$30
        cmp #$20
        bne wnext
+       rts
drain   lda UCTL
        bpl +
        lda UDAT
        jmp drain
+       jsr rdst
        lda #2
        sta UCTL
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
c_cd    !byte 1,$11
        !text "/ftp/CBM Folder/2600/v0.2-test/rate"
c_cdn=*-c_cd
c_op    !byte 1,2,1
        !text "F"
c_opn   !text "00"
c_opl=*-c_op
c_rd    !byte 1,4,$ff,$ff
c_rdl=*-c_rd
c_cl    !byte 1,3
c_cll=*-c_cl
fn !byte 0
bad !byte 0
len !word 0
exp !word 0
pk !byte 0
nerr !byte 0
n !byte 0
sx !byte 0
errs !fill 14,0
