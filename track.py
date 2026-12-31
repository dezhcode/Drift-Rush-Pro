"""One row per forest pass. CSS pixels in the portrait game world, Y forward."""
import math,json
from math import *
W,L=3200,7168
# direction changes in radians (absolute headings), radii and tangent lengths
SPECS=[
([45,-45,0],[410,420,410],[1330,1330]),
([-45,0,45,0],[378,365,365,378],[1090,1310,1090]),
([34,-51,51,-34,0],[369,346,325,346,369],[875,561,561,875]),
([-67.5,67.5,0],[388,390,388],[1210,1210]),
([29,60,-60,-29,0],[362,350,342,350,362],[770,630,630,770]),
([-45,45,-45,45,0],[342,360,342,360,342],[851,735,735,851]),
([90,-90,0],[360,370,360],[790,790]),
([-40,-70,0,70,40,0],[356,330,325,325,330,356],[575,530,950,530,575])]
START=[1170,920,1070,1780,1260,920,2690,1090]
H=len(SPECS)*L
def module(idx):
    pts=[]; turns=[]
    headings,radii,gaps=SPECS[idx]
    headings=list(map(radians,headings))
    x,y,a=480.,0.,0.
    def straight(d):
        nonlocal x,y
        n=max(1,ceil(d/5))
        for _ in range(n):
            pts.append((x,y,a))
            x+=d/n*sin(a);y+=d/n*cos(a)
    def arc(out,r):
        nonlocal x,y,a
        side=1 if out>a else -1
        angle=abs(out-a)
        tr=min(68,angle*r*.31)
        length=angle*r+tr
        n=2*ceil(length/7);h=length/n
        start=y;ia=a;sx=x
        def phi(s):
            if s<tr:return s*s/(2*r*tr)
            if length-s<tr:return angle-(length-s)**2/(2*r*tr)
            return (s-.5*tr)/r
        for i in range(n):
            a=ia+side*phi(i*h)
            pts.append((x,y,a))
            if i==n//2:
                cx=x+side*r*cos(a);cy=y-side*r*sin(a)
                ax=x;ay=y
            amid=ia+side*phi((i+.5)*h)
            x+=sin(amid)*h;y+=cos(amid)*h
        a=out
        turns.append({k:round(v,5) for k,v in dict(x=cx,y=ay,hy=cy,ax=ax,side=side,radius=r,start=start,sx=sx,end=y,ex=x,inc=ia,out=out).items()})
    straight(START[idx])
    for i,(angle,r) in enumerate(zip(headings,radii)):
        arc(angle,r)
        if i<len(gaps):straight(gaps[i])
    assert abs(x-480)<.01 and y<L-465,(idx,x,y)
    straight(L-y)
    return pts,turns
def route():
    pp=[];tt=[];bb=[]
    for i in range(len(SPECS)):
        p,t=module(i)
        pp.extend([(x,y+i*L,a) for x,y,a in p])
        tt.extend([dict(s,**{k:s[k]+i*L for k in ('start','end','y','hy')}) for s in t])
        bb.append(dict(x=480,y=L*i))
    return pp,tt,bb
if __name__=='__main__':
    modules=[]
    for i in range(len(SPECS)):
        p,t=module(i)
        print(i,round(min(v[0] for v in p)),round(max(v[0] for v in p)),round(t[-1]['end']),"tail",round(L-t[-1]["end"]),[(round(s['x']),round(s['hy'])) for s in t])
        modules.append(dict(center=round((min(q[0] for q in p)+max(q[0] for q in p))*.5,2),road=[[round(x,3),round(y,3)] for x,y,a in p],turns=t))
    json.dump(modules,open("DriftRush/route.json","w"),separators=(',',':'))
