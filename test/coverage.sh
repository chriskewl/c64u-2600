#!/bin/sh
# Coverage for one game: random-play runs on the 2600 reference model find
# the code and RTS targets reached in play; jump-table expansion then adds
# every entry of each table one of those targets came from. Writes
# GAMEDIR/rts.txt and GAMEDIR/extra.txt for build.sh / check.sh.
# usage: test/coverage.sh ROM GAMEDIR [RUNS] [FRAMES]   (GAMEDIR/options: --hz 50 = PAL timing)
set -e
ROM="$1"; G="$2"; RUNS="${3:-8}"; FRAMES="${4:-8000}"
HERE=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$G"
LPF=262; [ -f "$G/options" ] && grep -q -- "--hz 50" "$G/options" && LPF=312
PY=python3; command -v pypy3 >/dev/null && PY=pypy3
T=$(mktemp -d)
i=1; while [ $i -le $RUNS ]; do
  $PY "$HERE/test/discover.py" "$ROM" $i "$FRAMES" $LPF "$T/d$i.pkl" &
  i=$((i+1)); done
wait
python3 - "$T" "$G" <<'PYEOF'
import pickle, glob, sys
T, G = sys.argv[1], sys.argv[2]
R = set()
for f in glob.glob(T + '/d*.pkl'):
    p, r = pickle.load(open(f, 'rb')); R |= r
open(G + '/rts.txt', 'w').write(' '.join('%04x' % a for a in sorted(R)) + '\n')
print(len(R), 'RTS targets seen in play')
PYEOF
NEW=$(python3 "$HERE/tools/jtexpand.py" "$ROM" "$G/rts.txt")
echo "jump-table expansion adds: $NEW"
printf '%s %s\n' "$(cat "$G/rts.txt")" "$NEW" > "$G/rts.tmp"
mv "$G/rts.tmp" "$G/rts.txt"
cp "$G/rts.txt" "$G/extra.txt"
rm -rf "$T"
