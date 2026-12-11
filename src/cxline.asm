; C64U 2600 LOADER - collisions in a skipped picture
; by Chris Kewl

; cxline (nextline, in a picture that isn't drawn; collision games only).
; The C64 shows at most 50 pictures a second and a 60 Hz game makes 60, so
; some pictures are always skipped. Their collisions used to be each line's
; result from the last drawn picture: a moving ball hit what was there up
; to 3 frames before, and Strike Zone knocked down other pins than a 2600
; does. Now a skipped picture records its writes like a drawn one, and here
; each visible line is worked out again unless it is unchanged since it was
; last drawn (the fingerprint, as finalize). A changed line is replayed with
; only the players drawn: every collision the renderer detects is a player
; pixel against the playfield, the ball or a missile (pxcol). The fingerprint
; and the line's collisions aren't stored: they belong to the drawn picture.
; (+1: zero page, though render.asm defines these later)
; CXMIX: render.asm's MIXA (this file can come before it: same mix)
!macro CXMIX {
        eor+1 h0
        tay
        lda PEAR,y
        sta+1 h0
        adc+1 h1
        sta+1 h1
        eor+1 h2
        sta+1 h2
}

cxline  lda #0
        sta cxl
        lda+1 fline                ; drow = fline - TOPLINE
        sec
        sbc #<TOPLINE
        tax
        lda+1 fline+1
        sbc #>TOPLINE
        bne cx_appj              ; not a visible line: just the writes
        cpx #192
        bcc +
cx_appj jmp cx_app
+       stx+1 drow
        clc                      ; fingerprint (as finalize's pass 1)
        lda+1 zh0
        sta+1 h0
        lda+1 zh1
        sta+1 h1
        lda+1 zh2
        sta+1 h2
        lda #0
        sta+1 kk2
        sta+1 hmf
        ldx #0
-       cpx+1 evn
        beq +
        lda EVX,x
        +CXMIX
        ldy EVR,x
        lda touch,y
        ora+1 kk2
        sta+1 kk2
        cpy #HMOVE_
        bne ++
        inc+1 hmf
++      tya
        +CXMIX
        lda EVV,x
        +CXMIX
        inx
        jmp -
+       jsr objmix
        ldy+1 drow
        lda+1 h0
        cmp HS0,y
        bne cx_chg
        lda+1 h1
        cmp HS1,y
        bne cx_chg
        lda+1 h2
        cmp HS2,y
        bne cx_chg
        lda CXLN,y               ; unchanged since drawn: same collisions
        sta cxl
cx_app  lda #0                   ; the writes only
        sta+1 ri
-       ldx+1 ri
        cpx+1 evn
        beq cx_end
        lda EVX,x
        sta+1 rxb
        lda EVR,x
        sta+1 rr_
        lda EVV,x
        sta+1 rv
        jsr apply
        inc+1 ri
        jmp -
cx_chg  lda #0                   ; changed: replay, players up to each write
        sta+1 rcur
        sta+1 hmb
        sta+1 ri
-       ldx+1 ri
        cpx+1 evn
        beq +++
        lda EVX,x
        sta+1 rxb
        lda EVR,x
        sta+1 rr_
        lda EVV,x
        sta+1 rv
        lda+1 rxb                  ; up to x = clamp(rxb - 68, 0, 160)
        sec
        sbc #68
        bcs +
        lda #0
+       cmp #160
        bcc +
        lda #160
+       cmp+1 rcur
        beq ++
        bcc ++
        sta+1 sx1
        lda+1 rcur
        sta+1 sx0
        lda+1 sx1
        sta+1 rcur
        jsr cxcomp
++      jsr apply
        inc+1 ri
        jmp -
+++     lda+1 rcur
        cmp #160
        bcs cx_end
        sta+1 sx0
        lda #160
        sta+1 sx1
        jsr cxcomp
cx_end  lda cxl
        ora cxlat
        sta cxlat
        inc+1 fline
        bne +
        inc+1 fline+1
+       rts

; cxcomp: the players only, pixels sx0 .. sx1-1 (as compose; LBUF is scratch)
cxcomp  lda RREG+VBLANK_
        and #2
        bne +                    ; blanked: nothing drawn, no collisions
        jsr draw_p1
        jmp draw_p0
+       rts
