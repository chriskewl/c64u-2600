; C64U 2600 - always in memory: the sounds, the clock for the screensaver,
; the hint line, CPU and REU on the top line (the GUI standard). by Chris Kewl

SN_MOVE  = 1
SN_PRESS = 2
SN_BACK  = 3
SN_DONE  = 4
SN_WARN  = 5
SN_DING  = 6
SN_ALERT = 7

; ------------------------------------------------------------------ 60 times a second
; irqon: CIA 1's timer A, for the sounds and the time since the last key.
; Off in setup and launch: loading at the start and the games don't have it
irqon   sei
        lda #0
        sta sndreq
        sta sndon
        sta idl
        sta idl+1
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #<16421
        sta $dc04
        lda #>16421
        sta $dc05
        lda #$11
        sta $dc0e
        lda $dc0d
        lda #$81
        sta $dc0d
        cli
        rts
irqoff  sei
        lda #$7f
        sta $dc0d
        lda $dc0d
        lda #0                   ; quiet
        sta $d404
        sta $d418
        rts
irq     pha
        txa
        pha
        tsx
        lda $0103,x              ; a BRK? that's a crash
        and #$10
        bne brk_
        lda $dc0d
        inc jtick
        inc idl
        bne +
        inc idl+1
        bne +
        dec idl+1                ; (18 minutes: it stays there)
+       jsr sndplay
        pla
        tax
        pla
        rti
idl     !byte 0, 0
jtick   !byte 0                  ; (60 a second too, around and around: the joystick)
; brk_: the registers as they were, then the crash screen (gui6.asm) from the
; REU. No way back from it
brk_    pla
        sta crx
        pla
        sta cra
        sty cry
        pla
        sta crp
        pla                      ; (the BRK itself: 2 before)
        sec
        sbc #2
        sta crpc
        pla
        sbc #0
        sta crpc+1
        tsx
        stx crsp
        ldx #$ff
        txs
        cld
        lda #$35
        sta $01
        lda #$91
        ldx #ENGBANK + 4
        jsr svgo
        cli
        jmp OVL + 3
crpc    !byte 0, 0
cra     !byte 0
crx     !byte 0
cry     !byte 0
crsp    !byte 0
crp     !byte 0

; the standard's sounds, as in GUI Demo's snd.s: one voice, no noise, attack,
; decay and release always 0; it fades by lowering the sustain level
sndplay ldx sndreq
        beq sndgo
        lda #0
        sta sndreq
        lda #$08                 ; the last one off, the wave back to its start
        sta $d404
        lda #0
        sta $d405
        sta $d402
        lda #$08
        sta $d403
        lda sndlev
        sta slev
        lsr                      ; fades out in about 4 steps
        lsr
        clc
        adc #1
        sta sfade
        lda slev
        asl
        asl
        asl
        asl
        sta $d406
        lda #$0f
        sta $d418
        lda sfirst-1,x
        sta spos
        lda swaves-1,x
        sta swave
        lda #0
        sta scnt
        lda #1
        sta sndon
-       rts
sndgo   lda sndon
        beq -
        cmp #2
        beq sfading
        lda scnt
        bne sndhold
        ldx spos
        lda ssteps+2,x           ; frames
        beq sended
        sta scnt
        lda ssteps,x
        sta $d401
        lda ssteps+1,x
        sta $d400
        inx
        inx
        inx
        stx spos
        lda swave
        ora #1
        sta $d404
sndhold   dec scnt
        rts
sended  lda swave
        cmp #$41                 ; (Move ends at once)
        beq sstop
        lda #2
        sta sndon
sfading lda slev
        sec
        sbc sfade
        beq sstop
        bcc sstop
        sta slev
        asl
        asl
        asl
        asl
        sta $d406
        rts
sstop   lda swave
        and #$f0
        sta $d404
        lda #0
        sta sndon
        rts
sndreq  !byte 0
sndlev  !byte 0
sndon   !byte 0
spos    !byte 0
scnt    !byte 0
slev    !byte 0
swave   !byte 0
sfade   !byte 0
sfirst  !byte smove - ssteps, spress - ssteps, sback - ssteps, sdone - ssteps, swarn - ssteps, sding - ssteps, salert - ssteps
swaves  !byte $41, $40, $40, $10, $20, $10, $40
ssteps                           ; frequency high, low, frames
smove   !byte $44, $96, 1, 0, 0, 0
spress  !byte $22, $4b, 3, $33, $61, 4, 0, 0, 0
sback   !byte $33, $61, 3, $22, $4b, 4, 0, 0, 0
sdone   !byte $2b, $30, 6, $39, $ac, 8, 0, 0, 0
swarn   !byte $0e, $6b, 8, $0a, $cd, 9, 0, 0, 0
sding   !byte $39, $ac, 12, 0, 0, 0
salert  !byte $18, $00, 2, $20, $00, 2, $28, $00, 3, $30, $00, 2, $38, $00, 4, 0, 0, 0
; from which Sounds setting each one plays: 1 Warnings, 2 Alerts, 3 All
sleast  !byte 3, 3, 3, 2, 1, 2, 1
svols   !byte 4, 8, 15           ; Low, Medium, High

; sound: play sound X, if the settings want it (A, X, Y kept)
sound   pha
        lda xv + X_SND
        cmp sleast-1,x
        bcc +
        stx sndx
        ldx xv + X_VOL
        lda svols,x
        ldx sndx
        cpx #SN_MOVE
        bne ++
        lsr                      ; (the one that plays the most: softer)
        sta sndlev
        lsr
        lsr
        clc
        adc sndlev
++      sta sndlev
        stx sndreq
+       pla
        rts
sndx    !byte 0
; keysnd: the sound of key A (kept)
keysnd  ldx #SN_BACK
        cmp #K_BACK
        beq sound
        ldx #SN_MOVE
        cmp #K_PLUS              ; + - left right, and letters
        bcs sound
        cmp #K_RET
        bcc sound                ; up, down
        ldx #SN_PRESS
        bne sound

; ------------------------------------------------------------------ the screensaver
; idle: called while a key is waited for: long enough? the saver (gui5.asm)
idle    lda lkon                 ; (not over the joystick's Menu: that's where the saver runs)
        bne +
        ldx xv + X_DELAY
        lda idlem,x
        beq +
        cmp idl+1
        beq ++
        bcc ++
+       rts
++
; saver: gui5.asm (LOOK.OBJ) runs where Config is: that goes to the REU as it
; is, and back after
saver   lda scrid
        pha
        lda #SC_SV
        sta scrid
        ldx #15
-       lda $f0,x
        sta svzp,x
        dex
        bpl -
        lda #$90
        ldx #ENGBANK + 3
        jsr svgo
        lda #$91
        ldx #ENGBANK + 4
        jsr svgo
        jsr OVL
        lda #$91
        ldx #ENGBANK + 3
        jsr svgo
        ldx #15
-       lda svzp,x
        sta $f0,x
        dex
        bpl -
        pla
        sta scrid
        lda #0
        sta idl
        sta idl+1
        rts
; lkcall: LOOK.OBJ's job at X (OVL + 6: the joystick's Menu, + 9: its test):
; A = its answer. What's at OVL waits in the REU, as for the saver
lkcall  stx lkj+1
        lda #1
        sta lkon
        ldx #15
-       lda $f0,x
        pha
        dex
        bpl -
        lda #$90
        ldx #ENGBANK + 5
        jsr svgo
        lda #$91
        ldx #ENGBANK + 4
        jsr svgo
lkj     jsr OVL + 6
        sta lkres
        lda #$91
        ldx #ENGBANK + 5
        jsr svgo
        ldx #0
-       pla
        sta $f0,x
        inx
        cpx #16
        bne -
        lda #0
        sta lkon
        sta idl
        sta idl+1
        lda lkres
        rts
lkon    !byte 0
lkres   !byte 0
svgo    pha
        stx svregs+4
        ldx #6
-       lda svregs,x
        sta $df02,x
        dex
        bpl -
        lda #0
        sta $df0a
        pla
        sta $df01
        rts
svregs  !byte <OVL, >OVL, 0, 0, 0, <($d000 - OVL), >($d000 - OVL)
svzp    !fill 16, 0
idlem   !byte 0, 14, 28, 70, 141 ; (x 256 / 60 s)

; ------------------------------------------------------------------ the hint line
; ghint: the text at sp on row X as a hint: where and how Config says.
; ghintc: in color A
ghint   lda #MGREY
ghintc  sta ghcol
        stx ghrow
        ldy #1
        ldx #39
        jsr ghstrip
        ldy #$ff
-       iny
        lda (sp),y
        bne -
        sty gt
        ldy #2
        lda xv + X_HPOS
        bne +
        lda #40
        sec
        sbc gt
        lsr
        tay
+       ldx ghrow
        lda ghcol
        jsr print
ghend   lda #0
        sta prev
        rts
; ghstrip: inverted: the strip from column Y to before X, in ghcol on row
; ghrow; prev is set for the text
ghstrip lda xv + X_HSTY
        beq +
        stx ghx
        lda #$80
        sta prev
        ldx ghrow
        lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
-       lda #$a0
        ldx ghcol
        jsr sbput
        iny
        cpy ghx
        bne -
+       rts
ghcol   !byte 0
ghrow   !byte 0
ghx     !byte 0

; ------------------------------------------------------------------ the top line
facts   lda xv + X_FACTS
        beq +
        lda #<gb3
        ldy #>gb3
        jsr gst
        lda #<t_cpu
        ldy #>t_cpu
        jsr gstr
        lda sysmhz
        jsr gnum
        lda #<t_mhz_
        ldy #>t_mhz_
        jsr gstr
        lda #<gb3
        ldy #>gb3
        jsr setsp_
        ldx #0
        ldy #1
        lda #DGREY
        jsr print
        lda #<t_reu_
        ldy #>t_reu_
        jsr setsp_
        ldx #0
        ldy #31
        lda #DGREY
        jmp print
+       rts
        !convtab "ck.ct" {
t_cpu   !text "CPU ", 0
t_mhz_  !text "MHz", 0
t_reu_  !text "REU 16MB", 0
        }
