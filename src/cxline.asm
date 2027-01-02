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
cxline  lda #0
        sta cxl
!ifdef CXALL {
        jsr obmclr
}
        lda fline                ; drow = fline - TOPLINE
        sec
        sbc #<TOPLINE
        tax
        lda fline+1
        sbc #>TOPLINE
        bne cx_appj              ; not a visible line: just the writes
        cpx #192
        bcc +
cx_appj jmp cx_app
+       stx drow
!ifndef CXALL {                  ; (with it missiles and the ball count too)
        lda gn0                  ; no player graphics all line: no collisions
        ora gn0+1                ; (every one the renderer detects is a
        ora go0                  ; player pixel), just the writes
        ora go0+1
        bne cx_fp
        ldx #0
-       cpx evn
        beq cx_appj
        lda EVR,x
        cmp #GRP0_
        beq cx_fp
        cmp #GRP1_
        beq cx_fp
        inx
        bne -
}
!ifdef CXALL {
        jsr cxnow                ; anything that may show in this line, now or after
        ldx #0                   ; a write in it
-       cpx evn
        beq +
        ldy EVR,x
        lda cxob,y
        ora cxvis
        sta cxvis
        inx
        bne -
+       bit cxvis
        bvs +                    ; (VBLANK written)
        lda RREG+VBLANK_
        and #2
        bne cx_appj              ; blanked
+       lda cxlat
        sta cxk1
        lda cxlat2
        sta cxk2
        jsr cxposs               ; can it make a pair that isn't known yet?
        bmi cx_appj              ; no: just the writes
}
cx_fp   jsr p1scan               ; the fingerprint (as finalize's pass 1)
        ldy drow
        lda h0
        cmp HS0,y
        bne cx_chg
        lda h1
        cmp HS1,y
        bne cx_chg
        lda h2
        cmp HS2,y
        bne cx_chg
        lda CXLN,y               ; unchanged since drawn: same collisions
        sta cxl
!ifdef CXALL {
        lda CXLN2,y
        sta cxl2
}
cx_app  lda #0                   ; the writes only
        sta ri
-       ldx ri
        cpx evn
        beq cx_end
        lda EVX,x
        sta rxb
        lda EVR,x
        sta rr_
        lda EVV,x
        sta rv
        jsr apply
        inc ri
        jmp -
cx_chg  lda #0                   ; changed: replay, players up to each write
        sta rcur
        sta hmb
        sta ri
-       ldx ri
        cpx evn
        beq +++
        lda EVX,x
        sta rxb
        lda EVR,x
        sta rr_
        lda EVV,x
        sta rv
!ifdef CXALL {
        ldy rr_                  ; a color, a motion...: the objects stay as they
        lda cxbrk,y              ; are, no need to stop here
        beq ++
}
        lda rxb                  ; up to x = clamp(rxb - 68, 0, 160)
        sec
        sbc #68
        bcs +
        lda #0
+       cmp #160
        bcc +
        lda #160
+       cmp rcur
        beq ++
        bcc ++
        sta sx1
        lda rcur
        sta sx0
        lda sx1
        sta rcur
        jsr cxcomp
++      jsr apply
        inc ri
        jmp -
+++     lda rcur
        cmp #160
        bcs cx_end
        sta sx0
        lda #160
        sta sx1
        jsr cxcomp
cx_end  lda cxl
        ora cxlat
        sta cxlat
!ifdef CXALL {
        lda cxl2
        ora cxlat2
        sta cxlat2
}
        inc fline
        bne +
        inc fline+1
+       rts

; cxcomp: the players only, pixels sx0 .. sx1-1 (as compose; LBUF is scratch)
cxcomp  lda RREG+VBLANK_
        and #2
        bne +                    ; blanked: nothing drawn, no collisions
!ifdef CXALL {
        lda cxl                  ; anything new to find?
        ora cxlat
        sta cxk1
        lda cxl2
        ora cxlat2
        sta cxk2
        jsr cxneed
        tax
        bmi +
        sta cxoff
        inc cxskp
        jsr draw_ball
        jsr draw_m1
        jsr draw_m0
        jsr draw_p1
        jsr draw_p0
        dec cxskp
        rts
} else {
        jsr draw_p1
        jmp draw_p0
}
+       rts
!ifdef CXALL {
; writes that change where an object shows, or whether: VBLANK, NUSIZ0/1, CTRLPF, REFP0/1,
; PF0-PF2, RESxx, GRP0/1, ENAxx, VDELxx, RESMPx, HMOVE (and VSYNC)
cxbrk   !byte 1, 1, 0, 0, 1, 1, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1
        !byte 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1
        !byte 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0
        !fill 16, 0
; what a write can make show: cxvis bits; 64 VBLANK
cxob    !byte 0, 64, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 32, 32, 32
        !byte 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 28, 1, 2, 4
        !byte 0, 0, 0, 0, 0, 8, 16, 4, 1, 2, 0, 0, 0, 0, 0, 0
        !fill 16, 0
}
