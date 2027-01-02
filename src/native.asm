; C64U 2600 LOADER - native code for the interpreted banks: the way in and out
; by Chris Kewl
;
; tools/native.py converts the busiest code of the banks that run in the
; interpreter (Strike Zone: banks 1, 2 and 6, called every frame) and puts
; it, with this, in the bank 0 image's code bytes ($1000-$1fff: bank 0 runs
; as converted code elsewhere, so only its data is read there). The
; interpreter asks nlook at every jump, branch, call and return; a place
; the native code doesn't cover (nexit) goes back to the interpreter.
; In 8K and 16K games (MULTI, tools/multi.py) the same runs the busiest code of
; every bank, and is part of the engine.
; Registers move through ia/ix/iy/ip, as between the interpreter and bank 0.

; nlook: is there native code for 2600 address ipc in bank ibank?
nlook   jsr iflush               ; (the interpreter's cycles so far)
        lda ipc+1
!ifdef MULTI {
        and #$10                 ; code in the 2600's RAM?
        beq nmiss
        lda ipc+1
}
        and #$0f
        sta ival
        lda ibank
        asl
        asl
        asl
        asl
!ifdef MULTI {
        adc #$10                 ; (0 is an empty place, and there's a bank 0; carry is clear)
}
        ora ival
        sta ival                 ; key: bank * 16 + address bits 8-11
        eor ipc
        and #NATMASK
        tay
-       lda natkh,y
        beq nmiss
        cmp ival
        bne +
        lda natkl,y
        cmp ipc
        beq nhit
+       iny
        tya
        and #NATMASK
        tay
        jmp -
nmiss   jmp inewpc0
nhit    lda natjl,y
        sta jvec
        lda natjh,y
        sta jvec+1
        lda ip
        and #$fb                 ; (interrupts stay on)
        pha
        lda ia
        ldx ix
        ldy iy
        plp
        jmp (jvec)

!ifdef MULTI {
; nexit: JSR nexit, then the 2600 address with the bank in bits 13-15:
; interpret from there
nexit   php
        cld
        sta ia
        stx ix
        sty iy
        pla
        sta ip
        pla
        sta jvec
        pla
        sta jvec+1
        ldy #1
        lda (jvec),y
        sta ipc
        iny
        lda (jvec),y
        tay
        lsr
        lsr
        lsr
        lsr
        lsr
        tax
        stx ibank
        tya
        and #$1f
        ora bk_hi,x              ; (where this bank thinks it is)
        sta ipc+1
        lda ionew
        bne +
        jmp inewpc0
+       dec ionew
        lda jvec
        clc
        adc #3
        sta ionel
        lda jvec+1
        adc #0
        sta ioneh
        jsr isel
        jsr imapc
        lda #$80
        sta ione
        jmp iloop
; nione: as nexit, for just one instruction: the native code goes on after the address
nione   php
        inc ionew
        jmp nexit + 1
ionew   !byte 0

; ncall: JSR ncall, then: cycles, the address to push, where its code is
ncall   php
        cld
        sta ia
        stx ix
        sty iy
        pla
        sta ip
        pla
        sta jvec
        pla
        sta jvec+1
        ldy #1
        lda (jvec),y
        sta ival                 ; (the 2600 writes the stack in the call's last cycles:
        iny                      ; only matters inside the TIA)
        lda (jvec),y
        sta ipc
        iny
        lda (jvec),y
        sta ipc+1
        iny
        lda (jvec),y
        tax
        iny
        lda (jvec),y
        sta jvec+1
        stx jvec
        lda ival
        jsr addc
        lda ipc+1
        sta tval
        jsr epush
        lda ipc
        sta tval
        jsr epush
nret    lda ip
        and #$fb                 ; (interrupts stay on)
        pha
        lda ia
        ldx ix
        ldy iy
        plp
        jmp (jvec)

; nrts0-nrts3: a converted RTS of bank 0-3
nrts0   php
        sta ia
        lda #0
        beq nrtsb
nrts1   php
        sta ia
        lda #1
        bne nrtsb
nrts2   php
        sta ia
        lda #2
        bne nrtsb
nrts3   php
        sta ia
        lda #3
nrtsb   cld
        sta ibank
        stx ix
        sty iy
        pla
        sta ip
        jsr epull
        lda tval
        sta ipc
        jsr epull
        lda tval
        sta ipc+1
        inc ipc
        bne +
        inc ipc+1
+       jmp nlook

} else {
; nexit: JSR nexit, then the 2600 address: interpret from there
nexit   php
        cld
        sta ia
        stx ix
        sty iy
        pla
        sta ip
        pla
        sta jvec
        pla
        sta jvec+1
        ldy #1
        lda (jvec),y
        sta ipc
        iny
        lda (jvec),y
        sta ipc+1
        jmp inewpc0

; nrts: a converted RTS: native code at the return address, or interpret
nrts    php
        cld
        sta ia
        stx ix
        sty iy
        pla
        sta ip
        jsr epull
        lda tval
        sta ipc
        jsr epull
        lda tval
        sta ipc+1
        inc ipc
        bne +
        inc ipc+1
+       jmp nlook

}

; NIOR: a read from a bank image under the I/O area ($d000-$dfff)
!macro NIOR .op, .a {
        sei
        dec $01
        !byte .op, <(.a), >(.a)
        php
        inc $01
        plp
        cli
}
