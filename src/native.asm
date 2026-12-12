; C64U 2600 LOADER - native code for the interpreted banks: the way in and out
; by Chris Kewl
;
; tools/native.py converts the busiest code of the banks that run in the
; interpreter (Strike Zone: banks 1, 2 and 6, called every frame) and puts
; it, with this, in the bank 0 image's code bytes ($1000-$1fff: bank 0 runs
; as converted code elsewhere, so only its data is read there). The
; interpreter asks nlook at every jump, branch, call and return; a place
; the native code doesn't cover (nexit) goes back to the interpreter.
; Registers move through ia/ix/iy/ip, as between the interpreter and bank 0.

; nlook: is there native code for 2600 address ipc in bank ibank?
nlook   jsr iflush               ; (the interpreter's cycles so far)
        lda ipc+1
        and #$0f
        sta ival
        lda ibank
        asl
        asl
        asl
        asl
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
