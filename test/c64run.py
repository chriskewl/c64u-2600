"""Run a built game.prg in the C64 simulator with C64U-style turbo and the
raster interrupt. usage: c64run.py BUILD_DIR STEPS   (BUILD_DIR has game.prg/.lbl)"""
import os, sys, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import c64sim
c64sim.C64Mem.TURBO = True
L={}
for line in open(os.path.join(sys.argv[1],'game.lbl')):
    m=re.match(r'\s*\.?(\w+)\s*=\s*\$([0-9a-fA-F]+)',line)
    if m: L[m.group(1)]=int(m.group(2),16)
mem,cpu=c64sim.load(os.path.join(sys.argv[1],'game.prg'))
cpu.pc=L['start']; cpu.sp=0xf6
assert mem.ram[L['si_w1']-2]==0xa2; mem.ram[L['si_w1']-1]=1   # 2-second pause -> 1 frame
irqs=0; n=0; started=False
N=int(sys.argv[2])
while n<N:
    if mem.ram[1]&7==7 and cpu.pc==0xffd2:
        cpu.pc=(mem.ram[0x101+cpu.sp]|mem.ram[0x102+cpu.sp]<<8)+1; cpu.sp=(cpu.sp+2)&255; continue
    if c64sim.step_irq(mem,cpu): irqs+=1
    if cpu.pc==L['game_reset'] and not started: started=True; print('game start at step',n,'cycle',cpu.processorCycles,'line',mem.line())
    cpu.step(); n+=1
    if n%2000000==0:
        print(f'step {n}: irqs {irqs} pc {cpu.pc:04x} 2600 line {mem.ram[8]|mem.ram[9]<<8} frames2 {mem.ram[L["frames2"]]} period {mem.ram[L["period"]]|mem.ram[L["period"]+1]<<8} rcount {mem.ram[L["rcount"]]|mem.ram[L["rcount"]+1]<<8} lastpc {mem.ram[L["lastpc"]]|mem.ram[L["lastpc"]+1]<<8:04x}')
