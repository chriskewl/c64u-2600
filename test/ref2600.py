"""Reference Atari 2600 model for checking the recompiler.

A 6507 (py65 core plus the LAX opcodes), 2600 memory map, RIOT timer,
WSYNC, and a log of every TIA write: (line, cycle in line, register, value).
Indexed page-crossing extra cycles are left out on purpose, to match the
recompiler's static cycle counting (branch extras are counted).
Collision registers read as 0, joystick idle, console switches at rest.
"""
import sys
from py65.devices.mpu6502 import MPU


class CPU(MPU):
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
            self.extracycles[op] = 0

    def step(self):
        op = self.memory[self.pc]
        self.cur_cycles = self.cycletime[op]
        self.pc = (self.pc + 1) & self.addrMask
        self.excycles = 0
        self.addcycles = 0          # no indexed page-cross extras
        self.instruct[op](self)
        self.pc &= self.addrMask
        self.processorCycles += self.cycletime[op] + self.excycles
        return self


class Mem:
    def __init__(self, rom, swcha=0xFF, swchb=0x0B, inpt4=0x80, script=None):
        self.script = script
        self.rom = rom
        self.ram = bytearray(128)
        self.log = []
        self.cpu = None
        self.wsync = False
        self.t0 = 0
        self.tv = 0
        self.ts = 10
        self.swcha, self.swchb, self.inpt4 = swcha, swchb, inpt4

    def inputs(self):
        if self.script:
            self.swcha, self.swchb, self.inpt4 = self.script(self.now() // (76 * 262))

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
            return self.rom[a & 0xFFF]
        if a & 0x80 == 0:                       # TIA read
            self.inputs()
            r = a & 0x0F
            if r == 0x0C:
                return self.inpt4
            if r == 0x0D:
                return 0x80
            return 0                            # collisions, paddles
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
            return
        if a & 0x80 == 0:
            t = self.now()
            r = a & 0x3F
            self.log.append((t // 76, t % 76, r, v))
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


def run(rom, max_events=20000, max_cycles=5_000_000, pcs=None, want_mem=False, script=None, rts=None):
    mem = Mem(rom, script=script)
    cpu = CPU(memory=mem)
    mem.cpu = cpu
    cpu.cur_cycles = 0
    cpu.reset()
    cpu.pc = rom[0xFFC] | rom[0xFFD] << 8
    cpu.processorCycles = 0
    while len(mem.log) < max_events and cpu.processorCycles < max_cycles:
        if pcs is not None:
            pcs.add(cpu.pc)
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
