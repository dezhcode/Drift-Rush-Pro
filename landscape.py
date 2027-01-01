import sys,os
sys.path.insert(0,os.getcwd())
from common import *
from track import *
from mathutils.kdtree import KDTree
import bmesh
random.seed(21)
points,turns,bridges=route()
bridges+=[dict(x=480,y=H)]
pts=points
def arc_points(t,extra=0):
    return pts[t['first']-extra:t['last']+extra+1]
centers=[]
for idx in range(N):
    pp,_=module(idx)
    centers.append((max(q[0] for q in pp)+min(q[0] for q in pp))*.5)
sun=light(2.61);sun.data.angle=radians(10);sky.inputs[1].default_value=.40
# World-space materials with broad and fine detail
def surface(name,col1,col2,scale,detail=2,rough=.65):
    idx=mat(name,col1,rough,0,.065)
    tr=mats[idx].node_tree
    def N(typ,*a):
        o=tr.nodes.new('ShaderNode'+typ)
        for i,v in enumerate(a):
            if v==None:continue
            if isinstance(v,bpy.types.NodeSocket):tr.links.new(v,o.inputs[i])
            else:o.inputs[i].default_value=v
        return o
    def op(code,a,b=0):
        o=N('Math',a,b);o.operation=code;return o.outputs[0]
    def noise(s,b=1):
        o=N('TexNoise',pos);o.inputs['Scale'].default_value=s;o.inputs['Detail'].default_value=b;return o.outputs[0]
    pos=N('NewGeometry').outputs['Position']
    xx,yy,_=N('SeparateXYZ',pos).outputs
    p=tr.nodes.get('Principled BSDF')
    f=noise(scale,detail)
    if name=='Fairway':
        angle=op('ADD',yy,op('MULTIPLY',xx,-.69))
        stripes=op('GREATER_THAN',op('SINE',op('MULTIPLY',angle,2*pi/204.8)),0)
        f=op('ADD',op('MULTIPLY',f,1.08),op('MULTIPLY',stripes,.175))
        f=op('ADD',f,op('MULTIPLY',noise(.008,2),.42))
        f=op('SUBTRACT',f,.39)
    if name=='Glacier':
        f=op('ADD',op('MULTIPLY',f,1.58),op('MULTIPLY',noise(.013,3),1.12))
        f=op('SUBTRACT',f,.93)
        ripplepos=N('CombineXYZ',op('MULTIPLY',xx,.42),op('ADD',yy,op('MULTIPLY',xx,.23)),op('MULTIPLY',noise(.03,3),28)).outputs[0]
        caps=N('TexNoise',ripplepos)
        caps.inputs['Scale'].default_value=.103
        caps.inputs['Detail'].default_value=3
        f=op('ADD',f,op('MULTIPLY',op('MAXIMUM',op('SUBTRACT',caps.outputs[0],.54),0),3.1))
        p.inputs['Coat Weight'].default_value=.22
        p.inputs['Coat Roughness'].default_value=.32
    ramp=N('ValToRGB',f).color_ramp
    ramp.elements[0].color=rgb(col1);ramp.elements[1].color=rgb(col2)
    if name=='Glacier':
        ramp.elements.new(.66).color=rgb('059bab'); ramp.elements.new(.89).color=rgb('4bc2cb')
    tr.links.new(next(n for n in tr.nodes if n.type=='VALTORGB').outputs[0],p.inputs['Base Color'])
    return idx
grounds=[surface('Fairway',lo,hi,.42,2) for lo,hi in [
('5a8618','bdcf41'),('1f5932','83ae46'),('436d14','8aae27'),('b47729','eec457'),('326953','89ad68'),('753d19','d69448'),('829bb5','e5f6ff'),('225030','629650'),('427134','a6bd62'),('87431c','ecaa4a')]]
def region(y):return int(y//L)%N

road=surface('Basalt','232630','6b6d76',.67,1)
sea=surface('Glacier','044c65','c7f7ff',.066,4,.3)
paint=mat('Edge paint','fff4d6')
kerbR=mat('Vermilion','df4133');kerbW=mat('Enamel','fff2d6'); edge=mat('Paver seam','686065')
black=mat('Carbon','20212b'); steel=mat('Zinc','9dabb8',.36,.3);chrome=mat('Chrome','edeff8',.26,.4)
gold=mat('Hazard yellow','ffc533',.45,0,.18,.12);trunk=mat('Cedar','664621')
forests=[]
for palette in ['365910 528209 74a012 99c727 c9eb34','103e29 126039 248247 56aa46 96cf5a','164926 26642a 538716 83ad13 b9d837','862c09 b8430b cd6110 e68f12 ffbb14','0c4440 0a6346 10836c 47a778 9bcc92','672013 9d2411 c83711 e85709 ff920f','24495c 407789 95bdd5 c5ddeb f3fbff','0a322d 0c503e 176f48 319347 73b752','1e481f 285734 4e802f 77a339 acbf43','7e2214 a73713 cf4c18 e97015 fab924']:
    forests.append([mat('Foliage',c,.64,0,.22,.07) for c in palette.split()])
pine=forests[0]
stone=[mat('Granite',c) for c in ('a09a97','b7ada4','c5bcb4','aaa6a8','928e90','d6cebd')]
foam=mat('Foam','caf8ff',.65,0,.1,.25)
petal=[mat('Blossom',c,.55,0,.16,.17) for c in ('ffffff','fdf7ff','ffca11','cb98ff','f998ca')]
# Raised banks and stony shore
def shore(b,x,side):
    return b['y']+side*(253+22*sin(x/51+side)+13*cos(x/35+3)+11*sin(x/17)) - (x-b['x'])*.22
for b in bridges:
    slab(480,b['y'],-33,7800,2250,5,sea)
    for side in (-1,1):
        for x in range(-3552,4620,12):
            xx=x+12;y=shore(b,x,side);yy=shore(b,xx,side)
            A=[(x,y,0),(xx,yy,0),(xx,b['y']+side*(L/2),0),(x,b['y']+side*(L/2),0)]
            if region(b['y']+side*200)==6 and side==1:
                yy0=b['y']
                def rim(x,bank):
                    return yy0+1530+bank*523+102*sin(x/391)+37*cos(x/112)+15*cos(x/39+bank)+12*cos(x/21)
                lo,hi=rim(x,-1),rim(x,1)
                lo2,hi2=rim(xx,-1),rim(xx,1)
                face([A[0],A[1],(xx,lo2,0),(x,lo,0)],grounds[6])
                face([(x,hi,0),(xx,hi2,0),A[2],A[3]],grounds[6])
                for a,c,sgn in [(lo,lo2,1),(hi,hi2,-1)]:
                    for m,(v,z) in enumerate([(30,-44),(63,-103),(93,-182),(156,-258)]):
                        if m==0:last=((x,a,0),(xx,c,0))
                        now=((x,a+v*sgn+sin(x/20+m)*12,z),(xx,c+v*sgn+sin(xx/20+m)*12,z))
                        face([last[0],last[1],now[1],now[0]][::sgn],stone[(m+int((x+4200)/96))%5])
                        last=now
            else:
                face(A[::side],grounds[region(b["y"]+side*200)])
            face([(x,y,0),(x,y-side*31,-35),(xx,yy-side*31,-35),(xx,yy,0)][::side],stone[4])
slab(480,L*6+1610,-235,7800,1980,8,sea)
mesh('01 | Embankments and alpine rivers')
# Offset road ribbons with sloping edges
def at(p,u=0,z=6,f=0):
    x,y,a=p
    return (x+u*1.155*cos(a)+f*sin(a),y-u*1.155*sin(a)+f*cos(a),z)
for l,r,z,zt,m in [(-133,133,6,6,road),(-139,-133,6.6,6.6,paint),(133,139,6.6,6.6,paint),(-141,-139,-6,6,edge),(139,141,6,-6,edge),(-139,139,4,4,road)]:
    for p,q in zip(pts,pts[1:]+[(480,H,0)]):face([at(p,l,z),at(p,r,zt),at(q,r,zt),at(q,l,z)],m)
mesh('02 | Fine asphalt and continuous pinstripe')
for t in turns:
    d=t['side'];choices=arc_points(t)
    for s in [d,-d]:
        strip=choices if s==d else choices[len(choices)//5:len(choices)*4//5]
        start=strip[0]; acc=0; idx=0
        for p,q in zip(strip,strip[1:]):
            length=math.dist(at(p,s*127),at(q,s*127))
            if acc+length>=55:idx+=1;acc=0
            acc+=length
            m=kerbR if idx%2==0 else kerbW
            if acc==length and p!=start:m=kerbW if idx%2 else kerbR
            for u,v,h,g in [(118,121,6.8,9),(121,139,9,10),(139,141,10,3)]:
                face([at(p,s*u,h),at(p,s*v,g),at(q,s*v,g),at(q,s*u,h)][::s],m)
mesh('03 | Hand-set apex kerbs')
def fence(p,q,s,hazard=False):
    ax,ay,_=at(p,s*151);bx,by,_=at(q,s*151);a=atan2(by-ay,bx-ax)
    x,y=(ax+bx)/2,(ay+by)/2;length=hypot(bx-ax,by-ay)
    slab(x,y,5,length+5,10,23,steel,a)
    slab(x,y,25,length+6,12,4,chrome,a)
    slab(x,y,13,length+5,13,6,steel,a)
    if hazard:cyl(ax,ay,1,9,30,steel,10);cyl(ax,ay,31,6,1,chrome,10)
for b in bridges:
    x,y=b['x'],b['y']
    slab(x,y,-4,345,845,9,edge)
    for s in [-1,1]:
        for j in range(10):fence((x,y-415+j*83,0),(x,y-332+j*83,0),s,True)
        for side in [-1,1]:
            xx=x+s*174;yy=y+side*423
            slab(xx,yy,0,29,60,30,black)
            for k in range(-1,2):
                Y=yy+15*k
                face([(xx-14,Y-10*s-4,31),(xx+14,Y+10*s-4,31),(xx+14,Y+10*s+4,31),(xx-14,Y-10*s+4,31)],gold)
def sign(p,s):
    x,y,_=at(p,s*193);a=-p[2]*.74
    def tx(i,j,k):return (x+i*cos(a)-j*sin(a),y+i*sin(a)+j*cos(a),k)
    for i in [-37,37]:
        px,py,_=tx(i,0,0);cyl(px,py,0,4,55,steel,10)
    slab(x,y,36,117,47,22,steel,a)
    slab(x,y,35,113,48,25,black,a)
    for c in [-32,0,32]:
        for j in [-1,1]:
            face([tx(c-s*i,j*v,h) for i,v,h in [(-13,18,61),(3,18,61),(16,0,61),(0,0,61)]][::s*j],gold)
used_signs=[]
for k,t in enumerate(turns):
    s=-t['side']
    arc=arc_points(t)
    mid=len(arc)//2
    group=arc[max(0,mid-38):mid-8]
    if len(group)<4:continue
    for i,(p,q) in enumerate(zip(group,group[1:])):
        for u,v,h,g,m in [(144,145,5,21,steel),(145,148,21,24,chrome),(148,156,24,24,steel),(156,157,24,6,edge)]:
            face([at(p,s*u,h),at(p,s*v,g),at(q,s*v,g),at(q,s*u,h)][::s],m)
        if i%12==0:
            x,y,z=at(p,s*151)
            cyl(x,y,1,9,26,steel);cyl(x,y,27,6,1,chrome)
    sign(group[int(len(group)*.45)],s)
    xx,yy,_=at(group[int(len(group)*.45)],s*193);used_signs.append((xx,yy,74))
mesh('04 | Bridge rails and hazard chevrons')
# Club circuit with staggered grid positions, runoff, camera-side grandstands
accent=[mat('Circuit enamel',v,.53,0,.13,.09) for v in ['03c2c2','00b0f3','ed3630','098baa','fe4836','1260c5','ff4d24','ffb711','e7861e','14858a']]
dark=mat('Fence graphite','122031')
blue=mat('Race navy','173450')
wear=surface('Rubbered in','1d2027','5a5a64',.57,2)
seat=[mat('Spectator',v) for v in ['ff353c','edaa04','137abf','fcfaf7','45d9ca','314964','fb5b22','fef4d4']]
skin=[mat('Cap',v) for v in ['a96339','dfa570','75422c','252134','e6bd91','fffbee','cb2118']]
def strip(p,q,s,i,j,z,m):
    face([at(p,s*i,z),at(p,s*j,z),at(q,s*j,z),at(q,s*i,z)][::s],m)
for k,t in enumerate(turns):
    group=arc_points(t,9)
    s=-t['side']
    for i,(p,q) in enumerate(zip(group,group[1:])):
        u=i/(len(group)-1)
        w=sin(pi*u)**.77
        c=accent[region(t['y'])]
        strip(p,q,s,139,143+51*w,3.8,c)
        strip(p,q,s,143+51*w,146+51*w,4.2,paint)
        if i%10<3 and .12<u<.9:
            face([at(p,s*150,4.7),at(p,s*(141+48*w),4.7,14*s),at(q,s*(141+48*w),4.7,14*s),at(q,s*150,4.7)][::s],paint)
        # rubber arcs of other competitors
        if .09<u<.91:
            offset=34*sin(pi*u)**2
            for b in (-1,1):
                a=b*27+offset
                v=b*27+34*sin(pi*(u+1/(len(group)-1)))**2
                width=4*min(1,w*1.3)*(.85+.15*cos(i*.36))
                face([at(p,-s*(a-width),6.12),at(p,-s*(a+width),6.12),at(q,-s*(v+width),6.12),at(q,-s*(v-width),6.12)][::-s],wear)
    # tyre stacks along the bend
    last=None
    for p in group[len(group)//2+8:len(group)//2+37]:
        x,y,_=at(p,s*207)
        if last and hypot(x-last[0],y-last[1])<26:continue
        last=(x,y)
        used_signs.append((x,y,20))
        for z in [1,12]:
            cyl(x,y,z,14,10.6,black if z==1 else dark,12)
        cyl(x,y,22.7,14,10,kerbR if int(y//80)%2 else kerbW,12)
        cyl(x,y,32.8,7,.6,black,12)
mesh('05 | Runoff paint and tyre walls')
for b in bridges:
    cx,cy=b['x'],b['y']
    for s in [-1,1]:
        for j in range(3):
            y=cy+477-j*246+(s-1)*49
            x=cx+s*71
            slab(x,y,6.18,102,4,.2,paint)
            for i in [-1,1]:slab(x+i*49,y-19,6.18,4,36,.2,paint)
        x=cx+s*290
        # segmented pontoons, bleachers step back away from the track
        slab(x,cy,-51,170,645,58,dark)
        for i in range(-3,4):
            xx=cx+s*199
            yy=cy+98*i
            cyl(xx,yy,6,3,33,steel,8)
            slab(xx,yy,39,4,98,4,chrome)
            slab(xx,yy,11,7,97,16,kerbR if i%2 else kerbW)
            if i%2:
                xx=cx+s*376
                cyl(xx,yy,2,4,115,chrome,10)
                for k in range(4):
                    flag=[(xx+s*(k+l)*16,yy+dy+5*sin((k+l)*1.6),117-3*(k+l)) for l,dy in [(0,0),(1,0),(1,37),(0,37)]]
                    face(flag[::s],gold if k==1 else blue)
        for xx in range(240,402,76):
            for i in [-1,1]:used_signs.append((cx+s*xx,(cy+i*280)%H,88))
mesh('06 | Riverside bleachers, signal flags and grid boxes')

# Sculpt pointed fir boughs, star-shaped with upward folds
def fir(x,y,r):
    pine=forests[region(y)]
    if region(y) in (1,3,5,7,9) and U(0,1)<.64:
        cyl(x,y,0,r*.17,1.6*r,trunk,8)
        shade=forests[3] if region(y)==5 and ri(0,2)==0 else pine
        for j in range(6):
            ang=j*2*pi/5
            l=r*.54 if j<5 else 0
            rad=r*U(.45,.63) if j<5 else r*.67
            ux=x+l*cos(ang);uy=y+l*sin(ang)
            z=r*(U(.95,1.3) if j<5 else 1.63)
            ps=[(ux+i*rad,uy+k*rad,z+v*rad) for i,k,v in ico]
            col=shade[ri(0,3) if j<5 else 4]
            for inds in idxs:face([ps[v] for v in reversed(inds)],col)
        return
    h=r*3.02
    cyl(x,y,0,r*.145,h*.65,trunk,9)
    for i,(w,z,ht) in enumerate([(1,.105,.43),(.90,.268,.40),(.76,.42,.39),(.58,.58,.34),(.40,.74,.29)]):
        n=ri(8,11);a=U(0,pi)
        A=[];B=[];C=[]
        for j in range(n*2):
            th=a+pi*j/n; l=U(.87,1.08) if j%2==0 else .60
            def pos(b,k):return (x+r*w*b*cos(th),y+r*w*b*sin(th),h*(z+k))
            A.append(pos(l, U(-.02,.02) if j%2==0 else .09))
            B.append(pos(l*.67,.15 if j%2==0 else .165))
            C.append(pos(.035,ht))
        m=pine[i]
        for j in range(2*n):
            face([A[j-1],A[j],B[j],B[j-1]],m)
            face([B[j-1],B[j],C[j],C[j-1]],m)
        face(C,m)
bm=bmesh.new();bmesh.ops.create_icosphere(bm,subdivisions=1,radius=1)
bm.verts.ensure_lookup_table()
ico=[tuple(v.co) for v in bm.verts];idxs=[[v.index for v in f.verts] for f in bm.faces]
bm.free()
def rock(x,y,r,z=0):
    a=U(0,6);h=U(.56,1.25);wx=U(.68,1.1);wy=U(.78,1.18)
    ps=[]
    for i,j,k in ico:
        i*=wx;j*=wy
        ps.append((x+(i*cos(a)+j*sin(a))*r,y+(-i*sin(a)+j*cos(a))*r,z+(h*k+U(-.10,.10))*r))
    col=pick(stone[:5])
    for inds in idxs:face([ps[v] for v in reversed(inds)],col)
def flowers(x,y,r):
    m=pick(petal)
    for i in range(ri(3,5)):
        a=U(0,pi*2);t=U(0,r);xx=x+t*cos(a);yy=y+t*sin(a)
        h=U(8,22)
        cyl(xx,yy,0,1.5,h,pine[1],5)
        for j in range(5):
            phi=2*pi*j/5
            l=U(3,5)
            A=ring(xx+l*cos(phi),yy+l*sin(phi),3.25,h,5)
            for k in range(5):face([A[k-1],A[k],(xx+l*cos(phi),yy+l*sin(phi),h+2.8)],m)
        cyl(xx,yy,h,2.1,2.3,gold,6)
tree=KDTree(len(points)); 
for i,(x,y,a) in enumerate(points):tree.insert((x,y,0),i)
tree.balance()
busy=used_signs+[(p['x'],p['hy'],93) for p in turns]
for b in bridges:
    for s in [-1,1]:
        for x in range(-1530,2520,38):
            xx=x+U(-14,14);yy=shore(b,xx,s)+s*U(-19,13)
            if abs(x-b['x'])<218:continue
            r=U(15,54)
            busy.append((xx,yy%H,r))
            rock(xx,yy,r,-12)
            if yy<0:rock(xx,yy+H,r,-12)
            for it in range(4):
                xx2=xx+U(-18,18);yy2=yy-s*U(10,52)
                rock(xx2,yy2,U(6,23),-23)
        for _ in range(17):
            xx=U(-1200,2010); yy=b['y']+s*U(-144,148)-(xx-b['x'])*.22
            if abs(xx-b['x'])<211 or abs(yy-b['y'])<95:continue
            r=U(12,46);rock(xx,yy,r,-32)
            if yy<0:rock(xx,yy+H,r,-32)
            for i in range(12):
                a=U(0,6.28);l=U(.62,1.26)*r
                slab(xx+l*cos(a),yy+l*sin(a),-27,U(2,19),U(1,3),.2,foam,U(-.44,.2))
mesh('05 | Faceted river stones')
# Broken ledges, falls and granite pillars beneath a long suspension viaduct.
for s in [-1,1]:
    for j in range(156):
        x=-2390+39*j+U(-18,18)
        r=U(35,112)
        if abs(x-480)<210+r:continue
        y=6*L+1530+s*523+102*sin(x/391)+37*cos(x/112)
        rock(x,y,r,-19)
        rock(x+16,y-90*s,.87*r,-132)
        rock(x+31,y-173*s,.55*r,-213)
        for k in range(6):
            slab(x+U(-77,77),y-s*U(169,225),-225,U(13,57),U(1,4),.15,foam,U(-.21,.2))
        if j%2==0:fir(x,y+s*U(88,131),U(39,70))
mesh('07 | Gorge ridge')
from structures import build
crossings={idx:crossing(idx,module(idx)[1]) for idx in [3,8,9]}
build(L,crossings,road,steel,chrome,edge,black,gold,paint,kerbR,fence,stone)

# Reserve pit service strip and tunnel walls on long exits.
for idx in range(N):
    _,tt=module(idx)
    for y in range(int(tt[-1]['end'])+190,L-400,80):
        for x in ([230,130] if idx in [0,2,4,7,8,9] else [260,700]):
            busy.append((x,idx*L+y,104))
from collections import defaultdict
grid=defaultdict(list)
def protected(x,y,r):
    local=y%L
    reg=region(y)
    if reg==6 and 820-r<local<2230+r:return True
    if reg in [3,8,9]:
        spec=crossings[reg]
        d=abs((x-480)*cos(spec['angle'])-(local-spec['y'])*sin(spec['angle']))
        if d<r+210 and (reg==3 or abs(x-480)<610):return True
    return False
def cell(x,y):return int(x//240),int(y//240)
for u,v,b in busy:grid[cell(u,v)].append((u,v,b))
def overlaps(x,y,r):
    a,d=cell(x,y)
    for ix in range(a-1,a+2):
        for iy in range(d-1,d+2):
            for u,v,b in grid[ix,iy]:
                if (u-x)**2+(v-y)**2<(.93*r+b)**2:return True
    return False
for kind,size,count,minsep in [(fir,(52,108),3400,185),(fir,(33,74),2300,183),(rock,(20,54),1280,179),(fir,(20,50),1430,184),(rock,(8,29),1130,176),(flowers,(15,30),1360,172)]:
    for _ in range(count*6):
        y=U(0,H);x=centers[region(y)]+U(-2280,2280);r=U(*size)
        if kind==fir and region(y)==0 and U(0,1)<.43:continue
        if not minsep+r+14<tree.find((x,y,0))[2]<1050:continue
        if any(shore(b,x,-1)-r<y<shore(b,x,1)+r for b in bridges):continue
        if overlaps(x,y,r) or protected(x,y,r):continue
        grid[cell(x,y)].append((x,y,r*.89))
        state=random.getstate()
        kind(x,y,r)
        if y>H-1600:random.setstate(state);kind(x,y-H,r)
        if y<1330:random.setstate(state);kind(x,y+H,r)
    mesh('06 | '+kind.__name__)
# Talus and broken rock shelves above the forest switchbacks.
for idx in [2,4,6,7,8,9]:
    path,_=module(idx)
    for q in range(14):
        p=path[int((.15+.59*q/14)*len(path))]
        x,y,a=p
        y+=idx*L
        s=(-1 if idx in (2,4) else 1)*(-1 if q%4==0 else 1)
        x+=s*U(405,640)*cos(a)
        y-=s*500*sin(a)
        if tree.find((x,y,0))[2]<415:continue
        for j in range(12):
            px=x+U(-147,147);py=y+U(-179,179)
            d=tree.find((px,py,0))[2]
            if d<327 or protected(px,py,190) or any(hypot(px-r['x'],py-r['hy'])<294 for r in turns if r['region']==idx):continue
            r=min(d-218,U(85,215))
            rock(px,py,r,r*.13)
mesh('07 | Granite ridge')
from surfaces import enhance
enhance(sc,mats,road,grounds,stone,sea,sun,sky,int(os.environ.get('PASS','5')))
# Trim at Y=-156 on a straight, in the same scene as the repeated last bridge
tilt=22
for obj in list(sc.objects):
    if obj.type=='MESH':obj.scale.y=1/cos(radians(tilt))
cam=camera(tilt)
def frame(y,h,scale):
    cam.location=(centers[region(y)],y/cos(radians(tilt))-4500*sin(radians(tilt)),4500*cos(radians(tilt)))
    cam.data.ortho_scale=max(W,h)
    sc.render.resolution_x=int(W*scale);sc.render.resolution_y=int(h*scale)
frame(414,1706,1)
if 'test' in sys.argv:
    sc.cycles.samples=4
    frame(414,1706,.75)
    shoot('work/tarmac')
    frame(3220,1706,.65);shoot('work/bridge')
else:
    sc.render.filepath='//Valley.png'
    frame(L/2,L,.4375)
    save("ForestCircuit")
    sc.cycles.samples=4
    sc.render.image_settings.file_format='PNG';sc.render.image_settings.color_mode='RGB'
    sc.render.use_persistent_data=True
    for i in ([8,3,9] if "flyovers" in sys.argv else [8,6,3,9,0,1,2,4,5,7]):
        frame(L*i+L/2,L,.4375)
        shoot('DriftRush/art/valley'+str(i))
