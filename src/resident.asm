; C64U 2600 LOADER - helpers the game needs while it runs (sound, input,
; frame pacing, line tuning, the F7 entry). Bank-switched games: they run
; at $e000 (copied there at start-up); single-bank games: in place.
; by Chris Kewl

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

kbdjoy  lda #$ff                 ; A = player 1 (port 2 bits), kj2 = player 2
        sta kj
        sta kj2
        ldx #9
-       lda kcol,x
        sta $dc00
        lda $dc01
        ora p1mask               ; (joystick 1 holds these lines: not keys)
        and kbit,x
        bne ++
        lda kres,x
        cpx #5
        bcs +
        and kj
        sta kj
        jmp ++
+       and kj2
        sta kj2
++      dex
        bpl -
        lda kj
        rts
;             W    S    A    D    Space  O    L    K    ;    RSHIFT
kcol    !byte $fd, $fd, $fd, $fb, $7f,   $ef, $df, $ef, $bf, $bf
kbit    !byte $02, $20, $04, $04, $10,   $40, $04, $20, $04, $10
kres    !byte $fe, $fd, $fb, $f7, $ef,   $fe, $fd, $fb, $f7, $ef
kj2     !byte $ff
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
        cmp #1
        bcs pc_draw              ; ...but draw at least every 2nd (a skipped
                                 ; picture saves only ~10%: drawing more is
                                 ; much smoother for a little game speed)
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


; dumpr: F7 in a game - the diagnostics screen over the game's screen-area
; buffers ($0400-$07ff, saved first), until F7 is pressed again; then the
; buffers come back and every line is drawn again
dumpr   ldx #5                   ; the F7 screen's pointers ($f7-$fc) are
-       lda $f7,x                ; 2600 RAM (often the game's stack): keep it
        sta zpsv,x
        dex
        bpl -
        lda $d011
        sta dsv
        lda $d018
        sta dsv+1
        lda $d020
        sta dsv+2
        lda $d021
        sta dsv+3
        lda #$90                 ; save: C64 -> keep
        jsr dscr
!ifdef BANKED {
        jsr f7in                 ; the F7 code in over the screen bank
}
        jsr dump
-       jsr dkey                 ; F7 up, down, up
        beq -
-       jsr dkey
        bne -
-       jsr dkey
        beq -
!ifdef BANKED {
        jsr f7out                ; the screen bank back
}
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
        ldx #5
-       lda zpsv,x
        sta $f7,x
        dex
        bpl -
        rts
zpsv    !fill 6, 0

; f7key: F7 is down. With C=: the diagnostics; with a SHIFT (F8): back;
; alone: a screenshot (msgchk takes it, once a press).
f7key   lda #$7f                 ; C= (row 7 bit 5)
        sta $dc00
        lda $dc01
        ora p1mask
        and #$20
        bne +
        jmp dumpr
+       lda #$fd                 ; left SHIFT (row 1 bit 7)
        sta $dc00
        lda $dc01
        ora p1mask
        and #$80
        beq quit
        lda #$bf                 ; right SHIFT (row 6 bit 4)
        sta $dc00
        lda $dc01
        ora p1mask
        and #$10
        beq quit
        lda f7dn                 ; (down a moment ago: the same press)
        bne +
        inc shotreq
+       lda #4
        sta f7dn
        rts

; quit: back to the loader when it started the game (it waits in the REU,
; LDRREU), else reset the C64
quit    sei
        lda oldturbo
        cmp #$ff
        beq +
        sta $d031
+       lda #0
        sta $d01a
        sta $d418                ; silence
        sta $d015
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda #$ff
        sta $d019
        sta $dc00
        lda fromldr
        cmp #"C"
        bne ++
        lda fromldr+1
        cmp #"2"
        bne ++
        lda fromldr+2
        cmp #"6"
        beq +
++
        lda #$37
        sta $01
        lda #$1b
        sta $d011
        jmp ($fffc)              ; reset the C64
+       lda #$0b                 ; (screen off until the loader draws)
        sta $d011
        ldx #qstubend - qstub - 1
-       lda qstub,x              ; the last step runs at $0334: the copy
        sta $0334,x              ; replaces this program
        dex
        bpl -
        lda #<($0334 + qrti - qstub)
        sta $fffa                ; RESTORE: nothing
        lda #>($0334 + qrti - qstub)
        sta $fffb
        ldx #6
-       lda qregs,x
        sta $df02,x
        dex
        bpl -
        lda #0
        sta $df0a
        lda #$91                 ; REU -> C64, now
        jmp $0334
qstub   sta $df01
        jmp LDRWARM
qrti    rti
qstubend
qregs   !byte <$0800, >$0800, <LDRREU, >LDRREU, ^LDRREU, <($d000 - $0800), >($d000 - $0800)
fromldr !byte 0, 0, 0, 0, 0      ; "C26": the loader started this game; then
                                 ; its CONFIG: SWCHB (TV, difficulties), ports swapped;
        !byte 0, 0, 0            ; then pictures to view (F5 SHOTS: no game), screenshots
                                 ; taken, the game's own pictures among them

; ldrflag (start-up): REU LDRFLAG -> fromldr, then clear it there (no REU:
; nothing happens, fromldr stays 0)
ldrflag ldx #0
        jsr lfdma
        lda fromldr              ; from the loader: its CONFIG
        cmp #"C"
        bne +
        lda fromldr+3
        ora #$03                 ; (RESET and SELECT up)
        sta swbase
        lda fromldr+4
        and #1
        sta pswap
+       ldx #7
lfdma   ldy #0
-       lda lft,x
        sta $df02,y
        inx
        iny
        cpy #7
        bne -
        lda #0
        sta $df0a
        lda lft,x
        sta $df01
        rts
lft     !byte <fromldr, >fromldr, <LDRFLAG, >LDRFLAG, ^LDRFLAG, 8, 0, $91
        !byte <lfzero, >lfzero, <LDRFLAG, >LDRFLAG, ^LDRFLAG, 5, 0, $90
lfzero  !byte 0, 0, 0, 0, 0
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


; f7dma: X = which transfer in f7t (C64 address, REU address, length,
; command: $90 C64 -> REU, $91 back, now). 0: the overlay (ovl.asm) in
; (ovcall); single-bank games, 8: start-up, the overlay -> REU.
!ifdef BANKED {
; f7in / f7out: bank-switched games keep the F7 screen's code (diag.asm) in
; the REU; it comes in over the screen-bank area (OVL) while it shows, the
; screen bank waiting in the REU meanwhile. X = 32 (start-up): the F7 code
; -> REU.
f7in    ldx #8                   ; screen-bank area -> REU
        jsr f7dma
        ldx #16                  ; F7 code -> screen-bank area
        jmp f7dma
f7out   ldx #24                  ; screen-bank area back from the REU
}
f7dma   ldy #0
-       lda f7t,x
        sta $df02,y
        inx
        iny
        cpy #7
        bne -
        lda #0
        sta $df0a
        lda f7t,x
        sta $df01
        rts
f7t     !byte <OVRUN, >OVRUN, <OVREU, >OVREU, ^OVREU, <(ovend - OVRUN), >(ovend - OVRUN), $91
!ifdef BANKED {
        !byte <OVL, >OVL, <OVLREU, >OVLREU, ^OVLREU, <(OVLEND - OVL), >(OVLEND - OVL), $90
        !byte <f7img, >f7img, <F7REU, >F7REU, ^F7REU, <(f7end - f7img), >(f7end - f7img), $91
        !byte <OVL, >OVL, <OVLREU, >OVLREU, ^OVLREU, <(OVLEND - OVL), >(OVLEND - OVL), $91
        !byte <f7img, >f7img, <F7REU, >F7REU, ^F7REU, <(f7end - f7img), >(f7end - f7img), $90
} else {
        !byte <OVIMG, >OVIMG, <OVREU, >OVREU, ^OVREU, <(ovend - OVRUN), >(ovend - OVRUN), $90
}

        !source "clock.asm"      ; rebase (render.asm's nextline)
!ifdef BANKED {                  ; (single-bank games: after status.asm, main.asm)
!ifndef MULTI {
!ifdef COLL {
        !source "cxline.asm"     ; collisions in a skipped picture (nextline)
}
}
}
