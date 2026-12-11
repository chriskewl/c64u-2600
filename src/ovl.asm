; C64U 2600 LOADER - overlay: the picture viewer and screenshots
; by Chris Kewl
;
; Runs at $0400 (the renderer's buffers, saved in the REU meanwhile by
; ovcall), brought in from the REU, where start-up put it. A = what:
;   0 viewer (the loader's F5 SHOTS): the pictures the loader put in the REU,
;     one at a time; next: CRSR right or down, +, F3, joystick right or fire;
;     back a picture: CRSR left or up, -, F1, joystick left; <-, F8 or
;     RUN/STOP back to the loader (the input interrupt).
;   1 screenshot (F7 in a game): the picture on screen -> the REU; the
;     loader writes it to screenshots/ as an .fpi when the game is left.
; A picture slot in the REU: 80 columns, 256 bytes apart (as IMG), 192 rows
; each (left pixel in the low nibble). Viewer slots: PICBANK + n / 2,
; screenshots: SHOTBANK + n / 2 (two slots a 64K bank).
PICBANK  = $10                   ; viewer pictures: REU $100000-$1fffff
SHOTBANK = $20                   ; screenshots: REU $200000-$27ffff (16)
MAXSHOT  = 16

        cmp #0
        beq viewer
        jmp shot

; ---- viewer
viewer  lda #0
        sta vcur
vshow   lda vcur                 ; the picture in
        ldy #PICBANK
        jsr slotad
        lda #$91
        jsr ovcopy
        ldy #0                   ; "GAME PICTURE n OF m" or "SCREENSHOT n OF m"
        lda vcur
        cmp fromldr+7
        bcs +
        jsr vword                ; (the game's own pictures come first)
        !scr "game picture ", 0
        lda vcur
        jmp ++
+       jsr vword
        !scr "screenshot ", 0
        lda vcur
        sec
        sbc fromldr+7
++      clc
        adc #1
        jsr vnum
        jsr vword
        !scr " of ", 0
        lda vcur                 ; of how many of this kind
        cmp fromldr+7
        bcs +
        lda fromldr+7
        jmp ++
+       lda fromldr+5
        sec
        sbc fromldr+7
++      jsr vnum
        lda #0
        sta vtext,y
        ldx #<vtext
        ldy #>vtext
        jsr msgnew
-       jsr vinp                 ; every key up first
        bne -
-       jsr vinp
        beq -
        bmi vprev
        inc vcur                 ; next (after the last: the first)
        lda vcur
        cmp fromldr+5
        bcc +
        lda #0
        sta vcur
+       jmp vshow
vprev   dec vcur                 ; back (before the first: the last)
        bpl +
        ldx fromldr+5
        dex
        stx vcur
+       jmp vshow

; vinp: A = 1 next, $ff back, 0 nothing (Z, N set to match)
vinp    jsr vkeys                ; the cursor keys, + and -
        bne vi_r
        lda joy                  ; (the input interrupt reads it: 0 = pressed)
        and #$18                 ; right, fire
        cmp #$18
        bne vi_n
        lda swchb                ; F3 (select)
        and #2
        beq vi_n
        lda joy
        and #4                   ; left
        beq vi_b
        lda swchb                ; F1 (reset)
        and #1
        beq vi_b
        lda #0
        rts
vi_n    lda #1
        rts
vi_b    lda #$ff
vi_r    rts

; vkeys: the keyboard (interrupts off for the moment it takes: the input
; interrupt scans it too): A = 1 for CRSR right / down or +, $ff for
; CRSR left / up (SHIFT) or -, else 0. Only just after the input
; interrupt (the picture's end): the CIA is slow on the turbo, and a slow
; access when a line's interrupt comes shifts the line (test 29), so while
; lines are drawn only RAM is read: inpt4, which the input sets each frame
vkeys   lda #$55
        sta inpt4
-       lda inpt4
        cmp #$55
        beq -
        sei
        lda #$fe                 ; row 0: CRSR right (bit 2), down (bit 7)
        sta $dc00
        lda $dc01
        sta vk0
        lda #$df                 ; row 5: + (bit 0), - (bit 3)
        sta $dc00
        lda $dc01
        sta vk5
        lda #$fd                 ; row 1: left SHIFT (bit 7)
        sta $dc00
        lda $dc01
        sta vks
        lda #$bf                 ; row 6: right SHIFT (bit 4)
        sta $dc00
        lda $dc01
        asl                      ; (bit 4 -> bit 7)
        asl
        asl
        and vks
        ora #$7f
        sta vks                  ; bit 7 clear: a SHIFT is down
        lda #$ff
        sta $dc00
        cli
        lda vk5
        and #1
        beq vi_n
        lda vk5
        and #8
        beq vi_b
        lda vk0
        and #$84
        cmp #$84
        beq vk_no                ; no cursor key
        lda vks
        bpl vi_b                 ; with SHIFT: left / up
        bmi vi_n
vk_no   lda #0
        rts
vk0     !byte 0
vk5     !byte 0
vks     !byte 0

; vword: the 0-terminated text after the JSR -> vtext at Y (Y moves on)
vword   pla                      ; (the address the JSR left: self-modified,
        sta vwl+1                ; so no zero page is touched)
        pla
        sta vwl+2
        sty vy
-       inc vwl+1
        bne vwl
        inc vwl+2
vwl     lda $ffff
        beq +
        ldy vy
        sta vtext,y
        inc vy
        jmp -
+       lda vwl+2                ; return after the 0
        pha
        lda vwl+1
        pha
        ldy vy
        rts

; vnum: A (1-99) -> digits at vtext,Y
vnum    ldx #0
-       cmp #10
        bcc +
        sbc #10
        inx
        bne -
+       pha
        txa
        beq +
        ora #$30
        sta vtext,y
        iny
+       pla
        ora #$30
        sta vtext,y
        iny
        rts

; ---- screenshot
shot    lda fromldr+6            ; how many this game so far
        cmp #MAXSHOT
        bcs shfull
        ldy #SHOTBANK
        jsr slotad
        lda #$90                 ; the picture -> its slot
        jsr ovcopy
        inc fromldr+6
        ldx #6                   ; the count -> REU LDRFLAG + 6 (the loader
-       lda shreg,x              ; reads it when the game is left)
        sta $df02,x
        dex
        bpl -
        lda #0
        sta $df0a
        lda #$90
        sta $df01
        ldy #0
        jsr vword
        !scr "screenshot ", 0
        lda fromldr+6
        jsr vnum
        lda #0
        sta vtext,y
        ldx #<vtext
        ldy #>vtext
        jmp msgnew
shfull  ldx #<t_full
        ldy #>t_full
        jmp msgnew
shreg   !byte <(fromldr + 6), >(fromldr + 6), <(LDRFLAG + 6), >(LDRFLAG + 6), ^(LDRFLAG + 6), 1, 0
t_full  !scr "screenshots full", 0

; slotad: A = slot, Y = first REU bank -> X = its bank, ovhi = its page
slotad  sty ovbase
        lsr
        tax
        lda #0
        ror                      ; (an odd slot: the bank's second half)
        sta ovhi
        txa
        clc
        adc ovbase
        tax
        rts

; ovcopy: the picture (IMG rows 0-191) and the slot at X / ovhi; A = $90
; to the REU, $91 from it (a column a transfer)
ovcopy  sta ovcmd
        stx ovbank
        ldy #0
-       lda #0
        sta $df02
        sta $df04
        sta $df08
        sta $df0a
        tya
        clc
        adc #>IMG
        sta $df03
        tya
        clc
        adc ovhi
        sta $df05
        lda ovbank
        sta $df06
        lda #192
        sta $df07
        lda ovcmd
        sta $df01
        iny
        cpy #80
        bne -
        rts

vcur    !byte 0
vy      !byte 0
ovbase  !byte 0
ovhi    !byte 0
ovbank  !byte 0
ovcmd   !byte 0
vtext   !fill 21, 0
