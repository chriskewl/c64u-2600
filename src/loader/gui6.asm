; C64U 2600 - the crash screen (the GUI standard), part of LOOK.OBJ. by Chris Kewl
; brk_ (look.asm) kept the registers and brought this in from the REU. The QR
; code is worked out here: version 3 (29 x 29), level L, mask 0: the link in
; bytes, then the report in its compact mode (tools/qrbase.py does the same).
; Nothing else in memory can be trusted now, apart from what's always there:
; print, getkey and the tables
QM      = BUFB                   ; the squares, 1 dark: 32 a row
CRCOL   = 20                     ; the words' column
crash   lda #0
        sta $d015
        sta $d020
        sta $d021
        sta spfont
        sta romf
        sta prev
        ldx #0
-       lda #32
        sta $0400,x
        sta $0500,x
        sta $0600,x
        sta $06e8,x
        inx
        bne -
        lda #$17                 ; the C64's font, upper and lower case
        sta $d018
        lda #$1b
        sta $d011
        jsr crtext               ; the report
        jsr qrbits
        jsr qrecc
        jsr qrfill
        jsr crframe
        jsr qrdraw
        jsr crwords
        ldx #SN_WARN
        jsr sound
        lda #0
        sta crsel
crbtn   lda #<t_crrs             ; Restart, Quit
        ldy #>t_crrs
        ldx #0
        jsr crbut
        lda #<t_crqt
        ldy #>t_crqt
        ldx #1
        jsr crbut
-       jsr getkey
        ldx #0
        cmp #K_LEFT
        beq +
        inx
        cmp #K_RIGHT
        beq +
        cmp #K_RET
        bne -
        lda crsel
        bne crquit
        jmp restart
+       stx crsel
        jmp crbtn
crquit  jsr irqoff
        jmp quitnow              ; (gui.asm: BASIC comes in over this code)
crbut   sta sp
        sty sp+1
        lda #$80
        sta prev
        ldy crbx,x
        lda #LGREY
        cpx crsel
        bne +
        lda #CYAN
+       ldx #22
        jsr print
        lda #0
        sta prev
        rts
crbx    !byte 6, 21
crsel   !byte 0

; ------------------------------------------------------------------ the report
; crtext: 0.2-1F-GL-A41F-003F00-F1-B0 to crrep
crtext  ldx scrid
        lda crc1,x
        sta crrep + 7
        lda crc2,x
        sta crrep + 8
        lda #<BUILDNO
        ldx #4
        jsr crhex
        lda crpc+1
        ldx #10
        jsr crhex
        lda crpc
        jsr crhex
        lda cra
        ldx #15
        jsr crhex
        lda crx
        jsr crhex
        lda cry
        jsr crhex
        lda crsp
        ldx #22
        jsr crhex
        lda crp
        ldx #25
crhex   pha
        lsr
        lsr
        lsr
        lsr
        jsr +
        pla
        and #15
+       cmp #10
        bcc +
        adc #6
+       adc #$30
        sta crrep,x
        inx
        rts
crurl   !text "https://s.chriskewl.com/29f4?e="
CRURLN  = * - crurl
crrep   !text "0.2-00-GL-0000-000000-00-00"
CRREPN  = * - crrep

; ------------------------------------------------------------------ the QR code
QD      = 55                     ; data bytes
QE      = 15                     ; and for errors
; qrbits: the 55 data bytes
qrbits  ldx #QD - 1
        lda #0
-       sta qw,x
        dex
        bpl -
        sta qbn
        sta qbnh
        lda #%0100               ; bytes
        ldx #4
        jsr qput
        lda #CRURLN
        ldx #8
        jsr qput
        lda #0
        sta qi
-       ldy qi
        lda crurl,y
        ldx #8
        jsr qput
        inc qi
        lda qi
        cmp #CRURLN
        bne -
        lda #%0010               ; capitals and digits: 9 bits of length
        ldx #4
        jsr qput
        lda #CRREPN
        ldx #9
        jsr qput
        lda #0
        sta qi
-       ldy qi                   ; pairs: 45 * the first + the second, 11 bits
        jsr qval
        sta qt
        inc qi
        ldy qi
        cpy #CRREPN
        beq +
        lda #0
        sta qh
        lda qt                   ; x 45 = 32 + 8 + 4 + 1
        sta qlo
        ldx #45
        lda #0
--      clc
        adc qlo
        bcc ++
        inc qh
++      dex
        bne --
        sta qt
        jsr qval
        clc
        adc qt
        sta qt
        bcc ++
        inc qh
++      lda qh
        ldx #3
        jsr qput
        lda qt
        ldx #8
        jsr qput
        inc qi
        ldy qi
        cpy #CRREPN
        bne -
        beq ++
+       lda qt                   ; (the last one on its own: 6)
        ldx #6
        jsr qput
++      lda qbn                   ; 4 zeros, to a whole byte, then $ec $11
        clc
        adc #4 + 7
        sta qt
        lda qbnh
        adc #0
        lsr
        ror qt
        lsr qt
        lsr qt
        ldx qt
        lda #$ec
-       cpx #QD
        bcs +
        sta qw,x
        eor #$fd
        inx
        bne -
+       rts
; qval: character Y of the report: 0-9, A-Z = 10-35, - = 41, . = 42
qval    lda crrep,y
        cmp #$41
        bcs +
        cmp #$30
        bcs ++
        sec
        sbc #$2d - 41
        rts
++      sbc #$30
        rts
+       sbc #$41 - 10
        rts
; qput: the lowest X bits of A (8 at most; 9: a 0 first), highest first
qput    cpx #9
        bne +
        pha
        lda #0
        ldx #1
        jsr qput
        pla
        ldx #8
+       stx qc
        sta qb
        lda #8
        sec
        sbc qc
        tax
        beq +
-       asl qb
        dex
        bne -
+
-       asl qb
        bcc +
        lda qbn
        and #7
        tay
        lda qbnh
        sta qs
        lda qbn
        lsr qs
        ror
        lsr qs
        ror
        lsr
        tax
        lda qw,x
        ora qbit,y
        sta qw,x
+       inc qbn
        bne +
        inc qbnh
+       dec qc
        bne -
        rts
qbit    !byte $80, $40, $20, $10, 8, 4, 2, 1

; qrecc: the 15 bytes after them (Reed-Solomon, x^8 + x^4 + x^3 + x^2 + 1)
qrecc   ldx #QE - 1
        lda #0
-       sta qw + QD,x
        dex
        bpl -
        sta qi
qrecc2  ldy qi
        lda qw,y
        eor qw + QD
        sta qt
        ldx #0
-       lda qw + QD + 1,x
        sta qw + QD,x
        inx
        cpx #QE - 1
        bne -
        lda #0
        sta qw + QD + QE - 1
        ldx #QE - 1
--      lda qrgen,x              ; x its number
        sta qb
        lda qt
        sta qc
        lda #0
-       lsr qb
        bcc +
        eor qc
+       asl qc
        bcc +
        pha
        lda qc
        eor #$1d
        sta qc
        pla
+       ldy qb
        bne -
        eor qw + QD,x
        sta qw + QD,x
        dex
        bpl --
        inc qi
        lda qi
        cmp #QD
        beq +
        jmp qrecc2
+       rts

; qrfill: the squares: the fixed ones, then the bits in pairs of columns from
; the right, up and down, every other square turned over (mask 0)
qrfill  lda #0
        sta qbn                   ; (which bit)
        sta qbnh
        lda #6                   ; the dotted column first: no bits in it
        sta qcx
        lda #28
        sta qr
-       jsr qone
        dec qr
        bpl -
        lda #28
        sta qcx
qcol    lda #28                  ; up: from the bottom; down: from the top
        sta qr
qrow    jsr qone
        dec qcx
        jsr qone
        inc qcx
        lda qup
        beq +
        dec qr
        bpl qrow
        bmi ++
+       inc qr
        lda qr
        cmp #29
        bne qrow
++      lda qup
        eor #1
        sta qup
        dec qcx
        dec qcx
        bmi +
        beq +
        lda qcx
        cmp #6                   ; (the dotted column)
        bne ++
        dec qcx
++      lda qup
        bne qcol
        sta qr                   ; (0)
        beq qrow
+       rts
qup     !byte 1
; qone: the square at row qr, column qcx
qone    lda qr
        asl
        asl
        sta qt
        lda qcx
        lsr
        lsr
        lsr
        ora qt
        tax
        lda qcx
        and #7
        tay
        lda qrfix,x
        and qbit,y
        beq +
        lda qrval,x
        and qbit,y
        beq qset
        lda #1
        bne qset
+       lda qbn                   ; the next bit (after the last: 0)
        and #7
        tay
        lda qbnh
        sta qs
        lda qbn
        lsr qs
        ror
        lsr qs
        ror
        lsr
        tax
        lda #0
        cpx #QD + QE
        bcs +
        lda qw,x
        and qbit,y
        beq +
        lda #1
+       sta qs
        inc qbn
        bne +
        inc qbnh
+       lda qr
        clc
        adc qcx
        eor #1
        and #1
        eor qs
qset    pha                      ; A to QM + 32 * qr + qcx
        jsr qadr
        ldy qcx
        pla
        sta (dp),y
        rts
qadr    lda qr
        ldx #0
        stx dp+1
        asl
        asl
        asl
        asl
        rol dp+1
        asl
        rol dp+1
        clc
        adc #<QM
        sta dp
        lda dp+1
        adc #>QM
        sta dp+1
        rts

; qrdraw: 2 x 2 squares a character, rows 3-19 from column 2, white on black,
; a white border of 2 squares; the half character left over is black
qrdraw  lda #0
        sta qi                   ; the character's row, 0-16
--      lda #0
        sta qc                   ; its column
-       lda #0
        sta qb
        lda qi                   ; the 4 squares, last one first
        asl
        tay
        iny
        sty qr
        lda qc
        asl
        tay
        iny
        sty qcx
        jsr qlight               ; low right, low left, top right, top left
        dec qcx
        jsr qlight
        dec qr
        inc qcx
        jsr qlight
        dec qcx
        jsr qlight
        ldx qi
        lda rowlo+3,x
        sta dp
        lda rowhi+3,x
        sta dp+1
        ldx qb
        lda qchar,x
        ldx qc
        inx
        inx
        stx qt
        ldy qt
        ldx #WHITE
        jsr sbput
        inc qc
        lda qc
        cmp #17
        bne -
        inc qi
        lda qi
        cmp #17
        bne --
        rts
; qlight: qb = qb * 2 + 1 if the square (border counted) is light
qlight  lda qr
        cmp #33
        bcs qdark
        ldy qcx
        cpy #33
        bcs qdark
        cmp #2
        bcc qlit
        cmp #31
        bcs qlit
        cpy #2
        bcc qlit
        cpy #31
        bcs qlit
        dec qr
        dec qr
        jsr qadr
        inc qr
        inc qr
        ldy qcx
        dey
        dey
        lda (dp),y
        bne qdark
qlit    sec
        rol qb
        rts
qdark   clc
        rol qb
        rts
; by which quarters are lit: 1 top left, 2 top right, 4 low left, 8 low right
qchar   !byte $20, $7e, $7c, $e2, $7b, $61, $ff, $ec, $6c, $7f, $e1, $fb, $62, $fc, $fe, $a0
qbn      !byte 0
qbnh     !byte 0
qi      !byte 0
qt      !byte 0
qh      !byte 0
qlo     !byte 0
qc      !byte 0
qb      !byte 0
qs      !byte 0
qr      !byte 0
qcx     !byte 0
qw      !fill QD + QE, 0
        !source "qrbase.asm"

; ------------------------------------------------------------------ the rest of the screen
crframe ldx #24                  ; a light red frame, the whole screen
-       lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        stx qi
        ldy #0
        lda #$5d
        ldx #LRED
        jsr sbput
        ldy #39
        lda #$5d
        jsr sbput
        ldx qi
        beq +
        cpx #24
        bne ++
+       ldy #38
--      lda #$40
        ldx #LRED
        jsr sbput
        dey
        bne --
++      ldx qi
        dex
        bpl -
        lda #$70                 ; its corners
        sta $0400
        lda #$6e
        sta $0427
        lda #$6d
        sta $07c0
        lda #$7d
        sta $07e7
        lda #$80
        sta prev
        lda #<t_crash
        ldy #>t_crash
        jsr setsp_
        ldx #0
        ldy #8
        lda #LRED
        jsr print
        lda #0
        sta prev
        rts
; crwords: the lines at the right, then the report in words: names orange,
; what people copy light red
crwords lda #0
        sta qi
-       ldx qi
        lda crtl,x
        ldy crth,x
        jsr setsp_
        lda crtc,x
        pha
        lda crty,x
        tax
        pla
        ldy #CRCOL
        jsr print
        inc qi
        lda qi
        cmp #CRLINES
        bne -
        ldx #0                   ; the values: where from, where to
-       lda crvf,x
        tay
        lda crrep,y
        jsr asc2ck
        ldy crvr,x
        sty qr
        ldy crvc,x
        sty qcx
        stx qi
        ldx qr
        pha
        lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        pla
        ldy qcx
        ldx #LRED
        jsr sbput
        ldx qi
        inx
        cpx #CRVALS
        bne -
        ldx scrid                ; the screen: its name, and the code in light red
        lda crnl,x
        ldy crnh,x
        jsr setsp_
        ldx #18
        ldy #CRCOL
        lda #ORANGE
        jsr print
        ldy #$ff
-       iny
        lda (sp),y
        bne -
        tya
        clc
        adc #CRCOL + 1
        tay
        lda #<(crrep + 7)
        sta sp
        lda rowlo+18
        sta dp
        lda rowhi+18
        sta dp+1
        lda #40                  ; (
        ldx #ORANGE
        jsr sbput
        iny
        lda crrep + 7
        jsr asc2ck
        ldx #LRED
        jsr sbput
        iny
        lda crrep + 8
        jsr asc2ck
        ldx #LRED
        jsr sbput
        iny
        lda #41
        ldx #ORANGE
        jmp sbput
ORANGE  = 8
; Version 0.2 / Build 1F / PC A41F SP F1 P B0 / A 00 X 3F Y 00
crvf    !byte 0, 1, 2,  4, 5,  10, 11, 12, 13, 22, 23, 25, 26,  15, 16, 17, 18, 19, 20
crvr    !byte 14, 14, 14,  15, 15,  16, 16, 16, 16, 16, 16, 16, 16,  17, 17, 17, 17, 17, 17
crvc    !byte 28, 29, 30,  26, 27,  23, 24, 25, 26, 31, 32, 36, 37,  22, 23, 27, 28, 32, 33
CRVALS  = * - crvc
crtl    !byte <t_cr1, <t_cr2, <t_cr3, <t_cr4, <t_cr5, <t_cr6, <t_cr7, <t_cr8, <t_cr9, <t_cr10
crth    !byte >t_cr1, >t_cr2, >t_cr3, >t_cr4, >t_cr5, >t_cr6, >t_cr7, >t_cr8, >t_cr9, >t_cr10
crtc    !byte YELLOW, YELLOW, LGREY, LGREY, CYAN, CYAN, ORANGE, ORANGE, ORANGE, ORANGE
crty    !byte 4, 5, 7, 8, 10, 11, 14, 15, 16, 17
CRLINES = * - crty
; the screens, as scrid has them: their codes in the report, their names
crc1    !text "GFGGCGHASQTSFSGZ"
crc2    !text "LVPCFHPBPTCCPVMZ"
crnl    !byte <t_n0, <t_n1, <t_n2, <t_n3, <t_n4, <t_n5, <t_n6, <t_n7, <t_n8, <t_n9, <t_n10, <t_n11, <t_n12, <t_n13, <t_n14, <t_n15
crnh    !byte >t_n0, >t_n1, >t_n2, >t_n3, >t_n4, >t_n5, >t_n6, >t_n7, >t_n8, >t_n9, >t_n10, >t_n11, >t_n12, >t_n13, >t_n14, >t_n15
        !convtab "ck.ct" {
t_crash !text " C64U 2600 Crash Report ", 0
t_crrs  !text "   Restart   ", 0
t_crqt  !text "     Quit    ", 0
t_cr1   !text "Scan QR code to", 0
t_cr2   !text "report crash.", 0
t_cr3   !text "Can't scan?", 0
t_cr4   !text "Type details at:", 0
t_cr5   !text "s.chriskewl.com", 0
t_cr6   !text "/29f4", 0
t_cr7   !text "Version", 0
t_cr8   !text "Build", 0
t_cr9   !text "PC      SP    P", 0
t_cr10  !text "A    X    Y", 0
t_n0    !text "Game List", 0
t_n1    !text "Favorites", 0
t_n2    !text "Game Page", 0
t_n3    !text "Game Config", 0
t_n4    !text "Config", 0
t_n5    !text "Game Help", 0
t_n6    !text "Help", 0
t_n7    !text "About", 0
t_n8    !text "System", 0
t_n9    !text "Quit", 0
t_n10   !text "Title Card", 0
t_n11   !text "Screenshots", 0
t_n12   !text "Folder Picker", 0
t_n13   !text "Screensaver", 0
t_n14   !text "In a Game", 0
t_n15   !text "Test", 0
        }

; ------------------------------------------------------------------ Restart
; starts over for real (GUI Demo's restart.s): the C64 put back the way a
; reset leaves it, then c64u-2600.prg again from the program's folder. If that
; fails: a reset
restart jsr irqoff
        cld
        ldx #$ff
        txs
        jsr slowdown
        lda hpath
        beq rsreset
        lda #<hpath              ; into its folder
        ldy #>hpath
        jsr cdpath
        bcs rsreset
        lda #$36                 ; the KERNAL in
        sta $01
        ldx #0
-       lda rspart,x
        sta $c800,x
        lda rspart + $100,x
        sta $c900,x
        inx
        bne -
        jmp $c800
rsreset jmp quitnow
rspart  !pseudopc $c800 {
        jsr $ff84                ; IOINIT (BASIC comes in over $a000: that's why it's up here)
        lda #0                   ; pages 0, 2 and 3 as after a reset
        tax
-       sta $0200,x
        sta $0300,x
        cpx #2
        bcc +
        sta $00,x
+       inx
        bne -
        lda #4
        sta $0288
        ldx #$00
        ldy #$a0
        clc
        jsr $ff99
        jsr $ff8a                ; RESTOR
        sei
        jsr $ff81                ; CINT
        lda #0
        sta $d020
        sta $d021
        sta $9d
        lda #147
        jsr $ffd2
        sei
        lda #<$0400              ; (the answer to this goes to the screen, unseen)
        sta $fb
        lda #>$0400
        sta $fc
        ldx #rsopen - rscmds
        jsr rssend
        jsr rsdrain
        lda rsstat
        cmp #$30
        bne rsfail
        lda rsstat+1
        cmp #$30
        bne rsfail
        lda #$ff                 ; its first two bytes are its address: to $07ff, $0800
        sta $fb
        lda #$07
        sta $fc
--      lda $fc
        pha
        lda $fb
        pha
        ldx #rsread - rscmds     ; 512 bytes at a time
        jsr rssend
        jsr rsdrain
        pla
        cmp $fb
        bne +
        pla
        cmp $fc
        bne --
        beq ++                   ; nothing came: all of it
+       pla
        jmp --
++      ldx #rsclose - rscmds
        jsr rssend
        jsr rsdrain
        lda #0
        sta $0800
        lda $0801                ; (is it there?)
        cmp #$0b
        bne rsfail
        lda #$37
        sta $01
        jmp $080d
rsfail  jmp ($fffc)
rssend  lda UCTL
        and #$30
        bne rssend
        ldy rscmds,x
-       inx
        lda rscmds,x
        sta UCMD
        dey
        bne -
        lda #1
        sta UCTL
-       lda UCTL
        and #$30
        cmp #$10
        beq -
        rts
rsdrain ldy #0
-       bit UCTL
        bpl +
        lda UDAT
        sta ($fb),y
        inc $fb
        bne -
        inc $fc
        jmp -
+       ldx #0
-       bit UCTL
        bvc +
        lda USTA
        cpx #2
        bcs -
        sta rsstat,x
        inx
        bne -
+       lda #2
        sta UCTL
-       lda UCTL                 ; (WORKAROUND W10)
        and #2
        bne -
        rts
rscmds
rsopen  !byte 16, 1, 2, 1
        !text "c64u-2600.prg"
rsclose !byte 2, 1, 3
rsread  !byte 4, 1, 4, 0, 2
rsstat  !byte 0, 0
        !if * > $ca00 { !error "restart: too long" }
        }
