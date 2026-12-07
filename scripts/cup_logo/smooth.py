import csv, math, statistics as st
rows={}
for fn in ('pb.csv','pf.csv'):
    for r in csv.DictReader(open(fn)):
        if r['ok']=='1': rows[int(r['f'])]={k:float(v) for k,v in r.items()}
K=['ax','ay','phi','hw','h1','hgt','sag']
def med(a,b,k): return st.median(rows[f][k] for f in range(a,b+1) if f in rows)
def gauss(seq,sig):
    if sig<=0: return seq
    n=len(seq); out=[]; R=int(3*sig)+1
    for i in range(n):
        s=w=0
        for j in range(max(0,i-R),min(n,i+R+1)):
            g=math.exp(-((j-i)**2)/(2*sig*sig)); s+=g*seq[j]; w+=g
        out.append(s/w)
    return out
def medfilt(seq,r):
    return [st.median(seq[max(0,i-r):i+r+1]) for i in range(len(seq))]
out={}
def per_frame(a,b,mr,sig):
    fs=[f for f in range(a,b+1)]
    for k in K:
        seq=[rows[f][k] for f in fs]
        seq=gauss(medfilt(seq,mr) if mr else seq,sig)
        for f,v in zip(fs,seq): out.setdefault(f,{})[k]=v
def static(a,b):
    m={k:med(a,b,k) for k in K}
    for f in range(a,b+1): out[f]=dict(m)
def edges(a,b,ref,offs):   # shape from ref segment, x from the clean edge, y from the rim
    m={k:med(ref[0],ref[1],k) for k in K}; off=offs
    xs=[];ys=[]
    for f in range(a,b+1):
        r=rows[f]; L,R=r['left'],r['right']
        if abs((R-L)-2*m['hw'])<20: x=(L+R)/2
        elif L>1: x=L+m['hw']
        else: x=R-m['hw']
        xs.append(x); ys.append(r['top']+off)
    xs=gauss(xs,0.7); ys=gauss(ys,1.0)
    for i,f in enumerate(range(a,b+1)):
        d=dict(m); d['ax']=xs[i]; d['ay']=ys[i]; out[f]=d
offB=med(144,217,'ay')-med(144,217,'top'); offF=med(332,528,'ay')-med(332,528,'top')
edges(126,143,(144,217),offB)
static(144,217)
for f in range(126,144): out[f]['ay']=out[144]['ay']
per_frame(218,251,0,0)
static(252,264)
per_frame(265,331,1,0.7)
static(332,528)
for f in range(332,529): out[f]['ax']=772.0; out[f]['hw']=196.0
edges(529,549,(332,528),offF)
for f in range(529,550): out[f]['ay']=out[528]['ay']
for f in range(218,252):
    out[f]['hw']=max(out[f]['hw'],188)
out[226]['ax']=825
# soften joins: blend 3 frames across each boundary
fs=sorted(out)
for b in (144,332):
    for k in K:
        seq=[out[f][k] for f in range(b-4,b+4)]
        sm=gauss(seq,1.2)
        for i,f in enumerate(range(b-4,b+4)):
            if b-2<=f<=b+1: out[f][k]=sm[i]
with open('smooth.csv','w') as o:
    o.write('f,ax,ay,phi,hw,h1,hgt,sag,op\n')
    for f in fs:
        d=out[f]; o.write('%d,%s,1\n'%(f,','.join('%.4f'%d[k] for k in K)))
print(len(fs), fs[0], fs[-1])
