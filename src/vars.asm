; C64U 2600 LOADER - program variables (absolute: the runtime clears zero page)
; by Chris Kewl

cpl     !byte 0
maxl    !byte 0
turbo   !byte 0
oldturbo !byte 0
period  !word 0
offset  !byte 101              ; current mode's picture position
offs    !byte 123, 0, 101        ; saved position per mode (raster, -, timer)
mode    !byte 2              ; 0 raster lines (key 1), 2 timer lines (key 2)
tailv   !byte 1
fvec    !word f0
fret    !word lineC
lmode   !byte 2
offlo   !byte 1
cline   !byte 0
fine    !byte 0
wchg    !byte 0
ftries  !byte 0
lcur    !byte 0
tail    !byte 1
tailsum !byte 0
den     !word 0
base    !byte 0
rem     !word 0
err     !word 0
ssum    !word 0
rr      !word 0
rpad    !byte 0
padn    !byte 0
colhi   !byte 0
collo   !byte 0
ysave   !byte 0
xsave   !byte 0
lo      !word 0
hi      !word 0
mid     !word 0
na      !word 0
th      !byte 0
tl      !byte 0
a0      !byte 0
a1      !byte 0
a2      !byte 0
d0      !byte 0
d1      !byte 0
r0      !byte 0
r1      !byte 0
tgt     !byte 0
frames  !byte 0
hbeat   !byte 0
frames2 !word 0
sv19    !byte 0
svdc    !byte 0
svdd    !byte 0
spur    !word 0
rcount  !word 0
enl     !byte 0
enh     !byte 0
exl     !byte 0
exh     !byte 0
ex19    !byte 0
lastpc  !word 0
tlines  !byte 0
joy     !byte 0
swbase  !byte $0b                ; the 2600's switches: color, difficulties B (CONFIG)
pswap   !byte 0                  ; 1: player 1 on port 1, player 2 on port 2 (CONFIG)
