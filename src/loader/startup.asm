; C64U 2600 LOADER - start-up only: the logo, the checks, finding the games
; (the GUI standard's startup screen). It sits after the engine images; the
; buffers (pictures) go over it once the menu is up. by Chris Kewl

LOGOBLK = 8                      ; the logo's sprites: $0200-$03ff
S_OK    = 0                      ; step: what's in the brackets
S_FAIL  = 7
S_WARN  = 14

; boot: the logo, the name and the checks: turbo, REU (16 MB: the games sit
; in its top banks) and command interface are all required. All there:
; returns. If not: says what's missing and how to turn it on, then a key
; resets.
boot    jsr cls
        jsr drawlogo
        ldx #0
        ldy #9
        lda #WHITE
        jsr text
        !scr "c64u", 0
        ldx #0
        ldy #14
        lda #YELLOW
        jsr text
        !scr "2600", 0
        ldx #0
        ldy #19
        lda #LGREY
        jsr text
        !scr "v0.2", 0
        ldx #1
        ldy #9
        lda #LBLUE
        jsr text
        !scr "atari 2600 player", 0
        ldx #2
        ldy #9
        lda #LGREY
        jsr text
        !scr "by chris kewl", 0
        lda #<t_build
        ldy #>t_build
        jsr setsp
        ldx #4
        ldy #9
        lda #DGREY
        jsr print
        lda #6
        sta brow
        lda #0
        sta nbad

        jsr findsids
        jsr myname               ; the computer, PAL or NTSC
        ldx #S_OK
        jsr step

        lda UCMD                 ; the command interface
        and #$7f
        cmp #$49
        bne +
        lda #<b_uci
        ldy #>b_uci
        jsr okline
        jmp ++
+       lda #<b_nouci
        ldy #>b_nouci
        jsr badline
        lda #<b_inmenu
        ldy #>b_inmenu
        jsr more
++
        jsr reuchk
        bcs +
        lda #<b_reu
        ldy #>b_reu
        jsr okline
        jmp ++
+       lda #<b_noreu
        ldy #>b_noreu
        jsr badline
        lda #<b_reufix
        ldy #>b_reufix
        jsr more
++
        jsr sidlines
        jsr turbochk
        bcs +
        jsr mhzline
        ldx #S_OK
        sta sysmhz
        cmp #1                   ; (registers there, but it stays slow)
        bne *+4
        ldx #S_WARN
        jsr step
        jmp ++
+       lda #<b_noturbo
        ldy #>b_noturbo
        jsr badline
        lda #<b_set
        ldy #>b_set
        jsr more
        ldx isc64u               ; the setting's name on this computer
        lda b_regl,x
        ldy b_regh,x
        jsr more
++      lda nbad
        bne +
        rts
+       lda #<b_cfg1             ; can't run
        ldy #>b_cfg1
        jsr more
        lda #<b_cfg2
        ldy #>b_cfg2
        jsr more
halt_   inc brow
        lda #<b_cant
        ldy #>b_cant
        jsr bleft
        lda #<b_nothing
        ldy #>b_nothing
        jsr bleft
        inc brow
        lda #<b_reset
        ldy #>b_reset
        jsr bleft
        jsr anykey
        jsr slowdown
        lda #$37
        sta $01
        jmp ($fffc)

; ------------------------------------------------------------------ the program's files
; loadall: finds the program's folder (WORKAROUND W3, 1541ultimate #1185:
; official firmware can't say which one it was started from) and loads the
; .OBJ files there into the REU; MENU.OBJ and CONFIG.OBJ to their places.
; Every one ends with its version and build: no mix of old and new
loadall lda #<b_look
        ldy #>b_look
        jsr busy
        lda #0
        sta stopk
        jsr findprog
        bcc +
        lda #<b_nofile
        ldy #>b_nofile
        jsr badline
        lda #<b_keep1
        ldy #>b_keep1
        jsr more
        lda #<b_keep2
        ldy #>b_keep2
        jsr more
        jmp halt_
+       lda #<b_folder
        ldy #>b_folder
        jsr pathline
        ldx #0
-       jsr part
        inx
        cpx #PARTS
        bne -
        ldx #0                   ; the menu, and Config
        jsr placed
        ldx #1
        jsr placed
        lda #$12                 ; where we are: hpath (GET_PATH, a / at the end)
        jsr cmd2
        jsr junkdp
        sta cnt
        sta cnt+1
        jsr udo
        ldx cnt
        cpx #PATHL - 1
        bcc +
        ldx #0                   ; (too long to keep: games/ on a drive's top then)
+       lda #0
        sta junk,x
        tay
        tax
-       lda junk,x
        sta hpath,x
        sta dpath,x
        beq +
        inx
        bne -
+       cpx #0
        beq +
        lda hpath-1,x
        cmp #'/'
        beq ++
        lda #'/'
        sta hpath,x
        sta dpath,x
        inx
++      ldy #0
-       lda s_games,y
        sta dpath,x
        beq +
        inx
        iny
        bne -
+       rts
junkdp  lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        lda #0
        rts

; placed: part X from the REU to where it runs
placed  jsr partreg
        lda #0
        sta rreg+2
        sta rreg+3
        lda p_lenl,x
        sta rreg+5
        lda p_lenh,x
        sta rreg+6
        lda #$91
        jsr reugo
        bcs +
        rts
+       jmp reubad
partreg lda p_tol,x              ; (X kept)
        sta rreg
        lda p_toh,x
        sta rreg+1
        lda p_bank,x
        sta rreg+4
        rts

; part: file X to its REU bank, checked; up to 3 tries (one can arrive
; short); no return if it isn't right. X kept
part    stx pno
        lda #0
        sta ptries
        ldy #0                   ; LOADING MENU.OBJ
        ldx #0
-       lda b_loading,y
        beq +
        sta bbuf,x
        inx
        iny
        bne -
+       jsr pname
        jsr bufsp
        lda sp
        ldy sp+1
        jsr busy
ptry    jsr popen
        bcc +
        lda #<b_notf
        ldy #>b_notf
        jmp pfail
+       jsr junkdp               ; its load address: not needed
        sta cnt
        sta cnt+1
        lda #2
        ldx #0
        jsr pread
        jsr udo
        lda #0
        sta pofs
        sta pofs+1
        sta psum1
        sta psum2
        lda #$ff
        tax
        jsr pread                ; the rest of it
        jsr ucmd
pnext   lda #<BUFA
        sta dp
        sta rreg
        lda #>BUFA
        sta dp+1
        sta rreg+1
        lda #0
        sta cnt
        sta cnt+1
        jsr uread
        jsr psum
        lda cnt                  ; this packet to the REU
        sta rreg+5
        ora cnt+1
        beq +
        lda cnt+1
        sta rreg+6
        lda pofs
        sta rreg+2
        lda pofs+1
        sta rreg+3
        ldx pno
        lda p_bank,x
        sta rreg+4
        lda #$90
        jsr reugo
        bcc ++
        jmp reubad
++      lda pofs
        clc
        adc cnt
        sta pofs
        lda pofs+1
        adc cnt+1
        sta pofs+1
+       jsr uack
        cmp #$30
        bne +
        jsr unext
        jmp pnext
+       jsr fclose
        lda #0                   ; its last two bytes
        sta tailb
        sta tailb+1
        lda pofs
        sec
        sbc #2
        sta rreg+2
        lda pofs+1
        sbc #0
        sta rreg+3
        bcc +                    ; (empty)
        lda #<tailb
        sta rreg
        lda #>tailb
        sta rreg+1
        lda #2
        sta rreg+5
        lda #0
        sta rreg+6
        lda #$91
        jsr reugo
        bcs reubad
        ldx pno                  ; all of it, ours?
        lda rreg+2               ; (where the version is: 2 past the data)
        sec
        sbc #2
        tay
        lda rreg+3
        sbc #0
        cmp p_lenh,x
        bne +
        tya
        cmp p_lenl,x
        bne +
        lda psum1                ; (0 and 0: nothing changed on the way)
        ora psum2
        bne +
        jsr tailok
        beq pgood
+       jsr tailok
        beq +                    ; ours, but not whole: again
        lda tailb
        cmp #VERTAG
        beq pwrong               ; another build
+       inc ptries
        lda ptries
        cmp #3
        beq pwrong
        jmp ptry
pgood   ldy #0                   ; LOADED MENU.OBJ, a * for each extra try (test builds)
        ldx #0
-       lda b_loaded,y
        beq +
        sta bbuf,x
        inx
        iny
        bne -
+       jsr pname
        !if PUBLIC = 0 {
        ldy ptries
        beq +
        lda #'*'
-       sta bbuf,x
        inx
        dey
        bne -
        tya
        sta bbuf,x
+
        }
        jsr bufsp
        ldx #S_OK
        jsr step
        ldx pno
        rts
bootstuck
        ldx #$ff
        txs
        lda #<b_stuck
        ldy #>b_stuck
        jsr badline
        jmp halt_
reubad  lda #<b_reubad
        ldy #>b_reubad
        jsr badline
        jmp halt_
pwrong  jsr pfname
        jsr tailok
        bne +
        lda #<b_whole
        ldy #>b_whole
        jsr more
        lda #<b_again
        ldy #>b_again
        jsr more
        jmp halt_
+       !if PUBLIC = 0 {
        lda tailb
        cmp #VERTAG
        bne +
        ldx #0                   ; IT'S FROM BUILD 20, NOT 21
-       lda b_from,x
        beq ++
        sta bbuf,x
        inx
        bne -
++      lda tailb+1
        jsr bnum
        ldy #0
-       lda b_not,y
        beq ++
        sta bbuf,x
        inx
        iny
        bne -
++      lda #BUILDNO
        jsr bnum
        lda #0
        sta bbuf,x
        jsr bufsp
        lda sp
        ldy sp+1
        jsr more
        jmp pcopy
+
        }
        lda #<b_match
        ldy #>b_match
        jsr more
pcopy   lda #<b_copy
        ldy #>b_copy
        jsr more
        jmp halt_
pfail   pha                      ; the file, and A/Y: why
        tya
        pha
        jsr pfname
        pla
        tay
        pla
        jsr more
        jmp pcopy
pfname  ldx #0
        jsr pname
        jsr bufsp
        ldx #S_FAIL
        jmp step
tailok  lda tailb
        cmp #VERTAG
        bne +
        lda tailb+1
        cmp #<BUILDNO
+       rts
; pname: file pno's name to bbuf + X
pname   ldy pno
        lda p_namel,y
        sta sp
        lda p_nameh,y
        sta sp+1
        ldy #0
-       lda (sp),y
        sta bbuf,x
        beq +
        jsr asc2scr
        sta bbuf,x
        inx
        iny
        bne -
+       rts
; psum: this packet (cnt bytes in BUFA) into the sums: every byte, and every
; sum so far. build_loader.py puts two bytes in each file that bring both to 0.
; (Bytes can go missing in the middle of a file, with no error: measured on an
; Ultimate 64-II when something reads its memory over the network meanwhile)
psum    lda #<BUFA
        sta zd
        lda #>BUFA
        sta zd+1
        ldx cnt+1                ; whole pages, then the rest
        ldy #0
-       cpx #0
        bne +
        cpy cnt
        beq ++
+       lda (zd),y
        clc
        adc psum1
        sta psum1
        clc
        adc psum2
        sta psum2
        iny
        bne -
        inc zd+1
        dex
        jmp -
++      rts
psum1   !byte 0
psum2   !byte 0

; popen: OPEN_FILE file pno, to read; carry set if it isn't there
popen   lda #$02
        jsr cmd2
        lda #$01
        jsr addch
        ldx pno
        lda p_namel,x
        ldy p_nameh,x
        jsr addsay
        jmp cdsend
pread   pha                      ; READ_DATA, A/X bytes at most
        lda #$04
        jsr cmd2
        pla
        jsr addch                ; (X: addch's own)
        lda cmdbuf+2
        cmp #$ff
        beq +
        lda #0
+       jmp addch

; fhere: carry clear if this folder has our MENU.OBJ: this version, this
; build. Another one's: the folder is kept in oldp, if there's nothing better
fhere   lda #0
        sta pno
        sta tailb
        sta tailb+1
        jsr popen
        bcs fhno
        lda #$06                 ; FILE_SEEK: to its last two bytes
        jsr cmd2
        lda #<(MENULEN + 4)
        jsr addch
        lda #>(MENULEN + 4)
        jsr addch
        lda #0
        jsr addch
        lda #0
        jsr addch
        jsr cdsend
        lda #2
        ldx #0
        jsr pread
        lda #0
        sta cnt
        sta cnt+1
        lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        jsr udo
        lda cnt
        cmp #2
        bne +
        lda junk
        sta tailb
        lda junk+1
        sta tailb+1
+       jsr fclose
        jsr tailok
        bne +
        clc
        rts
+       lda oldp
        bne fhno
        lda #$12
        jsr cmd2
        jsr junkdp
        sta cnt
        sta cnt+1
        jsr udo
        ldx cnt
        cpx #PATHL
        bcs fhno
        lda #0
        sta junk,x
-       lda junk,x
        sta oldp,x
        dex
        cpx #$ff
        bne -
fhno    sec
        rts

; findprog: into the program's folder; carry set if it's nowhere. What newer
; firmware says; where the DOS is; c64u-2600/ at the top of each drive; then
; folder by folder, 400 at most each time (RUN/STOP stops it)
findprog
        lda #0
        sta oldp
        lda #$15                 ; COPY_UI_PATH
        jsr cmd2
        jsr junkdp
        sta cnt
        sta cnt+1
        jsr udo
        jsr uok
        bcs +
        ldx cnt
        beq +
        cpx #PATHL
        bcs +
        lda #0
        sta junk,x
        lda #<junk
        ldy #>junk
        jsr fpcd
        bcs *+5
        jmp fpyes
+       jsr fhere
        bcs *+5
        jmp fpyes
        lda #<s_root
        ldy #>s_root
        jsr cdsay
        bcs fpwalk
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
        bcs +
        lda #$11                 ; /drive/c64u-2600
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
        lda #<s_cdir
        ldy #>s_cdir
        jsr addsay
        jsr cdsend
        bcs ++
        jsr fhere
        bcc fpyes
++      inc ivol
        jmp -
+       !if PUBLIC = 0 {         ; (test builds: a quick look first)
        lda #<s_test
        ldy #>s_test
        jsr fpcd
        bcc fpyes
        }
fpwalk  lda #0                   ; 2 levels deep on the drives, 2 on the FTP server
        ldx #2                   ; (it can be huge: WORKAROUND W12, it isn't in the
        jsr walk                 ; list of drives either), then 4 on the drives
        bcc fpyes
        lda #1
        ldx #2
        jsr walk
        bcc fpyes
        lda #0
        ldx #4
        jsr walk
        bcc fpyes
        lda oldp                 ; only another build's: loading it says so
        beq +
        lda #<oldp
        ldy #>oldp
        jmp cdsay
+       sec
        rts
fpyes   clc
        rts
fpcd    jsr cdsay
        bcs +
        jmp fhere
+       rts
cdsay   sta wsay                 ; CHANGE_DIR to the path at A/Y
        sty wsay+1
        lda #$11
        jsr cmd2
        lda wsay
        ldy wsay+1
        jsr addsay
        jmp cdsend
wsay    !byte 0, 0

; walk: every folder from the top, each level's names at WNAMES + 1K x level
WNAMES  = $4000                  ; (MENU.OBJ isn't there yet)
WDEEP   = 4
; X levels deep, from / (A = 0) or /ftp/
walk    stx wdeep
        ldy #0
        sty wdep
        sty wvis
        sty wvis+1
        cmp #0
        beq +
        ldy #s_wftp - s_wroot
+       ldx #0
-       lda s_wroot,y
        sta wpath,x
        beq +
        iny
        inx
        bne -
+       stx wlen
wvisit  inc wvis
        bne +
        inc wvis+1
+       lda wvis
        cmp #<400
        lda wvis+1
        sbc #>400
        bcs wno
        lda stopk
        bne wno
        ldx wdep
        lda #0
        sta wi,x
        sta wn,x
        lda wlen
        sta wl,x
        lda #<wpath
        ldy #>wpath
        jsr fpcd
        bcs +
        rts
+       ldx wdep
        cpx wdeep
        bcs wnext
        lda #<wpath              ; (fhere, or a folder that isn't there)
        ldy #>wpath
        jsr cdsay
        bcs wnext
        lda #<WNAMES
        sta tp
        lda wdep
        asl
        asl
        adc #>WNAMES
        sta tp+1
        jsr dirlist1
        txa
        ldx wdep
        sta wn,x
wnext   ldx wdep
        lda wi,x
        cmp wn,x
        bcc wgo
        cpx #0
        beq wno
        dec wdep
        jmp wnext
wno     sec
        rts
wgo     inc wi,x
        jsr name32
        sta zd
        txa
        asl
        asl
        sty wt
        adc wt
        adc #>WNAMES
        sta zd+1
wadd    ldx wdep                 ; its name after this level's path
        lda wl,x
        tax
        ldy #0
-       lda (zd),y
        beq +
        sta wpath,x
        inx
        iny
        cpx #PATHL - 2
        bcc -
        bcs wnext                ; (too long)
+       lda #'/'
        sta wpath,x
        inx
        lda #0
        sta wpath,x
        stx wlen
        inc wdep
        jmp wvisit
wdep    !byte 0
wvis    !byte 0, 0
wlen    !byte 0
wdeep   !byte 0
s_wroot !text "/", 0
s_wftp  !text "/ftp/", 0
wt      !byte 0
wn      !fill WDEEP + 1, 0
wi      !fill WDEEP + 1, 0
wl      !fill WDEEP + 1, 0
wpath   !fill PATHL + 1, 0
oldp    !fill PATHL + 1, 0
s_root  !text "/", 0
s_cdir  !text "/c64u-2600", 0
        !if PUBLIC = 0 {
s_test  !text "/ftp/CBM Folder/2600/v0.2-test", 0
        }

PARTS   = 5
pno     !byte 0
ptries  !byte 0
pofs    !byte 0, 0
tailb   !byte 0, 0
p_namel !byte <s_pmenu, <s_pconf, <s_plook, <s_peng, <s_peng2
p_nameh !byte >s_pmenu, >s_pconf, >s_plook, >s_peng, >s_peng2
p_bank  !byte ENGBANK + 2, ENGBANK + 1, ENGBANK + 4, ENGBANK, ENGBANK + 6
p_lenl  !byte <MENULEN, <(OVLEND - OVL), <(LKEND - OVL), <ENGLEN, <ENGLEN2      ; (the data; 2 check bytes, version, build after it)
p_lenh  !byte >MENULEN, >(OVLEND - OVL), >(LKEND - OVL), >ENGLEN, >ENGLEN2
p_tol   !byte <MENUAT, <OVL
p_toh   !byte >MENUAT, >OVL
s_pmenu !text "MENU.OBJ", 0
s_pconf !text "CONFIG.OBJ", 0
s_plook !text "LOOK.OBJ", 0
s_peng  !text "ENGINE.OBJ", 0
s_peng2 !text "ENGINE2.OBJ", 0

; bootgames: find the games; none: say so, and a key looks again
bootgames
        lda brow
        sta brow0
        jsr iniread              ; the menu's settings: another games folder?
        jsr usefold
        jsr findgames
        bcc +
        jmp nogames
+       lda #<b_gamesin
        ldy #>b_gamesin
        jsr pathline
        jmp found
; pathline: A/Y and the folder we're in, as a step
pathline
        sta plpre+1
        sty plpre+2
        lda #$12                 ; GET_PATH
        jsr cmd2
        lda #<junk
        sta dp
        lda #>junk
        sta dp+1
        lda #0
        sta cnt
        sta cnt+1
        jsr udo
        ldy #0
        tya
        sta (dp),y
        lda cnt                  ; its last 24 letters
        sec
        sbc #24
        bcs +
        lda #0
+       clc
        adc #<junk
        sta sp
        lda #>junk
        adc #0
        sta sp+1
        lda cnt                  ; (cut: from a whole folder name)
        cmp #25
        bcc ++
        ldy #$ff
-       iny
        lda (sp),y
        beq ++
        cmp #'/'
        bne -
        tya
        clc
        adc sp
        sta sp
        bcc ++
        inc sp+1
++      ldx #0
plpre   lda b_folder,x
        beq +
        sta bbuf,x
        inx
        bne plpre
+       ldy #0
-       lda (sp),y
        beq +
        sty ivol
        jsr asc2scr
        ldy ivol
        sta bbuf,x
        inx
        iny
        bne -
+       lda #0
        sta bbuf,x
        jsr bufsp
        ldx #S_OK
        jmp step
found   ldx #0                   ; FOUND n GAMES
-       lda b_found,x
        beq +
        sta bbuf,x
        inx
        bne -
+       lda ngames
        jsr bnum
        ldy #0
-       lda b_games,y
        sta bbuf,x
        beq +
        inx
        iny
        bne -
+       lda ngames
        cmp #1
        bne +
        lda #0                   ; (1 GAME)
        sta bbuf-1,x
+       jsr bufsp
        ldx #S_OK
        jmp step

nogames lda #0                   ; none: the menu says so, and asks
        sta ngames
        lda #<b_nogames
        ldy #>b_nogames
        jsr setsp
        ldx #S_WARN
        jmp step

; bootend: about a second to read it, then the logo off
bootend ldx #50
-       jsr frame
        dex
        bne -
        stx $d015
        stx $d01c
        rts

; ------------------------------------------------------------------ the lines
; okline / badline / more / bleft: the text at A/Y as a step that's OK, that
; FAILED, under a step, or from the left edge; step: X = S_.., the text at sp
okline  jsr setsp
        ldx #S_OK
        beq step
badline inc nbad
        jsr setsp
        ldx #S_FAIL
step    lda sp
        pha
        lda sp+1
        pha
        txa
        pha
        ldx brow                 ; (over what it was busy with)
        jsr clrrow
        lda #<b_brack
        ldy #>b_brack
        jsr setsp
        lda #LGREY
        ldy #0
        jsr bprow
        pla
        pha
        clc
        adc #<b_words
        sta sp
        lda #>b_words
        adc #0
        sta sp+1
        pla
        cmp #S_OK
        beq +
        cmp #S_WARN
        beq ++
        lda #2                   ; FAILED red
        !byte $2c
++      lda #YELLOW
        !byte $2c
+       lda #13                  ; OK light green
        ldy #1
        jsr bprow
        pla
        sta sp+1
        pla
        sta sp
        lda #WHITE
        ldy #9
        jsr bprow
        inc brow
        rts
busy    jsr setsp                ; what it's doing now: the next step goes over it
        ldx brow
        jsr clrrow
        lda #LGREY
        ldy #9
        jmp bprow
more    jsr setsp
        lda #LGREY
        ldy #9
        jsr bprow
        inc brow
        rts
bleft   jsr setsp
        lda #WHITE
        ldy #0
        jsr bprow
        inc brow
        rts
bprow   ldx brow
        jmp print
bufsp   lda #<bbuf
        ldy #>bbuf
setsp   sta sp
        sty sp+1
        rts

; bnum: A (0-99) to bbuf + X
bnum    ldy #$30
-       cmp #10
        bcc +
        sbc #10
        iny
        bne -
+       cpy #$30
        beq +
        pha
        tya
        sta bbuf,x
        inx
        pla
+       ora #$30
        sta bbuf,x
        inx
        rts

; ------------------------------------------------------------------ the checks
; myname: bbuf = the Ultimate's own name (UCI control target, $28), then
; ", PAL" or ", NTSC". isc64u: 0 an Ultimate 64, 1 a C64 Ultimate, 2 unknown
myname  lda #2
        sta isc64u
        ldx #0
        lda UCMD
        and #$7f
        cmp #$49
        bne mnone
        lda #$04
        sta UCTL                 ; (abort whatever was going on)
        jsr frame
        jsr frame
        lda #$04
        sta UCMD
        lda #$28
        sta UCMD
        lda #$00
        sta UCMD
        lda #$01
        sta UCTL
        ldy #50                  ; a second at most
-       jsr frame
        lda UCTL
        bmi +
        dey
        bne -
+       ldx #0
-       lda UCTL
        bpl +
        lda UDAT
        cpx #24
        bcs -
        pha
        jsr asc2ck
        sta sysname,x            ; (for System Properties)
        pla
        jsr asc2scr
        sta bbuf,x
        inx
        bne -
+       lda UCTL                 ; (the status text too)
        and #$40
        beq +
        lda USTA
        jmp +
+       lda #$02
        sta UCTL
        cpx #0
        beq mnone
        ldy #0
        lda bbuf                 ; C... or U...
        cmp #3
        bne +
        iny
+       sty isc64u
        jmp mtv
mnone   ldx #0
-       lda b_c64,x
        beq mtv
        sta bbuf,x
        inx
        bne -
mtv     ldy #0                   ; PAL: a line past 263 within a frame or two
        sty tvn
        sty tvn+1
        sty tvn+2
-       lda $d011
        bpl +
        lda $d012
        cmp #$10
        bcc +
        lda $d011                ; (still past 255: not line 16 by now)
        bmi mpal
+       inc tvn
        bne -
        inc tvn+1
        bne -
        inc tvn+2                ; ($d012 reads: enough at 64 MHz too)
        lda tvn+2
        cmp #2
        bne -
        ldy #b_ntsc - b_pal
        sty systv
mpal
-       lda b_pal,y
        sta bbuf,x
        beq +
        inx
        iny
        bne -
+       jmp bufsp
tvn     !byte 0, 0, 0

; findsids: every SID, up to 8, the way the GUI standard's demo does it: a
; SID's oscillator 3 reads 0 for as long as its test bit is on, then counts
; up. An empty address can't do that, and a copy of a SID found before moves
; that one too. WORKAROUND W9: an ARMSID reads $ff, not 0, while it's held (measured
; 2027-01-01). At 1 MHz. ($df00 and up: the REU and command interface)
findsids
        lda $d031
        pha
        lda #0
        sta $d031
        sta zd
        lda #$d4
        sta zd+1
        lda #1
        sta nsid                 ; ($d400 is there: sidlo, sidhi)
fsnext  lda zd
        clc
        adc #$20
        sta zd
        bcc +
        inc zd+1
        lda zd+1
        cmp #$d8
        bne ++
        lda #$de
        sta zd+1
++      cmp #$df
        beq fsdone
+       jsr issid
        bcs fsnext
        ldx nsid
        lda zd
        sta sidlo,x
        lda zd+1
        sta sidhi,x
        inc nsid
        cpx #7
        bne fsnext
fsdone  ldx nsid                 ; which chip each one is
-       dex
        jsr sidtype
        txa
        bne -
        pla
        sta $d031
        rts

; issid: carry clear if there's a SID at zd that isn't a copy of another
issid   lda #$28                 ; those found before: hold still
        jsr holdall
        ldx #ISSN - 1            ; silent, and its own held too
-       ldy issreg,x
        lda issval,x
        sta (zd),y
        dex
        bpl -
        jsr quietzd
        bcs issend
        ldy #18
        lda #$20
        sta (zd),y
        lda #0
        sta slast
        sta slim
        lda #8                   ; (2048 looks: 50 ms)
        sta slim+1
        ldy #27
-       lda (zd),y               ; up a step every 256 cycles, never back
        cmp #$ff                 ; (an ARMSID that hasn't started yet)
        bne +
        lda slast
        bne issno
+       cmp slast
        bcc issno
        tax
        sbc slast
        cmp #12                  ; (an ARMSID skipped 5 once)
        bcs issno
        stx slast
        cpx #24
        bcs issyes
        dec slim
        bne -
        dec slim+1
        bne -
issno   sec
        bcs issend
issyes  ldx nsid                 ; the others didn't move?
-       dex
        lda sidlo,x
        sta zm
        lda sidhi,x
        sta zm+1
        jsr quiet
        bcs issend
        txa
        bne -
        ldy #18
        lda #$28
        sta (zd),y
        jsr quietzd
issend  php
        lda #0
        ldx #ISSN - 1
-       ldy issreg,x
        sta (zd),y
        dex
        bpl -
        jsr holdall              ; (A = 0: let go)
        plp
        rts
issreg  !byte 18, 15, 14, 11, 4, 24
ISSN    = * - issreg
issval  !byte $28, 1, 0, 0, 0, $80
slast   !byte 0
slim    !byte 0, 0

; holdall: A to voice 3's control register of every SID found
holdall sta shold
        ldx nsid
-       dex
        lda sidlo,x
        sta zm
        lda sidhi,x
        sta zm+1
        ldy #18
        lda shold
        sta (zm),y
        txa
        bne -
        rts
shold   !byte 0

; quiet: carry clear if oscillator 3 of the SID at zm stays 0, or $ff (X kept)
quietzd lda zd
        sta zm
        lda zd+1
        sta zm+1
quiet   ldy #40                  ; (a moment first)
-       dey
        bne -
        ldy #24
        sty sqn
        ldy #27
        lda (zm),y
        beq +
        cmp #$ff
        bne ++
+
-       cmp (zm),y
        bne ++
        dec sqn
        bne -
        clc
        rts
++      sec
        rts
sqn     !byte 0

; sidtype: sidchip + X = 0 a 6581, 1 an 8580, 2 neither (SounDemoN's test:
; voice 3's saw, just restarted, reads 3 or 2; it counts single cycles, so
; at 1 MHz and away from the badlines). X kept
sidtype ldy sidhi,x
        lda sidlo,x
        ora #$12
        sta st1+1
        sta st4+1
        sta st6+1
        sty st1+2
        sty st4+2
        sty st6+2
        eor #$1c
        sta st2+1
        sty st2+2
        ora #1
        sta st3+1
        sty st3+2
        eor #$14
        sta st5+1
        sty st5+2
        jsr frame
        lda #$ff
-       cmp $d012
        bne -
st1     sta $d412
st2     sta $d40e
st3     sta $d40f
        lda #$20
st4     sta $d412
st5     lda $d41b
        ldy #0
st6     sty $d412
        cmp #3
        beq +
        iny
        cmp #2
        beq +
        iny
+       tya
        sta sidchip,x
        rts

; sidlines: SID 1 AT $D400, 8580; the second too, or SID 2 TO 8: $D420-$D7E0
sidlines
        ldx #0
        jsr sidline
        lda nsid
        cmp #2
        bcc +
        bne ++
        ldx #1
sidline stx sidx
        lda #<b_sid
        ldy #>b_sid
        jsr bstr
        ldx sidx
        inx
        txa
        ldx bbn
        jsr bnum
        stx bbn
        lda #<b_at
        ldy #>b_at
        jsr baddt
        ldx sidx
        jsr baddr
        ldx sidx
        lda sidchip,x
        cmp #2
        bcs sidout
        tax
        lda b_chipl,x
        ldy b_chiph,x
        jsr baddt
sidout  jsr bufsp
        ldx #S_OK
        jmp step
+       rts
++      lda #<b_sid2
        ldy #>b_sid2
        jsr bstr
        lda nsid
        ldx bbn
        jsr bnum
        stx bbn
        lda #<b_colon
        ldy #>b_colon
        jsr baddt
        ldx #1
        jsr baddr
        lda #<b_dash
        ldy #>b_dash
        jsr baddt
        ldx nsid
        dex
        jsr baddr
        jmp sidout
bstr     ldx #0                   ; the text at A/Y to bbuf; baddt: added to it
        stx bbn
baddt    jsr setsp
        ldy #0
        ldx bbn
-       lda (sp),y
        sta bbuf,x
        beq +
        inx
        iny
        bne -
+       stx bbn
        rts
baddr   jsr sidhex               ; SID X's address added
        ldy #0
        ldx bbn
-       lda hexbuf,y
        and #$3f                 ; (A-F: this font's capitals)
        sta bbuf,x
        beq +
        inx
        iny
        bne -
+       stx bbn
        rts
bbn      !byte 0

; reuchk: carry clear if there are 16 MB: a byte in bank $f8 has to survive
; writes where a smaller REU would wrap around to
reuchk  lda #$5a
        sta rbyte
        ldy #$f8
        jsr rput
        lda #$a5
        sta rbyte
        ldx #NWRAP - 1
-       ldy rwrap,x
        jsr rput
        dex
        bpl -
        lda #0
        sta rbyte
        ldy #$f8
        lda #$91                 ; REU -> C64
        jsr rgo
        lda rbyte
        cmp #$5a
        beq +
        sec
        rts
+       clc
        rts
rput    lda #$90                 ; C64 -> REU: rbyte to bank Y, offset 0
rgo     sty rreg+4
        pha
        stx rgox
        ldx #<rbyte
        stx rreg
        ldx #>rbyte
        stx rreg+1
        ldx #0
        stx rreg+2
        stx rreg+3
        stx rreg+6
        inx
        stx rreg+5
        pla
        jsr reugo
        ldx rgox
        rts
rgox    !byte 0
; reugo: WORKAROUND W1 (1541ultimate #1329), as the GUI standard's demo: A =
; $90 to the REU, $91 from it; $df02-$df08 from rreg. Firmware 3.16 and older
; turns the REU off for 0.1 ms, once, from 7 ms to over 3 seconds after it
; starts a program, and what goes to it right then is lost. So: read the
; registers back, move, compare, and again if it didn't arrive. Carry set:
; not in 8 tries
reugo   sta rcmd
        lda #8
        sta rtry
rgagain lda rcmd
rgtwo   sta rnow
rgset   lda #0
        sta $df0a
        ldy #6
-       lda rreg,y
        sta $df02,y
        dey
        bpl -
        ldy #6
-       lda $df02,y
        eor rreg,y
        cpy #4                   ; (the bank: a real REU has 3 bits of it)
        bne +
        and #7
+       tax
        bne rgbad
        dey
        bpl -
        lda rnow
        sta $df01
        ldx $df00                ; (reading it clears it)
        cmp #$93
        beq +
        lda #$93
        bne rgtwo
+       txa
        and #$60                 ; finished, and no difference
        cmp #$40
        beq rgok
        dec rtry
        bne rgagain
        sec
        rts
rgbad   dec rtry
        bne rgset
        sec
        rts
rgok    clc
        rts
rreg    !fill 7, 0
rcmd    !byte 0
rnow    !byte 0
rtry    !byte 0
rwrap   !byte $78, $38, $18, $08, $00
NWRAP   = * - rwrap
rbyte   !byte 0

; turbochk: carry clear if the turbo registers are there. The .cfg next to
; the program turns them on about 2.6 seconds after it starts: wait for up to
; 4 seconds (NTSC 3.5)
turbochk
        ldx #210
-       lda $d031
        cmp #$ff
        bne +
        jsr frame
        dex
        bne -
        sec
        rts
+       ldx lturbo               ; (setup saw it: it's set already)
        cpx #$ff
        bne +
        sta lturbo
+       lda #$8f                 ; (bit 7: no badlines)
        sta $d031
        clc
        rts

; mhzline: TURBO: nn MHZ in bbuf, A = the speed. WORKAROUND W8: the Ultimate keeps the turbo
; off for the first 2.6 seconds or so of a program it starts, whatever $d031
; says: so it's timed again until it's fast, for about 4 seconds at most
mhzline lda #80
        sta tvn+2
-       jsr speed
        lda tvn+1
        cmp #>16000              ; (1 MHz: 39,866 ticks and more)
        bcc +
        dec tvn+2
        bne -
+       jsr speed                ; (again: it may have come on halfway)
        ldx #0                   ; the first speed it's fast enough for
-       lda tvn
        cmp mhzlo,x
        lda tvn+1
        sbc mhzhi,x
        bcc +
        inx
        cpx #NMHZ
        bne -
+       lda mhzval,x
        pha
        ldx #0
-       lda b_turbo,x
        beq +
        sta bbuf,x
        inx
        bne -
+       pla
        pha
        jsr bnum
        ldy #0
-       lda b_mhz,y
        sta bbuf,x
        beq +
        inx
        iny
        bne -
+       jsr bufsp
        pla
        rts
; speeds, and the most ticks each may take (the GUI standard's demo's steps)
mhzval  !byte 64, 48, 40, 32, 24, 20, 16, 14, 12, 10, 8, 6, 4, 3, 2, 1
mhzlo   !byte <739, <989, <1190, <1493, <2003, <2416, <3043, <3497, <4109, <4983, <6327, <8666, <13746, <19446, <33221
NMHZ    = * - mhzlo
mhzhi   !byte >739, >989, >1190, >1493, >2003, >2416, >3043, >3497, >4109, >4983, >6327, >8666, >13746, >19446, >33221

; speed: tvn = the 1 MHz ticks that 39,866 cycles take (CIA 2 timer A), from
; the top of a frame: no badlines there when it's fast
speed   jsr frame
        lda #$ff
        sta $dd04
        sta $dd05
        ldx #31
        ldy #0
        lda #$19                 ; go, once
        sta $dd0e
        jsr timed
        lda #0
        sta $dd0e
        lda $dd04
        eor #$ff
        sta tvn
        lda $dd05
        eor #$ff
        sta tvn+1
        rts

        !align 15, 0             ; (all in one page: no extra cycles)
timed   dey
        bne timed
        dex
        bne timed
        rts

; frame: to the top of the next frame (A lost)
frame
-       lda $d011
        bpl -
-       lda $d011
        bmi -
        rts

; anykey: every key up, then any key
anykey  lda #0
        sta $dc00
-       lda $dc01
        cmp #$ff
        bne -
-       lda $dc01
        cmp #$ff
        beq -
        rts

; ------------------------------------------------------------------ the logo
; 8 sprites, no raster tricks: the A (0, 1), the stripes left (2-4) and
; right (5-7) of it
drawlogo
        ldx #0
-       lda logo,x
        sta LOGOBLK * 64,x
        lda logo + 256,x
        sta LOGOBLK * 64 + 256,x
        inx
        bne -
        ldx #7
-       txa
        clc
        adc #LOGOBLK
        sta $07f8,x
        lda logocol,x
        sta $d027,x
        dex
        bpl -
        ldx #15
-       lda logopos,x
        sta $d000,x
        dex
        bpl -
        lda #0
        sta $d010
        sta $d017
        sta $d01d
        sta $d01b
        lda #$fc
        sta $d01c
        lda #8                   ; orange
        sta $d025
        lda #6                   ; blue
        sta $d026
        lda #$ff
        sta $d015
        rts
logopos !byte 44, 50, 44, 71, 24, 50, 24, 66, 24, 74, 64, 50, 64, 66, 64, 74
logocol !byte 1, 1, 2, 7, 5, 2, 7, 5

brow    !byte 0                  ; the next line's row
brow0   !byte 0
nbad    !byte 0
isc64u  !byte 0
bbuf    !fill 41, 0

b_brack !scr "[      ]", 0
b_words !scr "  ok  ", 0
        !scr "failed", 0
        !scr " warn ", 0
b_c64   !scr "commodore 64", 0
b_pal   !scr ", pal", 0
b_ntsc  !scr ", ntsc", 0
b_uci   !scr "command interface", 0
b_reu   !scr "reu: 16 mb", 0
b_sid   !scr "sid ", 0
b_at    !scr " at ", 0
b_sid2  !scr "sid 2 to ", 0
b_colon !scr ": ", 0
b_dash  !scr "-", 0
b_6581  !scr ", 6581", 0
b_8580  !scr ", 8580", 0
b_chipl !byte <b_6581, <b_8580
b_chiph !byte >b_6581, >b_8580
b_turbo !scr "turbo: ", 0
b_mhz   !scr " mhz", 0
b_folder !scr "folder ", 0
b_gamesin !scr "games ", 0
b_look  !scr "looking for the program files", 0
b_nofile !scr "menu.obj not found", 0
b_keep1 !scr "keep all its files together in", 0
b_keep2 !scr "a folder named c64u-2600", 0
b_loading !scr "loading ", 0
b_loaded !scr "loaded ", 0
b_notf  !scr "file not found", 0
b_match !scr "doesn't match this release", 0
b_from  !scr "it's from build ", 0
b_not   !scr ", not ", 0
b_whole !scr "it didn't arrive whole, 3 times", 0
b_again !scr "start the program again", 0
b_copy  !scr "copy all the files again", 0
b_stuck !scr "the ultimate stopped answering", 0
b_reubad !scr "the reu isn't answering", 0
b_found !scr "found ", 0
b_games !scr " games", 0
b_nouci !scr "needs the command interface", 0
b_inmenu !scr "turn it on in the ultimate menu", 0
b_noreu !scr "needs a 16 mb reu", 0
b_reufix !scr "set reu size to 16 mb, reu on", 0
b_noturbo !scr "needs turbo, it is off", 0
b_set   !scr "set turbo control to", 0
b_reg0  !scr "u64 turbo registers", 0
b_reg1  !scr "c64u turbo registers", 0
b_reg2  !scr "c64u or u64 turbo registers", 0
b_regl  !byte <b_reg0, <b_reg1, <b_reg2
b_regh  !byte >b_reg0, >b_reg1, >b_reg2
b_cfg1  !scr "or keep c64u-2600.cfg next to", 0
b_cfg2  !scr "c64u-2600.prg", 0
b_cant  !scr "this program can't run here.", 0
b_nothing !scr "nothing was loaded.", 0
b_reset !scr "press any key to reset", 0
b_nogames !scr "no games found", 0
        !source "buildtext.asm"
