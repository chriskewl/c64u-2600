#!/bin/bash
# C64U 2600 - the checks for a Strike Zone build, in one go (how every
# change since test 33 was checked). by Chris Kewl
#
# usage: test/szcheck.sh ROM NAME GAMEDIR [full]      (run from the repo)
#   e.g. test/szcheck.sh Strike_Zone_Xmas_PAL50.bin sz games/sz full
#
# 1. builds the sim harness (test/check3.sh: 200 frames pixel check)
# 2. C64 cycles per 2600 frame over 1,100 frames of a 2-player bowlbot game
# full: also
# 3. two full bowlbot games (2 players seed 5, 1 player seed 3) against
#    Stella, frame by frame (RAM); the plans and Stella's RAM are made the
#    first time and kept in build/check-NAME/ref
# 4. 1,600 gameplay frames pixel for pixel against the reference model
#
# Frame size and picture top come from GAMEDIR/options (--hz 50: 312 lines).
set -e
ROM=$(readlink -f "$1"); NAME=$2; GDIR=$3; FULL=$4
HERE=$(cd "$(dirname "$0")/.." && pwd)
cd "$HERE"
TOP=$(sed -n 's/.*--topline \([0-9]*\).*/\1/p' "$GDIR/options"); TOP=${TOP:-44}
grep -q -- "--hz 50" "$GDIR/options" && LPF=312 || LPF=262
W=build/check-$NAME
COLL=1 timeout 900 test/check3.sh "$ROM" "$NAME" "$GDIR" 200 7 2>&1 | grep -v Warning | tail -1
R=$HERE/$W/ref; mkdir -p "$R"
for spec in "p2 2 11000 5" "p1 1 6500 3"; do set -- $spec
  [ -f "$R/$1.plan.json" ] || ROM=$ROM LPF=$LPF TOPLINE=$TOP pypy3 test/bowlbot.py $2 $3 $4 "$R/$1" > /dev/null
done
E="REGION=pal LPF=$LPF TOPLINE=$TOP COLL=1 ROM=$ROM VSYNCIN=1000"
(cd $W && env $E NOREF=1 SCRIPTJSON=$R/p2.plan.json timeout 1200 pypy3 ../../test/m3test.py 1100 0 | grep -o "avg [0-9]*" | sed 's/avg/C64 cycles per frame:/')
[ "$FULL" = full ] || exit 0
# a game's end: the frame its frame number (RAM $82) reaches 11, plus 300
len() { python3 -c "
d=open('$1','rb').read(); R=[d[i:i+128] for i in range(0,len(d),128)]
print(next((i for i in range(len(R)) if R[i][2]==11), len(R)-301)+300)"; }
N2=$(len "$R/p2.ram"); N1=$(len "$R/p1.ram")
for spec in "p2 $N2" "p1 $N1"; do set -- $spec
  if [ ! -f "$R/$1.stella" ]; then
    PLAN=$R/$1.plan.json REGION=pal LPF=$LPF TOPLINE=$TOP COLL=1 VSYNCIN=1000 \
      timeout 4000 python3 test/stellacmp.py "$ROM" $W $2 > /dev/null 2>&1 || true
    cp /tmp/stellacmp/stella.bin "$R/$1.stella"
  fi
done
(cd $W; env $E NOREF=1 SCRIPTJSON=$R/p2.plan.json RAMDUMP=$R/p2.ours timeout 3000 pypy3 ../../test/m3test.py $N2 0 > /dev/null 2>&1 &
 env $E NOREF=1 SCRIPTJSON=$R/p1.plan.json RAMDUMP=$R/p1.ours timeout 3000 pypy3 ../../test/m3test.py $N1 0 > /dev/null 2>&1 &
 wait)
python3 - "$R" <<'PY'
import sys
def same(a, b):   # the stack bytes may differ by the ROM mirror ($1xxx / $Fxxx)
    return all(x == y or (x ^ y == 0xE0 and x >> 4 in (1, 15)) for x, y in zip(a, b))
for g in ('p2', 'p1'):
    s = open(f'{sys.argv[1]}/{g}.stella', 'rb').read(); S = [s[i:i + 128] for i in range(0, len(s), 128)]
    d = open(f'{sys.argv[1]}/{g}.ours', 'rb').read(); O = [d[i:i + 128] for i in range(0, len(d), 128)]
    m = min(len(O), len(S)); bad = [i for i in range(m) if not same(O[i], S[i])]
    print(f'{g}: {m} frames against Stella, {len(bad)} differ', bad[:1])
PY
(cd $W && env $E VSYNCIN=0 SCRIPTJSON=$R/p2.plan.json timeout 3000 pypy3 ../../test/m3test.py 1600 0 | tail -n 1)
