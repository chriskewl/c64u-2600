; C64U 2600 LOADER - v0.2's Config (the menu's and a game's), its drop-downs,
; the folder picker, No Games Found, and the menu's settings file
; (docs/mockups/v0.2, the GUI standard). by Chris Kewl
;
; This part runs at OVL, in the screenshots' work area (PICBUF, shots.asm):
; after anything that used that, ovget brings it back from the REU. What has
; to last is in gui2.asm's end, not here.
;
; A setting is a bit: in cfg_swb (TV, difficulties) or cfg_sw (1 player 1's
; port, 2 no title card, 4 F3 plays, $10 don't ask before removing a
; favorite), at the game's number or MI, the menu's own. sv_swb / sv_sw: how
; they're saved: a row that differs has a yellow *, and F3 puts it back.
NOASK   = $10
OWNBITS = $01                    ; cfg_sw's bits that are settings of a game
PK      = BUFB                   ; the picker's entries: 64 bytes each: kind, name, 0
pord    = $fa00                  ; the entries, sorted (under the KERNAL)
MAXP    = 212
PROWS   = 13                     ; its rows, in two columns

        !convtab "ck.ct" {
; the rows: kind, setting, its name. C_HEAD takes two lines
C_END   = 0
C_HEAD  = 1
C_GAP   = 2
C_CHECK = 3
C_DROP  = 4
C_PATH  = 5
C_ACT   = 6
I_TCARD = 0
I_RAND  = 1
I_ASK   = 2
I_TV    = 3
I_LEFT  = 4
I_RIGHT = 5
I_P1    = 6
I_P2    = 7
I_FOLD  = 8
I_DEF   = 9
c_main  !byte C_HEAD, 0, <h_menu, >h_menu
        !byte C_CHECK, I_TCARD, <n_tcard, >n_tcard
        !byte C_DROP, I_RAND, <n_rand, >n_rand
        !byte C_PATH, I_FOLD, <n_fold, >n_fold
        !byte C_GAP, 0, 0, 0
        !byte C_ACT, I_DEF, <n_def, >n_def
        !byte C_GAP, 0, 0, 0
        !byte C_HEAD, 0, <h_favs, >h_favs
        !byte C_CHECK, I_ASK, <n_ask, >n_ask
        !byte C_GAP, 0, 0, 0
        !byte C_HEAD, 0, <h_new, >h_new
        !byte C_DROP, I_TV, <n_tv, >n_tv
        !byte C_DROP, I_LEFT, <n_left, >n_left
        !byte C_DROP, I_RIGHT, <n_right, >n_right
        !byte C_GAP, 0, 0, 0
        !byte C_HEAD, 0, <h_joy, >h_joy
        !byte C_DROP, I_P1, <n_p1, >n_p1
        !byte C_END
c_game  !byte C_HEAD, 0, <h_sw, >h_sw
        !byte C_DROP, I_TV, <n_tv, >n_tv
        !byte C_DROP, I_LEFT, <n_left, >n_left
        !byte C_DROP, I_RIGHT, <n_right, >n_right
        !byte C_GAP, 0, 0, 0
        !byte C_HEAD, 0, <h_joys, >h_joys
        !byte C_DROP, I_P1, <n_p1, >n_p1
c_game2 !byte C_DROP, I_P2, <n_p2, >n_p2      ; (two players; else skipped)
        !byte C_GAP, 0, 0, 0
        !byte C_ACT, I_DEF, <n_def, >n_def
        !byte C_END
;              title  random ask    TV     left   right  P1     P2
i_sw    !byte 1,     1,     1,     0,     0,     0,     1,     1      ; in cfg_sw?
i_mask  !byte 2,     4,     NOASK, $08,   $40,   $80,   1,     1
i_first !byte 0,     0,     0,     $08,   0,     0,     0,     1      ; the bit for the first choice
i_o1l   !byte 0, <o_show, 0, <o_color, <o_b, <o_b, <o_port2, <o_port2
i_o1h   !byte 0, >o_show, 0, >o_color, >o_b, >o_b, >o_port2, >o_port2
i_o2l   !byte 0, <o_play, 0, <o_bw, <o_a, <o_a, <o_port1, <o_port1
i_o2h   !byte 0, >o_play, 0, >o_bw, >o_a, >o_a, >o_port1, >o_port1

; mcfg / cfgpage: the menu's Config (F5 on the list), a game's (on its page)
mcfg    lda #MI
        sta cx
        lda #<c_main
        ldy #>c_main
        jmp +
cfgpage lda cur
        sta cx
        jsr gameptr
        ldy #60                  ; (two players: a row for each)
        lda (tp),y
        and #4
        sta c2p
        lda #<c_game
        ldy #>c_game
+       sta ctab
        sty ctab+1
        lda #0
        sta csel
        sta cfirst
        lda #23
        sta gmrow
cfshow  jsr frame_
        lda cx
        cmp #MI
        bne +
        lda #<t_cfg
        ldy #>t_cfg
        jsr setsp_
        jmp ++
+       lda #<gb3                ; Config: the game
        ldy #>gb3
        jsr gst
        lda #<t_cfg_
        ldy #>t_cfg_
        jsr gstr
        lda cx
        jsr gameptr
        jsr gtitle
        jsr gstrs
        lda #<gb3
        ldy #>gb3
        jsr setsp_
++      jsr gtbar
cfdraw  jsr cfrows
cfstat  lda cmsgl                ; the status bar: a message once, or the
        ora cmsgh                ; group and which one it is
        beq +
        lda cmsgl
        ldy cmsgh
        ldx cmsgc
        jsr gmsg
        lda #0
        sta cmsgl
        sta cmsgh
        jmp ++
+       jsr bst
        lda cgrl
        ldy cgrh
        ldx #LBLUE
        jsr badd
        lda #<gb2
        ldy #>gb2
        jsr gst
        lda #<t_group
        ldy #>t_group
        jsr gstr
        lda cgrp
        jsr gnum
        lda #<t_slash_
        ldy #>t_slash_
        jsr gstr
        lda cgrps
        jsr gnum
        lda #<gb2
        ldy #>gb2
        ldx #LBLUE
        jsr badd
        ldx #23
        jsr bdraw
++      ldx #22                  ; the hint
        jsr clrrow
        jsr cfhint
        jsr cchg                 ; keys: Undo only if this one's changed
        lda #0
        bcs +
        lda #2
+       sta gkoff
        lda #<k_conf
        ldy #>k_conf
        jsr gkeys
cfkey   jsr getkey
        cmp #K_DOWN
        bne +
        ldx csel
        inx
        cpx cnum
        bcs cfkey
        stx csel
        jmp cfdraw
+       cmp #K_UP
        bne +
        lda csel
        beq cfkey
        dec csel
        jmp cfdraw
+       cmp #K_PLUS
        bne +
        ldx cgrp                 ; (1-based: the next group's index)
        cpx cgrps
        bcs cfkey
        lda cgsel,x
        sta csel
        jmp cfdraw
+       cmp #K_MINUS
        bne +
        ldx cgrp
        cpx #2
        bcc cfkey
        lda cgsel-2,x
        sta csel
        jmp cfdraw
+       cmp #K_RET
        bne +
        jmp cfdo
+       cmp #K_F1
        bne +
        jsr cfsave
        jmp cfdraw
+       cmp #K_F3
        bne +
        jsr cundo
        jmp cfdraw
+       cmp #K_F7
        bne +
        lda #3                   ; Help's page on Config, and back here
        jsr helpat
        lda #23
        sta gmrow
        jmp cfshow
+       cmp #K_F5
        beq +
        cmp #K_BACK
        beq +
        jmp cfkey
+       lda cx                   ; Back
        cmp #MI
        beq +
        jmp gamepage
+       jsr mapply               ; (the menu's settings: for the games now)
        jsr svall
        jsr foldnew              ; another games folder? read it
        bcc +
        jsr refind
+       jmp mainpage

; cfrows: the rows on screen (3-20) from line cfirst; finds the picked one's
; kind, setting, group (ck, ci, cgrl/h, cgrp), cnum, cgrps, cgsel
cfrows  jsr cfscan
        lda cline_               ; keep the picked row (and its heading, two
        sec                      ; lines up) on screen
        sbc #2
        bcs +
        lda #0
+       cmp cfirst
        bcs +
        sta cfirst
+       lda cline_
        sec
        sbc #ROWS - 1
        bcc +
        cmp cfirst
        bcc +
        sta cfirst
+       ldx #3
-       jsr clrrow
        inx
        cpx #21
        bne -
        jsr cfscan               ; (draws now: crow's set)
        lda #3
        sta gsrow
        lda cfirst
        sta gstop
        lda clines
        jsr gsbar
        lda #2
        sta gsrow
        rts
; cfscan: walks the table; draws what's on screen
cfscan  lda ctab
        sta cp
        lda ctab+1
        sta cp+1
        lda #0
        sta clines
        sta cnum
        sta cgrps
cs1     ldy #0
        jsr cpget
        sta ckind
        cmp #C_END
        bne +
        rts
+       iny
        jsr cpget
        sta cid
        iny
        jsr cpget
        sta cnl
        iny
        jsr cpget
        sta cnh
        lda ckind
        cmp #C_GAP
        bne *+5
        jmp csnext
        cmp #C_HEAD
        bne cs2
        ldx cgrps                ; a heading: a group starts
        lda cnum
        sta cgsel,x
        inc cgrps
        lda cnl
        sta chl
        lda cnh
        sta chh
        jsr crowat
        bcs +
        lda cnl
        ldy cnh
        jsr setsp_
        ldx crow
        ldy #1
        lda #WHITE
        jsr print
+       inc clines
        jmp csnext
cs2     lda cid                  ; (player 2: only with two players)
        cmp #I_P2
        bne +
        lda c2p
        bne +
        dec clines
        jmp csnext
+       lda cnum
        cmp csel
        bne +
        lda clines               ; the picked one
        sta cline_
        lda ckind
        sta ck
        lda cid
        sta ci
        lda chl
        sta cgrl
        lda chh
        sta cgrh
        lda cgrps
        sta cgrp
+       jsr crowat
        bcs +
        jsr cfrow
+       inc cnum
csnext  inc clines
        lda cp
        clc
        adc #4
        sta cp
        bcc +
        inc cp+1
+       jmp cs1
cpget   lda cp                   ; A = byte Y of the table
        sta zm
        lda cp+1
        sta zm+1
        lda (zm),y
        rts
; crowat: crow = the row of line clines; carry set if it isn't on screen
crowat  lda clines
        sec
        sbc cfirst
        bcc +
        cmp #ROWS
        bcs ++
        adc #3
        sta crow
        clc
        rts
+       sec
++      rts

; cfrow: setting cid (kind ckind) on row crow
cfrow   lda #0
        sta con                  ; the picked one?
        lda cnum
        cmp csel
        bne +
        inc con
+       lda ckind
        cmp #C_ACT
        bne +
        lda #CYAN                ; a button
        ldx con
        bne ++
        lda #LGREY
++      sta gcol
        lda #$80
        sta prev
        lda cnl
        ldy cnh
        jsr setsp_
        ldx crow
        ldy #20
        lda gcol
        jsr print
        lda #0
        sta prev
        rts
+       lda ci                   ; its *, if it's changed
        pha
        lda cid
        sta ci
        jsr cchg
        pla
        sta ci
        bcc +
        lda #<t_star
        ldy #>t_star
        jsr setsp_
        ldx crow
        ldy #1
        lda #YELLOW
        jsr print
+       lda cnl                  ; its name
        ldy cnh
        jsr setsp_
        ldx crow
        ldy #3
        lda #LGREY
        ldx con
        beq +
        lda #WHITE
+       ldx crow
        jsr print
        lda ckind
        cmp #C_CHECK
        bne *+5
        jmp cfcheck
        cmp #C_PATH
        beq +
        ldx cid                  ; a drop-down: [value       v]
        jsr cbit
        eor i_first,x
        bne ++
        lda i_o1l,x
        ldy i_o1h,x
        jmp +++
++      lda i_o2l,x
        ldy i_o2h,x
+++     jsr cfield
        lda #$60
        bne ++
+       jsr foldval              ; the folder: its end, 12 letters
        lda #<gb2
        ldy #>gb2
        jsr cfield
        lda #$5b
++      pha
        ldx crow                 ; the arrow: dark, or in the cyan bar
        lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        pla
        ldy #34
        ldx con
        beq +
        ora #$80
        ldx #CYAN
        jmp sbput
+       ldx #DGREY
        jmp sbput
; cfield: [A/Y, padded to 14] at column 20
cfield  pha
        tya
        pha
        lda #<gb3
        ldy #>gb3
        jsr gst
        lda #<t_lbr
        ldy #>t_lbr
        jsr gstr
        pla
        tay
        pla
        jsr gstr
        ldx gn
        lda #32
-       sta gb3,x
        inx
        cpx #15
        bne -
        lda #$1d
        sta gb3+15
        lda #0
        sta gb3+16
        lda #<gb3
        ldy #>gb3
        jsr setsp_
        lda con
        beq +
        lda #$80
        sta prev
        ldx crow
        ldy #20
        lda #CYAN
        jsr print
        lda #0
        sta prev
        rts
+       ldx crow                 ; the brackets mid gray, the value light
        ldy #20
        lda #MGREY
        jsr print
        ldx crow
        lda rowlo,x
        sta dp
        lda rowhi,x
        clc
        adc #$d4
        sta dp+1
        ldy #33
        lda #LGREY
-       sta (dp),y
        dey
        cpy #20
        bne -
        rts
cfcheck ldx cid                  ; a check box: on if its bit is off
        jsr cbit
        pha
        lda #<t_box
        ldy #>t_box
        jsr setsp_
        lda #MGREY
        ldx con
        beq +
        lda #$80
        sta prev
        lda #CYAN
+       ldx crow
        ldy #20
        jsr print
        lda #0
        sta prev
        pla
        bne +
        ldx crow
        lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        ldy #21
        lda #$7a
        ldx con
        beq ++
        lda #$fa
        ldx #CYAN
        jmp sbput
++      ldx #GREEN
        jmp sbput
+       rts

; cbit: A = setting X's bit now; sbit: as it's saved (X kept)
cbit    ldy cx
        lda i_sw,x
        bne +
        lda cfg_swb,y
        and i_mask,x
        rts
+       lda cfg_sw,y
        and i_mask,x
        rts
sbit    ldy cx
        lda i_sw,x
        bne +
        lda sv_swb,y
        and i_mask,x
        rts
+       lda sv_sw,y
        and i_mask,x
        rts
; cflip: the other value
cflip   ldy cx
        lda i_sw,x
        bne +
        lda cfg_swb,y
        eor i_mask,x
        sta cfg_swb,y
        jmp cdirty
+       lda cfg_sw,y
        eor i_mask,x
        sta cfg_sw,y
; cdirty: cfg_st's bit 1 for cx: changed, not saved
cdirty  ldy cx
        lda cfg_swb,y
        eor sv_swb,y
        sta tt
        lda cfg_sw,y
        eor sv_sw,y
        and #$ff - FAVBIT
        ora tt
        cmp #1                   ; (carry: not 0)
        lda cfg_st,y
        and #$fd
        bcc +
        ora #2
+       sta cfg_st,y
        rts
; cchg: carry set if setting ci isn't as it's saved
cchg    ldx ci
        cpx #I_DEF
        beq +
        cpx #I_FOLD
        beq foldchg
        jsr cbit
        sta tt
        jsr sbit
        cmp tt
        bne ++
+       clc
        rts
++      sec
        rts
foldchg ldx #0
-       lda gfolder,x
        cmp sfolder,x
        bne ++
        cmp #0
        beq +
        inx
        bne -
+       clc
        rts
++      sec
        rts
; cundo: setting ci as it's saved
cundo   jsr cchg
        bcc +
        ldx ci
        cpx #I_FOLD
        beq ++
        jmp cflip                ; (one bit: the other value)
++      ldx #PATHL - 1
-       lda sfolder,x
        sta gfolder,x
        dex
        bpl -
+       rts
; mdirty: carry set if the menu's settings aren't saved
mdirty  lda cfg_st+MI
        and #2
        bne +
        jmp foldchg
+       sec
        rts

; cfhint: what the picked setting is
cfhint  lda ci
        cmp #I_FOLD
        bne +
        lda #36
        jsr foldtxt
        lda #<gb2
        ldy #>gb2
        bne ++
+       ldx cx
        cpx #MI
        beq +
        lda #<t_hgame
        ldy #>t_hgame
        ldx ci
        cpx #I_DEF
        bne ++
        lda #<t_hgdef
        ldy #>t_hgdef
        bne ++
+       tax
        lda hintl,x
        ldy hinth,x
++      jsr setsp_
        ldx #22
        lda #MGREY
        jmp gcent
hintl   !byte <t_htc, <t_hrand, <t_hask, <t_hnew, <t_hnew, <t_hnew, <t_hnew, <t_hnew, 0, <t_hdef
hinth   !byte >t_htc, >t_hrand, >t_hask, >t_hnew, >t_hnew, >t_hnew, >t_hnew, >t_hnew, 0, >t_hdef

; cfdo: RETURN on the picked setting
cfdo    lda ck
        cmp #C_CHECK
        bne +
        ldx ci
        jsr cflip
        jmp cfdraw
+       cmp #C_ACT
        bne +
        jsr cfdefs
        jmp cfdraw
+       cmp #C_PATH
        bne +
        jsr picker
        lda #23
        sta gmrow
        jmp cfshow
+       ldx ci                   ; a drop-down
        lda i_o1l,x
        sta radl
        lda i_o1h,x
        sta radh
        lda i_o2l,x
        sta radl+1
        lda i_o2h,x
        sta radh+1
        jsr cbit
        eor i_first,x
        beq +
        lda #1
+       sta rpick
        sta rwas
        lda #2
        sta rnum
        ldx csel                 ; (its name: the title)
        lda ci
        asl
        tax
        lda i_name,x
        ldy i_name+1,x
        jsr radio
        bcs +
        lda rpick
        cmp rwas
        beq +
        ldx ci
        jsr cflip
+       jmp cfshow
i_name  !word n_tcard, n_rand, n_ask, n_tv, n_left, n_right, n_p1, n_p2
rwas    !byte 0

; cfdefs: Default Settings: the menu's as they came, or the game's own
cfdefs  lda cx
        cmp #MI
        bne +
        lda #$0b
        sta cfg_swb+MI
        lda #0
        sta cfg_sw+MI
        sta gfolder
        jmp cdirty
+       sta ig
        jsr gameptr
        jsr readhdr
        ldx cx
        lda cfg_st,x
        pha
        jsr cfgdef
        pla
        ldx cx
        sta cfg_st,x
        jmp cdirty

; cfsave: F1: the menu's settings to /Flash/saves, a game's with the games
cfsave  lda cx
        cmp #MI
        beq +
        jsr gmsave
        bcs cfbad
        lda #<t_svgame
        ldy #>t_svgame
        bne cfgood
+       jsr menusave
        bcs cfbad
        lda #<t_svflash
        ldy #>t_svflash
cfgood  ldx #LGREEN
cfmsg   sta cmsgl
        sty cmsgh
        stx cmsgc
        rts
cfbad   ldx cx                   ; (still changed)
        lda cfg_st,x
        ora #2
        sta cfg_st,x
        lda #<t_cant
        ldy #>t_cant
        ldx #LRED
        bne cfmsg
; menusave: the menu's settings; carry set if it didn't work
menusave
        jsr inisave
        bcs +
        ldx #MI
        jsr svone
        lda cfg_st+MI
        and #$fd
        sta cfg_st+MI
        ldx #PATHL - 1
-       lda gfolder,x
        sta sfolder,x
        dex
        bpl -
        clc
+       rts
; gmsave: game A's (GAMES.IDX has the saved ones: sv_..)
gmsave  sta gsv
        tax
        lda cfg_st,x
        sta gsv+1
        lda sv_swb,x
        sta gsv+2
        lda sv_sw,x
        sta gsv+3
        jsr svone
        lda #1
        sta cfg_st,x
        jsr idxwrite
        bcc +
        ldx gsv                  ; no: as it was
        lda gsv+1
        sta cfg_st,x
        lda gsv+2
        sta sv_swb,x
        lda gsv+3
        sta sv_sw,x
        sec
+       rts
gsv     !fill 4, 0
; saveall: whatever isn't saved (Quit); anydirty: carry set if there's any
saveall jsr mdirty
        bcc +
        jsr menusave
        bcs ++
+       lda #0
        sta bi
-       ldx bi
        cpx ngames
        bcs +
        lda cfg_st,x
        and #2
        beq +++
        txa
        jsr gmsave
        bcs ++
+++     inc bi
        bne -
+       clc
++      rts
anydirty
        jsr mdirty
        bcs ++
        ldx #0
-       cpx ngames
        bcs +
        lda cfg_st,x
        and #2
        bne +++
        inx
        bne -
+       clc
++      rts
+++     sec
        rts
; svone: game X's settings are saved as they are; svall: every game's that
; isn't changed (after mapply)
svone   lda cfg_swb,x
        sta sv_swb,x
        lda cfg_sw,x
        sta sv_sw,x
        rts
svall   ldx #MI - 1
-       lda cfg_st,x
        and #2
        bne +
        jsr svone
+       dex
        bpl -
        rts

ctab    !word 0
cp      !word 0
cx      !byte 0                  ; whose settings: a game's number or MI
c2p     !byte 0
csel    !byte 0                  ; the picked setting (of cnum), its line
cnum    !byte 0
cfirst  !byte 0
clines  !byte 0
cline_  !byte 0
ck      !byte 0                  ; its kind, and which one it is
ci      !byte 0
ckind   !byte 0
cid     !byte 0
cnl     !byte 0
cnh     !byte 0
chl     !byte 0
chh     !byte 0
cgrl    !byte 0
cgrh    !byte 0
cgrp    !byte 0
cgrps   !byte 0
cgsel   !fill 6, 0
con     !byte 0
crow    !byte 0
cmsgl   !byte 0
cmsgh   !byte 0
cmsgc   !byte 0

; ------------------------------------------------------------------ a list of choices
; radio: a box with rnum choices (radl/radh), rpick the one that's on; A/Y =
; its title. Carry set if it was cancelled, else rpick
radio   sta zd
        sty zd+1
        lda rnum                 ; the description for dbox
        lsr
        sta tt
        lda #8
        sec
        sbc tt
        sta dradio
        lda rnum
        clc
        adc #7
        sta dradio+1
        lda dradio
        clc
        adc rnum
        adc #4
        sta dradio+5
        ldy #$ff                 ; its title (24 letters at most), the buttons
-       iny
        lda (zd),y
        sta dradio+6,y
        bne -
        ldx #0
-       iny
        lda dr_btn,x
        sta dradio+6,y
        inx
        cpx #dr_end - dr_btn
        bne -
        lda rpick
        sta rcur
        lda #<dradio
        ldy #>dradio
        jsr dbox
        ldx #22                  ; the hint
        jsr clrrow
        lda #<t_rhint
        ldy #>t_rhint
        jsr setsp_
        ldx #22
        lda #MGREY
        jsr gcent
rdraw   lda #0
        sta ig
-       ldx ig                   ; (o) choice
        lda #<t_roff
        ldy #>t_roff
        cpx rpick
        bne +
        lda #<t_ron
        ldy #>t_ron
        cpx rcur
        bne +
        lda #<t_ronr
        ldy #>t_ronr
+       jsr setsp_
        lda #MGREY
        cpx rcur
        bne +
        lda #$80
        sta prev
        lda #CYAN
+       pha
        txa
        clc
        adc dtop
        adc #2
        sta grow
        tax
        pla
        ldy #5
        jsr print
        lda #0
        sta prev
        ldx ig
        lda radl,x
        ldy radh,x
        jsr setsp_
        lda #LGREY
        cpx rcur
        bne +
        lda #WHITE
+       ldx grow
        ldy #9
        jsr print
        inc ig
        lda ig
        cmp rnum
        bne -
        lda rcur                 ; OK, Cancel: picked?
        sec
        sbc rnum
        bcs +
        lda #$ff
+       sta dsel
        jsr dbtns
rkey    jsr getkey
        cmp #K_DOWN
        bne +
        ldx rcur
        inx
        lda rnum
        clc
        adc #2
        sta tt
        cpx tt
        bcc ++
        ldx #0
++      stx rcur
        jmp rmove
+       cmp #K_UP
        bne +
        dec rcur
        bpl rmove
        ldx rnum
        inx
        stx rcur
        jmp rmove
+       cmp #K_RIGHT
        beq +
        cmp #K_LEFT
        bne ++
+       lda dsel                 ; (between the buttons)
        bmi rkey
        eor #1
        clc
        adc rnum
        sta rcur
        jmp rdraw
++      cmp #K_BACK
        beq rcancel
        cmp #K_RET
        bne rkey
        lda dsel
        cmp #1
        beq rcancel
        clc
        rts
rcancel sec
        rts
rmove   lda rcur                 ; on a choice: that one's on
        cmp rnum
        bcs +
        sta rpick
+       jmp rdraw
dradio  !byte 7, 9, WHITE, 2, $ff, 13
        !fill 70, 0
dr_btn  !byte 6
        !text "      OK     ", 0
        !byte 21
        !text "    Cancel   ", 0
dr_end
radl    !fill 12, 0
radh    !fill 12, 0
rnum    !byte 0
rpick   !byte 0
rcur    !byte 0

; ------------------------------------------------------------------ the games folder

; foldnew: carry set if the list isn't from gfolder
foldnew ldx #0
-       lda gfolder,x
        cmp ufolder,x
        bne ++
        cmp #0
        beq +
        inx
        bne -
+       clc
        rts
++      sec
        rts

; foldval: gb2 = the folder for its field; foldtxt: its last A letters, with
; a ... first when it's longer
foldval lda #12
foldtxt sta tt
        lda #<gfolder
        sta zd
        lda #>gfolder
        sta zd+1
        lda gfolder
        bne pathtxt
        lda #<gpath              ; (none picked: where they were found)
        sta zd
        lda #>gpath
        sta zd+1
        lda gpath
        bne pathtxt
        lda #<s_deff
        sta zd
        lda #>s_deff
        sta zd+1
pathtxt ldy #$ff                 ; the path at zd, tt letters at most, to gb2
-       iny
        lda (zd),y
        bne -
        cpy tt
        bcc +
        beq +
        tya                      ; from its end: tt - 1 letters
        sec
        sbc tt
        clc
        adc #1
        tay
        ldx #1
        lda #$eb
        sta gb2
        bne ++
+       ldy #0
        ldx #0
++
-       lda (zd),y
        beq +
        jsr asc2ck
        sta gb2,x
        iny
        inx
        bne -
+       sta gb2,x
        rts

; refind: the games again, from gfolder; none: ngames = 0
refind  lda #<t_reading
        ldy #>t_reading
        ldx #YELLOW
        jsr gmsg
        jsr usefold
        jsr findgames
        bcs +
        jsr loadlist
        jmp ++
+       lda #0
        sta ngames
        sta gpath
++      lda #0
        sta vcur
        sta cur
        sta gfav
        sta nogseen
        rts
usefold ldx #PATHL - 1
-       lda gfolder,x
        sta ufolder,x
        dex
        bpl -
        rts
; loadlist: the games findgames found: their info, settings, favorites
loadlist
        jsr getpaths
        jsr readheads
        jsr idxread
        lda inifile              ; (no settings file yet: v0.11's MENU line
        bne +                    ; counted; only once)
        inc inifile
        ldx #MI
        jsr svone
+       jsr mapply
        jmp svall

; nogames: No Games Found, over the empty list. Look Again, Folder, Quit
nogames_
        lda #<d_nogm
        ldy #>d_nogm
        jsr dbox
        ldx #8
        ldy #5
        lda #LGREY
        jsr text
        !text "No games in this folder:", 0
        lda #30
        jsr foldtxt
        lda #<gb2
        ldy #>gb2
        jsr setsp_
        ldx #9
        ldy #5
        lda #WHITE
        jsr print
        ldx #11
        ldy #5
        lda #LGREY
        jsr text
        !text "Copy .c26 games there, or pick", 0
        ldx #12
        ldy #5
        lda #LGREY
        jsr text
        !text "Folder to use another one.", 0
        jsr dask
        cmp #1
        beq +
        cmp #2
        bne ++
        jmp quit
++      cmp #0
        bne ++                   ; (<-: the empty list)
        jsr refind
        jmp mainpage
++      jsr frame_
        lda #1
        sta nogseen
        jmp mainpage
+       jsr picker
        jsr foldnew
        bcc +
        lda #22
        sta gmrow
        jsr refind
+       jmp mainpage
d_nogm  !byte 6, 11, LRED, 3, 0, 14
        !text "No Games Found", 0
        !byte 5
        !text " Look Again ", 0
        !byte 19
        !text " Folder ", 0
        !byte 29
        !text " Quit ", 0

; ------------------------------------------------------------------ the folder picker
; picker: gfolder = the folder picked with F1 (<-: as it was)
picker  ldx #0                   ; start where the games are, in the folder above
        lda gfolder
        beq +
-       lda gfolder,x
        sta ppath,x
        beq ++
        inx
        bne -
+
-       lda gpath,x
        sta ppath,x
        beq ++
        inx
        bne -
++      dex                      ; (it ends with a /)
        bmi +
        lda ppath,x
        cmp #'/'
        beq +
        lda #'/'
        sta ppath+1,x
        lda #0
        sta ppath+2,x
+       lda ppath
        bne +
        jsr pkdrv0
+       jsr pkread
        bcc pkshow
        jsr pkdrv0               ; (gone: the first drive)
        jsr pkread
pkshow  lda #0
        ldx pnum                 ; (an empty one: on the drive)
        bne +
        lda #$ff
+       sta psel
pkdraw0 jsr frame_
        lda #<t_gfold
        ldy #>t_gfold
        jsr setsp_
        jsr gtbar
        ldx #3
        ldy #1
        lda #LGREY
        jsr text
        !text "Drive", 0
pkdraw  ldx #5
        jsr clrrow
        lda #<ppath              ; the path
        sta zd
        lda #>ppath
        sta zd+1
        lda #38
        sta tt
        jsr pathtxt
        lda #<gb2
        ldy #>gb2
        jsr setsp_
        ldx #5
        ldy #1
        lda #LGREY
        jsr print
        jsr pkdrvn               ; the drive, as a drop-down
        lda #3
        sta crow
        lda #0
        sta con
        lda psel
        cmp #$ff
        bne +
        inc con
+       lda #<gb1
        ldy #>gb1
        jsr cfield
        ldx crow
        lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        ldy #34
        lda #$60
        ldx #DGREY
        bit con                  ; (con: 0 or 1)
        pha
        lda con
        beq +
        ldx #CYAN
        pla
        ora #$80
        pha
+       pla
        jsr sbput
        ldx #7                   ; the page with psel on it
-       jsr clrrow
        inx
        cpx #7 + PROWS
        bne -
        lda psel
        cmp #$ff
        bne +
        lda #0
+       ldx #0
        sec
-       inx
        sbc #2 * PROWS
        bcs -
        stx gpage
        adc #2 * PROWS
        sta tt
        lda psel
        cmp #$ff
        bne +
        lda #0
+       sec
        sbc tt
        sta ptop
        sta di
pkrow   lda di
        cmp pnum
        bcc *+5
        jmp pkstat
        sec
        sbc ptop
        cmp #2 * PROWS
        bcc *+5
        jmp pkstat
        ldy #1                   ; the second column
        cmp #PROWS
        bcc +
        sbc #PROWS
        ldy #20
+       sty gkx
        clc
        adc #7
        sta drow
        ldx di
        lda pord,x
        jsr pkptr
        ldy #0
        lda (tp),y
        tax
        lda pkcol,x
        sta gcol
        ldy #1                   ; the name: 18 letters, filled up
        ldx #0
-       lda (tp),y
        beq +
        jsr asc2ck
        sta gb3,x
        iny
        inx
        cpx #18
        bne -
+       lda #32
-       cpx #18
        bcs +
        sta gb3,x
        inx
        bne -
+       lda #0
        sta gb3+18
        ldy #0
        lda (tp),y
        bne +
        lda #$1f                 ; <- UP
        sta gb3
+       lda di
        cmp psel
        bne +
        lda #$80
        sta prev
        lda #CYAN
        sta gcol
+       lda #<gb3
        ldy #>gb3
        jsr setsp_
        ldx drow
        ldy gkx
        lda gcol
        jsr print
        lda #0
        sta prev
        inc di
        jmp pkrow
pkstat  lda #<gb1
        ldy #>gb1
        jsr gst
        lda pnum
        jsr gnum
        lda #<t_items
        ldy #>t_items
        jsr gstr
        lda pnum                 ; (1 Item)
        cmp #1
        bne +
        ldx gn
        dex
        lda #0
        sta gb1,x
+
        jsr bst
        lda #<gb1
        ldy #>gb1
        ldx #LBLUE
        jsr badd
        lda #<gb2
        ldy #>gb2
        jsr gst
        lda #<t_page_
        ldy #>t_page_
        jsr gstr
        lda gpage
        jsr gnum
        lda #<t_slash_
        ldy #>t_slash_
        jsr gstr
        ldx #0
        lda pnum                 ; (0 items: page 1 of 1)
        beq +
        sec
        sbc #1
+       sec
-       inx
        sbc #2 * PROWS
        bcs -
        txa
        jsr gnum
        lda #<gb2
        ldy #>gb2
        ldx #LBLUE
        jsr badd
        ldx #23
        jsr bdraw
        ldx #22
        lda #<t_pkhint
        ldy #>t_pkhint
        jsr setsp_
        lda #MGREY
        jsr gcent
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
        jsr pgword
pkkey   jsr getkey
        cmp #K_BACK
        bne +
        jmp cdgames              ; as it was
+       cmp #K_F1
        bne +
        ldx #0                   ; this folder
-       lda ppath,x
        sta gfolder,x
        beq ++
        inx
        bne -
++      jmp cdgames
+       cmp #K_RET
        bne +
        jmp pkopen
+       cmp #K_DOWN
        bne +
        ldx psel
        inx
        cpx pnum
        bcc pkgo
        bcs pkkey
+       cmp #K_UP
        bne +
        ldx psel
        cpx #$ff
        beq pkkey
        dex                      ; (past the first: the drive)
pkgo    stx psel
        jmp pkdraw
+       ldx psel
        cpx #$ff
        beq pkkey
        cmp #K_RIGHT
        bne +
        lda psel
        clc
        adc #PROWS
pkgo2   bcs pklast
        cmp pnum
        bcs pklast
        tax
        jmp pkgo
pklast  ldx pnum
        dex
        jmp pkgo
+       cmp #K_LEFT
        bne +
        lda psel
        sec
        sbc #PROWS
        bcs ++
        lda #0
++      tax
        jmp pkgo
+       cmp #K_PLUS
        bne +
        lda psel
        clc
        adc #2 * PROWS
        jmp pkgo2
+       cmp #K_MINUS
        bne +
        lda psel
        sec
        sbc #2 * PROWS
        bcs ++
        lda #0
++      tax
        jmp pkgo
+       cmp #$30
        bcs +
        jmp pkkey
+       sta tt                   ; a letter: the next name with it
        ldx psel
-       inx
        cpx pnum
        bcc +
        ldx #0
+       lda pord,x
        jsr pkptr
        ldy #1
        lda (tp),y
        jsr upcase
        cmp tt
        beq +
        cpx psel
        bne -
        jmp pkkey
+       jmp pkgo
; RETURN: into the folder, up, or the drives
pkopen  lda psel
        cmp #$ff
        bne +
        jmp pkdrive
+       tax
        lda pord,x
        jsr pkptr
        ldy #0
        lda (tp),y
        beq pkup
        cmp #1
        beq +
        jmp pkkey                ; (a file)
+       ldx #$ff                 ; ppath + name + /
-       inx
        lda ppath,x
        bne -
        stx psave
        ldy #1
-       lda (tp),y
        beq +
        cpx #PATHL - 2
        bcs pklong
        sta ppath,x
        inx
        iny
        bne -
+       lda #'/'
        sta ppath,x
        lda #0
        sta ppath+1,x
        jsr pkread
        bcs pklong
        jmp pkshow
pklong  ldx psave                ; too long, or it can't be read: stay
        lda #0
        sta ppath,x
        jsr pkread
        jmp pkshow
pkup    ldx #$ff
-       inx
        lda ppath,x
        bne -
        dex                      ; (its last /)
-       dex
        lda ppath,x
        cmp #'/'
        bne -
        lda #0
        sta ppath+1,x
        jsr pkread
        jmp pkshow
psave   !byte 0

; pkdrive: the drives' drop-down
pkdrive jsr pkdrvs
        lda nlist
        cmp #11
        bcc +
        lda #10
+       sta rnum
        ldx #0
        stx rpick
-       stx ig                   ; their names: SD Card, USB1, FTP Server
        txa
        jsr pkdname
        ldx ig
        lda ndl,x
        sta radl,x
        lda ndh,x
        sta radh,x
        jsr pkisdrv              ; (the one we're on)
        bne +
        stx rpick
+       inx
        cpx rnum
        bne -
        lda #<t_drive
        ldy #>t_drive
        jsr radio
        bcs +
        ldx rpick
        jsr pksetd
        jsr pkread
+       jmp pkshow
; pkdrvs: lists = the drives (NAMEL each), nlist
pkdrvs  lda #$11
        jsr cmd2
        lda #'/'
        jsr addch
        jsr cdsend
        lda #<lists
        sta tp
        lda #>lists
        sta tp+1
        jsr dirlist1
        ldx #0                   ; the FTP server isn't in the Ultimate's list:
-       cpx nlist                ; add it if there is one
        bcs +
        txa
        jsr drvptr
        ldy #0
        lda (zd),y
        jsr upcase
        cmp #$46
        bne ++
        iny
        lda (zd),y
        jsr upcase
        cmp #$54
        beq +++                  ; (it is, here)
++      inx
        bne -
+       cpx #MAXN
        bcs +++
        lda #<s_ftp
        ldy #>s_ftp
        jsr cdpath
        bcs +++
        lda nlist
        jsr drvptr
        ldy #3
-       lda s_ftp+1,y
        sta (zd),y
        dey
        bpl -
        inc nlist
+++     rts
; drvptr: zd = drive A's name in lists (X kept)
drvptr  jsr name32
        clc
        adc #<lists
        sta zd
        tya
        adc #>lists
        sta zd+1
        rts
pkdrv0  jsr pkdrvs               ; the first drive
        ldx #0
pksetd  txa                      ; ppath = /drive X/
        jsr name32
        clc
        adc #<lists
        sta zd
        tya
        adc #>lists
        sta zd+1
        lda #'/'
        sta ppath
        ldy #0
-       lda (zd),y
        beq +
        sta ppath+1,y
        iny
        bne -
+       lda #'/'
        sta ppath+1,y
        lda #0
        sta ppath+2,y
        rts
; pkisdrv: Z set if ppath is on drive X (X kept)
pkisdrv txa
        jsr name32
        clc
        adc #<lists
        sta zd
        tya
        adc #>lists
        sta zd+1
        ldy #0
-       lda (zd),y
        beq +
        jsr upcase
        sta tt
        lda ppath+1,y
        jsr upcase
        cmp tt
        bne ++
        iny
        bne -
+       lda ppath+1,y
        cmp #'/'
++      rts
; pkdname: drive A's name for people, in dnames + A * 12 (11 letters)
pkdname sta tt
        jsr name32
        clc
        adc #<lists
        sta zd
        tya
        adc #>lists
        sta zd+1
        ldx tt
        lda ndl,x
        sta zm
        lda ndh,x
        sta zm+1
        jmp drvtext
ndl     !for i, 0, 10 { !byte <(dnames + i * 12) }
ndh     !for i, 0, 10 { !byte >(dnames + i * 12) }
; drvtext: the drive's name at zd (ends with 0 or /) to zm: SD Card, FTP
; Server, or as it is
drvtext ldy #0
-       lda (zd),y
        beq +
        cmp #'/'
        beq +
        jsr asc2ck
        sta (zm),y
        iny
        cpy #11
        bne -
+       lda #0
        sta (zm),y
        ldx #0
        cpy #2
        beq +
        cpy #3
        bne ++
        ldy #0
        lda (zd),y
        and #$df
        cmp #'F'
        bne ++
        ldx #s_ftpn - s_sdn
+       ldy #0
-       lda s_sdn,x
        sta (zm),y
        beq ++
        inx
        iny
        bne -
++      rts
s_sdn   !text "SD Card", 0
s_ftpn  !text "FTP Server", 0
pkdrvn  lda #<(ppath + 1)        ; gb1 = the drive ppath is on
        sta zd
        lda #>(ppath + 1)
        sta zd+1
        lda #<gb1
        sta zm
        lda #>gb1
        sta zm+1
        jmp drvtext

; pkread: the folder ppath: entries to PK, sorted: <- UP, folders, files.
; Carry set if it can't be opened
pkread  lda #0
        sta pnum
        lda #<ppath
        ldy #>ppath
        jsr cdpath
        bcc +
        rts
+       ldx #0                   ; below the drive's top: a way up
        ldy #0
-       lda ppath,x
        beq +
        cmp #'/'
        bne ++
        iny
++      inx
        bne -
+       cpy #3
        bcc +
        lda #<s_up
        sta zd
        lda #>s_up
        sta zd+1
        lda #0                   ; (kind 0)
        jsr pkadd
+       lda #$13                 ; OPEN_DIR
        jsr cmd2
        lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jsr udo
        jsr uok
        bcs pksort
        lda #$14                 ; READ_DIR
        jsr cmd2
        jsr ucmd
pknext  lda #<entry
        sta dp
        lda #>entry
        sta dp+1
        lda #0
        sta cnt
        sta cnt+1
        jsr uread
        lda cnt
        cmp #2
        bcc ++
        ldx cnt
        lda #0
        sta entry,x
        lda entry+1              ; (.names: not shown)
        cmp #'.'
        beq ++
        lda entry
        and #$06                 ; (hidden, system)
        bne ++
        lda #<(entry + 1)
        sta zd
        lda #>(entry + 1)
        sta zd+1
        lda entry
        and #$10
        beq +
        lda #1
        bne +++
+       lda #2
+++     ldx pnum
        cpx #MAXP
        bcs ++
        jsr pkadd
++      jsr uack
        cmp #$30
        bne pksort
        jsr unext
        jmp pknext
; insertion sort: by kind, then name
pksort  ldx #0
        stx bi
ps1     lda bi
        cmp pnum
        bcs ps9
        jsr pkptr                ; (entry bi: tp)
        lda tp
        sta zm
        lda tp+1
        sta zm+1
        ldx bi
ps2     cpx #0
        beq ps8
        lda pord-1,x
        jsr pkptr
        ldy #0
-       lda (tp),y
        jsr upcase
        sta tt
        lda (zm),y
        jsr upcase
        cmp tt
        bcc +
        bne ps8
        iny
        cpy #63
        bcs ps8
        cmp #0
        bne -
        cpy #1                   ; (kind 0 isn't the name's end)
        beq -
        bne ps8
+       lda pord-1,x
        sta pord,x
        dex
        jmp ps2
ps8     lda bi
        sta pord,x
        inc bi
        jmp ps1
ps9     clc
        rts
pkadd   pha                      ; kind A, the name at zd
        lda pnum
        jsr pkptr
        pla
        ldy #0
        sta (tp),y
-       lda (zd),y
        iny
        sta (tp),y
        cmp #0
        beq +
        cpy #62
        bne -
        iny
        lda #0
        sta (tp),y
+       inc pnum
        rts
pkptr   sta ptt                  ; tp = PK + A * 64 (X kept)
        lsr
        lsr
        clc
        adc #>PK
        sta tp+1
        lda ptt
        and #3
        lsr
        ror
        ror
        clc
        adc #<PK
        sta tp
        bcc +
        inc tp+1
+       rts
ptt     !byte 0
psel    !byte 0                  ; $ff: the drive
pnum    !byte 0
ptop    !byte 0
ppath   !fill PATHL + 2, 0
pkcol   !byte YELLOW, LBLUE, DGREY

h_menu  !text "Menu", 0
h_favs  !text "Favorites", 0
h_new   !text "New Games Start With", 0
h_joy   !text "Joystick", 0
h_sw    !text "The 2600's Switches", 0
h_joys  !text "Joysticks", 0
n_tcard !text "Title Card", 0
n_rand  !text "Random Game", 0
n_fold  !text "Games Folder", 0
n_def   !text " Default Settings ", 0
n_ask   !text "Ask to Remove", 0
n_tv    !text "TV", 0
n_left  !text "Left Difficulty", 0
n_right !text "Right Difficulty", 0
n_p1    !text "Player 1", 0
n_p2    !text "Player 2", 0
o_show  !text "Show It", 0
o_play  !text "Play It", 0
o_color !text "Color", 0
o_bw    !text "B & W", 0
o_b     !text "B (Easy)", 0
o_a     !text "A (Hard)", 0
o_port2 !text "Port 2", 0
o_port1 !text "Port 1", 0
t_cfg   !text "Config", 0
t_cfg_  !text "Config: ", 0
t_group !text "Group ", 0
t_star  !text "*", 0
t_lbr   !text "[", 0
t_box   !text "[ ]", 0
t_roff  !text "( )", 0
t_ron   !byte $28, $c0, $29, 0
t_ronr  !byte $28, $5d, $29, 0
t_rhint !text "RETURN Picks One.", 0
t_htc   !text "A game's big name while it loads.", 0
t_hrand !text "What F3 does with the one it picks.", 0
t_hask  !text "Ask before removing a favorite.", 0
t_hnew  !text "A game's own Config comes first.", 0
t_hdef  !text "All of these as they first were.", 0
t_hgame !text "For this game only.", 0
t_hgdef !text "This game's as they first were.", 0
t_svflash !text "Saved: Flash", 0
t_svgame !text "Saved: This Game", 0
t_cant  !text "Can't Save", 0
t_items !text " Items", 0
t_pkhint !text "F1 uses the folder you are in.", 0
t_use   !text "Use This Folder", 0
t_f1    !text "F1", 0
t_drive !text "Drive", 0
k_conf  !byte 24, 1
        !text "Save", 0, "Undo", 0, "Back", 0, "Help", 0
        }
dnames  !fill 11 * 12, 0
s_up    !text "  UP", 0              ; (ASCII; its arrow is put in)
s_ftp   !text "/ftp", 0
s_deff  !text "/SD/c64u-2600/games/", 0

; ------------------------------------------------------------------ the settings file
; /Flash/saves/C64U2600.INI (the GUI standard): a line each, NAME=VALUE.
; iniread: the menu's settings from it; no file: inifile = 0, and the MENU
; line v0.11 kept in GAMES.IDX counts
iniread jsr inidef
        lda #0
        sta inifile
        jsr inicd
        bcs +
        jsr iniget
        bcc ++
+       jmp inisv
++      inc inifile
        ldx #0                   ; the lines
inl1    ldy #0                   ; X = where the line starts (256 at most)
        stx inix
inl2    lda ini_kl,y             ; each name
        sta zm
        lda ini_kh,y
        sta zm+1
        sty iniy
        ldx inix
        ldy #0
-       lda (zm),y
        beq inhit
        cmp idxbuf,x
        bne +
        inx
        iny
        bne -
+       ldy iniy
        iny
        cpy #INIK
        bne inl2
innext  ldx inix                 ; the next line
-       lda idxbuf,x
        beq inisv
        inx
        beq inisv
        cmp #$0d
        beq inl1
        cmp #$0a
        beq inl1
        bne -
inhit   lda iniy
        cmp #INIK - 1
        beq infold
        tay                      ; a bit: its first letter says which
        lda idxbuf,x
        cmp ini_v,y
        bne innext
        lda ini_sw,y
        bne +
        lda cfg_swb+MI
        eor ini_m,y
        sta cfg_swb+MI
        jmp innext
+       lda cfg_sw+MI
        ora ini_m,y
        sta cfg_sw+MI
        jmp innext
infold  ldy #0
-       lda idxbuf,x
        beq +
        cmp #$0d
        beq +
        cmp #$0a
        beq +
        cpy #PATHL - 1
        beq +
        sta gfolder,y
        inx
        iny
        bne -
+       lda #0
        sta gfolder,y
        jmp innext
inisv   ldx #MI                  ; as it's saved
        jsr svone
        ldx #PATHL - 1
-       lda gfolder,x
        sta sfolder,x
        dex
        bpl -
        rts
inidef  lda #$0b                 ; color, B / B
        sta cfg_swb+MI
        lda #0
        sta cfg_sw+MI
        sta cfg_st+MI
        sta gfolder
        rts
inix    !byte 0
iniy    !byte 0
; names; the value's first letter that isn't the default (TV's B), its bit
ini_kl  !byte <ik_tc, <ik_rnd, <ik_ask, <ik_tv, <ik_l, <ik_r, <ik_p1, <ik_fold
ini_kh  !byte >ik_tc, >ik_rnd, >ik_ask, >ik_tv, >ik_l, >ik_r, >ik_p1, >ik_fold
INIK    = * - ini_kh
ini_v   !text "NPNBAA1"
ini_sw  !byte 1, 1, 1, 0, 0, 0, 1
ini_m   !byte 2, 4, NOASK, $08, $40, $80, 1
ini_on  !byte <iv_off, <iv_play, <iv_off, <iv_bw, <iv_a, <iv_a, <iv_1
ini_onh !byte >iv_off, >iv_play, >iv_off, >iv_bw, >iv_a, >iv_a, >iv_1
ini_of  !byte <iv_on, <iv_show, <iv_on, <iv_color, <iv_b, <iv_b, <iv_2
ini_ofh !byte >iv_on, >iv_show, >iv_on, >iv_color, >iv_b, >iv_b, >iv_2
ik_tc   !text "TITLECARD=", 0
ik_rnd  !text "RANDOM=", 0
ik_ask  !text "ASKREMOVE=", 0
ik_tv   !text "TV=", 0
ik_l    !text "LEFT=", 0
ik_r    !text "RIGHT=", 0
ik_p1   !text "PLAYER1=", 0
ik_fold !text "GAMES=", 0
iv_off  !text "NO", 0
iv_on   !text "YES", 0
iv_play !text "PLAY", 0
iv_show !text "SHOW", 0
iv_bw   !text "B&W", 0
iv_color !text "COLOR", 0
iv_a    !text "A", 0
iv_b    !text "B", 0
iv_1    !text "1", 0
iv_2    !text "2", 0
ik_fmt  !text "FORMAT=1", $0d, 0
s_inid  !text "/Flash/saves", 0
s_flash !text "/Flash", 0
s_saves !text "saves", 0
s_inif  !text "C64U2600.INI", 0

inicd   lda #<s_inid
        ldy #>s_inid
        jmp cdpath
; iniget: the file to idxbuf (255 bytes at most), a 0 after it; inlen
iniget  lda #$02                 ; OPEN_FILE, read
        jsr cmd2
        lda #$01
        jsr addch
        jsr inifn
        bcs +
        lda #$04                 ; READ_DATA
        jsr cmd2
        lda #255
        jsr addch
        lda #0
        jsr addch
        lda #<idxbuf
        sta dp
        lda #>idxbuf
        sta dp+1
        lda #0
        sta cnt
        sta cnt+1
        jsr udo
        jsr fclose
        ldx cnt
        stx inlen
        lda #0
        sta idxbuf,x
        clc
+       rts
inifn   lda #<s_inif             ; the command + the file's name; carry set
        sta sp                   ; if it didn't work
        lda #>s_inif
        sta sp+1
        jsr addstr
inigo   lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jsr udo
        jmp uok
inlen   !byte 0

; inisave: write it, read it back, compare. Carry set if it isn't there as
; it should be. (Back in the games folder after)
inisave jsr inisav1
        php
        lda gpath
        beq +
        jsr cdgames
+       plp
        rts
inisav1 jsr inicd
        bcc +
        lda #<s_flash            ; no saves folder yet: make it
        ldy #>s_flash
        jsr cdpath
        lda #$16
        jsr cmd2
        lda #<s_saves
        sta sp
        lda #>s_saves
        sta sp+1
        jsr addstr
        jsr inigo
        jsr inicd
        bcc +
        rts
+       ldx #0                   ; the text: to inibuf
        stx inlen
        lda #<ik_fmt
        ldy #>ik_fmt
        jsr inicat
        lda #0
        sta iniy
-       ldy iniy
        lda ini_kl,y
        ldx ini_kh,y
        jsr inicatx
        ldy iniy
        cpy #INIK - 1
        beq ++
        lda ini_sw,y
        bne +
        lda cfg_swb+MI
        and ini_m,y
        cpy #3                   ; (TV: the bit on is the default)
        bne +++
        eor #$08
        jmp +++
+       lda cfg_sw+MI
        and ini_m,y
+++     cmp #0                   ; (the flags are cpy's on one way here)
        beq +
        lda ini_on,y
        ldx ini_onh,y
        jmp +++
+       lda ini_of,y
        ldx ini_ofh,y
+++     jsr inicatx
        jsr inicr
        inc iniy
        jmp -
++      lda #<gfolder
        ldy #>gfolder
        jsr inicat
        jsr inicr
        lda #$02                 ; OPEN_FILE: write, create always
        jsr cmd2
        lda #$0a
        jsr addch
        jsr inifn
        bcc +
        rts
+       lda #0
        sta inix
-       lda #$05                 ; WRITE_DATA, 64 bytes at a time
        jsr cmd2
        lda #0
        jsr addch
        jsr addch
--      ldx inix
        cpx inlen
        beq +
        lda inibuf,x
        jsr addch
        inc inix
        lda cmdlen
        cmp #68
        bne --
+       jsr iwsend
        bcs +
        lda inix
        cmp inlen
        bne -
        clc
+       php
        jsr fclose
        plp
        bcs inibad
        lda inlen
        sta inix
        jsr iniget               ; and back
        bcs inibad
        ldx inlen
        cpx inix
        bne inibad
-       dex
        cpx #$ff
        beq +
        lda inibuf,x
        cmp idxbuf,x
        beq -
inibad  sec
        rts
+       clc
        rts
inicatx stx inixx                ; A, X = the text
        ldy inixx
inicat  sta sp
        sty sp+1
        ldy #0
        ldx inlen
-       lda (sp),y
        beq +
        sta inibuf,x
        inx
        beq ++                   ; (never: 9 short lines and a path)
        iny
        bne -
+       stx inlen
++      rts
inicr   ldx inlen
        lda #$0d
        sta inibuf,x
        inc inlen
        rts
inixx   !byte 0
