; C64U 2600 LOADER - single-game test build
; by Chris Kewl
;
; Memory on the C64U while a game runs ($01 = $35: RAM everywhere but I/O):
;   $0002-$007f runtime + renderer variables, $0080-$00ff 2600 RAM
;   $0200-$07ff renderer buffers          $0810-$0fff this program
;   $1000-$1fff 2600 ROM (mirror)         $2000-$20ff nibble table, $2100+ variables
;   $3000-$7fff runtime, renderer, game   $e000-$efff line-drawing code (built at start)
;   $8000-$cfff picture: 80 columns x 192 rows (2 pixels per byte), one
;               page each (rows 192-207: status text)
; 8K and 16K games (MULTI, with BANKED; tools/multi.py): the banks' images at $1000, $f000, $d000
;   (RAM under I/O) and $7000; native code of all banks after the engine and at OVL.
; Bank-switched games: $2100-$2fff the converted screen bank (OVL),
;   $e000-$e6ff helpers (resident.asm), $e700 WAITK, and DRAW in the free
;   ends of the picture pages ($80d0-$80ff, $81d0-..., chained with JMPs);
;   the F7 screen's code waits in the REU.
;   $f000-$ffff 2600 ROM (vectors patched)
; The 2600 ROM for $f000 travels in the file at $9000 and is moved at start.
;
; Keys: joystick in port 2, F1 = game reset, F3 = game select,
;       <- or RUN/STOP+RESTORE = quit (resets the C64).

        !cpu 6502
        !to "game.prg", cbm
        !source "renderzp.asm"   ; (first: zero page wherever it is used)
!ifdef COLL {
!ifndef BANKED {
CXALL   = 1                      ; every collision (render.asm)
}
!ifdef MULTI {
CXALL   = 1
}
}
IMG     = $8000          ; picture: 80 columns, a page apart (COLSTEP)
; Columns a whole page apart: the line code reads each column with
; LDX abs,Y, which takes a cycle more when the read crosses a page. With
; columns closer together some columns cross from some row on, so lower
; lines took longer and the picture's right edge slanted.
COLSTEP = 256            ; rows 0-191 picture, up to 207 status text
IMGEND  = IMG + 80 * COLSTEP
!ifdef BANKED {
; Bank-switched games need the room for their screen bank (OVL), so the
; line-drawing code goes in the free ends of the picture pages ($xxd0-$xxff,
; chained with JMPs) and the helpers that ran at $2180 run at $e000.
DRAW    = IMG + $d0      ; built at start, in pieces
HOLE    = $d0            ; first free byte of each picture page
WAITK   = $e700          ; per line: which check saw the raster change (phase)
RESRUN  = $e000          ; resident helpers (resident.asm), copied at start-up
OVL     = $2100          ; the converted screen bank in use (from the REU)
OVLEND  = $3000
F7REU   = $072000        ; the F7 screen's code (diag.asm), kept in the REU
OVLREU  = $071000        ; the screen bank, while F7 shows
} else {
DRAW    = $e000          ; built at start; runs with the KERNAL switched out
WAITK   = $2f00          ; per line: which check saw the raster change (phase)
}
NIB     = $2000
OVREU   = $074000        ; the overlay (ovl.asm: viewer, screenshots), from start-up
OVRUN   = $0400          ; where it runs (the renderer's buffers, saved)
!ifdef BANKED {                  ; 32K F4 game: start-up copies in the file
TABTMP  = $8000          ; renderer tables
REUTMP  = $8800          ; start-up code, packed banks (REU, $d000), stubs
} else {
ROMTMP  = $9000
TABTMP  = $a000          ; renderer tables, stored after the ROM copy
}
; the loader (c64u-2600.prg) keeps itself ($0800-$cfff) in the REU at
; LDRREU while a game runs; REU LDRFLAG holds "C26" when it started this
; game (the game clears it at start), and LDRWARM takes it back to its list
LDRREU  = $d80800
LDRFLAG = $d80000
LDRWARM = $0810
TOP     = 56
LINES   = 192
BORDER  = 0
COLS    = 80
TESTFRAMES = 40          ; VICE test mode stops after this many frames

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
        jsr ldrchk               ; from the loader: its title card stays
        bne +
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
+
!ifdef BANKED {
        jsr reuinit              ; window banks -> REU (stops here without one)
}
        lda ldrsk                ; let the title be read (the loader's: it was)
        bne +
        jsr wait1s
+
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
!ifdef BANKED {
        ldx #0                   ; resident helpers -> $e000
-
!for .p, 0, 6 {                  ; ($e000-$e6ff)
        lda resimg + .p * 256, x
        sta RESRUN + .p * 256, x
}
        inx
        bne -
}
        lda #$35                 ; RAM under BASIC and KERNAL, I/O on
        sta $01
!ifdef BANKED {
        ldx #32                  ; F7 code -> REU (the screen bank's area
        jsr f7dma                ; is free for the game from here on)
} else {
        ldx #8                   ; the overlay (viewer, screenshots) -> REU
        jsr f7dma                ; (bank-switched games: reuinit)
}
        jsr ldrflag              ; started by the loader?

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
        jmp gm_go                ; (status.asm: the game, or the viewer)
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

; input: joysticks and keys -> 2600 inputs. Keyboard mode (F5): W A S D +
; Space for player 1, O K L ; + RIGHT SHIFT for player 2 (with port 1).
; F1 reset, F3 select; C= F7 diagnostics; F8 (SHIFT F7), <- or RUN/STOP
; back (to the loader when it started the game); C= 1 / C= 2 line mode,
; C= + / C= - picture position.
input   lda #$ff                 ; joystick port 1: the 2600's right controller
        sta $dc00
        lda $dc01
        sta joy1
        eor #$ff
        and #$1f
        sta p1mask               ; lines it holds low read as keys in every row
        lda ctrl                 ; 0 joystick port 2, 1 keyboard (F5)
        beq +
        jsr kbdjoy
        pha
        lda joy1                 ; player 2's keys join port 1
        and kj2
        sta joy1
        pla
        jmp ++
+       lda #$ff
        sta $dc00
        lda $dc00
        ldx pswap                ; CONFIG: the joysticks the other way round
        beq ++
        ldx joy1
        sta joy1
        txa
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
        lda joy1
        and #$10
        beq +
        lda #$80
+       sta inpt5
        lda joy
        and #$10
        beq +
        lda #$80
+       sta inpt4
        lda #$fe                 ; F1 (bit 4) reset, F3 (bit 5) select, F7 (bit 3)
        sta $dc00
        lda $dc01
        ora p1mask               ; (joystick 1 holds these lines: not keys)
        tax
        jsr f5tog
        and #$08
        bne +
        jsr f7key                ; C= F7 diagnostics, F8 back (no return)
        ldx #$ff
+
        lda swbase               ; (CONFIG: TV, difficulties)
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
        lda #$7f                 ; row 7: 1 (bit 0), <- (1), 2 (3), C= (5), RUN/STOP (7)
        sta $dc00
        lda $dc01
        ora p1mask               ; (joystick 1 holds these lines: not keys)
        tax
        and #$82                 ; <- or RUN/STOP: back
        cmp #$82
        beq +
        jmp quit
+       txa
        and #$20                 ; the tuning keys only with C=
        bne tn_none
        txa
        and #$01
        bne +
        lda #0
        sta mode
+       txa
        and #$08
        bne +
        lda #2
        sta mode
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
        bne tn_none
        lda offset
        cmp #2
        bcc tn_none
        dec offset               ; (offset stays >= 1)
tn_none lda mode                 ; mode changed? swap in its saved position
        cmp lmode
        beq +
        ldx lmode
        lda offset
        sta offs,x
        ldx mode
        lda offs,x
        sta offset
        stx lmode
+       jsr settail
        lda #$ff
        sta $dc00
        rts

nmi     jmp nmidump              ; RESTORE: crash dump (DIAG)

; ------------------------------------------------------------------



; ------------------------------------------------------------------
!ifdef BANKED {
        !source "boot.asm"       ; (start-up only; draw.asm: at OVL)
} else {
        !source "draw.asm"
}


mainend
!ifdef BANKED {
        !source "vars.asm"       ; (single-bank games: at $2100)
}
        !if * > $1000 { !error "main program and its variables too big" }

!ifdef BANKED {
        * = OVL                  ; (free until the game first needs its screen bank)
f7img                            ; F7 screen: stored in the REU at start-up,
        !source "diag.asm"       ; brought back here while it shows
f7end
        !source "bootmsg.asm"    ; start-up only
        !source "draw.asm"
resimg                           ; resident helpers, copied to $e000 at start-up
        !pseudopc RESRUN {
        !source "resident.asm"
resend
        }
        !if * > OVLEND { !error "start-up code and helpers don't fit the screen-bank area" }
        !if resend > WAITK { !error "resident helpers run into WAITK" }
} else {
        * = $2100
        !source "vars.asm"
        !source "resident.asm"
        !source "diag.asm"
        !source "boot.asm"
        !source "bootmsg.asm"
        !source "vtrack.asm"
diagend
        !if diagend > WAITK { !error "diag code runs into WAITK (the per-line phase table)" }
}

; ------------------------------------------------------------------
        * = $1000
        !binary "game.rom"
        * = $3000
        !source "runtime.asm"
        !source "render.asm"
        !source "status.asm"
!ifndef BANKED {
!ifdef COLL {
        !source "cxline.asm"     ; collisions in a skipped picture (bank-switched: resident.asm)
}
}
!ifdef BANKED {
        !source "interp.asm"
        !source "interp_tab.asm"
!ifdef MULTI {
        !source "native.asm"
!ifdef COLL {
        !source "cxline.asm"     ; (with every collision: no room in resident.asm)
}
}
}
gamebeg                          ; from here to codeend: this game's own code and data
        !source "game.asm"
!ifdef MULTI {
        !binary "nat.bin"        ; (tools/multi.py)
} else {
!ifdef BANKED {
        !source "banks.asm"
ITAIL   = $0380                  ; stub area of the resident banks (128,
                                 ; copied there at start-up)
RESMAIN !binary "resmain.bin"    ; resident banks that didn't fit at $d000
}
}
codeend
        !if codeend > IMG { !error "game code too big" }

!ifdef BANKED {
        * = REUTMP
        !source "reuinit.asm"    ; start-up only: runs from here (below
                                 ; BASIC's ROM), then the picture overwrites it
        !if * > $a000 { !error "start-up code under BASIC" }
OVIMG                            ; the overlay: -> REU at start-up
        !pseudopc OVRUN {
        !source "ovl.asm"
ovend
        }
        !if ovend > $0800 { !error "overlay too big" }
TAILTMP
!ifndef MULTI {
        !binary "tail.bin"       ; -> ITAIL
}
RESIOLZ !binary "resio.lz"       ; resident banks for $d000, packed
REULZ   !binary "reu.lz"         ; window banks, packed
tmpend
        !if * > $d000 { !error "window banks too big for the file" }  ; (the picture and OVL are free until start-up is done)
} else {
        * = ROMTMP
        !binary "game.rom"
        * = TABTMP + $800
OVIMG                            ; the overlay: -> REU at start-up
        !pseudopc OVRUN {
        !source "ovl.asm"
ovend
        }
        !if ovend > $0800 { !error "overlay too big" }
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
!ifdef BANKED {
        jsr f7in                 ; (bank-switched games: the F7 code is in the REU)
}
        jsr dump                 ; a crash: stay on the screen
-       jmp -
tabend
        }
        !if tabend > $f000 { !error "renderer tables too big" }
!ifdef BANKED {
!ifdef COLL {
        !if resend > CXLN { !error "resident helpers run into CXLN at $e640" }
}
}
