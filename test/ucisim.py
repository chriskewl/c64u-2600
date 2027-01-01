"""C64 memory with a 16 MB REU and the Ultimate command interface's DOS
target, over a folder on this machine, for testing the loader.

Tests of the setup check: MISSING=turbo,reu,uci (any of them) in the environment
leaves that out; REUMB=2 makes the REU smaller (it wraps around).
UCIWAIT=n: every command takes n cycles (a slow card).

Follows 1541u-documentation (Core UCI Architecture, Ultimate DOS target):
$DF1C status/control, $DF1D command data (reads $C9), $DF1E response data,
$DF1F status text. Answers come as packets; the state is Data More while
more packets follow, Data Last on the final one; DATA_ACC moves on.
The DOS root holds the volumes (here "SD" = the folder given); it starts in
/SD, as the docs say the DOS starts at the SD card root."""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import c64sim  # noqa: E402

IDLE, BUSY, LAST, MORE = 0x00, 0x10, 0x20, 0x30


class UCIMem(c64sim.C64Mem):
    def __init__(self, sdroot):
        super().__init__()
        self.reu = bytearray(1 << 24)
        # a folder holding SD/, Flash/, Temp/, Usb1/ ... is a whole set of
        # drives; any other folder is the SD card alone
        names = [n for n in sorted(os.listdir(sdroot)) if n in ('SD', 'Flash', 'Temp', 'Usb0', 'Usb1', 'ftp')]
        self.vols = {n: os.path.join(sdroot, n) for n in names} if 'SD' in names else {'SD': sdroot}
        self.cwd = ['SD']
        self.cmd = []
        self.packets = []           # answer packets still to come (the first is current)
        self.pos = 0                # read position in the current packet
        self.status = b''
        self.spos = 0
        self.state = IDLE
        self.file = None
        self.dirents = None
        self.log = []
        self.keys = set()           # (row, bit) held down
        self.joy2 = self.joy1 = 0xFF
        self.pots = [0xFF, 0xFF, 0xFF, 0xFF]        # X, Y in port 1, X, Y in port 2 (a button down: low)
        self.missing = os.environ.get('MISSING', '').split(',')
        self.uciwait, self.ready = int(os.environ.get('UCIWAIT', '0')), 0
        self.reumask = (int(os.environ.get('REUMB', '16')) << 20) - 1

    # ---- REU: 16 MB, all 8 bits of the bank register
    def reu_go(self, cmd):
        if 'reu' in self.missing:
            return
        r = self.reg
        # REUDROP=n: the nth transfer is lost, like the Ultimate 64's REU dropping out at the start (1541ultimate #1329)
        self.reuno = getattr(self, 'reuno', 0) + 1
        drop = self.reuno == int(os.environ.get('REUDROP', '0'))
        c = r[2] | r[3] << 8
        e = r[4] | r[5] << 8 | r[6] << 16
        n = (r[7] | r[8] << 8) or 0x10000
        fixc = r[10] & 0x80
        for i in range(n):
            ca = c if fixc else (c + i) & 0xFFFF
            if drop:
                break
            if cmd & 3 == 1:
                self[ca] = self.reu[(e + i) & self.reumask]
            elif cmd & 3 == 3:                           # compare
                if self.reu[(e + i) & self.reumask] != self[ca]:
                    r[0] |= 0x20
            elif cmd & 3 == 0:
                self.reu[(e + i) & self.reumask] = self[ca]
        if not fixc:
            c = (c + n) & 0xFFFF
        e = (e + n) & 0xFFFFFF
        r[2], r[3], r[4], r[5], r[6] = c & 255, c >> 8, e & 255, (e >> 8) & 255, e >> 16
        r[7], r[8] = 1, 0
        r[0] |= 0x40
        if self.cpu is not None:
            self.cpu.processorCycles += n

    # ---- files
    def host(self, parts):
        if not parts:
            return None
        base = self.vols.get(parts[0])
        if base is None:
            return None
        p = base
        for name in parts[1:]:
            hit = [e for e in os.listdir(p) if e.lower() == name.lower()]
            if not hit:
                return None
            p = os.path.join(p, hit[0])
        return p

    def resolve(self, path):
        parts = [] if path.startswith('/') else list(self.cwd)
        for name in path.split('/'):
            if name in ('', '.'):
                continue
            if name == '..':
                parts = parts[:-1]
                continue
            if not parts:
                hit = [v for v in self.vols if v.lower() == name.lower()]
                if not hit:
                    return None
                parts.append(hit[0])
                continue
            parts.append(name)
        return parts

    def answer(self, packets, status):
        self.packets = [bytes(p) for p in packets] or [b'']
        self.pos = 0
        self.status = status.encode()
        self.spos = 0
        self.state = MORE if len(self.packets) > 1 else LAST

    def run_cmd(self):
        c = bytes(self.cmd)
        self.cmd = []
        self.log.append(c)
        self.stuck = len(self.log) == int(os.environ.get('UCISTUCK', '0'))
        if c[:2] == b'\x04\x28':                          # control target: the Ultimate's name
            return self.answer([os.environ.get('UNAME', 'C64 Ultimate').encode()], '00,OK')
        if len(c) < 2 or c[0] not in (1, 2):
            return self.answer([], '99,FUNCTION NOT IMPLEMENTED')
        op, arg = c[1], c[2:]
        if op == 0x11:                                   # CHANGE_DIR
            parts = self.resolve(arg.decode('latin-1'))
            if parts is not None and (not parts or os.path.isdir(self.host(parts) or '')):
                self.cwd = parts
                return self.answer([], '00,OK')
            return self.answer([], '83,NO SUCH DIRECTORY')
        if op == 0x12:                                   # GET_PATH
            return self.answer([('/' + '/'.join(self.cwd) + '/').encode()], '00,OK')
        if op == 0x13:                                   # OPEN_DIR
            if not self.cwd:
                self.dirents = [(0x10, v) for v in self.vols]
            else:
                p = self.host(self.cwd)
                self.dirents = [(0x10 if os.path.isdir(os.path.join(p, e)) else 0x20, e)
                                for e in sorted(os.listdir(p))]
            return self.answer([], '00,OK' if self.dirents else '01,DIRECTORY EMPTY')
        if op == 0x14:                                   # READ_DIR: a packet per entry
            ents = self.dirents or []
            return self.answer([bytes([a]) + n.encode('latin-1') for a, n in ents], '00,OK')
        if op == 0x02:                                   # OPEN_FILE
            p = self.host(self.cwd + [arg[1:].decode('latin-1')])
            if arg[0] & 0x02:                            # for writing ($04/$08: create, overwrite)
                if p is None and self.host(self.cwd):
                    p0 = os.path.join(self.host(self.cwd), arg[1:].decode('latin-1'))
                    if not arg[0] & 0x0c:
                        return self.answer([], '62,FILE NOT FOUND')
                    p = p0
                # (as FatFs on the Ultimate: $04 create-new fails on a file that's
                # there, even with $08 create-always)
                if p is None or (os.path.exists(p) and (arg[0] & 0x04 or not arg[0] & 0x08)) or \
                        (not os.path.exists(p) and not arg[0] & 0x0c):
                    return self.answer([], '63,FILE EXISTS' if p and os.path.exists(p) else '62,FILE NOT FOUND')
                self.wfile = open(p, 'wb')
                self.file = b''
                return self.answer([], '00,OK')
            if p and os.path.isfile(p):
                self.file = open(p, 'rb').read()
                self.fname = p
                self.fpos = 0
                return self.answer([], '00,OK')
            return self.answer([], '62,FILE NOT FOUND')
        if op == 0x06:                                   # FILE_SEEK
            if self.file is None:
                return self.answer([], '85,NO FILE OPEN')
            self.fpos = int.from_bytes(arg[:4], 'little')
            return self.answer([], '00,OK')
        if op == 0x04:                                   # READ_DATA
            if self.file is None:
                return self.answer([], '85,NO FILE OPEN')
            n = arg[0] | arg[1] << 8
            d = self.file[self.fpos:self.fpos + n]
            # SHORT=n: the first n long reads stop early, with no error
            # (SHORTF=.C26: only such files; SHORTAT=mid: 7 bytes lost in the middle)
            if n > 1000 and len(d) > 1000 and os.environ.get('SHORTF', '') in self.fname and int(os.environ.get('SHORT', '0')) > getattr(self, 'shorts', 0):
                self.shorts = getattr(self, 'shorts', 0) + 1
                d = d[:len(d) // 2] if os.environ.get('SHORTAT') != 'mid' else d[:700] + d[707:]
            self.fpos += len(d)
            return self.answer([d[i:i + 512] for i in range(0, len(d), 512)], '')
        if op == 0x26:                                   # GET_TIME (CLOCK=: what it says)
            return self.answer([os.environ.get('CLOCK', '2027/01/01 08:00:00').encode()], '00,OK')
        if op == 0x09:                                   # DELETE_FILE
            p = self.host(self.cwd + [arg.decode('latin-1')])
            if p is None:
                return self.answer([], '82,FILE NOT FOUND')
            os.remove(p)
            return self.answer([], '00,OK')
        if op == 0x16:                                   # CREATE_DIR
            p = self.host(self.cwd)
            if p is None or self.host(self.cwd + [arg.decode('latin-1')]):
                return self.answer([], '86,DIRECTORY ERROR')
            os.mkdir(os.path.join(p, arg.decode('latin-1')))
            return self.answer([], '00,OK')
        if op == 0x05:                                   # WRITE_DATA: 2 dummy bytes, then the data
            if getattr(self, 'wfile', None) is None:
                return self.answer([], '85,NO FILE OPEN')
            self.wfile.write(arg[2:])
            return self.answer([], '00,OK')
        if op == 0x03:                                   # CLOSE_FILE
            had = self.file is not None
            self.file = None
            if getattr(self, 'wfile', None) is not None:
                self.wfile.close()
                self.wfile = None
            return self.answer([], '00,OK' if had else '84,NO FILE TO CLOSE')
        return self.answer([], '99,FUNCTION NOT IMPLEMENTED')

    def ustatus(self):
        # UCISTUCK=n: from the nth command on, until an abort, no answer ever comes (1541ultimate #1278)
        if getattr(self, 'stuck', False):
            return BUSY
        if self.uciwait and self.cpu.processorCycles < self.ready:
            return BUSY | 0x01
        v = self.state
        if self.packets and self.pos < len(self.packets[0]):
            v |= 0x80
        if len(self.packets) == 1 and self.spos < len(self.status):
            v |= 0x40
        return v

    def io_on(self):
        p = self.ram[1] & 7
        return (p & 3) and p & 4

    # SIDS=d400:8580,d420:6581,d500:arm: voice 3's oscillator, as the SID search sees it. Anything else in
    # $d400-$d7ff is a copy of the first one; $de00-$deff without a SID is an empty bus
    def sid(self, a):
        if not hasattr(self, 'sids'):
            self.sids = {int(x.split(':')[0], 16): [x.split(':')[1], 0, 0, 0]
                         for x in os.environ.get('SIDS', 'd400:8580').split(',')}
        b = a & 0xFFE0
        if b in self.sids:
            return self.sids[b]
        return self.sids[min(self.sids)] if b < 0xD800 else None

    def __getitem__(self, a):
        if (0xD400 <= a < 0xD800 or 0xDE00 <= a < 0xDF00) and a & 31 == 27 and self.io_on():
            s = self.sid(a)
            if s is None:
                return (self.cpu.processorCycles * 7) & 255
            t = max(0, self.cpu.processorCycles - s[1] - (s[0] == '8580'))
            held = 255 if s[0] == 'arm' else 0           # (an ARMSID, as measured on a C64U)
            return held if s[3] & 8 or not s[3] & 0x20 or s[0] == 'arm' and t < 90 else (t * s[2] >> 16) & 255
        if a == 0xD031 and self.io_on():                 # turbo registers
            return 0xFF if 'turbo' in self.missing else self.io[0x31]
        if 0xDF1C <= a <= 0xDF1F and self.io_on():
            if 'uci' in self.missing:
                return 0xFF
            if a == 0xDF1C:
                return self.ustatus()
            if a == 0xDF1D:
                return 0xC9
            if a == 0xDF1E:
                if self.packets and self.pos < len(self.packets[0]):
                    v = self.packets[0][self.pos]
                    self.pos += 1
                    return v
                return 0
            if len(self.packets) == 1 and self.spos < len(self.status):
                v = self.status[self.spos]
                self.spos += 1
                return v
            return 0
        if a == 0xDC01 and self.io_on():
            v = 0xFF
            sel = self.io[0xC00] if hasattr(self, '_dc00') else 0xFF
            sel = self._dc00 if hasattr(self, '_dc00') else 0xFF
            for row, bit in self.keys:
                if not (sel >> row) & 1:
                    v &= ~(1 << bit)
            return v & self.joy1 & 0xFF
        if a in (0xD419, 0xD41A) and self.io_on():
            sel = getattr(self, '_dc00', 0xFF) & 0xC0
            return self.pots[(sel == 0x80) * 2 + a - 0xD419] if sel in (0x40, 0x80) else 0xFF
        if a == 0xDC00 and self.io_on():
            return self.joy2
        return super().__getitem__(a)

    def __setitem__(self, a, v):
        if (0xD400 <= a < 0xD800 or 0xDE00 <= a < 0xDF00) and self.io_on():
            s, r = self.sid(a), a & 31
            if s and r == 14:
                s[2] = s[2] & 0xFF00 | v
            if s and r == 15:
                s[2] = s[2] & 0xFF | v << 8
            if s and r == 18:
                if s[3] & 8 or not v & 8:
                    s[1] = self.cpu.processorCycles if s[3] & 8 else s[1]
                s[3] = v
        if 0xDF1C <= a <= 0xDF1F and self.io_on():
            if a == 0xDF1D:
                self.cmd.append(v)
            elif a == 0xDF1C:
                if v & 0x04:                             # abort
                    self.packets, self.state, self.stuck = [], IDLE, False
                if v & 0x01:                             # push
                    self.run_cmd()
                    self.ready = self.cpu.processorCycles + self.uciwait if self.uciwait else 0
                if v & 0x02:                             # data accepted
                    if len(self.packets) > 1:
                        self.packets.pop(0)
                        self.pos = 0
                        self.state = MORE if len(self.packets) > 1 else LAST
                    else:
                        self.packets, self.state = [], IDLE
            return
        if a == 0xDD0E and self.io_on():                 # CIA 2 timer A: how fast is the turbo
            n = self.cpu.processorCycles
            if v & 1:
                self.t2 = n
            elif getattr(self, 't2', None) is not None:
                fast = n > int(os.environ.get('TURBOAT', '0'))
                t = (n - self.t2) // (int(os.environ.get('TURBOMHZ', '64')) if fast else 1)
                self.io[0xD04], self.io[0xD05] = (0xFFFF - t) & 255, max(0, 0xFFFF - t) >> 8
                self.t2 = None
                return
        if a == 0xDC00 and self.io_on():
            self._dc00 = v
        super().__setitem__(a, v)


def run_loader(prg, sdroot, actions, max_cycles=400_000_000, stop_pc=None):
    """runs the loader; actions: list of (cycle, fn(mem)); returns mem, cpu"""
    mem = UCIMem(sdroot)
    d = open(prg, 'rb').read()
    la = d[0] | d[1] << 8
    mem.ram[la:la + len(d) - 2] = d[2:]
    import ref2600
    cpu = ref2600.CPU(memory=mem)
    mem.cpu = cpu
    cpu.cur_cycles = 0
    cpu.pc = 0x080D
    acts = sorted(actions, key=lambda x: x[0])
    while cpu.processorCycles < max_cycles:
        while acts and cpu.processorCycles >= acts[0][0]:
            acts.pop(0)[1](mem)
        if stop_pc is not None and cpu.pc == stop_pc and cpu.processorCycles > 1000:
            break
        cpu.step()
    return mem, cpu


def screen(mem):
    rows = []
    for r in range(25):
        line = ''
        for c in range(40):
            v = mem.ram[0x400 + r * 40 + c] & 0x7F
            line += chr(v + 64) if 1 <= v <= 26 else (chr(v) if 32 <= v < 64 else ('@' if v == 0 else '?'))
        rows.append(line.rstrip())
    return '\n'.join(rows)
