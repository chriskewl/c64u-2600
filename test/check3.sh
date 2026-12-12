#!/bin/sh
# Pixel check for a bank-switched (F4, 32K) game: translated bank 0 plus the
# interpreter, against the 2600 reference model. Builds with ./build.sh first.
# The color-clash fallback shades are switched off here (the reference model
# has no notion of them), so every pixel must match.
# usage: test/check3.sh ROM NAME GAMEDIR [FRAMES] [SEED]
set -e
ROM="$1"; NAME="$2"; GAMEDIR="$3"; FRAMES="${4:-200}"; SEED="${5:-7}"
HERE=$(cd "$(dirname "$0")/.." && pwd)
"$HERE/build.sh" "$ROM" "$NAME" "$GAMEDIR" > /dev/null
W="$HERE/build/check-$NAME"
mkdir -p "$W"
B="$HERE/build/$NAME"
cp "$B/bank0.rom" "$B/game.asm" "$B/banks.asm" "$B/natdef.asm" "$B/tail.bin" "$B/resmain.bin" "$B/resio.bin" "$B/reu.bin" "$B/reu.lz" "$W/"
cp "$HERE/src/interp_tab.asm" "$HERE/src/macros.asm" "$HERE/src/native.asm" "$HERE/src/vtrack.asm" "$HERE/src/vtsh.asm" "$HERE/test/m3sim.asm" "$W/"
python3 - "$W/game.asm" <<'PYEOF'
import sys
p = sys.argv[1]; s = open(p).read()
i = s.index('C64COL\n'); j = s.index('C64ALT\n')
col = s[i + 7:j].rstrip('\n')
rows = s[j + 7:].split('\n')[:8]
s = s[:j + 7] + col + s[j + 7 + len('\n'.join(rows)):]
open(p, 'w').write(s)
PYEOF
DEFS=""; [ -f "$GAMEDIR/collisions" ] && DEFS="-DCOLL=1"
BANKS="--resident 1,2,6 --window 3,4,5,7"
[ -f "$GAMEDIR/banks" ] && BANKS=$(cat "$GAMEDIR/banks")
(cd "$W" && acme -f plain $DEFS -l m3.lbl m3sim.asm 2>&1 | grep -v "oversized\|called from" || true)
# screen banks converted against the test image's labels
python3 "$HERE/tools/ovlbuild.py" "$ROM" "$W" "$W/m3.lbl" $BANKS -- $(cat "$GAMEDIR/options") > /dev/null
python3 "$HERE/tools/native.py" build "$ROM" "$W" "$W/m3.lbl" "$GAMEDIR" "$W/bank0.rom" --resident "$(echo "$BANKS" | sed -n 's/.*--resident \([0-9,]*\).*/\1/p')"
(cd "$W" && acme -f plain $DEFS -l m3.lbl m3sim.asm 2>&1 | grep -v "oversized\|called from" || true)
PY=python3; command -v pypy3 >/dev/null && PY=pypy3
OPTS=$(cat "$GAMEDIR/options")
REGION=ntsc; case "$OPTS" in *"--region pal"*) REGION=pal;; esac
LPF=262; case "$OPTS" in *"--hz 50"*) LPF=312;; esac
TOPLINE=$(echo "$OPTS" | sed -n 's/.*--topline \([0-9]*\).*/\1/p')
COLL=""; [ -f "$GAMEDIR/collisions" ] && COLL=1
export REGION LPF TOPLINE COLL ROM=$(cd "$(dirname "$ROM")" && pwd)/$(basename "$ROM")
(cd "$W" && $PY "$HERE/test/m3test.py" "$FRAMES" "$SEED")
