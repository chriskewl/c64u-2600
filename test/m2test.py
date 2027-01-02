import os,sys
HERE=os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0,HERE); sys.path.insert(0,os.path.join(HERE,'..','tools'))
import os
import sys,re,time
import ref2600, tia, palette, scripts
NF=int(sys.argv[1]); SEED=int(sys.argv[2]) if len(sys.argv)>2 else 0
script=scripts.make(SEED) if SEED else None
CHECK=set(int(x) for x in sys.argv[3].split(',')) if len(sys.argv)>3 else set(range(3,NF))
L={}
for line in open(os.environ.get('M2LBL','m2.lbl')):
    m=re.match(r'\s*\.?(\w+)\s*=\s*\$([0-9a-fA-F]+)',line)
    if m: L[m.group(1)]=int(m.group(2),16)
import os
BIN=os.environ.get('M2BIN','m2.bin'); LBL=os.environ.get('M2LBL','m2.lbl')
img=open(BIN,'rb').read()
mem=[0]*65536; mem[0x1000:0x1000+len(img)]=list(img)
cpu=ref2600.CPU(memory=mem); cpu.cur_cycles=0; cpu.pc=L['rt_start']
REGION=os.environ.get('REGION','ntsc'); LPF=int(os.environ.get('LPF','262')); TOP=int(os.environ.get('TOPLINE','32'))
pal=palette.c64_table(REGION)
# reference frames
log=ref2600.run(open(os.environ.get('ROM','qb.bin'),'rb').read(),10**9,int(76*LPF*(NF+2)*1.35),script=script,lpf=LPF,
                coll_top=TOP if os.environ.get('COLL') else None)
frames=tia.render(log)
def expect(fi):
    return [[0 if c is None else pal[c>>1] for c in row] for row in frames[fi][TOP:TOP+192]]
def imgnow():
    out=[]
    for y in range(192):
        row=[]
        for c in range(80):
            b=mem[0x8000+c*208+y]; row+= [b&15, b>>4]
        out.append(row)
    return out
j=0; prev=None; t0=time.time(); lastf=-1; cyc=[]
fstart=None
bad_total=0; checked=0
while j<NF:
    if script:
        line=mem[8]|mem[9]<<8|mem[10]<<16
        f=line//LPF
        if f!=lastf:
            lastf=f; a,b,c=script(f); mem[0x24]=a; mem[0x25]=b; mem[0x26]=c
    cpu.step()
    if cpu.pc==L['rt_trap']: print('TRAP rts to', hex(mem[0x1a]<<8|mem[0x19]), 'line', mem[8]|mem[9]<<8); break
    fl=mem[0x42]|mem[0x43]<<8
    if fl==1 and prev==0:
        j+=1
        if fstart is not None: cyc.append(cpu.processorCycles-fstart)
        fstart=cpu.processorCycles
        drawn = ('rskip' not in L) or mem[L['rskip']]==0x80 or not os.environ.get('SKIPTEST')
        if j in CHECK and j>=2 and drawn and len(frames[j-2])<TOP+192: print('frame',j-2,'is only',len(frames[j-2]),'lines: not checked')   # (a game that restarts in the middle)
        elif j in CHECK and j>=2 and drawn:
            got=imgnow(); exp=expect(j-2)
            bad=sum(1 for y in range(192) for x in range(160) if got[y][x]!=exp[y][x])
            badl=[y for y in range(192) if got[y]!=exp[y]]
            checked+=1; bad_total+=bad
            if bad: print('frame',j-2,'bad pixels',bad,'lines',badl[:10])
    prev=fl
print(f'checked {checked} frames, bad pixels {bad_total}; C64 cycles per 2600 frame avg {sum(cyc[2:])//max(1,len(cyc[2:]))}, max {max(cyc[2:]) if len(cyc)>2 else 0}; {time.time()-t0:.0f}s')
if len(sys.argv)>4:
    got=imgnow(); exp=expect(j-2)
    for y in [int(v) for v in sys.argv[4].split(',')]:
        print(y,'got',''.join('%x'%c for c in got[y]))
        print(y,'exp',''.join('%x'%c for c in exp[y]))
