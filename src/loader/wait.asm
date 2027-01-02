; C64U 2600 LOADER - the Working box (GUI Standard, Notices and Working boxes)
; by Chris Kewl
;
; A screen is drawn first, then what goes in it is read, with a word in the
; status bar. When that takes longer than a second, this box comes over it.
; pollst (loader.asm), which runs all the time while the Ultimate works, calls
; wkpoll; so the box comes up, and its bar moves, in the middle of anything.

; wkarm: reading starts. A = 0 a game, 1 its Help (can't be stopped),
; 2 a folder, 3 the games
wkarm   sta wkk
        lda jtick
        sta wk0
        lda #0
        sta wkn
        sta wktot
        sta wkup
        sta stopk
        lda #1
        sta wkst
        rts
; wkend: done. Z set: the box was up (draw the screen again). Carry kept
wkend   ldx wkst
        lda #0
        sta wkst
        txa
        eor #2
        rts
; wkone: one more read; carry set: stop (X, Y kept)
wkone   inc wkn
        lda wkst
        beq +
        lda stopk
        beq +
        sec
        rts
+       clc
        rts

wkpoll  cmp #2
        beq +
        lda jtick
        sec
        sbc wk0
        cmp #60
        bcs ++
-       rts
+       lda jtick                ; the box is up: a step a frame
        cmp wklast
        beq -
++      sta wklast
        txa
        pha
        tya
        pha
        ldx #13                  ; (the zero page of whoever is reading)
-       lda $f0,x
        sta wkzp,x
        dex
        bpl -
        lda wkst
        cmp #2
        beq +
        inc wkst
        jsr wkbox
+       jsr wkbar
        jsr wkcnt
        jsr wkkey
        ldx #13
-       lda wkzp,x
        sta $f0,x
        dex
        bpl -
        pla
        tay
        pla
        tax
        rts

wkbox   ldx wkk
        lda wkdl,x
        ldy wkdh,x
        jsr dbox
        lda dnum
        beq +
        jsr dbtns
+       lda wkk                  ; what it works on: the folder, or the game
        cmp #2
        bcs +
        lda cur
        jsr gameptr
        jsr gtitle
        jmp ++
+       bne +
        lda #<ppath
        ldy #>ppath
        bne +++
+       lda #<gfolder
        ldy #>gfolder
        ldx gfolder
        bne +++
        lda #<dpath
        ldy #>dpath
+++     sta zd
        sty zd+1
        lda #30
        sta tt
        jsr pathtxt
        lda #<gb2
        ldy #>gb2
        jsr setsp_
++      ldx #9
        ldy #5
        lda #WHITE
        jmp print

; wkbar: 30 wide: how far (light green, the rest gray), or moving
; light green when nobody knows how much there is
wkbar   inc wkph
        lda wkph
        and #3
        tax
        lda wkgl,x
        sta wkg
        lda #0                   ; wkn * 30
        sta gm
        sta gm+1
        ldx #30
-       lda gm
        clc
        adc wkn
        sta gm
        bcc +
        inc gm+1
+       dex
        bne -
        lda rowlo + 10
        sta dp
        lda rowhi + 10
        sta dp+1
        ldy #5
wkcell  lda wkg
        ldx #LGREEN
        sta gt
        lda wktot
        beq +
        ldx #MGREY
        lda gm
        sec
        sbc wktot
        pha
        lda gm+1
        sbc #0
        bcc ++                   ; (not this far yet)
        sta gm+1
        pla
        sta gm
        lda #$a0
        sta gt
        ldx #LGREEN
        bne +
++      pla
        lda #0
        sta gm
        sta gm+1
+       lda gt
        jsr sbput
        iny
        cpy #35
        bne wkcell
        rts
wkgl    !byte $66, $dc, $5e, $e8

; wkcnt: Entries 24, Games 24 of 54, or Please wait.
wkcnt   lda #<t_wait
        ldy #>t_wait
        ldx #LGREY
        stx wkg
        ldx wkk
        cpx #2
        bcc +
        lda #LGREEN
        sta wkg
        lda #<gb2
        ldy #>gb2
        jsr gst
        lda #<t_entr
        ldy #>t_entr
        ldx wkk
        cpx #2
        beq ++
        lda #<t_gamesc
        ldy #>t_gamesc
++      jsr gstr
        lda wkn
        jsr gnum
        lda wktot
        beq ++
        lda #<t_wkof
        ldy #>t_wkof
        jsr gstr
        lda wktot
        jsr gnum
++      lda #<gb2
        ldy #>gb2
+       jsr setsp_
        ldx #11
        ldy #5
        lda wkg
        jmp print

; wkkey: RETURN or fire on Cancel (up first: it may have opened this)
wkkey   lda #$fe
        sta $dc00
        lda $dc01
        asl
        asl
        asl                      ; (RETURN: bit 1, to fire's bit 4)
        sta wkg
        lda #$ff
        sta $dc00
        lda $dc00
        and $dc01
        and wkg
        and #$10
        beq +
        sta wkup
        rts
+       lda wkup
        beq +
        sta stopk
+       rts

wkk     !byte 0                  ; what (wkarm)
wk0     !byte 0                  ; since when
wkn     !byte 0                  ; how many so far
wktot   !byte 0                  ; of how many (0: nobody knows)
wkup    !byte 0
wklast  !byte 0
wkph    !byte 0
wkg     !byte 0
wkzp    !fill 14, 0
wkdl    !byte <d_wk0, <d_wk1, <d_wk2, <d_wk3
wkdh    !byte >d_wk0, >d_wk1, >d_wk2, >d_wk3
        !convtab "ck.ct" {
d_wk0   !byte 7, 7, YELLOW, 0, 0, 13
        !text "Reading Game", 0
d_wk1   !byte 7, 7, YELLOW, 0, 0, 13
        !text "Reading Help", 0
d_wk2   !byte 7, 9, YELLOW, 1, 0, 13
        !text "Reading Folder", 0
        !byte 15
        !text "  Cancel  ", 0
d_wk3   !byte 7, 9, YELLOW, 1, 0, 13
        !text "Reading Games", 0
        !byte 15
        !text "  Cancel  ", 0
t_wait  !text "Please wait.", 0
t_entr  !text "Entries ", 0
t_gamesc !text "Games ", 0
t_wkof  !text " of ", 0
t_rgame !text "Reading: Game", 0
t_rfold !text "Reading: Folder", 0
        }
; pkfrm: the folder picker's screen: title bar and keys; pkbusy: reading
pkfrm   lda #SC_FP
        sta scrid
        jsr frame_
        lda #<t_gfold
        ldy #>t_gfold
        jsr setsp_
        jsr gtbar
        lda #1
        sta gt
        ldx #1
        lda #<t_f1
        ldy #>t_f1
        jsr pgcap
        ldx #4
        lda #<t_use
        ldy #>t_use
        jsr pgword
        ldx #31
        lda #<t_larrow
        ldy #>t_larrow
        jsr pgcap
        ldx #34
        lda #<t_back
        ldy #>t_back
        jmp pgword
pkbusy  lda #23
        sta gmrow
        lda #<t_rfold
        ldy #>t_rfold
        ldx #YELLOW
        jsr gmsg
        lda #2
        jmp wkarm

; random: F3 on the list (from gui.asm: no room there)
random  lda $d012                ; A = a place in the list
        eor rseed
        adc $dc04
        sta rseed
-       cmp nview
        bcc +
        sec
        sbc nview
        jmp -
+       rts
rseed   !byte $5a
