"""Play Qb on the reference model with random input; list reached code and
RTS targets that the translation doesn't cover."""
import sys, re, pickle
import os
HERE=os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0,HERE)
import ref2600, scripts
class NL(list):
    def append(self, x): pass
_init=ref2600.Mem.__init__
def _i(self,*a,**k):
    _init(self,*a,**k); self.log=NL()
ref2600.Mem.__init__=_i
# usage: discover.py ROM SEED FRAMES -> /tmp/disc_SEED.pkl (reached code, RTS targets)
rom=open(sys.argv[1],'rb').read(); seed=int(sys.argv[2]); frames=int(sys.argv[3])
pcs=set(); rts=set()
ref2600.run(rom, max_events=10**12, max_cycles=76*262*frames, pcs=pcs, script=scripts.make(seed, frames+100), rts=rts)
pickle.dump((pcs,rts),open(f'/tmp/disc_{seed}.pkl','wb'))
print('seed',seed,'pcs',len(pcs),'rts',len(rts))
