# Checks keyboard-matrix ghosting between the two players' keys (C64 has no diodes).
import itertools
M=["DEL RET CRLR F7 F1 F3 F5 CRUD","3 W A 4 Z S E LSH","5 R D 6 C F T X","7 Y G 8 B H U V","9 I J 0 M K O N",
   "+ P L - . : @ ,","£ * ; HOME RSH = ↑ /","1 ← CTRL 2 SPC C= Q STOP"]
pos={k:(r,c) for r,row in enumerate(M) for c,k in enumerate(row.split())}
at={v:k for k,v in pos.items()}
P1=['W','A','S','D','SPC']
watch=set(P1)|{'F1','F3','F5','F7','←','STOP','C='}
def ghosts(keys):
    ps={pos[k] for k in keys}; out=set()
    for a,b,c in itertools.permutations(ps,3):
        if a[0]==b[0] and a[1]==c[1]:
            g=(c[0],b[1])
            if g not in ps: out.add(at[g])
    return out
def score(P2):
    w=watch|set(P2); bad=0; ex=None
    # realistic: P1 one direction (+diag) + fire, P2 same
    def combos(P):
        d=P[:4]; f=P[4]
        cs=[(x,) for x in d]+[(d[0],d[1]),(d[0],d[3]),(d[2],d[1]),(d[2],d[3])]
        return [c+(f,) for c in cs]+cs
    for a in combos(P1):
        for b in combos(P2):
            g=ghosts(set(a)|set(b))&w
            if g: bad+=1; ex=ex or (a,b,g)
    return bad,ex
for P2 in (['I','J','K','L','RET'],['I','J','K','L','N'],['U','H','K','J','M'],['8','U','O','9','N'],['@',':',';','=','/'],['P','L',':',';','/'],['↑','=',';','RSH','/'],['O','K',';','L','N']):
    print(P2, score(P2))
print('--')
for f in ['RET','N','M',',','.','/','RSH','=','↑','SPC','HOME','B']:
    print(f, score(['O','K','L',';',f])[0], score(['O','K',';','L',f])[0])
