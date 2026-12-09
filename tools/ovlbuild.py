"""C64U 2600 Loader - convert the screen (window) banks of an F4 game.
by Chris Kewl

Each window bank is translated (recomp.py --overlay) to run at OVL and
assembled against the main program's labels (from its ACME label file),
so it can call the runtime. The results go back into banks.py, which puts
them in the REU next to the bank's data.

usage: ovlbuild.py ROM BUILDDIR LABELFILE [--window 3,4,5,7] [--resident ...]
                   [-- recomp options]
Runs in BUILDDIR (which holds macros.asm); writes ovlN.asm/ovlN.bin there.
"""
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SKIP = re.compile(r'^(L_|T_|IOS_|rh_|HMASK$|C64COL$|C64ALT$|ovlend$)')


def labels(path):
    L = {}
    for line in open(path):
        m = re.match(r'\s*([A-Za-z_]\w*)\s*=\s*\$([0-9a-fA-F]+)', line)
        if m:
            L[m.group(1)] = int(m.group(2), 16)
    return L


def main():
    argv = sys.argv[1:]
    rec = []
    if '--' in argv:
        i = argv.index('--')
        argv, rec = argv[:i], argv[i + 1:]
    rom_path, bdir, lblfile = argv[:3]
    opts = dict(zip(argv[3::2], argv[4::2]))
    win = [int(x) for x in opts.get('--window', '3,4,5,7').split(',')]
    res = opts.get('--resident', '1,2,6')
    rom = open(rom_path, 'rb').read()
    L = labels(lblfile)
    with open(os.path.join(bdir, 'syms.asm'), 'w') as f:
        f.write("; main program labels for the converted screen banks\n")
        for k in sorted(L):
            if not SKIP.match(k):
                f.write(f"{k} = ${L[k]:04x}\n")
    codes = []
    for b in win:
        img = rom[b * 4096:(b + 1) * 4096]
        # entries: where bank 0's stubs land in this bank (after their switch)
        b0 = rom[:4096]
        ent = set()
        for off in range(0x1000 - 3):
            if b0[off] in (0xAD, 0xAE, 0xAC, 0x2C) and (b0[off + 1] | b0[off + 2] << 8) & 0x1FFF == 0x1FF4 + b:
                ent.add(0xF000 | (off + 3))
        if not ent:
            raise SystemExit(f"ovlbuild: no way into bank {b} found")
        open(os.path.join(bdir, f'ovl{b}.rom'), 'wb').write(img)
        open(os.path.join(bdir, f'ovl{b}.x'), 'w').write(' '.join('%04x' % e for e in sorted(ent)) + '\n')
        subprocess.run([sys.executable, os.path.join(HERE, 'recomp.py'), os.path.join(bdir, f'ovl{b}.rom'),
                        os.path.join(bdir, f'ovl{b}.asm'), '--overlay', '--noreset', '--rombase', 'f000',
                        '--hashsize', '16', '--compact', '--bank', str(b), '--extra', os.path.join(bdir, f'ovl{b}.x'),
                        '--rts', os.path.join(bdir, f'ovl{b}.x')] + rec, check=True)
        with open(os.path.join(bdir, f'ovl{b}w.asm'), 'w') as f:
            f.write(f'        !to "ovl{b}.bin", plain\n')
            f.write('        !source "syms.asm"\n        !source "macros.asm"\n')
            f.write(f'        !source "ovl{b}.asm"\n')
            f.write('        !if ovlend > OVLEND { !error "converted bank too big for OVL" }\n')
        r = subprocess.run(['acme', '-l', f'ovl{b}.lbl', f'ovl{b}w.asm'], cwd=bdir,
                           capture_output=True, text=True)
        errs = [x for x in (r.stdout + r.stderr).splitlines() if 'Error' in x]
        if r.returncode or errs:
            print("\n".join(errs[:10]))
            raise SystemExit(f"ovlbuild: bank {b} didn't assemble")
        n = os.path.getsize(os.path.join(bdir, f'ovl{b}.bin'))
        print(f"bank {b}: {n} bytes at OVL (room {L['OVLEND'] - L['OVL']})")
        codes += ['--code', f"{b}={os.path.join(bdir, f'ovl{b}.bin')}"]
    subprocess.run([sys.executable, os.path.join(HERE, 'banks.py'), rom_path, bdir,
                    '--resident', res, '--window', ','.join(map(str, win))] + codes, check=True)


if __name__ == '__main__':
    main()
