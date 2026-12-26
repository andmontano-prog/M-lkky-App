"""Six outlined script logos (svg/) -> one looping handwriting Lottie.

    pip install numpy scipy pillow
    cd tools/game-names && python3 build.py && cp game-names.json ../../MolkkyApp/Resources/

Order, writing times and pen paths are in pens.py; rest and fade times are below."""
import json,os
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import gaussian_filter1d
from svgpaths import subs,pts
from pens import PEN,SCALE,WIDE,LOGOS
import re
FPS=60; REST=1.0; FADE=12; MARGIN=8; COLOR=[1,1,1,1]; RAW=bool(os.environ.get('RAW'))   # RAW: masks only, for checking coverage
def parse(d):
    tk=re.findall(r'[A-Za-z]|-?\d*\.?\d+',d); i=0; cur=(0,0); v=[]; cmd=None
    while i<len(tk):
        if tk[i].isalpha(): cmd=tk[i]; i+=1
        if cmd in 'Zz': continue
        n={'M':2,'L':2,'H':1,'V':1,'C':6}[cmd]; a=[float(t) for t in tk[i:i+n]]; i+=n
        if cmd=='M': v=[[tuple(a)]*3]; cur=tuple(a); cmd='L'; continue
        if cmd=='H': a=[a[0],cur[1]]
        if cmd=='V': a=[cur[0],a[0]]
        if cmd=='C': v[-1][2]=(a[0],a[1]); p=(a[4],a[5]); v.append([p,(a[2],a[3]),p])
        else: p=(a[0],a[1]); v.append([p,p,p])
        cur=p
    return v
def flat(v,n=16):
    out=[]; t=np.linspace(0,1,n)[:,None]
    for A,B in zip(v,v[1:]):
        p0,p1,p2,p3=map(np.array,(A[0],A[2],B[1],B[0])); out.append((1-t)**3*p0+3*(1-t)**2*t*p1+3*(1-t)*t*t*p2+t**3*p3)
    return np.vstack(out)
def length(v): return np.linalg.norm(np.diff(flat(v),axis=0),axis=1).sum()
def spline(P):
    P=[np.array(p,float) for p in P]; v=[]
    for k,p in enumerate(P):
        if 0<k<len(P)-1:
            a,b=np.linalg.norm(p-P[k-1]),np.linalg.norm(P[k+1]-p); m=(P[k+1]-P[k-1])/(a+b); v.append([p,p-m*a/3,p+m*b/3])
        else: v.append([p,p,p])
    if len(v)>2: v[0][2]=P[0]+(v[1][1]-P[0])*.5; v[-1][1]=P[-1]+(v[-2][2]-P[-1])*.5
    return v
S=8
class Mask:
    def __init__(s,cs):
        q=[flat(c) for c in cs]; al=np.vstack(q); s.o=al.min(0)-3; w,h=((al.max(0)+3-s.o)*S).astype(int); im=np.zeros((h,w),int)
        for c in q:
            k=[tuple(x) for x in (c-s.o)*S]; m=Image.new('L',(w,h)); ImageDraw.Draw(m).polygon(k,fill=1)
            a=sum(x0*y1-x1*y0 for (x0,y0),(x1,y1) in zip(k,k[1:]+k[:1])); im+=np.array(m).astype(int)*(1 if a>0 else -1)
        s.m=im!=0
    def __contains__(s,p):
        x,y=((p-s.o)*S).astype(int); return 0<=y<s.m.shape[0] and 0<=x<s.m.shape[1] and s.m[y,x]
def snap(P,m,z):
    c=flat(spline(P),24); c=c[np.r_[True,np.linalg.norm(np.diff(c,axis=0),axis=1)>1e-6]]
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(c,axis=0),axis=1))]; n=max(8,int(s[-1]/(.5*z))); u=np.linspace(0,s[-1],n)
    c=np.c_[np.interp(u,s,c[:,0]),np.interp(u,s,c[:,1])]; t=np.gradient(c,axis=0); t/=np.linalg.norm(t,axis=1)[:,None]; N=np.c_[-t[:,1],t[:,0]]
    off=np.full(n,np.nan)
    for k in range(6,n-6):
        r=[]
        for sg in(1,-1):
            d=0
            while d<5.2*z and (c[k]+sg*d*N[k]) in m: d+=.1
            r.append(d/z)
        if 0<min(r) and max(r)<5 and 5<sum(r)<7.6: off[k]=z*(r[0]-r[1])/2
    ok=~np.isnan(off); off=np.interp(np.arange(n),np.r_[0,np.flatnonzero(ok),n-1],np.r_[0,off[ok],0]) if ok.any() else np.zeros(n)
    c=c+gaussian_filter1d(off,4)[:,None]*N; k=max(3,int(round(u[-1]/(5*z)))+1)
    return spline(c[np.linspace(0,n-1,k).round().astype(int)])
# ---- outlines + pen strokes for every letter ----
D={l[0]:subs(f'svg/{l[1]}.svg') for l in LOGOS}; C={(w,i):parse(d) for w in D for i,d in enumerate(D[w])}
MAIN={}                                                   # letter -> all its contours
for w,_,_,lines in LOGOS:
    for g in ' '.join(lines).replace('*','').split(): ix=[int(x) for x in g.split('+')]; MAIN[f'{w}.{ix[0]}']=(w,ix)
SRC={}
for k,runs in PEN.items():
    w,ix=MAIN[k]; m=Mask([C[w,i] for i in ix]); SRC[k]=[]
    for st in runs:
        v=[]
        for r in st:
            q=snap(r,m,SCALE[w])
            if v: v[-1][2]=q[0][2]; q=q[1:]
            v+=q
        SRC[k].append(v)
def cx(k): w,i=k.split('.'); P,s=pts(D[w][int(i)]); return P[:,0]+1j*P[:,1],s
def strokes(k):                                          # own pen path, or an identical letter's, moved and scaled
    if k in SRC: return SRC[k],(8.6 if k in WIDE else 7.5)
    z,s=cx(k)
    for q in PEN:
        a,sa=cx(q)
        if sa!=s: continue
        a0=a-a.mean(); b=z-z.mean(); r=(np.conj(a0)@b)/(np.conj(a0)@a0)
        if abs(b-r*a0).max()<.5:
            f=lambda p:(lambda c:np.array([c.real,c.imag]))(r*(complex(*p)-a.mean())+z.mean()); return [[[f(x) for x in vx] for vx in st] for st in SRC[q]],(8.6 if q in WIDE else 7.5)
    raise SystemExit('no pen path for '+k)
# ---- layout: every logo centred on one canvas ----
box={w:(lambda a:(a.min(0),a.max(0)))(np.vstack([flat(C[w,i]) for i in range(len(D[w]))])) for w in D}
W,H=[int(2*np.ceil((max(b[1][j]-b[0][j] for b in box.values())/2+MARGIN))) for j in(0,1)]
OFF={w:np.array([W,H])/2-(b[0]+b[1])/2 for w,b in box.items()}
# ---- lottie ----
static=lambda v:{'a':0,'k':v}
def keys(ks,hold=False):
    o=[]
    for n,(t,s,*e) in enumerate(ks):
        k={'t':round(t,2),'s':s}
        if n<len(ks)-1:
            if hold: k['h']=1
            else: a,b,c,d=e[0] if e else (1/3,1/3,2/3,2/3); m=len(s); k['o']={'x':[round(a,3)]*m,'y':[round(b,3)]*m}; k['i']={'x':[round(c,3)]*m,'y':[round(d,3)]*m}
        o.append(k)
    return {'a':1,'k':o}
def tr(a=(0,0),s=None): a=[round(float(x),2) for x in a]; return {'ty':'tr','p':static(a),'a':static(a),'s':s or static([100,100]),'r':static(0),'o':static(100)}
def shape(v,o,closed):
    r=lambda q:[round(float(x),2) for x in q]; v=[list(x) for x in v]
    if closed and np.hypot(*(np.array(v[0][0])-v[-1][0]))<.01: v[0][1]=v[-1][1]; v=v[:-1]
    A=[[np.array(x,float) for x in q] for q in v]
    return {'c':closed,'v':[r(p+o) for p,_,_ in A],'i':[r(a-p) for p,a,_ in A],'o':[r(b-p) for p,_,b in A]}
def fill(w,ix,t=None): return {'ty':'gr','nm':'outline','it':[{'ty':'sh','nm':f'c{i}','ks':static(shape(C[w,i],OFF[w],True))} for i in ix]+[{'ty':'fl','nm':'Logo Color','c':static(COLOR),'o':static(100),'r':1},t or tr()]}
layers=[]
def layer(nm,shapes,ip,op,o=None,**k):
    i=len(layers)+1; layers.append({'ddd':0,'ind':i,'ty':4,'nm':nm,'sr':1,'ks':{'o':o or static(100),'r':static(0),'p':static([0,0,0]),'a':static([0,0,0]),'s':static([100,100,100])},'ao':0,'shapes':shapes,'ip':ip,'op':op,'st':0,'bm':0,**k}); return i
def ease_inv(y): x=np.linspace(0,1,2001); return float(np.interp(y,.72*x+.28*(x*x*(3-2*x)),x))
t0=0; markers=[]
for w,name,sec,lines in LOGOS:
    T=int(sec*FPS); end=t0+T; out=int(end+REST*FPS); z=SCALE[w]; lift=3 if sec>1 else 1.5; dotc=2.5
    plan=[]                                              # per line: [(kind,letter,ix,stroke index,length)]
    for ln in lines:
        a,late=[],[]
        for g in ln.split():
            ix=[int(x) for x in g.strip('*').split('+')]; k=f'{w}.{ix[0]}'
            if g[0]=='*': late.append(('dot',k,ix,0,0,0)); continue
            st,nib=strokes(k)
            for j,v in enumerate(st): a.append(('pen',k,ix,j,length(v)/z,lift if j else 0))
        plan.append(a+[(*s[:5],dotc) for s in late])
    nd=sum(s[0]=='dot' for p in plan for s in p); overhead=sum(s[5] for p in plan for s in p)+lift*(len(plan)-1)+(7-dotc if plan[-1][-1][0]=='dot' else 0)
    tot=sum(s[4] for p in plan for s in p); t=t0; tm={}; dots=[]
    for p in plan:
        L=sum(s[4] for s in p); TL=(T-overhead)*L/tot; done=0; gap=0
        for kind,k,ix,j,l,cost in p:
            if kind=='dot': dots.append((ix,t+gap+TL*ease_inv(done/L))); gap+=cost; continue
            gap+=cost; tm.setdefault(k,(ix,{}))[1][j]=[(t+gap+TL*ease_inv(min(1,(done+l*q)/L)),[round(100*q,2)]) for q in(0,.25,.5,.75,1)]; done+=l
        t+=TL+gap+lift
    last=max(x[1][j][-1][0] for x in tm.values() for j in x[1]); assert last<=end+.01,(name,last,end)
    for k,(ix,ts) in tm.items():
        st,nib=strokes(k); ip=int(ts[0][0][0]); fin=end if not RAW else out
        if not RAW: fin=min(end,int(np.ceil(max(x[-1][0] for x in ts.values())))+1)
        g=[{'ty':'gr','nm':f'pen {j+1}','it':[{'ty':'sh','nm':'centreline','ks':static(shape(v,OFF[w],False))},{'ty':'tm','nm':'write','s':static(0),'e':keys(ts[j]),'o':static(0),'m':1},{'ty':'st','nm':'nib','c':static([1,1,1,1]),'o':static(100) if j==0 else keys([(t0,[0]),(ts[j][0][0],[100])],True),'w':static(round(nib*z,2)),'lc':2,'lj':2},tr()]} for j,v in enumerate(st)]
        i=layer(f'{name} {k} pen',g,ip,fin,td=1); layer(f'{name} {k} writing',[fill(w,ix)],ip,fin,tt=1,tp=i)
        if fin<end: layer(f'{name} {k} done',[fill(w,ix)],fin,end)
    for ix,td in dots:
        f=flat(C[w,ix[0]]); c=(f.min(0)+f.max(0))/2+OFF[w]
        layer(f'{name} dot',[fill(w,ix,tr(c,keys([(td,[0,0],(.2,.6,.4,1)),(td+4,[116,116],(.4,0,.5,1)),(td+7,[100,100])])))],int(td),out if RAW else end)
    if not RAW: layer(name,[fill(w,range(len(D[w])))],end,out,o=keys([(out-FADE,[100],(.4,0,.6,1)),(out,[0])]))   # whole logo as one shape: rests, then clears
    markers.append({'cm':name[2:],'tm':t0,'dr':out-t0}); print(f'{name}: writes {t0/60:.0f}s-{end/60:.0f}s (last ink {max([last]+[d[1]+7 for d in dots])/60:.2f}s), rests to {out/60:.0f}s'); t0=out
fn='raw.json' if RAW else 'game-names.json'
json.dump({'v':'5.7.0','fr':FPS,'ip':0,'op':t0,'w':W,'h':H,'nm':'Game names write-on','ddd':0,'assets':[],'layers':layers,'markers':markers},open(fn,'w'),separators=(',',':'))
print(W,H,len(layers),'layers',os.path.getsize(fn)//1024,'KB')
