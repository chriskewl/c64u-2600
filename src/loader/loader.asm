; C64U 2600 LOADER - first run: lists the .c26 games and starts one
; by Chris Kewl
;
; Finds its games/ folder, reads each .c26 file's header for the title,
; shows a list; RETURN (or fire) loads the game into the REU, undoes the
; scrambling, rebuilds the game program in the REU from the engine image of
; its kind (ENGINE.OBJ) plus the game's own chunks, then copies it to
; $0801-$cfff and starts it. Files go through the Ultimate command interface
; (docs: 1541u-documentation, "Ultimate DOS target").
;
; Memory while it runs ($01 = $35, no KERNAL, interrupts off):
;   $0801-      this program: the PRG up to $2000, MENU.OBJ from there
;   $a700-      CONFIG.OBJ (gui4.asm), from the REU; pictures go over it
;   REU $d00000 ENGINE.OBJ, the packed engine images; CONFIG.OBJ, MENU.OBJ
;   WORK        buffers                       GAMES the game table
;   BUFA        packed chunk (up to 4.2K)     BUFB  unpacked chunk (4K)
;   REU $e00000 the game program being built  REU $f80000 the .c26 file

        !cpu 6502
        !to "c64u-2600.prg", cbm

        !source "build.asm"      ; PUBLIC, t_build (tools/build_loader.py)

VERMAJ  = 0
VERMIN  = 2                      ; (a game file's: the newest it can need)

UCTL    = $df1c                  ; read: status, write: control
UCMD    = $df1d                  ; write: command bytes; read: $c9 when present
UDAT    = $df1e                  ; response data
USTA    = $df1f                  ; status text

IMGBANK = $e0                    ; REU bank of the program being built
ENGBANK = $d0                    ; REU banks: the engine images, CONFIG.OBJ (+ 1), MENU.OBJ (+ 2),
                                 ; what the screensaver covers (+ 3), LOOK.OBJ (+ 4),
                                 ; what the joystick's Menu and test cover (+ 5), ENGINE2.OBJ (+ 6)
FILBANK = $f8                    ; REU bank of the loaded .c26

zs      = $f0                    ; lzdec source / dest / match
zd      = $f2
zm      = $f4
dp      = $f6                    ; data pointer
sp      = $f8                    ; string pointer
tp      = $fa                    ; table pointer
cnt     = $fc                    ; 16-bit counter

; the menu's settings with more than two choices, a byte each: xv (see gui4.asm)
X_SAVER = 0                      ; Logo, Blank
X_DELAY = 1                      ; Off, 1, 2, 5, 10 minutes
X_HPOS  = 2                      ; hints: centered, left
X_HSTY  = 3                      ; plain, inverted
X_SND   = 4                      ; Off, Warnings, Alerts, All
X_VOL   = 5                      ; Low, Medium, High
X_FACTS = 6                      ; CPU and REU on the top line
X_BTN   = 7                      ; the joystick: 1, 2, 3 buttons
X_HOLD  = 8                      ; its Hold Time: 1, 1.5, 2, 2.5, 3 seconds
XN      = 9

; which screen it is, for a crash report (gui6.asm has their codes)
SC_GL   = 0                      ; the list (1: the favorites)
SC_GP   = 2
SC_GC   = 3
SC_CF   = 4
SC_GH   = 5
SC_HP   = 6
SC_AB   = 7
SC_SP   = 8
SC_QT   = 9
SC_TC   = 10
SC_SC   = 11
SC_FP   = 12
SC_SV   = 13
SC_GM   = 14
SC_ZZ   = 15                     ; a test (the @ key)

MAXG    = 63                     ; (the configs' 64th: the loader's own, MI)
MENUAT  = $2000                  ; the PRG goes up to here, MENU.OBJ from here
BOOTAT  = $9200                  ; the start-up code runs here (startup.asm)
OVL     = $a700                  ; Config and the folder picker run here (gui4.asm)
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
        lda #SC_SC
        sta scrid
        jsr savshots             ; its F7 screenshots -> screenshots/
        jsr ovget                ; (they used Config's memory)
        jsr irqon
        lda wasview              ; the viewer: back to the game page
        beq +
        lda #0
        sta wasview
        jmp gamepage
+       jmp mainpage

; start: the PRG is this file up to MENUAT and the start-up code, which goes
; up out of the way. It checks the computer, finds the program's folder and
; loads the .OBJ files from there.
start   sei                      ; (no KERNAL interrupt with the KERNAL out)
        lda #$35
        sta $01
        ldy #0
        ldx #>(BOOTLEN + 255)
stcopy  lda MENUAT,y
stto    sta BOOTAT,y
        iny
        bne stcopy
        inc stcopy+2
        inc stto+2
        dex
        bne stcopy
        jsr setup
        jsr boot                 ; the logo and the checks (or no return)
        jsr loadall              ; the folder and the files (or no return)
        jmp start2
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
        lda #$8f                 ; full speed (bit 7: no badlines) while the loader runs (reading
        sta $d031                ; and writing pictures, packing, the lists)
+       lda #<nmirti             ; RESTORE: nothing
        sta $fffa
        lda #>nmirti
        sta $fffb
        lda #0
        sta $d020
        sta $d021
        jsr rfont                ; upper case set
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

start2  jsr bootgames            ; startup.asm: the settings, then the games
        lda ngames
        beq +
        jsr loadlist             ; (gui4.asm)
+       lda #0
        sta cur
        jsr bootend
        jsr irqon
        inc started
        jmp mainpage

; ------------------------------------------------------------------ text
cls     jsr rfont
clrscr  ldx #0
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
        jsr romc
        ora prev
        cmp #$eb                 ; the ... has its own reversed one, at $ed
        bne ++
        bit prev
        bpl ++
        lda #$ed
++      sta (dp),y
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

; text: X = row, Y = column, A = color, then the string's address follows
; the JSR (0-terminated screen codes)
text    sta pcol
        stx trow
        sty tcol
        pla
        sta sp
        pla
        sta sp+1
        inc sp
        bne +
        inc sp+1
+       ldy #0
-       lda (sp),y
        beq +
        iny
        bne -
+       tya                      ; return after the string
        clc
        adc sp
        tax
        lda sp+1
        adc #0
        pha
        txa
        pha
        ldx trow
        ldy tcol
        lda pcol
        jmp print
trow    !byte 0
tcol    !byte 0

; clrrow: X = row
clrrow  lda rowlo,x
        sta dp
        lda rowhi,x
        sta dp+1
        ldy #38                  ; (the lines down the sides stay)
        lda #32
-       sta (dp),y
        dey
        bne -
        rts

; ------------------------------------------------------------------ UCI
; ucmd: send cmdlen bytes of cmdbuf, push, wait for the answer; A = state
ucmd    jsr utnew
        lda UCTL
        and #$08
        beq +
        lda #$08                 ; clear an old error
        sta UCTL
+       lda UCTL
        and #$30
        beq +
        lda #$04                 ; not idle: abort what was going on
        sta UCTL
-       jsr pollst
        lda UCTL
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
uwait   jsr pollst
        lda UCTL
        and #$01                 ; command still pending
        bne uwait
; unext: wait for the next answer: data there, or Data Last / Data More
unext   jsr pollst
        lda UCTL
        bmi +                    ; data available
        and #$30
        cmp #$20                 ; Data Last (nothing more)
        bne unext                ; (busy, or Data More not yet refilled)
+       rts

; pollst: RUN/STOP or <- pressed while waiting: noted in stopk (the search)
pollst  lda $d011                ; WORKAROUND W10 (1541ultimate #1278): 20 seconds at
        eor utf                  ; most, counted in half frames
        bpl +
        eor utf
        sta utf
        inc utm
        bne +
        inc utm+1
        lda utm+1
        cmp #8
        bcs ustuck
+       lda #$7f
        sta $dc00
        lda $dc01
        and #$82
        eor #$82
        ora stopk
        sta stopk
        lda wkst                 ; the Working box (wait.asm)
        beq +
        jmp wkpoll
+       rts
stopk   !byte 0
wkst    !byte 0                  ; 1: it may come up, 2: it's up
utf     !byte 0
utm     !byte 0, 0
started !byte 0                  ; 1: the menu is up
; ustuck: it won't answer any more: give that up
ustuck  lda #$04
        sta UCTL
        jsr utnew
        ldx started
        bne +
        jmp bootstuck            ; (startup.asm)
+       lda #<t_stuck
        ldy #>t_stuck
        jmp fatal
utnew   lda #0
        sta utm
        sta utm+1
        rts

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
        jsr utnew
-       jsr pollst
        lda UCTL                 ; WORKAROUND W10 (1541ultimate #1278): until it has
        and #$02                 ; taken that; else the next piece may never come
        bne -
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
; findgames: carry clear when the current directory is a c64u-2600/games/
; folder with .c26 files in it: the one next to the program (hpath), or the
; one at the top of the first drive that has it. Nowhere else, no search
; (Chris, 2027-01-01). Config has a Games Folder for those who keep them
; somewhere else.
NAMEL   = 32                     ; bytes a name (31 + 0)
MAXN    = 32                     ; drives
findgames
        lda gfolder              ; picked in Config: there, and nowhere else
        beq +
        lda #$11
        jsr cmd2
        lda #<gfolder
        ldy #>gfolder
        jsr addsay
        jmp cdtry
+       lda #$11                 ; next to the program
        jsr cmd2
        lda #<dpath
        ldy #>dpath
        jsr addsay
        jsr cdtry
        bcs +
        rts
+       lda #$11                 ; the drives
        jsr cmd2
        lda #'/'
        jsr addch
        jsr cdsend
        lda #<lists
        sta tp
        lda #>lists
        sta tp+1
        jsr dirlist1
        stx ndrv
        lda #0
        sta ivol
-       lda ivol
        cmp ndrv
        bcs ++
        lda #$11                 ; /drive/c64u-2600/games
        jsr cmd2
        lda #'/'
        jsr addch
        lda ivol
        jsr name32
        clc
        adc #<lists
        sta tp
        tya
        adc #>lists
        sta tp+1
        jsr addnam
        lda #<s_ours
        ldy #>s_ours
        jsr addsay
        jsr cdtry
        bcc +++
        inc ivol
        jmp -
++
        sec
+++     rts
ndrv    !byte 0
addsay  sta sp
        sty sp+1
        jmp addstr

cdsend  lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jsr udo
        jmp uok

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
        jsr wkone
        bcs lgend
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
        ldx #0
        stx ig
        stx wkn
        lda ngames
        sta wktot
rhnext  lda ig
        cmp ngames
        bcc +
        jmp sortgames
+       tax
        lda #0
        sta cfg_sw,x
        txa
        jsr infoptr              ; (its line for the list: empty)
        ldy #15
        lda #32
-       sta (zd),y
        dey
        bpl -
        lda ig
        jsr gameptr
        jsr readhdr
        bcs rhbad
        jsr parsehdr
        jsr ginfo1
        jsr cfgdef               ; its config: the game's defaults
rhbad   lda ig                   ; no title: its file name without .c26
        jsr gameptr
        ldy #32
        lda (tp),y
        bne +
        jsr nametitle
+       inc ig
        jsr wkone                ; (stopped: the games so far)
        bcc rhnext
        lda ig
        sta ngames
        jmp sortgames
nametitle
        ldx #0
-       txa
        tay
        lda (tp),y
        beq +
        cmp #'.'
        beq +
        jsr asc2ck
        pha
        txa
        clc
        adc #32
        tay
        pla
        sta (tp),y
        inx
        cpx #27
        bne -
+       txa
        clc
        adc #32
        tay
        lda #0
        sta (tp),y
        rts

; readhdr: the first 512 bytes of the game at tp to hdr; carry set on error
; (not all of it arrived: again, 3 times at most)
readhdr lda #3
        sta rtries
-       jsr readhd1
        bcs +
        lda cnt+1
        cmp #>512
        bne +
        lda cnt
        beq ++
+       dec rtries
        bne -
        sec
        rts
++      clc
        rts
rtries  !byte 0
readhd1 lda #$02                 ; OPEN_FILE, read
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
        lda cnt                  ; (fclose's answer counts too)
        pha
        lda cnt+1
        pha
        jsr fclose
        pla
        sta cnt+1
        pla
        sta cnt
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
        jsr engine               ; a kind of game there's an engine for?
        bcc +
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
        jsr asc2ck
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

; ------------------------------------------------------------------ data the start-up code needs too
rowlo   !for r, 0, 24 { !byte <($0400 + r * 40) }
rowhi   !for r, 0, 24 { !byte >($0400 + r * 40) }

t_head  !scr "c64u 2600 v0.2", 0
t_lderr !scr "could not load the game", 0
t_anykey !scr "press a key", 0
t_stuck !scr "the ultimate stopped answering", 0
scrid   !byte 0
s_ours  !text "/c64u-2600/games", 0
s_games !text "games/", 0
s_title !text "TITLE="

cur     !byte 0
ig      !byte 0
ngames  !byte 0
ivol    !byte 0
nlist   !byte 0
cmdlen  !byte 0


; what it found out about the computer
nsid    !byte 1                  ; (found by startup.asm)
sidlo   !fill 8, 0
sidhi   !byte $d4, 0, 0, 0, 0, 0, 0, 0
sidchip !fill 8, 2               ; 0 a 6581, 1 an 8580, 2 neither
sysname !fill 26, 0              ; (filled in by startup.asm)
sysmhz  !byte 0
systv   !byte 0
; sidhex: A/Y = SID X's address as text
sidhex  lda sidhi,x
        pha
        lda sidlo,x
        ldx #3
        jsr hex2
        pla
        ldx #1
        jsr hex2
        lda #<hexbuf
        ldy #>hexbuf
        rts
hex2    pha                      ; A in hex to hexbuf + X
        lsr
        lsr
        lsr
        lsr
        jsr hex1
        pla
        and #15
hex1    cmp #10
        bcc +
        adc #6                   ; (carry set: 7)
+       adc #$30
        sta hexbuf,x
        inx
        rts
hexbuf  !text "$0000", 0

        !source "gui.asm"
        !if * > MENUAT { !error "gui.asm goes past MENUAT: ", * }
        * = MENUAT               ; ---------------- MENU.OBJ
ckfont  !binary "ck.fnt", 2048, 2        ; the own font: the VIC reads it here
        !source "gui2.asm"
        !source "gui3.asm"
        !source "ui.asm"
        !source "wait.asm"
        !source "shots.asm"
        !source "look.asm"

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
        jsr engine               ; the engine image for this kind of game
        ldy #ENGBANK             ; (in the REU since the start)
        cpx #ENG2
        bcc +
        ldy #ENGBANK + 6
+       sty fbank
        lda engl,x
        sta rp
        lda engh,x
        sta rp+1
        jsr basechunks
        lda #FILBANK
        sta fbank
        jmp gamechunks

; engine: X = the engine the file in hdr was made for; carry set: none
; here. A file holds what differs from its engine, so v0.1's (bank-switched:
; Strike Zone Xmas) stays as it was; files from v0.2 on have the newer ones
engine  lda hdr+6
        and #%00001011
        cmp #8                   ; (bit 3, 8K and 16K games: 4-7)
        bcc +
        sbc #4
+       tax
        lda hdr+4
        bne +
        lda hdr+5
        cmp #2
        bcs +
        cpx #3
        bne ++
        ldx #0
        clc
        rts
+       lda engk,x
        tax
        beq ++
        clc
        rts
++      sec
        rts
engk    !byte 1, 0, 2, 3         ; single bank; (bank-switched, no collisions); with collisions: single, banked
        !byte 0, 4, 0, 5         ; 8K and 16K; with collisions
engl    !byte <BASE0, <BASE1, <BASE2, <BASE3, <BASE4, <BASE5
engh    !byte >BASE0, >BASE1, >BASE2, >BASE3, >BASE4, >BASE5

lderr   lda #<t_lderr
        ldy #>t_lderr
fatal   sta sp
        sty sp+1
        jsr cls                  ; (the title card is there)
        ldx #12
        ldy #1
        lda #7
        jsr print
        lda #<t_anykey           ; a key: back to the list
        sta sp
        lda #>t_anykey
        sta sp+1
        ldx #14
        ldy #1
        lda #15
        jsr print
        jsr getkey
        jsr setup                ; (the stack too)
        jsr ovget
        jsr irqon
        jmp mainpage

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
; through BUFA); carry set on error. Its length has to be what the header's
; table says: bytes can go missing with no error (see psum in startup.asm).
; If not: again, 3 times at most
loadfile
        lda #3
        sta rtries
-       jsr loadfil1
        bcs +
        jsr filelen
        lda rofs
        cmp flend
        bne +
        lda rofs+1
        cmp flend+1
        beq ++
+       dec rtries
        bne -
        sec
        rts
++      clc
        rts
; filelen: flend = where the last section ends (hdr's table)
filelen lda #0
        sta flend
        sta flend+1
        lda #<(hdr + 10)
        sta zm
        lda #>(hdr + 10)
        sta zm+1
        ldx hdr+9
-       ldy #2
        lda (zm),y
        ldy #5
        clc
        adc (zm),y
        sta flt
        ldy #3
        lda (zm),y
        ldy #6
        adc (zm),y
        ldy flt
        cmp flend+1
        bcc +
        bne ++
        cpy flend
        bcc +
++      sta flend+1
        sty flend
+       lda zm
        clc
        adc #8
        sta zm
        bcc +
        inc zm+1
+       dex
        bne -
        rts
flend   !byte 0, 0
flt     !byte 0
loadfil1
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
launch  jsr irqoff
        lda #$ff                 ; (the instructions' buffer is gone)
        sta ilgame
        ldx cur                  ; this game's config, for the game
        lda cfg_swb,x
        sta flagc26+3
        lda cfg_sw,x
        and #1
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
        !align 255, 0
MENUEND
MENULEN = MENUEND - MENUAT
bootsrc !pseudopc BOOTAT {       ; ---------------- the rest of the PRG
        !source "startup.asm"    ; start-up only: buffers later
        !source "logo.asm"
        !if * > OVL { !error "start-up code past OVL" }
BOOTEND
        }
BOOTLEN = BOOTEND - BOOTAT
ovsrc   !pseudopc OVL {          ; ---------------- CONFIG.OBJ
        !source "gui4.asm"
OVLEND
        }
lksrc   !pseudopc OVL {          ; ---------------- LOOK.OBJ
        !source "gui5.asm"
LKEND
        }
        !if LKEND > $d000 { !error "gui5.asm too big: ", LKEND }
        !if OVLEND > $d000 { !error "gui4.asm too big: ", OVLEND }
WORK    = MENUEND                ; buffers: see below
GAMES   = WORK + $1000           ; game table: 64 x 64 bytes
BUFA    = $e000                  ; (RAM under the KERNAL) packed chunk (the converter keeps each under 4K)
BUFB    = GAMES + $1000           ; unpacked chunk, 4K
IBUF    = BUFB + $800            ; HOW TO pages (unpacked I section, 2K)
        !if BUFB + $4300 > $d000 { !error "picture buffers (shots.asm) past $d000" }
        !if BUFB + MAXP * 64 > OVL { !error "the picker's entries past OVL" }
        !if BUFB + $1000 > $d000 { !error "buffers past $d000" }

; buffers
cmdbuf  = WORK + $500            ; 160
stat    = WORK + $50             ; 64
entry   = WORK + $90             ; 260 (one directory entry)
junk    = WORK + $1a0            ; 260 (answers not needed)
hdr     = WORK + $2b0            ; 512: a game's first 512 bytes
cfg_swb = WORK + $600            ; 64: each game's SWCHB (TV, difficulties)
cfg_sw  = WORK + $640            ; 64: 1: players' ports swapped
cfg_st  = WORK + $680            ; 64: bit 0 saved in GAMES.IDX, bit 1 changed
idxbuf  = $f100                  ; 2K: GAMES.IDX read (lists: not at the same time)
idxkeep = WORK + $800            ; 1K: its lines for games not here, kept
order   = WORK + $6c0            ; 64: the games by title
view    = WORK + $700            ; 64: the games in the list shown
ginfo   = WORK + $c00            ; 64 x 16: genre, year, players for the list
sv_swb  = WORK + $740            ; 64 each: cfg_swb, cfg_sw as they're saved
sv_sw   = WORK + $780
inibuf  = $f900                  ; 768: the settings file to write (pord: not at the same time)
lists   = $f100                  ; MAXN x 32: the drives' names
        !if ginfo + $400 > GAMES { !error "buffers overlap the game table" }
