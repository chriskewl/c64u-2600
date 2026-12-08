#!/bin/sh
# C64U 2600 Loader - convert one 4K Atari 2600 ROM into a C64U program.
# by Chris Kewl
#
# usage: ./build.sh ROM NAME [GAMEDIR]
#   ROM      the 2600 ROM image (.a26/.bin, 4K)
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
cp "$HERE"/src/*.asm "$B/"
cp "$ROM" "$B/game.rom"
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
python3 "$HERE/tools/recomp.py" "$ROM" "$B/game.asm" $EXTRA $OPTS
(cd "$B" && acme -l game.lbl main.asm)
cp "$B/game.prg" "$HERE/out/$NAME.prg"
cp "$HERE/tools/c64u.cfg" "$HERE/out/$NAME.cfg"
echo "built out/$NAME.prg and out/$NAME.cfg"
