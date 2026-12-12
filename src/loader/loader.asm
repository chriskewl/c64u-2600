; C64U 2600 LOADER - first run: lists the .c26 games and starts one
; by Chris Kewl
;
; Finds its games/ folder, reads each .c26 file's header for the title,
; shows a list; RETURN (or fire) loads the game into the REU, undoes the
; scrambling, rebuilds the game program in the REU from the engine image of
; its kind (carried here) plus the game's own chunks, then copies it to
; $0801-$cfff and starts it. Files go through the Ultimate command interface
; (docs: 1541u-documentation, "Ultimate DOS target").
;
; Memory while it runs ($01 = $35, no KERNAL, interrupts off):
;   $0801-      this program and the packed engine images
;   WORK        buffers                       GAMES the game table
;   BUFA        packed chunk (up to 4.2K)     BUFB  unpacked chunk (4K)
;   REU $e00000 the game program being built  REU $f80000 the .c26 file

        !cpu 6502
        !to "c64u-2600.prg", cbm

VERMAJ  = 0
VERMIN  = 1

UCTL    = $df1c                  ; read: status, write: control
UCMD    = $df1d                  ; write: command bytes; read: $c9 when present
UDAT    = $df1e                  ; response data
USTA    = $df1f                  ; status text

IMGBANK = $e0                    ; REU bank of the program being built
ENGBANK = $d0                    ; REU bank of the engine images
FILBANK = $f8                    ; REU bank of the loaded .c26

zs      = $f0                    ; lzdec source / dest / match
zd      = $f2
zm      = $f4
dp      = $f6                    ; data pointer
sp      = $f8                    ; string pointer
tp      = $fa                    ; table pointer
cnt     = $fc                    ; 16-bit counter

MAXG    = 63                     ; (the configs' 64th: the loader's own, MI)
MI      = 63
; game table entry: +0 file name (31 + 0), +32 title (27 + 0), +60 flags,
; +61 needs major, +62 needs minor, +63 status (0 ok, 1 newer, 2 kind)

        * = $0801
        !byte $0b, $08, $0a, $00, $9e, $32, $30, $36, $31, $00, $00, $00

        * = $080d
        jmp start
        jmp warm                 ; $0810: a game's way back (LDRWARM)

; warm: back from a game. The game copied this program back from the REU
; ($0800-$cfff as it was when the game started): the list is as it was.
warm    jsr setup
        lda #$ff                 ; wait until the key that came back is up
        sta $dc00
-       lda #0
        sta $dc00
        lda $dc01
        cmp #$ff
        bne -
        jsr savshots             ; its F7 screenshots -> screenshots/
        lda wasview              ; the viewer: back to the game page
        beq +
        lda #0
        sta wasview
        jmp gamepage
+       jmp mainpage

start   sei                      ; (no KERNAL interrupt with the KERNAL out)
        lda #$35                 ; the engine images -> REU ENGBANK (their
        sta $01                  ; place here becomes the buffers)
        ldx #6
-       lda engregs,x
        sta $df02,x
        dex
        bpl -
        lda #0
        sta $df0a
        lda #$90
        sta $df01
        jsr setup
        jmp start2
engregs !byte <base0, >base0, 0, 0, ENGBANK, <(progend - base0), >(progend - base0)
setup   pla                      ; (return address: the stack is reset)
        sta sp
        pla
        sta sp+1
        sei
        cld
        ldx #$ff
        txs
        lda sp+1
        pha
        lda sp
        pha
        lda #$35
        sta $01
        lda #$7f                 ; no interrupts of any kind
        sta $dc0d
        sta $dd0d
        lda #0
        sta $d01a
        sta $d015
        sta $d418
        lda #$ff
        sta $d019
        lda ltset                ; the turbo: the speed it was set to, kept
        bne +                    ; (once: back from a game it's ours)
        inc ltset
        lda $d031
        sta lturbo
+       lda lturbo
        cmp #$ff                 ; ($ff: no turbo registers)
        beq +
        lda #$0f                 ; full speed while the loader runs (reading
        sta $d031                ; and writing pictures, packing, the lists)
+       lda #<nmirti             ; RESTORE: nothing
        sta $fffa
        lda #>nmirti
        sta $fffb
        lda #0
        sta $d020
        sta $d021
        lda #$15                 ; upper case set
        sta $d018
        lda #$1b
        sta $d011
        lda #$08
        sta $d016
        jsr cls
        ldx #0
        ldy #13
        lda #<t_head
        sta sp
        lda #>t_head
        sta sp+1
        lda #1
        jmp print
nmirti  rti
ltset   !byte 0
lturbo  !byte $ff                ; the speed before the loader ($d031)

; slowdown: the speed back to what it was (before a game or a reset)
slowdown
        lda lturbo
        cmp #$ff
        beq +
        sta $d031
+       rts

start2  lda UCMD                 ; command interface there?
        and #$7f
        cmp #$49
        beq +
        lda #<t_nouci
        ldy #>t_nouci
        jmp fatal
+       jsr findgames
        bcc +
        jmp nofolder
+       jsr getpaths             ; this folder and screenshots/
        jsr readheads
        jsr idxread              ; the saved configs
        jsr mapply               ; the loader's for games with none
        lda #0
        sta cur
        sta top
        jmp mainpage

; ------------------------------------------------------------------ text
cls     ldx #0
-       lda #32
        sta $0400,x
        sta $0500,x
        sta $0600,x
        sta $06e8,x
        lda #15
        sta $d800,x
        sta $d900,x
        sta $da00,x
        sta $dae8,x
        inx
        bne -
        rts

; print: X = row, Y = column, A = color, sp = 0-terminated screen codes
print   sta pcol
        lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        tya
        clc
        adc dp
        sta dp
        bcc +
        inc dp+1
+       ldy #0
-       lda (sp),y
        beq +
        ora prev
        sta (dp),y
        lda dp+1                 ; color RAM: same offset, $d800 instead of $0400
        pha
        clc
        adc #$d4
        sta dp+1
        lda pcol
        sta (dp),y
        pla
        sta dp+1
        iny
        cpy #40
        bne -
+       rts
pcol    !byte 0
prev    !byte 0                  ; $80 for reversed text

; clrrow: X = row
clrrow  lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        ldy #39
        lda #32
-       sta (dp),y
        dey
        bpl -
        rts

fatal   sta sp
        sty sp+1
        ldx #12
        ldy #1
        lda #7
        jsr print
-       jmp -

; nofolder: no games folder: say so, and show what the search saw (the
; volumes and the last status text), to help find out why
nofolder
        lda #<t_nogames
        sta sp
        lda #>t_nogames
        sta sp+1
        ldx #10
        ldy #1
        lda #7
        jsr print
        lda #<t_started
        sta sp
        lda #>t_started
        sta sp+1
        ldx #12
        ldy #1
        lda #11
        jsr print
        lda #<startp
        sta sp
        lda #>startp
        sta sp+1
        jsr toscr
        ldx #13
        ldy #3
        lda #15
        jsr print
        lda #<t_drives
        sta sp
        lda #>t_drives
        sta sp+1
        ldx #15
        ldy #1
        lda #11
        jsr print
        lda #0
        sta depth
        sta ivol
-       lda ivol
        cmp lvln
        bcs +
        cmp #6
        bcs +
        jsr name32
        clc
        adc #<lists
        sta sp
        tya
        adc #>lists
        sta sp+1
        jsr toscr
        lda ivol
        clc
        adc #16
        tax
        ldy #3
        lda #15
        jsr print
        inc ivol
        jmp -
+       lda #<stat
        sta sp
        lda #>stat
        sta sp+1
        jsr toscr
        ldx #23
        ldy #1
        lda #11
        jsr print
-       jmp -

; toscr: the 0-terminated ASCII text at sp to screen codes, in place
toscr   ldy #0
-       lda (sp),y
        beq +
        jsr asc2scr
        sta (sp),y
        iny
        bne -
+       rts

; ------------------------------------------------------------------ UCI
; ucmd: send cmdlen bytes of cmdbuf, push, wait for the answer; A = state
ucmd    lda UCTL
        and #$08
        beq +
        lda #$08                 ; clear an old error
        sta UCTL
+       lda UCTL
        and #$30
        beq +
        lda #$04                 ; not idle: abort what was going on
        sta UCTL
-       lda UCTL
        and #$30
        bne -
+       ldx #0
-       lda cmdbuf,x
        sta UCMD
        inx
        cpx cmdlen
        bne -
        lda #$01                 ; push
        sta UCTL
uwait   lda UCTL
        and #$01                 ; command still pending
        bne uwait
; unext: wait for the next answer: data there, or Data Last / Data More
unext   lda UCTL
        bmi +                    ; data available
        and #$30
        cmp #$20                 ; Data Last (nothing more)
        bne unext                ; (busy, or Data More not yet refilled)
+       rts

; uread: the data of this answer to (dp), the status text to stat; cnt =
; bytes read (adds to cnt)
uread   ldy #0
-       lda UCTL
        bpl +                    ; no more data
        lda UDAT
        sta (dp),y
        inc dp
        bne ++
        inc dp+1
++      inc cnt
        bne -
        inc cnt+1
        jmp -
+       ldx #0
-       bit UCTL
        bvc +
        lda USTA
        cpx #62
        bcs -
        sta stat,x
        inx
        bne -
+       lda #0
        sta stat,x
        rts

; uack: data accepted; A = the state it had ($30: more to come)
uack    lda UCTL
        and #$30
        pha
        lda #$02
        sta UCTL
        pla
        rts

; udo: command, read all of its answer (all packets) to (dp)
udo     jsr ucmd
--      jsr uread
        jsr uack
        cmp #$30
        bne +
        jsr unext
        jmp --
+       rts

; uok: carry clear if the status text starts "00"
uok     lda stat
        cmp #$30
        bne +
        lda stat+1
        cmp #$30
        bne +
        clc
        rts
+       sec
        rts

; cmd2: start a command: $01 (DOS 1), A
cmd2    sta cmdbuf+1
        lda #$01
        sta cmdbuf
        lda #2
        sta cmdlen
        rts

; addstr: append the 0-terminated ASCII string at sp to the command
addstr  ldy #0
        ldx cmdlen
-       lda (sp),y
        beq +
        sta cmdbuf,x
        inx
        iny
        bne -
+       stx cmdlen
        rts

; addnam: append the name at tp (0-terminated)
addnam  ldy #0
        ldx cmdlen
-       lda (tp),y
        beq +
        sta cmdbuf,x
        inx
        iny
        bne -
+       stx cmdlen
        rts

; addch: append A
addch   ldx cmdlen
        sta cmdbuf,x
        inc cmdlen
        rts

; ------------------------------------------------------------------ finding games/
; findgames: carry clear when the current directory is a games/ folder with
; .c26 files in it. Tries games/ where it starts; then walks the folders,
; one CHANGE_DIR per folder name: from / (the drives) down to 3 folders
; deep on each drive, looking in each folder for c64u-2600/games.
MAXD    = 4                      ; drive + 3 folders
NAMEL   = 32                     ; bytes a name (31 + 0)
MAXN    = 32                     ; folders kept a level

findgames
        lda #$12                 ; GET_PATH: where it starts (shown on errors)
        jsr cmd2
        lda #<startp
        sta dp
        lda #>startp
        sta dp+1
        jsr udo
        lda #0
        ldy #63
        sta startp,y
        ldy #0                   ; (0-terminated: the answer has no 0)
-       lda startp,y
        beq +
        iny
        cpy #63
        bne -
+       lda #0
        sta startp,y
        lda #$11                 ; CHANGE_DIR games (here)
        jsr cmd2
        lda #<s_games
        sta sp
        lda #>s_games
        sta sp+1
        jsr addstr
        jsr cdtry
        bcs +
        rts
+       lda #0
        sta depth
        sta tries
fvisit  lda depth                ; in the folder at this depth (cwd = path)
        beq +                    ; (/ has drives, not our folder)
        jsr tryhere
        bcs +
        rts                      ; found
+       lda depth
        cmp #MAXD
        bcs fback
        jsr cdto                 ; back to this folder, list its folders
        bcs fback
        jsr lvlptr               ; tp = this depth's list
        jsr dirlist1
        ldy depth
        txa
        sta lvln,y
        lda #0
        sta lvli,y
floop   ldy depth
        lda lvli,y
        cmp lvln,y
        bcs fback
        pha
        clc
        adc #1
        sta lvli,y
        pla                      ; name index -> into the path stack
        jsr name32
        sta zm
        sty zm+1
        jsr lvlptr
        lda tp
        clc
        adc zm
        sta zs
        lda tp+1
        adc zm+1
        sta zs+1
        lda depth
        jsr name32
        clc
        adc #<pstack
        sta zd
        tya
        adc #>pstack
        sta zd+1
        ldy #0
-       lda (zs),y
        sta (zd),y
        beq +
        iny
        cpy #NAMEL
        bne -
+       inc depth
        jmp fvisit
fback   lda depth
        bne +
        sec                      ; searched everywhere
        rts
+       dec depth
        jmp floop

; lvlptr: tp = the folder list for this depth (lists + depth * MAXN * NAMEL)
lvlptr  lda depth
        asl
        asl                      ; * 4: lists are $400 apart
        clc
        adc #>lists
        sta tp+1
        lda #<lists
        sta tp
        rts

; cdto: CHANGE_DIR /, then each name on the path stack; carry set on error
cdto    lda #$11
        jsr cmd2
        lda #'/'
        jsr addch
        jsr cdsend
        bcs +
        lda #0
        sta pi
-       lda pi
        cmp depth
        bcs ++
        jsr name32
        clc
        adc #<pstack
        sta tp
        tya
        adc #>pstack
        sta tp+1
        lda #$11
        jsr cmd2
        jsr addnam
        jsr cdsend
        bcs +
        inc pi
        jmp -
++      clc
+       rts
pi      !byte 0

cdsend  lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jsr udo
        jmp uok

; tryhere: c64u-2600, then games, then .c26 files? (cwd = this folder)
tryhere inc tries
        lda #$11
        jsr cmd2
        lda #<s_ours
        sta sp
        lda #>s_ours
        sta sp+1
        jsr addstr
        jsr cdsend
        bcs +
        lda #$11
        jsr cmd2
        lda #<s_games
        sta sp
        lda #>s_games
        sta sp+1
        jsr addstr
        jmp cdtry
+       rts

; name32: A = index -> A/Y = index * 32
name32  ldy #0
        sty n32
        asl
        rol n32
        asl
        rol n32
        asl
        rol n32
        asl
        rol n32
        asl
        rol n32
        ldy n32
        rts
n32     !byte 0

; cdtry: send the CHANGE_DIR in cmdbuf; carry clear if it worked and the
; folder has .c26 files (they're listed in GAMES then)
cdtry   jsr cdsend
        bcs +
        jsr listgames
        lda ngames
        bne ++
        sec
+       rts
++      clc
        rts

; dirlist1: the folders here, names to tp (NAMEL bytes each, MAXN at most);
; X = how many
dirlist1
        lda #0
        sta nlist
        lda #$13                 ; OPEN_DIR
        jsr cmd2
        lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jsr udo
        jsr uok
        bcs dlend
        lda #$14                 ; READ_DIR: one packet per entry
        jsr cmd2
        jsr ucmd
dlnext  lda #<entry
        sta dp
        lda #>entry
        sta dp+1
        lda #0
        sta cnt
        sta cnt+1
        jsr uread
        lda cnt
        cmp #2
        bcc +                    ; empty packet
        lda entry
        and #$10                 ; a folder?
        beq +
        lda entry+1              ; not . or ..
        cmp #'.'
        beq +
        lda nlist
        cmp #MAXN
        bcs +
        jsr keepname
+       jsr uack
        cmp #$30
        bne dlend
        jsr unext
        jmp dlnext
dlend   ldx nlist
        rts

; keepname: the entry's name (entry+1, cnt-1 bytes) to tp + nlist * 32
keepname
        lda nlist
        jsr name32
        clc
        adc tp
        sta dp
        tya
        adc tp+1
        sta dp+1
        ldy #0
-       iny
        cpy cnt
        beq +
        cpy #NAMEL
        beq +
        lda entry,y
        dey
        sta (dp),y
        iny
        bne -
+       dey
        lda #0
        sta (dp),y
        inc nlist
        rts

depth   !byte 0
tries   !byte 0
lvln    !fill MAXD, 0
lvli    !fill MAXD, 0

; ------------------------------------------------------------------ the games
; listgames: the .c26 files in the current folder -> GAMES (names)
listgames
        lda #0
        sta ngames
        lda #$13                 ; OPEN_DIR
        jsr cmd2
        lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jsr udo
        jsr uok
        bcs lgend
        lda #$14                 ; READ_DIR
        jsr cmd2
        jsr ucmd
lgnext  lda #<entry
        sta dp
        lda #>entry
        sta dp+1
        lda #0
        sta cnt
        sta cnt+1
        jsr uread
        lda cnt
        cmp #6                   ; attribute + at least "x.c26"
        bcc +
        lda entry
        and #$10
        bne +
        jsr isc26
        bcs +
        lda ngames
        cmp #MAXG
        bcs +
        jsr keepgame
+       jsr uack
        cmp #$30
        bne lgend
        jsr unext
        jmp lgnext
lgend   rts

; isc26: carry clear if entry (cnt bytes) ends in .c26 (any case)
isc26   ldx cnt
        lda entry-4,x
        cmp #'.'
        bne +
        lda entry-3,x
        and #$df
        cmp #'C'
        bne +
        lda entry-2,x
        cmp #'2'
        bne +
        lda entry-1,x
        cmp #'6'
        bne +
        clc
        rts
+       sec
        rts

; gameptr: tp = GAMES + A * 64
gameptr ldy #0
        sty n32
        asl
        rol n32
        asl
        rol n32
        asl
        rol n32
        asl
        rol n32
        asl
        rol n32
        asl
        rol n32
        clc
        adc #<GAMES
        sta tp
        lda n32
        adc #>GAMES
        sta tp+1
        rts

keepgame
        lda ngames
        jsr gameptr
        ldy #0
-       iny
        cpy cnt
        beq +
        cpy #32
        beq +
        lda entry,y
        dey
        sta (tp),y
        iny
        bne -
+       dey
        lda #0
        sta (tp),y
        ldy #32                  ; no title yet
        sta (tp),y
        inc ngames
        rts

; readheads: each game's first 512 bytes: title, flags, version needed
readheads
        lda #0
        sta ig
rhnext  lda ig
        cmp ngames
        bcc +
        rts
+       jsr gameptr
        jsr readhdr
        bcs rhbad
        jsr parsehdr
        jsr cfgdef               ; its config: the game's defaults
rhbad   inc ig
        jmp rhnext

; readhdr: the first 512 bytes of the game at tp to hdr; carry set on error
readhdr lda #$02                 ; OPEN_FILE, read
        jsr cmd2
        lda #$01
        jsr addch
        jsr addnam
        lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jsr udo
        jsr uok
        bcs rherr
        lda #$04                 ; READ_DATA 512
        jsr cmd2
        lda #<512
        jsr addch
        lda #>512
        jsr addch
        lda #<hdr
        sta dp
        lda #>hdr
        sta dp+1
        lda #0
        sta cnt
        sta cnt+1
        jsr udo
        jsr fclose
        lda hdr
        cmp #'C'
        bne rherr
        lda hdr+1
        cmp #'2'
        bne rherr
        lda hdr+2
        cmp #'6'
        bne rherr
        clc
        rts
rherr   sec
        rts

fclose  lda #$03                 ; CLOSE_FILE
        jsr cmd2
        lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jmp udo

; parsehdr: from hdr into the game's entry: flags, version, kind, title
parsehdr
        ldy #60
        lda hdr+6
        sta (tp),y
        iny
        lda hdr+4
        sta (tp),y
        iny
        lda hdr+5
        sta (tp),y
        iny
        lda #0                   ; status: needs a newer loader?
        ldx hdr+4
        cpx #VERMAJ
        beq +
        bcc ++
        lda #1
        bne ++
+       ldx hdr+5
        cpx #VERMIN+1
        bcc ++
        lda #1
++      sta (tp),y
        cmp #0
        bne +
        lda hdr+6                ; a kind of game this loader has an engine for?
        and #3
        beq +                    ; 0: single bank
        cmp #3
        beq +                    ; 3: bank-switched with collisions
        lda #2
        ldy #63
        sta (tp),y
+       lda #'M'                 ; the M section: TITLE=
        jsr secoff
        bcs phend
phscan  ldy #0
        ldx #5
phcmp   lda (dp),y
        cmp s_title,y
        bne phskip
        iny
        dex
        bpl phcmp
        tya                      ; found (y = 6): copy the value
        clc
        adc dp
        sta dp
        bcc +
        inc dp+1
+       ldy #0
-       lda (dp),y
        cmp #$0d
        beq +
        cpy #27
        beq +
        jsr asc2scr
        sty ty
        pha
        tya
        clc
        adc #32
        tay
        pla
        sta (tp),y
        ldy ty
        iny
        bne -
+       tya
        clc
        adc #32
        tay
        lda #0
        sta (tp),y
        rts
phskip  ldy #0                   ; the next line
-       lda (dp),y
        inc dp
        bne +
        inc dp+1
+       cmp #$0d
        bne -
        lda dp+1
        cmp #>(hdr + 512)
        bcc phscan
phend   rts
ty      !byte 0

; secoff: A = section id; dp = its offset in hdr (must be in the first 512
; bytes); carry set if not there
secoff  sta sid
        ldx #0
        lda #<(hdr + 10)
        sta zm
        lda #>(hdr + 10)
        sta zm+1
-       cpx hdr+9
        bcs +
        ldy #0
        lda (zm),y
        cmp sid
        beq ++
        lda zm
        clc
        adc #8
        sta zm
        bcc *+4
        inc zm+1
        inx
        bne -
+       sec
        rts
++      ldy #2                   ; offset (3 bytes; must be < 512)
        lda (zm),y
        clc
        adc #<hdr
        sta dp
        iny
        lda (zm),y
        adc #>hdr
        sta dp+1
        clc
        rts
sid     !byte 0

; asc2scr: ASCII (upper case) -> screen code
asc2scr cmp #'@'
        bcc +
        cmp #'['
        bcs +
        and #$3f                 ; A-Z -> 1-26, @ -> 0
        rts
+       cmp #$60
        bcc +
        and #$1f                 ; lower case -> 1-26
        rts
+       rts

        !source "ui.asm"
        !source "shots.asm"

; ------------------------------------------------------------------ running a game
rungame lda #0                   ; (no pictures to view: play)
        sta flagc26+5
        sta flagc26+6
        sta flagc26+7
        sta wasview
        lda cur
        jsr gameptr
        jsr readhdr              ; its header again (the section table)
        bcc +
        jmp lderr
+       lda cfg_sw+MI            ; big name, who made it, LOADING (unless
        and #2                   ; the loader's config skips it)
        bne +
        jsr titlecard
+       jsr bldgame
        jmp launch

; bldgame: the game at tp, built in the REU ($e00801-) as it will run
bldgame jsr loadfile             ; the whole file to REU $f80000
        bcc +
        jmp lderr
+       lda #'G'                 ; where the game section is
        jsr secent
        jsr descram
        jsr clearimg
        lda #ENGBANK             ; the engine image for this kind of game
        sta fbank                ; (in the REU since the start)
        lda #0
        sta rp
        sta rp+1
        lda hdr+6
        and #3
        beq +
        lda #<(base1 - base0)
        sta rp
        lda #>(base1 - base0)
        sta rp+1
+       jsr basechunks
        lda #FILBANK
        sta fbank
        jmp gamechunks

lderr   lda #<t_lderr
        ldy #>t_lderr
        jmp fatal

; secent: A = section id -> goff (3 bytes), glen (3) from hdr's table
secent  sta sid
        ldx #0
        lda #<(hdr + 10)
        sta zm
        lda #>(hdr + 10)
        sta zm+1
-       ldy #0
        lda (zm),y
        cmp sid
        beq +
        lda zm
        clc
        adc #8
        sta zm
        bcc *+4
        inc zm+1
        inx
        cpx hdr+9
        bne -
        jmp lderr
+       ldy #2
-       lda (zm),y
        sta goff-2,y
        iny
        cpy #8
        bne -
        rts
goff    !byte 0, 0, 0
glen    !byte 0, 0, 0

; loadfile: the game at tp, all of it, to REU $f80000 (512-byte packets
; through BUFA); carry set on error
loadfile
        lda #$02                 ; OPEN_FILE
        jsr cmd2
        lda #$01
        jsr addch
        jsr addnam
        lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jsr udo
        jsr uok
        bcc +
        rts
+       lda #0
        sta rofs
        sta rofs+1
        lda #$04                 ; READ_DATA $ffff (to the end of the file)
        jsr cmd2
        lda #$ff
        jsr addch
        lda #$ff
        jsr addch
        jsr ucmd
lfnext  lda #<BUFA
        sta dp
        lda #>BUFA
        sta dp+1
        lda #0
        sta cnt
        sta cnt+1
        jsr uread
        lda cnt                  ; this packet to the REU
        ora cnt+1
        beq +
        lda #<BUFA
        sta $df02
        lda #>BUFA
        sta $df03
        lda rofs
        sta $df04
        lda rofs+1
        sta $df05
        lda #FILBANK
        sta $df06
        lda cnt
        sta $df07
        lda cnt+1
        sta $df08
        lda #0
        sta $df0a
        lda #$90                 ; C64 -> REU
        sta $df01
        lda rofs
        clc
        adc cnt
        sta rofs
        lda rofs+1
        adc cnt+1
        sta rofs+1
+       jsr uack
        cmp #$30
        bne +
        jsr unext
        jmp lfnext
+       jsr fclose
        clc
        rts
rofs    !byte 0, 0

; descram: undo the scrambling of the section at goff/glen in the REU (the
; LFSR from the header's seed), 256 bytes at a time through BUFA
descram lda hdr+7
        sta lf
        lda hdr+8
        sta lf+1
        ora lf
        bne +
        inc lf
+       lda goff
        sta rp
        lda goff+1
        sta rp+1
        lda glen
        sta cnt
        lda glen+1
        sta cnt+1
dsnext  lda cnt
        ora cnt+1
        bne +
        rts
+       ldx #0                   ; this block: 256, or what's left
        lda cnt+1
        bne +
        ldx cnt
+       stx bl
        lda #$91                 ; fetch
        jsr dsdma
        ldx #0
-       lsr lf+1                 ; Galois LFSR, taps $b400
        ror lf
        bcc +
        lda lf+1
        eor #$b4
        sta lf+1
+       lda BUFA,x
        eor lf
        sta BUFA,x
        inx
        cpx bl
        bne -
        lda #$90                 ; store back
        jsr dsdma
        lda bl                   ; next block
        bne +
        inc rp+1
        dec cnt+1
        jmp dsnext
+       clc
        adc rp
        sta rp
        bcc +
        inc rp+1
+       lda cnt
        sec
        sbc bl
        sta cnt
        bcs +
        dec cnt+1
+       jmp dsnext
dsdma   pha
        lda #<BUFA
        sta $df02
        lda #>BUFA
        sta $df03
        lda rp
        sta $df04
        lda rp+1
        sta $df05
        lda #FILBANK
        sta $df06
        lda bl
        sta $df07
        lda #0
        cmp bl
        bne +
        lda #1                   ; 256
        sta $df08
        lda #0
        beq ++
+       sta $df08
++      sta $df0a
        pla
        sta $df01
        rts
lf      !byte 0, 0
rp      !byte 0, 0
bl      !byte 0

; clearimg: REU $e00801-$e0cfff to zero (the C64 address held on one zero)
clearimg
        lda #0
        sta zero
        lda #<zero
        sta $df02
        lda #>zero
        sta $df03
        lda #<$0801
        sta $df04
        lda #>$0801
        sta $df05
        lda #IMGBANK
        sta $df06
        lda #<($d000 - $0801)
        sta $df07
        lda #>($d000 - $0801)
        sta $df08
        lda #$80                 ; C64 address fixed
        sta $df0a
        lda #$90
        sta $df01
        lda #0
        sta $df0a
        rts
zero    !byte 0

; basechunks: the engine image's chunks at REU fbank:rp: a count, then
; (address, length, packed length, packed bytes) each
basechunks
        lda #2
        jsr gfetch
        lda BUFA
        sta nch
        lda BUFA+1
        sta nch+1
        jmp gcnext
tpadd2  lda tp
        clc
        adc #2
        sta tp
        bcc +
        inc tp+1
+       rts
decnch  lda nch
        bne +
        dec nch+1
+       dec nch
        rts
nch     !byte 0, 0
chdr    !byte 0, 0, 0, 0, 0, 0   ; address, length, packed length

; unchunk: unpack from zs to BUFB, store BUFB at REU $e0:address
unchunk lda #<BUFB
        sta zd
        lda #>BUFB
        sta zd+1
        jsr lzdec
        lda #<BUFB
        sta $df02
        lda #>BUFB
        sta $df03
        lda chdr
        sta $df04
        lda chdr+1
        sta $df05
        lda #IMGBANK
        sta $df06
        lda chdr+2
        sta $df07
        lda chdr+3
        sta $df08
        lda #0
        sta $df0a
        lda #$90
        sta $df01
        rts

; gamechunks: the game's chunks from the G section in the REU: the start
; address, a count, then the chunks
gamechunks
        lda goff
        sta rp
        lda goff+1
        sta rp+1
        lda #4                   ; start address and count
        jsr gfetch
        lda BUFA
        sta startad
        lda BUFA+1
        sta startad+1
        lda BUFA+2
        sta nch
        lda BUFA+3
        sta nch+1
gcnext  lda nch
        ora nch+1
        bne +
        rts
+       lda #6
        jsr gfetch
        ldx #5
-       lda BUFA,x
        sta chdr,x
        dex
        bpl -
        lda chdr+4               ; the packed bytes to BUFA
        ldx chdr+5
        jsr gfetchn
        lda #<BUFA
        sta zs
        lda #>BUFA
        sta zs+1
        jsr unchunk
        jsr decnch
        jmp gcnext

; gfetch: A bytes at REU $f8:rp to BUFA, rp moves on
gfetch  ldx #0
gfetchn sta $df07
        stx $df08
        lda #<BUFA
        sta $df02
        lda #>BUFA
        sta $df03
        lda rp
        sta $df04
        lda rp+1
        sta $df05
        lda fbank
        sta $df06
        lda #0
        sta $df0a
        lda $df07
        pha
        lda $df08
        pha
        lda #$91
        sta $df01
        pla
        tax
        pla
        clc
        adc rp
        sta rp
        txa
        adc rp+1
        sta rp+1
        rts
startad !byte 0, 0
fbank   !byte FILBANK

; launch: the stub at $0200 copies the program from REU $e00801 to $0801 and
; starts it (this program is gone after the copy)
launch  lda #$ff                 ; (the instructions' buffer is gone)
        sta ilgame
        ldx cur                  ; this game's config, for the game
        lda cfg_swb,x
        sta flagc26+3
        lda cfg_sw,x
        sta flagc26+4
        ldx #13                   ; this program -> REU LDRREU, "C26" -> LDRFLAG:
-       lda keepregs,x           ; a game's <- comes back here
        sta $df02 - 7,x          ; (x 13..7: the first transfer's registers)
        dex
        cpx #6
        bne -
        lda #0
        sta $df0a
        lda #$90
        sta $df01
-       lda keepregs,x
        sta $df02,x
        dex
        bpl -
        lda #0
        sta $df0a
        lda #$90
        sta $df01
        jsr slowdown             ; (the game sets its own speed)
        ldx #stubend - stub - 1
-       lda stub,x
        sta $0200,x
        dex
        bpl -
        lda startad
        sta $0200 + (stjmp - stub) + 1
        lda startad+1
        sta $0200 + (stjmp - stub) + 2
        jmp $0200
LDRREU  = $d80800                ; (as in main.asm)
LDRFLAG = $d80000
keepregs !byte <flagc26, >flagc26, <LDRFLAG, >LDRFLAG, ^LDRFLAG, 8, 0
        !byte <$0800, >$0800, <LDRREU, >LDRREU, ^LDRREU, <($d000 - $0800), >($d000 - $0800)
flagc26 !text "C26"             ; then the game's config: SWCHB, port swap;
        !byte $0b, 0             ; then pictures to view (F5 SHOTS: no game),
        !byte 0, 0, 0            ; screenshots taken (the game counts), the
                                 ; game's own pictures among those to view
stub    lda #<$0801
        sta $df02
        lda #>$0801
        sta $df03
        lda #<$0801
        sta $df04
        lda #>$0801
        sta $df05
        lda #IMGBANK
        sta $df06
        lda #<($d000 - $0801)
        sta $df07
        lda #>($d000 - $0801)
        sta $df08
        lda #0
        sta $df0a
        lda #$91
        sta $df01
        lda #$37
        sta $01
        ldx #$ff
        txs
stjmp   jmp $080d
stubend

        !source "lzdec.asm"

; ------------------------------------------------------------------ data
rowlo   !for r, 0, 24 { !byte <($0400 + r * 40) }
rowhi   !for r, 0, 24 { !byte >($0400 + r * 40) }

t_head  !scr "c64u 2600 v0.1", 0
t_nouci !scr "turn on the command interface", 0
t_nogames !scr "no c64u-2600/games folder found", 0
t_started !scr "started in:", 0
t_drives !scr "drives:", 0
t_newer !scr "requires a newer c64u 2600", 0
t_kind  !scr "this kind of game isn't in v0.1", 0
t_load  !scr "loading...", 0
t_lderr !scr "could not load the game", 0
s_games !text "games", 0
s_ours  !text "c64u-2600", 0
s_title !text "TITLE="

cur     !byte 0
top     !byte 0
ig      !byte 0
ngames  !byte 0
ivol    !byte 0
nlist   !byte 0
cmdlen  !byte 0

        !align 255, 0
base0   !binary "base0.bin"      ; engine images (tools/build_loader.py): to
base1   !binary "base1.bin"      ; the REU at the start, then this is WORK
progend
        !if progend > $d000 { !error "loader too big" }
WORK    = base0                  ; buffers: see below
GAMES   = WORK + $1800           ; game table: 64 x 64 bytes
BUFA    = GAMES + $1000          ; packed chunk (the converter keeps each under 4K)
BUFB    = BUFA + $1100           ; unpacked chunk, 4K
IBUF    = BUFB + $800            ; HOW TO pages (unpacked I section, 2K)
        !if BUFB + $4300 > $d000 { !error "picture buffers (shots.asm) past $d000" }
        !if BUFB + $1000 > $d000 { !error "buffers past $d000" }

; buffers
cmdbuf  = WORK                   ; 80
stat    = WORK + $50             ; 64
entry   = WORK + $90             ; 260 (one directory entry)
junk    = WORK + $1a0            ; 260 (answers not needed)
hdr     = WORK + $2b0            ; 512: a game's first 512 bytes
startp  = WORK + $4b0            ; 64: GET_PATH at the start
pstack  = WORK + $500            ; MAXD x 32: the path being searched
cfg_swb = WORK + $600            ; 64: each game's SWCHB (TV, difficulties)
cfg_sw  = WORK + $640            ; 64: 1: players' ports swapped
cfg_st  = WORK + $680            ; 64: bit 0 saved in GAMES.IDX, bit 1 changed
idxbuf  = WORK + $800            ; 2K: GAMES.IDX read (lists: only at the start)
idxkeep = WORK + $1000           ; 1K: its lines for games not here, kept
lists   = WORK + $800            ; MAXD x $400: folder names a level
        !if lists + MAXD * $400 > GAMES { !error "buffers overlap the game table" }
