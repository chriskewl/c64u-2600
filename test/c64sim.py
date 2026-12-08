"""Minimal C64 memory map for running a .prg in the 6502 simulator:
$01 banking (BASIC/KERNAL ROM vs RAM, I/O), a raster counter driven by
cycles (PAL, 63 cycles/line, 312 lines), CIA ports return 'nothing pressed'."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ref2600
# C64 ROM images (from VICE); override with C64ROMS=/path/to/dir
ROMDIR = os.environ.get('C64ROMS', '/usr/share/vice/C64')

class C64Mem:
    BASE = 63         # cycles per raster line at 1 MHz: 63 PAL, 65 NTSC
    NLINES = 312      # raster lines per frame: 312 PAL, 263 NTSC
    CPL = 63          # turbo cycles per raster line (63 = stock 1 MHz)
    TURBO = False     # $D031 readable (C64U turbo registers)
    def __init__(self):
        self.ram = bytearray(65536)
        self.kernal = open(os.path.join(ROMDIR, 'kernal-901227-03.bin'), 'rb').read()
        self.basic = open(os.path.join(ROMDIR, 'basic-901226-01.bin'), 'rb').read()
        self.chargen = open(os.path.join(ROMDIR, 'chargen-901225-01.bin'), 'rb').read()
        self.cpu = None
        self.io = bytearray(4096)
        self.io_writes = []
        self.ram[1] = 0x37
        # CIA 1 timer A (counts 1 MHz ticks, locked to the raster like the real one)
        self.ta_latch = 0xFFFF
        self.ta_val = 0xFFFF
        self.ta_run = False
        self.ta_t0 = 0
        self.ta_seen = 0
        self.ta_mask = 0
        self.ta_flag = 0
        # REU (512K, 1764-style registers at $DF00)
        self.reu = bytearray(1 << 19)
        self.reg = [0] * 16
    def reu_go(self, cmd):
        r = self.reg
        c = r[2] | r[3] << 8
        e = r[4] | r[5] << 8 | (r[6] & 7) << 16
        n = (r[7] | r[8] << 8) or 0x10000
        for i in range(n):
            if cmd & 3 == 1:
                self[(c + i) & 0xFFFF] = self.reu[(e + i) & 0x7FFFF]
            elif cmd & 3 == 0:
                self.reu[(e + i) & 0x7FFFF] = self[(c + i) & 0xFFFF]
        c, e = (c + n) & 0xFFFF, (e + n) & 0x7FFFF
        r[2], r[3], r[4], r[5], r[6] = c & 255, c >> 8, e & 255, (e >> 8) & 255, e >> 16
        r[7], r[8] = 1, 0
        r[0] |= 0x40                      # end of block
        if self.cpu is not None:          # the CPU waits: 1 byte per 1 MHz cycle
            self.cpu.processorCycles += n * max(1, self.CPL // self.BASE)
    def tick(self):
        return self.cpu.processorCycles // (self.CPL // self.BASE)
    def ta_value(self):
        if not self.ta_run:
            return self.ta_val
        n = self.tick() - self.ta_t0
        return self.ta_latch - (n % (self.ta_latch + 1))
    def ta_update(self):
        if self.ta_run:
            n = self.tick() - self.ta_t0
            u = n // (self.ta_latch + 1)
            if u > self.ta_seen:
                self.ta_flag |= 1
                self.ta_seen = u
    def line(self):
        return (self.cpu.processorCycles // self.CPL) % self.NLINES
    def __getitem__(self, a):
        p = self.ram[1] & 7
        if a >= 0xE000 and p & 2:
            return self.kernal[a - 0xE000]
        if 0xA000 <= a < 0xC000 and (p & 3) == 3:
            return self.basic[a - 0xA000]
        if 0xD000 <= a < 0xE000 and (p & 3) and not (p & 4):
            return self.chargen[a - 0xD000]
        if 0xD000 <= a < 0xE000 and (p & 3) and p & 4:
            r = a & 0xFFF
            if r == 0x012:
                return self.line() & 255
            if r == 0x011:
                return (self.io[0x11] & 0x7F) | (0x80 if self.line() >= 256 else 0)
            if r == 0x031:
                return self.io[0x31] if self.TURBO else 0xFF
            if 0xF00 <= r <= 0xF0A:
                v = self.reg[r - 0xF00]
                if r == 0xF00:
                    self.reg[0] &= 0x1F
                    return v | 0x10
                return v
            if r == 0x019:
                return self.io[0x19] | 0x70
            if r in (0xC00, 0xC01):
                return 0xFF
            if r == 0xC04:
                self.ta_update()
                return self.ta_value() & 255
            if r == 0xC05:
                self.ta_update()
                return self.ta_value() >> 8
            if r == 0xC0D:
                self.ta_update()
                v = self.ta_flag | (0x80 if self.ta_flag & self.ta_mask else 0)
                self.ta_flag = 0
                return v
            return self.io[r]
        return self.ram[a]
    def __setitem__(self, a, v):
        p = self.ram[1] & 7
        if 0xD000 <= a < 0xE000 and (p & 3) and p & 4:
            r = a & 0xFFF
            if r == 0x019:
                self.io[0x19] &= ~v & 0xFF   # write 1 to acknowledge
                return
            if 0xF01 <= r <= 0xF0A:
                self.reg[r - 0xF00] = v
                if r == 0xF01 and v & 0x80:
                    self.reu_go(v)
                return
            if r == 0xC04:
                self.ta_latch = (self.ta_latch & 0xFF00) | v
                return
            if r == 0xC05:
                self.ta_latch = (self.ta_latch & 0xFF) | (v << 8)
                if not self.ta_run:
                    self.ta_val = self.ta_latch
                return
            if r == 0xC0D:
                if v & 0x80:
                    self.ta_mask |= v & 0x1F
                else:
                    self.ta_mask &= ~v & 0x1F
                return
            if r == 0xC0E:
                if self.ta_run and not (v & 1):
                    self.ta_val = self.ta_value()
                    self.ta_run = False
                if v & 0x10:
                    self.ta_val = self.ta_latch
                if (v & 1) and not self.ta_run:
                    self.ta_run = True
                    # count starts on the next tick from ta_val
                    self.ta_t0 = self.tick() + 1 - (self.ta_latch - self.ta_val)
                    self.ta_seen = 0
                self.io[r] = v
                return
            if r == 0x031 and self.TURBO:
                self.io[0x31] = v
                self.CPL = self.BASE * 70 if (v & 15) == 15 else self.BASE
                return
            self.io[r] = v
            return
        self.ram[a] = v

def load(prg):
    mem = C64Mem()
    d = open(prg, 'rb').read()
    la = d[0] | d[1] << 8
    mem.ram[la:la + len(d) - 2] = d[2:]
    cpu = ref2600.CPU(memory=mem)
    mem.cpu = cpu
    cpu.cur_cycles = 0
    return mem, cpu


def step_irq(mem, cpu):
    """Raster interrupt: when the raster reaches $D012's compare line."""
    ln = mem.line()
    cmpl = mem.io[0x12] | ((mem.io[0x11] & 0x80) << 1)
    if ln == cmpl and getattr(mem, '_lastirqline', -1) != ln:
        mem.io[0x19] |= 0x81
    mem._lastirqline = ln
    mem.ta_update()
    vic = (mem.io[0x19] & 1) and (mem.io[0x1a] & 1)
    cia = mem.ta_flag & mem.ta_mask & 1
    if (vic or cia) and not (cpu.p & 0x04):
        pc = cpu.pc
        mem[0x100 + cpu.sp] = pc >> 8; cpu.sp = (cpu.sp - 1) & 255
        mem[0x100 + cpu.sp] = pc & 255; cpu.sp = (cpu.sp - 1) & 255
        mem[0x100 + cpu.sp] = (cpu.p & ~0x10) | 0x20; cpu.sp = (cpu.sp - 1) & 255
        cpu.p |= 0x04
        cpu.pc = mem[0xFFFE] | mem[0xFFFF] << 8
        cpu.processorCycles += 7
        return True
    return False
