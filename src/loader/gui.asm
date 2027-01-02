; C64U 2600 LOADER - v0.2's look (docs/mockups/v0.2, the GUI standard): the
; bars, keys, scroll bar and dialog boxes, and the screens made with them:
; the lists (Games: All, Games: Favorites), the game page, Quit.
; by Chris Kewl
;
; Text here is in the program's own font (tools/fonts/ck.fnt): lower case
; 1-26, upper case 65-90 (ck.ct converts it). The screens not moved over yet
; use the C64's own font and ui.asm (scrn, sbar...).

GREEN   = 5
RED     = 2
LRED    = 10
LGREEN  = 13
ROWS    = 18                     ; games on a page
FAVBIT  = 8                      ; cfg_sw: a favorite

        !convtab "ck.ct" {
; gfont / rfont: the program's own font, or the C64's (capitals). fields and
; titles are kept in the own font's codes: romc turns them into capitals
gfont   lda #$18
        sta $d018
        lda #0
        sta romf
        sta spfont
        rts
rfont   lda #0
        sta spfont
        lda #$15
        sta $d018
        lda #$80
        sta romf
        rts
romf    !byte $80
romc    bit romf                 ; A = a letter to show (X, Y kept)
        bpl +
        cmp #65
        bcc +
        cmp #91
        bcs +
        and #$1f
+       rts
; asc2ck: ASCII -> the own font's code
asc2ck  cmp #$61
        bcc +
        cmp #$7b
        bcs +
        and #$1f
        rts
+       cmp #$5b                 ; [ ]
        bcc +
        and #$1f
+       rts

; frame: an empty screen with the program's name on top
frame_  lda #0
        sta $d015
        sta $d020
        sta $d021
        jsr clrscr
        lda $d018                ; from the C64's font to ours: once nothing of
        cmp #$18                 ; it is on the screen any more
        beq +
-       bit $d011
        bpl -
+       jsr gfont
        lda #WHITE
        ldx #0
        ldy #13
        jsr text
        !text "C64U", 0
        lda #YELLOW
        ldx #0
        ldy #18
        jsr text
        !text "2600", 0
        lda #WHITE
        ldx #0
        ldy #23
        jsr text
        !text "v0.2", 0
        jmp facts                ; (look.asm)

; ------------------------------------------------------------------ text
; gst: start a text in buffer A/Y; gstr: add the one at A/Y; gnum: add A
gst     sta gbuf
        sty gbuf+1
        lda #0
        sta gn
        rts
gstr    sta sp
        sty sp+1
gstrs   lda gbuf
        sta dp
        lda gbuf+1
        sta dp+1
        ldx #0                   ; (sp),x by hand: two indexes
-       txa
        tay
        lda (sp),y
        ldy gn
        sta (dp),y
        cmp #0
        beq +
        inc gn
        inx
        bne -
+       rts
gnum    jsr num
        lda #<nbuf
        ldy #>nbuf
        jmp gstr
gbuf    !word 0
gn      !byte 0
gb1     !fill 41, 0
gb2     !fill 41, 0
gb3     !fill 41, 0

; gtitle: sp = game tp's title
gtitle  lda tp
        clc
        adc #32
        sta sp
        lda tp+1
        adc #0
        sta sp+1
        rts

; gcent: the text at sp centered on row X in color A
gcent   sta gcol
        stx grow
        ldy #$ff
-       iny
        lda (sp),y
        bne -
        sty gt
        lda #40
        sec
        sbc gt
        lsr
        tay
        ldx grow
        lda gcol
        jmp print
gcol    !byte 0
grow    !byte 0
gt      !byte 0

; ------------------------------------------------------------------ bars
; the standard's bar: bst, then up to three badd (A/Y = text, X = color),
; then bdraw (X = row): the line glows next to each label
bst     lda #0
        sta bn
        rts
badd    sta sp
        sty sp+1
        txa
        ldx bn
        sta bcol,x
        lda sp
        sta btl,x
        lda sp+1
        sta bth,x
        ldy #$ff
-       iny
        lda (sp),y
        bne -
        iny
        iny
        tya
        sta bw,x
        inc bn
        rts
bdraw   stx brw
        lda bn                   ; where they go
        cmp #1
        bne +
        lda #40
        sec
        sbc bw
        lsr
        sta bp
        jmp bglow
+       ldx #3
        stx bp
        ldx bn
        dex
        lda #37
        sec
        sbc bw,x
        sta bp,x
        cpx #2
        bne bglow
        lda #40                  ; the middle one between its neighbors
        clc
        adc bw
        sec
        sbc bw+2
        sbc bw+1
        lsr
        sta bp+1
bglow   ldx #39
        lda #DGREY
-       sta bg,x
        dex
        bpl -
        ldx #0
bg1     lda #4                   ; distance 4, 3: mid gray; 2, 1: light
        sta gt
-       ldy gt
        lda bgk,y
        pha
        lda bp,x
        sec
        sbc gt
        tay
        pla
        jsr bgset
        pha
        lda bp,x
        clc
        adc bw,x
        clc
        adc gt
        tay
        dey
        pla
        jsr bgset
        dec gt
        bne -
        inx
        cpx bn
        bne bg1
        ldx brw                  ; the line
        lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        ldy #39                  ; corners at its ends: down under the title,
        lda #$7d                 ; up over the keys: the two bars box the screen in
        ldx brw
        cpx #1
        bne bgln
        lda #$6e
bgln    ldx bg,y
        jsr sbput
        lda #$40
        dey
        bmi +
        bne bgln
        lda #$6d
        ldx brw
        cpx #1
        bne bgln
        lda #$70
        bne bgln
+       lda #0                   ; the labels
        sta bi
-       ldx bi
        lda btl,x
        sta sp
        lda bth,x
        sta sp+1
        lda bcol,x
        sta gcol
        lda bp,x
        tay
        lda #$a0
        ldx gcol
        jsr bput
        jsr blabel
        lda #$a0
        ldx gcol
        jsr bput
        inc bi
        lda bi
        cmp bn
        bne -
        jmp sides
blabel  ldx #0
        stx gt
-       sty grow
        ldy gt
        lda (sp),y
        beq +
        ora #$80
        ldy grow
        ldx gcol
        jsr bput
        inc gt
        jmp -
+       ldy grow
        rts
bput    jsr sbput
        iny
        rts
bgset   cpy #1                   ; bg,y = A for columns 1-38 (the corners stay dark gray)
        bcc +
        cpy #39
        bcs +
        sta bg,y
+       rts
bgk     !byte 0, LGREY, LGREY, MGREY, MGREY
bn      !byte 0
bi      !byte 0
brw     !byte 0
bcol    !byte 0, 0, 0
btl     !byte 0, 0, 0
bth     !byte 0, 0, 0
bw      !byte 0, 0, 0
bp      !byte 0, 0, 0
bg      !fill 40, 0

; gtbar: the title bar: sp = its text
gtbar   jsr bst
        lda sp
        ldy sp+1
        ldx #WHITE
        jsr badd
        ldx #1
        jmp bdraw

; gmsg: a message in the status bar: A/Y text, X color; row gmrow
gmsg    pha
        txa
        pha
        cpx #LGREEN              ; Done and Warn have a sound
        bne +
        ldx #SN_DONE
        jsr sound
+       cpx #LRED
        bne +
        ldx #SN_WARN
        jsr sound
+
        jsr bst
        pla
        tax
        pla
        jsr badd
        ldx gmrow
        jmp bdraw
gmrow   !byte 22

; ------------------------------------------------------------------ keys
; gkeys: A/Y = row, first F number, then four words (0-terminated, empty:
; no key there). gkoff: bit n set: word n is gray
gkeys   sta zm
        sty zm+1
        ldy #0
        lda (zm),y
        sta gkrow
        iny
        lda (zm),y
        ora #$30
        sta gkcap+1
        lda #1
        sta gkx
        lda gkoff
        sta gkm
        lda zm                   ; the first word
        clc
        adc #2
        sta zm
        bcc gk1_
        inc zm+1
gk1_    ldy #0
        lda (zm),y
        beq +
        lda #CYAN
        sta gcol
        lda #WHITE
        sta gt
        lda gkm
        lsr
        bcc ++
        lda #DGREY
        sta gcol
        sta gt
++      lda #<gkcap
        sta sp
        lda #>gkcap
        sta sp+1
        lda #$80
        sta prev
        ldx gkrow
        ldy gkx
        lda gcol
        jsr print
        lda #0
        sta prev
        lda zm
        sta sp
        lda zm+1
        sta sp+1
        lda gkx
        clc
        adc #3
        tay
        ldx gkrow
        lda gt
        jsr print
+       lsr gkm
        inc gkcap+1
        inc gkcap+1
        lda gkx
        clc
        adc #10
        sta gkx
        cmp #41
        bcs +
        ldy #$ff                 ; past the 0
-       iny
        lda (zm),y
        bne -
        tya
        sec                      ; (+1)
        adc zm
        sta zm
        bcc gk1_
        inc zm+1
        bne gk1_
+       rts
gkcap   !text "F1", 0
gkrow   !byte 0
gkx     !byte 0
gkm     !byte 0
gkoff   !byte 0

; ------------------------------------------------------------------ scroll bar
; gsbar: column 39 (part of the right side) from row 2, ROWS high: gstop = first shown, A = how many
gsbar   sta gsn
        cmp #ROWS + 1
        bcs +
        rts
+       lsr                      ; thumb = (ROWS * ROWS + n / 2) / n
        clc
        adc #<(ROWS * ROWS)
        sta gm
        lda #>(ROWS * ROWS)
        adc #0
        sta gm+1
        lda gsn
        jsr gdiv
        stx gsth
        lda gstop
        clc
        adc #ROWS
        cmp gsn
        bcc +
        lda #ROWS                ; (the end: all the way down)
        sec
        sbc gsth
        jmp ++
+       lda #ROWS                ; (ROWS - thumb) * top / (n - ROWS)
        sec
        sbc gsth
        ldx gstop
        jsr gmul
        lda gsn
        sec
        sbc #ROWS
        jsr gdiv
        txa
++      sta gsp
        clc
        adc gsth
        sta gsth
        lda #0
        sta gt
-       lda gt
        clc
        adc gsrow
        tax
        lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        ldy #39
        lda gt
        cmp gsp
        bcc +
        cmp gsth
        bcs +
        lda #$a0
        ldx #LGREY
        bne ++
+       lda #$66
        ldx #MGREY
++      jsr sbput
        inc gt
        lda gt
        cmp #ROWS
        bne -
        rts
gmul    sta gmt                  ; gm = A * X
        lda #0
        sta gm
        sta gm+1
-       dex
        bmi +
        clc
        lda gm
        adc gmt
        sta gm
        bcc -
        inc gm+1
        bne -
+       rts
gdiv    sta gmt                  ; X = gm / A
        ldx #0
-       lda gm
        sec
        sbc gmt
        tay
        lda gm+1
        sbc #0
        bcc +
        sta gm+1
        sty gm
        inx
        bne -
+       rts
gm      !word 0
gmt     !byte 0
gsn     !byte 0
gsth    !byte 0
gsp     !byte 0
gstop   !byte 0
gsrow   !byte 2                  ; its first row

; ------------------------------------------------------------------ dialog boxes
; dbox: a box 34 wide at column 3, the rest of the screen dimmed. A/Y = its
; description: top row, height, color, how many buttons, the one picked at
; first, the buttons' row; the title (0); for each button its column and its
; words (as wide as the button, 0). Then put the text in, and dask.
dbox    sta zm
        sty zm+1
        ldx #0                   ; dim
        lda #DGREY
-       sta $d800,x
        sta $d900,x
        sta $da00,x
        sta $dae8,x
        inx
        bne -
        stx $d015
        ldy #5
-       lda (zm),y
        sta dtop,y
        dey
        bpl -
        lda dtop
        sta gt
        lda #0
        sta bi
dbrow   ldx gt
        lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        ldx #0                   ; top, middle or bottom row's characters
        lda bi
        beq +
        ldx #3
        clc
        adc #1
        cmp dhgt
        bne +
        ldx #6
+       stx grow
        ldy #3
        lda dchr,x
        jsr dput
-       ldx grow
        lda dchr+1,x
        jsr dput
        cpy #36
        bne -
        ldx grow
        lda dchr+2,x
        jsr dput
        inc gt
        inc bi
        lda bi
        cmp dhgt
        bne dbrow
        lda zm                   ; the title in the top line
        clc
        adc #6
        sta sp
        sta dnext
        lda zm+1
        adc #0
        sta sp+1
        sta dnext+1
        jsr bst
        lda sp
        ldy sp+1
        ldx dcol
        jsr badd
        lda bw                   ; (the buttons are after it)
        clc
        adc dnext
        sta dnext
        bcc +
        inc dnext+1
+       lda dnext                ; (width = length + 2: one too many)
        bne +
        dec dnext+1
+       dec dnext
        lda bw                   ; column 20 - (w / 2)
        lsr
        eor #$ff
        sec
        adc #20
        tay
        ldx dtop
        lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        lda dcol
        sta gcol
        lda #$a0
        ldx gcol
        jsr bput
        jsr blabel
        ldx #SN_DING
        lda dcol
        cmp #LRED
        bne +
        ldx #SN_WARN
+       jsr sound
        lda #$a0
        ldx gcol
        jmp bput
dput    ldx dcol
        jmp bput
dchr    !byte $70, $40, $6e, $5d, $20, $5d, $6d, $40, $7d
dtop    !byte 0                  ; (in this order)
dhgt    !byte 0
dcol    !byte 0
dnum    !byte 0
dsel    !byte 0
dbr     !byte 0
dnext   !word 0

; dask: draw the buttons, wait; A = the button pressed, $ff for <- (cancel)
dask    jsr dbtns
        jmp dakey
dbtns   lda dnext
        sta zm
        lda dnext+1
        sta zm+1
        lda #0
        sta bi
-       ldy #0
        lda (zm),y
        pha
        inc zm
        bne +
        inc zm+1
+       lda zm
        sta sp
        lda zm+1
        sta sp+1
        lda #$80
        sta prev
        ldx #LGREY
        lda bi
        cmp dsel
        bne +
        ldx #CYAN
+       stx gcol
        pla
        tay
        ldx dbr
        lda gcol
        jsr print
        lda #0
        sta prev
        ldy #$ff
--      iny
        lda (zm),y
        bne --
        tya
        sec
        adc zm
        sta zm
        bcc +
        inc zm+1
+       inc bi
        lda bi
        cmp dnum
        bne -
        rts
dakey   jsr getkey
        cmp #K_RIGHT
        beq danext
        cmp #K_DOWN
        beq danext
        cmp #K_LEFT
        beq daprev
        cmp #K_UP
        beq daprev
        cmp #K_BACK
        bne +
        lda #$ff
        rts
+       cmp #K_RET
        bne dakey
        lda dsel
        rts
danext  ldx dsel
        inx
        cpx dnum
        bne +
        ldx #0
+       stx dsel
        jmp dask
daprev  dec dsel
        bpl +
        ldx dnum
        dex
        stx dsel
+       jmp dask

; ------------------------------------------------------------------ the games
; sortgames: after reading the folder: order = the games by title, ginfo =
; each one's genre (9), year (4) and players (3), for the list
ginfo1  lda ig                   ; game ig (its header's in hdr): its line
        jsr infoptr
        ldy #15
        lda #32
-       sta (zd),y
        dey
        bpl -
        lda #<k_genre
        sta gkey
        lda #>k_genre
        sta gkey+1
        ldx #0
        lda #9
        jsr gi2
        lda #<k_rel
        sta gkey
        lda #>k_rel
        sta gkey+1
        ldx #9
        lda #4
        jsr gi2
        lda #<k_players
        sta gkey
        lda #>k_players
        sta gkey+1
        ldx #13
        lda #3
        jmp gi2
gi2     stx grow                 ; field gkey, A letters at most, at X
        sta gt
        lda gkey
        ldy gkey+1
        jsr gfield
        bcs ++
        lda ig
        jsr infoptr
        lda zd
        clc
        adc grow
        sta zd
        bcc +
        inc zd+1
+       ldy #0
-       lda fbuf,y
        beq ++
        sta (zd),y
        iny
        cpy gt
        bne -
++      rts
gkey    !word 0
; infoptr: zd = ginfo + A * 16
infoptr ldy #0
        sty zd+1
        asl
        asl
        asl
        rol zd+1
        asl
        rol zd+1
        clc
        adc #<ginfo
        sta zd
        lda zd+1
        adc #>ginfo
        sta zd+1
        rts
; gfield: as field, with upper and lower case
gfield  ldx #$80
        stx fmix
        jsr field
        lda #0
        sta fmix                 ; (carry kept)
        rts

sortgames
        lda #0
        sta bi
so1     lda bi                   ; put game bi in its place
        cmp ngames
        beq so9
        jsr gameptr
        ldx bi
so2     cpx #0
        beq so8
        lda tp
        pha
        lda tp+1
        pha
        lda order-1,x
        jsr gameptr              ; zd = the one before
        lda tp
        sta zd
        lda tp+1
        sta zd+1
        pla
        sta tp+1
        pla
        sta tp
        ldy #32
-       lda (zd),y
        jsr fold
        sta gt
        lda (tp),y
        jsr fold
        cmp gt
        bcc +                    ; it goes before that one
        bne so8
        lda (tp),y
        beq so8
        iny
        bne -
+       lda order-1,x
        sta order,x
        dex
        jmp so2
so8     lda bi
        sta order,x
        inc bi
        jmp so1
so9     rts
fold    cmp #0                   ; letters after digits, either case
        beq +
        cmp #27
        bcs +
        ora #$40
+       rts

; mkview: view = the games in this list (all, or the favorites), nview; the
; cursor stays on cur, or as near as it can
mkview  ldx #0
        stx bi
        stx nview
-       ldx bi
        cpx ngames
        beq ++
        ldy order,x
        lda gfav
        beq +
        lda cfg_sw,y
        and #FAVBIT
        beq +++
+       tya
        ldx nview
        sta view,x
        cpy cur
        bne +
        stx vcur
+       inc nview
+++     inc bi
        jmp -
++      lda nview
        beq +
        lda vcur
        cmp nview
        bcc +
        ldx nview
        dex
        stx vcur
+       jmp pick
; pick: cur = the game at vcur
pick    ldx vcur
        lda nview
        beq +
        lda view,x
        sta cur
+       rts
gfav    !byte 0                  ; 1: the favorites
vcur    !byte 0
nview   !byte 0

; mainpage: the list
mainpage
        lda gfav                 ; (SC_GL, or 1)
        sta scrid
        jsr frame_
        jsr mkview
        lda #22
        sta gmrow
        lda #0
        ldx nview                ; (an empty list: nothing to select)
        bne +
        lda #3
+       sta gkoff
        lda #<k_main1
        ldy #>k_main1
        jsr gkeys
        lda #0
        sta gkoff
        lda #<k_main2
        ldy #>k_main2
        ldx gfav
        beq +
        lda #<k_favs2
        ldy #>k_favs2
+       jsr gkeys
        lda #<t_all
        ldy #>t_all
        ldx gfav
        beq +
        lda #<t_favs
        ldy #>t_favs
+       ldx ngames
        bne +
        lda #<t_gms
        ldy #>t_gms
+       sta sp
        sty sp+1
        jsr gtbar
        jsr mdirty               ; settings not saved: a * by Config
        bcc mdraw
        ldx #23
        jsr cstar
mdraw   jsr drawlist
        lda bkq
        beq +
        jmp offer                ; (gui4.asm)
+       lda ngames
        bne mloop
        lda nogseen
        bne mloop
        jmp nogames_
mloop   jsr getkey
        ldx nview
        bne +
        jmp mkeys                ; (an empty list: moving, opening: nothing)
+       cmp #K_DOWN
        bne +
        ldx vcur
        inx
        cpx nview
        bcc mgo
        bcs mloop
+       cmp #K_UP
        bne +
        ldx vcur
        beq mloop
        dex
mgo     stx vcur
        jsr pick
        jmp mdraw
+       cmp #K_PLUS
        beq mpgdn
        cmp #K_RIGHT
        bne +
mpgdn   lda vcur                 ; a page on (the last one: the last game)
        clc
        adc #ROWS
        tax
        cpx nview
        bcc mgo
        ldx nview
        dex
        jmp mgo
+       cmp #K_MINUS
        beq mpgup
        cmp #K_LEFT
        bne +
mpgup   lda vcur
        sec
        sbc #ROWS
        tax
        bcs mgo
        ldx #0
        beq mgo
+       cmp #K_RET
        beq mopen
        cmp #K_F1
        beq mopen
        cmp #K_STAR
        bne +
        jsr togfav
        jmp mainfav
+       cmp #K_F3
        bne +
        jsr random
        sta vcur
        jsr pick
        lda cfg_sw+MI            ; F3: its page, or (Config) play it
        and #4
        beq mopen
        jmp rungame
mopen   jmp gamepage
+       cmp #$30                 ; a letter or digit: the next game with it
        bcc mkeys
        sta gt
        ldx vcur
-       inx
        cpx nview
        bcc +
        ldx #0
+       lda view,x
        jsr gameptr              ; (X kept)
        ldy #32
        lda (tp),y
        jsr fold
        cmp gt
        beq +
        cpx vcur                 ; (all the way round: none)
        bne -
        jmp mloop
+       jmp mgo
mkeys
        !if PUBLIC = 0 {
        cmp #K_AT                ; test builds: @ crashes, to see its screen
        bne +
        lda #SC_ZZ
        sta scrid
        brk
        nop
+
        }
        cmp #K_F2
        bne +
        jsr reread
        jmp mainpage
+       cmp #K_F4                ; the other list
        bne +
        lda gfav
        eor #1
        sta gfav
        jmp mainpage
+       cmp #K_F5
        bne +
        jmp mcfg
+       cmp #K_F6
        bne +
        jmp about
+       cmp #K_F7
        bne +
        jmp help
+       cmp #K_F8
        bne +
        jmp quit
+       jmp mloop
; mainfav: after *: the list again, and a word if it couldn't be saved
mainfav php
        jsr frame_               ; (the box may have been over it)
        jsr mkview
        plp
        bcc +
        lda #1
        sta mwarn
+       jmp mainpage
mwarn   !byte 0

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

reread  = refind                 ; F2: the games folder again (gui4.asm)

; drawlist: the page with the cursor on it, the hint and the status bar
drawlist
        ldx #2
-       jsr clrrow
        inx
        cpx #2 + ROWS + 2
        bne -
        lda nview
        bne +
        jmp dlnone
+       lda vcur                 ; the page: top = vcur / ROWS * ROWS
        ldx #0
        sec
-       inx
        sbc #ROWS
        bcs -
        stx gpage
        adc #ROWS
        sta gt
        lda vcur
        sec
        sbc gt
        sta gstop
        sta di
dlrow   lda di
        sec
        sbc gstop
        clc
        adc #2
        sta drow
        ldx di
        lda view,x
        sta ig
        jsr gameptr
        jsr infoptr2
        ldx #LGREY               ; colors: the title, the rest
        stx dc1
        ldx #MGREY
        stx dc2
        ldy #63
        lda (tp),y               ; can't run here: dark
        beq +
        ldx #DGREY
        stx dc1
        stx dc2
+       lda di
        cmp vcur
        bne +
        lda #CYAN
        sta dc1
        sta dc2
        lda #$80
        sta prev
        ldx drow                 ; the bar
        lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        ldy #38
-       lda #$a0
        ldx #CYAN
        jsr sbput
        dey
        bne -
+       ldx ig                   ; its heart (not in the favorites)
        lda cfg_sw,x
        and #FAVBIT
        beq +
        lda gfav
        bne +
        lda #<t_heart
        sta sp
        lda #>t_heart
        sta sp+1
        ldx drow
        ldy #1
        lda #RED
        bit prev
        bpl ++
        lda #CYAN
++      jsr print
+       lda #<gb3                ; the title: 19 letters at most
        ldy #>gb3
        jsr gst
        jsr gtitle
        jsr gstrs
        lda #0
        sta gb3+19
        lda #<gb3
        sta sp
        lda #>gb3
        sta sp+1
        ldx drow
        ldy #3
        lda dc1
        jsr print
        ldy #8                   ; genre, year
-       lda (zd),y
        sta gb3,y
        dey
        bpl -
        lda #0
        sta gb3+9
        ldx drow
        ldy #23
        lda dc2
        jsr print
        ldy #12
-       lda (zd),y
        sta gb3-9,y
        dey
        cpy #8
        bne -
        lda #0
        sta gb3+4
        ldx drow
        ldy #33
        lda dc2
        jsr print
        lda #0
        sta prev
        inc di
        lda di
        cmp nview
        beq +
        sec
        sbc gstop
        cmp #ROWS
        beq +
        jmp dlrow
+       lda nview
        jsr gsbar
        jsr letters
        lda cur                  ; the hint: the title, how many players
        sta ig
        jsr gameptr
        jsr infoptr2
        jsr gtitle
        ldx #21
        lda #LGREY
        ldy #13
        sta ghcol
        stx ghrow
        lda (zd),y
        cmp #32                  ; (no players: it goes where a hint goes)
        bne +
        lda #LGREY
        jsr ghintc
        jmp dlstat
+       ldy #1
        ldx #39
        jsr ghstrip
        ldx #21
        ldy #2
        lda #LGREY
        jsr print
        lda #<gb3
        ldy #>gb3
        jsr gst
        ldy #13
        ldx #0
-       lda (zd),y
        cmp #32
        beq +
        sta gb3,x
        inx
        iny
        cpy #16
        bne -
+       lda #0
        sta gb3,x
        stx gn
        lda gb3
        ldx gn
        cpx #1
        bne +
        cmp #$31
        bne +
        lda #<t_player1
        ldy #>t_player1
        jmp ++
+       lda #<t_players
        ldy #>t_players
++      jsr gstr
        lda #<gb3
        sta sp
        lda #>gb3
        sta sp+1
        lda #MGREY               ; (its end of the strip: mid gray)
        sta ghcol
        lda #37
        sec
        sbc gn
        tay
        ldx #39
        jsr ghstrip
        lda #38
        sec
        sbc gn
        tay
        ldx #21
        lda #MGREY
        jsr print
        jsr ghend
dlstat  lda mwarn
        beq +
        lda #0
        sta mwarn
        lda #<t_notsv
        ldy #>t_notsv
        ldx #LRED
        jmp gmsg
+       jsr bst                  ; 1 of 54 ... Page 1/3
        jsr gplace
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
        ldx #0                   ; pages = (nview + ROWS - 1) / ROWS
        lda nview
        clc
        adc #ROWS - 1
        sec
-       inx
        sbc #ROWS
        bcs -
        dex
        txa
        jsr gnum
        lda #<gb2
        ldy #>gb2
        ldx #LBLUE
        jsr badd
        ldx #22
        jmp bdraw
; an empty list
dlnone  lda #<t_nofav1
        ldy #>t_nofav1
        ldx gfav
        bne +
        lda #<t_nogames1
        ldy #>t_nogames1
+       sta sp
        sty sp+1
        ldx #3
        ldy #3
        lda #LGREY
        jsr print
        lda gfav
        beq +
        lda #<t_nofav2
        sta sp
        lda #>t_nofav2
        sta sp+1
        ldx #21
        jsr ghint
+       lda #<t_nofavs
        ldy #>t_nofavs
        ldx gfav
        bne +
        lda #<t_nogm
        ldy #>t_nogm
+       ldx #LBLUE
        jmp gmsg
infoptr2 lda ig
        jmp infoptr
; gplace: gb1 = "1 of 54"
gplace  lda #<gb1
        ldy #>gb1
        jsr gst
        ldx vcur
        inx
        txa
        jsr gnum
        lda #<t_of_
        ldy #>t_of_
        jsr gstr
        lda nview
        jmp gnum
di      !byte 0
drow    !byte 0
dc1     !byte 0
dc2     !byte 0
gpage   !byte 0

; togfav: * : cur a favorite, or (after asking) not anymore; saved right
; away. Carry set if it couldn't be saved
togfav  ldx cur
        lda cfg_sw,x
        and #FAVBIT
        beq +
        lda cfg_sw+MI            ; (Config: don't ask)
        and #NOASK
        bne +
        lda #<d_unfav
        ldy #>d_unfav
        jsr dbox
        lda cur
        jsr gameptr
        jsr gtitle
        ldx #9
        ldy #5
        lda #WHITE
        jsr print
        ldx #11
        ldy #5
        lda #LGREY
        jsr text
        !text "Are you sure you wish to", 0
        ldx #12
        ldy #5
        lda #LGREY
        jsr text
        !text "remove this from Favorites?", 0
        jsr dask
        cmp #0
        beq +
        clc                      ; (kept)
        rts
+       ldx cur
        lda cfg_sw,x
        eor #FAVBIT
        sta cfg_sw,x
        jmp idxwrite
d_unfav !byte 7, 10, WHITE, 2, 1, 14
        !text "Remove Favorite", 0
        !byte 6
        !text "    Remove   ", 0
        !byte 21
        !text "     Keep    ", 0

; quit: the question over the list
quit    lda #SC_QT
        sta scrid
        jsr anydirty
        bcs quits
        lda #<d_quit
        ldy #>d_quit
        jsr dbox
        jsr quitq
        ldx #11
        ldy #5
        lda #LGREY
        jsr text
        !text "The C64 will reset to BASIC.", 0
        jsr dask
        cmp #0
        beq quitnow
        jmp mainpage
quits   lda #<d_quits            ; settings not saved
        ldy #>d_quits
        jsr dbox
        jsr quitq
        ldx #11
        ldy #5
        lda #LGREY
        jsr text
        !text "Some settings aren't saved.", 0
        jsr dask
        cmp #1
        beq quitnow
        cmp #0
        bne +
        jsr saveall
        bcc quitnow
        inc mwarn
+       jmp mainpage
quitnow jsr slowdown
        sei
        lda #$37
        sta $01
        jmp ($fffc)
quitq   ldx #10
        ldy #5
        lda #WHITE
        jsr text
        !text "Quit C64U 2600?", 0
        rts
d_quits !byte 8, 8, WHITE, 3, 2, 13
        !text "Quit", 0
        !byte 6
        !text "  Save  ", 0
        !byte 16
        !text "  Quit  ", 0
        !byte 26
        !text "  Stay  ", 0
; cstar: a yellow * in F5's place on row X
cstar   lda #<t_star
        sta sp
        lda #>t_star
        sta sp+1
        ldy #23
        lda #YELLOW
        jmp print
d_quit  !byte 8, 8, WHITE, 2, 1, 13
        !text "Quit", 0
        !byte 6
        !text "     Quit    ", 0
        !byte 21
        !text "     Stay    ", 0

k_main1 !byte 23, 1
        !text "Select", 0, "Random", 0, "Config", 0, "Help", 0
k_main2 !byte 24, 2
        !text "Disk", 0, "Favs", 0, "About", 0, "Quit", 0
k_favs2 !byte 24, 2
        !text "Disk", 0, "List", 0, "About", 0, "Quit", 0
k_game  !byte 24, 1
        !text "Play", 0, "Shots", 0, "Config", 0, "Help", 0
t_all   !text "Games: All", 0
t_gms   !text "Games", 0
t_favs  !text "Games: Favorites", 0
t_heart !text "~", 0
t_player1 !text " Player", 0
t_players !text " Players", 0
t_page_ !text "Page ", 0
t_slash_ !text "/", 0
t_dot_  !text ".", 0
t_of_   !text " of ", 0
t_reading !text "Reading: Games", 0
t_notsv !text "Not Saved", 0
t_nofav1 !text "No favorites yet.", 0
t_nofav2 !text "* on a game adds it here.", 0
t_nofavs !text "No Favorites", 0
t_nogames1 !text "No games in the games folder.", 0
t_nogm  !text "No Games", 0
t_plays !text "RETURN plays. { goes to the list.", 0
t_back_ !text "{ goes to the list.", 0
t_noshots !text "No Shots", 0
t_shots_ !text " Shots", 0
t_favorite !text "~ Favorite", 0
t_needs !text "Needs C64U 2600 v", 0
t_kind_ !text "Can't Play This Kind Yet", 0
t_by_   !text "By ", 0
t_and   !text " & ", 0
        }
