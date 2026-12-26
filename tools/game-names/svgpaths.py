import re,glob,json,sys
import numpy as np
def subs(f):
    r=[]
    for d in re.findall(r' d="([^"]+)"',open(f).read()): r+=['M'+x for x in d.split('M') if x.strip()]
    return r
def pts(d):
    tk=re.findall(r'[A-Za-z]|-?\d*\.?\d+',d);i=0;P=[];sig='';cur=[0,0];c=None
    while i<len(tk):
        if tk[i].isalpha(): c=tk[i];i+=1
        if c in 'Zz': continue
        n={'M':2,'L':2,'H':1,'V':1,'C':6}[c];a=[float(t) for t in tk[i:i+n]];i+=n
        if c=='H':a=[a[0],cur[1]]
        if c=='V':a=[cur[0],a[0]]
        sig+='C' if c=='C' else 'L';cur=a[-2:];P+=[a[j:j+2] for j in range(0,len(a),2)]
        if c=='M':c='L'
    return np.array(P),sig
if __name__=='__main__':
    allc=[];
    for f in sorted(glob.glob('svg/*.svg')):
        for i,d in enumerate(subs(f)): 
            P,s=pts(d); allc.append((f[4:5]+'.'+str(i),P,s,d))
    # similarity classes
    cl=[]
    for n,P,s,d in allc:
        z=P[:,0]+1j*P[:,1]
        for c in cl:
            w=c['z']
            if c['s']!=s: continue
            a=w-w.mean();b=z-z.mean();k=(np.conj(a)@b)/(np.conj(a)@a);res=abs(b-k*a).max()
            if res<1.2: c['m'].append((n,round(abs(k),3),round(np.degrees(np.angle(k)),1),round(res,2)));break
        else: cl.append(dict(s=s,z=z,m=[(n,1,0,0)]))
    for c in cl: print(len(c['s']),c['m'])
