#!/bin/sh
# Pixel check for an 8K or 16K game (F8, F6; tools/multi.py): native code of
# all banks plus the interpreter, against the 2600 reference model.
# usage: test/checkm.sh ROM NAME GAMEDIR [FRAMES] [SEED]
# GAMEDIR/profile.json: from test/bankprof.py (build.sh makes it)
set -e
ROM="$1"; NAME="$2"; GAMEDIR="$3"; FRAMES="${4:-200}"; SEED="${5:-7}"
HERE=$(cd "$(dirname "$0")/.." && pwd)
W="$HERE/build/check-$NAME"
mkdir -p "$W"
cp "$HERE/src/interp_tab.asm" "$HERE/src/macros.asm" "$HERE/src/vtrack.asm" "$HERE/test/m3sim.asm" "$W/"
DEFS="-DMULTI=1"; [ -f "$GAMEDIR/collisions" ] && DEFS="$DEFS -DCOLL=1"
OPTS=$(cat "$GAMEDIR/options")
# (the color-clash fallback shades are off: the reference model has no notion of them)
export NOALT=1
python3 "$HERE/tools/multi.py" prep "$ROM" "$W" "$GAMEDIR/profile.json" -- $OPTS
(cd "$W" && acme -f plain $DEFS -l m3.lbl m3sim.asm)
python3 "$HERE/tools/multi.py" build "$ROM" "$W" "$GAMEDIR/profile.json" "$W/m3.lbl" -- $OPTS
(cd "$W" && acme -f plain $DEFS -l m3.lbl m3sim.asm)
(cd "$W" && acme -f plain $DEFS -DSKIPTEST=1 -l m3s.lbl m3sim.asm)
PY=python3; command -v pypy3 >/dev/null && PY=pypy3
REGION=ntsc; case "$OPTS" in *"--region pal"*) REGION=pal;; esac
LPF=262; case "$OPTS" in *"--hz 50"*) LPF=312;; esac
TOPLINE=$(echo "$OPTS" | sed -n 's/.*--topline \([0-9]*\).*/\1/p')
COLL=""; [ -f "$GAMEDIR/collisions" ] && COLL=1
export REGION LPF TOPLINE COLL ROM=$(cd "$(dirname "$ROM")" && pwd)/$(basename "$ROM")
echo "every frame drawn:"
(cd "$W" && $PY "$HERE/test/m3test.py" "$FRAMES" "$SEED")
echo "every other frame skipped (checks the drawn ones):"
(cd "$W" && SKIPTEST=1 M3BIN=m3s.bin M3LBL=m3s.lbl $PY "$HERE/test/m3test.py" "$FRAMES" "$SEED")
