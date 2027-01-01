; C64U 2600 LOADER - the menus (docs/loader.md, docs/mockups): the game
; list (with the holiday scene while there are one or two games), the game
; page, HOW TO, HELP, ABOUT and the QUIT pop-up. The fixed parts of each
; screen come from the mockups (tools/loaderscreens.py -> screens.asm); the
; code here fills in the rest.
; by Chris Kewl

BLACK   = 0
WHITE   = 1
CYAN    = 3
YELLOW  = 7
DGREY   = 11
MGREY   = 12
LBLUE   = 14
LGREY   = 15
WARN    = 10                     ; (light red: SIDAmp's WARN)

K_DOWN  = 1                      ; getkey's answers
K_UP    = 2
K_RET   = 3
K_F1    = 4
K_F2    = 5
K_F3    = 6
K_F4    = 7
K_F5    = 8
K_F6    = 9
K_F7    = 10
K_F8    = 11
K_BACK  = 12                     ; <-
K_STAR  = 13
K_PLUS  = 14
K_MINUS = 15
K_LEFT  = 16
K_RIGHT = 17


; ------------------------------------------------------------------ screens
; scrn: A/Y = a packed screen (codes, then colors) -> the screen; sprites off
scrn    jsr scrbuf
        jsr rfont
        lda #0
        sta $d015
        sta $d020                ; black (every screen sets it again)
        sta $d021
        ldx #0
-       lda BUFB,x
        sta $0400,x
        lda BUFB + $100,x
        sta $0500,x
        lda BUFB + $200,x
        sta $0600,x
        lda BUFB + $2e8,x
        sta $06e8,x
        lda BUFB + 1000,x
        sta $d800,x
        lda BUFB + 1000 + $100,x
        sta $d900,x
        lda BUFB + 1000 + $200,x
        sta $da00,x
        lda BUFB + 1000 + $2e8,x
        sta $dae8,x
        inx
        bne -
        rts
scrbuf  sta zs                   ; A/Y packed -> BUFB
        sty zs+1
        lda #<BUFB
        sta zd
        lda #>BUFB
        sta zd+1
        jmp lzdec

; sbar: X = row, sp = label (screen codes, 0-terminated), A = its color: a
; SIDAmp bar, the line lit near the centered label (as c64screen.py's sbar)
sbar    sta sbcol
        stx sbrow
        ldy #0                   ; label width w = length + 2
-       lda (sp),y
        beq +
        iny
        bne -
+       iny
        iny
        sty sbw
        lda #40                  ; p = (40 - w) / 2
        sec
        sbc sbw
        lsr
        sta sbp
        clc
        adc sbw
        sta sbe                  ; first column after the label
        lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        lda #32
        ldy #0
        sta (dp),y
        ldy #39
        sta (dp),y
        ldy #1
sbloop  cpy sbp                  ; d = distance from the label
        bcs +
        tya
        eor #$ff
        sec
        adc sbp                  ; p - c
        jmp sbd
+       cpy sbe
        bcc sblab
        tya
        sec
        sbc sbe
        clc
        adc #1                   ; c - (p + w - 1)
sbd     ldx #DGREY
        cmp #5
        bcs +
        ldx #MGREY
        cmp #3
        bcs +
        ldx #LGREY
+       lda #$40
        jsr sbput
        jmp sbnext
sblab   tya                      ; in the label: reversed, its color
        sec
        sbc sbp                  ; index in " label "
        beq sbsp
        tax
        inx
        cpx sbw
        beq sbsp
        sty sbt
        tax
        dex
        txa
        tay
        lda (sp),y
        jsr romc
        ldy sbt
        ora #$80
        ldx sbcol
        jsr sbput
        jmp sbnext
sbsp    lda #$a0
        ldx sbcol
        jsr sbput
sbnext  iny
        cpy #39
        bne sbloop
        rts
sbput   sta (dp),y               ; A at column Y, color X
        lda dp+1
        pha
        clc
        adc #$d4
        sta dp+1
        txa
        sta (dp),y
        pla
        sta dp+1
        rts
sbcol   !byte 0
sbrow   !byte 0
sbw     !byte 0
sbp     !byte 0
sbe     !byte 0
sbt     !byte 0

; text: X = row, Y = column, A = color, then the string's address follows
; the JSR (0-terminated screen codes)
text    sta pcol
        stx trow
        sty tcol
        pla
        sta sp
        pla
        sta sp+1
        inc sp
        bne +
        inc sp+1
+       ldy #0
-       lda (sp),y
        beq +
        iny
        bne -
+       tya                      ; return after the string
        clc
        adc sp
        tax
        lda sp+1
        adc #0
        pha
        txa
        pha
        ldx trow
        ldy tcol
        lda pcol
        jmp print
trow    !byte 0
tcol    !byte 0

; key: X = row, Y = column: a key name in reverse cyan (SIDAmp), sp = name
rkey    lda #$80
        sta prev
        lda #CYAN
        jsr print
        lda #0
        sta prev
        rts

; ------------------------------------------------------------------ keys
; getkey: waits for every key to be up, then for one of ours; A = K_...
getkey  jsr scankey              ; wait for every key up, then for a key
        bne getkey
-       jsr scankey
        beq -
        sta gk1
        lda shift
        sta gksh
        lda #1
        sta gkseen
        ldx #5                   ; then watch it for 5 frames: SHIFT may come a
--      lda $d011                ; moment after the key, or go before it, and a
        and #$80                 ; quick tap may be over by then
        sta gkfr
-       txa
        pha
        jsr scankey
        beq +
        inc gkseen
        tay
        lda shift
        bne ++
        lda gksh                 ; (seen with SHIFT: that one counts)
        bne +
++      sty gk1
        lda shift
        sta gksh
+       pla
        tax
        lda $d011
        and #$80
        cmp gkfr
        beq -
        sta gkfr
        cmp #0                   ; (a new frame: bit 8 of the line went off)
        bne -
        lda gkseen               ; (up for a whole frame: done, the next key
        beq +                    ; may be on its way)
        lda #0
        sta gkseen
        dex
        bne --
+       lda gk1
        rts
gkfr    !byte 0
gkseen  !byte 0
gk1     !byte 0
gksh    !byte 0
; scankey: A = the key down now (0: none)
scankey lda #0
        sta shift
        lda #$ff                 ; joystick in port 2 first
        sta $dc00
        lda $dc00
        ldx #K_UP
        lsr
        bcc skhit
        ldx #K_DOWN
        lsr
        bcc skhit
        ldx #K_LEFT
        lsr
        bcc skhit
        ldx #K_RIGHT
        lsr
        bcc skhit
        ldx #K_RET
        lsr
        bcc skhit
        lda #$fd                 ; SHIFT (left: row 1 bit 7, right: row 6 bit 4)
        sta $dc00
        lda $dc01
        and #$80
        beq +
        lda #$bf
        sta $dc00
        lda $dc01
        and #$10
        beq +
        lda #0
        beq ++
+       lda #1
++      sta shift
        ldx #NKEYS - 1
-       lda kcol,x
        sta $dc00
        lda $dc01
        and kbit,x
        beq +
        dex
        bpl -
        lda #0
        rts
+       lda shift
        beq +
        lda kshf,x
        rts
+       lda kcod,x
        rts
skhit   txa
        rts
shift   !byte 0
;               RET    CRSR>    F7     F1     F3     F5     CRSRv   <-      *      +      -
kcol    !byte $fe,   $fe,     $fe,   $fe,   $fe,   $fe,   $fe,    $7f,    $bf,   $df,   $df
kbit    !byte $02,   $04,     $08,   $10,   $20,   $40,   $80,    $02,    $02,   $01,   $08
kcod    !byte K_RET, K_RIGHT, K_F7,  K_F1,  K_F3,  K_F5,  K_DOWN, K_BACK, K_STAR, K_PLUS, K_MINUS
kshf    !byte K_RET, K_LEFT,  K_F8,  K_F2,  K_F4,  K_F6,  K_UP,   K_BACK, K_STAR, K_PLUS, K_MINUS
NKEYS   = 11

; ------------------------------------------------------------------ numbers
; num: A (0-255) -> nbuf as screen codes, 0-terminated, no leading zeros
num     ldx #0
        ldy #100
        jsr ndig
        ldy #10
        jsr ndig
        ora #$30
        sta nbuf,x
        inx
        lda #0
        sta nbuf,x
        rts
ndig    sty nd
        ldy #$2f
-       iny
        sec
        sbc nd
        bcs -
        adc nd
        cpy #$30
        bne +
        cpx #0
        beq ++
+       pha
        tya
        sta nbuf,x
        inx
        pla
++      rts
nd      !byte 0
nbuf    !fill 4, 0

; cat: append the 0-terminated screen codes at sp to lbuf (at lbn)
cat     ldy #0
        ldx lbn
-       lda (sp),y
        beq +
        sta lbuf,x
        inx
        iny
        cpx #39
        bne -
+       stx lbn
        lda #0
        sta lbuf,x
        rts
lbn     !byte 0
lbuf    !fill 40, 0
catnum  jsr num
        lda #<nbuf
        sta sp
        lda #>nbuf
        sta sp+1
        jmp cat
catstr  sta sp                   ; A/Y = string
        sty sp+1
        jmp cat
lbstart lda #0
        sta lbn
        sta lbuf
        lda #<lbuf
        sta sp
        lda #>lbuf
        sta sp+1
        rts

; ------------------------------------------------------------------ metadata
; field: A/Y = key (ASCII, with '='); the value from hdr's M section ->
; fbuf as screen codes (at most 30); carry set and "----" if it isn't there
field   sta fkey
        sty fkey+1
        lda #'M'
        jsr secoff
        bcs fdnone
fdscan  ldy #0
-       lda (fkey),y
        cmp #'='
        beq fdfound
        cmp (dp),y
        bne fdskip
        iny
        bne -
fdfound cmp (dp),y
        bne fdskip
        iny
        tya
        clc
        adc dp
        sta dp
        bcc +
        inc dp+1
+       ldy #0
-       lda (dp),y
        cmp #$0d
        beq +
        cpy flen
        beq +
        jsr ascf
        sta fbuf,y
        iny
        bne -
+       lda #0
        sta fbuf,y
        clc
        rts
fdskip  ldy #0                   ; the next line
-       lda (dp),y
        inc dp
        bne +
        inc dp+1
+       cmp #$0d
        bne -
        lda dp+1
        cmp #>(hdr + 512)
        bcc fdscan
fdnone  ldy #4
-       lda t_dash,y
        sta fbuf,y
        dey
        bpl -
        sec
        rts
fkey    = $fe                    ; (zero page: (fkey),y)
ascf    bit fmix                 ; (gfield: in the own font's codes)
        bpl +
        jmp asc2ck
+       jmp asc2scr
fmix    !byte 0
fbuf    !fill 40, 0
flen    !byte 30                 ; longest value field gives
t_dash  !scr "----", 0

; fprint: field A/Y at row X, column fcol, color fclr
fprint  stx frow
        pha
        lda #40                  ; (no further than the right edge)
        sec
        sbc fcol
        sta flen
        pla
        jsr field
        lda #30
        sta flen
        lda #<fbuf
        sta sp
        lda #>fbuf
        sta sp+1
        ldx frow
        ldy fcol
        lda fclr
        jmp print
frow    !byte 0
fcol    !byte 0
fclr    !byte 0

; ------------------------------------------------------------------ shared with the older screens
; colrow: X = row in light grey (keeps X); colrow2: in color A
colrow  lda #LGREY
colrow2 pha
        lda rowlo,x
        sta dp
        lda rowhi,x
        clc
        adc #$d4
        sta dp+1
        pla
        ldy #39
-       sta (dp),y
        dey
        bpl -
        rts

; mul8 / div8: A * X -> A (8-bit), A = mres / A
mul8    sta mres
        lda #0
-       cpx #0
        beq +
        clc
        adc mres
        dex
        jmp -
+       sta mres
        rts
div8    sta dv
        ldx #0
        lda mres
-       cmp dv
        bcc +
        sbc dv
        inx
        jmp -
+       txa
        rts
mres    !byte 0
dv      !byte 0

catfld  jsr field                ; field A/Y + "  " (nothing if it's
        bcs +                    ; missing; carry set then)
        jsr catfb
        lda #<t_2sp
        ldy #>t_2sp
        jsr catstr
        clc
+       rts
catfb   lda #<fbuf
        ldy #>fbuf
        jmp catstr
catplayers
        lda #<k_players          ; "1 PLAYER" / "1-2 PLAYERS"
        ldy #>k_players
        jsr field
        bcs +
        jsr catfb
        lda #<t_player
        ldy #>t_player
        jsr catstr
        lda fbuf
        cmp #$31
        bne ++
        lda fbuf+1
        beq +++
++      lda #<t_s
        ldy #>t_s
        jsr catstr
+++     lda #<t_2sp
        ldy #>t_2sp
        jsr catstr
+       rts

; picinfo: npics = the game's own pictures (PICTURES= in M) + its
; screenshots in screenshots/
picinfo lda #0
        sta npics
        lda #<k_pics
        ldy #>k_pics
        jsr field
        bcs +
        ldy #0                   ; (screen-code digits)
-       lda fbuf,y
        cmp #$30
        bcc +
        cmp #$3a
        bcs +
        and #$0f
        pha
        lda npics
        asl
        sta tt
        asl
        asl
        adc tt
        sta npics
        pla
        clc
        adc npics
        sta npics
        iny
        bne -
+       jsr shotscan
        lda npics
        clc
        adc nshot
        sta npics
pi_end  rts
npics   !byte 0
k_pics  !text "PICTURES="

; ------------------------------------------------------------------ HOW TO
; howto: page 1 the in-game keys (the loader's), then the game's own pages
; (the I section, unpacked to IBUF the first time)
howto   lda cur
        cmp ilgame
        beq +
        jsr loadinstr
+       lda #0
        sta hpage
htshow  lda hpage                ; which page: the keys page is page 1,
        ldx ibuy                 ; or page 2 after a BUY page (the game's
        beq ++                   ; first page, from game.txt's BUY line)
        cmp #1
        beq +++
        cmp #0
        bne ++
        lda #1
        bne +
++      cmp #0
        bne +
+++     lda #<sc_keys
        ldy #>sc_keys
        jsr scrn
        jmp htbars
+       sta hp2                  ; the game's page hp2 (1 = its first)
        lda #<sc_howto
        ldy #>sc_howto
        jsr scrn
        jsr htpage
htbars  jsr lbstart              ; HOW TO: TITLE
        lda #<t_howto
        ldy #>t_howto
        jsr catstr
        lda cur
        jsr gameptr
        lda tp
        clc
        adc #32
        sta sp
        lda tp+1
        adc #0
        sta sp+1
        jsr cat
        lda #<lbuf
        sta sp
        lda #>lbuf
        sta sp+1
        ldx #1
        lda #WHITE
        jsr sbar
        lda ipages
        clc
        adc #1
        jsr pagebar
htkey   jsr getkey
        cmp #K_PLUS
        beq htnext
        cmp #K_RIGHT
        beq htnext
        cmp #K_DOWN
        beq htnext
        cmp #K_MINUS
        beq htprev
        cmp #K_LEFT
        beq htprev
        cmp #K_UP
        beq htprev
        cmp #K_BACK
        beq +
        cmp #K_F8
        bne htkey
+       jmp gamepage
htnext  lda hpage
        cmp ipages
        bcs htkey
        inc hpage
        jmp htshow
htprev  lda hpage
        beq htkey
        dec hpage
        jmp htshow
hpage   !byte 0

; pagebar: A = pages; "PAGE n/m" (n = hpage + 1) in the bar on row 22
pagebar sta pgn
        jsr lbstart
        lda #<t_page
        ldy #>t_page
        jsr catstr
        lda hpage
        clc
        adc #1
        jsr catnum
        lda #<t_slash
        ldy #>t_slash
        jsr catstr
        lda pgn
        jsr catnum
        lda #<lbuf
        sta sp
        lda #>lbuf
        sta sp+1
        ldx #22
        lda #LGREY
        jmp sbar
pgn     !byte 0

; htpage: the game's page hp2 (1 = its first) from IBUF, rows 3 on.
; A line: attribute, then screen codes to a 0. Attribute 0: light grey at
; column 1, 1: a heading (white); both go down a row. 2: column, color, then
; the codes, staying on the row (a BUY page's QR code, big letters and text
; side by side); 3: down a row, nothing else. $ff ends a page, $fe the lot.
htpage  jsr ibstart
        ldx hp2
        dex
        beq hpdraw
-       ldy #0                   ; skip a page: lines to its $ff
        lda (tp),y
        cmp #$ff
        beq +
        jsr hskip
        jmp -
+       jsr tpinc
        dex
        bne -
hpdraw  lda #3
        sta hrow
hpline  ldy #0
        lda (tp),y
        cmp #$fe
        beq hpend
        cmp #$ff
        beq hpend
        cmp #3
        bne +
        jsr tpinc                ; 3: down a row
        jmp hpnext
+       cmp #2
        bne +
        jsr tpinc                ; 2: column, color, codes
        lda (tp),y
        sta hcolx
        jsr tpinc
        lda (tp),y
        sta hcol
        jsr tpinc
        jsr hptext
        jmp hpline
+       tax                      ; attribute: 1 heading (white), else light grey
        lda #LGREY
        cpx #1
        bne +
        lda #WHITE
+       sta hcol
        lda #1
        sta hcolx
        jsr tpinc
        jsr hptext
hpnext  inc hrow
        lda hrow
        cmp #22
        bne hpline
hpend   rts
hptext  lda tp                   ; the codes at tp, at hrow / hcolx; tp past the 0
        sta sp
        lda tp+1
        sta sp+1
        ldx hrow
        ldy hcolx
        lda hcol
        jsr print
-       ldy #0
        lda (tp),y
        jsr tpinc
        cmp #0
        bne -
        rts
; hskip: tp past one line (its attribute, column and color, codes and 0)
hskip   ldy #0
        lda (tp),y
        jsr tpinc
        cmp #3
        beq ++
        cmp #2
        bne +
        jsr tpinc
        jsr tpinc
+       ldy #0
-       lda (tp),y
        jsr tpinc
        cmp #0
        bne -
++      rts
; ibstart: tp = the game's first page (after a BUY page's $fd)
ibstart lda #<IBUF
        sta tp
        lda #>IBUF
        sta tp+1
        lda ibuy
        beq +
        jsr tpinc
+       rts
tpinc   inc tp
        bne +
        inc tp+1
+       rts
hrow    !byte 0
hcol    !byte 0
hcolx   !byte 0
hp2     !byte 0
ibuy    !byte 0                  ; 1: the game's first page is a BUY page

; loadinstr: the game's I section -> IBUF, ipages = its pages (0 if none)
loadinstr
        lda #0
        sta ipages
        sta ibuy
        lda #$fe
        sta IBUF
        lda cur
        sta ilgame
        jsr gameptr
        jsr sbload
        jsr readhdr
        bcs liend
        jsr loadfile
        bcs liend
        lda #'I'
        jsr secfind
        bcs liend
        jsr descram
        lda goff
        sta rp
        lda goff+1
        sta rp+1
        lda glen
        ldx glen+1
        jsr gfetchn
        lda #<BUFA
        sta zs
        lda #>BUFA
        sta zs+1
        lda #<IBUF
        sta zd
        lda #>IBUF
        sta zd+1
        jsr lzdec
        lda IBUF                 ; $fd first: page 1 is a BUY page
        cmp #$fd
        bne +
        inc ibuy
+       jsr ibstart              ; count the pages
-       ldy #0
        lda (tp),y
        cmp #$fe
        beq liend
        cmp #$ff
        bne +
        inc ipages
        jsr tpinc
        jmp -
+       jsr hskip
        jmp -
liend   rts
sbload  lda #<t_reading          ; "READING" in the status bar meanwhile
        sta sp
        lda #>t_reading
        sta sp+1
        ldx #22
        lda #LBLUE
        jmp sbar
ipages  !byte 0
ilgame  !byte $ff

; secfind: A = section id -> goff, glen; carry set if the file has none
secfind sta sid
        lda #<(hdr + 10)
        sta zm
        lda #>(hdr + 10)
        sta zm+1
        ldx #0
-       cpx hdr+9
        bcs ++
        ldy #0
        lda (zm),y
        cmp sid
        beq +
        lda zm
        clc
        adc #8
        sta zm
        bcc *+4
        inc zm+1
        inx
        bne -
+       ldy #2
-       lda (zm),y
        sta goff-2,y
        iny
        cpy #8
        bne -
        clc
        rts
++      sec
        rts

; ------------------------------------------------------------------ HELP, ABOUT
help    lda #0
        sta hpage
hlshow  lda hpage
        asl
        tax
        lda helps,x
        ldy helps+1,x
        jsr scrn
-       jsr getkey
        cmp #K_PLUS
        beq hlnext
        cmp #K_RIGHT
        beq hlnext
        cmp #K_DOWN
        beq hlnext
        cmp #K_MINUS
        beq hlprev
        cmp #K_LEFT
        beq hlprev
        cmp #K_UP
        beq hlprev
        cmp #K_BACK
        beq +
        cmp #K_F8
        bne -
+       jmp mainpage
hlnext  lda hpage
        cmp hlast
        bcs -
        inc hpage
        jmp hlshow
hlprev  lda hpage
        beq -
        dec hpage
        jmp hlshow
hlast   !byte NHELP - 1
helps   !word sc_help1, sc_help2, sc_help3, sc_about, sc_thanks

about   lda #3                   ; the same, over pages 4-5 (ABOUT, THANKS)
        sta hpage
        lda #4
        sta hlast
abshow  lda hpage
        asl
        tax
        lda helps,x
        ldy helps+1,x
        jsr scrn
-       jsr getkey
        cmp #K_PLUS
        beq +
        cmp #K_RIGHT
        beq +
        cmp #K_DOWN
        bne ++
+       lda hpage
        cmp #4
        bcs -
        inc hpage
        jmp abshow
++      cmp #K_MINUS
        beq +
        cmp #K_LEFT
        beq +
        cmp #K_UP
        bne ++
+       lda hpage
        cmp #4
        bcc -
        dec hpage
        jmp abshow
++      cmp #K_BACK
        beq +
        cmp #K_F8
        bne -
+       lda #NHELP - 1
        sta hlast
        jmp mainpage

; ------------------------------------------------------------------ CONFIG
; Each game's settings: cfg_swb (the 2600's switches: bit 3 color, bit 6
; left difficulty A, bit 7 right A; bits 0-1 set: RESET and SELECT up),
; cfg_sw (1: player 1 on port 1, player 2 on port 2). The game gets them
; with the "C26" tag; GAMES.IDX keeps the saved ones as text, a line a game:
;   STRIKEZONEXMAS.C26 TV=COLOR LEFT=B RIGHT=B PORTS=2+1

; cfgdef: game ig's defaults, from its header (TV=, DIFFICULTY=)
cfgdef  lda #$0b
        sta cdsw
        lda #0                   ; (which ones the game sets: $10 TV, $20
        sta cdmask               ; the difficulties; the rest: the loader's)
        lda #<k_tv
        ldy #>k_tv
        jsr field
        bcs +
        lda #$10
        sta cdmask
        lda fbuf
        cmp #2                   ; B(&W): no color
        bne +
        lda #$03
        sta cdsw
+       lda #<k_diff
        ldy #>k_diff
        jsr field
        bcs ++
        lda cdmask
        ora #$20
        sta cdmask
        lda fbuf
        cmp #1                   ; A
        bne +
        lda cdsw
        ora #$40
        sta cdsw
+       lda fbuf+2
        cmp #1
        bne ++
        lda cdsw
        ora #$80
        sta cdsw
++      ldx ig
        lda cdsw
        sta cfg_swb,x
        lda cfg_sw,x
        and #FAVBIT
        sta cfg_sw,x
        lda cdmask
        sta cfg_st,x
        jmp mapp1
cdsw    !byte 0
cdmask  !byte 0

; mapply: the loader's config (MI: TV, difficulties, player 1's port) for
; every game without one of its own, except what the game's header sets
mapply  lda #0
        sta ig
-       lda ig
        cmp ngames
        bcs +
        jsr mapp1
        inc ig
        jmp -
+       rts
mapp1   ldx ig
        lda cfg_st,x
        and #3
        bne +++                  ; (saved, or changed here: its own)
        ldy #$08                 ; TV
        lda cfg_st,x
        and #$10
        beq +
        ldy #0
+       lda cfg_st,x             ; difficulties
        and #$20
        bne +
        tya
        ora #$c0
        tay
+       sty tt                   ; tt: the bits the loader's config decides
        lda cfg_swb+MI
        and tt
        sta cdsw
        lda tt
        eor #$ff
        and cfg_swb,x
        ora cdsw
        sta cfg_swb,x
        lda cfg_sw+MI
        and #1
        sta tt
        lda cfg_sw,x
        and #FAVBIT
        ora tt
        sta cfg_sw,x
+++     rts

; the config screen: rows of settings, CRSR up/down picks, left/right
; changes; F1 SAVE, F3 DEFAULTS, <- BACK
cfgpage lda #0
        sta csel
cfshow  lda #<sc_config
        ldy #>sc_config
        jsr scrn
        jsr lbstart              ; TITLE CONFIG
        lda cfgm
        beq +
        jmp mshow
+       lda cur
        jsr gameptr
        lda tp
        clc
        adc #32
        sta sp
        lda tp+1
        adc #0
        sta sp+1
        jsr cat
        lda #<t_config
        ldy #>t_config
        jsr catstr
        lda #<lbuf
        sta sp
        lda #>lbuf
        sta sp+1
        ldx #1
        lda #WHITE
        jsr sbar
        lda #4                   ; settings: 4, or 5 with the right joystick
        sta cnum
        ldy #60
        lda (tp),y
        and #4
        beq +
        inc cnum
+
cfredraw
        lda #0
        sta ci
-       jsr cfrow
        inc ci
        lda ci
        cmp cnum
        bne -
        jsr lbstart              ; SAVED / NOT SAVED YET
        ldx cur
        lda cfg_st,x
        and #2
        beq +
        lda #<t_notsaved
        ldy #>t_notsaved
        jsr catstr
        lda #WARN
        bne ++
+       lda cfg_st,x
        and #1
        beq +
        lda #<t_saved
        ldy #>t_saved
        jsr catstr
        lda #LBLUE
        bne ++
+       lda #<t_defaults
        ldy #>t_defaults
        ldx cfgm
        beq +
        lda #<t_mdef
        ldy #>t_mdef
+       jsr catstr
        lda #LBLUE
++      pha
        lda #<lbuf
        sta sp
        lda #>lbuf
        sta sp+1
        pla
        ldx #22
        jsr sbar
cfkey   jsr getkey
        cmp #K_DOWN
        bne +
        lda csel
        clc
        adc #1
        cmp cnum
        bcs cfkey
        sta csel
        jmp cfredraw
+       cmp #K_UP
        bne +
        lda csel
        beq cfkey
        dec csel
        jmp cfredraw
+       cmp #K_LEFT
        beq cfchgj
        cmp #K_RIGHT
        beq cfchgj
        cmp #K_RET
        bne +
cfchgj  jmp cfchg
+       cmp #K_F1
        bne +
        ldx cur                  ; save
        lda #1
        sta cfg_st,x
        jsr idxwrite
        bcs cfail2
        jmp cfredraw
cfail2  jmp cfail
+       cmp #K_F3
        bne +
        lda cfgm                 ; the loader's: back to its defaults
        beq cfdef
        lda #$0b
        sta cfg_swb+MI
        lda #0
        sta cfg_sw+MI
        lda cfg_st+MI
        ora #2
        sta cfg_st+MI
        jmp cfredraw
cfdef   lda cur                  ; the game's own defaults (header)
        sta ig
        jsr gameptr
        jsr readhdr
        ldx cur
        lda cfg_st,x
        pha
        jsr cfgdef
        pla
        ora #2
        ldx cur
        sta cfg_st,x
        jmp cfredraw
+       cmp #K_BACK
        beq +
        cmp #K_F8
        beq +
        jmp cfkey
+       lda cfgm                 ; back where it came from
        beq +
        lda mcur                 ; (the loader's: for the games now)
        sta cur
        lda #0
        sta cfgm
        jsr mapply
        jmp mainpage
+       jmp gamepage
cfgm    !byte 0                  ; 1: the loader's own config (F7 on the list)
mcur    !byte 0
mcfg    lda cur                  ; F7 on the list: the loader's config (MI)
        sta mcur
        lda #MI
        sta cur
        lda #1
        sta cfgm
        jmp cfgpage
; mshow: the loader's config page: its title, 6 settings, the hint
mshow   lda #<t_mcfg
        ldy #>t_mcfg
        jsr catstr
        lda #<lbuf
        sta sp
        lda #>lbuf
        sta sp+1
        ldx #1
        lda #WHITE
        jsr sbar
        lda #DGREY               ; (row 19: whose settings these are)
        ldx #19
        ldy #0
        jsr text
        !scr "     a game's own config comes first    ", 0
        lda #6
        sta cnum
        jmp cfredraw
; mchg: the loader's setting picked: to its other value
mchg    ldx #MI
        lda csel
        cmp #2
        bcs +
        tay                      ; title card, random game: flags in cfg_sw
        lda mbit,y
        eor cfg_sw,x
        sta cfg_sw,x
        jmp cfmark
+       cmp #5
        beq +
        tay                      ; TV, difficulties
        lda mswb-2,y
        eor cfg_swb,x
        sta cfg_swb,x
        jmp cfmark
+       lda cfg_sw,x             ; player 1's port
        eor #1
        sta cfg_sw,x
        jmp cfmark
mbit    !byte 2, 4
mswb    !byte $08, $40, $80
cfchg   lda cfgm
        beq +
        jmp mchg
+       ldx cur                  ; the setting picked: to its other value
        lda csel
        bne +
        lda cfg_swb,x
        eor #$08                 ; TV
        sta cfg_swb,x
        jmp cfmark
+       cmp #1
        bne +
        lda cfg_swb,x
        eor #$40                 ; left difficulty
        sta cfg_swb,x
        jmp cfmark
+       cmp #2
        bne +
        lda cfg_swb,x
        eor #$80                 ; right difficulty
        sta cfg_swb,x
        jmp cfmark
+       lda cfg_sw,x             ; either joystick: the ports swap
        eor #1
        sta cfg_sw,x
cfmark  lda cfg_st,x
        ora #2
        sta cfg_st,x
        jmp cfredraw
cfail   jsr lbstart
        lda #<t_nosave
        ldy #>t_nosave
        jsr catstr
        lda #<lbuf
        sta sp
        lda #>lbuf
        sta sp+1
        ldx #22
        lda #YELLOW
        jsr sbar
        jmp cfkey

; cfrow: setting ci on row 5 + 2 * ci; the picked one reversed (SIDAmp)
cfrow   jsr lbstart
        lda #<t_1sp
        ldy #>t_1sp
        jsr catstr
        lda ci                   ; its name
        asl
        tax
        lda cfgm
        beq +
        lda mnames,x
        ldy mnames+1,x
        jmp ++
+       lda cnames,x
        ldy cnames+1,x
++      jsr catstr
-       lda lbn                  ; to column 18 of the 30
        cmp #18
        bcs +
        lda #<t_1sp
        ldy #>t_1sp
        jsr catstr
        jmp -
+       lda #<t_lt
        ldy #>t_lt
        jsr catstr
        jsr cfval
        jsr catstr
        lda #<t_gt
        ldy #>t_gt
        jsr catstr
-       lda lbn
        cmp #30
        bcs +
        lda #<t_1sp
        ldy #>t_1sp
        jsr catstr
        jmp -
+       lda ci
        asl
        clc
        adc #5
        sta crow
        lda ci
        cmp csel
        bne +
        lda #$80                 ; picked: black on white
        sta prev
        lda #<lbuf
        sta sp
        lda #>lbuf
        sta sp+1
        ldx crow
        ldy #5
        lda #WHITE
        jsr print
        lda #0
        sta prev
        rts
+       lda #<lbuf               ; value light grey, name medium grey
        sta sp
        lda #>lbuf
        sta sp+1
        ldx crow
        ldy #5
        lda #LGREY
        jsr print
        ldx crow
        lda rowlo,x
        sta dp
        lda rowhi,x
        clc
        adc #$d4
        sta dp+1
        lda #MGREY
        ldy #22
-       sta (dp),y
        dey
        cpy #5
        bcs -
        rts
cnames  !word t_tv, t_ldiff, t_rdiff, t_ljoy, t_rjoy
mnames  !word t_tcard, t_rand, t_tv, t_ldiff, t_rdiff, t_mp1
; cfval: A/Y = the value of setting ci for this game
cfval   lda cfgm
        beq cfv0
        lda ci                   ; the loader's: title card, random game
        cmp #2
        bcs +
        tay
        lda cfg_sw+MI
        and mbit,y
        bne mv_on
        lda mvoff,y              ; (0: ON / SHOW PAGE)
        ldx mvoff+2,y
        jmp ++
mv_on   lda mvon,y
        ldx mvon+2,y
++      pha
        txa
        tay
        pla
        rts
+       dec ci                   ; the others as a game's (player 1: its
        dec ci                   ; left joystick)
        jsr cfv0
        inc ci
        inc ci
        rts
mvoff   !byte <t_on, <t_mpage, >t_on, >t_mpage
mvon    !byte <t_off, <t_play, >t_off, >t_play
cfv0    ldx cur
        lda ci
        bne +
        lda cfg_swb,x
        and #$08
        bne cvcolor
        lda #<t_bw
        ldy #>t_bw
        rts
cvcolor lda #<t_color
        ldy #>t_color
        rts
+       cmp #3
        bcs cvjoy
        tay
        lda cfg_swb,x
        and cvbit-1,y
        bne +
        lda #<t_b
        ldy #>t_b
        rts
+       lda #<t_a
        ldy #>t_a
        rts
cvjoy   sec                      ; left: port 2, right: port 1 (swapped: the
        sbc #3                   ; other way round)
        eor cfg_sw,x
        and #1
        bne +
        lda #<t_port2
        ldy #>t_port2
        rts
+       lda #<t_port1
        ldy #>t_port1
        rts
cvbit   !byte $40, $80
csel    !byte 0
cnum    !byte 4
ci      !byte 0
crow    !byte 0

; ------------------------------------------------------------------ GAMES.IDX
; idxread: GAMES.IDX (if there) -> the saved configs; lines for games not
; here are kept for writing it back
idxread lda #$0b                 ; the loader's own config: its defaults
        sta cfg_swb+MI           ; (color, B/B, player 1 port 2, title card,
        lda #0                   ; random: the page) unless the file has it
        sta cfg_sw+MI
        sta cfg_st+MI
        sta idxkeep
        sta kpn
        sta kpn+1
        lda #$02                 ; OPEN_FILE, read
        jsr cmd2
        lda #$01
        jsr addch
        lda #<n_idx
        sta sp
        lda #>n_idx
        sta sp+1
        jsr addstr
        lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jsr udo
        jsr uok
        bcc +
        rts
+       lda #$04                 ; READ_DATA, up to 2K
        jsr cmd2
        lda #0
        jsr addch
        lda #8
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
        lda cnt                  ; the end: a 0
        clc
        adc #<idxbuf
        sta dp
        lda cnt+1
        adc #>idxbuf
        sta dp+1
        ldy #0
        tya
        sta (dp),y
        lda #<idxbuf
        sta ip
        lda #>idxbuf
        sta ip+1
irline  ldy #0                   ; a line: skip blanks and line ends
        lda (ip),y
        bne +
        rts
+       cmp #33
        bcs +
        jsr ipinc
        jmp irline
+       lda ip                   ; (its start, to keep it)
        sta lstart
        lda ip+1
        sta lstart+1
        lda #0                   ; the file name: which game?
        sta ig
irgame  lda ig
        cmp ngames
        bcc irg1
        cmp #MI + 2              ; (no game: the loader's own line? MENU,
        bcs irnone               ; or LOADER in files before v0.1)
        cmp #MI + 1
        beq ir_old
        lda #MI
        sta ig
        lda #<s_ldr
        sta tp
        lda #>s_ldr
        sta tp+1
        jmp irg2
ir_old  lda #<s_ldro
        sta tp
        lda #>s_ldro
        sta tp+1
        jmp irg2
irg1    jsr gameptr
irg2    ldy #0
-       lda (tp),y
        beq ++
        jsr upcase
        sta tt
        lda (ip),y
        jsr upcase
        cmp tt
        bne +
        iny
        bne -
+       inc ig
        jmp irgame
++      lda (ip),y               ; all of the name: then a space
        cmp #32
        bne +
        lda ig
        cmp #MI + 1
        bne ++
        dec ig                   ; (LOADER: the same line)
++      jmp irfound
+       inc ig
        jmp irgame
irnone  ldy #0                   ; not here: keep the line
        ldx kpn
-       lda (ip),y
        beq +
        cmp #$0a
        beq +
        cmp #$0d
        beq +
        cpx #250                 ; (255 bytes kept at most)
        bcs ++
        sta idxkeep,x
        inx
++      iny
        bne -
+       lda #$0a
        sta idxkeep,x
        inx
        lda #0
        sta idxkeep,x
        stx kpn
        jmp irnext
irfound tya                      ; the values: TV= LEFT= RIGHT= PORTS=
        jsr ipadd
-       ldy #0
        lda (ip),y
        beq irdone
        cmp #$0a
        beq irdone
        cmp #$0d
        beq irdone
        jsr irkey
        jsr ipinc
        jmp -
irdone  jmp irline
irnext  ldy #0                   ; to the line's end
-       lda (ip),y
        beq +
        cmp #$0a
        beq +
        jsr ipinc
        jmp -
+       jmp irline
; irkey: at ip a KEY=VALUE? (TV=C... color, LEFT=A, RIGHT=A, PORTS=1...;
; the loader's line also TITLECARD=S(HOW)/SKIP, RANDOM=P(AGE)/START)
ikr     rts
irkey   lda #<k_icard
        ldy #>k_icard
        jsr ipkey
        bne +
        cmp #"S"
        bne ikr
        iny                      ; (its second letter)
        lda (ip),y
        jsr upcase
        cmp #"K"                 ; SKIP
        bne ikr
        lda cfg_sw+MI
        ora #2
        sta cfg_sw+MI
        rts
+       lda #<k_irand
        ldy #>k_irand
        jsr ipkey
        bne +
        cmp #"S"                 ; START
        bne ikr
        lda cfg_sw+MI
        ora #4
        sta cfg_sw+MI
        rts
+       lda #<k_itv
        ldy #>k_itv
        jsr ipkey
        bne +
        pha                      ; (TV= comes first: a config of its own)
        ldx ig
        lda #$03
        sta cfg_swb,x
        lda cfg_sw,x
        and #$fe
        sta cfg_sw,x
        lda #1
        sta cfg_st,x
        pla
        cmp #"C"
        bne ikx
        ldx ig
        lda cfg_swb,x
        ora #$08
        sta cfg_swb,x
        rts
+       lda #<k_ileft
        ldy #>k_ileft
        jsr ipkey
        bne +
        cmp #"A"
        bne ikx
        ldx ig
        lda cfg_swb,x
        ora #$40
        sta cfg_swb,x
        rts
+       lda #<k_iright
        ldy #>k_iright
        jsr ipkey
        bne +
        cmp #"A"
        bne ikx
        ldx ig
        lda cfg_swb,x
        ora #$80
        sta cfg_swb,x
        rts
+       lda #<k_iports
        ldy #>k_iports
        jsr ipkey
        bne +
        cmp #"1"
        bne ikx
        ldx ig
        lda #1
        ora cfg_sw,x
        sta cfg_sw,x
        rts
+       lda #<k_ifav
        ldy #>k_ifav
        jsr ipkey
        bne ikx
        cmp #"Y"
        bne ikx
        ldx ig
        lda cfg_sw,x
        ora #FAVBIT
        sta cfg_sw,x
ikx     rts
; ipkey: does the text at ip start with key A/Y (ASCII, ends "=")? Z set if
; so, with A = the first letter of the value (upper case)
ipkey   sta zm
        sty zm+1
        ldy #0
-       lda (zm),y
        sta tt
        lda (ip),y
        jsr upcase
        cmp tt
        bne +
        iny
        lda tt
        cmp #"="
        bne -
        lda (ip),y
        jsr upcase
        ldx #0                   ; (Z set)
        rts
+       ldx #1                   ; (Z clear)
        rts
upcase  cmp #"a"                 ; (ASCII)
        bcc +
        cmp #$7b
        bcs +
        and #$df
+       rts
ipinc   lda #1
ipadd   clc
        adc ip
        sta ip
        bcc +
        inc ip+1
+       rts
ip      = zs                     ; (zero page, free outside unpacking)
lstart  !word 0
kpn     !word 0

; idxwrite: GAMES.IDX again: a line for each saved game, then the kept
; lines; carry set if it couldn't be written
idxwrite
        lda #$02                 ; OPEN_FILE: write, create always (overwrite;
        jsr cmd2                 ; not $0e: its create-new ($04) fails when
        lda #$0a                 ; the file is there, as FatFs, test 29)
        jsr addch
        lda #<n_idx
        sta sp
        lda #>n_idx
        sta sp+1
        jsr addstr
        lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jsr udo
        jsr uok
        bcc +
        rts
+       lda #0
        sta ig
iwgame  lda ig
        cmp ngames
        bcc +
        cmp #MI + 1              ; then the loader's own line (MI)
        bcc iwmi
        jmp iwkeep
iwmi    lda #MI
        sta ig
+       tax
        lda cfg_st,x             ; (bit 0: saved config; bit 3: favorite)
        and #1
        sta iwc
        lda cfg_sw,x
        and #FAVBIT
        ora iwc
        bne +
        jmp iwnext
+
        lda #$05                 ; WRITE_DATA: 2 bytes, then the line
        jsr cmd2
        lda #0
        jsr addch
        jsr addch
        lda ig
        cmp #MI
        bne +
        lda #<s_ldr              ; MENU TITLECARD= RANDOM=
        ldy #>s_ldr
        jsr iwstr
        lda #<i_cshow
        ldy #>i_cshow
        lda cfg_sw+MI
        and #2
        beq ++
        lda #<i_cskip
        ldy #>i_cskip
        jmp +++
++      lda #<i_cshow
        ldy #>i_cshow
+++     jsr iwstr
        lda cfg_sw+MI
        and #4
        beq ++
        lda #<i_rstart
        ldy #>i_rstart
        jmp +++
++      lda #<i_rpage
        ldy #>i_rpage
+++     jsr iwstr
        jmp ++++
+       jsr gameptr
        jsr addnam
++++    lda iwc
        bne +
        jmp iwfav
+       ldx ig                   ; TV=COLOR / TV=B&W
        lda cfg_swb,x
        and #$08
        bne +
        lda #<i_tvb
        ldy #>i_tvb
        jmp ++
+       lda #<i_tvc
        ldy #>i_tvc
++      jsr iwstr
        ldx ig
        lda #<i_la
        ldy #>i_la
        lda cfg_swb,x
        and #$40
        bne +
        lda #<i_lb
        ldy #>i_lb
        jmp ++
+       lda #<i_la
        ldy #>i_la
++      jsr iwstr
        ldx ig
        lda cfg_swb,x
        and #$80
        bne +
        lda #<i_rb
        ldy #>i_rb
        jmp ++
+       lda #<i_ra
        ldy #>i_ra
++      jsr iwstr
        ldx ig
        lda cfg_sw,x
        and #1
        bne +
        lda #<i_p21
        ldy #>i_p21
        jmp ++
+       lda #<i_p12
        ldy #>i_p12
++      jsr iwstr
iwfav   ldx ig
        cpx #MI
        beq +
        lda cfg_sw,x
        and #FAVBIT
        beq +
        lda #<i_fav
        ldy #>i_fav
        jsr iwstr
+
        lda #$0a
        jsr addch
        jsr iwsend
        bcs iwerr
iwnext  inc ig
        jmp iwgame
iwkeep  lda #0                   ; the kept lines, up to 60 bytes a command
        sta kx
iwk1    ldx kx
        lda idxkeep,x
        beq iwkend
        lda #$05
        jsr cmd2
        lda #0
        jsr addch
        jsr addch
-       ldx kx
        lda idxkeep,x
        beq +
        jsr addch
        inc kx
        lda cmdlen
        cmp #64
        bcc -
+       jsr iwsend
        bcs iwerr
        jmp iwk1
iwkend  jsr fclose
        clc
        rts
kx      !byte 0
iwc     !byte 0
iwerr   jsr fclose
        sec
        rts
iwstr   sta sp                   ; append the ASCII string A/Y
        sty sp+1
        jmp addstr
iwsend  lda #<junk               ; send the command; carry set if not "00"
        sta dp
        lda #>junk
        sta dp+1
        jsr udo
        lda stat                 ; (no status at all is fine too)
        beq +
        jmp uok
+       clc
        rts

n_idx   !text "GAMES.IDX", 0
k_icard !text "TITLECARD="
k_irand !text "RANDOM="
s_ldr   !text "MENU", 0
s_ldro  !text "LOADER", 0
i_cshow !text " TITLECARD=SHOW", 0
i_cskip !text " TITLECARD=SKIP", 0
i_rpage !text " RANDOM=PAGE", 0
i_rstart !text " RANDOM=START", 0
k_itv   !text "TV="
k_ileft !text "LEFT="
k_iright !text "RIGHT="
k_iports !text "PORTS="
k_ifav  !text "FAVORITE="
i_fav   !text " FAVORITE=YES", 0
i_tvc   !text " TV=COLOR", 0
i_tvb   !text " TV=B&W", 0
i_la    !text " LEFT=A", 0
i_lb    !text " LEFT=B", 0
i_ra    !text " RIGHT=A", 0
i_rb    !text " RIGHT=B", 0
i_p21   !text " PORTS=2+1", 0
i_p12   !text " PORTS=1+2", 0
t_config !scr " config", 0
t_saved !scr "saved", 0
t_notsaved !scr "not saved yet", 0
t_defaults !scr "the game's own settings", 0
t_nosave !scr "couldn't save games.idx", 0
t_tv    !scr "tv", 0
t_tcard !scr "title card", 0
t_rand  !scr "random game", 0
t_mp1   !scr "player 1", 0
t_on    !scr "on", 0
t_off   !scr "off", 0
t_mpage !scr "show it", 0
t_play  !scr "play it", 0
t_mcfg  !scr "config", 0
t_mdef  !scr "defaults", 0
t_ldiff !scr "left difficulty", 0
t_rdiff !scr "right difficulty", 0
t_ljoy  !scr "left joystick", 0
t_rjoy  !scr "right joystick", 0
t_color !scr "color", 0
t_bw    !scr "b&w", 0
t_a     !scr "a", 0
t_b     !scr "b", 0
t_port1 !scr "port 1", 0
t_port2 !scr "port 2", 0
t_lt    !scr "< ", 0
t_gt    !scr " >", 0

; ------------------------------------------------------------------ title card
; titlecard: the game's name in big letters (10 a line, by words), BY
; author, its region, players and speed, which port is whose, LOADING
; (docs/mockups/loader-titlecard.png). tp = the game, hdr read.
titlecard
        lda #0
        sta $d015
        sta $d020
        sta $d021
        jsr cls
        lda tp                   ; the title -> lines of up to 10
        clc
        adc #32
        sta sp
        lda tp+1
        adc #0
        sta sp+1
        lda #0
        sta tln                  ; lines
        sta tlen                 ; this line's length
        ldy #0
tcword  lda (sp),y               ; skip spaces
        bne +
        jmp tcdone
+       cmp #32
        bne +
        iny
        bne tcword
+       sty tws                  ; word: from tws, wlen long
        ldx #0
-       lda (sp),y
        beq +
        cmp #32
        beq +
        iny
        inx
        bne -
+       stx twl
        lda tlen                 ; fits on this line (with a space)?
        beq tcput
        clc
        adc #1
        adc twl
        cmp #11
        bcc tcspace
        lda tln                  ; next line (3 at most)
        cmp #2
        bcc +
        jmp tcdone
+
        inc tln
        lda #0
        sta tlen
        beq tcput
tcspace jsr tcbuf
        lda #32
        sta tlines,x
        inc tlen
tcput   ldy tws
-       lda tlen
        cmp #10
        bcs +
        jsr tcbuf
        lda (sp),y
        jsr romc
        sta tlines,x
        inc tlen
        iny
        dec twl
        bne -
+       ldx tln                  ; (remember the length)
        lda tlen
        sta tlens,x
        lda (sp),y
        bne +
        jmp tcdone
+       jmp tcword
tcbuf   lda tln                  ; X = tln * 11 + tlen
        asl
        sta tt
        asl
        asl
        clc
        adc tt
        adc tln
        adc tlen
        tax
        rts
tcdone  inc tln                  ; (lines, not the last index)
        lda #4                   ; top = (16 - 4 * lines) / 2, at least 1
        sec
        sbc tln
        asl
        cmp #1
        bcs +
        lda #1
+       sta ttop
        lda #0
        sta tli
tcline  ldx tli                  ; each line: centered, 4 columns a letter
        lda tlens,x
        asl
        asl
        sta tt
        lda #40
        sec
        sbc tt
        lsr
        sta tcol
        lda tli
        asl
        asl
        adc ttop
        sta trow
        lda tli                  ; its letters from tlines + tli * 11
        asl
        sta tt
        asl
        asl
        clc
        adc tt
        adc tli
        sta tlx
        ldx tli
        lda tlens,x
        sta tlc
-       lda tlc
        beq ++
        ldx tlx
        lda tlines,x
        and #$3f
        jsr bigch
        inc tlx
        lda tcol
        clc
        adc #4
        sta tcol
        dec tlc
        jmp -
++      inc tli
        lda tli
        cmp tln
        bne tcline
        lda tln                  ; r = top + 4 * lines + 1
        asl
        asl
        sec
        adc ttop
        sta trow
        jsr lbstart              ; BY author
        lda #<t_by
        ldy #>t_by
        jsr catstr
        lda #<k_author
        ldy #>k_author
        jsr field
        jsr catfb
        ldx trow
        lda #WHITE
        jsr cline
        jsr lbstart              ; PAL60   1-2 PLAYERS
        lda #<k_region
        ldy #>k_region
        jsr field
        bcs +
        jsr catfb
        lda #<t_3sp
        ldy #>t_3sp
        jsr catstr
+       jsr catplayers
        lda lbn                  ; (catplayers ends with 2 spaces: off)
        sec
        sbc #2
        sta lbn
        lda trow
        clc
        adc #2
        tax
        lda #LGREY
        jsr cline
        lda trow                 ; PLAYER 1 PORT 2   PLAYER 2 PORT 1
        clc
        adc #4
        sta trow
        lda hdr+6
        and #4
        beq +
        lda #3                   ; (both: 33 characters from column 3)
        jmp ++
+       lda #12                  ; (one: 15 from column 12)
++      sta tcol
        ldx cur                  ; (ports swapped in CONFIG: 1 and 2)
        lda cfg_sw,x
        and #1
        sta tt
        lda #<t_p1
        ldy #>t_p1
        ldx tt
        beq +
        lda #<t_p1s
        ldy #>t_p1s
+       jsr tcport
        lda hdr+6
        and #4
        beq +
        lda tcol
        clc
        adc #3
        sta tcol
        lda #<t_p2
        ldy #>t_p2
        ldx tt
        beq ++
        lda #<t_p2s
        ldy #>t_p2s
++      jsr tcport
+       jsr lbstart
        lda #<t_load2
        ldy #>t_load2
        jsr catstr
        ldx #23
        lda #YELLOW
        jmp cline
tcport  sta sp                   ; "PLAYER n" in medium grey, "PORT m" light
        sty sp+1
        ldx trow
        ldy tcol
        lda #MGREY
        jsr print
        lda tcol
        clc
        adc #9
        sta tcol
        lda sp
        clc
        adc #9
        sta sp
        bcc +
        inc sp+1
+       ldx trow
        ldy tcol
        lda #LGREY
        jsr print
        lda tcol
        clc
        adc #6
        sta tcol
        rts
; bigch: A = screen code 0-63 at trow, tcol: 4 x 4 characters, rows white,
; white, light grey, medium grey
bigch   sta zm               ; * 16
        lda #0
        sta zm+1
        ldx #4
-       asl zm
        rol zm+1
        dex
        bne -
        lda zm
        clc
        adc #<bigfont
        sta zm
        lda zm+1
        adc #>bigfont
        sta zm+1
        lda #0
        sta tby
-       lda trow
        clc
        adc tby
        tax
        lda rowlo,x
        clc
        adc tcol
        sta dp
        lda rowhi,x
        adc #0
        sta dp+1
        ldx tby
        lda bigcols,x
        tax
        lda tby
        asl
        asl
        tay
        lda (zm),y
        sty tt
        ldy #0
        jsr bigput
        ldy tt
        iny
        lda (zm),y
        ldy #1
        jsr bigput
        ldy tt
        iny
        iny
        lda (zm),y
        ldy #2
        jsr bigput
        ldy tt
        iny
        iny
        iny
        lda (zm),y
        ldy #3
        jsr bigput
        inc tby
        lda tby
        cmp #4
        bne -
        rts
bigput  cmp #32                  ; (a space leaves the screen as it is)
        beq +
        jmp sbput
+       rts
bigcols !byte WHITE, WHITE, LGREY, MGREY
; cline: lbuf centered on row X in color A
cline   sta pcol
        lda #40
        sec
        sbc lbn
        lsr
        tay
        lda #<lbuf
        sta sp
        lda #>lbuf
        sta sp+1
        lda pcol
        jmp print
tln     !byte 0
tlen    !byte 0
tws     !byte 0
twl     !byte 0
tt      !byte 0
ttop    !byte 0
tli     !byte 0
tlx     !byte 0
tlc     !byte 0
tby     !byte 0
tlens   !fill 3, 0
tlines  !fill 33, 32
t_3sp   !scr "   ", 0
t_1sp   !scr " ", 0
t_p1    !scr "player 1", 0, "port 2", 0
t_p2    !scr "player 2", 0, "port 1", 0
t_p1s   !scr "player 1", 0, "port 1", 0
t_p2s   !scr "player 2", 0, "port 2", 0
t_load2 !scr "loading", 0

; ------------------------------------------------------------------ text
k_author !text "AUTHOR="
k_rel   !text "RELEASED="
k_region !text "REGION="
k_players !text "PLAYERS="
k_genre !text "GENRE="
k_pub   !text "PUBLISHER="
k_ver   !text "VERSION="
k_ctrl  !text "CONTROLS="
k_lic   !text "LICENSE="
k_tv    !text "TV="
k_diff  !text "DIFFICULTY="
t_s     !scr "s", 0
t_2sp   !scr "  ", 0
t_player !scr " player", 0
t_by    !scr "by ", 0
t_howto !scr "how to: ", 0
t_page  !scr "page ", 0
t_slash !scr "/", 0

        !source "screens.asm"
