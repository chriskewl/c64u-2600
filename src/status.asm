; C64U 2600 LOADER - status messages below the picture
; by Chris Kewl
;
; After a setting changes (controls, line mode, picture position) a line of
; text shows for about two seconds under the game picture. The text lives in
; spare rows of the picture tables (rows 194-201; the game uses 0-191) and is
; drawn by the same picture interrupt: the interrupt draws nlines lines,
; 202 while a message shows and LINES (192) otherwise.
; Called from pace (main program, once per 2600 frame), never from an
; interrupt, so drawing the text can't delay a picture line.

MSGROW  = 194                    ; first text row (two blank rows above)
MSGLINES = 202
MSGTIME = 120                    ; frames shown (about 2 s)
mp      = $7e                    ; zero-page pointer (renderer's spare bytes)

; msgchk: notice setting changes, show their message, count it down
msgchk  lda msgfirst             ; first call: remember, show nothing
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
msgnew  stx getch+1              ; (self-modifying: the string's address)
        sty getch+2
        jsr msgsave
        lda #0                   ; clear the text rows on all 80 columns
        sta mp
        lda #>IMG
        sta mp+1
--      lda #0
        ldy #MSGROW
-       sta (mp),y
        iny
        cpy #MSGROW+8
        bne -
        inc mp+1
        lda mp+1
        cmp #(>IMG)+80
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
        clc
        adc #>IMG
        sta mp+1
        lda #0
        sta mp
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
        lda mr
        clc
        adc #MSGROW
        tay
        pla
        sta (mp),y
        inc mp+1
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
mdone   lda #MSGLINES
        sta nlines
        lda #MSGTIME
        sta msgt
        rts

getch   lda $ffff,y              ; character Y of the message (Z set at the end)
        rts

; two pixels (left bit, right bit) -> picture byte (left pixel in the low
; nibble), white (1) on black
mpix    !byte $00, $10, $01, $11

nlines  !byte LINES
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
m_pos   !scr "position "
m_posn  !scr "000", 0
