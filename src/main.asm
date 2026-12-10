; C64U 2600 LOADER - single-game test build
; by Chris Kewl
;
; Memory on the C64U while a game runs ($01 = $35: RAM everywhere but I/O):
;   $0002-$007f runtime + renderer variables, $0080-$00ff 2600 RAM
;   $0200-$07ff renderer buffers          $0810-$0fff this program
;   $1000-$1fff 2600 ROM (mirror)         $2000-$20ff nibble table, $2100+ variables
;   $3000-$7fff runtime, renderer, game   $e000-$efff line-drawing code (built at start)
;   $8000-$cfff picture: 80 columns x 192 rows (2 pixels per byte)
;   $f000-$ffff 2600 ROM (vectors patched)
; The 2600 ROM for $f000 travels in the file at $9000 and is moved at start.
;
; Keys: joystick in port 2, F1 = game reset, F3 = game select,
;       <- or RUN/STOP+RESTORE = quit (resets the C64).

        !cpu 6502
        !to "game.prg", cbm
IMG     = $8000          ; picture: 80 columns, COLSTEP bytes apart
; Columns a whole page apart where there's room: the line code reads each
; column with LDA abs,Y, which takes a cycle more when the read crosses a
; page. With columns 208 apart some columns cross from some row on, so lower
; lines take longer and the picture's right edge slants. Bank-switched games
; still need the 3.8K above the picture for their screen banks (OVL) for now.
!ifdef BANKED {
COLSTEP = 208            ; rows 0-191 picture, up to 207 status text
} else {
COLSTEP = 256            ; no page crossing: every line takes the same time
}
IMGEND  = IMG + 80 * COLSTEP
DRAW    = $e000
WAITK   = $2f00          ; per line: which check saw the raster change (phase)          ; built at start; runs with the KERNAL switched out
NIB     = $2000
!ifdef BANKED {                  ; 32K F4 game: start-up copies in the file
TABTMP  = $8000          ; renderer tables
REUTMP  = $8800          ; start-up code, packed banks (REU, $d000), stubs
} else {
ROMTMP  = $9000
TABTMP  = $a000          ; renderer tables, stored after the ROM copy
}
TOP     = 56
LINES   = 192
BORDER  = 0
COLS    = 80
TESTFRAMES = 40          ; VICE test mode stops after this many frames

; program variables (absolute: the runtime clears zero page)
        * = $2100
cpl     !byte 0
maxl    !byte 0
turbo   !byte 0
oldturbo !byte 0
period  !word 0
offset  !byte 101              ; current mode's picture position
offs    !byte 123, 0, 101        ; saved position per mode (raster, -, timer)
mode    !byte 2              ; 0 raster lines (key 1), 2 timer lines (key 2)
tailv   !byte 1
fvec    !word f0
fret    !word lineC
lmode   !byte 2
offlo   !byte 1
cline   !byte 0
fine    !byte 0
wchg    !byte 0
ftries  !byte 0
lcur    !byte 0
tail    !byte 1
tailsum !byte 0
den     !word 0
base    !byte 0
rem     !word 0
err     !word 0
ssum    !word 0
rr      !word 0
rpad    !byte 0
padn    !byte 0
colhi   !byte 0
collo   !byte 0
ysave   !byte 0
xsave   !byte 0
lo      !word 0
hi      !word 0
mid     !word 0
na      !word 0
th      !byte 0
tl      !byte 0
a0      !byte 0
a1      !byte 0
a2      !byte 0
d0      !byte 0
d1      !byte 0
r0      !byte 0
r1      !byte 0
tgt     !byte 0
frames  !byte 0
hbeat   !byte 0
frames2 !word 0
sv19    !byte 0
svdc    !byte 0
svdd    !byte 0
spur    !word 0
rcount  !word 0
enl     !byte 0
enh     !byte 0
exl     !byte 0
exh     !byte 0
ex19    !byte 0
lastpc  !word 0
tlines  !byte 0
joy     !byte 0
eptr    = $fb            ; emit pointer (only used before the game starts)

        * = $0801
        !word basend, 10
        !byte $9e
        !text "2061"
        !byte 0
basend  !word 0

        jmp start

; ------------------------------------------------------------------
; The timed delay loops of the speed test, first in the program so their
; address never moves when other code grows: a branch that crosses a page
; takes a cycle more, which would throw off the measured line length (the
; picture's right edge then slants).
test    lda mid
        sec
        sbc #1
        lda mid+1
        sbc #0
        sta th
        lda mid
        sta tl
-       lda $d011
        bmi -
-       jsr rdl
        cmp #20
        bne -
        bit $d011
        bmi -
        ldy th
        beq tlow
touter  ldx #255
tdly1   bit $02
        dex
        bne tdly1
        nop
        dey
        bne touter
tlow    ldx tl
tdly2   bit $02
        dex
        bne tdly2
        jmp rdl

; rdl: raster line low byte, read until three reads agree
rdl     lda $d012
        cmp $d012
        bne rdl
        cmp $d012
        bne rdl
        rts
tdlyend
        !if >tdly1 != >touter { !error "speed-test loop crosses a page" }
        !if >tdly2 != >tlow { !error "speed-test loop crosses a page" }
        !if >touter != >(tlow + 2) { !error "speed-test loop crosses a page" }

; ---- the raster-mode line code: in one page (see tools/timingcheck.py)
tpage
lineB   lda mode                 ; 4  (mode 1 = follow raster, 2 = count cycles)
        bne lineC                ; 3 taken in mode 2
        lda lcur                 ; mode 1: wait for the next raster line,
pl      cmp $d012                ; checking every 6 cycles (unrolled)
        bne pe0
        cmp $d012
        bne pe1
        cmp $d012
        bne pe2
        cmp $d012
        bne pe3
        cmp $d012
        bne pe4
        cmp $d012
        bne pe5
        cmp $d012
        bne pe6
        cmp $d012
        beq pl                   ; 7 cycles back to the top
        lda #7                   ; changed on the last check (1 cycle quicker)
        jmp pc
pe0     lda #0                   ; every exit takes the same time
        jmp pc
pe1     lda #1
        jmp pc
pe2     lda #2
        jmp pc
pe3     lda #3
        jmp pc
pe4     lda #4
        jmp pc
pe5     lda #5
        jmp pc
pe6     lda #6
        jmp pc
pc      sta WAITK,y              ; which check saw the change (phase)
        inc lcur
        jmp (fvec)               ; fine delay 0-5 cycles, tuned each frame
lineC   ldx offset               ; 4 + 8*offset - 1
-       bit $02
        dex
        bne -
        jsr DRAW                 ; 6 + pixels + 8 + padding + 6
        ldx tailv                ; 4 + 8*tail - 1  (tailv = 1 in mode 1)
-       bit $02
        dex
        bne -
        iny                      ; 7
        cpy nlines
        beq lnendj
        jmp lineB
lnendj  jmp lnend              ; (after the last line)
tpage1
        !if >tpage != >(tpage1 - 1) { !error "raster-mode line code crosses a page" }

; ---- timer mode: frame start and line code, in the next page (fixed)
        !align 255, 0
tpage2
; ---- timer mode: the game runs between picture lines --------------------
; frm_t (frame interrupt, line TOP-4): frame work, then start CIA 1 timer A
; in step with the raster: it underflows once per line (63 cycles at
; 1 MHz, the video chip's own clock), just before the picture's left edge.
frm_t   lda trapc                 ; border black (no diagnostic band)
        sta $d020
        ldx #0                   ; sound clock: frame start
        jsr sqtick
        jsr input
        jsr tune
        lda #<lineT              ; fine delays return to lineT
        sta fret
        lda #>lineT
        sta fret+1
        ldx cpl                  ; latch: one underflow per raster line
        dex                      ; (63 cycles PAL, 65 NTSC, 64 old NTSC)
        stx $dc04
        lda #0
        sta $dc05
        lda offset               ; sub-microsecond part, per line
        and #7
        clc
        adc #1
        sta offlo
        lda offset               ; whole microseconds, once per frame:
        and #$f8                 ; the timer starts 6 us (48 units) early
        sec                      ; (LTV), plus half a microsecond of margin
        sbc #44                  ; so the start never straddles a clock edge
        bcs +
        lda #1
+       bne +
        lda #1
+       tax
        lda #TOP-1               ; catch the line before the picture
-       cmp $d012
        bne -
-       bit $02                  ; coarse offset
        dex
        bne -
        lda #$11                 ; start (force load), continuous
        sta $dc0e
        lda $dc0d                ; clear anything pending
        lda #$81                 ; interrupt on underflow
        sta $dc0d
        lda #0
        sta cline
        jmp irq_x

frm_te

; irq_t (timer interrupt): catch the timer's tick exactly, draw one line
LTV     = 58                     ; tick to catch: 4 us after the underflow
irq_t   ldy cline
-       lda $dc04                ; coarse: wait for the tick value
        cmp #LTV
        beq +
        bcs -                    ; still early (it counts down)
        lda #9                   ; late: draw now rather than wait a whole
        sta WAITK,y              ; line (phase 9 marks it in the dump)
        jmp lineT
+
        lda #LTV                  ; precise: checks every 6 cycles (unrolled)
tpl      cmp $dc04
        bne te0
        cmp $dc04
        bne te1
        cmp $dc04
        bne te2
        cmp $dc04
        bne te3
        cmp $dc04
        bne te4
        cmp $dc04
        bne te5
        cmp $dc04
        bne te6
        cmp $dc04
        beq tpl
        lda #7
        jmp tcp
te0     lda #0
        jmp tcp
te1     lda #1
        jmp tcp
te2     lda #2
        jmp tcp
te3     lda #3
        jmp tcp
te4     lda #4
        jmp tcp
te5     lda #5
        jmp tcp
te6     lda #6
        jmp tcp
tcp      sta WAITK,y              ; catch phase (for the tuner)
        jmp (fvec)               ; fine delay 0-5 cycles -> lineT
lineT   ldx offlo                ; sub-microsecond offset
-       bit $02
        dex
        bne -
        jsr DRAW
        iny
        sty cline
        cpy nlines
        bne +
        ldx #1                   ; sound clock: end of the picture
        jsr sqtick
        lda #$01                 ; last line: stop the timer, and drop any
        sta $dc0d                ; request it already raised (a late line can
        lda #0                   ; run past the next underflow; the request
        sta $dc0e                ; would fire again with the timer stopped)
        lda $dc0d
+       pla
        tay
        pla
        tax
        pla
        rti
tpend
        !if >tpage2 != >(tpend - 1) { !error "timer-mode code crosses a page" }

; ------------------------------------------------------------------
start   sei
        cld
        ldx #$ff
        txs
        lda #0                   ; black screen, white text
        sta $d020
        sta $d021
        lda #1
        sta $0286
        lda #$93
        jsr $ffd2
        ldx #11
        lda #<t_load
        ldy #>t_load
        jsr ctext
        ldx #12
        lda #<t_game
        ldy #>t_game
        jsr ctext
!ifdef BANKED {
        jsr reuinit              ; window banks -> REU (stops here without one)
}
        jsr wait1s               ; let the title be read
+       sei                      ; the KERNAL (JiffyDOS) printing turns IRQs back on
        lda #$7f                 ; silence CIA1 IRQs and CIA2 NMIs, acknowledge
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #0                   ; no VIC interrupts, acknowledge any pending
        sta $d01a
        lda #$ff
        sta $d019
        ; video standard: highest raster line
        lda #0
        sta maxl

-       lda $d011
        bpl -
--      lda $d012
        cmp maxl
        bcc +
        sta maxl
+       lda $d011
        bmi --
        lda maxl
        ldx #63
        cmp #$30
        bcs +
        ldx #65
        cmp #$06
        bcs +
        ldx #64
+       stx cpl


        lda $d031                ; turbo registers there? ($ff without them, as SIDAmp checks)
        sta oldturbo
        sta tlines               ; (shown on the info screen)
        cmp #$ff
        beq +
        lda #1
        sta turbo
+

!ifdef BANKED {
        lda #$36                 ; BASIC out: the tables are RAM
        sta $01
} else {
        ; move the 2600 ROM copy to $f000 and patch the vectors
        lda #$36                 ; BASIC out: the tables at $a000 are RAM
        sta $01
        ldx #0
-
!for .p, 0, 15 {
        lda ROMTMP + .p * 256, x
        sta $f000 + .p * 256, x
}
        inx
        bne -
}
        ldx #0
-
!for .p, 0, 7 {
        lda TABTMP + .p * 256, x   ; renderer and sound tables -> $e800
        sta $e800 + .p * 256, x
}
        inx
        bne -
        lda #$35                 ; RAM under BASIC and KERNAL, I/O on
        sta $01

        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff

        ; picture: black
        lda #0
        sta eptr
        lda #>IMG
        sta eptr+1
        ldy #0
        tya
-       sta (eptr),y
        iny
        bne -
        inc eptr+1
        ldx eptr+1
        cpx #>IMGEND
        bne -
!if <IMGEND != 0 {
        ldy #<IMGEND - 1         ; the last part page
-       sta (eptr),y
        dey
        cpy #$ff
        bne -
}

        lda #$7f                 ; CIA interrupts off
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #0
        sta $d015                ; no sprites
        sta $d01a
        lda #$0b                 ; display off: everything is border color
        sta $d011

        lda turbo
        bne +
        jmp skipturbo
+       lda #$8f                 ; fastest speed, badline timing off (display is off now)
        sta $d031
        jsr calib
        lda period+1             ; under 1000 cycles a line: the speed did not go up
        cmp #>1000
        bcs +
        lda #0
        sta turbo
        lda oldturbo
        sta $d031
        jmp skipturbo
+

        jsr makenib
        jsr build
        jsr calib2               ; time the real drawing code, rebuild (twice)
        jsr build
        jsr calib2
        jsr build

        lda #TOP-4               ; raster interrupt a few lines before the picture
        sta $d012
        lda #$0b
        sta $d011
        lda #1
        sta $d019
        sta $d01a
skipturbo
+
        jsr sn_init
        jsr sn_ntsc
        jsr rt_init
        lda turbo
        beq +
        cli
        jmp game_reset
+       lda #<brkcatch           ; VICE test: catch a crash
        sta $fffe
        lda #>brkcatch
        sta $ffff
        jmp game_reset

brkcatch                         ; save the stack page at $0e00, SP at $0f80, halt
        tsx
        stx $0f80
        ldx #0
-       lda $0100,x
        sta $0e00,x
        inx
        bne -
-       jmp -

ramtest_lo !byte $00, $ff, $00, $00, $ff
ramtest_hi !byte $80, $9f, $a0, $c0, $cf
ramfail inc $d020                ; DIAG: flashing border = not RAM at (eptr)
        jmp ramfail

; ------------------------------------------------------------------
; frame_hook: called by the renderer at each new 2600 frame
frame_hook
        jmp pace
pace_r  lda turbo
        bne +
        inc frames
        lda frames
        cmp #TESTFRAMES
        bcc +
test_done                        ; test mode (no turbo): stop, exit VICE if possible
        lda #0
        sta $d7ff                ; VICE debug cartridge: exit
-       jmp -
+       rts
t_img   !text "IMG"

; ------------------------------------------------------------------
; raster interrupt: race the beam for 192 lines, then read the inputs
irq     pha
        txa
        pha
        tya
        pha
        cld
        tsx                      ; DIAG: where the game was (PCL/PCH on the stack)
        lda $0105,x
        sta lastpc
        lda $0106,x
        sta lastpc+1
        lda $dc0d                ; CIA 1 timer A first: one picture line
        lsr                      ; (every I/O access can stall the turbo CPU,
        bcc +                    ;  so the line interrupt checks just one)
        jmp irq_t
+       lda $d019                ; raster interrupt? (bit 0)
        sta sv19
        and #1
        bne irq_r
        sta svdc                 ; DIAG: neither - note and clear every source
        lda $dd0d
        sta svdd
        lda #$ff
        sta $d019
        inc spur
        bne +
        inc spur+1
+       pla
        tay
        pla
        tax
        pla
        rti
irq_r   ldx #0                   ; sound clock: frame start
        jsr sqtick
        jsr rdl              ; DIAG 15: raster line at entry
        sta enl
        lda $d011
        sta enh
        inc rcount
        bne +
        inc rcount+1
+       lda tclk                 ; real time, in 2600-frame units (5 = one frame)
        clc
        adc gadd
        sta tclk
        lda #1
        sta $d019
        lda #$01                 ; stop the line timer (both modes)
        sta $dc0d
        lda #0
        sta $dc0e
        lda $dc0d                ; and drop any request it already raised
        lda mode
        cmp #2
        bne +
        jmp frm_t
+       lda #<lineC              ; raster mode: fine delays return to lineC
        sta fret
        lda #>lineC
        sta fret+1
-       jsr rdl                  ; wait for the first line (stable reads)
        cmp #TOP
        bne -
        sta lcur
        ldy #0
        jmp lineB                ; (the line loop: in its own page, see tpage)
lnend
+       lda trapc                 ; border black
        sta $d020
        ldx #1                   ; sound clock: end of the picture
        jsr sqtick
        jsr input
        jsr tune
irq_x   jsr rdl                  ; DIAG 15: raster line and pending flags at exit
        sta exl
        lda $d011
        sta exh
        lda $d019
        sta ex19
        lda #1                   ; overran into the next frame? drop it so the game gets time
        sta $d019
        pla
        tay
        pla
        tax
        pla
nmi_rti rti

; input: joystick port 2 and keys -> 2600 inputs
input   lda #$ff                 ; joystick port 1: the 2600's right controller
        sta $dc00
        lda $dc01
        sta joy1
        eor #$ff
        and #$1f
        sta p1mask               ; lines it holds low read as keys in every row
        lda joy1
        and #$10
        beq +
        lda #$80
+       sta inpt5
        lda ctrl                 ; 0 joystick port 2, 1 keyboard (F5)
        beq +
        jsr kbdjoy
        jmp ++
+       lda #$ff
        sta $dc00
        lda $dc00
++      sta joy
        and #$0f                 ; up/down/left/right -> SWCHA bits 4-7
        asl
        asl
        asl
        asl
        sta swcha
        lda joy1                 ; port 1 -> SWCHA bits 0-3 (same order)
        and #$0f
        ora swcha
        sta swcha
        lda joy
        and #$10
        beq +
        lda #$80
+       sta inpt4
        lda #$fe                 ; F1 (bit 4) reset, F3 (bit 5) select, F7 (bit 3) debug
        sta $dc00
        lda $dc01
        ora p1mask               ; (joystick 1 holds these lines: not keys)
        tax
        jsr f5tog
        and #$08
        bne +
        jsr dumpr                ; diagnostics; F7 again goes back to the game
        ldx #$ff
+
        lda #$0b
        cpx #$ff
        beq ++
        pha
        txa
        and #$10
        bne +
        pla
        and #$fe
        pha
+       txa
        and #$20
        bne +
        pla
        and #$fd
        pha
+       pla
++      sta swchb
        lda #$7f                 ; 1 (bit 0) = mode 1, 2 (bit 3) = mode 2
        sta $dc00
        lda $dc01
        ora p1mask               ; (joystick 1 holds these lines: not keys)
        tax
        and #$01
        bne +
        lda #0
        sta mode
+       txa
        and #$08
        bne +
        lda #2
        sta mode
+       lda mode                 ; mode changed? swap in its saved position
        cmp lmode
        beq +
        ldx lmode
        lda offset
        sta offs,x
        ldx mode
        lda offs,x
        sta offset
        stx lmode
+       lda #$df                 ; + (bit 0) right, - (bit 3) left
        sta $dc00
        lda $dc01
        ora p1mask               ; (joystick 1 holds these lines: not keys)
        tax
        and #$01
        bne +
        lda offset
        cmp #250
        bcs +
        inc offset
+       txa
        and #$08
        bne +
        lda offset
        cmp #2
        bcc +
        dec offset               ; (offset stays >= 1)
+       jsr settail
        lda #$7f                 ; back arrow (bit 1), RUN/STOP (bit 7)
        sta $dc00
        lda $dc01
        ora p1mask               ; (joystick 1 holds these lines: not keys)
        and #$82
        cmp #$82
        bne quit
        lda #$ff
        sta $dc00
        rts

nmi     jmp nmidump              ; RESTORE: crash dump (DIAG)
quit    sei
        lda oldturbo
        cmp #$ff
        beq +
        sta $d031
+       lda #0
        sta $d01a
        sta $d418                ; silence
        lda #$37
        sta $01
        lda #$1b
        sta $d011
        lda #$ff
        sta $dc00
        jmp ($fffc)              ; reset the C64

; ------------------------------------------------------------------



; ------------------------------------------------------------------
; build DRAW for the measured period (2 dots per 2600 pixel)
build   lda cpl
        sta den
        lda #0
        sta den+1
        asl den
        rol den+1
        asl den
        rol den+1
        ; exactly 2 dots per 2600 pixel (den = cpl*4): every pixel the same width
        lda period
        sta a0
        lda period+1
        sta a1
        lda #0
        sta a2
        lda den
        sta d0
        lda den+1
        sta d1
        jsr divide
        lda a0
        sta base
        lda r0
        sta rem
        lda r1
        sta rem+1
        lda den+1
        lsr
        sta err+1
        lda den
        ror
        sta err
        lda #0
        sta ssum
        sta ssum+1
        lda #<DRAW
        sta eptr
        lda #>DRAW
        sta eptr+1
        lda #<IMG
        sta collo
        lda #>IMG
        sta colhi
        ldx #COLS
b_col   lda #$be                 ; LDX col,Y
        jsr emit
        lda collo
        jsr emit
        lda colhi
        jsr emit
        lda #$8e                 ; STX $D020
        jsr emitd020
        jsr nextint
        lda #$bd                 ; LDA NIB,X
        jsr emit
        lda #<NIB
        jsr emit
        lda #>NIB
        jsr emit
        lda #$8d                 ; STA $D020
        jsr emitd020
        jsr nextint
        lda collo
        clc
        adc #<COLSTEP
        sta collo
        lda colhi
        adc #>COLSTEP
        sta colhi
        dex
        bne b_col
        lda #$ea
        jsr emit
        lda #$a9
        jsr emit
        lda #BORDER
        jsr emit
        lda #$8d
        jsr emitd020
        lda period
        sec
        sbc ssum
        sta rr
        lda period+1
        sbc ssum+1
        sta rr+1
        lda rr
        sec
        sbc #40
        sta rr
        bcs +
        dec rr+1
+       lda rr
        and #7
        cmp #1
        bne +
        lda #9
+       sta rpad
        jsr emitpad
        lda #$60
        jsr emit
        lda rr
        sec
        sbc rpad
        sta rr
        lda rr+1
        sbc #0
        lsr
        ror rr
        lsr
        ror rr
        lsr
        ror rr
        lda rr
        sta tailsum
        sec
        sbc offset
        beq +
        bcs ++
+       lda #1
++      sta tail
        rts

nextint stx xsave
        clc
        lda err
        adc rem
        sta err
        lda err+1
        adc rem+1
        sta err+1
        ldy base
        lda err
        sec
        sbc den
        tax
        lda err+1
        sbc den+1
        bcc +
        sta err+1
        stx err
        iny
+       ldx xsave
        tya
        clc
        adc ssum
        sta ssum
        bcc +
        inc ssum+1
+       tya
        sec
        sbc #8
        jmp emitpad

emitpad sta padn
        lsr
        bcc ep2
        lda #$24
        jsr emit
        lda #$02
        jsr emit
        dec padn
        dec padn
        dec padn
ep2     lda padn
        lsr
        tay
        beq +
-       lda #$ea
        jsr emit
        dey
        bne -
+       rts

emitd020
        jsr emit
        lda #$20
        jsr emit
        lda #$d0
emit    sty ysave
        ldy #0
        sta (eptr),y
        inc eptr
        bne +
        inc eptr+1
+       ldy ysave
        rts


mainend
        !if mainend > $1000 { !error "main program too big" }

        * = $2180                ; DIAG helpers and text

; sn_ntsc: the SID frequency table is built for a PAL clock (985248 Hz).
; On NTSC (1022727 Hz) scale it by 0.9644 (1 - 1/32 - 1/256 - 1/2048),
; within 0.1% of the true 0.9634, so notes keep their pitch.
sn_ntsc lda cpl
        cmp #63
        beq +++
        lda #85                  ; NTSC: timer-mode picture position
        sta offset               ; (found centered on hardware)
        sta offs+2
        lda #MSGNTSC             ; status text higher (shorter NTSC frame)
        sta msgrow
        jsr sqntsc
        ldx #0
-       lda sn_fhi,x             ; v = hi:lo (result in a1:a0, original in so1:so0)
        sta a1
        sta so1
        lda sn_flo,x
        sta a0
        sta so0
        ldy #5                   ; t = v >> 5
        jsr sn_shr
        jsr sn_sub
        ldy #8                   ; t = v >> 8
        jsr sn_shr
        jsr sn_sub
        ldy #11
        jsr sn_shr
        jsr sn_sub
        inx
        bne -
+++     rts
sn_shr  lda so1                  ; d1:d0 = original v >> Y
        sta d1
        lda so0
        sta d0
-       lsr d1
        ror d0
        dey
        bne -
        rts
so0     !byte 0
so1     !byte 0
sn_sub  lda a0                   ; table entry = a - d (running result)
        sec
        sbc d0
        sta a0
        sta sn_flo,x
        lda a1
        sbc d1
        sta a1
        sta sn_fhi,x
        rts

; nmirow: dump rows 18-19 after RESTORE: where the CPU was and why
nmirow  lda nmif
        beq +
        ldx #18
        lda #<d_nmi
        ldy #>d_nmi
        jsr dtext
        ldx #19
        lda #<d_nmi2
        ldy #>d_nmi2
        jsr dtext
        ldx #0
-       lda crb,x                ; pc (hi, lo) p sp 01 vec(hi, lo) d019 d01a dc0d dc0e
        stx crx
        jsr dhex
        ldx crx
        inx
        cpx #11
        bne -
+       rts
d_nmi   !scr "restore:pc    p  sp 01 vec   19 1a 0d 0e", 0
d_nmi2  !scr "        ", 0
nmif    !byte 0
crx     !byte 0
crb                              ; (in this order: printed as a row)
crpch   !byte 0
crpcl   !byte 0
crp     !byte 0
crsp    !byte 0
cr01    !byte 0
crvh    !byte 0
crvl    !byte 0
cr19    !byte 0
cr1a    !byte 0
crdc    !byte 0
crce    !byte 0

; ---- sound: the 2600's two channels on SID voices 1 and 2 ---------------
; snd_write: a write to AUDC0/1 ($15/$16), AUDF0/1 ($17/$18) or AUDV0/1
; ($19/$1a): X = register, tval = value. Keeps Y.
snd_write
        cpx #$15
        bcc +
        cpx #$1b
        bcs +
        lda tval                 ; kept; played from the sound queue
        sta AUDS-$15,x
+       rts
; sn_upd: set SID voice X (0/1) from AUDC/AUDF/AUDV
sn_upd  stx snc
        lda snvb,x
        sta snvo
        lda AUDP+4,x             ; volume
        and #15
        sta snv
        lda AUDP,x               ; distortion
        and #15
        tay
        lda sn_wave,y
        sta snw
        beq sn_off
        lda snv
        beq sn_off
        lda sn_pw,y
        sta snp
        lda AUDP+2,x             ; frequency
        and #31
        clc
        adc sn_row,y
        tax
        ldy snvo
        lda sn_flo,x
        sta $d400,y
        lda sn_fhi,x
        sta $d401,y
        lda #0
        sta $d402,y
        lda snp
        sta $d403,y
        lda #0                   ; attack/decay fastest
        sta $d405,y
        lda snv                  ; sustain = volume, release fastest
        asl
        asl
        asl
        asl
        sta $d406,y
        ldx snc
        lda snv                  ; louder than before: restart the note
        cmp sn_lv,x              ; (a SID voice won't climb to a higher
        beq +                    ; sustain level on its own)
        bcc +
        lda snw
        sta $d404,y
+       lda snw
        ora #1
        sta $d404,y
        lda snv
        sta sn_lv,x
        rts
sn_off  ldy snvo                 ; silent: gate off
        lda snw
        and #$fe
        sta $d404,y
        ldx snc
        lda #0
        sta sn_lv,x
        rts
sn_init lda #0                   ; SID: all quiet, full master volume
        ldx #$18
-       sta $d400,x
        dex
        bpl -
        lda #$0f
        sta $d418
        jmp sqinit
AUDS    !fill 6, 0               ; AUDC0 AUDC1 AUDF0 AUDF1 AUDV0 AUDV1
snvb    !byte 0, 7
sn_lv   !byte 0, 0
snc     !byte 0
snvo    !byte 0
snv     !byte 0
snw     !byte 0
snp     !byte 0
sny     !byte 0

; kbdjoy: keyboard as the joystick: W A S D move, Space fires.
; Returns the same active-low bits as $dc00 (0 up, 1 down, 2 left,
; 3 right, 4 fire). Only one of joystick/keyboard is read at a time:
; joystick port 2 shares wires with the keyboard scan.
joy1    !byte $ff            ; port 1 as read (active low)
p1mask  !byte 0

kbdjoy  lda #$ff
        sta kj
        lda #$fd                 ; row 1: W (bit 1), A (bit 2), S (bit 5)
        sta $dc00
        lda $dc01
        ora p1mask               ; (joystick 1 holds these lines: not keys)
        tax
        and #$02
        bne +
        lda kj
        and #$fe                 ; up
        sta kj
+       txa
        and #$20
        bne +
        lda kj
        and #$fd                 ; down
        sta kj
+       txa
        and #$04
        bne +
        lda kj
        and #$fb                 ; left
        sta kj
+       lda #$fb                 ; row 2: D (bit 2)
        sta $dc00
        lda $dc01
        ora p1mask               ; (joystick 1 holds these lines: not keys)
        and #$04
        bne +
        lda kj
        and #$f7                 ; right
        sta kj
+       lda #$7f                 ; row 7: Space (bit 4)
        sta $dc00
        lda $dc01
        ora p1mask               ; (joystick 1 holds these lines: not keys)
        and #$10
        bne +
        lda kj
        and #$ef                 ; fire
        sta kj
+       lda kj
        rts
; f5tog: F5 (row 0 bit 6, in X) switches joystick / keyboard, once per press
f5tog   txa                      ; (returns the key bits in A again:
        and #$40                 ;  the caller tests them next)
        bne ++
        lda f5was
        bne +
        inc f5was
        lda ctrl
        eor #1
        sta ctrl
+       txa
        rts
++      lda #0
        sta f5was
        txa
        rts
kj      !byte $ff
f5was   !byte 0
ctrl    !byte 0

; settail: tail for mode 2 = tailsum - offset (at least 1); mode 1 uses 1
settail lda #1
        ldx mode
        beq ++
        lda tailsum
        sec
        sbc offset
        beq +
        bcs ++
+       lda #1
++      sta tailv
        rts



; pace: once per 2600 frame (VSYNC). Keeps the game at its real speed:
; waits when ahead of real time, skips the next frame's picture when behind
; (the game logic always runs; at least every 4th picture is drawn).
pace    jsr sqpush               ; this frame's sound settings -> queue
        jsr msgchk               ; status message (settings changed)
        lda #6                   ; C64 frame rate: PAL 50 (6), NTSC 60 (5)
        ldx cpl
        cpx #63
        beq +
        lda #5
+       sta gadd
        inc frames2
        bne +
        inc frames2+1
+       lda rskip                ; count pictures drawn
        bne +
        inc pics
        bne +
        inc pics+1
+       lda gclk                 ; this frame took GSUB units of game time
        clc                      ; (5 for a 60 Hz game, 6 for 50 Hz)
        adc #GSUB
        sta gclk
-       lda tclk                 ; d = real time - game time (signed)
        sec
        sbc gclk
        bmi -                    ; ahead of real time: wait
        cmp #40                  ; far behind (a pause): forget the debt
        bcc +
        lda tclk
        sec
        sbc #10
        sta gclk
        lda #10
+       cmp #GSUB                ; behind by a frame or more: skip a picture
        bcc pc_draw
        lda nskip
        cmp #3
        bcs pc_draw              ; ...but draw at least every 4th
        inc nskip
        lda #$80
        sta rskip
        jmp pace_r
pc_draw lda #0
        sta nskip
        lda rskip
        beq +
        lda #0
        sta rskip
        jsr zrecalc              ; drawing resumes: rebuild the state hash
+       jmp pace_r
tclk    !byte 0
gclk    !byte 0
gadd    !byte 6                  ; per C64 frame: 6 on PAL (50 Hz), 5 on NTSC
nskip   !byte 0
pics    !word 0




; showfps: dump row 1: 2600 frames per second = frames2 * 500 / rcount
; (tenths), measured with the C64's own frame interrupt (50 a second on PAL)
showpic lda pics                 ; row 2: pictures drawn per second
        sta fsrc
        lda pics+1
        sta fsrc+1
        ldx #2
        lda #<d_pic
        ldy #>d_pic
        jsr dtext
        jmp fps_go
showfps lda frames2              ; row 1: 2600 frames per second
        sta fsrc
        lda frames2+1
        sta fsrc+1
        ldx #1
        lda #<d_fps
        ldy #>d_fps
        jsr dtext
fps_go
        lda #0                   ; a = frames2 * 500 (24-bit)
        sta a0
        sta a1
        sta a2
        lda #<500
        sta fpn
        lda #>500
        sta fpn+1
-       lda a0
        clc
        adc fsrc
        sta a0
        lda a1
        adc fsrc+1
        sta a1
        lda a2
        adc #0
        sta a2
        bcc +
        jmp fps_no               ; too long a run to fit: skip
+
        lda fpn
        bne +
        dec fpn+1
+       dec fpn
        lda fpn
        ora fpn+1
        bne -
        lda rcount
        sta d0
        lda rcount+1
        sta d1
        ora d0
        bne +
        jmp fps_no
+       jsr divide               ; a0/a1 = tenths of a frame per second
        ldy #0                   ; decimal: hundreds, tens, ones . tenths
        sty fpd
-       lda a0                   ; >= 1000?
        sec
        sbc #<1000
        tax
        lda a1
        sbc #>1000
        bcc +
        sta a1
        stx a0
        inc fpd
        jmp -
+       ldx #0                   ; (1000s: ignored, speeds stay under 100)
-       lda a0                   ; >= 100?
        sec
        sbc #100
        tay
        lda a1
        sbc #0
        bcc +
        sta a1
        sty a0
        inx
        jmp -
+       stx fph
        ldx #0
        lda a0
-       cmp #10
        bcc +
        sbc #10
        inx
        jmp -
+       sta fpo                  ; tenths
        txa
        ldx fph
        ldy dcol
        pha
        lda hexsc,x              ; tens of fps
        sta (dsc),y
        iny
        pla
        tax
        lda hexsc,x              ; ones
        sta (dsc),y
        iny
        lda #46                  ; "."
        sta (dsc),y
        iny
        ldx fpo
        lda hexsc,x
        sta (dsc),y
        iny
        sty dcol
        ldx #<d_fps2             ; full speed: the game's own frame rate
        ldy #>d_fps2
        lda #GSUB
        cmp #6
        bne +
        ldx #<d_fps5
        ldy #>d_fps5
+       txa
        jmp dtext_c
fps_no  rts
dtext_c sta dsp                  ; text at the current column of this row
        sty dsp+1
        lda dsc
        clc
        adc dcol
        sta dsc
        bcc +
        inc dsc+1
+       ldy #0
-       lda (dsp),y
        beq +
        sta (dsc),y
        iny
        bne -
+       rts
fpn     !word 0
fsrc    !word 0
fpd     !byte 0
fph     !byte 0
fpo     !byte 0
d_fps   !scr "speed: ", 0
d_pic   !scr "pictures: ", 0
d_fps2  !scr "/s (60 = full)        ", 0
d_fps5  !scr "/s (50 = full)        ", 0

; calib2: run DRAW 128 times from raster line 20, count the raster lines it
; takes, and set period so DRAW's nominal length fits that measurement:
; period = dlen * 128 / lines  (dlen = DRAW's nominal cycles + call overhead)
calib2  lda ssum
        clc
        adc rpad
        sta a0
        lda ssum+1
        adc #0
        sta a1
        lda a0
        clc
        adc #36                  ; jsr/rts, end writes, loop overhead
        sta a0
        bcc +
        inc a1
+       lda #0
        sta a2
        ldx #7                   ; * 128
-       asl a0
        rol a1
        rol a2
        dex
        bne -
-       jsr rdl                  ; start on line 20, not 276 (no wrap)
        cmp #20
        bne -
        bit $d011
        bmi -
        ldx #128
-       txa
        pha
        ldy #0
        jsr DRAW
        pla
        tax
        dex
        bne -
        jsr rdl
        sec
        sbc #20
        beq +                    ; nonsense: keep the old period
        sta d0
        lda #0
        sta d1
        jsr divide
        lda a1                   ; sanity: 2048..8191
        cmp #8
        bcc +
        cmp #$20
        bcs +
        lda a0
        sta period
        lda a1
        sta period+1
+       rts

; tune: count lines whose catch phase differs from the line before; if the
; phase keeps walking, try the next fine delay (the clocks drift, so keep checking)
tune    ldx #0                   ; count lines caught at a different point
        ldy #1                   ; than the line before
-       lda WAITK,y
        cmp WAITK-1,y
        beq +
        inx
+       iny
        cpy #LINES
        bne -
        stx wchg
        lda mode                 ; timer mode: the catch point is random per
        cmp #2                   ; line (interrupt entry), nothing to tune
        bne +
        rts
+       lda tstate
        cmp #6
        bcs tn_lock
        tax                      ; scanning: score this setting, try the next
        lda wchg
        sta tscore,x
        inx
        cpx #6
        bcc tn_set
        ldx #0                   ; all six tried: keep the best
        ldy #1
-       lda tscore,y
        cmp tscore,x
        bcs +
        tya
        tax
+       iny
        cpy #6
        bne -
        lda #6
        sta tstate
        lda #0
        sta tbad
        jmp tn_fx
tn_set  stx tstate
tn_fx   stx fine
        lda ftab_lo,x
        sta fvec
        lda ftab_hi,x
        sta fvec+1
        rts
tn_lock lda wchg                 ; locked: rescan only after ~1 s of trouble
        cmp #24
        bcc +
        inc tbad
        lda tbad
        cmp #50
        bcc ++
        lda #0
        sta tstate
        tax
        inc ftries
        jmp tn_fx
+       lda #0
        sta tbad
++      rts
tstate  !byte 0
tbad    !byte 0
tscore  !fill 6, 0
ftab_lo !byte <f0, <f1, <f2, <f3, <f4, <f5
ftab_hi !byte >f0, >f1, >f2, >f3, >f4, >f5


; fine delay stubs (entered through fvec; each returns to lineC)
f0      nop
        jmp (fret)
f1      bit $02
        jmp (fret)
f2      bit fvec
        jmp (fret)
f3      nop
        bit $02
        jmp (fret)
f4      nop
        bit fvec
        jmp (fret)
f5      bit $02
        bit fvec
        jmp (fret)


; ---- DIAG screen helpers (screen at $0400, before the display goes off)
; dtext: X = row, A/Y = address of a 0-terminated !scr string, column 0
dtext   sta dsp
        sty dsp+1
        lda rowlo,x
        sta dsc
        lda rowhi,x
        sta dsc+1
        ldy #0
-       lda (dsp),y
        beq +
        sta (dsc),y
        iny
        bne -
+       sty dcol
        rts
; dhex: A as two hex digits after the last text (dsc + dcol)
dhex    pha
        lsr
        lsr
        lsr
        lsr
        tax
        lda hexsc,x
        ldy dcol
        sta (dsc),y
        pla
        and #$0f
        tax
        lda hexsc,x
        iny
        sta (dsc),y
        iny
        iny
        sty dcol
        rts
rowlo
!for .r, 0, 24 {
        !byte <($0400 + .r * 40)
}
rowhi
!for .r, 0, 24 {
        !byte >($0400 + .r * 40)
}
dsp     = $f7
dsc     = $f9
dcol    !byte 0
aliashi !byte $80, $90, $a0, $c0, $40
m_alive !scr "alive (count, $01): ", 0
m_alive2 !scr "alive test finished", 0
m_nmi   !scr "nmi count: ", 0
m_irq   !scr "irq/brk count, last p: ", 0
acnt    !byte 0, 0, 0
ncnt    !byte 0
icnt    !byte 0
dsave   !byte 0, 0, 0
; nmidiag / irqdiag: count and print, then return
nmidiag pha
        txa
        pha
        tya
        pha
        inc ncnt
        jsr savedsp
        ldx #16
        lda #<m_nmi
        ldy #>m_nmi
        jsr dtext
        lda ncnt
        jsr dhex
        jsr restdsp
        pla
        tay
        pla
        tax
        pla
        rti
irqdiag pha
        txa
        pha
        tya
        pha
        inc icnt
        jsr savedsp
        ldx #17
        lda #<m_irq
        ldy #>m_irq
        jsr dtext
        lda icnt
        jsr dhex
        tsx
        lda $0104,x              ; pushed P (B flag $10 = BRK)
        jsr dhex
        jsr restdsp
        lda $dc0d                ; acknowledge CIA1 / VIC in case
        lda #$ff
        sta $d019
        pla
        tay
        pla
        tax
        pla
        rti
savedsp lda dcol
        sta dsave
        lda dsc
        sta dsave+1
        lda dsc+1
        sta dsave+2
        rts
restdsp lda dsave
        sta dcol
        lda dsave+1
        sta dsc
        lda dsave+2
        sta dsc+1
        rts
m_tyes  !scr "turbo: yes, line length (cycles): ", 0
m_tno   !scr "turbo: no (test mode, no picture)", 0
m_tl    !scr "$d031 at start (twice): ", 0
; dumpr: F7 in a game - the diagnostics screen over the game's screen-area
; buffers ($0400-$07ff, saved first), until F7 is pressed again; then the
; buffers come back and every line is drawn again
dumpr   lda $d011
        sta dsv
        lda $d018
        sta dsv+1
        lda $d020
        sta dsv+2
        lda $d021
        sta dsv+3
        lda #$90                 ; save: C64 -> keep
        jsr dscr
        jsr dump
-       jsr dkey                 ; F7 up, down, up
        beq -
-       jsr dkey
        bne -
-       jsr dkey
        beq -
        lda #$91                 ; restore
        jsr dscr
        ldx #191                 ; the line fingerprints no longer match:
-       lda HS0,x                ; every line is drawn again
        eor #$ff
        sta HS0,x
        dex
        cpx #$ff
        bne -
        lda dsv
        sta $d011
        lda dsv+1
        sta $d018
        lda dsv+2
        sta $d020
        lda dsv+3
        sta $d021
        rts
dkey    lda #$fe                 ; Z set while F7 is down
        sta $dc00
        lda $dc01
        and #$08
        rts
; dscr: A = $90 save $0400-$07ff, $91 restore (REU when the game has one,
; (the REU at $070000)
dscr    ldx #0                   ; (single-bank games too: the picture now
        stx $df02                ; fills $8000-$cfff; without an REU, F7's
        stx $df04                ; way back can't restore the screen area)
        stx $df05
        stx $df07
        stx $df0a
        ldx #$04
        stx $df03
        stx $df08
        ldx #$07                 ; REU $070000
        stx $df06
        sta $df01
        rts
dsv     !fill 4, 0

; dump: F7 - stop, screen on, print the game's state
dump    sei
        lda #$1b
        sta $d011
        lda #0
        sta $d020
        lda #6
        sta $d021
        lda #$14                 ; screen $0400, charset ROM
        sta $d018
        ldx #0
-       lda #1
        sta $d800,x
        sta $d900,x
        sta $da00,x
        sta $db00,x
        lda #$20
        sta $0400,x
        sta $0500,x
        sta $0600,x
        sta $0700,x
        inx
        bne -
        ldx #1
        lda #<d_t1
        ldy #>d_t1
        jsr dtext
        ldx #3
        lda #<d_fr
        ldy #>d_fr
        jsr dtext
        lda frames2+1
        jsr dhex
        dec dcol
        lda frames2
        jsr dhex
        jsr showfps
        jsr showpic
        ldx #4
        lda #<d_ln
        ldy #>d_ln
        jsr dtext
        lda line+2
        jsr dhex
        dec dcol
        lda line+1
        jsr dhex
        dec dcol
        lda line
        jsr dhex
        lda pos
        jsr dhex
        ldx #5
        lda #<d_fl
        ldy #>d_fl
        jsr dtext
        lda fline+1
        jsr dhex
        dec dcol
        lda fline
        jsr dhex
        lda evn
        jsr dhex
        ldx #6
        lda #<d_pc
        ldy #>d_pc
        jsr dtext
        lda lastpc+1
        jsr dhex
        dec dcol
        lda lastpc
        jsr dhex
        lda #>rt_trap
        jsr dhex
        dec dcol
        lda #<rt_trap
        jsr dhex
        lda rhi
        jsr dhex
        dec dcol
        lda rlo
        jsr dhex
        ldx #7
        lda #<d_gr
        ldy #>d_gr
        jsr dtext
        lda #>game_reset
        jsr dhex
        dec dcol
        lda #<game_reset
        jsr dhex
        lda #>codeend
        jsr dhex
        dec dcol
        lda #<codeend
        jsr dhex
        ; count nonzero picture bytes
        lda #0
        sta nzc
        sta nzc+1
        sta eptr
        lda #>IMG
        sta eptr+1
        ldy #0
--      lda (eptr),y
        beq +
        inc nzc
        bne +
        inc nzc+1
+       iny
        bne --
        inc eptr+1
        lda eptr+1
        cmp #>IMGEND
        bne --
        ldx #8
        lda #<d_nz
        ldy #>d_nz
        jsr dtext
        lda nzc+1
        jsr dhex
        dec dcol
        lda nzc
        jsr dhex
        ldx #9
        lda #<d_tu
        ldy #>d_tu
        jsr dtext
        lda period+1
        jsr dhex
        dec dcol
        lda period
        jsr dhex
        lda tail
        jsr dhex
        lda swcha
        jsr dhex
        lda swchb
        jsr dhex
        ldx #10
        lda #<d_ir
        ldy #>d_ir
        jsr dtext
        lda rcount+1
        jsr dhex
        dec dcol
        lda rcount
        jsr dhex
        lda spur+1
        jsr dhex
        dec dcol
        lda spur
        jsr dhex
        ldx #11
        lda #<d_ir2
        ldy #>d_ir2
        jsr dtext
        lda sv19
        jsr dhex
        lda svdc
        jsr dhex
        lda svdd
        jsr dhex
        lda $d01a
        jsr dhex
        lda $d012
        jsr dhex
        ldx #12
        lda #<d_ex
        ldy #>d_ex
        jsr dtext
        lda enh
        and #$80
        jsr dhex
        dec dcol
        lda enl
        jsr dhex
        lda exh
        and #$80
        jsr dhex
        dec dcol
        lda exl
        jsr dhex
        lda ex19
        jsr dhex
        ldx #13
        lda #<d_mo
        ldy #>d_mo
        jsr dtext
        lda mode
        jsr dhex
        lda offset
        jsr dhex
        lda tail
        jsr dhex
        lda tailv
        jsr dhex
        ldx #15                  ; DIAG 21: fine delay, phase changes, tries
        lda #<d_w
        ldy #>d_w
        jsr dtext
        lda fine
        jsr dhex
        lda wchg
        jsr dhex
        lda ftries
        jsr dhex
        lda #100                 ; phase of lines 100-123
        sta wline
        ldx #16
        jsr wrow
        jmp nmirow               ; (returns)
wrow    lda #<d_l
        ldy #>d_l
        jsr dtext
        lda #24
        sta wcnt
-       ldx wline
        lda WAITK,x
        tax
        lda hexsc,x
        ldy dcol
        sta (dsc),y
        iny
        sty dcol
        inc wline
        dec wcnt
        bne -
        rts
wline   !byte 0
wcnt    !byte 0
d_w     !scr "fine, phase changes, tries: ", 0
d_l     !scr "phase l100: ", 0
d_mo    !scr "mode, offset, tail, tail now: ", 0
d_ex    !scr "irq in/out line, d019 at out: ", 0
d_ir    !scr "raster irqs, other irqs: ", 0
d_ir2   !scr "d019 dc0d dd0d d01a d012: ", 0
d_t1    !scr "debug dump (f7) - photo please", 0
d_fr    !scr "2600 frames done: ", 0
d_ln    !scr "line, cycle:      ", 0
d_fl    !scr "frame line, writes: ", 0
d_pc    !scr "game pc, trap, rts: ", 0
d_gr    !scr "game code from/to: ", 0
d_nz    !scr "picture bytes set: ", 0
d_tu    !scr "period, tail, swa, swb: ", 0
nzc     !word 0
m_w1    !scr "writing $8010...", 0
m_w2    !scr "ok, read back: ", 0
m_w3    !scr "other pages changed: ", 0
m_w4    !scr "write test done", 0
m_mir   !scr "mirror test (o=ok, m=mirror): ", 0
m_clr   !scr "clearing page/byte: ", 0
mi      !byte 0
curb    !byte 0
mres    !byte 0

hexsc   !byte $30,$31,$32,$33,$34,$35,$36,$37,$38,$39,$01,$02,$03,$04,$05,$06
; calib: period = turbo cycles per raster line (from render test 3)
calib   lda #30
        sta tgt
        jsr search
        lda lo
        sta na
        lda lo+1
        sta na+1
        lda #130
        sta tgt
        jsr search
        lda lo
        sec
        sbc na
        sta a0
        lda lo+1
        sbc na+1
        sta a1
        lda #0
        sta a2
        asl a0
        rol a1
        rol a2
        lda a0
        clc
        adc #12
        sta a0
        bcc +
        inc a1
        bne +
        inc a2
+       lda #25
        sta d0
        lda #0
        sta d1
        jsr divide
        lda a0
        sta period
        lda a1
        sta period+1
        rts

search  lda #1
        sta lo
        lda #0
        sta lo+1
        lda #<65000
        sta hi
        lda #>65000
        sta hi+1
sloop   lda lo
        cmp hi
        lda lo+1
        sbc hi+1
        bcs sdone
        clc
        lda lo
        adc hi
        sta mid
        lda lo+1
        adc hi+1
        ror
        sta mid+1
        ror mid
        jsr test
        cmp tgt
        bcc +
        lda mid
        sta hi
        lda mid+1
        sta hi+1
        jmp sloop
+       lda mid
        clc
        adc #1
        sta lo
        lda mid+1
        adc #0
        sta lo+1
        jmp sloop
sdone   rts

; ctext: X = row, A/Y = address of a 0-terminated !scr string, centered
ctext   sta dsp
        sty dsp+1
        ldy #0
-       lda (dsp),y
        beq +
        iny
        bne -
+       sty dcol
        lda #40
        sec
        sbc dcol
        lsr
        clc
        adc rowlo,x
        sta dsc
        lda rowhi,x
        adc #0
        sta dsc+1
        ldy #0
-       lda (dsp),y
        beq +
        sta (dsc),y
        iny
        bne -
+       lda dsc+1                ; color RAM: white (the screen clear may
        clc                      ; fill it with the background color)
        adc #$d4
        sta dsc+1
        lda #1
-       dey
        bmi +
        sta (dsc),y
        jmp -
+       rts
t_load  !scr "loading", 0

        !source "title.asm"      ; t_game: name and region (from build.sh)

diagend
        !if diagend > WAITK { !error "diag code runs into WAITK (the per-line phase table)" }
        !if cpl > $2100 { !error "vars moved" }

; ------------------------------------------------------------------
        * = $1000
        !binary "game.rom"
        * = $3000
        !source "runtime.asm"
        !source "render.asm"
        !source "status.asm"
!ifdef BANKED {
        !source "interp.asm"
        !source "interp_tab.asm"
}
gamebeg                          ; from here to codeend: this game's own code and data
        !source "game.asm"
!ifdef BANKED {
        !source "banks.asm"
ITAIL   = $0380                  ; stub area of the resident banks (128,
                                 ; copied there at start-up)
RESMAIN !binary "resmain.bin"    ; resident banks that didn't fit at $d000
}
codeend
        !if codeend > IMG { !error "game code too big" }

!ifdef BANKED {
        ; above the picture, up to the I/O area: the converted screen bank
        ; in use (copied from the REU)
OVL     = IMGEND
OVLEND  = $d000
}
!ifdef BANKED {
        * = REUTMP
        !source "reuinit.asm"    ; start-up only: runs from here (below
                                 ; BASIC's ROM), then the picture overwrites it
        !if * > $a000 { !error "start-up code under BASIC" }
TAILTMP !binary "tail.bin"       ; -> ITAIL
RESIOLZ !binary "resio.lz"       ; resident banks for $d000, packed
REULZ   !binary "reu.lz"         ; window banks, packed
tmpend
        !if * > $d000 { !error "window banks too big for the file" }  ; (the picture and OVL are free until start-up is done)
} else {
        * = ROMTMP
        !binary "game.rom"
}
        * = TABTMP
        !pseudopc $e800 {
        !source "render_tab.asm"
        !source "sound_tab.asm"
; (code that runs only after the start-up copy can live here too)
divide  lda #0
        sta r0
        sta r1
        ldx #24
-       asl a0
        rol a1
        rol a2
        rol r0
        rol r1
        lda r0
        sec
        sbc d0
        tay
        lda r1
        sbc d1
        bcc +
        sta r1
        sty r0
        inc a0
+       dex
        bne -
        rts

makenib ldx #0
-       txa
        lsr
        lsr
        lsr
        lsr
        sta NIB,x
        inx
        bne -
        rts

; nmidump (RESTORE): note the machine state, then show the dump. Works
; even when ordinary interrupts are dead (NMI can't be switched off).
nmidump pha
        txa
        pha
        tya
        pha
        lda $01
        sta cr01
        lda #$35
        sta $01
        tsx
        stx crsp
        lda $0104,x              ; P, PCL, PCH pushed by the NMI
        sta crp
        lda $0105,x
        sta crpcl
        lda $0106,x
        sta crpch
        lda $fffe
        sta crvl
        lda $ffff
        sta crvh
        lda $d019
        sta cr19
        lda $d01a
        sta cr1a
        lda $dc0d
        sta crdc
        lda $dc0e
        sta crce
        inc nmif
        jsr dump                 ; a crash: stay on the screen
-       jmp -
tabend
        }
        !if tabend > $f000 { !error "renderer tables too big" }
