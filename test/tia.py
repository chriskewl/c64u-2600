"""TIA graphics model: turns logged TIA writes (line, cycle, reg, value)
into frames of 160 color values per line (2600 color byte, or None = black).

Timing: a write that ends at cycle 'pos' takes effect at pixel
x = 3*pos - 68 + DELAY[reg]. Object positions from RESPx/RESMx/RESBL
follow the usual 2600 formulas; HMOVE early in a line moves objects
and blanks the first 8 pixels.
"""

VSYNC, VBLANK, WSYNC, RSYNC, NUSIZ0, NUSIZ1, COLUP0, COLUP1, COLUPF, COLUBK, \
    CTRLPF, REFP0, REFP1, PF0, PF1, PF2, RESP0, RESP1, RESM0, RESM1, RESBL, \
    AUDC0, AUDC1, AUDF0, AUDF1, AUDV0, AUDV1, GRP0, GRP1, ENAM0, ENAM1, ENABL, \
    HMP0, HMP1, HMM0, HMM1, HMBL, VDELP0, VDELP1, VDELBL, RESMP0, RESMP1, \
    HMOVE, HMCLR, CXCLR = range(45)

# GRP0/GRP1: 4 (as Stella: with 1, Strike Zone's missile hit a pin it
# doesn't on a 2600, test/stellacmp.py seed 3)
DELAY = {PF0: 4, PF1: 4, PF2: 4, GRP0: 4, GRP1: 4, ENAM0: 1, ENAM1: 1,
         ENABL: 1}
COPIES = {0: [0], 1: [0, 16], 2: [0, 32], 3: [0, 16, 32], 4: [0, 64],
          5: [0], 6: [0, 32, 64], 7: [0]}
PWIDTH = {5: 2, 7: 4}

# offsets added to 3*pos - 68 for position resets (tunable)
RESP_OFF = 5
RESM_OFF = 4
RESBL_OFF = 4
HBLANK_POS_P = 3
HBLANK_POS_MB = 2
WIDE_LATE = 1           # a double/quad width player starts this much later


class TIA:
    def __init__(self):
        self.r = [0] * 64
        self.posP = [0, 0]
        self.posM = [0, 0]
        self.posB = 0
        self.grp_new = [0, 0]
        self.grp_old = [0, 0]
        self.enabl_new = 0
        self.enabl_old = 0
        self.hmove_blank = False

    def pf_bit(self, x):
        """Playfield on at pixel x?"""
        r = self.r
        half = x >= 80
        i = (x % 80) // 4
        if half and r[CTRLPF] & 1:
            i = 19 - i
        if i < 4:
            return (r[PF0] >> (4 + i)) & 1
        if i < 12:
            return (r[PF1] >> (11 - i)) & 1
        return (r[PF2] >> (i - 12)) & 1

    def player_on(self, n, x):
        r = self.r
        g = self.grp_old[n] if r[VDELP0 + n] & 1 else self.grp_new[n]
        if not g:
            return False
        nus = r[NUSIZ0 + n] & 7
        w = PWIDTH.get(nus, 1)
        late = WIDE_LATE if w > 1 else 0         # double/quad width: a pixel later
        for c in COPIES[nus]:
            d = (x - self.posP[n] - c - late) % 160
            if d < 8 * w:
                bit = d // w
                if r[REFP0 + n] & 8:
                    bit = 7 - bit
                if (g >> (7 - bit)) & 1:
                    return True
        return False

    def missile_on(self, n, x):
        r = self.r
        if not r[ENAM0 + n] & 2 or r[RESMP0 + n] & 2:
            return False
        nus = r[NUSIZ0 + n] & 7
        w = 1 << ((r[NUSIZ0 + n] >> 4) & 3)
        copies = [0] if nus in (5, 7) else COPIES[nus]
        for c in copies:
            if (x - self.posM[n] - c) % 160 < w:
                return True
        return False

    def ball_on(self, x):
        r = self.r
        e = self.enabl_old if r[VDELBL] & 1 else self.enabl_new
        if not e & 2:
            return False
        w = 1 << ((r[CTRLPF] >> 4) & 3)
        return (x - self.posB) % 160 < w

    def pixel(self, x):
        r = self.r
        if r[VBLANK] & 2:
            return None
        if self.hmove_blank and x < 8:
            return None
        pf = self.pf_bit(x)
        bl = self.ball_on(x)
        p0 = self.player_on(0, x)
        m0 = self.missile_on(0, x)
        p1 = self.player_on(1, x)
        m1 = self.missile_on(1, x)
        if r[CTRLPF] & 6 == 2:                  # score mode (not with priority)
            pfcol = r[COLUP0] if x < 80 else r[COLUP1]
        else:
            pfcol = r[COLUPF]
        if r[CTRLPF] & 4:                       # playfield priority
            if pf or bl:
                return pfcol if pf else r[COLUPF]
            if p0 or m0:
                return r[COLUP0]
            if p1 or m1:
                return r[COLUP1]
        else:
            if p0 or m0:
                return r[COLUP0]
            if p1 or m1:
                return r[COLUP1]
            if bl:
                return r[COLUPF]
            if pf:
                return pfcol
        return r[COLUBK]

    def cx(self, x):
        """Collision bits at pixel x, as the C64 renderer keeps them:
        bits 0-3 P0 with playfield, ball, M0, M1; bits 4-7 the same for P1"""
        r = self.r
        if r[VBLANK] & 2:
            return 0
        p0, p1 = self.player_on(0, x), self.player_on(1, x)
        bl, m0, m1 = bool(self.ball_on(x)), self.missile_on(0, x), self.missile_on(1, x)
        if not (p0 or p1 or bl or m0 or m1):
            return 0
        pf = bool(self.pf_bit(x))
        o = pf | bl << 1 | m0 << 2 | m1 << 3
        return ((o if p0 else 0) | ((o << 4) if p1 else 0)
                | (m0 and pf) << 8 | (m0 and bl) << 9 | (m1 and pf) << 10 | (m1 and bl) << 11
                | (bl and pf) << 12 | (p0 and p1) << 13 | (m0 and m1) << 14)

    def write(self, reg, val, pos):
        r = self.r
        x = 3 * pos - 68
        if reg == GRP0:
            self.grp_new[0] = val
            self.grp_old[1] = self.grp_new[1]
        elif reg == GRP1:
            self.grp_new[1] = val
            self.grp_old[0] = self.grp_new[0]
            self.enabl_old = self.enabl_new
        elif reg == ENABL:
            self.enabl_new = val
        elif reg in (RESP0, RESP1):
            self.posP[reg - RESP0] = (x + RESP_OFF) % 160 if x >= 0 else HBLANK_POS_P
        elif reg in (RESM0, RESM1):
            self.posM[reg - RESM0] = (x + RESM_OFF) % 160 if x >= 0 else HBLANK_POS_MB
        elif reg == RESBL:
            self.posB = (x + RESBL_OFF) % 160 if x >= 0 else HBLANK_POS_MB
        elif reg == HMOVE:
            def hm(v):
                v >>= 4
                return v - 16 if v >= 8 else v
            self.posP[0] = (self.posP[0] - hm(r[HMP0])) % 160
            self.posP[1] = (self.posP[1] - hm(r[HMP1])) % 160
            self.posM[0] = (self.posM[0] - hm(r[HMM0])) % 160
            self.posM[1] = (self.posM[1] - hm(r[HMM1])) % 160
            self.posB = (self.posB - hm(r[HMBL])) % 160
            if x < 0:
                self.hmove_blank = True
        elif reg == HMCLR:
            for k in (HMP0, HMP1, HMM0, HMM1, HMBL):
                r[k] = 0
        elif reg in (RESMP0, RESMP1):
            n = reg - RESMP0
            if r[reg] & 2 and not val & 2:
                pass
            if val & 2:
                w = PWIDTH.get(r[NUSIZ0 + n] & 7, 1)
                self.posM[n] = (self.posP[n] + 4 * w) % 160
        r[reg] = val


def render(events, nframes_max=100000):
    """events: list of (line, pos, reg, val). Returns list of frames;
    each frame is a list of lines (list of 160 values) starting at the
    line where VSYNC was switched on."""
    tia = TIA()
    frames = []
    cur = None
    by_line = {}
    for ev in events:
        by_line.setdefault(ev[0], []).append(ev)
    if not events:
        return frames
    first, last = events[0][0], events[-1][0]
    for ln in range(first, last + 1):
        evs = by_line.get(ln, [])
        # vsync on starts a new frame
        sched = []
        for (_, pos, reg, val) in evs:
            if reg == VSYNC and val & 2 and not tia.r[VSYNC] & 2:
                if cur is not None:
                    frames.append(cur)
                    if len(frames) >= nframes_max:
                        return frames
                cur = []
            if reg in (WSYNC, RSYNC):
                continue
            sched.append((3 * pos - 68 + DELAY.get(reg, 0), pos, reg, val))
        line = [None] * 160
        k = 0
        tia.hmove_blank = False
        for x in range(160):
            while k < len(sched) and sched[k][0] <= x:
                _, pos, reg, val = sched[k]
                tia.write(reg, val, pos)
                k += 1
            line[x] = tia.pixel(x)
        while k < len(sched):
            _, pos, reg, val = sched[k]
            tia.write(reg, val, pos)
            k += 1
        if cur is not None:
            cur.append(line)
    if cur:
        frames.append(cur)
    return frames


# collision registers: which latch bit gives bit 7 / bit 6 (as runtime.asm)
CXM7 = (0x40, 0x08, 0x01, 0x10, 0, 0, 0, 0)
CXM6 = (0x04, 0x80, 0x02, 0x20, 0, 0, 0, 0)
# the second latch (all=True: single-bank games): bits 8-14 of cx()
CXM7 = CXM7[:4] + (0x100, 0x400, 0x1000, 0x2000)
CXM6 = CXM6[:4] + (0x200, 0x800, 0, 0x4000)


class Collisions:
    """Collisions for the reference model, worked out line by line as the
    game runs, the way the C64 renderer does: a line's collisions count when
    the line ends, only for the 192 shown lines (from frame line 'top')."""
    def __init__(self, top, all=True):
        self.tia = TIA()
        self.all = all           # (our engine's bank-switched games only have bits 0-7)
        self.top = top
        self.pending = {}
        self.next = None
        self.fl = -10 ** 9
        self.latch = 0

    def add(self, ev):
        if self.next is None:
            self.next = ev[0]
        self.pending.setdefault(ev[0], []).append(ev)

    def catch_up(self, line):
        if self.next is None:
            return
        while self.next < line:
            self._line(self.next)
            self.next += 1

    def read(self, reg, line):
        self.catch_up(line)
        v = 0
        if self.latch & CXM7[reg]:
            v |= 0x80
        if self.latch & CXM6[reg]:
            v |= 0x40
        return v

    def clear(self, line):
        self.catch_up(line)
        self.latch = 0

    def _line(self, ln):
        tia = self.tia
        sched = []
        self.fl += 1
        for (_, pos, reg, val) in self.pending.pop(ln, []):
            if reg == VSYNC and val & 2 and not tia.r[VSYNC] & 2:
                self.fl = 0
            if reg in (WSYNC, RSYNC):
                continue
            sched.append((3 * pos - 68 + DELAY.get(reg, 0), pos, reg, val))
        vis = 0 <= self.fl - self.top < 192
        k = 0
        tia.hmove_blank = False
        bits = 0
        for x in range(160):
            while k < len(sched) and sched[k][0] <= x:
                _, pos, reg, val = sched[k]
                tia.write(reg, val, pos)
                k += 1
            if vis:
                bits |= tia.cx(x)
        while k < len(sched):
            _, pos, reg, val = sched[k]
            tia.write(reg, val, pos)
            k += 1
        self.latch |= bits if self.all else bits & 0xFF
