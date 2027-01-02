#!/bin/sh
# C64U 2600 Loader - convert an Atari 2600 ROM into a C64U program.
# by Chris Kewl
#
# usage: ./build.sh ROM NAME [GAMEDIR]
#   ROM      the 2600 ROM image (.a26/.bin: 2K, 4K, 8K F8, 16K F6, 32K F4)
#   NAME     output name: writes out/NAME.prg and out/NAME.cfg
#   GAMEDIR  optional folder with extra.txt (extra code entry points) and
#            rts.txt (extra return/jump-table targets), e.g. games/qb
# needs: python3, acme
set -e
ROM="$1"; NAME="$2"; GAMEDIR="$3"
[ -n "$ROM" ] && [ -n "$NAME" ] || { echo "usage: $0 ROM NAME [GAMEDIR]"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
B="$HERE/build/$NAME"
mkdir -p "$B" "$HERE/out"
rm -f "$B/x_extra.txt" "$B/x_rts.txt"
cp "$HERE"/src/*.asm "$B/"
cp "$ROM" "$B/game.rom"
# a 2K game is there twice in the 2600's 4K
[ "$(wc -c < "$ROM")" -eq 2048 ] && { cat "$ROM" "$ROM" > "$B/game.rom"; ROM="$B/game.rom"; }
EXTRA=""
[ -n "$GAMEDIR" ] && [ -f "$GAMEDIR/extra.txt" ] && EXTRA="$EXTRA --extra $GAMEDIR/extra.txt"
[ -n "$GAMEDIR" ] && [ -f "$GAMEDIR/rts.txt" ] && EXTRA="$EXTRA --rts $GAMEDIR/rts.txt"
OPTS="--topline 32"
[ -n "$GAMEDIR" ] && [ -f "$GAMEDIR/options" ] && OPTS=$(cat "$GAMEDIR/options")
# loading screen text: GAMEDIR/title (else NAME), plus the region
TITLE="$NAME"
[ -n "$GAMEDIR" ] && [ -f "$GAMEDIR/title" ] && TITLE=$(head -n 1 "$GAMEDIR/title")
REGION=ntsc
case " $OPTS " in *" --region pal "*) REGION=pal ;; esac
python3 "$HERE/tools/titleasm.py" "$TITLE" "$REGION" > "$B/title.asm"
# collision detection costs time: only for games that need it
DEFS=""
[ -n "$GAMEDIR" ] && [ -f "$GAMEDIR/collisions" ] && DEFS="-DCOLL=1"
SIZE=$(wc -c < "$ROM")
if [ "$SIZE" -eq 32768 ]; then
  # F4 (32K): bank 0 translated, the other banks interpreted (REU needed)
  BANKS="--resident 1,2,6 --window 3,4,5,7"
  [ -n "$GAMEDIR" ] && [ -f "$GAMEDIR/banks" ] && BANKS=$(cat "$GAMEDIR/banks")
  python3 "$HERE/tools/banks.py" "$ROM" "$B" $BANKS
  cp "$B/bank0.rom" "$B/game.rom"
  cat "$B/exits.txt" >> "$B/x_extra.txt"
  [ -n "$GAMEDIR" ] && [ -f "$GAMEDIR/extra.txt" ] && cat "$GAMEDIR/extra.txt" >> "$B/x_extra.txt"
  cp "$B/exits.txt" "$B/x_rts.txt"
  [ -n "$GAMEDIR" ] && [ -f "$GAMEDIR/rts.txt" ] && cat "$GAMEDIR/rts.txt" >> "$B/x_rts.txt"
  python3 "$HERE/tools/recomp.py" "$B/bank0.rom" "$B/game.asm" --extra "$B/x_extra.txt" \
    --rts "$B/x_rts.txt" --banked --rombase 1000 --hashsize 64 --compact $OPTS
  python3 "$HERE/tools/native.py" prep "$B" "${GAMEDIR:-/nonexistent}"
  (cd "$B" && acme -DBANKED=1 $DEFS -l game.lbl main.asm)
  # screen banks: converted against these labels, then the program again
  # with their sizes in its tables (nothing moves: same labels)
  python3 "$HERE/tools/ovlbuild.py" "$ROM" "$B" "$B/game.lbl" $BANKS -- $OPTS
  cp "$B/syms.asm" "$B/syms1.asm"
  # the busiest code of the interpreted banks, native, in bank 0's code bytes
  RES=$(echo "$BANKS" | sed -n 's/.*--resident \([0-9,]*\).*/\1/p')
  python3 "$HERE/tools/native.py" build "$ROM" "$B" "$B/game.lbl" "${GAMEDIR:-/nonexistent}" "$B/game.rom" --resident "$RES"
  (cd "$B" && acme -DBANKED=1 $DEFS -l game.lbl main.asm)
  python3 - "$B" <<'PYEOF'
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(sys.argv[0] if sys.argv[0] != '-' else '.')), 'tools'))
B = sys.argv[1]
import re
def lab(p):
    L = {}
    for line in open(p):
        m = re.match(r'\s*([A-Za-z_]\w*)\s*=\s*\$([0-9a-fA-F]+)', line)
        if m: L[m.group(1)] = m.group(2)
    return L
a = lab(os.path.join(B, 'syms1.asm')); b = lab(os.path.join(B, 'game.lbl'))
moved = [k for k in a if k in b and int(a[k], 16) != int(b[k], 16) and k not in ('REULEN', 'REUZLEN', 'tmpend')]
if moved:
    raise SystemExit("build: labels moved between passes: " + " ".join(moved[:8]))
PYEOF
  cp "$HERE/tools/c64u_reu.cfg" "$HERE/out/$NAME.cfg"
elif [ "$SIZE" -eq 8192 ] || [ "$SIZE" -eq 16384 ]; then
  # F8 (8K) and F6 (16K): all banks alike, the busiest code native (tools/multi.py)
  DEFS="$DEFS -DBANKED=1 -DMULTI=1"
  P="$B/profile.json"
  if [ -n "$GAMEDIR" ] && [ -f "$GAMEDIR/profile.json" ]; then cp "$GAMEDIR/profile.json" "$P"
  else
    LPF=262; case " $OPTS " in *" --hz 50 "*) LPF=312 ;; esac
    pypy3 "$HERE/test/bankprof.py" "$ROM" "$P" 4 3000 $LPF
  fi
  python3 "$HERE/tools/multi.py" prep "$ROM" "$B" "$P" -- $OPTS
  (cd "$B" && acme $DEFS -l game.lbl main.asm)
  python3 "$HERE/tools/multi.py" build "$ROM" "$B" "$P" "$B/game.lbl" -- $OPTS
  (cd "$B" && acme $DEFS -l game.lbl main.asm)
  cp "$HERE/tools/c64u_reu.cfg" "$HERE/out/$NAME.cfg"
else
  python3 "$HERE/tools/recomp.py" "$ROM" "$B/game.asm" $EXTRA $OPTS
  (cd "$B" && acme $DEFS -l game.lbl main.asm)
  cp "$HERE/tools/c64u_reu.cfg" "$HERE/out/$NAME.cfg"   # F7 keeps the screen area in the REU
fi
python3 "$HERE/tools/timingcheck.py" "$B"     # no page-crossing branch in the line timing
cp "$B/game.prg" "$HERE/out/$NAME.prg"
echo "built out/$NAME.prg and out/$NAME.cfg"
# the game file for the loader (docs/c26.md), named after the game's title
if [ -n "$GAMEDIR" ] && [ -f "$GAMEDIR/game.txt" ]; then
  mkdir -p "$HERE/out/games"
  python3 "$HERE/tools/c26.py" pack "$ROM" "$B" "$GAMEDIR" "$HERE/out/games" || echo "(no .c26: $?)"
fi
