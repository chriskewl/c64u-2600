"""The 2600's RAM, our engine against the reference, at each frame start, for 8K and 16K games
(after checkm.sh): shows the first differences. With a game that keeps the collision
registers in RAM (test2k twice, as an 8K game) it checks the collisions.
by Chris Kewl
usage: ramcmp.py CHECKDIR ROM FRAMES SEED LINES-A-FRAME TOPLINE    (M3S=1: every other frame skipped)"""
import sys,os,re
H=os.path.dirname(os.path.abspath(__file__))
sys.path[:0]=[H,os.path.join(H,'..','tools')]
import ref2600,scripts
W,R,NF,SEED,LPF=sys.argv[1],sys.argv[2],*map(int,sys.argv[3:6]);rom=open(R,'rb').read();sc=scripts.make(SEED)
L={}
M='m3s' if os.environ.get('M3S') else 'm3'
for l in open(W+'/'+M+'.lbl'):
    m=re.match(r'\s*\.?(\w+)\s*=\s*\$([0-9a-fA-F]+)',l)
    if m:L[m[1]]=int(m[2],16)
class F:
    def __init__(s): s.r=bytearray(65536);s.reu=bytearray(1<<19)
    def __getitem__(s,a): return s.r[a]
    def __setitem__(s,a,v):
        s.r[a]=v
        if a==0xdf01 and v&0x80:
            r=s.r;c=r[0xDF02]|r[0xDF03]<<8;e=r[0xDF04]|r[0xDF05]<<8;n=r[0xDF07]|r[0xDF08]<<8
            r[c:c+n]=s.reu[e:e+n]
m=F();d=open(W+'/'+M+'.bin','rb').read();m.r[0x1000:0x1000+len(d)]=d
d=open(W+'/resio.bin','rb').read();m.r[0xd000:0xd000+len(d)]=d
d=open(W+'/reu.bin','rb').read();m.reu[:len(d)]=d
c=ref2600.CPU(memory=m);c.cur_cycles=0;c.pc=L['rt_start'];prev=None;j=0;snap=[]
while j<NF:
    line=m.r[8]|m.r[9]<<8
    v=sc(line//LPF);m.r[0x24],m.r[0x25],m.r[0x26]=v[:3]
    c.step();f=m.r[0x42]|m.r[0x43]<<8
    if f==1 and prev==0: j+=1;snap.append((line,bytes(m.r[0x80:0x100]),m.r[0x1b]))
    prev=f
class P:
    i=0;n=0;bad=0
    def step(s,c,mm):
        if s.i<len(snap) and c.processorCycles//76>=snap[s.i][0]+1:
            d=[(hex(128+k),hex(x),hex(y)) for k,(x,y) in enumerate(zip(snap[s.i][1],mm.ram)) if x!=y]
            s.bad+=bool(d)
            if d and s.n<6: s.n+=1;print('frame',s.i,'line',snap[s.i][0],'pc',hex(c.pc),'(addr, engine, 2600)',d[:10])
            s.i+=1
p=P()
ref2600.run(rom,10**9,76*LPF*(NF+1),script=sc,lpf=LPF,prof=p,coll_top=int(sys.argv[6]))
print(f'{NF} frames, {p.bad} with differences')
