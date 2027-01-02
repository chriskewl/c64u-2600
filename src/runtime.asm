; C64U 2600 LOADER - runtime core (milestone 1)
; by Chris Kewl
;
; Called by recompiled 2600 code. Keeps the 2600 clock (line, pos),
; handles TIA/RIOT reads and writes, the RIOT timer, and the emulated
; 2600 stack (in 2600 RAM, like the real machine).
; All routines keep X and Y; callers save A and the flags.

; ---------------------------------------------------------------- zp
tval    = $02            ; value passing for I/O
sa      = $03
sx      = $04
fsp     = $05            ; 2600 stack pointer
pos     = $06            ; 2600 cycle within the line (0..75)
posh    = $07
line    = $08            ; 24-bit line counter ($08-$0a)
t0      = $0b            ; timer start, 32-bit ($0b-$0e)
tv      = $0f            ; timer value written
ts      = $10            ; timer shift: 0, 3, 6, 10
tmp     = $11            ; 32-bit ($11-$14)
tmq     = $15            ; 32-bit ($15-$18)
rlo     = $19
rhi     = $1a
jvec    = $1b            ; $1b/$1c
ptr     = $1d            ; $1d/$1e
logp    = $1f            ; $1f/$20
sy      = $21
sxx     = $22
eff     = $23
swcha   = $24
swchb   = $25
inpt4   = $26
wreg    = $27
rreg    = $28
ex      = $29
ey      = $2a
rx      = $2b
ry      = $2c
tflag   = $2d
tvalv   = $2e
logend  = $2f            ; high byte where the log stops
spa     = $30
spp     = $31
whi     = $32            ; $32-$34
wlo     = $35            ; $35-$37
kk      = $38            ; $38-$3a
rr0     = $3b
mm      = $3c
m0      = $3d
m1      = $3e
m2      = $3f
tflag2  = $40            ; set once the timer has passed zero

; ---------------------------------------------------------------- macros
        !source "macros.asm"     ; (shared with the converted screen banks)

; ---------------------------------------------------------------- start
rt_start
        sei
        cld
        ldx #$ff
        txs
        jsr rt_init
        jmp game_reset

; rt_init: clear the runtime and 2600 RAM, set the inputs to "idle"
rt_init
        lda #0
        ldx #$02
-       sta $00,x                ; runtime zp
        inx
        cpx #$80
        bne -
-       sta $00,x                ; 2600 RAM $80-$ff
        inx
        bne -
        lda #$ff
        sta fsp
        sta swcha
        lda #$0b
        sta swchb
        lda #$80
        sta inpt4
        sta inpt5
        lda #10                  ; the timer runs from the start, as in a real 2600 (some
        sta ts                   ; games read it at once for random numbers: Blueprint)
        lda #$83
        sta tv
!ifdef LOGEVENTS {
        lda #<LOGBUF
        sta logp
        lda #>LOGBUF
        sta logp+1
        lda #>LOGEND
        sta logend
}
        jsr rinit
        rts

rt_trap lda #2                   ; unknown code address (rlo/rhi hold it):
        sta trapc                ; red border, stop here (F7 shows where)
-       jmp -

; ---------------------------------------------------------------- clock
; addc_tab: 64 entries of 7 bytes, entry n-1 adds n cycles,
; keeping A and the flags (the translator splits larger counts)
addc_tab
!for .n, 1, 64 {
        php
        pha
        lda #.n
        jmp addc_c
}
addc_c  cld                      ; flattened: no inner call on the common path
        clc
        adc pos
        bcs ac_ovf
        cmp #76
        bcs ac_big
        sta pos
        pla
        plp
        rts
ac_ovf  jsr addc_ovf
        pla
        plp
        rts
ac_big  jsr addc_big
        pla
        plp
        rts

; addcf: add A cycles when the game's A is dead (flags and D kept)
addcf   cld
        clc
        adc pos
        bcs af_ovf
        cmp #76
        bcs af_big
        sta pos
        rts
af_ovf  jmp addc_ovf             ; (both end in RTS)
af_big  jmp addc_big

; addc: add A 2600 cycles (A <= 200)
addc    cld
        clc
        adc pos
        bcc +
        jmp addc_ovf
+       cmp #76
        bcs addc_big
        sta pos
        rts

; addc_big: A = pos + n, 76..255
addc_big
-       sec
        sbc #76
        pha
        jsr nextline
        pla
        cmp #76
        bcs -
        sta pos
        rts
; addc_ovf: pos + n = A + 256 (n <= 200, so A <= 19): 256 = 3*76 + 28
addc_ovf
        clc
        adc #28
        pha
        jsr nextline
        jsr nextline
        jsr nextline
        pla
        sta pos
        rts

; addbig: add the 24-bit cycle count in tmq to the clock
addbig  lda tmq
        clc
        adc pos
        sta tmq
        bcc +
        inc tmq+1
        bne +
        inc tmq+2
+
-       lda tmq+2                ; while tmq >= 76: tmq -= 76, line++
        ora tmq+1
        bne +
        lda tmq
        cmp #76
        bcc ++
+       lda tmq
        sec
        sbc #76
        sta tmq
        lda tmq+1
        sbc #0
        sta tmq+1
        lda tmq+2
        sbc #0
        sta tmq+2
        jsr nextline
        jmp -
++      sta pos
        rts

; spin_intim: a loop "LDA INTIM / BNE back" starts now. Each pass reads
; the timer spa cycles after the pass starts and takes spp cycles.
; Jump the clock to the pass that reads 0, plus 2 for the final branch.
spin_intim
        cld
        stx sxx
        sty sy
        jsr nowT                 ; d0 = T + spa - t0  (in tmp)
        lda tmp
        clc
        adc spa
        sta tmp
        bcc +
        inc tmp+1
        bne +
        inc tmp+2
        bne +
        inc tmp+3
+       sec
        ldx #0
        ldy #4
-       lda tmp,x
        sbc t0,x
        sta tmp,x
        inx
        dey
        bne -
        lda tv
        bne +
        jmp sp_slow
+
        ; whi = tv << ts, wlo = whi - I + 1 = 1 + (tv-1) << ts
        lda tv
        sta whi
        lda #0
        sta whi+1
        sta whi+2
        lda tv
        sec
        sbc #1
        sta wlo
        lda #0
        sta wlo+1
        sta wlo+2
        ldx ts
        beq +
-       asl whi
        rol whi+1
        rol whi+2
        asl wlo
        rol wlo+1
        rol wlo+2
        dex
        bne -
+       inc wlo                  ; wlo = 1 + ((tv-1) << ts)
        bne +
        inc wlo+1
        bne +
        inc wlo+2
+       lda tmp+3                ; d0 > whi: past zero, step by step
        beq +
        jmp sp_slow
+       lda whi
        cmp tmp
        lda whi+1
        sbc tmp+1
        lda whi+2
        sbc tmp+2
        bcs +
        jmp sp_slow
+
        lda tmp                  ; d0 >= wlo: k = 0
        cmp wlo
        lda tmp+1
        sbc wlo+1
        lda tmp+2
        sbc wlo+2
        bcc +
        lda #0
        sta kk
        sta kk+1
        sta kk+2
        jmp sp_go
+       lda wlo                  ; k = ceil((wlo - d0) / spp)
        sec
        sbc tmp
        sta kk
        lda wlo+1
        sbc tmp+1
        sta kk+1
        lda wlo+2
        sbc tmp+2
        sta kk+2
        lda spp                  ; + spp - 1
        sec
        sbc #1
        clc
        adc kk
        sta kk
        bcc +
        inc kk+1
        bne +
        inc kk+2
+       jsr div_kk_spp           ; kk = kk / spp
        ; check d0 + spp*k <= whi  (t = spp * k)
        jsr mul_kk_spp           ; tmq = spp * kk
        lda tmp
        clc
        adc tmq
        sta wlo                  ; reuse wlo = d0 + spp*k
        lda tmp+1
        adc tmq+1
        sta wlo+1
        lda tmp+2
        adc tmq+2
        sta wlo+2
        lda whi
        cmp wlo
        lda whi+1
        sbc wlo+1
        lda whi+2
        sbc wlo+2
        bcs sp_go
        jmp sp_slow
sp_go   jsr mul_kk_spp           ; advance = spa + spp*k + 2
        lda tmq
        clc
        adc spa
        sta tmq
        bcc +
        inc tmq+1
        bne +
        inc tmq+2
+       lda tmq
        clc
        adc #2
        sta tmq
        bcc +
        inc tmq+1
        bne +
        inc tmq+2
+       jsr addbig
        ldx sxx
        ldy sy
        rts

!ifdef MULTI {
; wskip: a loop that waits for the timer starts here (recomp.py: LDA/LDX/LDY/BIT
; INTIM or the timer's flag, maybe a CMP, and a branch back). Move the clock on by
; whole passes that can't be the last, so only the end of it is run. After the JSR:
; a byte m, the cycles of a pass (bit 7: a BPL on INTIM). It waits until the timer,
; now above it, comes to m - 1. Keeps A, X, Y and the flags
wskip   php
        cld
        pha
        stx sxx
        sty sy
        tsx
        lda $0103,x
        sta jvec
        clc
        adc #2
        sta $0103,x
        lda $0104,x
        sta jvec+1
        adc #0
        sta $0104,x
        ldy #2
        lda (jvec),y
        bpl +
        bit tv                   ; (128 or more: a BPL goes on at once)
        bmi ws_x
+       and #$7f
        sta spp
        dey
        lda tv
        sec
        sbc (jvec),y
        bcc ws_x
        sta wlo                  ; the cycles from t0 to there: (tv - m) << ts (+ 1)
        lda #0
        sta wlo+1
        sta wlo+2
        ldx ts
        beq +
-       asl wlo
        rol wlo+1
        rol wlo+2
        dex
        bne -
+       jsr nowT                 ; less the ones gone by: kk
        ldx #0
        ldy #3
        sec
-       lda tmp,x
        sbc t0,x
        sta tmp,x
        inx
        dey
        bpl -
        lda tmp+3
        bne ws_x
        ldx #0
        ldy #2
        sec
-       lda wlo,x
        sbc tmp,x
        sta kk,x
        inx
        dey
        bpl -
        bcc ws_x
        jsr div_kk_spp           ; whole passes, less one
        lda kk
        bne +
        lda kk+1
        ora kk+2
        beq ws_x
        lda kk+1
        bne ++
        dec kk+2
++      dec kk+1
+       dec kk
        jsr mul_kk_spp
        jsr addbig
ws_x    ldx sxx
        ldy sy
        pla
        plp
        rts
}

sp_slow                          ; one pass at a time
-       lda spa
        jsr addc
        jsr timer
        lda tvalv
        beq +
        lda spp
        sec
        sbc spa
        jsr addc
        jmp -
+       lda #2
        jsr addc
        ldx sxx
        ldy sy
        rts

; kk (24-bit) = kk / spp
div_kk_spp
        lda #0
        sta rr0
        ldx #24
-       asl kk
        rol kk+1
        rol kk+2
        rol rr0
        lda rr0
        cmp spp
        bcc +
        sbc spp
        sta rr0
        inc kk
+       dex
        bne -
        rts
; tmq (24-bit) = spp * kk
mul_kk_spp
        lda #0
        sta tmq
        sta tmq+1
        sta tmq+2
        lda spp
        sta mm
        lda kk
        sta m0
        lda kk+1
        sta m1
        lda kk+2
        sta m2
        ldx #8
-       lsr mm
        bcc +
        clc
        lda tmq
        adc m0
        sta tmq
        lda tmq+1
        adc m1
        sta tmq+1
        lda tmq+2
        adc m2
        sta tmq+2
+       asl m0
        rol m1
        rol m2
        dex
        bne -
        rts

; nowT: tmp = line * 76 + pos (32-bit)
nowT    lda line
        sta tmq
        lda line+1
        sta tmq+1
        lda line+2
        sta tmq+2
        lda #0
        sta tmq+3
        jsr q_shl
        jsr q_shl                ; *4
        jsr q_copy               ; tmp = 4L
        jsr q_shl                ; *8
        jsr q_add
        jsr q_shl
        jsr q_shl
        jsr q_shl                ; *64
        jsr q_add
        lda tmp
        clc
        adc pos
        sta tmp
        bcc +
        inc tmp+1
        bne +
        inc tmp+2
        bne +
        inc tmp+3
+       rts

q_shl   asl tmq
        rol tmq+1
        rol tmq+2
        rol tmq+3
        rts
q_copy  lda tmq
        sta tmp
        lda tmq+1
        sta tmp+1
        lda tmq+2
        sta tmp+2
        lda tmq+3
        sta tmp+3
        rts
q_add   clc
        lda tmp
        adc tmq
        sta tmp
        lda tmp+1
        adc tmq+1
        sta tmp+1
        lda tmp+2
        adc tmq+2
        sta tmp+2
        lda tmp+3
        adc tmq+3
        sta tmp+3
        rts

; ---------------------------------------------------------------- writes
; iowrite: A = register id (TIA $00-$3f, RIOT $40+), value in tval
; iow: one TIA/RIOT write (IOWR): add A cycles, then filter and record it.
; wreg = register, tval = value. Keeps X and Y.
iow     cld
        clc
        adc pos
        bcs iw_ovf
        cmp #76
        bcs iw_big
        sta pos
iw_go   stx sxx
        ldx wreg
        lda wkind,x
        bne iw_spec
iw_rec
!ifndef COLL {                   ; (collision games record skipped frames too)
        lda rskip                 ; picture skipped: apply now
        beq +
        sty sy
        jsr ev_now
        jmp iw_ry
+
}
        sty sy                   ; record: EVX = x + delay, EVR, EVV
        ldy evn
        cpy #MAXEV
        bcs iw_ry
        txa
        sta EVR,y
        lda tval
        sta EVV,y
        lda delay,x
        ldx pos
        clc
        adc mul3,x
        sta EVX,y
        inc evn
iw_ry   ldy sy
iw_x    ldx sxx
        rts
iw_ovf  jsr addc_ovf
        jmp iw_go
iw_big  jsr addc_big
        jmp iw_go
iw_spec cmp #1                   ; plain register: drop if unchanged
        bne iw_s2
        lda tval
        cmp WREG,x
        beq iw_x
        sta WREG,x
!ifdef COLL {
        jmp iw_rec               ; (collision games: recorded, skipped or not)
} else {
        bit rskip                ; skipped frame: just keep the state
        bmi +
        jmp iw_rec
+       sta RREG,x
        lda pfdbit,x             ; (playfield map rebuilt when drawing)
        ora pfdirty
        sta pfdirty
        jmp iw_x
}
iw_s2   cmp #3                   ; WSYNC
        bne iw_s4
        lda pos                  ; ended exactly on a line start:
        beq iw_x                 ; the CPU already resumes here
        jsr nextline
        lda #0
        sta pos
        jmp iw_x
iw_s4   cmp #4                   ; HMCLR: zero the motion shadows, record
        bne iw_s5
        lda #0
        sta WREG+$20
        sta WREG+$21
        sta WREG+$22
        sta WREG+$23
        sta WREG+$24
        jmp iw_rec
iw_s5   cmp #5                   ; RIOT: the general path
        beq +
        cmp #6                   ; CXCLR: clear the collision latch
        bne iw_s2s
        lda #0
        sta cxlat
!ifdef CXALL {
        sta cxlat2
}
        jmp iw_rec
iw_s2s  jsr snd_write            ; 2: sound (RSYNC is ignored there)
        jmp iw_x
+
        ldx sxx
        lda wreg
        jmp iowrite_n

iowrite
        cld
iowrite_n
        sta wreg
        stx sxx
        sty sy
        and #$40
        bne w_riot
!ifdef LOGEVENTS {
        jsr logev
}
        lda wreg
        cmp #$02                 ; WSYNC
        bne +
        lda pos                  ; ended exactly on a line start:
        beq w_done               ; the CPU already resumes here
        jsr nextline
        lda #0
        sta pos
        jmp w_done
+       cmp #$03                 ; RSYNC: not supported, ignored
        beq w_done
        tax                      ; skip writes that change nothing:
        cpx #$2c                 ; CXCLR: clear the collision latch
        bne +
        lda #0
        sta cxlat
!ifdef CXALL {
        sta cxlat2
}
+       cpx #$2b                 ; HMCLR zeroes the motion registers
        bne +
        lda #0
        sta WREG+$20
        sta WREG+$21
        sta WREG+$22
        sta WREG+$23
        sta WREG+$24
+       lda wkind,x              ; 1 drop if unchanged, 2 drop (sound),
        cmp #2                   ; anything else: record
        bne +
        jsr snd_write            ; sound (RSYNC is ignored there)
        jmp w_done
+
        cmp #1
        bne w_rec
        lda tval
        cmp WREG,x
        beq w_done
        sta WREG,x
w_rec   jsr add_event
w_done  ldx sxx
        ldy sy
        rts
w_riot  lda wreg
        and #$14
        cmp #$14
        bne w_done
        jsr nowT                 ; timer write: start now
        ldx #3
-       lda tmp,x
        sta t0,x
        dex
        bpl -
        lda tval
        sta tv
        lda wreg
        and #3
        tax
        lda shifts,x
        sta ts
        jmp w_done
shifts  !byte 0, 3, 6, 10
; collision registers: which cxlat bit gives bit 7 / bit 6
;            CXM0P CXM1P CXP0FB CXP1FB CXM0FB CXM1FB CXBLPF CXPPMM
cxm7    !byte $40,  $08,  $01,  $10,   0,     0,     0,     0
cxm6    !byte $04,  $80,  $02,  $20,   0,     0,     0,     0
!ifdef CXALL {                   ; and cxlat2's
cxn7    !byte 0,    0,    0,    0,     1,     4,     $10,   $20
cxn6    !byte 0,    0,    0,    0,     2,     8,     0,     $40
}

; wkind: per register (TIA $00-$3f, RIOT $40-$7f), what iow does with a write:
; 0 record, 1 record unless unchanged, 2 drop (sound, RSYNC), 3 WSYNC,
; 4 HMCLR, 5 RIOT (general path), 6 CXCLR (clears the collision latch). iowrite's own filter uses 0/1/2 only.
wkind
        !byte 0, 1, 3, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
        !byte 0, 0, 0, 0, 0, 2, 2, 2, 2, 2, 2, 0, 0, 1, 1, 0
        !byte 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 4, 6, 0, 0, 0
        !byte 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        !byte 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5
        !byte 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5
        !byte 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5
        !byte 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5

iowrite_x
        cld
        sta eff
        txa
        clc
        adc eff
        jmp iow_ix
iowrite_y
        cld
        sta eff
        tya
        clc
        adc eff
iow_ix  sta eff
        bmi +
        and #$3f
        jmp iowrite
+       stx sxx                  ; landed in RAM
        ldx eff
        lda tval
        sta $00,x
        ldx sxx
        rts

!ifdef LOGEVENTS {
; logev: append line(lo,hi), pos, register, value to the log
logev   lda logp+1
        cmp logend
        bcs +
        ldy #0
        lda line
        sta (logp),y
        iny
        lda line+1
        sta (logp),y
        iny
        lda pos
        sta (logp),y
        iny
        lda wreg
        sta (logp),y
        iny
        lda tval
        sta (logp),y
        lda logp
        clc
        adc #5
        sta logp
        bcc +
        inc logp+1
+       rts
}

; ---------------------------------------------------------------- reads
inpt5   !byte $80            ; right controller's fire, set by the input code
; ioread: A = register id, result in tval. The TIA drives only bits 7 and 6 of a read;
; the others keep what was last on the bus: after LDA $0f that's $0f, the address byte
; itself (Haunted House counts on it). Bit 7 of A: not a zero page read, those bits are 0
ioread
        cld
        sta rreg
        stx sxx
        sty sy
        and #$40
        bne r_riot
        lda rreg
        and #$0f
        cmp #$0c                 ; INPT4: fire button
        bne +
        lda inpt4
        jmp r_done
+       cmp #$0d                 ; INPT5: right controller's fire button (port 1)
        bne +
        lda inpt5
        jmp r_done
+       cmp #8                   ; collisions (from the renderer's latch)
        bcs r_none
        tax
        ldy #0
        lda cxlat
        and cxm7,x
        beq ++
        ldy #$80
++      lda cxlat
        and cxm6,x
        beq ++
        tya
        ora #$40
        tay
++
!ifdef CXALL {
        lda cxlat2
        and cxn7,x
        beq +
        ldy #$80
+       lda cxlat2
        and cxn6,x
        beq +
        tya
        ora #$40
        tay
+
}
        tya
        jmp r_done
r_none  lda #0                   ; paddles
r_done
!ifdef MULTI {
        bit rreg
        bmi +
        sta tval
        lda rreg
        and #$3f
        ora tval
+
}
r_riod  sta tval
        ldx sxx
        ldy sy
        rts
r_riot  lda rreg
        and #$04
        bne r_timer
        lda rreg
        and #$03
        bne +
        lda swcha
        jmp r_riod
+       cmp #$02
        bne +
        lda swchb
        jmp r_riod
+       lda #0
        jmp r_riod
r_timer jsr timer
        lda rreg
        and #1
        beq +
        lda tflag
        jmp r_riod
+       lda tvalv
        jmp r_riod

!ifdef MULTI {
; izt: a pointer into the TIA: read register A (tools/multi.py: izy_stub)
izt     and #$3f
        ora #$80
        jsr ioread
        lda #tval
        rts
}
ioread_x
        cld
        sta eff
        txa
        clc
        adc eff
        jmp ior_ix
ioread_y
        cld
        sta eff
        tya
        clc
        adc eff
ior_ix  sta eff
        bmi +
        and #$3f
        ora #$80
        jmp ioread
+       stx sxx
        ldx eff
        lda $00,x
        sta tval
        ldx sxx
        rts

; timer: d = T - t0; k = 0 if d = 0, else 1 + ((d-1) >> ts)
;   k <= tv: value tv - k, flag 0
;   else past = d - (1 + (tv << ts)): value past EOR $ff, flag $80
timer   jsr nowT
        sec                      ; tmp = d = T - t0
        lda tmp
        sbc t0
        sta tmp
        lda tmp+1
        sbc t0+1
        sta tmp+1
        lda tmp+2
        sbc t0+2
        sta tmp+2
        lda tmp+3
        sbc t0+3
        sta tmp+3
        ora tmp+2
        ora tmp+1
        ora tmp
        bne +
        lda tv                   ; d = 0
        sta tvalv
        lda #0
        sta tflag
        rts
+       lda tmp                  ; tmq = (d - 1) >> ts
        sec
        sbc #1
        sta tmq
        lda tmp+1
        sbc #0
        sta tmq+1
        lda tmp+2
        sbc #0
        sta tmq+2
        lda tmp+3
        sbc #0
        sta tmq+3
        ldx ts
        beq +
-       lsr tmq+3
        ror tmq+2
        ror tmq+1
        ror tmq
        dex
        bne -
+       lda tmq+3                ; k = tmq + 1; k <= tv  <=>  tmq < tv
        ora tmq+2
        ora tmq+1
        bne t_under
        lda tmq
        cmp tv
        bcs t_under
        lda tv                   ; value = tv - 1 - tmq
        clc
        sbc tmq
        sta tvalv
        lda #0
        sta tflag
        rts
t_under lda tv                   ; tmq = 1 + (tv << ts)
        sta tmq
        lda #0
        sta tmq+1
        sta tmq+2
        sta tmq+3
        ldx ts
        beq +
-       asl tmq
        rol tmq+1
        rol tmq+2
        dex
        bne -
+       lda tmp                  ; past = d - 1 - (tv << ts)
        clc
        sbc tmq
        eor #$ff
        sta tvalv
        lda #$80
        sta tflag
        rts

; ---------------------------------------------------------------- stack
; epush: write tval at 2600 address $0100+fsp (= $00+fsp), fsp - 1
epush
        cld
        stx ex
        sty ey
        ldx fsp
        bpl +
        lda tval
        sta $00,x
        jmp ++
+       txa
        and #$3f
        jsr iowrite              ; stack inside the TIA (a 2600 trick)
++      dec fsp
        ldx ex
        ldy ey
        rts

; epull: fsp + 1, read 2600 address $00+fsp into tval
epull
        cld
        stx ex
        sty ey
        inc fsp
        ldx fsp
        bpl +
        lda $00,x
        sta tval
        jmp ++
+       txa
        and #$3f
        ora #$80
        jsr ioread
++      ldx ex
        ldy ey
        rts

!ifndef MULTI {                 ; (8K and 16K games: nrts, native.asm)
; rt_rts: return through the 2600 stack and the dispatch tables
rt_rts  php
        pha
        cld
        stx rx
        sty ry
        jsr epull
        lda tval
        sta rlo
        jsr epull
        lda tval
        sta rhi
        inc rlo
        bne +
        inc rhi
+
rt_look lda rhi                  ; slot = lo EOR (hi << 4), linear probing
        and #$0f
        sta rhi
        asl
        asl
        asl
        asl
        eor rlo
rlm1    and #HMASK               ; (operands set by rtmain / rtovl)
        tay
rlk1
-       lda rh_khi,y
        beq rt_miss
        cmp #$10                 ; stored hi + $10
        sec
        sbc #$10
        cmp rhi
        bne +
rlk2    lda rh_klo,y
        cmp rlo
        beq ++
+       iny
        tya
rlm2    and #HMASK
        tay
        jmp -
++
rlj1    lda rh_jlo,y
        sta jvec
rlj2    lda rh_jhi,y
        sta jvec+1
        ldx rx
        ldy ry
        pla
        plp
        jmp (jvec)
rt_miss jmp rt_trap
}
