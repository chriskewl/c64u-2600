; C64U 2600 LOADER - status messages below the picture
; by Chris Kewl
;
; After a setting changes (controls, line mode, picture position) a line of
; text shows for about two seconds under the game picture. The text lives in
; spare rows of the picture tables (the game uses rows 0-191) and is drawn by
; the same picture interrupt: the interrupt draws nlines lines, through the
; text while a message shows and LINES (192) otherwise. F1 and F3 show
; RESET and SELECT when pressed.
; Called from pace (main program, once per 2600 frame), never from an
; interrupt, so drawing the text can't delay a picture line.

; First text row: PAL 200 (8 blank rows under the picture). NTSC 198: its
; frame has only 263 lines and raster mode counts lines in 8 bits, so the
; last drawn line must stay below raster 263 (TOP + 206 = 262).
MSGPAL  = 200
MSGNTSC = 198
MSGTIME = 120                    ; frames shown (about 2 s)
mp      = $7e                    ; zero-page pointer (renderer's spare bytes)

; msgchk: a screenshot asked for (F7); notice setting changes, show their
; message, count it down
msgchk  lda f7dn                 ; F7's press: over once it's been up a while
        beq +
        dec f7dn
+       lda shotreq
        beq +
        lda #0
        sta shotreq
        lda #1                   ; the picture -> the REU (ovl.asm)
        jmp ovcall
+       lda msgfirst             ; first call: remember, show nothing
        bne +
        inc msgfirst
        jsr msgsave
        rts
+       lda ctrl
        cmp lctrl
        beq +
        ldx #<m_joy
        ldy #>m_joy
        lda ctrl
        beq ++
        ldx #<m_kbd
        ldy #>m_kbd
++      jmp msgnew
+       lda mode
        cmp lmode2
        beq +
        ldx #<m_tim
        ldy #>m_tim
        lda mode
        bne ++
        ldx #<m_ras
        ldy #>m_ras
++      jmp msgnew
+       lda offset
        cmp loff
        beq +
        jsr msgpos
        ldx #<m_pos
        ldy #>m_pos
        jmp msgnew
+       lda swchb                ; F1 / F3 (console switches, 0 = pressed)
        and #3
        cmp lsw
        beq +
        sta lsw
        lsr
        bcs ++                   ; reset not pressed: select?
        ldx #<m_rst
        ldy #>m_rst
        jmp msgnew
++      lsr
        bcs +
        ldx #<m_sel
        ldy #>m_sel
        jmp msgnew
+       lda msgt                 ; count down; then back to 192 lines
        beq +
        dec msgt
        bne +
        lda #LINES
        sta nlines
+       rts

msgsave lda ctrl
        sta lctrl
        lda mode
        sta lmode2
        lda offset
        sta loff
        lda swchb
        and #3
        sta lsw
        rts

; msgpos: put the position (offset, decimal) into m_posn
msgpos  lda offset
        ldx #0
-       cmp #100
        bcc +
        sbc #100
        inx
        bne -
+       stx m_posn
        ldx #0
-       cmp #10
        bcc +
        sbc #10
        inx
        bne -
+       stx m_posn+1
        sta m_posn+2
        ldx #2                   ; digits -> screen codes ($30-$39)
-       lda m_posn,x
        ora #$30
        sta m_posn,x
        dex
        bpl -
        rts

; msgnew: draw the text at X/Y (screen codes, 0-terminated), centered
msgnew  lda mp                   ; mp is the interpreter's pointer too
        pha
        lda mp+1
        pha
        jsr msgnew0
        pla
        sta mp+1
        pla
        sta mp
        rts
msgnew0 stx getch+1              ; (self-modifying: the string's address)
        sty getch+2
        jsr msgsave
        lda msgrow               ; text rows: msgrow .. msgrow+7
        clc
        adc #8
        sta mend
        ldx #0                   ; clear the text rows on all 80 columns
--      lda imglo,x
        sta mp
        lda imghi,x
        sta mp+1
        lda #0
        ldy msgrow
-       sta (mp),y
        iny
        cpy mend
        bne -
        inx
        cpx #80
        bne --
        ldy #0                   ; length (at most 20)
-       jsr getch
        beq +
        iny
        cpy #20
        bne -
+       sty mlen
        lda #20                  ; first column: (20 - length) / 2 characters,
        sec                      ; 4 picture columns each
        sbc mlen
        lsr
        asl
        asl
        sta mcol
        lda #0
        sta mchi
mchar   ldy mchi
        cpy mlen
        bne +
        jmp mdone
+
        jsr getch                ; glyph = $d000 + code * 8 (character ROM)
        sta mg
        lda #0
        sta mg+1
        asl mg
        rol mg+1
        asl mg
        rol mg+1
        asl mg
        rol mg+1
        lda mg+1
        clc
        adc #$d0
        sta mgl+2
        lda mg
        sta mgl+1
        php                      ; character ROM in for 8 reads ($31: RAM
        sei                      ; elsewhere, no I/O)
        lda #$31
        sta $01
        ldy #7
mgl     lda $d000,y
        sta mglyph,y
        dey
        bpl mgl
        lda #$35
        sta $01
        plp
        lda #0                   ; 8 rows x 4 picture columns (2 pixels each)
        sta mr
--      ldx mr
        lda mglyph,x
        sta mbits
        lda mcol
        sta mcx
        lda #4
        sta mj
-       lda mbits                ; top two bits: left and right pixel
        rol
        rol
        rol
        and #3
        tax
        lda mpix,x
        pha
        asl mbits
        asl mbits
        ldx mcx                  ; this column's address
        lda imglo,x
        sta mp
        lda imghi,x
        sta mp+1
        lda mr
        clc
        adc msgrow
        tay
        pla
        sta (mp),y
        inc mcx
        dec mj
        bne -
        inc mr
        lda mr
        cmp #8
        bne --
        lda mcol
        clc
        adc #4
        sta mcol
        inc mchi
        jmp mchar
mdone   lda mend
        sta nlines
        lda #MSGTIME
        sta msgt
        rts

mcx     !byte 0
getch   lda $ffff,y              ; character Y of the message (Z set at the end)
        rts

; two pixels (left bit, right bit) -> picture byte (left pixel in the low
; nibble), yellow (7) on black
mpix    !byte $00, $70, $07, $77

; ovcall: A = what the overlay (ovl.asm) does; it comes in over the
; renderer's buffers ($0400-$07ff), which wait in the REU meanwhile
ovcall  pha
        lda #$90
        jsr dscr
        ldx #0
        jsr f7dma
        pla
        jsr OVRUN
        lda #$91
        jmp dscr
; gm_go (start-up done): the game; F5 SHOTS in the loader: its pictures
gm_go   lda fromldr
        cmp #"C"
        bne +
        lda fromldr+5
        beq +
        lda #0
        jmp ovcall
+       jmp game_reset
shotreq !byte 0                  ; F7 pressed (f7key)
f7dn    !byte 0                  ; F7 down lately (a press counts once)

nlines  !byte LINES
msgrow  !byte MSGPAL
mend    !byte 0
lsw     !byte 3
msgt    !byte 0
msgfirst !byte 0
lctrl   !byte 0
lmode2  !byte 0
loff    !byte 0
mlen    !byte 0
mcol    !byte 0
mchi      !byte 0
mr      !byte 0
mj      !byte 0
mbits   !byte 0
mg      !word 0
mglyph  !fill 8, 0

m_joy   !scr "joystick", 0
m_kbd   !scr "keyboard", 0
m_tim   !scr "timer mode", 0
m_ras   !scr "raster mode", 0
m_rst   !scr "reset", 0
m_sel   !scr "select", 0
m_pos   !scr "position "
m_posn  !scr "000", 0

; wait1s: 50 frames (one second on PAL), for the loading screen
wait1s  ldx #50
w1s     bit $d011                ; wait for the bottom of the frame
        bpl w1s
-       bit $d011
        bmi -
        dex
        bne w1s
        rts

; ------------------------------------------------------------------
; sound queue: the game's sound settings at the end of each 2600 frame
; (sqpush, from pace) are played out at the game's own frame rate (sqtick,
; at two points of every C64 frame), so a 60 Hz game's music keeps an even
; tempo on a 50 Hz C64 even when 2600 frames run in bunches.
SQ      = $0640                  ; 8 entries x 6 bytes (screen RAM spare)
sqw     = $0670                  ; next entry to fill
sqr     = $0671                  ; next entry to play
sqn     = $0672                  ; entries waiting
sqon    = $0673                  ; playing (after two frames were queued)
sqacc   = $0674                  ; sound clock (2 bytes)
AUDP    = $0678                  ; settings being played (6 bytes)

sqinit  lda #0
        ldx #$3f
-       sta SQ,x
        dex
        bpl -
        rts

sqpush  php
        sei
        lda sqn
        cmp #8
        bcc +
        lda sqr                  ; full: drop the oldest
        clc
        adc #1
        and #7
        sta sqr
        dec sqn
+       ldx sqw
        ldy sq6,x
        ldx #0
-       lda AUDS,x
        sta SQ,y
        iny
        inx
        cpx #6
        bne -
        lda sqw
        clc
        adc #1
        and #7
        sta sqw
        inc sqn
        plp
        rts
sq6     !byte 0, 6, 12, 18, 24, 30, 36, 42

; sqtick (interrupt; X = 0 frame start, 1 end of the picture)
sqtick  lda sqacc
        clc
        adc sqal,x
        sta sqacc
        lda sqacc+1
        adc sqah,x
        sta sqacc+1
        lda sqacc                ; a 2600 frame's time passed?
        sec
        sbc sqtl
        tay
        lda sqacc+1
        sbc sqth
        bcc sqt_x
        sta sqacc+1
        sty sqacc
        lda sqn
        beq sqt_x
        ldy sqon
        bne +
        cmp #2                   ; start once two frames are waiting
        bcc sqt_x
        inc sqon
+       ldx sqr
        ldy sq6,x
        ldx #0
-       lda SQ,y
        sta AUDP,x
        iny
        inx
        cpx #6
        bne -
        lda sqr
        clc
        adc #1
        and #7
        sta sqr
        dec sqn
        ldx #0
        jsr sn_upd
        ldx #1
        jsr sn_upd
sqt_x   rts
; time in lines x gadd: frame start -> end of the picture (about 196
; lines), end of the picture -> next frame start; a 2600 frame is
; lines-per-C64-frame x GSUB
sqal    !byte <((312 - 196) * 6), <(196 * 6)
sqah    !byte >((312 - 196) * 6), >(196 * 6)
sqtl    !byte <(312 * GSUB)
sqth    !byte >(312 * GSUB)
sqntsc  lda #<((263 - 196) * 5)
        sta sqal
        lda #>((263 - 196) * 5)
        sta sqah
        lda #<(196 * 5)
        sta sqal+1
        lda #>(196 * 5)
        sta sqah+1
        lda #<(263 * GSUB)
        sta sqtl
        lda #>(263 * GSUB)
        sta sqth
        rts
