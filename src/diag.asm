; C64U 2600 LOADER - the F7 diagnostics screen. Bank-switched games keep
; it in the REU and bring it in over the screen bank (OVL) only while it
; shows; single-bank games keep it in memory.
; by Chris Kewl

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
