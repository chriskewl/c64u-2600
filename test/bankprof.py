"""C64U 2600 - what a bank-switched game does, on the reference 2600: how often each
instruction runs, in which bank, where jumps the translator can't see land, and the
instructions that must stay in the interpreter. For tools/multi.py. by Chris Kewl

usage: bankprof.py ROM OUT.json SEEDS FRAMES LINES-A-FRAME
Runs in pypy3. OUT.json: count {bank: {address: times}}, enter {bank: {address: times}}
(reached by RTS, JMP (), a bank switch or from RAM), slow {bank: [address]} (reads or writes through
a pointer that hit the RIOT or a bank switch, or wrote the TIA; an index that left the RAM), hi {bank: high 3 bits of its addresses},
ram (instructions run from RAM), cross {bank: [address]} (indexed reads that
went across a page, a cycle more), vec and reads {bank: times it read its last 6 bytes, or any, as data}"""
import json
import os
import sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'tools')]
import ref2600  # noqa: E402
import recomp  # noqa: E402
import scripts  # noqa: E402

OPS = [recomp.OPS.get(i) for i in range(256)]


class NoLog(list):
    def append(self, x):
        pass


class Prof:
    def __init__(self, n):
        self.count = [{} for _ in range(n)]
        self.enter = [{} for _ in range(n)]
        self.slow = [set() for _ in range(n)]
        self.hi = [{} for _ in range(n)]
        self.vec = [0] * n
        self.reads = [0] * n        # its bytes read as data
        self.ram = 0
        self.cross = [set() for _ in range(n)]      # instructions whose indexed read went across a page
        self.odd = {}
        self.tia = {}               # TIA registers read through a pointer
        self.next = None            # (bank, address) a plain jump, branch or the next instruction leads to

    def step(self, cpu, mem):
        pc, b = cpu.pc, mem.bank
        a = pc & 0x1FFF
        if not a & 0x1000:
            self.ram += 1
            self.next = None
            op = mem.ram[a & 127] if a & 0x80 else 0
            o = OPS[op]
            return
        a &= 0xFFF
        rom, base = mem.rom, b << 12
        c = self.count[b]
        c[a] = c.get(a, 0) + 1
        if c[a] == 1:
            h = self.hi[b]
            h[pc >> 13] = h.get(pc >> 13, 0) + 1
        if self.next != (b, a):
            e = self.enter[b]
            e[a] = e.get(a, 0) + 1
        o = OPS[rom[base + a]]
        if o is None:
            k = '%02x' % rom[base + a]
            self.odd[k] = self.odd.get(k, 0) + 1
            self.next = None
            return
        m, md, cyc = o
        L = recomp.MODES[md]
        nx = (b, (a + L) & 0xFFF)
        lo = rom[base + ((a + 1) & 0xFFF)]
        w = lo | rom[base + ((a + 2) & 0xFFF)] << 8
        ea = None
        if md == 'rel':
            z = cpu.p
            t = {'BPL': not z & 128, 'BMI': z & 128, 'BVC': not z & 64, 'BVS': z & 64, 'BCC': not z & 1,
                 'BCS': z & 1, 'BNE': not z & 2, 'BEQ': z & 2}[m]
            if t:
                nx = (b, (a + 2 + (lo - 256 if lo > 127 else lo)) & 0xFFF)
        elif m in ('JMP', 'JSR') and md == 'abs':
            nx = (b, w & 0xFFF) if w & 0x1000 else None
        elif m in ('JMP', 'RTS', 'RTI', 'BRK'):
            nx = None
        elif md == 'abs':
            ea = w
        elif md in ('abx', 'aby'):
            x = cpu.x if md == 'abx' else cpu.y
            ea = w + x & 0xFFFF
            if (w ^ ea) & 0xFF00 and m not in recomp.STORES and m not in recomp.RMW and m != 'NOP':
                self.cross[b].add(a)
        elif md in ('izx', 'izy'):
            z = (lo + cpu.x) & 255 if md == 'izx' else lo
            p = mem.ram[z & 127] | mem.ram[(z + 1) & 127] << 8 if z & 128 else 0
            ea = p if md == 'izx' else p + cpu.y & 0xFFFF
            if md == 'izy' and (p ^ ea) & 0xFF00 and m not in recomp.STORES:
                self.cross[b].add(a)
        elif md in ('zpx', 'zpy') and lo & 128 and lo + (cpu.x if md == 'zpx' else cpu.y) & 128 == 0:
            self.slow[b].add(a)     # from the RAM round to the TIA
        if md in ('abx', 'aby') and w & 0x1280 == 0x80 and ea & 0x1280 != 0x80:
            self.slow[b].add(a)
        if ea is not None:
            e = ea & 0x1FFF
            hot = mem.hot <= e < mem.hot + mem.nbanks
            if hot:
                nx = (e - mem.hot, nx[1]) if md == 'abs' else None
            elif e & 0x1000:
                self.reads[b] += 1
                if e >= 0x1FFA:
                    self.vec[b] += 1
            if md != 'abs' and hot:
                self.slow[b].add(a)
            elif md in ('izx', 'izy'):
                if md == 'izx' and not (lo + cpu.x) & 128:
                    self.slow[b].add(a)
                elif not e & 0x1000 and e & 0x80 and e & 0x200:
                    self.slow[b].add(a)
                elif not e & 0x1080:
                    if m in recomp.STORES:
                        self.slow[b].add(a)
                    else:
                        self.tia[e & 15] = self.tia.get(e & 15, 0) + 1
        self.next = nx


def main():
    rom = open(sys.argv[1], 'rb').read()
    seeds, frames, lpf = (int(x) for x in sys.argv[3:6])
    init = ref2600.Mem.__init__

    def i(self, *a, **k):
        init(self, *a, **k)
        self.log = NoLog()
    ref2600.Mem.__init__ = i
    P = Prof(len(rom) // 4096)
    for sd in range(1, seeds + 1):
        ref2600.run(rom, 10**12, 76 * lpf * frames, script=scripts.make(sd, frames + 100), lpf=lpf, prof=P)
    json.dump(dict(count=P.count, enter=P.enter, slow=[sorted(x) for x in P.slow], ram=P.ram, cross=[sorted(x) for x in P.cross],
                   hi=[max(h, key=h.get) if h else 7 for h in P.hi], vec=P.vec, reads=P.reads, odd=P.odd, tia=P.tia), open(sys.argv[2], 'w'))


if __name__ == '__main__':
    main()
