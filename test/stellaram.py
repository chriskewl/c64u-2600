"""A game's RAM in Stella and in the reference model (ref2600.py), same inputs:
an outside check of the reference itself, above all its collisions. Run
test/stellacmp.py ROM /tmp FRAMES first (only its Stella half is used).
usage: stellaram.py ROM TOPLINE LINES COUNTER   (COUNTER: RAM address, hex, of
the game's own frame count: Stella doesn't keep a dump of every frame). by Chris Kewl"""
import os
import json,sys
H=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[H,os.path.join(H,'..','tools')]
import ref2600
top,lpf=int(sys.argv[2]),int(sys.argv[3]); FR=int(sys.argv[4],16)-0x80
b=open('/tmp/stellacmp/stella.bin','rb').read();S=[b[i:i+128] for i in range(0,len(b),128)]
plan=json.load(open('/tmp/stellacmp/plan.json'))
# the game's own frame count, unwrapped -> which Stella step
G=[];g=0;last=None
for s in S:
    if last is not None: g+=(s[FR]-last)&255
    else: g=s[FR]
    last=s[FR];G.append(g)
data=open(sys.argv[1],'rb').read(); data=(data*4)[:4096]
def go(sh):
    R={};cnt=[0]
    class M(ref2600.Mem):
        def __setitem__(self,a,v):
            if a&0x1fff==0:
                if v&2 and not getattr(self,'vs',0):
                    R[cnt[0]]=bytes(self.ram);cnt[0]+=1
                self.vs=v&2
            super().__setitem__(a,v)
    old=ref2600.Mem;ref2600.Mem=M
    def script(_):
        i=cnt[0]+sh
        return tuple(plan[min(max(i,0),len(plan)-1)])
    ref2600.run(data,10**9,76*lpf*(G[-1]+3),script=script,lpf=lpf,coll_top=top)
    ref2600.Mem=old
    return R
for sh in (-1,0,1,2):
    R=go(sh); bad=[i for i in range(8,len(S)) if R.get(G[i])!=S[i]]
    print('shift',sh,len(S),'frames,',len(bad),'differ',[(i,G[i],' '.join(f'{0x80+k:02x}:{S[i][k]:02x}/{R[G[i]][k]:02x}' for k in range(128) if R[G[i]][k]!=S[i][k])) for i in bad[:3] if G[i] in R])
