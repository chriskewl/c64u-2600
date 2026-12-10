# C64U 2600 Loader - writes title.asm (loading screen text) for build.sh
# by Chris Kewl
# usage: titleasm.py TITLE REGION   ->  t_game !scr "TITLE [REGION]", 0
import sys
title, region = sys.argv[1], sys.argv[2].upper()
text = f"{title} [{region}]"[:40]
# C64 screen codes (uppercase set): A-Z 1-26, @ 0, [ 27, ] 29, space-? as is
out = []
for ch in text.upper():
    o = ord(ch)
    if ch == '@': out.append(0)
    elif 'A' <= ch <= 'Z': out.append(o - 64)
    elif ch == '[': out.append(27)
    elif ch == ']': out.append(29)
    elif 32 <= o <= 63: out.append(o)
    else: out.append(32)
print("; written by build.sh: the game name and region for the loading screen")
out += [0] * (41 - len(out))   # fixed size, so the code after it never moves (one engine for all games)
print("t_game  !byte " + ", ".join(str(b) for b in out))
