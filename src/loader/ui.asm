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
K_SAVER = 19                     ; the up arrow key: the screensaver
K_AT    = 18                     ; (test builds)


; ------------------------------------------------------------------ screens
; scrbuf: A/Y packed -> BUFB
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
; sides: the box's sides, from the title bar to the status bar: with the title
; bar (the status bar's row: gmrow), and again with the status bar
sides   ldx brw
        cpx #1
        bne sdl
        ldx gmrow
sdl     dex
        cpx #2
        bcc +
        stx sbrow
        lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        ldy #0
        jsr side1
        ldy #39
        jsr side1
        ldx sbrow
        bne sdl
+       rts
; letters: a list with two pages or more: # to S down the left side, on later
; pages as far as the last letter they need. White: a name on this page (view,
; from gstop) starts with it. Names past that: letters nobody uses here make
; room, the lowest on the screen first
LROWS   = 20                     ; rows 2-21
lmark   = gb1                    ; #, A-Z: 0 no, 1 dark, 2 white
letters lda nview
        cmp #ROWS + 1
        bcs +
        rts
+       ldx #26
        lda #0
-       sta lmark,x
        dex
        bpl -
        lda #LROWS - 1           ; the last letter shown
        sta lhi
        ldx gstop
-       stx lix
        lda view,x
        jsr gameptr
        ldy #32
        lda (tp),y
        jsr fold
        sec
        sbc #$40
        bcc +
        cmp #27
        bcc ++
+       lda #0
++      tax
        lda #2
        sta lmark,x
        ldy gstop                ; (page 1 stays at S)
        beq +
        cpx lhi
        bcc +
        stx lhi
+       ldx lix
        inx
        cpx nview
        bcs +
        txa
        sec
        sbc gstop
        cmp #ROWS
        bcc -
+       lda lhi                  ; the 20 up to lhi: dark, unless they're used
        tax
        sec
        sbc #LROWS
        sta lix
-       lda lmark,x
        bne +
        inc lmark,x
+       dex
        cpx lix
        bne -
        ldy #0                   ; too many: the dark ones go, from the end
        ldx #26
-       lda lmark,x
        beq +
        iny
+       dex
        bpl -
        ldx #26
-       cpy #LROWS + 1
        bcc +
        lda lmark,x
        cmp #1
        bne ++
        dec lmark,x
        dey
++      dex
        bpl -
+       ldx #0
        lda #2
        sta sbrow
-       lda lmark,x
        beq ++
        stx lix
        ldx #DGREY
        cmp #1
        beq +
        ldx #WHITE
+       stx lhi
        ldx sbrow
        lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        inc sbrow
        lda lix
        ora #$40
        cmp #$40
        bne +
        lda #$23
+       ldx lhi
        ldy #0
        jsr sbput
        ldx lix
++      inx
        cpx #27
        bne -
        rts
lhi     !byte 0
lix     !byte 0
side1   lda (dp),y               ; (not over the scroll bar or the letters)
        cmp #$20
        bne +
        lda #$5d
        ldx #DGREY
        jmp sbput
+       rts
sbcol   !byte 0
sbrow   !byte 0
sbw     !byte 0
sbp     !byte 0
sbe     !byte 0
sbt     !byte 0

; ------------------------------------------------------------------ keys
; getkey: waits for every key to be up, then for one of ours; A = K_...
getkey  jsr scankey              ; wait for every key up, then for a key
        beq gkfree
        cmp gklast               ; (a cursor key or the stick still held: again
        bne getkey               ; after 0.3 seconds, then 15 times a second)
        lda jtick
        sec
        sbc gkt
        cmp gkrep
        bcc getkey
        lda #4
        jmp gkagain
gkfree  lda #0
        sta gklast
-       jsr idle                 ; (look.asm: the screensaver)
        jsr scankey
        bne +
        lda jbev                 ; button 2 or 3?
        beq -
        ldx #0
        stx jbev
        ldx xv + X_BTN           ; (1: two buttons, 2: three)
        cpx #2
        bne gkbk
        and #$40
        bne gkbk
        beq gkmenu
gkbk    lda #K_BACK
        bne gkgo
+       ldx jraw
        bne *+5
        jmp gkkey
        cmp #K_RET
        bne gkgo                 ; the stick
; fire: RETURN when it's let go; held for the Hold Time: the Menu
        lda jtick
        sta gkt
-       jsr scankey
        lda jraw
        and #$10
        beq +
        lda xv + X_BTN           ; (3 buttons: that's button 2's job)
        cmp #2
        beq -
        jsr jheldt
        bcc -
gkmenu  lda lkon                 ; (not one over another)
        bne getkey
        ldx #<(OVL + 6)          ; gui7.asm: the keys on screen as a list
        jsr lkcall
        cmp #0
        beq getkey
        rts
+       lda jtick                ; (up for a moment: a bouncing button isn't two)
        sta gkt
-       jsr scankey
        lda jtick
        sec
        sbc gkt
        cmp #3
        bcc -
        lda #K_RET
gkgo    sta gk1
        ldx #0
        cmp #K_RET               ; the cursor keys: these repeat
        bcc +
        cmp #K_LEFT
        beq +
        cmp #K_RIGHT
        bne ++
+       tax
++      stx gklast
        lda #18
gkagain sta gkrep
        lda jtick
        sta gkt
        lda #0
        sta idl
        sta idl+1
        lda gklast
        bne +
        lda gk1
+       jmp keysnd
; jheldt: carry set if it's the Hold Time since gkt
jheldt  ldx xv + X_HOLD
        lda jtick
        sec
        sbc gkt
        cmp holdt,x
        rts
holdt   !byte 60, 90, 120, 150, 180
gklast  !byte 0
gkt     !byte 0
gkrep   !byte 0
gkkey   cmp #K_SAVER
        bne +
        jsr saver
        jmp getkey
+       sta gk1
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
        jmp gkgo
gkfr    !byte 0
gkseen  !byte 0
gk1     !byte 0
gksh    !byte 0
; joyscan: jraw = the joystick now, in Player 1's port: bits 0-4 up, down, left,
; right, fire; 5, 6 buttons 2, 3 (POTX, POTY: down is a low value, as on other
; C64 programs). jbev: buttons 2, 3 that went down since it was last cleared
joyscan lda #$ff
        sta $dc00
        lda cfg_sw+MI
        lsr
        lda $dc00
        bcc +
        lda $dc01                ; (port 1: with no key's column on, only the stick)
+       eor #$1f
        and #$1f
        sta jraw
        ldx xv + X_BTN
        bne +
        stx jbup                 ; (1 button: there are no others)
        stx jbev
        rts
+       lda cfg_sw+MI            ; which port's POTs: bit 7 port 2, 6 port 1
        lsr
        lda #$bf
        bcc +
        lda #$7f
+       sta $dc00
        ldx #48                  ; 3 ms, by the lines on the screen
-       jsr rsplit
        lda $d012
        cmp jline
        beq -
        sta jline
        dex
        bne -
        lda $d41a
        asl                      ; (carry: up)
        lda #0
        bcs +
        lda #$40
+       ldy $d419
        bmi +
        ora #$20
+       ldx xv + X_BTN           ; (2 buttons: no third)
        cpx #2
        beq +
        and #$20
+       tax
        and jbup                 ; down, and it was up before
        ora jbev
        sta jbev
        txa
        eor #$60
        sta jbup
        txa
        ora jraw
        sta jraw
        rts
jraw    !byte 0
jbup    !byte 0
jbev    !byte 0
jline   !byte 0
; scankey: A = the key down now (0: none); jraw isn't 0 if it's the stick or fire
skhit   lda jrk-1,x
        rts
jrk     !byte K_UP, K_DOWN, K_LEFT, K_RIGHT, K_RET
scankey jsr rsplit
        jsr joyscan
        lda #0
        sta shift
        ldx #0
        lda jraw
        and #$1f
        sta jraw
        beq scankb
-       inx
        lsr
        bcs skhit
        bcc -
scankb  lda #$ff                 ; the keyboard. A joystick in port 1 types keys
        sta $dc00                ; that aren't there: nothing, while it's moved
        lda $dc01
        cmp #$ff
        beq +
        lda #0
        rts
+
        lda #0                   ; nothing down at all?
        sta $dc00
        lda $dc01
        cmp #$ff
        bne +
        lda #0
        rts
+       lda #$fd                 ; SHIFT (left: row 1 bit 7, right: row 6 bit 4)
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
        jsr rsplit
        ldy #0                   ; then the letters and digits, RUN/STOP
        lda #$fd
        sta kcl
--      lda kcl
        sta $dc00
        lda $dc01
        ldx #8
-       lsr
        bcs ++
        pha
        lda kltr,y
        bne +++
        pla
++      iny
        dex
        bne -
        sec
        rol kcl
        cpy #56
        bne --
        lda #0
        rts
+++     sta kcl                  ; (found: its code)
        pla
        lda kcl
        rts
+       lda shift
        beq +
        lda kshf,x
        rts
+       lda kcod,x
        rts
shift   !byte 0
;               RET    CRSR>    F7     F1     F3     F5     CRSRv   <-      *      +      -
kcol    !byte $fe,   $fe,     $fe,   $fe,   $fe,   $fe,   $fe,    $7f,    $bf,   $df,   $df,   $df
kbit    !byte $02,   $04,     $08,   $10,   $20,   $40,   $80,    $02,    $02,   $01,   $08,   $40
kcod    !byte K_RET, K_RIGHT, K_F7,  K_F1,  K_F3,  K_F5,  K_DOWN, K_BACK, K_STAR, K_PLUS, K_MINUS, K_AT
kshf    !byte K_RET, K_LEFT,  K_F8,  K_F2,  K_F4,  K_F6,  K_UP,   K_BACK, K_STAR, K_PLUS, K_MINUS, K_AT
NKEYS   = 11 + 1 - PUBLIC
kcl     !byte 0
; columns 1-7, rows 0-7: the key's letter or digit (ASCII), 0: not used
kltr    !byte $33, $57, $41, $34, $5a, $53, $45, 0
        !byte $35, $52, $44, $36, $43, $46, $54, $58
        !byte $37, $59, $47, $38, $42, $48, $55, $56
        !byte $39, $49, $4a, $30, $4d, $4b, $4f, $4e
        !byte 0, $50, $4c, 0, 0, 0, 0, 0
        !byte 0, 0, 0, 0, 0, 0, K_SAVER, 0
        !byte $31, 0, 0, $32, 0, 0, $51, K_BACK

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

; ------------------------------------------------------------------ shared with the older screens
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

; ------------------------------------------------------------------ the games' Help pages
; htpage: the game's page hp2 (1 = its first) from IBUF, rows 3 on.
; A line: attribute, then screen codes to a 0. Attribute 0: light grey at
; column 3, 1: a heading (white) at column 1; both go down a row. 2: column, color, then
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
        lda #1                   ; (a heading, and v0.11's pages: column 1)
        cpx #1
        beq +
        ldy iold
        bne +
        lda #3
+       sta hcolx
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
        sta iold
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
        lda #'H'                 ; (I: made for v0.11, in capitals)
        jsr secfind
        bcc +
        inc iold
        lda #'I'
        jsr secfind
        bcs liend
+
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
sbload  lda #<t_rhelp            ; "Reading: Help" in the status bar meanwhile
        ldy #>t_rhelp
        ldx #YELLOW
        jmp gmsg
iold    !byte 0                  ; 1: the pages were made for v0.11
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

; ------------------------------------------------------------------ GAMES.IDX
; idxread: GAMES.IDX (if there) -> the saved configs; lines for games not
; here are kept for writing it back
idxread lda #0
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
irnone  jsr irkeep
        jmp irnext
irkeep  ldy #0                   ; not here: keep the line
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
        rts
irfound ldx ig
        cpx #MI                  ; (the menu's line, from v0.11: kept, and it
        bne +                    ; counts while there's no settings file)
        lda inifile
        bne irnone
        tya
        pha
        jsr irkeep
        pla
        tay
+       tya                      ; the values: TV= LEFT= RIGHT= PORTS=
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
        jmp iwkeep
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
        jsr gameptr
        jsr addnam
        lda iwc
        bne +
        jmp iwfav
+       ldx ig                   ; TV=COLOR / TV=B&W
        lda sv_swb,x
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
        lda sv_swb,x
        and #$40
        bne +
        lda #<i_lb
        ldy #>i_lb
        jmp ++
+       lda #<i_la
        ldy #>i_la
++      jsr iwstr
        ldx ig
        lda sv_swb,x
        and #$80
        bne +
        lda #<i_rb
        ldy #>i_rb
        jmp ++
+       lda #<i_ra
        ldy #>i_ra
++      jsr iwstr
        ldx ig
        lda sv_sw,x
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
; ------------------------------------------------------------------ title card
; titlecard: the game's name in big letters (10 a line, by words), BY
; author, its region, players and speed, which port is whose, LOADING
; (docs/mockups/loader-titlecard.png). tp = the game, hdr read.
titlecard
        lda #SC_TC
        sta scrid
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
        jsr byname               ; By A & B (in capitals here)
        bcs +
        ldx trow
        lda #LGREEN
        jsr gcent
+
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

        !source "screens.asm"
