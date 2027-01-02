; C64U 2600 LOADER - macros used by translated code (recomp.py output)
; by Chris Kewl
; Also assembled with the converted screen banks of bank-switched games,
; which see the main program only through its labels.

!macro ADDC .n {                 ; keeps A and the flags
        jsr addc_tab + (.n - 1) * 7
}
!macro ADDCF .n {                ; A is dead here: keeps the flags only
        php                      ; (before the LDA, which changes N and Z)
        lda #.n
        jsr addcf
        plp
}
!macro IOWR .n, .r {
        php
        pha
        lda #.r
        sta wreg
        lda #.n
        jsr iow
        pla
        plp
}
!macro IOWRX .n, .r {
        php
        pha
        lda #.n
        jsr addc
        lda #.r
        jsr iowrite_x
        pla
        plp
}
!macro IOWRY .n, .r {
        php
        pha
        lda #.n
        jsr addc
        lda #.r
        jsr iowrite_y
        pla
        plp
}
!macro IORD .n, .r {
        php
        pha
        lda #.n
        jsr addc
        lda #.r
        jsr ioread
        pla
        plp
}
!macro IORDX .n, .r {
        php
        pha
        lda #.n
        jsr addc
        lda #.r
        jsr ioread_x
        pla
        plp
}
!macro IORDY .n, .r {
        php
        pha
        lda #.n
        jsr addc
        lda #.r
        jsr ioread_y
        pla
        plp
}
!macro SPIN .a, .p {
        php
        pha
        lda #.a
        sta spa
        lda #.p
        sta spp
        jsr spin_intim
        pla
        plp
        lda #0                   ; the loop ended reading 0
}
!macro EPUSHW .a {
        php
        pha
        lda #>.a
        sta tval
        jsr epush
        lda #<.a
        sta tval
        jsr epush
        pla
        plp
}
!macro EPHA {
        php
        sta tval
        pha
        jsr epush
        pla
        plp
}
!macro EPHP {
        stx sx
        php
        pha
        tsx
        lda $0102,x
        ora #$34                 ; (interrupts off, as every 2600 game has them)
        sta tval
        jsr epush
        ldx sx
        pla
        plp
}
!macro EPLA {
        php
        jsr epull
        plp
        lda tval
}
!macro EPLP {
        sta sa
        jsr epull
        lda tval
        pha
        lda sa
        plp
}

!macro BANKGO .b, .pc {          ; translated code: run bank .b from .pc
        php
        sta ia
        lda #.b
        sta ibank
        lda #<.pc
        sta ipc
        lda #>.pc
        sta ipc+1
        jmp ienter
}

; IZYR: (zp),y read in a converted screen bank: pointers into ROM ($1xxx)
; read the window copy at $Fxxx
!macro IZYR .op, .z {
        php
        pha
        lda .z
        sta .smc+1
        lda .z+1
        and #$10
        beq .ram
        lda .z+1
        ora #$f0
        bne .set
.ram    lda .z+1
.set    sta .smc+2
        pla
        plp
.smc    !byte .op + 8, 0, 0      ; the same op, absolute,Y
}
