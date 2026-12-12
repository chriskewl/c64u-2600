; C64U 2600 LOADER - the renderer's pass 1: writes that can make an object show
; by Chris Kewl

; vtrack: a write (register Y, value EVV,x; touch value in A). GRP0, GRP1
; and ENABL values are collected (tor, tw) for p1scan's end to decide which
; objects can show; enables, missile locks and vertical delays mark kk2
; directly; HMOVE sets hmf. Keeps X and Y.
vtrack  bpl vt_k
        and #$1f                 ; ENAM0/1: shown if the value enables it
        sta vtb
        lda EVV,x
        and #2
        beq vt_x
        lda vtb
        bne vt_or
vt_k    cmp #$40
        bcc vt_l
        and #$1f                 ; RESMP0/1: the missile may show
vt_or   ora kk2
        sta kk2
vt_x    rts
vt_l    cmp #4
        bcc vt_g
        cmp #7
        beq vt_hm
        lda #$13                 ; 4-6: a vertical delay changes (players, ball)
        bne vt_or
vt_hm   inc hmf                  ; 7: HMOVE
        rts
vt_g    sty vtb                  ; 1-3: GRP0, GRP1, ENABL: collect the values
        tay
        lda EVV,x
        ora tor-1,y
        sta tor-1,y
        lda twb-1,y
        ora tw
        sta tw
        ldy vtb
        rts
twb     !byte 1, 2, 4
