; C64U 2600 LOADER - pictures: F5 SHOTS (the viewer: the engine shows them,
; ovl.asm) and the screenshots a game took with F7, written to screenshots/
; as .fpi files when the game is left (docs/loader.md, Screenshots)
; by Chris Kewl

PICBANK  = $10                   ; viewer pictures: REU slots (as ovl.asm),
SHOTBANK = $20                   ; a game's screenshots, waiting to be saved
MAXSHOT  = 16
MAXPIC   = 32                    ; slots the viewer shows
PICBUF   = BUFB                  ; a picture: 80 columns x 192 (15360 bytes),
ROWBUF   = PICBUF + $3c00        ; over the chunk buffer and IBUF (ilgame
CTMP     = ROWBUF + $600         ; is cleared); 8 .fpi rows (a read); one
                                 ; column or row
FPIY     = 32                    ; the picture's first row in an .fpi (of 256)

; ------------------------------------------------------------------ paths
; getpaths (start-up, in the games folder): gpath = this folder (GET_PATH),
; spath = its parent's screenshots folder
getpaths
        lda #$12                 ; GET_PATH
        jsr cmd2
        lda #<gpath
        sta dp
        lda #>gpath
        sta dp+1
        lda #0
        sta cnt
        sta cnt+1
        jsr udo
        ldx cnt
        cpx #95
        bcc +
        ldx #95
+       lda #0
        sta gpath,x
        txa                      ; the parent: back over a last / and the
        beq gp_copy              ; folder name to the / before it
        dex
        lda gpath,x
        cmp #'/'
        bne +
        dex
+
-       cpx #$ff
        beq gp_copy
        lda gpath,x
        cmp #'/'
        beq gp_copy
        dex
        jmp -
gp_copy inx                      ; spath = gpath up to that /, + screenshots
        stx tt
        ldy #0
-       cpy tt
        beq +
        lda gpath,y
        sta spath,y
        iny
        bne -
+       ldx #0
-       lda s_shots,x
        sta spath,y
        beq +
        iny
        inx
        bne -
+       rts

; cdgames / cdshots: CHANGE_DIR to the games / screenshots folder; carry
; set if it failed
cdgames lda #<gpath
        ldy #>gpath
        jmp cdpath
cdshots lda #<spath
        ldy #>spath
cdpath  sta sp
        sty sp+1
        lda #$11
        jsr cmd2
        jsr addstr
        jmp cdsend

; ------------------------------------------------------------------ names
; mkbase: the game at cur: its file name before the dot, upper case -> bname,
; blen
mkbase  lda cur
        jsr gameptr
        ldy #0
-       lda (tp),y
        beq +
        cmp #'.'
        beq +
        jsr upc
        sta bname,y
        iny
        cpy #31
        bne -
+       sty blen
        rts

; mkname: A = screenshot number -> fnbuf: the game's name, cut so it and the
; number make at most 16, then the number, then .FPI (0-terminated)
mkname  jsr numstr
        lda #16
        sec
        sbc ndg
        cmp blen
        bcc +
        lda blen
+       sta tt
        ldy #0
-       cpy tt
        beq +
        lda bname,y
        sta fnbuf,y
        iny
        bne -
+       ldx #0
-       cpx ndg
        beq +
        lda dg,x
        sta fnbuf,y
        iny
        inx
        bne -
+       ldx #0
-       lda s_fpi,x
        sta fnbuf,y
        beq +
        iny
        inx
        bne -
+       rts

; numstr: A (1-255) -> dg (ASCII digits), ndg (how many)
numstr  ldx #0
-       cmp #100
        bcc +
        sbc #100
        inx
        bne -
+       stx d100
        ldx #0
-       cmp #10
        bcc +
        sbc #10
        inx
        bne -
+       stx d10
        sta d1
        ldy #0
        lda d100
        beq +
        ora #$30
        sta dg,y
        iny
+       lda d100
        ora d10
        beq +
        lda d10
        ora #$30
        sta dg,y
        iny
+       lda d1
        ora #$30
        sta dg,y
        iny
        sty ndg
        rts

; upc: A upper case (a-z)
upc     cmp #'a'
        bcc +
        cmp #'z' + 1
        bcs +
        and #$df
+       rts

; ------------------------------------------------------------------ scan
; shotscan: the game at cur: its screenshots in screenshots/ -> nshot, shnum
; (their numbers, lowest first), shmax (the highest)
shotscan
        lda #0
        sta nshot
        sta shmax
        jsr mkbase
        jsr cdshots
        bcs ss_end
        lda #$13                 ; OPEN_DIR
        jsr cmd2
        lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jsr udo
        jsr uok
        bcs ss_back
        lda #$14                 ; READ_DIR: one packet per entry
        jsr cmd2
        jsr ucmd
ss_next lda #<entry
        sta dp
        lda #>entry
        sta dp+1
        lda #0
        sta cnt
        sta cnt+1
        jsr uread
        lda cnt
        cmp #2
        bcc +
        jsr ssparse
+       jsr uack
        cmp #$30
        bne ss_back
        jsr unext
        jmp ss_next
ss_back jsr cdgames
ss_end  rts

; ssparse: the entry (attribute, then the name, cnt bytes): one of this
; game's screenshots? (NAME + number + .FPI, the name cut as mkname does)
sp_no   rts
ssparse lda cnt+1
        bne sp_no
        ldx cnt
        dex
        stx nl                   ; the name's length
        cpx #6
        bcc sp_no
        lda entry,x              ; .FPI at the end
        jsr upc
        cmp #'I'
        bne sp_no
        dex
        lda entry,x
        jsr upc
        cmp #'P'
        bne sp_no
        dex
        lda entry,x
        jsr upc
        cmp #'F'
        bne sp_no
        dex
        lda entry,x
        cmp #'.'
        bne sp_no
        stx dpos
        ldy #0                   ; the digits before it
-       dex
        beq +
        lda entry,x
        cmp #'0'
        bcc +
        cmp #'9' + 1
        bcs +
        iny
        jmp -
+       cpx #0                   ; (x = the name part's length)
        beq sp_no
        cpy #0
        beq sp_no
        cpy #4
        bcs sp_no
        sty ndg
        stx pl
        lda #16                  ; its length must be what mkname makes
        sec
        sbc ndg
        cmp blen
        bcc +
        lda blen
+       cmp pl
        bne sp_no
        ldx #0
-       lda entry+1,x
        jsr upc
        cmp bname,x
        bne sp_no
        inx
        cpx pl
        bne -
        lda #0                   ; the number
        sta snum
        ldx pl
-       inx
        cpx dpos
        beq +
        lda snum
        asl
        sta tt
        asl
        asl
        clc
        adc tt
        sta snum
        lda entry,x
        and #$0f
        clc
        adc snum
        sta snum
        jmp -
+       lda snum
        bne +
        rts
+       cmp shmax
        bcc +
        sta shmax
+       ldx nshot                ; into shnum, in order
        cpx #MAXPIC
        bcc +
        rts
+
-       txa
        beq +
        lda shnum-1,x
        cmp snum
        bcc +
        sta shnum,x
        dex
        jmp -
+       lda snum
        sta shnum,x
        inc nshot
        rts

; ------------------------------------------------------------------ the viewer
; picview (F5 SHOTS): the game is built as to play (the engine shows the
; pictures), then its own pictures (the P section) and its screenshots go to
; the REU's picture slots, and it starts with the number to show
picview lda #<t_loadpic          ; LOADING PICTURES
        ldy #>t_loadpic
        jsr sbmsg
        lda cur
        jsr gameptr
        jsr readhdr
        bcc +
        jmp lderr
+       jsr bldgame
        lda #0
        sta nslot
        jsr gamepics
        lda nslot
        sta flagc26+7
        jsr shotpics
        lda nslot
        sta flagc26+5
        lda #0
        sta flagc26+6
        lda #1
        sta wasview
        jmp launch

; gamepics: the P section (in the REU with the file): each picture, packed
; and scrambled on its own (160 x 192, left pixel in the high nibble, row by
; row), -> the next slot
gamepics
        lda #'P'
        jsr secfind
        bcc +
        rts
+       lda goff
        sta pgoff
        lda goff+1
        sta pgoff+1
        lda glen
        sta pglen
        lda glen+1
        sta pglen+1
        lda #FILBANK
        sta fbank
        lda pgoff
        sta rp
        lda pgoff+1
        sta rp+1
        lda #1 + 3 * MAXPIC      ; the count and the offsets
        jsr gfetch
        ldx #1 + 3 * MAXPIC - 1
-       lda BUFA,x
        sta phead,x
        dex
        bpl -
        lda phead
        cmp #MAXPIC
        bcc +
        lda #MAXPIC
+       sta npg
        lda #0
        sta pgi
gp_next lda pgi
        cmp npg
        bcc +
        rts
+       asl                      ; its offset and the next one's (or the end)
        adc pgi
        tax
        lda phead+1,x
        clc
        adc pgoff
        sta goff
        lda phead+2,x
        adc pgoff+1
        sta goff+1
        lda #0
        sta goff+2
        ldy pgi
        iny
        cpy npg
        bcs +
        lda phead+4,x
        sec
        sbc phead+1,x
        sta glen
        lda phead+5,x
        sbc phead+2,x
        sta glen+1
        jmp ++
+       lda pglen
        sec
        sbc phead+1,x
        sta glen
        lda pglen+1
        sbc phead+2,x
        sta glen+1
++      lda #0
        sta glen+2
        jsr descram
        lda goff
        sta rp
        lda goff+1
        sta rp+1
        lda glen
        ldx glen+1
        jsr gfetchn
        lda #<BUFA
        sta zs
        lda #>BUFA
        sta zs+1
        lda #<PICBUF
        sta zd
        lda #>PICBUF
        sta zd+1
        jsr lzdec
        jsr p2slot
        inc nslot
        inc pgi
        jmp gp_next

; p2slot: PICBUF row by row (the P format) -> slot nslot, a column at a time
; (nibbles swapped: the engine's left pixel is the low nibble)
p2slot  lda nslot
        jsr slotreu
        lda #0
        sta pcx
-       lda #<PICBUF
        clc
        adc pcx
        sta zs
        lda #>PICBUF
        adc #0
        sta zs+1
        ldx #0
--      ldy #0
        lda (zs),y
        asl                      ; swap the nibbles
        adc #$80
        rol
        asl
        adc #$80
        rol
        sta CTMP,x
        lda zs
        clc
        adc #80
        sta zs
        bcc +
        inc zs+1
+       inx
        cpx #192
        bne --
        lda #<CTMP
        ldy #>CTMP
        ldx pcx
        jsr coldma
        inc pcx
        lda pcx
        cmp #80
        bne -
        rts

; shotpics: the game's screenshots (shnum, from shotscan) -> the next slots
shotpics
        lda #0
        sta pgi
        jsr cdshots
        bcc sh_next
        rts
sh_next lda pgi
        cmp nshot
        bcs sh_end
        lda nslot
        cmp #MAXPIC
        bcs sh_end
        ldx pgi
        lda shnum,x
        jsr mkname
        jsr fpiread
        bcs +
        jsr pb2slot
        inc nslot
+       inc pgi
        jmp sh_next
sh_end  jmp cdgames

; fpiread: the .fpi fnbuf (in this folder) -> PICBUF, every other pixel of the
; picture's rows (as the engine drew it); carry set if it can't be read
fpiread lda #$02                 ; OPEN_FILE, read
        jsr cmd2
        lda #$01
        jsr addch
        lda #<fnbuf
        sta sp
        lda #>fnbuf
        sta sp+1
        jsr addstr
        lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jsr udo
        jsr uok
        bcc +
        rts
+       lda #16                  ; the header
        ldx #<junk
        jsr fread
        lda #0
        sta prow
fr_blk  lda #$04                 ; READ_DATA: 8 rows at a time (fewer
        jsr cmd2                 ; commands: each one waits for the C64U)
        lda #<$600
        jsr addch
        lda #>$600
        jsr addch
        lda #<ROWBUF
        sta dp
        lda #>ROWBUF
        sta dp+1
        lda #0
        sta cnt
        sta cnt+1
        jsr udo
        lda #<ROWBUF
        sta fsrc
        lda #>ROWBUF
        sta fsrc+1
fr_row  ldy #191                 ; this row -> CTMP
-       lda (fsrc),y
        sta CTMP,y
        dey
        cpy #$ff
        bne -
        lda fsrc
        clc
        adc #192
        sta fsrc
        bcc +
        inc fsrc+1
+       lda prow
        sec
        sbc #FPIY
        bcc +
        cmp #192
        bcs +
        jsr cvrow
+       inc prow
        beq +
        lda prow
        and #7
        bne fr_row
        jmp fr_blk
+       jsr fclose
        clc
        rts
prow    !byte 0
fsrc    = zs                     ; (a pointer: lzdec's, free here)

; fread: A bytes of the open file -> X:page (junk's or ROWBUF's page)
fread   pha
        lda #$04                 ; READ_DATA
        jsr cmd2
        pla
        jsr addch
        lda #0
        jsr addch
        cpx #<junk
        bne +
        lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jmp ++
+       lda #<ROWBUF
        sta dp
        lda #>ROWBUF
        sta dp+1
++      lda #0
        sta cnt
        sta cnt+1
        jmp udo

; cvrow: CTMP (an .fpi row: 2 C64 pixels a 2600 pixel, the picture from
; byte 16) -> picture row A of PICBUF
cvrow   clc
        adc #<PICBUF
        sta zd
        lda #>PICBUF
        adc #0
        sta zd+1
        ldx #16
-       lda CTMP,x             ; left pixel: the first of its two
        lsr
        lsr
        lsr
        lsr
        sta tt
        lda CTMP+1,x           ; right pixel (high nibble)
        and #$f0
        ora tt
        ldy #0
        sta (zd),y
        lda zd
        clc
        adc #192
        sta zd
        bcc +
        inc zd+1
+       inx
        inx
        cpx #176
        bne -
        rts

; pb2slot / slot2pb: PICBUF (column by column) to / from slot nslot / A
pb2slot lda nslot
        jsr slotreu
        lda #$90
pbdma   sta pbcmd
        lda #<PICBUF
        sta pbsrc
        lda #>PICBUF
        sta pbsrc+1
        lda #0
        sta pcx
-       lda pbsrc
        ldy pbsrc+1
        ldx pcx
        jsr coldma2
        lda pbsrc
        clc
        adc #192
        sta pbsrc
        bcc +
        inc pbsrc+1
+       inc pcx
        lda pcx
        cmp #80
        bne -
        rts
slot2pb jsr slotreu
        lda #$91
        jmp pbdma

; slotreu: A = slot -> sbank, shi (slots: two a 64K bank, from slbank)
slotreu lsr
        tax
        lda #0
        ror
        sta shi
        txa
        clc
        adc slbank
        sta sbank
        rts

; coldma: 192 bytes at A/Y (C64) -> column X of the slot sbank / shi;
; coldma2: the same, the direction in pbcmd
coldma  pha
        lda #$90
        sta pbcmd
        pla
coldma2 sta $df02
        sty $df03
        lda #0
        sta $df04
        sta $df08
        sta $df0a
        txa
        clc
        adc shi
        sta $df05
        lda sbank
        sta $df06
        lda #192
        sta $df07
        lda pbcmd
        sta $df01
        rts

; ------------------------------------------------------------------ saving
; savshots (back from a game): the screenshots it took (REU LDRFLAG + 6
; says how many) -> screenshots/ as .fpi files, numbered after the highest
; already there
savshots
        lda #$ff                 ; (the instructions' buffer is gone)
        sta ilgame
        ldx #6
-       lda sscnt,x
        sta $df02,x
        dex
        bpl -
        lda #0
        sta $df0a
        lda #$91
        sta $df01
        lda nsave
        bne +
        rts
+       cmp #MAXSHOT + 1
        bcc +
        lda #MAXSHOT
        sta nsave
+       jsr shotscan
        jsr cdshots
        bcc +
        lda #<t_noshot
        ldy #>t_noshot
        jmp sv_msg
+       lda #0
        sta pgi
sv_next lda pgi
        cmp nsave
        bcs sv_done
        lda #<t_saving           ; SAVING SCREENSHOT n
        ldy #>t_saving
        jsr sbmsg
        lda #SHOTBANK
        sta slbank
        lda pgi
        jsr slot2pb
        lda #PICBANK
        sta slbank
        inc shmax
        lda shmax
        jsr mkname
        jsr fpiwrite
        inc pgi
        jmp sv_next
sv_done jsr cdgames
        lda #0                   ; saved: the count back to 0
        sta nsave
        ldx #6
-       lda sscnt,x
        sta $df02,x
        dex
        bpl -
        lda #0
        sta $df0a
        lda #$90
        sta $df01
        rts
sv_msg  jsr sbmsg
        jsr cdgames
        jmp sv_done
sscnt   !byte <nsave, >nsave, <(LDRFLAG + 6), >(LDRFLAG + 6), ^(LDRFLAG + 6), 1, 0

; sbmsg: the text at A/Y in the status bar (row 22), yellow
sbmsg   sta sp
        sty sp+1
        ldx #22
        lda #YELLOW
        jmp sbar

; fpiwrite: PICBUF -> a new .fpi fnbuf in this folder (FPIC header, 384 x
; 256, 4 bits a pixel; the picture at row FPIY, column 32, each pixel twice)
fpiwrite
        lda #$02                 ; OPEN_FILE: write, create (never over one)
        jsr cmd2
        lda #$06
        jsr addch
        lda #<fnbuf
        sta sp
        lda #>fnbuf
        sta sp+1
        jsr addstr
        lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jsr udo
        jsr uok
        bcc +
        rts
+       lda #$05                 ; the header
        jsr cmd2
        lda #0
        jsr addch
        jsr addch
        ldy #0                   ; (addch uses X)
-       lda fpihead,y
        jsr addch
        iny
        cpy #16
        bne -
        jsr fpisend
        lda #0
        sta prow
-       jsr fpirow
        inc prow
        bne -
        jmp fclose

; fpirow: .fpi row prow -> WRITE_DATA
fpirow  lda #$05
        jsr cmd2
        lda #0
        jsr addch
        jsr addch
        ldx #191
        lda #0
-       sta cmdbuf + 4,x
        dex
        cpx #$ff
        bne -
        lda prow
        sec
        sbc #FPIY
        bcc fpr_out
        cmp #192
        bcs fpr_out
        clc
        adc #<PICBUF
        sta zs
        lda #>PICBUF
        adc #0
        sta zs+1
        ldx #0
-       ldy #0
        lda (zs),y
        pha
        and #$0f                 ; left pixel (low nibble), twice
        tay
        lda dup,y
        sta cmdbuf + 4 + 16,x
        pla
        lsr
        lsr
        lsr
        lsr
        tay
        lda dup,y
        sta cmdbuf + 4 + 17,x
        lda zs
        clc
        adc #192
        sta zs
        bcc +
        inc zs+1
+       inx
        inx
        cpx #160
        bne -
fpr_out lda #4 + 192
        sta cmdlen
fpisend lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jsr udo
        jmp uok

dup     !byte $00, $11, $22, $33, $44, $55, $66, $77, $88, $99, $aa, $bb, $cc, $dd, $ee, $ff
fpihead !text "FPIC"
        !byte 1, 0, <384, >384, <256, >256, $01, $c0, 0, 0, 0, 0

; ------------------------------------------------------------------ data
s_shots !text "screenshots", 0
s_fpi   !text ".FPI", 0
t_saving !scr "saving screenshots", 0
t_loadpic !scr "loading pictures", 0
t_noshot !scr "no screenshots folder", 0
gpath   !fill 96, 0
spath   !fill 112, 0
bname   !fill 32, 0
blen    !byte 0
fnbuf    !fill 24, 0
dg      !fill 3, 0
ndg      !byte 0
d100    !byte 0
d10     !byte 0
d1      !byte 0
nl      !byte 0
dpos    !byte 0
pl      !byte 0
snum     !byte 0
nshot   !byte 0
shmax   !byte 0
shnum   = WORK + $7c0           ; (MAXPIC bytes, set by shotscan)
nslot   !byte 0
npg     !byte 0
pgi     !byte 0
pgoff   !byte 0, 0
pglen   !byte 0, 0
phead   = $fc00                  ; 1 + 3 * MAXPIC (under the KERNAL)
pcx     !byte 0
pbsrc   !byte 0, 0
pbcmd   !byte 0
sbank   !byte 0
shi     !byte 0
slbank  !byte PICBANK
nsave   !byte 0
wasview !byte 0                  ; the viewer was left: back to the game page
