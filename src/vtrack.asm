; C64U 2600 LOADER - the renderer's object tracking in pass 1 (render.asm p1scan)
; by Chris Kewl

; vtrack: a write (register Y, value EVV,x; touch value in A) that can make
; an object show: follow the latches; kk2 gets the objects shown by it.
; Keeps X and Y.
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
vt_l    cmp #7
        bne +
        inc hmf                  ; 7: HMOVE
        rts
+       pha
        lda tgi                  ; first such write in the line: the latches
        bne +
        jsr vtinit
+       pla
        cmp #4
        bcs vt_vd
        cmp #2
        beq vt_g1
        bcs vt_bl
        lda EVV,x
        sta tgl                  ; 1: GRP0 (P0 new; P1 old <- P1 new)
        lda tgl+1
        sta tgl+3
        jmp vt_sh
vt_g1   lda EVV,x
        sta tgl+1                ; 2: GRP1 (P1 new; P0 old <- P0 new;
        lda tgl                  ; ball old <- ball new)
        sta tgl+2
        lda tgl+4
        sta tgl+5
        jmp vt_sh
vt_bl   lda EVV,x
        sta tgl+4                ; 3: ENABL
        jmp vt_sh
vt_vd   sbc #4                   ; 4-6: VDELP0, VDELP1, VDELBL (carry set)
        sty vtb
        tay
        lda EVV,x
        sta tvd,y
        ldy vtb
        jmp vt_sh                ; (vtsh.asm)
