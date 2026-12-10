; C64U 2600 LOADER - start-up only: speed measurement, SID table for NTSC,
; loading screen text. Bank-switched games: in the screen-bank area (OVL),
; which is free until the game runs.
; by Chris Kewl

; sn_ntsc: the SID frequency table is built for a PAL clock (985248 Hz).
; On NTSC (1022727 Hz) scale it by 0.9644 (1 - 1/32 - 1/256 - 1/2048),
; within 0.1% of the true 0.9634, so notes keep their pitch.
sn_ntsc lda cpl
        cmp #63
        beq +++
        lda #85                  ; NTSC: timer-mode picture position
        sta offset               ; (found centered on hardware)
        sta offs+2
        lda #MSGNTSC             ; status text higher (shorter NTSC frame)
        sta msgrow
        jsr sqntsc
        ldx #0
-       lda sn_fhi,x             ; v = hi:lo (result in a1:a0, original in so1:so0)
        sta a1
        sta so1
        lda sn_flo,x
        sta a0
        sta so0
        ldy #5                   ; t = v >> 5
        jsr sn_shr
        jsr sn_sub
        ldy #8                   ; t = v >> 8
        jsr sn_shr
        jsr sn_sub
        ldy #11
        jsr sn_shr
        jsr sn_sub
        inx
        bne -
+++     rts
sn_shr  lda so1                  ; d1:d0 = original v >> Y
        sta d1
        lda so0
        sta d0
-       lsr d1
        ror d0
        dey
        bne -
        rts
so0     !byte 0
so1     !byte 0
sn_sub  lda a0                   ; table entry = a - d (running result)
        sec
        sbc d0
        sta a0
        sta sn_flo,x
        lda a1
        sbc d1
        sta a1
        sta sn_fhi,x
        rts

; calib2: run DRAW 128 times from raster line 20, count the raster lines it
; takes, and set period so DRAW's nominal length fits that measurement:
; period = dlen * 128 / lines  (dlen = DRAW's nominal cycles + call overhead)
calib2  lda ssum
        clc
        adc rpad
        sta a0
        lda ssum+1
        adc #0
        sta a1
        lda a0
        clc
        adc #36                  ; jsr/rts, end writes, loop overhead
        sta a0
        bcc +
        inc a1
+       lda #0
        sta a2
        ldx #7                   ; * 128
-       asl a0
        rol a1
        rol a2
        dex
        bne -
-       jsr rdl                  ; start on line 20, not 276 (no wrap)
        cmp #20
        bne -
        bit $d011
        bmi -
        ldx #128
-       txa
        pha
        ldy #0
        jsr DRAW
        pla
        tax
        dex
        bne -
        jsr rdl
        sec
        sbc #20
        beq +                    ; nonsense: keep the old period
        sta d0
        lda #0
        sta d1
        jsr divide
        lda a1                   ; sanity: 2048..8191
        cmp #8
        bcc +
        cmp #$20
        bcs +
        lda a0
        sta period
        lda a1
        sta period+1
+       rts

; calib: period = turbo cycles per raster line (from render test 3)
calib   lda #30
        sta tgt
        jsr search
        lda lo
        sta na
        lda lo+1
        sta na+1
        lda #130
        sta tgt
        jsr search
        lda lo
        sec
        sbc na
        sta a0
        lda lo+1
        sbc na+1
        sta a1
        lda #0
        sta a2
        asl a0
        rol a1
        rol a2
        lda a0
        clc
        adc #12
        sta a0
        bcc +
        inc a1
        bne +
        inc a2
+       lda #25
        sta d0
        lda #0
        sta d1
        jsr divide
        lda a0
        sta period
        lda a1
        sta period+1
        rts

search  lda #1
        sta lo
        lda #0
        sta lo+1
        lda #<65000
        sta hi
        lda #>65000
        sta hi+1
sloop   lda lo
        cmp hi
        lda lo+1
        sbc hi+1
        bcs sdone
        clc
        lda lo
        adc hi
        sta mid
        lda lo+1
        adc hi+1
        ror
        sta mid+1
        ror mid
        jsr test
        cmp tgt
        bcc +
        lda mid
        sta hi
        lda mid+1
        sta hi+1
        jmp sloop
+       lda mid
        clc
        adc #1
        sta lo
        lda mid+1
        adc #0
        sta lo+1
        jmp sloop
sdone   rts

