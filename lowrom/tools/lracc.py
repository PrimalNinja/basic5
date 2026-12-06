# tools/lracc.py - how close the maths functions' results are to the true values, in units of the
# last place (ulp): reads a results file of tools/lrmtest.py --random (the original's or the
# lower ROM's) and gives, for each function, the mean, median, 90% and worst error and how
# often the result isn't the nearest real. Needs Python's mpmath (pip install mpmath).
# © 2026 Cyborg Unicorn Pty Ltd
#   python3 tools/lrmtest.py [lower.rom] --random 300 > r.txt ;  python3 tools/lracc.py r.txt
# (The huge numbers for EXP come from results at the top of the range, on both firmwares.)
import sys,struct
from mpmath import mp, mpf, sin, cos, tan, atan, exp, log, sqrt, log10
mp.prec=200
def val(h):
    b=bytes.fromhex(h)
    if b[4]==0: return mpf(0)
    m=struct.unpack('<I',b[:4])[0]|0x80000000
    v=mpf(m)/2**32*mpf(2)**(b[4]-128)
    return -v if b[3]&0x80 else v
def ulp(v):
    from mpmath import frexp
    if v==0: return mpf(2)**-160
    m,e=frexp(abs(v)); return mpf(2)**(e-32)
F={'sin':sin,'cos':cos,'tan':tan,'atn':atan,'exp':exp,'log':log,'log10':log10,'sqr':sqrt}
import collections
res=collections.defaultdict(list)
for l in open(sys.argv[1]):
    k,rest=l.split(' ',1)
    n=k.split('(')[0]
    if n not in F: continue
    arg=k[k.index('(')+1:-1]
    r=rest.split()
    if r[1]!='C1': continue
    x=val(arg)
    try: t=F[n](x)
    except Exception: continue
    got=val(r[0])
    if t==0: continue
    res[n].append(abs(got-t)/ulp(t))
for n in sorted(res):
    e=sorted(res[n]); N=len(e)
    print('%-6s n=%3d  mean %.2f  median %.2f  90%% %.2f  max %.1f   >0.5ulp(not the nearest): %d%%'%(n,N,sum(e)/N,e[N//2],e[int(N*.9)],e[-1],100*sum(1 for x in e if x>0.5)/N))
