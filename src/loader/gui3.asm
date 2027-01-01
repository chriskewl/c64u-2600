; C64U 2600 LOADER - v0.2's text pages: Help, a game's Help (with its Order
; page), About, Thanks, System Properties (docs/mockups/v0.2). Their fixed
; parts are in bodies.asm (tools/guibodies.py, from the drawings).
; by Chris Kewl

        !convtab "ck.ct" {
; body: the packed page at A/Y to rows 3-21
body    jsr scrbuf               ; (to BUFB: 760 codes, 760 colors)
        ldx #0
-       lda BUFB,x
        sta $0478,x
        lda BUFB + $100,x
        sta $0578,x
        lda BUFB + 760 - 256,x
        sta $0478 + 760 - 256,x
        lda BUFB + 760,x
        sta $d878,x
        lda BUFB + 760 + $100,x
        sta $d978,x
        lda BUFB + 1520 - 256,x
        sta $d878 + 760 - 256,x
        inx
        bne -
        rts

; rsplit: rows 3 to spend in another font (spfont: $17 the C64's lower case
; set, $15 its capitals; 0: no) - called all the time while a key is waited
; for. The rows above and below are empty: a few lines early or late is fine
rsplit  lda spfont
        beq +
        bit $d011
        bmi ++
        lda $d012
        cmp #71
        bcc ++
        cmp spend
        bcs ++
        lda spfont
        sta $d018
+       rts
++      lda #$18
        sta $d018
        rts
spfont  !byte 0
spend   !byte 0

; pgbars: the bar with Page n/m (hpage + 1 of pgn) and the keys; A/Y = the
; key that goes back (two letters)
pgbars  sta gkey
        sty gkey+1
        lda #<gb1
        ldy #>gb1
        jsr gst
        lda #<t_page_
        ldy #>t_page_
        jsr gstr
        ldx hpage
        inx
        txa
        jsr gnum
        lda #<t_slash_
        ldy #>t_slash_
        jsr gstr
        lda pgn
        jsr gnum
        lda #<gb1
        ldy #>gb1
        ldx #LBLUE
        jsr gmsg
        lda hpage                ; - Prev
        sta gt
        ldx #1
        lda #<t_minus
        ldy #>t_minus
        jsr pgcap
        ldx #4
        lda #<t_prev
        ldy #>t_prev
        jsr pgword
        ldx hpage                ; + Next
        inx
        txa
        sec
        sbc pgn
        sta gt
        ldx #11
        lda #<t_plus
        ldy #>t_plus
        jsr pgcap
        ldx #14
        lda #<t_next
        ldy #>t_next
        jsr pgword
        lda #1
        sta gt
        ldx #31
        lda gkey
        ldy gkey+1
        jsr pgcap
        ldx #34
        lda #<t_back
        ldy #>t_back
pgword  sta sp                   ; white, or gray if gt is 0
        sty sp+1
        lda #WHITE
pgw1    ldy gt
        bne +
        lda #DGREY
+       pha
        txa
        tay
        ldx #24
        pla
        jmp print
pgcap   sta sp                   ; the key itself: reversed
        sty sp+1
        lda #$80
        sta prev
        lda #CYAN
        jsr pgw1
        lda #0
        sta prev
        rts

; pgkey: a key. Another page: hpage is it, A = 0 (Z); Back: A = $ff; else
; A = the key
pgkey   jsr getkey
        cmp #K_PLUS
        beq pgnext
        cmp #K_RIGHT
        beq pgnext
        cmp #K_DOWN
        beq pgnext
        cmp #K_MINUS
        beq pgprev
        cmp #K_LEFT
        beq pgprev
        cmp #K_UP
        beq pgprev
        cmp #K_BACK
        bne +
        lda #$ff
+       rts
pgnext  ldx hpage
        inx
        cpx pgn
        bcs pgkey
        stx hpage
        lda #0
        rts
pgprev  lda hpage
        beq pgkey
        dec hpage
        lda #0
        rts
hpage   !byte 0
pgn     !byte 0

; ------------------------------------------------------------------ Help
help    lda #0
        jsr helpat
        jmp mainpage
helpat  sta hpage                ; (from page A + 1)
        lda #4
        sta pgn
        lda #23
        sta gmrow
hlshow  jsr frame_
        lda #<t_help
        ldy #>t_help
        jsr setsp_
        jsr gtbar
        ldx hpage
        lda hlb,x
        ldy hlbh,x
        jsr body
        lda #<t_f7
        ldy #>t_f7
        jsr pgbars
-       jsr pgkey
        beq hlshow
        cmp #$ff
        beq +
        cmp #K_F7
        bne -
+       rts
hlb     !byte <b_list, <b_game, <b_play, <b_conf
hlbh    !byte >b_list, >b_game, >b_play, >b_conf
setsp_  sta sp
        sty sp+1
        rts

; howto: a game's Help: its Order page if it has one, the keys while you
; play, then the game's own pages (loadinstr)
howto   lda cur
        cmp ilgame
        beq +
        jsr loadinstr
+       lda #0
        sta hpage
        ldx ipages
        inx
        stx pgn
        lda #23
        sta gmrow
htshow  jsr frame_
        lda #<gb3
        ldy #>gb3
        jsr gst
        lda #<t_help_
        ldy #>t_help_
        jsr gstr
        lda cur
        jsr gameptr
        jsr gtitle
        jsr gstrs
        lda #<gb3
        ldy #>gb3
        jsr setsp_
        jsr gtbar
        lda hpage                ; which page: the keys are page 1, or page 2
        sta hp2                  ; after an Order page (the game's first)
        ldx ibuy
        beq +
        eor #1
        cmp #2
        bcc +
        lda hpage
+       sta hp2
        cmp #0
        bne +
        lda #<b_play
        ldy #>b_play
        jsr body
        jmp htbars
+       jsr htpage
htbars  lda #<t_f7
        ldy #>t_f7
        jsr pgbars
        lda hp2                  ; fonts: the Order page's QR code, and pages
        beq htkey                ; made for v0.11 (capitals)
        lda iold
        beq +
        lda #51 + 22 * 8 + 4
        ldx #$15
        bne ++
+       lda ibuy
        beq htkey
        lda hp2
        cmp #1
        bne htkey
        lda #51 + 18 * 8 + 4
        ldx #$17
++      sta spend
        stx spfont
htkey   jsr pgkey
        bne +
        jmp htshow
+       cmp #$ff
        beq +
        cmp #K_F7
        bne htkey
+       jmp gamepage

; ------------------------------------------------------------------ About
about   lda #0
        sta hpage
        lda #2
        sta pgn
        lda #23
        sta gmrow
abshow  jsr frame_
        lda #<t_about
        ldy #>t_about
        ldx hpage
        beq +
        lda #<t_thanks
        ldy #>t_thanks
+       jsr setsp_
        jsr gtbar
        lda #<b_about
        ldy #>b_about
        ldx hpage
        beq +
        lda #<b_thanks
        ldy #>b_thanks
+       jsr body
        lda #<t_f6
        ldy #>t_f6
        jsr pgbars
        lda hpage
        bne abkey
        ldx #7                   ; Build 13 (test builds), when it was made
        !if PUBLIC = 0 {
        ldy #17
        lda #DGREY
        jsr text
        !text "Build ", 0
        lda #BUILDNO
        jsr num
        lda #<nbuf
        ldy #>nbuf
        jsr setsp_
        ldx #7
        ldy #23
        lda #DGREY
        jsr print
        ldx #8
        }
        lda #<t_made
        ldy #>t_made
        jsr setsp_
        ldy #17
        lda #DGREY
        jsr print
        lda #51 + 18 * 8 + 4     ; the QR code: the C64's font
        sta spend
        lda #$17
        sta spfont
abkey   jsr pgkey
        beq abshow
        cmp #$ff
        beq +
        cmp #K_F6
        beq +
        cmp #K_RET
        bne abkey
        lda hpage
        bne abkey
        jsr system
        jmp abshow
+       jmp mainpage

; system: System Properties, behind About's button
system  jsr frame_
        lda #<t_system
        ldy #>t_system
        jsr setsp_
        jsr gtbar
        lda #<b_system
        ldy #>b_system
        jsr body
        lda #BUILDNO
        jsr num
        lda #<nbuf
        ldy #>nbuf
        ldx #7
        jsr sysval
        lda #<t_made
        ldy #>t_made
        ldx #8
        jsr sysval
        lda #<t_sflash
        ldy #>t_sflash
        ldx #9
        jsr sysval
        lda #<sysname
        ldy #>sysname
        ldx #13
        jsr sysval
        lda #<gb3
        ldy #>gb3
        jsr gst
        lda sysmhz
        jsr gnum
        lda #<t_turbo_
        ldy #>t_turbo_
        jsr gstr
        lda #<gb3
        ldy #>gb3
        ldx #14
        jsr sysval
        jsr syssids              ; (from row 16; srow = the next one)
        lda #<t_gdrive
        ldy #>t_gdrive
        jsr syslab
        lda #<(gpath + 1)        ; (the games' drive)
        sta zd
        lda #>(gpath + 1)
        sta zd+1
        lda #<gb1
        sta zm
        lda #>gb1
        sta zm+1
        jsr drvtext
        lda #<gb1
        ldy #>gb1
        ldx srow
        jsr sysval
        inc srow
        lda #<t_video
        ldy #>t_video
        jsr syslab
        lda #<t_pal
        ldy #>t_pal
        ldx systv
        beq +
        lda #<t_ntsc
        ldy #>t_ntsc
+       ldx srow
        jsr sysval
        lda #<t_sysbar
        ldy #>t_sysbar
        ldx #LBLUE
        jsr gmsg
        lda #1
        sta gt
        ldx #33
        lda #<t_larrow
        ldy #>t_larrow
        jsr pgcap
        ldx #35
        lda #<t_back
        ldy #>t_back
        jsr pgword
-       jsr getkey
        cmp #K_BACK
        beq +
        cmp #K_RET
        beq +
        cmp #K_F6
        bne -
+       rts
sysval  jsr setsp_               ; the text at A/Y on row X
        ldy #20
        lda #WHITE
        jmp print
syslab  jsr setsp_               ; a row's name, on row srow
        ldx srow
        ldy #3
        lda #LGREY
        jmp print

; syssids: a row for each SID; more than 4: two to a row (the GUI standard)
syssids lda #16
        sta srow
        lda #0
        sta sidx
sysid0  ldx sidx
        cpx nsid
        bcc sysid1
        rts
sysid1  lda sidchip,x
        sta schip
        lda #0
        sta spair
        lda nsid
        cmp #5
        bcc +
        inx
        cpx nsid
        bcs +
        inc spair
        lda sidchip,x
        cmp schip
        beq +
        lda #3                   ; (one of each)
        sta schip
+       lda #<gb1                ; SID 1, or SID 1, 2
        ldy #>gb1
        jsr gst
        lda #<t_sid
        ldy #>t_sid
        jsr gstr
        ldx sidx
        inx
        txa
        jsr gnum
        lda spair
        beq +
        lda #<t_comma
        ldy #>t_comma
        jsr gstr
        ldx sidx
        inx
        inx
        txa
        jsr gnum
+       lda #<gb1
        ldy #>gb1
        jsr syslab
        lda #<gb3                ; $D400  8580
        ldy #>gb3
        jsr gst
        ldx sidx
        jsr sidhex
        jsr gstr
        lda spair
        beq +
        lda #<t_space
        ldy #>t_space
        jsr gstr
        inc sidx
        ldx sidx
        jsr sidhex
        jsr gstr
+       ldx schip
        lda sidl,x
        ldy sidh,x
        jsr gstr
        lda #<gb3
        ldy #>gb3
        ldx srow
        jsr sysval
        inc srow
        inc sidx
        jmp sysid0
; sidhex: A/Y = SID X's address as text
sidhex  lda sidhi,x
        pha
        lda sidlo,x
        ldx #3
        jsr hex2
        pla
        ldx #1
        jsr hex2
        lda #<hexbuf
        ldy #>hexbuf
        rts
hex2    pha                      ; A in hex to hexbuf + X
        lsr
        lsr
        lsr
        lsr
        jsr hex1
        pla
        and #15
hex1    cmp #10
        bcc +
        adc #6                   ; (carry set: 7)
+       adc #$30
        sta hexbuf,x
        inx
        rts
hexbuf  !text "$0000", 0
srow    !byte 0
sidx    !byte 0
spair   !byte 0
schip   !byte 0
nsid    !byte 1                  ; (found by startup.asm)
sidlo   !fill 8, 0
sidhi   !byte $d4, 0, 0, 0, 0, 0, 0, 0
sidchip !fill 8, 2               ; 0 a 6581, 1 an 8580, 2 neither
sysname !fill 26, 0              ; (filled in by startup.asm)
sysmhz  !byte 0
systv   !byte 0
sidl    !byte <t_6581, <t_8580, <t_sidunk, <t_sidmix
sidh    !byte >t_6581, >t_8580, >t_sidunk, >t_sidmix

t_help  !text "Help", 0
t_help_ !text "Help: ", 0
t_about !text "About", 0
t_thanks !text "Thanks", 0
t_system !text "System Properties", 0
t_sysbar !text "System", 0
t_minus !text "-", 0
t_plus  !text "+", 0
t_prev  !text "Prev", 0
t_next  !text "Next", 0
t_back  !text "Back", 0
t_f6    !text "F6", 0
t_f7    !text "F7", 0
t_larrow !text "{", 0
t_gfold !text "Games Folder", 0
t_sflash !text "/Flash/saves", 0
t_turbo_ !text " MHz Turbo", 0
t_6581  !text "  6581", 0
t_8580  !text "  8580", 0
t_sidunk !text "  Unknown", 0
t_sidmix !text "  Mixed", 0
t_sid   !text "SID ", 0
t_space !text " ", 0
t_gdrive !text "Games Drive", 0
t_video !text "Video", 0
t_pal   !text "PAL", 0
t_ntsc  !text "NTSC", 0
t_rhelp !text "Reading: Help", 0
        !source "buildmade.asm"
        }
        !source "bodies.asm"
