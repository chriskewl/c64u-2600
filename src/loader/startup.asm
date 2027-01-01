; C64U 2600 LOADER - start-up only: the logo, the checks, finding the games
; (the GUI standard's startup screen). It sits after the engine images; the
; buffers (pictures) go over it once the menu is up. by Chris Kewl

LOGOBLK = 8                      ; the logo's sprites: $0200-$03ff
S_OK    = 0                      ; step: what's in the brackets
S_FAIL  = 7
S_WARN  = 14

; boot: the logo, the name and the checks: turbo, REU (16 MB: the games sit
; in its top banks) and command interface are all required. All there:
; returns. If not: says what's missing and how to turn it on, then a key
; resets. (Before the engine images go to the REU: nothing lost. That's why
; it has its own UCI code: cmdbuf and the answers go over the images.)
boot    jsr cls
        jsr drawlogo
        ldx #0
        ldy #9
        lda #WHITE
        jsr text
        !scr "c64u", 0
        ldx #0
        ldy #14
        lda #YELLOW
        jsr text
        !scr "2600", 0
        ldx #0
        ldy #19
        lda #LGREY
        jsr text
        !scr "v0.2", 0
        ldx #1
        ldy #9
        lda #LBLUE
        jsr text
        !scr "atari 2600 player", 0
        ldx #2
        ldy #9
        lda #LGREY
        jsr text
        !scr "by chris kewl", 0
        lda #<t_build
        ldy #>t_build
        jsr setsp
        ldx #4
        ldy #9
        lda #DGREY
        jsr print
        lda #6
        sta brow
        lda #0
        sta nbad

        jsr sidtype
        jsr myname               ; the computer, PAL or NTSC
        ldx #S_OK
        jsr step

        lda UCMD                 ; the command interface
        and #$7f
        cmp #$49
        bne +
        lda #<b_uci
        ldy #>b_uci
        jsr okline
        jmp ++
+       lda #<b_nouci
        ldy #>b_nouci
        jsr badline
        lda #<b_inmenu
        ldy #>b_inmenu
        jsr more
++
        jsr reuchk
        bcs +
        lda #<b_reu
        ldy #>b_reu
        jsr okline
        jmp ++
+       lda #<b_noreu
        ldy #>b_noreu
        jsr badline
        lda #<b_reufix
        ldy #>b_reufix
        jsr more
++
        jsr turbochk
        bcs +
        jsr mhzline
        ldx #S_OK
        sta sysmhz
        cmp #1                   ; (registers there, but it stays slow)
        bne *+4
        ldx #S_WARN
        jsr step
        jmp ++
+       lda #<b_noturbo
        ldy #>b_noturbo
        jsr badline
        lda #<b_set
        ldy #>b_set
        jsr more
        ldx isc64u               ; the setting's name on this computer
        lda b_regl,x
        ldy b_regh,x
        jsr more
++      lda nbad
        bne +
        rts
+       lda #<b_cfg1             ; can't run
        ldy #>b_cfg1
        jsr more
        lda #<b_cfg2
        ldy #>b_cfg2
        jsr more
        inc brow
        lda #<b_cant
        ldy #>b_cant
        jsr bleft
        lda #<b_nothing
        ldy #>b_nothing
        jsr bleft
        inc brow
        lda #<b_reset
        ldy #>b_reset
        jsr bleft
        jsr anykey
        jsr slowdown
        lda #$37
        sta $01
        jmp ($fffc)

; bootgames: find the games; none: say so, and a key looks again
bootgames
        lda brow
        sta brow0
bgagain lda brow0
        sta brow
        jsr findgames
        bcc *+5
        jmp nogames
        lda #$12                 ; GET_PATH: the folder they're in
        jsr cmd2
        lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        lda #0
        sta cnt
        sta cnt+1
        jsr udo
        ldy #0
        tya
        sta (dp),y
        jsr drvname
        lda cnt                  ; its last 24 letters
        sec
        sbc #24
        bcs +
        lda #0
+       clc
        adc #<junk
        sta sp
        lda #>junk
        adc #0
        sta sp+1
        lda cnt                  ; (cut: from a whole folder name)
        cmp #25
        bcc ++
        ldy #$ff
-       iny
        lda (sp),y
        beq ++
        cmp #'/'
        bne -
        tya
        clc
        adc sp
        sta sp
        bcc ++
        inc sp+1
++      ldx #0
-       lda b_folder,x
        beq +
        sta bbuf,x
        inx
        bne -
+       ldy #0
-       lda (sp),y
        beq +
        sty ivol
        jsr asc2scr
        ldy ivol
        sta bbuf,x
        inx
        iny
        bne -
+       lda #0
        sta bbuf,x
        jsr bufsp
        ldx #S_OK
        jsr step
        ldx #0                   ; FOUND n GAMES
-       lda b_found,x
        beq +
        sta bbuf,x
        inx
        bne -
+       lda ngames
        jsr bnum
        ldy #0
-       lda b_games,y
        sta bbuf,x
        beq +
        inx
        iny
        bne -
+       lda ngames
        cmp #1
        bne +
        lda #0                   ; (1 GAME)
        sta bbuf-1,x
+       jsr bufsp
        ldx #S_OK
        jmp step

nogames lda #<b_nogames
        ldy #>b_nogames
        jsr badline
        lda #<b_ng1
        ldy #>b_ng1
        jsr more
        lda #<b_ng2
        ldy #>b_ng2
        jsr more
        lda #<b_ng3
        ldy #>b_ng3
        jsr more
        inc brow
        lda #<b_again
        ldy #>b_again
        jsr bleft
        jsr anykey
        ldx brow0                ; clear those rows, and look again
-       jsr clrrow
        inx
        cpx #16
        bne -
        jmp bgagain

; bootend: about a second to read it, then the logo off
bootend ldx #50
-       jsr frame
        dex
        bne -
        stx $d015
        stx $d01c
        rts

; ------------------------------------------------------------------ the lines
; okline / badline / more / bleft: the text at A/Y as a step that's OK, that
; FAILED, under a step, or from the left edge; step: X = S_.., the text at sp
okline  jsr setsp
        ldx #S_OK
        beq step
badline inc nbad
        jsr setsp
        ldx #S_FAIL
step    lda sp
        pha
        lda sp+1
        pha
        txa
        pha
        lda #<b_brack
        ldy #>b_brack
        jsr setsp
        lda #LGREY
        ldy #0
        jsr bprow
        pla
        pha
        clc
        adc #<b_words
        sta sp
        lda #>b_words
        adc #0
        sta sp+1
        pla
        cmp #S_OK
        beq +
        cmp #S_WARN
        beq ++
        lda #2                   ; FAILED red
        !byte $2c
++      lda #YELLOW
        !byte $2c
+       lda #13                  ; OK light green
        ldy #1
        jsr bprow
        pla
        sta sp+1
        pla
        sta sp
        lda #WHITE
        ldy #9
        jsr bprow
        inc brow
        rts
more    jsr setsp
        lda #LGREY
        ldy #9
        jsr bprow
        inc brow
        rts
bleft   jsr setsp
        lda #WHITE
        ldy #0
        jsr bprow
        inc brow
        rts
bprow   ldx brow
        jmp print
bufsp   lda #<bbuf
        ldy #>bbuf
setsp   sta sp
        sty sp+1
        rts

; bnum: A (0-99) to bbuf + X
bnum    ldy #$30
-       cmp #10
        bcc +
        sbc #10
        iny
        bne -
+       cpy #$30
        beq +
        pha
        tya
        sta bbuf,x
        inx
        pla
+       ora #$30
        sta bbuf,x
        inx
        rts

; ------------------------------------------------------------------ the checks
; myname: bbuf = the Ultimate's own name (UCI control target, $28), then
; ", PAL" or ", NTSC". isc64u: 0 an Ultimate 64, 1 a C64 Ultimate, 2 unknown
myname  lda #2
        sta isc64u
        ldx #0
        lda UCMD
        and #$7f
        cmp #$49
        bne mnone
        lda #$04
        sta UCTL                 ; (abort whatever was going on)
        jsr frame
        jsr frame
        lda #$04
        sta UCMD
        lda #$28
        sta UCMD
        lda #$00
        sta UCMD
        lda #$01
        sta UCTL
        ldy #50                  ; a second at most
-       jsr frame
        lda UCTL
        bmi +
        dey
        bne -
+       ldx #0
-       lda UCTL
        bpl +
        lda UDAT
        cpx #24
        bcs -
        pha
        jsr asc2ck
        sta sysname,x            ; (for System Properties)
        pla
        jsr asc2scr
        sta bbuf,x
        inx
        bne -
+       lda UCTL                 ; (the status text too)
        and #$40
        beq +
        lda USTA
        jmp +
+       lda #$02
        sta UCTL
        cpx #0
        beq mnone
        ldy #0
        lda bbuf                 ; C... or U...
        cmp #3
        bne +
        iny
+       sty isc64u
        jmp mtv
mnone   ldx #0
-       lda b_c64,x
        beq mtv
        sta bbuf,x
        inx
        bne -
mtv     ldy #0                   ; PAL: a line past 263 within a frame or two
        sty tvn
        sty tvn+1
        sty tvn+2
-       lda $d011
        bpl +
        lda $d012
        cmp #$10
        bcc +
        lda $d011                ; (still past 255: not line 16 by now)
        bmi mpal
+       inc tvn
        bne -
        inc tvn+1
        bne -
        inc tvn+2                ; ($d012 reads: enough at 64 MHz too)
        lda tvn+2
        cmp #2
        bne -
        ldy #b_ntsc - b_pal
        sty systv
mpal
-       lda b_pal,y
        sta bbuf,x
        beq +
        inx
        iny
        bne -
+       jmp bufsp
tvn     !byte 0, 0, 0

; sidtype: syssid = 0 a 6581, 1 an 8580, 2 neither (SounDemoN's test: voice
; 3's saw, just restarted, reads 3 or 2; it counts single cycles, so at
; 1 MHz and away from the badlines)
sidtype lda $d031
        pha
        lda #0
        sta $d031
        jsr frame
        lda #$ff
-       cmp $d012
        bne -
        sta $d412
        sta $d40e
        sta $d40f
        lda #$20
        sta $d412
        lda $d41b
        ldx #0
        stx $d412
        cmp #3
        beq +
        inx
        cmp #2
        beq +
        inx
+       stx syssid
        pla
        sta $d031
        rts

; drvname: sysdrv = the drive in the path in junk: SD Card, FTP Server, or
; its name
drvname ldx #0
-       lda junk+1,x
        beq +
        cmp #'/'
        beq +
        jsr asc2ck
        sta sysdrv,x
        inx
        cpx #19
        bne -
+       lda #0
        sta sysdrv,x
        cpx #2
        bne +                    ; SD?
        ldy #0
-       lda b_sdcard,y
        sta sysdrv,y
        beq ++
        iny
        bne -
+       cpx #3                   ; ftp?
        bne ++
        lda junk+1
        and #$df
        cmp #'F'
        bne ++
        ldy #0
-       lda b_ftp,y
        sta sysdrv,y
        beq ++
        iny
        bne -
++      rts

; reuchk: carry clear if there are 16 MB: a byte in bank $f8 has to survive
; writes where a smaller REU would wrap around to
reuchk  lda #$5a
        sta rbyte
        ldy #$f8
        jsr rput
        lda #$a5
        sta rbyte
        ldx #NWRAP - 1
-       ldy rwrap,x
        jsr rput
        dex
        bpl -
        lda #0
        sta rbyte
        ldy #$f8
        lda #$91                 ; REU -> C64
        jsr rgo
        lda rbyte
        cmp #$5a
        beq +
        sec
        rts
+       clc
        rts
rput    lda #$90                 ; C64 -> REU: rbyte to bank Y, offset 0
rgo     pha
        lda #<rbyte
        sta $df02
        lda #>rbyte
        sta $df03
        lda #0
        sta $df04
        sta $df05
        sty $df06
        sta $df08
        sta $df0a
        lda #1
        sta $df07
        pla
        sta $df01
        rts
rwrap   !byte $78, $38, $18, $08, $00
NWRAP   = * - rwrap
rbyte   !byte 0

; turbochk: carry clear if the turbo registers are there. The .cfg next to
; the program turns them on about 2.6 seconds after it starts: wait for up to
; 4 seconds (NTSC 3.5)
turbochk
        ldx #210
-       lda $d031
        cmp #$ff
        bne +
        jsr frame
        dex
        bne -
        sec
        rts
+       ldx lturbo               ; (setup saw it: it's set already)
        cpx #$ff
        bne +
        sta lturbo
+       lda #$8f                 ; (bit 7: no badlines)
        sta $d031
        clc
        rts

; mhzline: TURBO: nn MHZ in bbuf, A = the speed. The Ultimate keeps the turbo
; off for the first 2.6 seconds or so of a program it starts, whatever $d031
; says: so it's timed again until it's fast, for about 4 seconds at most
mhzline lda #80
        sta tvn+2
-       jsr speed
        lda tvn+1
        cmp #>16000              ; (1 MHz: 39,866 ticks and more)
        bcc +
        dec tvn+2
        bne -
+       jsr speed                ; (again: it may have come on halfway)
        ldx #0                   ; the first speed it's fast enough for
-       lda tvn
        cmp mhzlo,x
        lda tvn+1
        sbc mhzhi,x
        bcc +
        inx
        cpx #NMHZ
        bne -
+       lda mhzval,x
        pha
        ldx #0
-       lda b_turbo,x
        beq +
        sta bbuf,x
        inx
        bne -
+       pla
        pha
        jsr bnum
        ldy #0
-       lda b_mhz,y
        sta bbuf,x
        beq +
        inx
        iny
        bne -
+       jsr bufsp
        pla
        rts
; speeds, and the most ticks each may take (the GUI standard's demo's steps)
mhzval  !byte 64, 48, 40, 32, 24, 20, 16, 14, 12, 10, 8, 6, 4, 3, 2, 1
mhzlo   !byte <739, <989, <1190, <1493, <2003, <2416, <3043, <3497, <4109, <4983, <6327, <8666, <13746, <19446, <33221
NMHZ    = * - mhzlo
mhzhi   !byte >739, >989, >1190, >1493, >2003, >2416, >3043, >3497, >4109, >4983, >6327, >8666, >13746, >19446, >33221

; speed: tvn = the 1 MHz ticks that 39,866 cycles take (CIA 2 timer A), from
; the top of a frame: no badlines there when it's fast
speed   jsr frame
        lda #$ff
        sta $dd04
        sta $dd05
        ldx #31
        ldy #0
        lda #$19                 ; go, once
        sta $dd0e
        jsr timed
        lda #0
        sta $dd0e
        lda $dd04
        eor #$ff
        sta tvn
        lda $dd05
        eor #$ff
        sta tvn+1
        rts

        !align 15, 0             ; (all in one page: no extra cycles)
timed   dey
        bne timed
        dex
        bne timed
        rts

; frame: to the top of the next frame (A lost)
frame
-       lda $d011
        bpl -
-       lda $d011
        bmi -
        rts

; anykey: every key up, then any key
anykey  lda #0
        sta $dc00
-       lda $dc01
        cmp #$ff
        bne -
-       lda $dc01
        cmp #$ff
        beq -
        rts

; ------------------------------------------------------------------ the logo
; 8 sprites, no raster tricks: the A (0, 1), the stripes left (2-4) and
; right (5-7) of it
drawlogo
        ldx #0
-       lda logo,x
        sta LOGOBLK * 64,x
        lda logo + 256,x
        sta LOGOBLK * 64 + 256,x
        inx
        bne -
        ldx #7
-       txa
        clc
        adc #LOGOBLK
        sta $07f8,x
        lda logocol,x
        sta $d027,x
        dex
        bpl -
        ldx #15
-       lda logopos,x
        sta $d000,x
        dex
        bpl -
        lda #0
        sta $d010
        sta $d017
        sta $d01d
        sta $d01b
        lda #$fc
        sta $d01c
        lda #8                   ; orange
        sta $d025
        lda #6                   ; blue
        sta $d026
        lda #$ff
        sta $d015
        rts
logopos !byte 44, 50, 44, 71, 24, 50, 24, 66, 24, 74, 64, 50, 64, 66, 64, 74
logocol !byte 1, 1, 2, 7, 5, 2, 7, 5

brow    !byte 0                  ; the next line's row
brow0   !byte 0
nbad    !byte 0
isc64u  !byte 0
bbuf    !fill 41, 0

b_brack !scr "[      ]", 0
b_words !scr "  ok  ", 0
        !scr "failed", 0
        !scr " warn ", 0
b_c64   !scr "commodore 64", 0
b_pal   !scr ", pal", 0
b_ntsc  !scr ", ntsc", 0
b_uci   !scr "command interface", 0
b_reu   !scr "reu: 16 mb", 0
b_turbo !scr "turbo: ", 0
b_mhz   !scr " mhz", 0
b_folder !scr "folder ", 0
b_found !scr "found ", 0
b_games !scr " games", 0
b_nouci !scr "needs the command interface", 0
b_inmenu !scr "turn it on in the ultimate menu", 0
b_noreu !scr "needs a 16 mb reu", 0
b_reufix !scr "set reu size to 16 mb, reu on", 0
b_noturbo !scr "needs turbo, it is off", 0
b_set   !scr "set turbo control to", 0
b_reg0  !scr "u64 turbo registers", 0
b_reg1  !scr "c64u turbo registers", 0
b_reg2  !scr "c64u or u64 turbo registers", 0
b_regl  !byte <b_reg0, <b_reg1, <b_reg2
b_regh  !byte >b_reg0, >b_reg1, >b_reg2
b_cfg1  !scr "or keep c64u-2600.cfg next to", 0
b_cfg2  !scr "c64u-2600.prg", 0
b_cant  !scr "this program can't run here.", 0
b_nothing !scr "nothing was loaded.", 0
b_reset !scr "press any key to reset", 0
b_nogames !scr "no games found", 0
b_ng1   !scr "put your .c26 games in", 0
b_ng2   !scr "/c64u-2600/games/ on the sd", 0
b_ng3   !scr "card or a usb stick", 0
        !convtab "ck.ct" {
b_sdcard !text "SD Card", 0
b_ftp   !text "FTP Server", 0
        }
b_again !scr "press any key to look again", 0
        !source "buildtext.asm"
