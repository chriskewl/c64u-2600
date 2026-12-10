; C64U 2600 LOADER - builds the line-drawing code (DRAW) at start-up
; by Chris Kewl

; build DRAW for the measured period (2 dots per 2600 pixel)
build   lda cpl
        sta den
        lda #0
        sta den+1
        asl den
        rol den+1
        asl den
        rol den+1
        ; exactly 2 dots per 2600 pixel (den = cpl*4): every pixel the same width
        lda period
        sta a0
        lda period+1
        sta a1
        lda #0
        sta a2
        lda den
        sta d0
        lda den+1
        sta d1
        jsr divide
        lda a0
        sta base
        lda r0
        sta rem
        lda r1
        sta rem+1
        lda den+1
        lsr
        sta err+1
        lda den
        ror
        sta err
        lda #0
        sta ssum
        sta ssum+1
        lda #<DRAW
        sta eptr
        lda #>DRAW
        sta eptr+1
        lda #<IMG
        sta collo
        lda #>IMG
        sta colhi
        ldx #COLS
b_col   lda #$be                 ; LDX col,Y
        jsr emit
        lda collo
        jsr emit
        lda colhi
        jsr emit
        lda #$8e                 ; STX $D020
        jsr emitd020
        jsr nextint
        lda #$bd                 ; LDA NIB,X
        jsr emit
        lda #<NIB
        jsr emit
        lda #>NIB
        jsr emit
        lda #$8d                 ; STA $D020
        jsr emitd020
        jsr nextint
        lda collo
        clc
        adc #<COLSTEP
        sta collo
        lda colhi
        adc #>COLSTEP
        sta colhi
        dex
        bne b_col
!ifdef BANKED {
        lda eptr                 ; the end (11 bytes + padding) still in this
        cmp #$100 - 18           ; piece? else go on in the next one
        bcc +                    ; (JMP for the NOP: one cycle more, which
        jsr hjump                ; the timing run that follows takes in)
        jmp ++
+
}
        lda #$ea
        jsr emit
++
        lda #$a9
        jsr emit
        lda #BORDER
        jsr emit
        lda #$8d
        jsr emitd020
        lda period
        sec
        sbc ssum
        sta rr
        lda period+1
        sbc ssum+1
        sta rr+1
        lda rr
        sec
        sbc #40
        sta rr
        bcs +
        dec rr+1
+       lda rr
        and #7
        cmp #1
        bne +
        lda #9
+       sta rpad
        jsr emitpad
        lda #$60
        jsr emit
        lda rr
        sec
        sbc rpad
        sta rr
        lda rr+1
        sbc #0
        lsr
        ror rr
        lsr
        ror rr
        lsr
        ror rr
        lda rr
        sta tailsum
        sec
        sbc offset
        beq +
        bcs ++
+       lda #1
++      sta tail
        rts

nextint stx xsave
        clc
        lda err
        adc rem
        sta err
        lda err+1
        adc rem+1
        sta err+1
        ldy base
        lda err
        sec
        sbc den
        tax
        lda err+1
        sbc den+1
        bcc +
        sta err+1
        stx err
        iny
+       ldx xsave
        tya
        clc
        adc ssum
        sta ssum
        bcc +
        inc ssum+1
+       tya
        sec
        sbc #8
        jmp emitpad

emitpad sta padn
!ifdef BANKED {
        jsr hroom
        lda padn
}
        lsr
        bcc ep2
        lda #$24
        jsr emit
        lda #$02
        jsr emit
        dec padn
        dec padn
        dec padn
ep2     lda padn
        lsr
        tay
        beq +
-       lda #$ea
        jsr emit
        dey
        bne -
+       rts

!ifdef BANKED {
; hroom (bank-switched games: DRAW goes in the free ends of the picture
; pages, $xxd0-$xxff): before padding of padn cycles, go on in the next
; page's piece with a JMP (3 of the cycles) when this piece is running out.
; Needed here: the padding, the next write (6 bytes) and room for a JMP at
; the next padding (3); preferred: 8 more, so a padding of 4 cycles (no
; JMP: 1 cycle would be left over) can wait for the next one.
hroom   lda padn                 ; padding bytes: odd = BIT zp (2) + NOPs
        lsr
        bcc +
        adc #0                   ; (n-3)/2 NOPs + 2 = (n+1)/2 = n/2 + 1
+       clc
        adc #9                   ; + next write + JMP
        sta hneed
        clc
        adc eptr                 ; still fits with 8 to spare?
        bcs +
        adc #8
        bcc hr_x
        lda padn                 ; not by 8: go now if the padding allows
        cmp #3
        bcc hr_x
        cmp #4
        beq hr_x
        bne hr_go
+       lda padn                 ; doesn't fit at all: go now regardless
hr_go   jsr hjump
        lda padn
        sec
        sbc #3
        bcs +
        lda #0                   ; (padding under 3: up to 3 cycles late)
+       cmp #1
        bne +
        lda #0                   ; (padding of 4: 1 cycle early)
+       sta padn
hr_x    rts
hjump   ldy eptr+1               ; JMP to the next page's piece (keeps X)
        iny
        sty hpage
        lda #$4c
        jsr emit
        lda #HOLE
        jsr emit
        lda hpage
        jsr emit
        lda #HOLE
        sta eptr
        lda hpage
        sta eptr+1
        rts
hneed   !byte 0
hpage   !byte 0
}

emitd020
        jsr emit
        lda #$20
        jsr emit
        lda #$d0
emit    sty ysave
        ldy #0
        sta (eptr),y
        inc eptr
        bne +
        inc eptr+1
+       ldy ysave
        rts
