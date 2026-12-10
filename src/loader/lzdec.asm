; lzdec: unpack tools/lz.py data from (zs) to (zd); zs ends after the stream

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
