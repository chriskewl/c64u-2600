; C64U 2600 LOADER - vtrack's end: which objects show now (render.asm)
; by Chris Kewl

vt_sh   lda kk2                  ; all of them showing already?
        and #$13
        cmp #$13
        beq vt_shx
        lda tvd                  ; which objects show now
        lsr
        lda tgl
        bcc +
        lda tgl+2
+       beq +
        lda #$01
        ora kk2
        sta kk2
+       lda tvd+1
        lsr
        lda tgl+1
        bcc +
        lda tgl+3
+       beq +
        lda #$02
        ora kk2
        sta kk2
+       lda tvd+2
        lsr
        lda tgl+4
        bcc +
        lda tgl+5
+       and #2
        beq +
        lda #$10
        ora kk2
        sta kk2
+
vt_shx  rts
