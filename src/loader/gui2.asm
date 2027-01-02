; C64U 2600 LOADER - v0.2's game page (gui.asm has the parts it's made of)
; by Chris Kewl

        !convtab "ck.ct" {
; ------------------------------------------------------------------ the game page
gamepage
        lda #SC_GP
        sta scrid
        jsr mkview               ; (its place in the list)
        jsr gpfrm                ; the screen first, then what goes in it
        lda #<t_rgame
        ldy #>t_rgame
        ldx #YELLOW
        jsr gmsg
        lda #0
        jsr wkarm
        lda cur
        sta ig
        jsr gameptr
        jsr readhdr
        ldy #63
        lda (tp),y
        sta gpbad
        jsr picinfo              ; pictures to show?
        jsr wkend
        bne +
        jsr gpfrm
+       lda cur
        jsr gameptr
        jsr gtitle
        jsr byline
        ldx #4
        ldy #1
        lda #WHITE
        jsr text
        !text "About This Game", 0
        lda #0
        sta di
-       ldx di                   ; the values
        lda gpl,x
        sta sp
        lda gph,x
        sta sp+1
        txa
        clc
        adc #6
        tax
        ldy #3
        lda #MGREY
        jsr print
        ldx di
        cpx #0
        bne +
        jsr released             ; (December 8, 2023)
        jmp ++
+       lda gpkl,x
        ldy gpkh,x
        ldx #24
        stx flen
        jsr gfield
++      ldx #30
        stx flen
        lda di
        clc
        adc #6
        tax
        lda #<fbuf
        sta sp
        lda #>fbuf
        sta sp+1
        ldy #15
        lda #LGREY
        jsr print
        inc di
        lda di
        cmp #8
        bne -
        ldx #15
        ldy #1
        lda #WHITE
        jsr text
        !text "This Game Starts With", 0
        ldx #17
        ldy #3
        lda #MGREY
        jsr text
        !text "TV", 0
        ldx #18
        ldy #3
        lda #MGREY
        jsr text
        !text "Difficulty", 0
        ldx #19
        ldy #3
        lda #MGREY
        jsr text
        !text "Player 1", 0
        ldx cur
        lda cfg_swb,x
        and #8
        beq +
        ldx #17
        ldy #15
        lda #LGREY
        jsr text
        !text "Color", 0
        jmp ++
+       ldx #17
        ldy #15
        lda #LGREY
        jsr text
        !text "B & W", 0
++      ldx cur                  ; B / B: bit 6 left A, bit 7 right A
        ldy #66
        lda cfg_swb,x
        asl
        bpl +
        ldy #65
+       sty gpdif
        ldy #66
        lda cfg_swb,x
        bpl +
        ldy #65
+       sty gpdif+4
        lda #<gpdif
        sta sp
        lda #>gpdif
        sta sp+1
        ldx #18
        ldy #15
        lda #LGREY
        jsr print
        ldx cur                  ; the ports
        lda cfg_sw,x
        and #1
        eor #1
        clc
        adc #$31
        sta gpport+14
        pha
        ldx #19
        jsr gpprt
        pla
        eor #3
        sta gpport+14
        lda hdr+6
        and #4
        beq +
        ldx #20
        jsr gpprt
        ldx #20
        ldy #3
        lda #MGREY
        jsr text
        !text "Player 2", 0
+       lda gpbad
        beq gphint
        lda #<t_back_
        ldy #>t_back_
        bne +
gphint  lda #<t_plays
        ldy #>t_plays
+       sta sp
        sty sp+1
        ldx #22
        jsr ghint
gpstat  jsr gpbar
        lda #0                   ; keys: F1, F3 gray if there's nothing
        ldx gpbad
        beq +
        ora #3
+       ldx npics
        bne +
        ora #2
+       sta gkoff
        lda #<k_game
        ldy #>k_game
        jsr gkeys
        ldx cur
        lda cfg_st,x
        and #2
        beq gpkeys
        ldx #24
        jsr cstar
gpkeys  jsr getkey
        cmp #K_F1
        beq gpplay
        cmp #K_RET
        beq gpplay
        cmp #K_F3
        bne +
        lda npics
        beq gpkeys
        lda gpbad
        bne gpkeys
        jmp picview
+       cmp #K_F5
        bne +
        jmp cfgpage
+       cmp #K_F7
        bne +
        jmp howto
+       cmp #K_STAR
        bne +
        jsr togfav
        bcc ++
        inc mwarn
++      jmp gamepage
+       cmp #K_BACK
        bne gpkeys
        jmp mainpage
gpplay  lda gpbad
        bne gpkeys
        jmp rungame
gpfrm   jsr frame_               ; its title bar and keys
        lda #23
        sta gmrow
        lda cur
        jsr gameptr
        jsr gtitle
        jsr gtbar
        lda #0
        sta gkoff
        lda #<k_game
        ldy #>k_game
        jmp gkeys
gpprt   lda #<gpport
        sta sp
        lda #>gpport
        sta sp+1
        ldy #15
        lda #LGREY
        jmp print

; gpbar: 7 Shots, the heart, 1 of 54; or why it can't start
gpbar   lda mwarn
        beq +
        lda #0
        sta mwarn
        lda #<t_notsv
        ldy #>t_notsv
        ldx #LRED
        jmp gmsg
+       lda gpbad
        beq gpb2
        cmp #1
        beq +
        lda #<t_kind_
        ldy #>t_kind_
        ldx #LRED
        jmp gmsg
+       lda cur
        jsr gameptr
        lda #<gb1
        ldy #>gb1
        jsr gst
        lda #<t_needs
        ldy #>t_needs
        jsr gstr
        ldy #61
        lda (tp),y
        jsr gnum
        lda #<t_dot_
        ldy #>t_dot_
        jsr gstr
        ldy #62
        lda (tp),y
        jsr gnum
        lda #<gb1
        ldy #>gb1
        ldx #LRED
        jmp gmsg
gpb2    jsr bst
        lda #<gb2
        ldy #>gb2
        jsr gst
        lda npics
        bne +
        lda #<t_noshots
        ldy #>t_noshots
        jsr gstr
        jmp ++
+       jsr gnum
        lda #<t_shots_
        ldy #>t_shots_
        jsr gstr
        lda npics
        cmp #1
        bne ++
        ldx gn                   ; (1 Shot)
        dex
        lda #0
        sta gb2,x
++      lda #<gb2
        ldy #>gb2
        ldx #LBLUE
        jsr badd
        ldx cur
        lda cfg_sw,x
        and #FAVBIT
        beq +
        lda #<t_favorite
        ldy #>t_favorite
        ldx #LBLUE
        jsr badd
+       lda gfav                 ; (just removed on the favorites: no place)
        beq +
        ldx cur
        lda cfg_sw,x
        and #FAVBIT
        beq ++
+       jsr gplace
        lda #<gb1
        ldy #>gb1
        ldx #LBLUE
        jsr badd
++      ldx #23
        jmp bdraw

; byline: By A & B (the last comma), light green, centered under the title
byline  jsr byname
        bcs +
        ldx #2
        lda #LGREEN
        jmp gcent
+       rts
; byname: gb3 (and sp) = By A & B; carry set if the author isn't there
byname  ldx #34
        stx flen
        lda #<k_author
        ldy #>k_author
        jsr gfield
        ldx #30
        stx flen
        bcc +
        rts
+       lda #<gb3
        ldy #>gb3
        jsr gst
        lda #<t_by_
        ldy #>t_by_
        jsr gstr
        ldx #$ff                 ; the last ", "
        stx gt
-       inx
        lda fbuf,x
        beq +
        cmp #$2c
        bne -
        stx gt
        jmp -
+       ldx gt
        bmi +
        lda #0                   ; A, then " & ", then B
        sta fbuf,x
        txa
        pha
        lda #<fbuf
        ldy #>fbuf
        jsr gstr
        lda #<t_and
        ldy #>t_and
        jsr gstr
        pla
        sec                      ; (past ", ")
        adc #<(fbuf + 1)
        pha
        lda #>(fbuf + 1)
        adc #0
        tay
        pla
        jsr gstr
        jmp ++
+       lda #<fbuf
        ldy #>fbuf
        jsr gstr
++      lda #<gb3
        sta sp
        lda #>gb3
        sta sp+1
        clc
        rts

; released: RELEASED=YYYY-MM-DD as December 8, 2023 in fbuf (else as it is)
released
        lda #<k_rel
        ldy #>k_rel
        jsr gfield
        bcs rlx0
        lda fbuf+4
        cmp #$2d
        beq +
rlx0    rts
+
        lda fbuf+5               ; month 1-12
        and #1
        beq +
        lda #10
+       sta gt
        lda fbuf+6
        and #$0f
        clc
        adc gt
        beq rlx
        cmp #13
        bcs rlx
        sta gt
        ldx #0                   ; its name
-       dec gt
        beq +
--      lda months,x
        inx
        cmp #0
        bne --
        beq -
+       txa
        clc
        adc #<months
        sta sp
        lda #>months
        adc #0
        sta sp+1
        lda #<gb3
        ldy #>gb3
        jsr gst
        jsr gstrs
        lda #0                   ; the day, without its 0
        sta fbuf+10
        sta fbuf+4
        lda #<(fbuf + 9)
        ldy #>(fbuf + 9)
        ldx fbuf+8
        cpx #$30
        beq +
        lda #<(fbuf + 8)
        ldy #>(fbuf + 8)
+
        jsr gstr
        lda #<t_comma
        ldy #>t_comma
        jsr gstr
        lda #<fbuf
        ldy #>fbuf
        jsr gstr
        ldx gn
-       lda gb3,x
        sta fbuf,x
        dex
        bpl -
rlx     rts
months  !text "January ", 0, "February ", 0, "March ", 0, "April ", 0, "May ", 0, "June ", 0
        !text "July ", 0, "August ", 0, "September ", 0, "October ", 0, "November ", 0, "December ", 0
t_comma !text ", ", 0

gpbad   !byte 0
gpdif   !text "B / B", 0
gpport  !text "Joystick Port 2", 0
gpl     !byte <l_rel, <l_pub, <l_ver, <l_gen, <l_ply, <l_ctl, <l_reg, <l_lic
gph     !byte >l_rel, >l_pub, >l_ver, >l_gen, >l_ply, >l_ctl, >l_reg, >l_lic
gpkl    !byte 0, <k_pub, <k_ver, <k_genre, <k_players, <k_ctrl, <k_region, <k_lic
gpkh    !byte 0, >k_pub, >k_ver, >k_genre, >k_players, >k_ctrl, >k_region, >k_lic
l_rel   !text "Released", 0
l_pub   !text "Publisher", 0
l_ver   !text "Version", 0
l_gen   !text "Genre", 0
l_ply   !text "Players", 0
l_ctl   !text "Controls", 0
l_reg   !text "Region", 0
l_lic   !text "License", 0

        }

; what gui4.asm (Config) has to remember
PATHL   = 96
gfolder !fill PATHL, 0           ; the games folder, ASCII; "": c64u-2600/games
xv      !byte 0, 2, 0, 0, 2, 1, 0, 0, 2    ; (right after it: saved and undone together) look.asm's X_...
sfolder !fill PATHL, 0           ; as it's saved
xs      !fill XN, 0
ufolder !fill PATHL, 0           ; the one the list was read from
hpath   !fill PATHL, 0           ; the program's own folder, a / at the end
dpath   !fill PATHL + 8, 0       ; its games folder: hpath + games/
SVLEN   = 19
w_saved !fill SVLEN, 0           ; the settings file: when it was saved (2026-12-31 21:35:40; 0: not known),
w_kept  !fill SVLEN, 0           ; the newer backup that was turned down,
w_asked !byte 0                  ; 1: the question at the first save was asked
flnew   !byte 0                  ; 1: the file there is a newer program's: hands off
bkq     !byte 0                  ; to ask once the list is up: 1 a newer backup, 2 no settings here but a backup
nogseen !byte 0                  ; 1: No Games Found was put away
inifile !byte 0                  ; 1: the settings file was there (or v0.11's read)
; ovget: gui4.asm (CONFIG.OBJ) from the REU to OVL
ovget   ldx #6
-       lda ovregs,x
        sta $df02,x
        dex
        bpl -
        lda #0
        sta $df0a
        lda #$91
        sta $df01
        rts
ovregs  !byte <OVL, >OVL, 0, 0, ENGBANK + 1, <(OVLEND - OVL), >(OVLEND - OVL)
