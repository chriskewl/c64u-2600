"""Reference Atari 2600 model for checking the recompiler.

A 6507 (py65 core plus the LAX opcodes), 2600 memory map, RIOT timer,
WSYNC, and a log of every TIA write: (line, cycle in line, register, value).
Indexed page-crossing extra cycles are left out on purpose, to match the
recompiler's static cycle counting (branch extras are counted), but not in
8K and 16K games, whose translation counts them.
Collision registers read as 0, joystick idle, console switches at rest.
"""
import sys
from py65.devices.mpu6502 import MPU


class CPU(MPU):
    op = 0
    cross = False                # count the cycle an indexed read across a page takes (our 8K and 16K games do)

    def __init__(self, *a, **k):
        super().__init__(*a, **k)
        # per-instance tables (py65 shares them between instances)
        self.instruct = list(self.instruct)
        self.cycletime = list(self.cycletime)
        self.extracycles = list(self.extracycles)
        lax = {0xA7: 'ZeroPageAddr', 0xB7: 'ZeroPageYAddr',
               0xAF: 'AbsoluteAddr', 0xBF: 'AbsoluteYAddr',
               0xA3: 'IndirectXAddr', 0xB3: 'IndirectYAddr'}
        cyc = {0xA7: 3, 0xB7: 4, 0xAF: 4, 0xBF: 4, 0xA3: 6, 0xB3: 5}
        for op, mode in lax.items():
            two = op in (0xA7, 0xB7, 0xA3, 0xB3)
            def f(cpu, mode=mode, two=two):
                v = cpu.ByteAt(getattr(cpu, mode)())
                cpu.a = cpu.x = v
                cpu.FlagsNZ(v)
                cpu.pc += 1 if two else 2
            self.instruct[op] = f
            self.cycletime[op] = cyc[op]
            self.extracycles[op] = mode in ('AbsoluteYAddr', 'IndirectYAddr')
        self.cycletime[0xCE] = 6         # DEC absolute (py65 says 3)
        for op, mode, c in ((0x87, 'ZeroPageAddr', 3), (0x97, 'ZeroPageYAddr', 4), (0x8F, 'AbsoluteAddr', 4), (0x83, 'IndirectXAddr', 6)):
            def h(cpu, mode=mode):               # SAX
                cpu.memory[getattr(cpu, mode)()] = cpu.a & cpu.x
                cpu.pc += 2 if mode == 'AbsoluteAddr' else 1
            self.instruct[op], self.cycletime[op], self.extracycles[op] = h, c, 0
        for op, n, c in [(o, 2, 3) for o in (0x04, 0x44, 0x64)] + [(o, 2, 4) for o in (0x14, 0x34, 0x54, 0x74, 0xD4, 0xF4)] + \
                [(o, 2, 2) for o in (0x80, 0x82, 0x89, 0xC2, 0xE2)] + [(0x0C, 3, 4)] + \
                [(o, 3, 4) for o in (0x1C, 0x3C, 0x5C, 0x7C, 0xDC, 0xFC)] + [(o, 1, 2) for o in (0x1A, 0x3A, 0x5A, 0x7A, 0xDA, 0xFA)]:
            def g(cpu, n=n):                     # undocumented NOPs
                cpu.pc += n - 1
            self.instruct[op], self.cycletime[op], self.extracycles[op] = g, c, 0

    def step(self):
        op = self.op = self.memory[self.pc]
        self.cur_cycles = self.cycletime[op]
        self.pc = (self.pc + 1) & self.addrMask
        self.excycles = 0
        self.addcycles = self.extracycles[op] if self.cross else 0   # (indexed reads across a page)
        self.instruct[op](self)
        self.pc &= self.addrMask
        self.processorCycles += self.cycletime[op] + self.excycles
        return self


def superchip(rom):
    """a bank-switched game with the Superchip's RAM: as Stella, the first 256 bytes of every
    bank (where the RAM is) are the same 128 twice"""
    n = len(rom) // 4096
    return n in (2, 4, 8) and all(rom[b * 4096:b * 4096 + 128] == rom[b * 4096 + 128:b * 4096 + 256] and
                                  len(set(rom[b * 4096:b * 4096 + 256])) == 1 for b in range(n))


class Mem:
    def __init__(self, rom, swcha=0xFF, swchb=0x0B, inpt4=0x80, script=None):
        self.script = script
        self.lpf = 262           # lines per frame, for the input script's frame count
        self.rom = rom
        # bank switching: F8 (8K, hotspots $1FF8-$1FF9), F6 (16K, $1FF6-$1FF9),
        # F4 (32K, $1FF4-$1FFB). F8 and F6 games start in the last bank here.
        self.nbanks = len(rom) // 4096
        self.hot = {2: 0x1FF8, 4: 0x1FF6, 8: 0x1FF4}.get(self.nbanks, 0x2000)
        self.bank = self.nbanks - 1 if self.nbanks in (2, 4) else 0
        self.sc = bytearray(128) if superchip(rom) else None     # 128 bytes more RAM: $1000 write, $1080 read
        self.switches = 0
        self.ram = bytearray(128)
        self.log = []
        self.coll = None         # tia.Collisions, when the game needs them
        self.cpu = None
        self.wsync = False
        self.t0 = 0
        self.tv = 0x83           # (as rt_init)
        self.ts = 10
        self.swcha, self.swchb, self.inpt4 = swcha, swchb, inpt4
        self.inpt5 = 0x80

    def switch(self, b):
        if b != self.bank:
            self.switches += 1
        self.bank = b

    def inputs(self):
        if self.script:
            v = self.script(self.now() // (76 * self.lpf))
            self.swcha, self.swchb, self.inpt4 = v[:3]
            if len(v) > 3:
                self.inpt5 = v[3]                # right controller's fire

    def now(self):
        c = self.cpu
        return c.processorCycles + c.cur_cycles + c.excycles

    def timer(self, t):
        # first decrement 1 cycle after the write, then one per interval;
        # after passing 0 it counts down once per cycle
        d = t - self.t0
        k = 0 if d < 1 else 1 + ((d - 1) >> self.ts)
        if k <= self.tv:
            return self.tv - k, 0
        past = d - (1 + (self.tv << self.ts))
        return (0xFF - past) & 0xFF, 0x80

    def __getitem__(self, a):
        a &= 0x1FFF
        if a & 0x1000:
            if self.sc is not None and a < 0x1100:
                return self.sc[a & 127] if a & 128 else 0xFF
            v = self.rom[(self.bank << 12) | (a & 0xFFF)]
            if self.hot <= a < self.hot + self.nbanks:
                self.switch(a - self.hot)
            return v
        if a & 0x80 == 0:                       # TIA read
            self.inputs()
            r = a & 0x0F
            # bits 0-5: what was last on the bus, for a zero page read the address byte (the 32K engine has 0)
            bus = a & 0x3F if self.nbanks != 8 and self.cpu.op & 0x1C == 4 else 0
            if r == 0x0C:
                return self.inpt4 | bus
            if r == 0x0D:
                return self.inpt5 | bus
            if r < 8 and self.coll is not None:  # collisions
                return self.coll.read(r, self.now() // 76) | bus
            return bus                          # collisions, paddles
        if a & 0x200 == 0:
            return self.ram[a & 0x7F]
        if a & 0x04:                            # timer
            v, f = self.timer(self.now())
            return f if a & 1 else v
        r = a & 3
        self.inputs()
        return (self.swcha, 0, self.swchb, 0)[r]

    def __setitem__(self, a, v):
        a &= 0x1FFF
        if a & 0x1000:
            if self.sc is not None and a < 0x1080:
                self.sc[a & 127] = v
            if self.hot <= a < self.hot + self.nbanks:
                self.switch(a - self.hot)
            return
        if a & 0x80 == 0:
            t = self.now()
            r = a & 0x3F
            self.log.append((t // 76, t % 76, r, v))
            if self.coll is not None:
                self.coll.add(self.log[-1])
                if r == 0x2C:                   # CXCLR
                    self.coll.clear(t // 76)
            if r == 0x02:
                self.wsync = True
            return
        if a & 0x200 == 0:
            self.ram[a & 0x7F] = v
            return
        if a & 0x14 == 0x14:                    # TIM1T..T1024T
            self.t0 = self.now()
            self.tv = v
            self.ts = (0, 3, 6, 10)[a & 3]


def run(rom, max_events=20000, max_cycles=5_000_000, pcs=None, want_mem=False, script=None, rts=None, lpf=262,
        coll_top=None, prof=None):
    mem = Mem(rom, script=script)
    mem.lpf = lpf
    if coll_top is not None:
        import tia
        mem.coll = tia.Collisions(coll_top, all=mem.nbanks != 8)
    cpu = CPU(memory=mem)
    mem.cpu = cpu
    cpu.cross = mem.nbanks != 8  # (the 32K engine doesn't count them)
    cpu.cur_cycles = 0
    cpu.reset()
    v = mem.bank << 12 | 0xFFC
    cpu.pc = rom[v] | rom[v + 1] << 8
    cpu.processorCycles = 0
    while len(mem.log) < max_events and cpu.processorCycles < max_cycles:
        if pcs is not None:
            pcs.add(cpu.pc if mem.nbanks == 1 else (mem.bank << 16) | (cpu.pc & 0x1FFF))
        if prof is not None:
            prof.step(cpu, mem)
        was_rts = rts is not None and mem[cpu.pc] == 0x60
        cpu.step()
        if was_rts:
            rts.add(0xF000 | (cpu.pc & 0xFFF))
        if mem.wsync:
            mem.wsync = False
            # the write happened on the cycle before; resume at the next line start
            cpu.processorCycles = ((cpu.processorCycles - 1) // 76 + 1) * 76
    if want_mem:
        return mem.log, mem, cpu
    return mem.log


if __name__ == "__main__":
    rom = open(sys.argv[1], 'rb').read()
    log = run(rom, 4000)
    vs = [i for i, e in enumerate(log) if e[2] == 0 and e[3] & 2]
    print("events", len(log), "vsync-on at events", vs[:6])
    for e in log[:12]:
        print(e)
