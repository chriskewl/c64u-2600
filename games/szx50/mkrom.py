"""Strike Zone Xmas PAL50, made from two ROMs (with the authors' permission):
the Xmas PAL60 ROM with the regular PAL50 ROM's timing (the frame timers and
frame counts); colors, graphics, music and sound stay Xmas.
by Chris Kewl

usage: mkrom.py XMAS_PAL60.bin STRIKEZONE_PAL50.bin OUT.bin

Checked: 312 lines every frame; full 1- and 2-player bowlbot games run to
the end, and our engine matches Stella on them frame by frame."""
import os
import sys
X = bytearray(open(sys.argv[1], 'rb').read())
P = open(sys.argv[2], 'rb').read()
# (bank, 2600 address of the operand byte): take the PAL50 value
TAKE = [
    (0, 0xf4c3),   # LDX #   -> TIM64T (vertical blank)
    (0, 0xfe7b),   # LDA #   -> TIM64T (overscan)
    (0, 0xf4ec),   # CMP #120 -> 100 frames
    (0, 0xf6f4),   # CMP #150 -> 125 frames
    (0, 0xfe90),   # CMP #60 -> 50 frames
    (0, 0xf95c), (0, 0xf95e),   # AND/CMP: blink cadence
    (2, 0xf49e),   # CMP #80 -> 67
    (2, 0xf54b),   # CMP #120 -> 100
    (2, 0xf579),   # CMP #7 -> 6
    (2, 0xf5ba),   # CMP #150 -> 125
]
for b, a in TAKE:
    o = b * 4096 + (a & 0xfff)
    X[o] = P[o]
open(sys.argv[3], 'wb').write(X)

# The screens and sounds count time in frames with $95 (a 2-second timer:
# 120 frames at 60 Hz, 100 at 50) and $ce (the sound effects): their
# thresholds scaled by 5/6, as the regular PAL50 ROM does.
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'tools'))
import recomp, native  # noqa: E402
for b, a in ((4, 0xfaea), (4, 0xfaf1), (4, 0xfc0b)):   # as the regular PAL50 bank 4
    o = b * 4096 + (a & 0xfff)
    X[o] = round(X[o] * 5 / 6)
changed = []
for b in (6, 7):
    img = bytes(X[b * 4096:(b + 1) * 4096])
    ent = native.bank_entries(bytes(X), b) | {0xF000 | ((img[0xffc] | img[0xffd] << 8) & 0xfff)}
    t = recomp.trace(img, list(ent))
    s = sorted(t)
    for i, ad in enumerate(s):
        op, m, md, cy, opd = t[ad]
        if not (m == 'LDA' and md == 'zp' and opd[0] in (0x95, 0xce)):
            continue
        j = i + 1
        while j < len(s):
            op2, m2, md2, _, o2 = t[s[j]]
            if m2 == 'CMP' and md2 == 'imm':
                o = b * 4096 + ((s[j] + 1) & 0xfff)
                if o not in changed:
                    X[o] = round(X[o] * 5 / 6)
                    changed.append(o)
            elif not (md2 == 'rel' or m2 == 'JMP'):
                break
            j += 1
# bank 6: the branch targets in the $95 chains (A still holds the timer)
for a in (0xf10d, 0xf120, 0xf172, 0xf185, 0xf1c0, 0xf1d3):
    o = 6 * 4096 + (a & 0xfff)
    assert X[o - 1] == 0xC9
    X[o] = round(X[o] * 5 / 6)
    changed.append(o)
print('scaled', len(changed) + 3, 'time thresholds')
open(sys.argv[3], 'wb').write(X)
