#!/bin/sh
# Pixel check: run the translated game and compare every picture line with
# the 2600 reference model (ref2600.py + tia.py, matched against Stella).
# usage: test/check.sh ROM NAME [GAMEDIR] [FRAMES] [SEED]
set -e
ROM="$1"; NAME="$2"; GAMEDIR="$3"; FRAMES="${4:-40}"; SEED="${5:-7}"
HERE=$(cd "$(dirname "$0")/.." && pwd)
W="$HERE/build/check-$NAME"
mkdir -p "$W"
cp "$ROM" "$W/rom.bin"
cp "$HERE/test/m2sim.asm" "$HERE/src/macros.asm" "$HERE/src/vtrack.asm" "$W/"
EXTRA=""
[ -n "$GAMEDIR" ] && [ -f "$GAMEDIR/extra.txt" ] && EXTRA="$EXTRA --extra $GAMEDIR/extra.txt"
[ -n "$GAMEDIR" ] && [ -f "$GAMEDIR/rts.txt" ] && EXTRA="$EXTRA --rts $GAMEDIR/rts.txt"
OPTS="--topline 32"
[ -n "$GAMEDIR" ] && [ -f "$GAMEDIR/options" ] && OPTS=$(cat "$GAMEDIR/options")
python3 "$HERE/tools/recomp.py" "$ROM" "$W/game.asm" $EXTRA $OPTS
DEFS=""; [ -n "$GAMEDIR" ] && [ -f "$GAMEDIR/collisions" ] && { DEFS="-DCOLL=1"; export COLL=1; }
(cd "$W" && acme -f plain $DEFS -l m2.lbl m2sim.asm)
(cd "$W" && { echo "SKIPTEST = 1"; sed 's/"m2.bin"/"m2s.bin"/' m2sim.asm; } > m2sim_skip.asm && acme -f plain $DEFS -l m2s.lbl m2sim_skip.asm)
PY=python3; command -v pypy3 >/dev/null && PY=pypy3
# frame length, palette and picture start for the reference model, from the options
REGION=ntsc; case "$OPTS" in *"--region pal"*) REGION=pal;; esac
LPF=262; case "$OPTS" in *"--hz 50"*) LPF=312;; esac
TOPLINE=$(echo "$OPTS" | sed -n 's/.*--topline \([0-9]*\).*/\1/p'); TOPLINE=${TOPLINE:-32}
export REGION LPF TOPLINE ROM=rom.bin
echo "every frame drawn:"
(cd "$W" && $PY "$HERE/test/m2test.py" "$FRAMES" "$SEED")
echo "every other frame skipped (checks the drawn ones):"
(cd "$W" && SKIPTEST=1 M2BIN=m2s.bin M2LBL=m2s.lbl $PY "$HERE/test/m2test.py" "$FRAMES" "$SEED")
