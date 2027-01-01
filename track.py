"""Circuit plans in world units. The sample order defines which deck the car occupies."""
from math import *
import json
W,L=4608,8192
# Absolute bearings, nominal cable radii, straights between arcs.
SPECS=[
([43,-43,0],[635,810,635],[1200,1200]),
([-52,0,52,0],[695,560,560,695],[872,1160,872]),
([35,-52,52,-35,0],[590,555,675,555,590],[760,565,565,760]),
([-65,65,0],[710,860,710],[940,940]),
([32,68,-68,-32,0],[606,565,736,565,606],[675,625,625,675]),
([-47,47,-47,47,0],[575,608,552,608,575],[681,540,540,681]),
([84,-84,0],[705,755,705],[680,680]),
([-41,-74,0,74,41,0],[580,535,610,610,535,580],[470,490,850,490,470]),
# Long single-pull crossings. Continue the heading through the wrap at 180 degrees.
([-275,-360,-411,-360],[663,580,687,687],[1310,1190,None]),
([249,360,420,360],[610,555,625,625],[1520,1460,None])]
START=[1310,1180,1210,1820,1220,1120,2650,1170,2330,2660]
N=len(SPECS)
H=N*L
EASE=110.
def module(idx):
    pts=[]; turns=[]
    headings,radii,gaps=SPECS[idx]
    headings=list(map(radians,headings))
    x,y,a=480.,0.,0.
    distance=0.
    def straight(d):
        nonlocal x,y,distance
        n=max(1,ceil(d/6))
        for _ in range(n):
            pts.append((x,y,a))
            x+=d/n*sin(a);y+=d/n*cos(a)
        distance+=d
    def arc(out,r):
        nonlocal x,y,a,distance
        side=1 if out>a else -1
        angle=abs(out-a)
        tr=min(EASE,angle*r*.26)
        length=angle*r+tr
        n=2*ceil(length/9);h=length/n
        start=y;ia=a;sx=x; first=len(pts)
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
        turns.append({k:round(v,5) for k,v in dict(x=cx,y=ay,hy=cy,ax=ax,side=side,radius=r,start=start,sx=sx,end=y,ex=x,inc=ia,out=out,first=first,last=len(pts),entry=distance,exit=distance+length).items()})
        distance+=length
    straight(START[idx])
    for i,(angle,r) in enumerate(zip(headings,radii)):
        arc(angle,r)
        if i<len(gaps):
            length=gaps[i]
            if length is None:
                # The closing sweep mirrors the preceding curve.
                length=(480-x-(x-turns[-1]['sx']))/sin(a)
            straight(length)
    assert abs(x-480)<.04 and y<L-465,(idx,x,y)
    straight(L-y)
    return pts,turns

def crossing(idx,t):
    # Centre x, y and yaw of the upper road. Only the first traversal is beneath.
    if idx in [8,9]:
        h=t[0]['out']
        d=(480.-t[0]['ex'])/sin(h)
        return dict(x=480,y=round(t[0]['end']+d*cos(h),4),angle=h,half=179,deck=1)
    if idx==3:return dict(x=480,y=994.,angle=radians(69),half=169,deck=-1)
    return {}
def route():
    pp=[];tt=[];bb=[]
    for i in range(N):
        p,t=module(i)
        tt.extend([dict(s,**{k:s[k]+i*L for k in ('start','end','y','hy')},first=s['first']+len(pp),last=s['last']+len(pp),region=i) for s in t])
        pp.extend([(x,y+i*L,a) for x,y,a in p])
        bb.append(dict(x=480,y=L*i))
    return pp,tt,bb
if __name__=='__main__':
    modules=[]
    for i in range(N):
        p,t=module(i)
        print(i,round(min(v[0] for v in p)),round(max(v[0] for v in p)),round(t[-1]['end']),"tail",round(L-t[-1]["end"]),[(round(s['x']),round(s['hy'])) for s in t],crossing(i,t))
        modules.append(dict(center=round((min(q[0] for q in p)+max(q[0] for q in p))*.5,2),road=[[round(x,3),round(y,3)] for x,y,a in p],turns=t,crossing=crossing(i,t)))
    json.dump(modules,open("DriftRush/route.json","w"),separators=(',',':'))
