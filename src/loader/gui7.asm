; C64U 2600 - the joystick's Menu and Test Joystick (the GUI standard), part of
; LOOK.OBJ. by Chris Kewl. Both run by lkcall (look.asm)

; ------------------------------------------------------------------ the Menu
; jmenu: the keys on rows 23 and 24 as a list; A = the key picked, 0: none
JSCR    = $e800                  ; the screen waits here (RAM under the KERNAL)
JMW     = 16                     ; a word: 15 letters
jmenu   lda #0
        sta jn
        sta jfirst
        sta jcaps
        lda xv + X_BTN           ; one button: Back comes first (not on the list
        bne +                    ; of all games: nowhere to go back to)
        lda scrid
        beq +
        ldx #JMW - 1
-       lda t_jback,x
        sta jmword,x
        dex
        bpl -
        lda #K_BACK
        jsr jmadd
        inc jfirst
+       ldx #23
        jsr jmscan
        ldx #24
        jsr jmscan
        lda jcaps                ; no keys here (a box is open): no Menu
        bne +
        rts
+       lda scrid                ; * has no place on the key bar
        cmp #SC_GP
        beq +
        bcs ++
        lda nview
        beq ++
+       ldx #JMW - 1
-       lda t_jfav,x
        sta jmword,x
        dex
        bpl -
        lda #K_STAR
        jsr jmadd
++      jsr jmsave
        ldx #0                   ; where the highlight starts: the first real job
        lda jfirst
        cmp jn
        bcs +
        tax
+       stx jsel
        lda jn                   ; the box
        clc
        adc #8
        sta dmenu+1
        eor #$ff
        sec
        adc #25
        lsr
        sta dmenu
        clc
        adc dmenu+1
        sec
        sbc #3
        sta dmenu+5
        lda #<dmenu
        ldy #>dmenu
        jsr dbox
        lda #<t_jpick
        ldy #>t_jpick
        jsr setsp_
        lda dtop
        clc
        adc #2
        tax
        ldy #5
        lda #WHITE
        jsr print
        ldx #22                  ; the hint
        jsr clrrow
        lda #<t_jhint
        ldy #>t_jhint
        jsr setsp_
        ldx #22
        jsr ghint
jmdraw  lda #0
        sta ji
jmd1    lda ji
        clc
        adc dtop
        adc #4
        sta jrow
        tax
        lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        lda #32
        ldx #LGREY
        ldy ji
        cpy jsel
        bne +
        lda #$a0
        ldx #CYAN
+       stx jcol
        and #$80
        sta prev
        ora #$20
        sta jt
        ldy #4                   ; the bar
-       lda jt
        ldx jcol
        jsr sbput
        iny
        cpy #35
        bne -
        lda ji
        jsr jmptr
        ldx jrow
        ldy #5
        lda jcol
        jsr print
        lda #0
        sta prev
        inc ji
        lda ji
        cmp jn
        bne jmd1
        ldx #$ff                 ; Cancel
        lda jsel
        cmp jn
        bne +
        ldx #0
+       stx dsel
        jsr dbtns
jmkey   jsr getkey
        cmp #K_DOWN
        bne +
        lda jn
        cmp jsel                 ; (carry: it isn't past Cancel)
        beq ++
        inc jsel
        jmp jmdraw
++      lda #0
        sta jsel
        jmp jmdraw
+       cmp #K_UP
        bne +
        dec jsel
        bpl +++
        lda jn
        sta jsel
+++     jmp jmdraw
+       ldx #0
        cmp #K_BACK
        beq jmend
        cmp #K_RET
        bne jmkey
        ldy jsel
        cpy jn
        beq jmend
        ldx jmk,y
jmend   stx jsel
        jsr jmrest
        lda jsel
        rts

; jmscan: the keys on row X: a reversed cap in cyan (gray ones do nothing now),
; then its word
jmscan  lda rowlo,x
        sta dp
        sta zm
        lda rowhi,x
        sta dp+1
        clc
        adc #$d4
        sta zm+1
        ldy #1
js1     lda (zm),y
        and #$0f
        cmp #CYAN
        bne jsnext
        lda (dp),y
        ldx #3
-       cmp jcapc,x              ; F, +, -, the arrow
        beq +
        dex
        bpl -
jsnext  iny
        cpy #38
        bcc js1
        rts
+       lda jcapk,x
        bne +
        iny                      ; F and its number
        lda (dp),y
        sec
        sbc #$b1
        cmp #8
        bcs jsnext
        adc #K_F1
+       sta jkey
        inc jcaps
-       iny                      ; past the cap, a space or Config's *
        cpy #39
        bcs jsend
        lda (dp),y
        bmi -
        cmp #$20
        beq -
        cmp #$2a
        beq -
        ldx #JMW - 1
        lda #0
-       sta jmword,x
        dex
        bpl -
        inx
js2     lda (dp),y               ; its word, up to two spaces or the next cap
        bmi js3
        cmp #$20
        bne +
        iny
        lda (dp),y
        dey
        cmp #$20
        beq js3
        cmp #$80
        bcs js3
        lda #$20
+       cpx #JMW - 1
        bcs +
        sta jmword,x
        inx
+       iny
        cpy #40
        bcc js2
js3     sty jy
        lda jfirst               ; Back's there already?
        beq +
        ldx #4
-       lda jmword,x
        cmp t_jback,x
        bne +
        dex
        bpl -
        bmi ++
+       lda jkey
        jsr jmadd
++      ldy jy
        cpy #38
        bcs jsend
        jmp js1
jsend   rts
; jmadd: one more: key A, the word jmword
jmadd   ldx jn
        cpx #JMAX
        bcs +
        sta jmk,x
        txa
        jsr jmptr
        ldy #JMW - 1
-       lda jmword,y
        sta (sp),y
        dey
        bpl -
        inc jn
+       rts
jmptr   asl                      ; sp = word A
        asl
        asl
        asl
        adc #<jmws
        sta sp
        lda #>jmws
        adc #0
        sta sp+1
        rts

; jmsave, jmrest: the screen and how it was shown
jmsave  ldx #0
-       lda $0400,x
        sta JSCR,x
        lda $0500,x
        sta JSCR + $100,x
        lda $0600,x
        sta JSCR + $200,x
        lda $06e8,x
        sta JSCR + $2e8,x
        lda $d800,x
        sta JSCR + $400,x
        lda $d900,x
        sta JSCR + $500,x
        lda $da00,x
        sta JSCR + $600,x
        lda $dae8,x
        sta JSCR + $6e8,x
        inx
        bne -
        lda $d018
        sta jv
        lda romf
        sta jv+1
        lda spfont
        sta jv+2
        lda $d015
        sta jv+3
        stx romf                 ; (our own letters)
        stx spfont
        lda #$18
        sta $d018
        rts
jmrest  ldx #0
-       lda JSCR,x
        sta $0400,x
        lda JSCR + $100,x
        sta $0500,x
        lda JSCR + $200,x
        sta $0600,x
        lda JSCR + $2e8,x
        sta $06e8,x
        lda JSCR + $400,x
        sta $d800,x
        lda JSCR + $500,x
        sta $d900,x
        lda JSCR + $600,x
        sta $da00,x
        lda JSCR + $6e8,x
        sta $dae8,x
        inx
        bne -
        lda jv
        sta $d018
        lda jv+1
        sta romf
        lda jv+2
        sta spfont
        lda jv+3
        sta $d015
        rts
JMAX    = 11
jn      !byte 0
jfirst  !byte 0
jcaps   !byte 0
jsel    !byte 0
ji      !byte 0
jrow    !byte 0
jcol    !byte 0
jkey    !byte 0
jy      !byte 0
jt      !byte 0
jv      !fill 4, 0
jmk     !fill JMAX, 0
jmword  !fill JMW, 0
jmws    !fill JMAX * JMW, 0

; ------------------------------------------------------------------ Test Joystick
; jtest: gray: not tested yet, yellow: down now, green: it works
jtest   lda #0
        sta jtd
        ldx xv + X_BTN           ; what there is to test, which one is Back
        lda jalls,x
        sta jall
        lda jbacks,x
        sta jback
jtagain lda #<d_jtest
        ldy #>d_jtest
        jsr dbox
        lda #0
        sta jup
        sta jready
        sta jleft
        sta jfire
        lda #$ff
        sta jline_
        jsr jtwords
jtloop  jsr s5wait
-       lda $d011                ; (once a frame)
        bmi -
        jsr joyscan
        lda #0                   ; (getkey: none of these are its)
        sta jbev
        lda jraw
        sta jheld
        ldx xv + X_HOLD
        lda holdt,x
        sta jneed
        lda jheld                ; Back closes it once everything's green: let
        and jback                ; go and pressed again
        bne +
        lda #1
        sta jup
        bne ++
+       lda jup
        beq ++
        lda #0
        sta jup
        jsr jtall
        bne ++
        rts
++      lda jtd
        ora jheld
        sta jtd
        lda jheld                ; Left: how long now?
        and #$04
        bne +
        lda jready
        beq ++
        jmp jtclose              ; (let go after the Hold Time)
++      lda #0
        sta jleft
        beq jtline
+       lda jleft
        bne +
        inc jleft
        lda jtick
        sta jt0
+       lda jready
        bne jtline
        lda jtick
        sec
        sbc jt0
        cmp jneed
        bcc +
        lda #1
        sta jready
        lda jtick
        sta jt0
        ldx #SN_DING
        jsr sound
        jmp jtline
+       ldx #2
        cmp #30                  ; a third of it, half a second or more
        bcc +
        ldy xv + X_HOLD
        cmp jthird,y
        bcs jtl1
+
jtline  ldx #3                   ; which words: 3 let go, 2 keep holding,
        lda jready
        bne jtl1
        ldx #0                   ; 1 the Back button too, 0 Exit
        lda jback
        beq jtl1
        jsr jtall
        bne jtl1
        ldx #1
jtl1    cpx jline_
        beq +
        stx jline_
        jsr jtexit
+       jsr jtshow
        jsr scankb               ; the keyboard: <- or RUN/STOP
        cmp #K_BACK
        beq jtclose
        cmp #K_SAVER
        bne +
        jsr saver
+       jmp jtloop

jtclose lda #0                   ; (a button still down: not a new press)
        sta jbup
        jsr jtall
        bne +
        rts
+       lda #<d_jnot             ; what's left
        ldy #>d_jnot
        jsr dbox
        lda #<t_jnot
        ldy #>t_jnot
        ldx #7
        jsr jtw
        lda #8
        sta jrow
        lda jall
        eor #$ff
        ora jtd
        eor #$ff
        sta jleft_
        jsr jtnew
        ldx #0
jtn1    stx ji
        lsr jleft_
        bcc jtn3
        txa                      ; (30 letters a line at most)
        tay
        lda gn
        clc
        adc jnlen,y
        cmp #29
        bcc +
        jsr jtnline
+       lda gn
        beq +
        lda #<t_jsp
        ldy #>t_jsp
        jsr gstr
+       ldx ji
        lda jnl,x
        ldy jnh,x
        jsr gstr
        lda #<t_jcomma
        ldy #>t_jcomma
        ldx jleft_
        bne +
        lda #<t_jdot
        ldy #>t_jdot
+       jsr gstr
jtn3    ldx ji
        inx
        cpx #7
        bne jtn1
        jsr jtnline
        jsr dask
        cmp #0
        beq +
        jmp jtagain
+       rts
jtnline lda #<gb1
        ldy #>gb1
        ldx jrow
        jsr jtwl
        inc jrow
jtnew   lda #<gb1
        ldy #>gb1
        jsr gst
        lda #0
        sta gb1
        rts
jtall   lda jtd                  ; Z: all of them are green
        and jall
        cmp jall
        rts
jtw     pha                      ; the text at A/Y on row X, column 5, white
        lda #WHITE
        bne +
jtwl    pha                      ; light gray
        lda #LGREY
+       sta jcol
        pla
        jsr setsp_
        ldy #5
        lda jcol
        jmp print

; jtwords: the words that stay
jtwords lda #<t_jpress
        ldy #>t_jpress
        ldx #9
        jsr jtat18
        lda xv + X_BTN
        bne +
        rts
+       cmp #2
        beq +
        lda #<t_jgo              ; 2 buttons
        ldy #>t_jgo
        ldx #9
        bne jtat25
+       lda #<t_jopen
        ldy #>t_jopen
        ldx #9
        jsr jtat25
        lda #<t_jgo
        ldy #>t_jgo
        ldx #12
jtat25  jsr setsp_
        ldy #25
        bne +
jtat18  jsr setsp_
        ldy #18
+       lda #LGREY
        jmp print

; jtshow: the stick, the buttons, the two lines on holding Fire
jtshow  ldx #6
jts1    stx ji
        lda jbit,x
        and jall
        beq jts4
        ldy #DGREY
        and jtd
        beq +
        ldy #LGREEN
+       lda jbit,x
        and jheld
        beq jts2
        ldy #YELLOW
        cpx #2                   ; (Left, long enough: it blinks)
        bne jts2
        lda jready
        beq jts2
        lda jtick
        sec
        sbc jt0
        cmp #40
        bcc +
        lda jtick
        sta jt0
        lda #0
+       cmp #20
        bcc jts2
        ldy #DGREY
jts2    sty jcol
        lda jtl,x
        ldy jth,x
        jsr setsp_
        ldx ji
        lda #0
        cpx #4
        bcc +
        lda #$80                 ; (the buttons: reversed)
+       sta prev
        lda jrows,x
        pha
        ldy jcols,x
        pla
        tax
        lda jcol
        jsr print
        lda #0
        sta prev
jts4    ldx ji
        dex
        bpl jts1
        lda xv + X_BTN           ; 3 buttons: Fire isn't held for anything
        cmp #2
        bne +
        rts
+       lda jheld
        and #$10
        bne +
        sta jfire
        beq ++
+       lda jfire
        bne +
        inc jfire
        lda jtick
        sta jt1
+       cmp #2
        beq +++
        lda jtick
        sec
        sbc jt1
        cmp jneed
        bcc ++
        lda #2
        sta jfire
+++     lda #LGREEN
        bne +
++      lda #DGREY
+       sta jcol
        lda #<gb2                ; Hold for 2 Sec / to open a Menu
        ldy #>gb2
        jsr gst
        lda #<t_jhold
        ldy #>t_jhold
        jsr gstr
        jsr jtsecs
        lda #<gb2
        ldy #>gb2
        jsr setsp_
        ldx #11
        ldy #17
        lda jcol
        jsr print
        lda #<t_jtomenu
        ldy #>t_jtomenu
        jsr setsp_
        ldx #12
        ldy #17
        lda jcol
        jmp print
jtsecs  lda xv + X_HOLD          ; + the Hold Time
        asl
        asl
        asl
        adc #<t_jsecs
        ldy #>t_jsecs
        bcc +
        iny
+       jmp gstr

; jtexit: how to leave (jline_), on rows 14 and 15
jtexit  ldx #14
        jsr jtclr
        ldx #15
        jsr jtclr
        ldx jline_
        cpx #2
        bcc +
        lda #<t_jkeep
        ldy #>t_jkeep
        cpx #2
        beq ++
        lda #<t_jletgo
        ldy #>t_jletgo
++      ldx #15
        jmp jtw
+       lda #<gb2
        ldy #>gb2
        jsr gst
        lda jline_
        bne +
        lda #<t_jexit
        ldy #>t_jexit
        jsr gstr
        jmp ++
+       lda #<t_jexb
        ldy #>t_jexb
        ldx jback
        cpx #$40
        bne +
        lda #<t_jexc
        ldy #>t_jexc
+       ldx #14
        jsr jtwl
++      lda #<t_jorhold
        ldy #>t_jorhold
        jsr gstr
        jsr jtsecs
        lda #<t_jdot
        ldy #>t_jdot
        jsr gstr
        lda #<gb2
        ldy #>gb2
        ldx #15
        jmp jtwl
jtclr   lda #<t_j30
        ldy #>t_j30
        jmp jtwl

jtd     !byte 0                  ; tested, held now: bits as jraw
jheld   !byte 0
jall    !byte 0
jback   !byte 0
jup     !byte 0
jready  !byte 0
jleft   !byte 0
jleft_  !byte 0
jfire   !byte 0
jline_  !byte 0
jneed   !byte 0
jt0     !byte 0
jt1     !byte 0
jthird  !byte 30, 30, 40, 50, 60
jalls   !byte $1f, $3f, $7f
jbacks  !byte 0, $20, $40
jbit    !byte 1, 2, 4, 8, 16, 32, 64
jrows   !byte 8, 12, 10, 10, 8, 8, 11
jcols   !byte 10, 10, 8, 12, 17, 25, 25
jtl     !byte <t_jup, <t_jdn, <t_jlf, <t_jrt, <t_jfr, <t_jb2, <t_jb3
jth     !byte >t_jup, >t_jdn, >t_jlf, >t_jrt, >t_jfr, >t_jb2, >t_jb3
jnl     !byte <t_jn1, <t_jn2, <t_jn3, <t_jn4, <t_jn5, <t_jn6, <t_jn7
jnh     !byte >t_jn1, >t_jn2, >t_jn3, >t_jn4, >t_jn5, >t_jn6, >t_jn7
jnlen   !byte 2, 4, 4, 5, 4, 8, 8
jcapk   !byte 0, K_PLUS, K_MINUS, K_BACK
        !convtab "ck.ct" {
jcapc   !byte $c6, $ab, $ad, $9f ; F + - and the arrow, reversed
t_jup   !text "^", 0
t_jdn   !text "|", 0
t_jlf   !text "{", 0
t_jrt   !text "}", 0
t_jfr   !text " Fire ", 0
t_jb2   !text " Button 2 ", 0
t_jb3   !text " Button 3 ", 0
t_jn1   !text "Up", 0
t_jn2   !text "Down", 0
t_jn3   !text "Left", 0
t_jn4   !text "Right", 0
t_jn5   !text "Fire", 0
t_jn6   !text "Button 2", 0
t_jn7   !text "Button 3", 0
t_jpress !text "Press", 0
t_jopen !text "Open Menu", 0
t_jgo   !text "Go Back", 0
t_jhold !text "Hold for ", 0
t_jtomenu !text "to open a Menu", 0
t_jsecs !text "1 Sec", 0, 0, 0, "1.5 Sec", 0, "2 Sec", 0, 0, 0, "2.5 Sec", 0, "3 Sec", 0, 0, 0
t_jexit !text "Exit: { ", 0
t_jexb  !text "Exit: Button 2 or {,", 0
t_jexc  !text "Exit: Button 3 or {,", 0
t_jorhold !text "or hold Left ", 0
t_jkeep !text "Keep holding to go back.", 0
t_jletgo !text "Let go of Left to go back.", 0
t_jnot  !text "Not everything was tested:", 0
t_jcomma !text ",", 0
t_jdot  !text ".", 0
t_jsp   !text " ", 0
t_j30   !text "                              ", 0
t_jpick !text "Pick a job.", 0
t_jhint !text "RETURN or fire picks it.", 0
t_jback !text "Back"
        !fill JMW - 4, 0
t_jfav  !text "Favorite"
        !fill JMW - 8, 0
dmenu   !byte 0, 0, WHITE, 1, $ff, 0
        !text "Menu", 0
        !byte 14
        !text "    Cancel   ", 0
d_jtest !byte 5, 13, WHITE, 0, 0, 0
        !text "Test Joystick", 0
d_jnot  !byte 5, 13, WHITE, 2, 1, 15
        !text "Not Tested", 0
        !byte 6
        !text "    Close    ", 0
        !byte 21
        !text " Keep Testing", 0
        }
