; C64U 2600 LOADER - 2600 CPU interpreter for the banks of bank-switched
; (F4, 32K) games that aren't translated
; by Chris Kewl
;
; Bank 0 runs as translated code. When it switches to another bank
; (BANKGO, from recomp.py), the interpreter runs that bank's code until it
; switches back, then continues the translated code through the return
; table. Instructions run on the C64's own 6502 where they can: memory
; operands are fetched and stored through the 2600 memory map, and the
; operation itself runs on a copy in ibuf with the 2600 registers loaded.
; Timing, TIA and RIOT go through the same runtime as translated code.
;
; Bank images (banks.asm, from banks.py): resident banks live under the
; I/O area (read with $01 = $34, interrupts off for the moment) or in the
; code segment; window banks are copied from the REU to $F000 when needed.

ifp     = $7e            ; C64 pointer to the instruction being run
                         ; ($7e/$7f; the status text saves and restores it)


!ifdef MULTI {
; 8K and 16K games (F8, F6; tools/multi.py): every bank's image is in memory,
; each on a page of its own, and the busiest code of all banks runs native
; (src/native.asm). The interpreter does the rest: no bank is special.

; game_reset: the 2600 starts, in bank bk_strt at its reset vector
ienter
game_reset
        cld
        lda iwbank               ; the bank at $f000 and the native code at OVL:
        beq +                    ; from the REU, once
        lda #0
        jsr iwload
+       lda bk_strt
        sta ibank
        lda bk_rst
        sta ipc
        lda bk_rst+1
        sta ipc+1
        lda #0
        sta ipend
        sta ia
        sta ix
        sta iy
        sta ip
        lda #$ff
        sta inewb
        jmp inewpc

; isel: point the fetch at bank ibank
isel    ldx ibank
        lda bk_pg,x
        sta ilbh
        lda bk_io,x
        sta iio
        rts

; imap: ifp = C64 address of 2600 address A (lo) / X (hi), current bank
imap    sta ifp
        txa
        and #$10
        beq +                    ; code in the 2600's RAM
        txa
        and #$0f
        ora ilbh
+       sta ifp+1
        rts
} else {
; ienter: P on the stack, A in ia. Bank 0 and the screen (window) banks
; run as converted code: the window bank's code and data are copied in
; from the REU when needed, then the return table for that code is used.
; The other banks run in the interpreter.
ienter  pla
        sta ip
        stx ix
        sty iy
        cld
        ldx ibank
        beq ito0
        lda bk_win,x
        bmi iint
        cmp iwbank               ; converted screen bank
        beq +
        jsr iwload
+       jsr rtovl
        jmp ijump
ito0    jsr rtmain
ijump   lda #0
        sta ipend
        jmp iexit
iint    lda #$ff
        sta inewb
        jsr isel
        jmp inewpc

; rtmain / rtovl: which return table rt_look searches (bank 0's, or the
; converted screen bank's: its addresses are at the start of OVL)
rtmain  lda #<rtmtab
        ldx #>rtmtab
        bne rtset
rtovl   lda #<OVL
        ldx #>OVL
rtset   sta rts1+1
        stx rts1+2
        ldy #8
rts1    lda $ffff,y
        ldx rtdl,y
        stx rts2+1
        ldx rtdh,y
        stx rts2+2
rts2    sta $ffff
        dey
        bpl rts1
        lda rlm1+1
        sta rlm2+1
        rts
rtmtab  !word rh_khi, rh_klo, rh_jlo, rh_jhi
        !byte HMASK
rtdl    !byte <(rlk1+1), <(rlk1+2), <(rlk2+1), <(rlk2+2)
        !byte <(rlj1+1), <(rlj1+2), <(rlj2+1), <(rlj2+2), <(rlm1+1)
rtdh    !byte >(rlk1+1), >(rlk1+2), >(rlk2+1), >(rlk2+2)
        !byte >(rlj1+1), >(rlj1+2), >(rlj2+1), >(rlj2+2), >(rlm1+1)

; isel: point the fetch at bank ibank (load the window if needed)
isel    ldx ibank
        lda bk_win,x
        bmi +
        cmp iwbank
        beq +
        jsr iwload
        ldx ibank
+       lda bk_lol,x
        sta ilbl
        lda bk_loh,x
        sta ilbh
        lda bk_tbl,x
        sta itbl
        lda bk_tbh,x
        sta itbh
        lda bk_io,x
        sta iio
        rts

; imap: ifp = C64 address of 2600 address A (lo) / X (hi), current bank
imap    stx ifp+1
        pha
        txa
        and #$0f
        cmp #$0f
        bne ++
        pla
        bpl +                    ; $f00-$f7f: low part
        and #$7f                 ; $f80-$fff: the stub area
        ora itbl
        sta ifp
        lda itbh
        sta ifp+1
        rts
+       pha
        lda #$0f
++      clc                      ; A = offset bits 8-11
        adc ilbh
        sta ifp+1
        pla
        clc
        adc ilbl
        sta ifp
        bcc +
        inc ifp+1
+       rts

}

; irb: A = byte at (ifp),y (under I/O when the bank is)
irb     lda iio
        bne +
        lda (ifp),y
        rts
+       php
        sei
        lda #$34
        sta $01
        lda (ifp),y
        pha
        lda #$35
        sta $01
        pla
        plp
        rts

;------------------------------------------------------------ main loop
; ifp points at the instruction ipc; cycles collect in ipend and are
; passed on (addc) before anything that needs the time: TIA and RIOT
; accesses, timer waits, the return to translated code.
iloop   lda iio
        bne ifio
        ldy #0
        lda (ifp),y
        sta iop
        iny
        lda (ifp),y
        sta io1
        iny
        lda (ifp),y
        sta io2
        jmp idec
ifio    sei
        lda #$34
        sta $01
        ldy #0
        lda (ifp),y
        sta iop
        iny
        lda (ifp),y
        sta io1
        iny
        lda (ifp),y
        sta io2
        lda #$35
        sta $01
        cli
idec    ldx iop
        cpx #$ad                 ; LDA abs: maybe a timer wait
        bne +
        jsr ispin
        bcc +
        jmp inewpc
+       lda icyl,x               ; cycles (bits 0-3)
        and #$0f
        clc
        adc ipend
        sta ipend
        bpl +
        jsr iflush
+       ldx iop
        lda icyl,x               ; length (bits 4-5)
        lsr
        lsr
        lsr
        lsr
        tay
        clc
        adc ipc
        sta ipc
        bcc +
        inc ipc+1
+       tya
        clc
        adc ifp
        sta ifp
        bcc +
        inc ifp+1
+
!ifndef MULTI {
        lda ipc+1                ; into the stub area ($f80-$fff): map again
        and #$0f
        cmp #$0f
        bne +
        lda ipc
        bpl +
        jsr imapc
+
}
        ldx iop
        lda icls,x               ; class (bits 4-7) -> handler
        lsr
        lsr
        lsr
        lsr
        tay
        lda ijh,y
        pha
        lda ijl,y
        pha
        rts                      ; (handlers end with jmp inext / inewpc)

!ifdef MULTI {
inewpc  jmp nlook                ; native code there?
inewpc0 lda #0
        sta ione
        jsr isel                 ; (native code may have changed the bank)
} else {
inewpc  jmp NATLOOK               ; native code there? (tools/native.py; else inewpc0)
inewpc0
}
        jsr imapc                ; ipc changed: point ifp at it
inext
!ifdef MULTI {
        bit ione
        bmi idone
inext2
}
        lda inewb
        bpl +
        jmp iloop
+       sta ibank
        ldx #$ff
        stx inewb
!ifndef MULTI {
        lda ibank
        beq iexit
        jsr isel
}
        jmp inewpc

!ifdef MULTI {
; an instruction done for native code (native.asm: nione): back there
idone   lda #0
        sta ione
        lda inewb
        bpl inext2               ; (it switched banks)
        jsr iflush
        lda ionel
        sta jvec
        lda ioneh
        sta jvec+1
        jmp nret
ione    !byte 0                  ; $80: just one instruction
ionel   !byte 0                  ; where to go on then
ioneh   !byte 0
}

!ifndef MULTI {
; iexit: back to translated bank 0 at ipc
iexit   jsr iflush
        lda ipc
        sta rlo
        lda ipc+1
        sta rhi
        lda ip
        pha
        lda ia
        pha
        lda ix
        sta rx
        lda iy
        sta ry
        jmp rt_look
}

imapc   lda ipc
        ldx ipc+1
        jmp imap

; iflush: pass the collected cycles on
iflush  lda ipend
        beq +
        ldx #0
        stx ipend
        jsr addc
+       rts

; ------------------------------------------------------------ handlers
ijl     !byte <(h_nat-1), <(h_rd-1), <(h_st-1), <(h_rmw-1), <(h_br-1)
        !byte <(h_jmp-1), <(h_jmpi-1), <(h_jsr-1), <(h_rts-1), <(h_pha-1)
        !byte <(h_php-1), <(h_pla-1), <(h_plp-1), <(h_txs-1), <(h_tsx-1)
        !byte <(h_trap-1)
ijh     !byte >(h_nat-1), >(h_rd-1), >(h_st-1), >(h_rmw-1), >(h_br-1)
        !byte >(h_jmp-1), >(h_jmpi-1), >(h_jsr-1), >(h_rts-1), >(h_pha-1)
        !byte >(h_php-1), >(h_pla-1), >(h_plp-1), >(h_txs-1), >(h_tsx-1)
        !byte >(h_trap-1)

; implied, accumulator, immediate: run as is
h_nat   lda iop
        sta ibuf
        ldx iop
        lda icyl,x
        and #$30
        cmp #$20
        lda io1
        bcs +
        lda #$ea
+       sta ibuf+1
        lda #$ea
        sta ibuf+2
        jsr iexec
        jmp inext

; memory read: fetch the operand, run the op on ival
h_rd    jsr ifast
        bcs +
        jsr iead
        jsr ird
        sta ival
        jsr iabs
        jsr iexec
+       jmp inext
h_st    jsr ifast
        bcs ++
        jsr iead
        lda iea+1                ; TIA ($00-$7f): the fast write
        bne +
        lda iea
        bmi +
        lda iop                  ; the store into tval
        and #$e3
        ora #$0c
        sta ibuf
        lda #<tval
        sta ibuf+1
        lda #>tval
        sta ibuf+2
        jsr iexec
        lda iea
        and #$3f
        sta wreg
        lda ipend
        ldx #0
        stx ipend
        jsr iow
        jmp inext
+       jsr iabs
        jsr iexec
        jsr iwr
++      jmp inext
h_rmw   jsr ifast
        bcs +
        jsr iead
        jsr ird
        sta ival
        jsr iabs
        jsr iexec
        jsr iwr
+       jmp inext

; ifast: zero page operands that land in 2600 RAM ($80-$ff) are the C64's
; own $80-$ff: run the instruction as it is. Carry set when done.
ifast   ldx iop
        lda icls,x
        and #$0f
        cmp #1
        beq ifzp
        cmp #2
        beq ifzx
        cmp #3
        beq ifzy
        clc
        rts
ifzp    lda io1
        bmi ifgo
        clc
        rts
ifzx    lda io1
        clc
        adc ix
        bmi ifgo
        clc
        rts
ifzy    lda io1
        clc
        adc iy
        bmi ifgo
        clc
        rts
ifgo    lda iop
        sta ibuf
        lda io1
        sta ibuf+1
        lda #$ea
        sta ibuf+2
        jsr iexec
        sec
        rts

; branches: bits 7-6 pick the flag (N V C Z), bit 5 the wanted value
h_br    lda iop
        rol
        rol
        rol
        and #3
        tax
        lda ip
        and ibmask,x
        beq +
        lda #$20
+       eor iop
        and #$20
        bne ++                   ; not taken
        lda ipc+1                ; taken: + 1 cycle, + 1 more across a page
        sta ival
        lda io1
        bpl +
        dec ipc+1
+       clc
        adc ipc
        sta ipc
        bcc +
        inc ipc+1
+       lda ipc+1
        cmp ival
        beq +
        inc ipend
+       inc ipend
        jmp inewpc
++      jmp inext
ibmask  !byte $80, $40, $01, $02

h_jmp   lda io1
        sta ipc
        lda io2
        sta ipc+1
        jmp inewpc
h_jmpi  lda io1                  ; JMP (ind), with the 6502 page wrap
        sta iea
        lda io2
        and #$1f
        sta iea+1
        jsr ird
        sta ival
        inc iea
        jsr ird
        sta ipc+1
        lda ival
        sta ipc
        jmp inewpc
h_jsr   jsr iflush               ; (the stack can be in the TIA: the time now)
        lda ipc                  ; push the address of the JSR's last byte
        sec
        sbc #1
        sta ival
        lda ipc+1
        sbc #0
        sta tval
        jsr epush
        lda ival
        sta tval
        jsr epush
        jmp h_jmp
h_rts   jsr epull
        lda tval
        sta ipc
        jsr epull
        lda tval
        sta ipc+1
        inc ipc
        bne +
        inc ipc+1
+       jmp inewpc
h_pha   jsr iflush               ; (the stack can be in the TIA: the time now)
        lda ia
        sta tval
        jsr epush
        jmp inext
h_php   jsr iflush               ; (the stack can be in the TIA: the time now)
        lda ip
        ora #$34
        sta tval
        jsr epush
        jmp inext
h_pla   jsr iflush               ; (the stack can be in the TIA: the time now)
        jsr epull
        lda tval
        sta ival
        lda #$ad                 ; LDA ival (sets N and Z)
        jmp ildv
h_tsx   lda fsp
        sta ival
        lda #$ae                 ; LDX ival
ildv    sta ibuf
        lda #<ival
        sta ibuf+1
        lda #>ival
        sta ibuf+2
        jsr iexec
        jmp inext
h_plp   jsr epull
        lda tval
        sta ip
        jmp inext
h_txs   lda ix
        sta fsp
        jmp inext
h_trap
!ifdef MULTI {
        lda iop                  ; BRK: a short JSR in some games (Joust); RTI comes back
        bne +
        lda ipc
        clc
        adc #1
        sta ival
        lda ipc+1
        adc #0
        sta tval
        jsr epush
        lda ival
        sta tval
        jsr epush
        lda ip
        ora #$34
        sta tval
        jsr epush
        ldx ibank
        lda bk_vl,x
        sta ipc
        lda bk_vh,x
        sta ipc+1
        jmp inewpc
+       cmp #$40                 ; RTI
        bne +
        jsr epull
        lda tval
        sta ip
        jsr epull
        lda tval
        sta ipc
        jsr epull
        lda tval
        sta ipc+1
        jmp inewpc
+
}
        lda ipc
        sta rlo
        lda ipc+1
        sta rhi
        jmp rt_trap

; iabs: ibuf = the op in absolute mode on ival: (op & $e3) | $0c
iabs    lda iop
        and #$e3
        ora #$0c
        sta ibuf
        lda #<ival
        sta ibuf+1
        lda #>ival
        sta ibuf+2
        rts

; iexec: run ibuf with the 2600 registers
iexec   lda ip
        pha
        lda ia
        ldx ix
        ldy iy
        plp
ibuf    !byte $ea, $ea, $ea
        php
        cld
        cli
        sta ia
        stx ix
        sty iy
        pla
        sta ip
        rts

; iead: iea = effective address of the operand (mode in icls bits 0-3)
iead    ldx iop
        lda icls,x
        and #$0f
        tax
        lda #0
        sta iea+1
        cpx #4
        bcs ++
        lda io1                  ; 1 zp, 2 zp,x, 3 zp,y
        cpx #2
        bcc +
        bne iz_y
        clc
        adc ix
        jmp +
iz_y    clc
        adc iy
+       sta iea
        rts
++      bne +                    ; 4 abs
        lda io1
        sta iea
        lda io2
        and #$1f
        sta iea+1
        rts
+       cpx #7
        bcs ++
        lda iy                   ; 5 abs,x  6 abs,y
        cpx #5
        bne +
        lda ix
+       clc
        adc io1
        sta iea
!ifdef MULTI {
        bcc +                    ; across a page: a cycle more, when it reads
        jsr icross
        sec
+
}
        lda io2
        adc #0
        and #$1f
        sta iea+1
        rts
++      bne +                    ; 7 (zp,x)
        lda io1
        clc
        adc ix
        tax
        lda $00,x
        sta iea
        inx
        lda $00,x
        and #$1f
        sta iea+1
        rts
+       ldx io1                  ; 8 (zp),y
        lda $00,x
        clc
        adc iy
        sta iea
!ifdef MULTI {
        bcc +
        txa
        pha
        jsr icross
        pla
        tax
        sec
+
}
        inx
        lda $00,x
        adc #0
        and #$1f
        sta iea+1
        rts

!ifdef MULTI {
; icross: a read across a page takes a cycle more (stores and INC... always do)
icross  ldx iop
        lda icls,x
        and #$f0
        cmp #$10
        bne +
        inc ipend
+       rts
}

; ird: A = the 2600 byte at iea
ird     lda iea+1
        and #$10
        bne ird_rom
        jsr iflush
        lda iea
        bmi ird_rr
        and #$3f                 ; TIA
!ifdef MULTI {
        tax
        lda iop
        and #$1c
        cmp #$04                 ; a zero page address? (ioread)
        beq +
        txa
        ora #$80
        tax
+       txa
}
        jsr ioread
        lda tval
        rts
ird_rr  lda iea+1
        and #$02
        bne +
        ldx iea                  ; RAM ($80-$ff)
        lda $00,x
        rts
+       lda iea                  ; RIOT
        and #$1f
        ora #$40
        jsr ioread
        lda tval
        rts
ird_rom
!ifdef MULTI {
        lda iea+1                ; the bank at $f000: its last 6 bytes are the C64's
        and #$0f                 ; vectors there
        cmp #$0f
        bne +
        ldx iea
        cpx #$fa
        bcc +
        lda ilbh
        cmp #$f0
        bne +
        lda bk_v6 - $fa,x
        rts
+
}
        jsr ihot                 ; (ifp points at the instruction: keep it)
        lda ifp
        pha
        lda ifp+1
        pha
        lda iea
        ldx iea+1
        jsr imap
        ldy #0
        jsr irb
        tay
        pla
        sta ifp+1
        pla
        sta ifp
        tya
        rts

; iwr: store ival at iea
iwr     lda iea+1
        and #$10
!ifdef MULTI {
        beq +
        lda bk_sc                ; the Superchip's RAM: written at $1000-$107f
        beq ihot
        lda iea+1
        and #$0f
        bne ihot
        ldx iea
        bmi ihot
        lda ival
        jmp scw_x
+
} else {
        bne ihot                 ; ROM: only the bank switch matters
}
        jsr iflush
        lda ival
        sta tval
        lda iea
        bmi iwr_rr
        and #$3f                 ; TIA
        jmp iowrite
iwr_rr  lda iea+1
        and #$02
        bne +
        ldx iea                  ; RAM
        lda ival
        sta $00,x
        rts
+       lda iea                  ; RIOT
        and #$1f
        ora #$40
        jmp iowrite

; ihot: an access to $1ff4-$1ffb selects that bank after this instruction
ihot    lda iea+1
        and #$0f
        cmp #$0f
        bne +
        lda iea
        sec
!ifdef MULTI {
        sbc bk_hot
        cmp bk_n
} else {
        sbc #$f4
        cmp #8
}
        bcs +
        sta inewb
+       rts

; ispin: LDA INTIM / BNE back (a timer wait): jump the clock to the end.
; Carry set when handled.
ispin   lda io2                  ; RIOT, register & 5 = 4 (INTIM)?
        and #$12
        cmp #$02
        bne ++
        lda io1
        bpl ++
        and #$05
        cmp #$04
        bne ++
        ldy #3                   ; next: BNE -5?
        jsr irb
        cmp #$d0
        bne ++
        iny
        jsr irb
        cmp #$fb
        bne ++
        lda #4
        sta spa
        lda ipc                  ; the branch back crosses a page when
        clc                      ; LDA and the end of the BNE differ: +1
        adc #5
        lda ipc+1
        adc #0
        cmp ipc+1
        lda #7
        bcc +
        beq +
        lda #8
+       sta spp
        jsr iflush
        jsr spin_intim
        lda #0
        sta ia
        lda ip
        and #$7d
        ora #$02
        sta ip
        lda ipc
        clc
        adc #5
        sta ipc
        bcc +
        inc ipc+1
+       sec
        rts
++      clc
        rts

; iwload: copy window bank A (index into the wn_ tables) from the REU
iwload  sta iwbank
        tax
        lda #$ff                 ; fill $f000-$fff9 with $ff (the gaps)
        ldy #$f9
-       sta $ff00,y
        dey
        cpy #$ff
        bne -
        ldy #$f0
        sty iwf+2
        ldy #0
iwf     sta $f000,y
        iny
        bne iwf
        inc iwf+2
        ldy iwf+2
        cpy #$ff
        bne iwf - 2
        ldy #0
        lda #0                   ; content -> $f000
        sta $df02
        lda #$f0
        sta $df03
        lda wn_ol,x
        sta $df04
        lda wn_om,x
        sta $df05
        lda wn_oh,x
        sta $df06
        lda wn_ll,x
        sta $df07
        lda wn_lh,x
        sta $df08
        lda #0
        sta $df0a
        lda #$91                 ; REU -> C64, now
        sta $df01
        lda #$80                 ; stubs ($f80-$ff9) -> $ff80: stored
        sta $df02                ; right after the content
        lda #$ff
        sta $df03
        lda wn_ol,x
        clc
        adc wn_ll,x
        sta $df04
        lda wn_om,x
        adc wn_lh,x
        sta $df05
        lda wn_oh,x
        adc #0
        sta $df06
        lda #$7a
        sta $df07
        lda #0
        sta $df08
        lda #$91
        sta $df01
        lda #<OVL                ; the converted code -> OVL: stored after
        sta $df02                ; the stubs
        lda #>OVL
        sta $df03
        lda wn_ll,x              ; REU offset + content + $7a
        clc
        adc #$7a
        sta iea
        lda wn_lh,x
        adc #0
        sta iea+1
        lda wn_ol,x
        clc
        adc iea
        sta $df04
        lda wn_om,x
        adc iea+1
        sta $df05
        lda wn_oh,x
        adc #0
        sta $df06
        lda wn_cl,x
        sta $df07
        lda wn_ch,x
        sta $df08
        ora wn_cl,x
        beq +
        lda #$91
        sta $df01
+       rts

ipc     !word 0              ; 2600 program counter
iea     !word 0              ; effective address
ia      !byte 0              ; 2600 A, X, Y, P while interpreting
ix      !byte 0
iy      !byte 0
ip      !byte 0
iop     !byte 0              ; instruction bytes
io1     !byte 0
io2     !byte 0
ibank   !byte 0              ; bank being run
inewb   !byte $ff            ; bank switch requested by this instruction ($ff none)
iio     !byte 0              ; current bank's image is under I/O
ival    !byte 0              ; operand value (the native op works on it)
ipend   !byte 0              ; cycles not yet passed on
ilbl    !byte 0                  ; current bank: low part base, stub base
ilbh    !byte 0
itbl    !byte 0
itbh    !byte 0
iwbank  !byte $ff                ; window bank loaded ($ff: none)

