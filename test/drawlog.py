"""Which screens draw in pieces: per key, the cycles from the first to the last
write to the screen, and the Ultimate commands in between (each is a wait on
the real thing). usage: drawlog.py SDDIR PRG KEYS...  (guishot.py's keys)"""
import os, re, sys
H = os.path.dirname(os.path.abspath(__file__))
s = open(os.path.join(H, 'guishot.py')).read()
s = s[:s.index("run(int(os.environ.get('LONG'")].replace('sys.argv[1:5]', "(sys.argv[1], sys.argv[2], None, '/tmp/dl')").replace("sys.argv[1] == '--render'", 'False')
s = s.replace('import ucisim, ref2600\n', '''import ucisim, ref2600
LOG = []
class U(ucisim.UCIMem):
    def __setitem__(self, a, v):
        if 0x400 <= a < 0x7E8: LOG.append((self.cpu.processorCycles, 0))
        elif a == 0xDF1C and v & 1 and self.io_on(): LOG.append((self.cpu.processorCycles, 1))
        super().__setitem__(a, v)
ucisim.UCIMem = U
''').replace("os.path.abspath(__file__)", repr(os.path.join(H, 'guishot.py')))
exec(s)
def rep(n):
    w = [t for t, k in LOG if not k]; c = [t for t, k in LOG if k]
    if w:
        print(f'{n:8} drawn in {(w[-1] - w[0]) / 1000:7.0f} thousand cycles, {sum(w[0] < t < w[-1] for t in c)} Ultimate commands in the middle')
    LOG.clear()
run(12000000); LOG.clear()
for k in sys.argv[3:]:
    n, _, k = k.rpartition(':')
    for x in K[k]: mem.keys.add(x)
    run(1500000)
    for x in K[k]: mem.keys.discard(x)
    run(4000000); rep(n or k)
