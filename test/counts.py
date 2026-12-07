import os,sys
HERE=os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0,HERE); sys.path.insert(0,os.path.join(HERE,'..','tools'))
import sys,re,collections
import ref2600
L={}
for line in open('m2.lbl'):
    m=re.match(r'\s*\.?(\w+)\s*=\s*\$([0-9a-fA-F]+)',line)
    if m: L[m.group(1)]=int(m.group(2),16)
img=open('m2.bin','rb').read()
mem=[0]*65536; mem[0x1000:0x1000+len(img)]=list(img)
cpu=ref2600.CPU(memory=mem); cpu.cur_cycles=0; cpu.pc=L['rt_start']
watch={L[k]:k for k in ('iowrite','add_event','compose','apply','zupd','mix','pack','addc','nextline','finalize','ioread','spin_intim','rt_rts','epush','epull') if k in L}
cnt=collections.Counter(); frames=0; prev=None; NF=int(sys.argv[1])
while frames<NF:
    pc=cpu.pc
    if frames>=8 and pc in watch: cnt[watch[pc]]+=1
    cpu.step()
    fl=mem[0x42]|mem[0x43]<<8
    if fl==1 and prev==0: frames+=1
    prev=fl
n=NF-8
for k,v in cnt.most_common(): print(f'{v/n:8.1f} {k}')
