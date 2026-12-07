import os,sys
HERE=os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0,HERE); sys.path.insert(0,os.path.join(HERE,'..','tools'))
import sys,re,collections,bisect
import ref2600
L={}
for line in open('m2.lbl'):
    m=re.match(r'\s*\.?(\w+)\s*=\s*\$([0-9a-fA-F]+)',line)
    if m: L[m.group(1)]=int(m.group(2),16)
img=open('m2.bin','rb').read()
mem=[0]*65536; mem[0x1000:0x1000+len(img)]=list(img)
cpu=ref2600.CPU(memory=mem); cpu.cur_cycles=0; cpu.pc=L['rt_start']
rout=sorted((v,k) for k,v in L.items() if 0x3000<=v<L['game_reset'] and not k.startswith('L_'))
keys=[v for v,k in rout]
acc=collections.Counter(); packs=0; frames=0; prev=None; per=[]
NF=int(sys.argv[1])
while frames<NF:
    pc=cpu.pc; c0=cpu.processorCycles
    if pc==L['pack']: packs+=1
    cpu.step()
    if frames>=3:
        if 0x3000<=pc<L['game_reset']:
            k=bisect.bisect_right(keys,pc)-1; acc[rout[k][1]]+=cpu.processorCycles-c0
        else: acc['game']+=cpu.processorCycles-c0
    fl=mem[0x42]|mem[0x43]<<8
    if fl==1 and prev==0:
        frames+=1; per.append(packs); packs=0
    prev=fl
print('lines redrawn per frame',per)
n=NF-3
for k,v in acc.most_common(14): print(f'{v//n:8} {k}')
print('total per frame',sum(acc.values())//n)
