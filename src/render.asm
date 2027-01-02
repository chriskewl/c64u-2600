; C64U 2600 LOADER - TIA line renderer
; by Chris Kewl
;
; The runtime collects each 2600 line's TIA writes (effective pixel,
; register, value). When the line ends, 'finalize' replays them:
;  - every line updates the TIA state (positions, graphics, colors)
;  - visible lines (TOPLINE .. TOPLINE+191 of the frame) are drawn into
;    LBUF (80 bytes, 2 pixels per byte as C64 color nibbles, left pixel
;    in the low nibble) and copied into the picture tables IMG, unless
;    a running fingerprint of everything that shaped the line says it
;    is the same as last frame.
; Must match tia.py.

; MIXA: fingerprint h = mix(h, A) (table-driven, inline). Clobbers A, Y.
; The carry chain is part of the fingerprint: pass 1 starts with CLC.
; (cxline.asm has a copy, CXMIX: change both.)
!macro MIXA {
        eor h0
        tay
        lda PEAR,y
        sta h0
        adc h1
        sta h1
        eor h2
        sta h2
}

EVX     = $0200          ; per-line write list: x + 68 (delay included)
EVR     = $0240          ; register
EVV     = $0280          ; value
LBUF    = $02c0          ; 80 bytes
HS0     = $0400          ; line fingerprints (3 x 192)
HS1     = $04c0
HS2     = $0580
RREG    = $06c0          ; TIA registers as last written (64)
MAXEV   = 63

; zero page: renderzp.asm, sourced first by whatever sources this file
; (so code before it, such as cxline.asm in the resident helpers, gets
; zero-page addressing: ACME makes a label used before it's defined 16-bit)
pfdt    = $0780          ; playfield fill / map scratch (absolute)
mkx     = $0781
mke     = $0782
pfdl    = $0783
pfdr    = $0784
pfb1    = $0785
pfe     = $0786
rskip   = $0787          ; $80: this 2600 frame's picture is skipped (set by frame_hook)
trapc   = $0788          ; border color: 0, or 2 (red) after a runtime trap
TVV     = $0790          ; 5 bytes: vtrack's (vtrack.asm)
PFB     = $0700          ; 40 bytes: playfield block on ($ff) / off (0)
WREG    = $0740          ; 64 bytes: last value written to each TIA register

; register numbers
VSYNC_  = 0
VBLANK_ = 1
NUSIZ0_ = 4
NUSIZ1_ = 5
COLUP0_ = 6
COLUP1_ = 7
COLUPF_ = 8
COLUBK_ = 9
CTRLPF_ = 10
REFP0_  = 11
REFP1_  = 12
PF0_    = 13
PF1_    = 14
PF2_    = 15
RESP0_  = 16
RESP1_  = 17
RESM0_  = 18
RESM1_  = 19
RESBL_  = 20
GRP0_   = 27
GRP1_   = 28
ENAM0_  = 29
ENAM1_  = 30
ENABL_  = 31
HMP0_   = 32
HMP1_   = 33
HMM0_   = 34
HMM1_   = 35
HMBL_   = 36
VDELP0_ = 37
VDELP1_ = 38
VDELBL_ = 39
RESMP0_ = 40
RESMP1_ = 41
HMOVE_  = 42
HMCLR_  = 43

; ------------------------------------------------------------------
; rinit: clear the TIA state
rinit   lda #0
        ldx #63
-       sta RREG,x
        sta WREG,x               ; last value written (runtime's write filter)
        dex
        bpl -
        ldx #(hst-evn)
-       sta evn,x
        dex
        bpl -
        lda #$80                 ; no frame yet: nothing visible
        sta fline+1
        lda #$0f                 ; whole playfield map
        sta pfdirty
        lda #0
        sta trapc
        lda #0                   ; draw every frame until told otherwise
        sta rskip
        lda #0                   ; the all-zero state hashes to 0
        sta zh0
        sta zh1
        sta zh2
        ldx #0
        lda #0
-       sta HS0,x
        sta HS0+256,x
        sta HS0+512,x
        inx
        bne -
        rts

; ------------------------------------------------------------------
; add_event: register in wreg, value in tval, cycle in pos
add_event
!ifndef COLL {                   ; (collision games record skipped frames
        lda rskip                ; too: cxline works the collisions out)
        beq +
        jmp ev_now
+
}
        ldx evn
        cpx #MAXEV
        bcs +
        ldy pos
        lda mul3,y
        ldy wreg
        clc
        adc delay,y
        sta EVX,x
        tya
        sta EVR,x
        lda tval
        sta EVV,x
        inc evn
+       rts

; nextline: finish the line, start the next. Keeps X and Y.
nextline
        stx nxs
        sty nys
        lda rskip                ; picture skipped this frame: the writes
        beq +                    ; were applied as they happened (or, in a
!ifdef COLL {                    ; collision game, are replayed now)
        jsr cxline               ; (collisions: the line's events, cxline.asm)
        jmp ++
}
        inc fline
        bne ++
        inc fline+1
        jmp ++
+       jsr finalize
++      lda #0
        sta evn
        inc line
        bne +
        inc line+1
        bne +
        inc line+2
        jsr rebase               ; (the clock: resident.asm)
+       ldx nxs
        ldy nys
        rts

; ------------------------------------------------------------------
finalize
        lda #0
        sta vis
        sta cxl
!ifdef CXALL {
        jsr obmclr
}
        lda fline                ; drow = fline - TOPLINE (16-bit: PAL
        sec                      ; pictures run past frame line 255)
        sbc #<TOPLINE
        tax
        lda fline+1
        sbc #>TOPLINE
        bne fz_repj              ; before TOPLINE (negative) or far below
        txa
        cmp #192
        bcc +
fz_repj jmp fz_rep
+       sta drow
        inc vis
        jsr p1scan               ; pass 1: the fingerprint
        lda #0
        sta chg
        ldy drow
        lda h0
        cmp HS0,y
        beq +
        inc chg
        sta HS0,y
+       lda h1
        cmp HS1,y
        beq +
        inc chg
        sta HS1,y
+       lda h2
        cmp HS2,y
        beq fz_rep
        inc chg
        sta HS2,y
fz_rep  ; pass 2: replay (and draw if visible and changed)
        lda #0
        sta rcur
        sta hmb
        sta ri
        lda vis                  ; draw only visible, changed lines
        beq fz_fast
        lda chg
        bne fz_loop
fz_fast ldx ri                   ; nothing to draw: just apply the writes
        cpx evn
        beq fz_end
        lda EVX,x
        sta rxb
        lda EVR,x
        sta rr_
        lda EVV,x
        sta rv
        jsr apply
        inc ri
        jmp fz_fast
fz_loop ldx ri
        cpx evn
        beq fz_end
        lda EVX,x
        sta rxb
        lda EVR,x
        sta rr_
        lda EVV,x
        sta rv
        ; draw up to this write's pixel: x = clamp(rxb - 68, 0, 160)
        lda rxb
        sec
        sbc #68
        bcs +
        lda #0
+       cmp #160
        bcc +
        lda #160
+       cmp rcur
        beq fz_apply
        bcc fz_apply
        sta sx1
        lda rcur
        sta sx0
        lda sx1
        sta rcur
        jsr compose
fz_apply
        jsr apply
        inc ri
        jmp fz_loop
fz_end  lda vis
        beq +
        lda chg
        beq +
        lda rcur
        cmp #160
        bcs ++
        sta sx0
        lda #160
        sta sx1
        jsr compose
++      ldy drow
        jsr pack
!ifdef COLL {
        ldy drow                 ; this line's collisions, for the frames
        lda cxl                  ; that don't draw it again
        sta CXLN,y
!ifdef CXALL {
        lda cxl2
        sta CXLN2,y
}
        jmp fz_lat
}
+
!ifdef COLL {
        lda vis                  ; visible, unchanged: same collisions
        beq +
        ldy drow
        lda CXLN,y
        sta cxl
!ifdef CXALL {
        lda CXLN2,y
        sta cxl2
}
fz_lat  lda cxl
        ora cxlat
        sta cxlat
!ifdef CXALL {
        lda cxl2
        ora cxlat2
        sta cxlat2
}
}
+       inc fline
        bne +
        inc fline+1
+       rts

; p1scan: a visible line's fingerprint (h): the state at its start, its
; writes, and the objects that can show on it (objmix). cxline uses it too.
; The carry chain is part of the fingerprint.
p1scan  clc
        lda zh0
        sta h0
        lda zh1
        sta h1
        lda zh2
        sta h2
        lda #0
        sta kk2                  ; objects a write in the line makes show
        sta hmf                  ; HMOVE in this line
        sta tor                  ; graphics values written (vtrack)
        sta tor+1
        sta tor+2
        sta tw
        ldx #0
p1_ev   cpx evn
        beq p1_end
        lda EVX,x
        +MIXA
        ldy EVR,x
        lda touch,y
        beq +
        jsr vtrack
+       lda EVV,x                ; the value, mixed with its register
        eor PEAR,y
        +MIXA
        inx
        jmp p1_ev
; which objects the writes can make show: a player with its vertical delay
; off shows a nonzero GRP value; with it on, its delayed latch is copied
; from the new one by the other player's GRP write (the ball: ENABL, GRP1)
p1_end  lda tw
        beq p1_om                ; no graphics writes
        lda RREG+VDELP0_
        lsr
        bcs +
        lda tor
        bne p1_p0
        beq p1_q1
+       lda tw
        and #2
        beq p1_q1
        lda gn0
        ora tor
        beq p1_q1
p1_p0   lda #$01
        ora kk2
        sta kk2
p1_q1   lda RREG+VDELP1_
        lsr
        bcs +
        lda tor+1
        bne p1_p1
        beq p1_qb
+       lda tw
        and #1
        beq p1_qb
        lda gn0+1
        ora tor+1
        beq p1_qb
p1_p1   lda #$02
        ora kk2
        sta kk2
p1_qb   lda RREG+VDELBL_
        lsr
        bcs +
        lda tor+2
        and #2
        bne p1_pb
        beq p1_om
+       lda tw
        and #2
        beq p1_om
        lda enn
        ora tor+2
        and #2
        beq p1_om
p1_pb   lda #$10
        ora kk2
        sta kk2
p1_om   jmp objmix

!ifdef BANKED {
        !source "vtrack.asm"     ; (single-bank games: at $2100, room there)
}

; objmix: fingerprint the objects that can show on this line: P0, P1
; (graphic at line start nonzero, or a write in the line that can change
; that), missiles and ball (enabled, or written): their position, the
; graphic shown (both latches if a write may switch them), and with an
; HMOVE in the line their motion register. Objects that can't show don't
; count: their position or motion changing doesn't change the line.
objmix  ldx #0                   ; players
om_p    lda RREG+VDELP0_,x
        lsr
        lda gn0,x
        bcc +
        lda go0,x
+       sta omg                  ; the graphic shown
        bne +
        lda kk2
        and objbit,x
        beq om_pn
+       lda posp0,x
        +MIXA
        lda kk2
        and objbit,x
        beq +
        lda gn0,x                ; written: both latches
        +MIXA
        lda go0,x
        +MIXA
        jmp ++
+       lda omg
        +MIXA
++      lda hmf
        beq om_pn
        lda RREG+HMP0_,x
        +MIXA
om_pn   inx
        cpx #2
        bcs +
        jmp om_p
+
        ldx #0                   ; missiles
-       lda RREG+ENAM0_,x
        and #2
        bne +
        lda kk2
        and objbit+2,x
        beq om_mn
+       lda posm0,x
        +MIXA
        lda hmf
        beq om_mn
        lda RREG+HMM0_,x
        +MIXA
om_mn   inx
        cpx #2
        bne -
        lda enn                  ; ball
        ora eno
        and #2
        bne +
        lda kk2
        and #$10
        beq ++
+       lda posb                 ; (the ball is rare: mixa, smaller)
        jsr mixa
        lda enn
        jsr mixa
        lda eno
        jsr mixa
        lda hmf
        beq ++
        lda RREG+HMBL_
mixa    +MIXA
++      rts
omg     !byte 0

objbit  !byte $01, $02, $04, $08
; touch: the writes vtrack looks at: 1 GRP0, 2 GRP1, 3 ENABL, 4-6
; VDELP0/VDELP1/VDELBL, 7 HMOVE, $80 + object bit: enable (ENAM0/1, when
; the value enables), $40 + object bit: missile lock (RESMP0/1).
; Moves, sizes and colors don't: an object that isn't shown stays unseen.
touch   !byte 0,0,0,0, 0,0, 0,0,0,0, 0, 0,0, 0,0,0
        !byte 0,0,0,0,0, 0,0,0,0,0,0, 1, 2, $84, $88, 3
        !byte 0,0,0,0,0, 4, 5, 6, $44, $48, 7, 0, 0
        !fill 19, 0




; ------------------------------------------------------------------
; zupd: hash variable zidx changed from zold to A (A, X, Y kept? no: X kept)
zupd    stx zx
        pha
        ldx zidx
        lda zon,x
        beq +++
        lda zoff,x
        clc
        adc zold
        tax
        lda ZT0,x
        eor zh0
        sta zh0
        lda ZT1,x
        eor zh1
        sta zh1
        lda ZT2,x
        eor zh2
        sta zh2
        pla
        pha
        ldx zidx
        clc
        adc zoff,x
        tax
        lda ZT0,x
        eor zh0
        sta zh0
        lda ZT1,x
        eor zh1
        sta zh1
        lda ZT2,x
        eor zh2
        sta zh2
+++     pla
        ldx zx
        rts

; ------------------------------------------------------------------
; apply one write (rr_, rv, rxb) to the TIA state
apply   ldx rr_                  ; dispatch on the register (constant time)
        lda aphi,x
        pha
        lda aplo,x
        pha
        rts
ap_vs
        lda rv                   ; VSYNC switched on: new frame
        and #2
        beq ap_stj
        lda RREG
        and #2
        bne ap_stj
        lda rv
        sta RREG
        lda #$ff                 ; this line is frame line 0 (fline becomes 1 after it)
        sta fline
        sta fline+1
        inc fline
        inc fline+1
        jmp frame_hook           ; defined by the program (pacing, test stop)
ap_stj  jmp ap_st
ap_g0
        lda rv
        sta gn0
        lda gn1
        sta go1
        jmp ap_st
ap_g1
        lda rv
        sta gn1
        lda gn0
        sta go0
        lda enn
        sta eno
        jmp ap_st
ap_en
        lda rv
        sta enn
        jmp ap_st
ap_res
        lda rxb                  ; x = rxb - 68
        cmp #68
        bcs +
        lda hbpos-RESP0_,x       ; written during HBLANK
        jmp ++
+       clc
        adc resoff-RESP0_,x      ; x + offset (rxb - 68 + off)
        sec
        sbc #68
        cmp #160
        bcc ++
        sbc #160
++      pha
        txa
        sec
        sbc #RESP0_
        tax
        pla
        sta posp0,x              ; (an object's position or latch)
        jmp ap_st
ap_hm
        ldx #0
-       lda RREG+HMP0_,x
        lsr
        lsr
        lsr
        lsr
        beq ap_hmn               ; (doesn't move)
        cmp #8
        bcc +
        ora #$f0                 ; negative
+       sta gtmp                 ; pos - hm (mod 160), hm = -8..7
        cmp #0                   ; (the flags are cmp #8's: left past column 0
        bmi +                    ; came back at 95, not 159)
        lda posp0,x              ; hm >= 0: move left
        sec
        sbc gtmp
        bcs ++
        adc #160
        jmp ++
+       lda #0                   ; hm < 0: move right by -hm
        sec
        sbc gtmp
        clc
        adc posp0,x
        cmp #160
        bcc ++
        sbc #160
++      sta posp0,x
ap_hmn  inx
        cpx #5
        bne -
        lda rxb
        cmp #68
        bcs ap_st
        lda #1
        sta hmb
        jmp ap_st
ap_hc
        ldx #HMP0_
-       lda RREG,x
        beq +
        sta zold
        stx zidx
        lda #0
        sta RREG,x
        jsr zupd
+       inx
        cpx #HMBL_+1
        bne -
        jmp ap_st
ap_rmp  lda rv                   ; lock missile to the player's middle
        and #2
        beq ap_st
        lda RREG+NUSIZ0_-RESMP0_,x
        and #7
        tay
        lda pwid,y               ; 4 * width
        asl
        asl
        clc
        adc posp0-RESMP0_,x
        cmp #160
        bcc +
        sbc #160
+       pha
        txa
        sec
        sbc #RESMP0_-(posm0-posp0)
        tax
        pla
        sta posp0,x              ; (an object's position or latch)
ap_st   ldx rr_
        lda rv
        cmp RREG,x
        beq ++
        ldy RREG,x               ; Y = old value
        sta RREG,x
!ifndef COLL {                   ; (collision games keep it: cxline needs it)
        lda rskip                ; skipped frame: the hash is rebuilt later
        bne +
}
        lda zon,x                ; part of the state hash?
        beq +
        stx zidx
        tya                      ; zh ^= Z(reg, old) ^ Z(reg, new)
        clc
        adc zoff,x
        tay
        lda rv
        clc
        adc zoff,x
        tax
        lda ZT0,y
        eor ZT0,x
        eor zh0
        sta zh0
        lda ZT1,y
        eor ZT1,x
        eor zh1
        sta zh1
        lda ZT2,y
        eor ZT2,x
        eor zh2
        sta zh2
        ldx zidx
+       lda pfdbit,x             ; playfield map: mark the changed part
        ora pfdirty
        sta pfdirty
++      rts

hbpos   !byte 3, 3, 2, 2, 2       ; RESP0 RESP1 RESM0 RESM1 RESBL in HBLANK
resoff  !byte 5, 5, 4, 4, 4

; zrecalc: rebuild the state hash zh from RREG (when drawing resumes after
; skipped frames). zh = XOR over hashed registers of Z(reg,val) ^ Z(reg,0),
; the same value the incremental updates keep.
zrecalc lda #0
        sta zh0
        sta zh1
        sta zh2
        ldx #0
-       lda zon,x
        beq +
        lda RREG,x
        beq +
        stx zidx
        lda zoff,x               ; Y = index of (reg, 0), X = (reg, val)
        tay
        clc
        adc RREG,x
        tax
        lda ZT0,y
        eor ZT0,x
        eor zh0
        sta zh0
        lda ZT1,y
        eor ZT1,x
        eor zh1
        sta zh1
        lda ZT2,y
        eor ZT2,x
        eor zh2
        sta zh2
        ldx zidx
+       inx
        cpx #64
        bne -
        rts

; ev_now: apply the write in wreg/tval at once (skipped frames)
; X and Y are kept by the callers (iowrite/iow save them)
ev_now  ldy wreg
        sty rr_
        lda tval
        sta rv
        ldx pos
        lda mul3,x
        clc
        adc delay,y
        sta rxb
        jmp apply

; ------------------------------------------------------------------
; compose: draw pixels sx0 .. sx1-1 into LBUF with the current state
compose lda RREG+VBLANK_
        and #2
        beq +
        lda sx0
        sta fa
        lda sx1
        sta fb
        lda #0
        jmp fill                 ; blanked: black
+
!ifdef CXALL {
        lda cxl                  ; (not cxlat: cxl is kept for frames that
        sta cxk1                 ; don't draw this line again)
        lda cxl2
        sta cxk2
        jsr cxneed
        sta cxoff
}
        lda RREG+COLUBK_
        lsr
        sta bki
        tax
        lda C64COL,x
        sta bkc
        lda RREG+CTRLPF_
        and #4
        bne cp_prio
        jsr pffill               ; background and playfield
        jsr draw_ball
        jsr draw_m1
        jsr draw_p1
        jsr draw_m0
        jsr draw_p0
        jmp cp_hmb
cp_prio lda sx0
        sta fa
        lda sx1
        sta fb
        lda bkc
        jsr fill
        jsr draw_m1
        jsr draw_p1
        jsr draw_m0
        jsr draw_p0
        jsr pfover
        jsr draw_ball
cp_hmb  lda hmb                  ; HMOVE bar: first 8 pixels black
        beq +
        lda sx0
        cmp #8
        bcs +
        sta fa
        lda sx1
        cmp #8
        bcc ++
        lda #8
++      sta fb
        lda #0
        jsr fill
+       rts

; pffill: background / playfield, whole 4-pixel blocks two bytes at a time
pffill  lda pfdirty                ; playfield block map up to date?
        beq +
        jsr mkpfb
+       lda bkc                  ; pair colors
        tax
        ora shl4,x
        sta bkcc
        jsr pfcolor_l
        tax
        ora shl4,x
        sta pfccl
        jsr pfcolor_r
        tax
        ora shl4,x
        sta pfccr
        eor bkcc                 ; color select masks: bkcc ^ (map & diff)
        sta pfdr
        lda pfccl
        eor bkcc
        sta pfdl
        lda sx0                  ; blocks touched: b0 .. b1-1
        lsr
        lsr
        sta pfb
        lda sx1
        clc
        adc #3
        lsr
        lsr
        sta pfb1
        lda sx0                  ; partial first block
        and #3
        beq +
        lda pfb
        jsr pfpart
        inc pfb
+       lda sx1                  ; partial last block
        and #3
        beq +
        lda pfb1
        sec
        sbc #1
        cmp pfb
        bcc +
        sta pfb1
        jsr pfpart
+       ldx pfb                  ; whole blocks, left half
        lda pfb1
        cmp #20
        bcc +
        lda #20
+       sta pfe
-       cpx pfe
        bcs +
        lda PFB,x
        and pfdl
        eor bkcc
        ldy dbl,x
        sta LBUF,y
        sta LBUF+1,y
        inx
        bne -
+                                ; whole blocks, right half
-       cpx pfb1
        bcs pf_done
        lda PFB,x
        and pfdr
        eor bkcc
        ldy dbl,x
        sta LBUF,y
        sta LBUF+1,y
        inx
        bne -
pf_done rts

; pfpart: block A clipped to the segment sx0..sx1, pixel by pixel
pfpart  sta pfn
        asl
        asl
        cmp sx0
        bcs +
        lda sx0
+       sta fa
        lda pfn
        asl
        asl
        clc
        adc #4
        cmp sx1
        bcc +
        lda sx1
+       sta fb
        ldx pfn
        lda PFB,x
        beq +
        jsr pfcolor
        jmp fill
+       lda bkc
        jmp fill

; mkpfb: rebuild the 40-block playfield map from PF0-PF2 and CTRLPF
; mkpfb: update the playfield block map PFB (40 blocks, $ff on / 0 off) for
; the registers marked in pfdirty: 1 PF0, 2 PF1, 4 PF2, 8 CTRLPF (mirror only)
mkpfb   lda pfdirty
        ldx #0
        stx pfdirty
        sta pfdt
        lsr
        bcc mk_1
        lda RREG+PF0_            ; PF0 bits 4-7: blocks 0-3
        lsr
        lsr
        lsr
        lsr
        ldy #0
        lsr
        bcc +
        dey
+       sty PFB+0
        ldy #0
        lsr
        bcc +
        dey
+       sty PFB+1
        ldy #0
        lsr
        bcc +
        dey
+       sty PFB+2
        ldy #0
        lsr
        bcc +
        dey
+       sty PFB+3
mk_1    lda pfdt
        and #2
        beq mk_2
        lda RREG+PF1_            ; PF1 bits 7-0: blocks 4-11
        ldy #0
        asl
        bcc +
        dey
+       sty PFB+4
        ldy #0
        asl
        bcc +
        dey
+       sty PFB+5
        ldy #0
        asl
        bcc +
        dey
+       sty PFB+6
        ldy #0
        asl
        bcc +
        dey
+       sty PFB+7
        ldy #0
        asl
        bcc +
        dey
+       sty PFB+8
        ldy #0
        asl
        bcc +
        dey
+       sty PFB+9
        ldy #0
        asl
        bcc +
        dey
+       sty PFB+10
        ldy #0
        asl
        bcc +
        dey
+       sty PFB+11
mk_2    lda pfdt
        and #4
        beq mk_m
        lda RREG+PF2_            ; PF2 bits 0-7: blocks 12-19
        ldy #0
        lsr
        bcc +
        dey
+       sty PFB+12
        ldy #0
        lsr
        bcc +
        dey
+       sty PFB+13
        ldy #0
        lsr
        bcc +
        dey
+       sty PFB+14
        ldy #0
        lsr
        bcc +
        dey
+       sty PFB+15
        ldy #0
        lsr
        bcc +
        dey
+       sty PFB+16
        ldy #0
        lsr
        bcc +
        dey
+       sty PFB+17
        ldy #0
        lsr
        bcc +
        dey
+       sty PFB+18
        ldy #0
        lsr
        bcc +
        dey
+       sty PFB+19
mk_m    ldx pfdt                 ; right half: copy the changed span
        lda mklo,x
        sta mkx
        lda mkhi,x
        sta mke
        ldx mkx
        lda RREG+CTRLPF_
        lsr
        bcs mk_r
-       lda PFB,x                ; repeated
        sta PFB+20,x
        inx
        cpx mke
        bne -
        rts
mk_r                             ; reflected: block 20+i = block 19-i
-       ldy mkrev,x
        lda PFB,x
        sta PFB,y
        inx
        cpx mke
        bne -
        rts

pfcolor_l
        lda RREG+CTRLPF_
        and #6                   ; score mode only counts without priority
        cmp #2
        bne +
        ldx #COLUP0_
        jmp ++
pfcolor_r
        lda RREG+CTRLPF_
        and #6                   ; score mode only counts without priority
        cmp #2
        bne +
        ldx #COLUP1_
        jmp ++
+       ldx #COLUPF_
++      lda RREG,x
        lsr
        tax
        jmp fgx

; pfover: playfield blocks that are on, drawn over the objects
pfover  lda sx0
        lsr
        lsr
        sta pfn
-       lda pfn
        asl
        asl
        cmp sx1
        bcs +
        cmp sx0
        bcs ++
        lda sx0
++      sta fa
        lda pfn
        asl
        asl
        clc
        adc #4
        cmp sx1
        bcc ++
        lda sx1
++      sta fb
        jsr pfon
        beq ++
        jsr pfcolor
        jsr fill
++      inc pfn
        jmp -
+       rts

; pfon: Z clear if playfield block pfn (0..39) is on
pfon    ldx pfn
        cpx #20
        bcc +
        lda RREG+CTRLPF_
        lsr
        txa
        bcc ++
        eor #$ff                 ; reflected: 39 - pfn
        adc #39                  ; (carry set: 39 - pfn = 40 + ~pfn... )
        jmp +++
++      sec
        sbc #20
+++     tax
+       ldy pfreg,x
        lda RREG,y
        and pfmask,x
        rts

; pfcolor: A = C64 color for playfield block pfn
pfcolor lda RREG+CTRLPF_
        and #6                   ; score mode only counts without priority
        cmp #2
        bne +
        ldx #COLUP0_             ; score mode
        lda pfn
        cmp #20
        bcc ++
        ldx #COLUP1_
        jmp ++
+       ldx #COLUPF_
++      lda RREG,x
        lsr
        tax
        jmp fgx

; fgx/fgy: C64 color for 2600 color index X/Y; if it lands on the background's
; C64 color but is a different 2600 color, use the next-best (C64ALT)
fgx     lda C64COL,x
        cmp bkc
        bne +
        cpx bki
        beq +
        lda C64ALT,x
+       rts
fgy     lda C64COL,y
        cmp bkc
        bne +
        cpy bki
        beq +
        lda C64ALT,y
+       rts

pfreg   !byte PF0_, PF0_, PF0_, PF0_
        !byte PF1_, PF1_, PF1_, PF1_, PF1_, PF1_, PF1_, PF1_
        !byte PF2_, PF2_, PF2_, PF2_, PF2_, PF2_, PF2_, PF2_
pfmask  !byte $10, $20, $40, $80
        !byte $80, $40, $20, $10, $08, $04, $02, $01
        !byte $01, $02, $04, $08, $10, $20, $40, $80

; fill: pixels fa .. fb-1 with color A
fill    sta cl
        tax
        lda shl4,x
        sta ch
        ora cl
        sta cc
        lda fa
        cmp fb
        bcs fl_x
        lsr
        tay
        bcc fl_pair
        lda LBUF,y               ; odd start: high nibble
        and #$0f
        ora ch
        sta LBUF,y
        iny
        inc fa
fl_pair lda fa                   ; whole pairs
-       clc
        adc #2
        cmp fb
        beq +
        bcs fl_end
+       sta fa
        lda cc
        sta LBUF,y
        iny
        lda fa
        jmp -
fl_end  lda fa
        cmp fb
        bcs fl_x
        lda LBUF,y               ; one pixel left: low nibble
        and #$f0
        ora cl
        sta LBUF,y
fl_x    rts

; plot: pixel A (0..159) with color obc, if inside the segment
plot    cmp sx0
        bcc +
        cmp sx1
        bcs +
!ifdef COLL {
!ifdef CXALL {
        bit cxoff                ; could it touch something new? (cxneed)
        bmi pl_no
        jsr pxall                ; (keeps A)
} else {
        bit pcol                 ; a player pixel: collision checks
        bpl pl_no
        jsr pxcol                ; (keeps A)
}
pl_no
}
        lsr
        tay
        bcs ++
        lda LBUF,y
        and #$f0
        ora obc
        sta LBUF,y
+       rts
++      lda obc
        tax
        lda LBUF,y
        and #$0f
        ora shl4,x
        sta LBUF,y
        rts

;------------------------------------------------------------------
; objects. Positions posp0, posp1, posm0, posm1, posb (0..159).
draw_p0 ldx #0
        jmp draw_p
draw_p1 ldx #1
draw_p  stx nsav
        txa
        ora #$80
        sta pcol
!ifdef CXALL {
        lda pxid_p,x
        sta pxid
}
        lda RREG+VDELP0_,x
        lsr
        bcc +
        lda go0,x
        jmp ++
+       lda gn0,x
++      bne +
        rts
+       sta gtmp                 ; graphics byte
        lda RREG+COLUP0_,x
        lsr
        tay
        jsr fgy
        sta obc
        lda RREG+NUSIZ0_,x
        and #7
        tay
        lda pwid,y
        sta cw
        lda ncopies,y
        sta ccnt
        lda times3,y
        sta cidx
        lda cw                   ; (a double or quad player: 1)
        cmp #2
        lda #0
        rol
        sta wadd
        lda RREG+REFP0_,x
        and #8
        sta kk2
dp_copy ldx nsav                 ; start = pos + copy offset
        lda posp0,x
        ldy cidx
        clc
        adc copyoff,y
        clc
        adc wadd                 ; (a double or quad player: a pixel later)
        jsr mod160
        sta cpos
        lda #0
        sta bitn
dp_bit  ldx bitn
        lda kk2
        bne +
        lda bitl,x
        jmp ++
+       lda bitr,x
++      and gtmp
        beq dp_next
        lda cw                   ; pixels cpos + bit*cw .. + cw-1
        sta fb
        lda bitn
        ldx cw
        cpx #1
        beq ++
        asl
        cpx #2
        beq ++
        asl
++      clc
        adc cpos
        jsr hline
dp_next inc bitn
        lda bitn
        cmp #8
        bne dp_bit
        inc cidx
        dec ccnt
        bne dp_copy
        rts

draw_m0 ldx #0
        jmp draw_m
draw_m1 ldx #1
draw_m  lda #0
        sta pcol
!ifdef CXALL {
        lda pxid_m,x
        sta pxid
}
        lda RREG+ENAM0_,x
        and #2
        bne +
-       rts
+       lda RREG+RESMP0_,x
        and #2
        bne -
        stx nsav
        lda RREG+COLUP0_,x
        lsr
        tay
        jsr fgy
        sta obc
        lda RREG+NUSIZ0_,x
        lsr
        lsr
        lsr
        lsr
        and #3
        tay
        lda widths,y
        sta cw
        lda RREG+NUSIZ0_,x
        and #7
        tay
        lda mcopies,y
        sta ccnt
        lda times3,y
        sta cidx
-       ldx nsav
        lda posm0,x
        ldy cidx
        clc
        adc copyoff,y
        jsr mod160
        ldx cw
        stx fb
        jsr hline
        inc cidx
        dec ccnt
        bne -
        rts

draw_ball
        lda #0
        sta pcol
!ifdef CXALL {
        lda #4
        sta pxid
}
        lda RREG+VDELBL_
        lsr
        bcc +
        lda eno
        jmp ++
+       lda enn
++      and #2
        bne +
        rts
+       lda RREG+COLUPF_
        lsr
        tay
        jsr fgy
        sta obc
        lda RREG+CTRLPF_
        lsr
        lsr
        lsr
        lsr
        and #3
        tay
        lda widths,y
        sta fb
        lda posb
        jmp hline

; hline: fb pixels from A (wrapping at 160), color obc
hline   sta hst
        sta fa
-       lda fa
        jsr mod160
        jsr plot
        inc fa
        dec fb
        bne -
        lda hst
        rts

mod160  cmp #160
        bcc +
        sbc #160
+       rts

pwid    !byte 1, 1, 1, 1, 1, 2, 1, 4
ncopies !byte 1, 2, 2, 3, 2, 1, 3, 1
mcopies !byte 1, 2, 2, 3, 2, 1, 3, 1
times3  !byte 0, 3, 6, 9, 12, 15, 18, 21
widths  !byte 1, 2, 4, 8
; The TIA starts a double- or quad-width player (NUSIZ 5, 7) one pixel
; later than a normal one (as Stella; Strike Zone's pins depend on it).
wadd    !byte 0
bitl    !byte $80, $40, $20, $10, $08, $04, $02, $01
bitr    !byte $01, $02, $04, $08, $10, $20, $40, $80
copyoff !byte 0, 0, 0
        !byte 0, 16, 0
        !byte 0, 32, 0
        !byte 0, 16, 32
        !byte 0, 64, 0
        !byte 0, 0, 0
        !byte 0, 32, 64
        !byte 0, 0, 0

;------------------------------------------------------------------
; collisions. Each drawn player pixel is checked against the playfield,
; the ball and both missiles; the results are kept per line (CXLN) so
; lines that aren't drawn again (unchanged, or a skipped picture) count
; with their last result; a skipped picture's changed lines are worked out
; by cxline (cxline.asm). cxlat bits: 0-3 P0 with PF, BL, M0, M1;
; 4-7 the same for P1. P0-P1, M0-M1 and the missile/ball-playfield pairs
; are in pxall, in single-bank games (CXALL); bank-switched games read them as 0.
cxl     !byte 0                  ; this line's collisions
cxlat   !byte 0                  ; since the last CXCLR
pcol    !byte 0                  ; $80 + player while drawing a player
!ifdef COLL {
pxx     !byte 0
pxsx    !byte 0
pxsy    !byte 0
pxb     !byte 0
pxw     !byte 0
pxi     !byte 0
pxn     !byte 0
pxc     !byte 0
pxs     !byte 0
!ifndef CXALL {
pxcol   sta pxx
        stx pxsx
        sty pxsy
        lsr                      ; playfield block on?
        lsr
        sta pfn
        jsr pfon
        beq +
        lda #1
+       sta pxb
        lda RREG+VDELBL_         ; ball
        lsr
        lda enn
        bcc +
        lda eno
+       and #2
        beq +
        lda RREG+CTRLPF_
        lsr
        lsr
        lsr
        lsr
        and #3
        tax
        lda widths,x
        sta pxw
        lda posb
        jsr pxrun
        bcs +
        lda pxb
        ora #2
        sta pxb
+       ldx #0                   ; missiles
pxm     lda RREG+ENAM0_,x
        and #2
        beq pxmn
        lda RREG+RESMP0_,x
        and #2
        bne pxmn
        stx pxi
        lda RREG+NUSIZ0_,x
        lsr
        lsr
        lsr
        lsr
        and #3
        tay
        lda widths,y
        sta pxw
        lda RREG+NUSIZ0_,x
        and #7
        tay
        lda mcopies,y
        sta pxn
        lda times3,y
        sta pxc
-       ldx pxi
        lda posm0,x
        ldy pxc
        clc
        adc copyoff,y
        jsr mod160
        jsr pxrun
        bcs +
        ldx pxi
        lda pxmb,x
        ora pxb
        sta pxb
        jmp pxmn2
+       inc pxc
        dec pxn
        bne -
pxmn2   ldx pxi
pxmn    inx
        cpx #2
        bne pxm
        lda pxb
        ldx pcol                 ; player 1: bits 4-7
        cpx #$81
        bne +
        asl
        asl
        asl
        asl
+       ora cxl
        sta cxl
        ldx pxsx
        ldy pxsy
        lda pxx
        rts
pxmb    !byte 4, 8
; pxrun: carry clear if pixel pxx is in [A, A + pxw) (wrapping at 160)
pxrun   sta pxs
        lda pxx
        sec
        sbc pxs
        bcs +
        adc #160
+       cmp pxw
        rts
}
!ifdef CXALL {
; single-bank, 8K and 16K games (CXALL): every pair. OBM has who was at each pixel of
; the line so far; every object, drawn in whatever order, looks who is there
; already. cxl2, cxlat2: 0 M0-PF, 1 M0-BL, 2 M1-PF, 3 M1-BL, 4 BL-PF, 5 P0-P1,
; 6 M0-M1. cxw1, cxw2 (from recomp.py): the bits the game can ask for.
; cxneed: A = 0 if what shows now can make a pair that the game asks for and that
; isn't known yet (cxk1, cxk2), else $80: then no pixel needs a look
cxneed  lda #$ff
        sta pxpf
        jsr cxnow
        jmp cxposs
cxnow   ldx #0                   ; who shows: pxid bits
        lda RREG+ENAM0_
        and #2
        beq +
        lda RREG+RESMP0_
        and #2
        bne +
        inx
+       lda RREG+ENAM0_+1
        and #2
        beq +
        lda RREG+RESMP0_+1
        and #2
        bne +
        inx
        inx
+       lda RREG+VDELBL_
        lsr
        lda enn
        bcc +
        lda eno
+       and #2
        beq +
        inx
        inx
        inx
        inx
+       stx cxvis
        lda RREG+VDELP0_
        lsr
        lda gn0
        bcc +
        lda go0
+       tay
        beq +
        lda #8
        ora cxvis
        sta cxvis
+       lda RREG+VDELP0_+1
        lsr
        lda gn1
        bcc +
        lda go1
+       tay
        beq +
        lda #16
        ora cxvis
        sta cxvis
+       lda RREG+PF0_
        and #$f0
        ora RREG+PF1_
        ora RREG+PF2_
        beq +
        lda #32                  ; a playfield
        ora cxvis
        sta cxvis
+       rts
cxposs  lda cxvis
        and #31
        tax
        lda cxvis
        and #32
        beq +
        lda cxf1,x               ; with a playfield
        ora cxt1,x
        tay
        lda cxf2,x
        ora cxt2,x
        jmp ++
+       lda cxt1,x
        tay
        lda cxt2,x
++      and cxw2
        ora cxk2
        cmp cxk2                 ; (equal: nothing that isn't there)
        bne cxn_y
        tya
        and cxw1
        ora cxk1
        cmp cxk1
        bne cxn_y
        lda #$80
        rts
cxn_y   lda #0
        rts
cxvis   !byte 0
pxpf    !byte 0
cxk1    !byte 0
cxk2    !byte 0
cxoff   !byte 0
cxf1    !for .s, 0, 31 { !byte (.s & 8) / 8 | (.s & 16) }
cxf2    !for .s, 0, 31 { !byte (.s & 1) | (.s & 2) * 2 | (.s & 4) * 4 }
cxl2    !byte 0
cxlat2  !byte 0
cxskp   !byte 0                  ; 1 in a skipped picture (cxcomp): nothing to draw
pxid    !byte 0                  ; 1 M0, 2 M1, 4 ball, 8 P0, 16 P1
pxid_m  !byte 1, 2
pxid_p  !byte 8, 16
; pxall: pixel A of object pxid: with who's there already, and the playfield.
; Finds the players' collisions too (cxl), so pxcol isn't needed
pxall   sta pxx
        stx pxsx
        sty pxsy
        tax
        ldy OBM,x
        bne +
        ldy obmn                 ; the first here: obmclr clears it
        sta OBML,y
        inc obmn
        lda pxid                 ; (no pairs)
        sta OBM,x
        tax
        lda cxl2
        jmp pa_pf
+       tya
        ora pxid
        sta OBM,x
        tax                      ; every pair of those at this pixel
        lda cxt1,x
        ora cxl
        sta cxl
        lda cxt2,x
        ora cxl2
        sta cxl2
        ldx pxid                 ; the playfield here? (if not known already)
pa_pf   and cxp2,x
        bne pa_end
        lda cxl
        and cxp1,x
        bne pa_end
        lda pxx
        lsr
        lsr
        cmp pxpf                 ; (the block just looked at: nothing)
        beq pa_end
        sta pxpf
        sta pfn
        jsr pfon
        beq pa_end
        lda #$ff                 ; (another object may be here too)
        sta pxpf
        ldx pxid
        lda cxl
        ora cxp1,x
        sta cxl
        lda cxl2
        ora cxp2,x
        sta cxl2
pa_end  lda cxskp
        beq +
        pla                      ; a skipped picture: back to plot's caller
        pla
        rts
+       ldx pxsx
        ldy pxsy
        lda pxx
        rts
; the pairs (cxl, cxl2 bits) among the objects in a set of pxid bits
!macro PAIR .s, .a, .b, .bit { !if (.s & .a) != 0 & (.s & .b) != 0 { !set t = t | .bit } }
cxt1
!for .s, 0, 31 {
        !set t = 0
        +PAIR .s, 8, 4, 2
        +PAIR .s, 8, 1, 4
        +PAIR .s, 8, 2, 8
        +PAIR .s, 16, 4, 32
        +PAIR .s, 16, 1, 64
        +PAIR .s, 16, 2, 128
        !byte t
}
cxt2
!for .s, 0, 31 {
        !set t = 0
        +PAIR .s, 1, 4, 2
        +PAIR .s, 2, 4, 8
        +PAIR .s, 8, 16, 32
        +PAIR .s, 1, 2, 64
        !byte t
}
cxp1    !byte 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 16       ; an object's bit with the playfield
cxp2    !byte 0, 1, 4, 0, 16, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
; obmclr: a new line
obmclr  lda #0
        sta cxl2
        ldx obmn
        beq +
-       ldy OBML - 1,x
        sta OBM,y
        dex
        bne -
        sta obmn
+       rts
obmn    !byte 0                  ; how many pixels of OBM are set, and which
OBML    !fill 160, 0
OBM     !fill 160, 0
CXLN2   !fill 192, 0
}
; CXLN: each line's collisions when it was last drawn (unchanged lines reuse them)
!ifdef BANKED {                  ; (after the resident helpers, before WAITK)
CXLN    = $e640
} else {
CXLN    !fill 192, 0
}
}
tor     = TVV                    ; vtrack: GRP0, GRP1, ENABL values ORed (3),
tw      = TVV + 3                ; which of them written (bits 0-2),
vtb     = TVV + 4                ; scratch

; column addresses in the picture
imglo
!for .c, 0, 79 { !byte <(IMG + .c * COLSTEP) }
imghi
!for .c, 0, 79 { !byte >(IMG + .c * COLSTEP) }

; ------------------------------------------------------------------
; pack: copy LBUF into the picture tables, row Y
pack
!for .c, 0, 79 {
        lda LBUF + .c
        sta IMG + .c * COLSTEP, y
}
        rts

mul3
!for .i, 0, 76 {
        !byte (.i * 3) & 255
}
delay   !byte 0,0,0,0,0,0,0,0,0,0,0,0,0,4,4,4       ; PF0-PF2: 4
        !byte 0,0,0,0,0,0,0,0,0,0,0,4,4,1,1,1       ; GRP0 GRP1: 4 (as Stella); ENAM0 ENAM1 ENABL: 1
        !fill 32, 0

zon     !byte 0, 1, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
zoff    !byte 0, 37, 74, 111, 148, 185, 222, 3, 40, 77, 114, 151, 188, 225, 6, 43, 80, 117, 154, 191, 228, 9, 46, 83, 120, 157, 194, 231, 12, 49, 86, 123, 160, 197, 234, 15, 52, 89, 126, 163, 200, 237, 18, 55, 92, 129, 166, 203, 240, 21, 58, 95, 132, 169, 206, 243, 24, 61, 98
