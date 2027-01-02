; C64U 2600 LOADER - start-up for bank-switched games: check for the REU
; and unpack the window banks into it. Assembled into the start-up area of
; the .prg (below the picture end), so it is gone once the game runs.
; by Chris Kewl

; reuinit (start-up, I/O on): check for the REU, store the window banks
reuinit ldx #6                   ; the overlay (viewer, screenshots) -> REU
-       lda ovregs,x
        sta $df02,x
        dex
        bpl -
        lda #0
        sta $df0a
        lda #$90
        sta $df01
!ifndef MULTI {
        ldx #127                 ; resident banks' stub area -> ITAIL
-       lda TAILTMP,x
        sta ITAIL,x
        dex
        bpl -
}
        php                      ; resident banks -> $d000 (RAM under I/O)
        sei
        lda #<RESIOLZ
        sta zs
        lda #>RESIOLZ
        sta zs+1
        lda #0
        sta zd
        lda #$d0
        sta zd+1
        lda #$34
        sta $01
        jsr lzdec
        lda #$37
        sta $01
        plp
        lda #$55
        sta $df02
        cmp $df02
        bne +
        lda #$aa
        sta $df02
        cmp $df02
        beq ++
+       jmp noreu
++      php                      ; KERNAL out: unpack into the RAM at $e000
        sei
        lda $01
        pha
        lda #$35
        sta $01
        ldx #0
rzloop  stx rzi
        lda wn_zl,x              ; unpack bank x's data to $e000
        clc
        adc #<REULZ
        sta zs
        lda wn_zh,x
        adc #>REULZ
        sta zs+1
        lda #0
        sta zd
        lda #$e0
        sta zd+1
        jsr lzdec
        ldx rzi                  ; and store it in the REU
        lda #0
        sta $df02
        sta $df0a
        lda #$e0
        sta $df03
        lda wn_ol,x
        sta $df04
        lda wn_om,x
        sta $df05
        lda wn_oh,x
        sta $df06
        lda wn_tl,x              ; content, stub area, converted code
        sta $df07
        lda wn_th,x
        sta $df08
        lda #$90                 ; C64 -> REU, now
        sta $df01
        inx
        cpx #NWIN
        beq +
        jmp rzloop
+       pla
        sta $01
        plp
        lda #$ff
        sta iwbank
        rts

; lzdec: unpack the stream at zs to zd (tools/lz.py format)
zs      = $fb
zd      = $fd
zm      = $f9
lzdec   ldy #0
        lda (zs),y
        inc zs
        bne +
        inc zs+1
+       cmp #$ff
        beq lzend
        cmp #$80
        bcs lzmat
        tax                      ; literal run: A + 1 bytes
        inx
-       lda (zs),y
        sta (zd),y
        inc zs
        bne +
        inc zs+1
+       inc zd
        bne +
        inc zd+1
+       dex
        bne -
        jmp lzdec
lzmat   sbc #$80 - 3             ; (carry set) match: A - $80 + 3 bytes
        tax
        lda zd                   ; from zd - distance
        sec
        sbc (zs),y
        sta zm
        iny
        lda zd+1
        sbc (zs),y
        sta zm+1
        dey
        lda zs
        clc
        adc #2
        sta zs
        bcc +
        inc zs+1
+
-       lda (zm),y
        sta (zd),y
        inc zm
        bne +
        inc zm+1
+       inc zd
        bne +
        inc zd+1
+       dex
        bne -
        jmp lzdec
lzend   rts
rzi     !byte 0

noreu   ldx #15
        lda #<t_nreu1
        ldy #>t_nreu1
        jsr ctext
        ldx #17
        lda #<t_nreu2
        ldy #>t_nreu2
        jsr ctext
        ldx #18
        lda #<t_nreu3
        ldy #>t_nreu3
        jsr ctext
-       jmp -

t_nreu1 !scr "this game needs the reu", 0
t_nreu2 !scr "turn on ram expansion unit", 0
t_nreu3 !scr "in the c64u menu (f2)", 0
ovregs  !byte <OVIMG, >OVIMG, <OVREU, >OVREU, ^OVREU, <(ovend - OVRUN), >(ovend - OVRUN)
