"""Rebuild trackside props with blender -b -t 6 -P trackside.py from the source root."""
import sys, os
sys.path.insert(0,os.getcwd())
from common import *
random.seed(7781)
sc.cycles.samples=16
sc.cycles.max_bounces=3
sc.render.filter_size=1.35
sun=light(3.55)
sun.data.color=(1,.84,.64)
sky.inputs[1].default_value=.48
cam=camera(22)
def render(key,x,y,w,h,ss=2):
    cam.location=(x,y/cos(radians(22))-1400*sin(radians(22)),1400*cos(radians(22)))
    cam.data.ortho_scale=max(w,h)
    sc.render.resolution_x=int(w*ss)
    sc.render.resolution_y=int(h*ss)
    shoot('DriftRush/art/'+key)
def palette(name,colors,**params):
    return [mat(name,c,**params) for c in colors.split()]
tar,tyre,ink,navy,seat,jeans=palette('Industrial paint','15191f 282b31 172131 203548 405878 2f4861')
steel,foil,pewter=palette('Galvanised','87919b e2e5df 494f57',rough=.38,metal=.42)
white,ivory,red,orange,yellow=palette('Race enamel','fffef6 f4eacf de3526 f47024 ffbd12',rough=.44,emit=.06)
rust,grit,asphalt=palette('Footing','895731 907f6f 424447')
def ball(x,y,z,rx,ry,rz,m,n=10):
    last=None
    for a in [-88,-46,-6,32,62,88]:
        c=cos(radians(a))
        row=[(x+rx*c*cos(2*pi*i/n),y+ry*c*sin(2*pi*i/n),z+rz*sin(radians(a))) for i in range(n)]
        if last:connect(last,row,m)
        last=row
def rod(a,b,r,m,n=8):
    u=Vector(b)-Vector(a)
    x=u.orthogonal().normalized()*r
    y=u.normalized().cross(x)
    rows=[[Vector(p)+x*cos(2*pi*i/n)+y*sin(2*pi*i/n) for i in range(n)] for p in (a,b)]
    connect(*rows,m);face(rows[1],m)
def panel(x,y,z,w,h,d,m,cut=2):
    outline=[(x+i*(w/2-a),y+j*(h/2-b)) for i,j,a,b in [(-1,-1,cut,0),(1,-1,cut,0),(1,-1,0,cut),(1,1,0,cut),(1,1,cut,0),(-1,1,cut,0),(-1,1,0,cut),(-1,-1,0,cut)]]
    top=[(i,j,z+d) for i,j in outline]
    connect([(i,j,z) for i,j in outline],top,m);face(top,m)
def tilt_plate(x,y,z,tilt,o):
    o.rotation_euler.x=radians(tilt)
    o.location=(x,y,z)
def lettering(label,x,y,z,tilt,size,material):
    t=bpy.data.curves.new('Distance '+label,'FONT')
    t.body=label;t.font=font;t.align_x='CENTER';t.align_y='CENTER'
    t.size=size;t.extrude=.11;t.offset=0.0;t.materials.append(mats[material])
    o=bpy.data.objects.new('Enamel numbers',t);sc.collection.objects.link(o)
    tilt_plate(x,y,z,tilt,o)
    o.scale.x=.96
font=bpy.data.fonts.load(os.path.abspath('DriftRush/type/Inter-Bold.ttf'));font.pack()
# Raked boards on two zinc stakes bolted to ballast blocks.
for k in range(3):
    X=k*300;accent=[yellow,ivory,ivory][k]
    for s in (-1,1):
        x=X+s*28
        panel(x,-27,.2,21,25,4,tar)
        panel(x,-27,4.2,18,21,3,grit)
        slab(x,-27,7.3,11,19,1.3,pewter)
        for t in [-1,1]:cyl(x,-27+t*7,8.6,1.7,1.2,foil,6)
        slab(x,-27,8.6,6,6,15,steel)
        slab(x-2,-30.2,8.6,1,1,15,foil)
        rod((x,-27,21),(x,-17,27),3.2,steel)
        rod((x,-26,10),(x,0,33),2.3,steel)
    mesh('Weighted feet and angle braces')
    panel(0,0,-6,86,57,6,pewter,5)
    panel(0,0,0,86,57,1.2,foil,5)
    panel(0,0,1.2,84,55,1.1,ink,5)
    panel(0,0,2.3,77,47,.6,accent,3)
    for s in [-1,1]:
        for t in [-1,1]:
            cyl(34*s,t*18,3,1.72,.5,pewter,8)
            cyl(34*s,t*18,3.55,1.,.34,foil,6)
        slab(s*29,-25.5,2.4,11,2,.4,orange)
    for i in range(72):
        x=U(-35,35);y=pick([-1,1])*U(19,23)
        slab(x,y,3,U(.18,1.25),U(.17,.8),.07,pick([grit,white]),U(-1,1))
    tilt_plate(X,-2,40,33,mesh('Folded rim and enamel'))
    lettering(str(10*(k+1)),X,-3.9,43.2,33,56,ink)
    # A finite transparent shadow catcher lets dirt, snow and grass show through.
    slab(X,0,0,218,206,.08,ivory)
    mesh('Ballast contact').is_shadow_catcher=True
    render('brake_'+str((k+1)*10),X+20,0,144,116,3)
# Grandstands have four stepped banks of individual seats and a centre aisle.
jackets=palette('Windbreaker','c0472c d53122 99552e f29b22 ecb63c d8d6bf 234960 376385 157e88 4b615c a72e33 faf1dd d7a13c 292e42')
hair=palette('Hair','241917 563021 8c5a35 ddab60 322524')
skin=palette('Skin','b56a42 d09b75 f5be8e 955335 814329')
def spectator(x,y,z,s):
    a=pick(skin);j=pick(jackets);h=pick(hair)
    x+=U(-2,2);y+=U(-2.2,2.2)
    for t in (-1,1):
        ball(x-s*6,y+t*4,z+3,8,3.7,4,jeans,7)
        ball(x-s*14,y+t*4,z+1,4,3.1,2.7,pick([tyre,ivory]),7)
    length=U(12,17)
    ball(x,y,z+length*.59,7.7,10.2,length*.67,j)
    head=x-s*U(1,4);hy=y+U(-1.6,1.6);hz=z+length+5
    ball(head,hy,hz,5.9,5.65,6,a)
    cap=ri(0,10)<5
    crown=pick([red,white,yellow,navy,orange,seat]) if cap else h
    ball(head+.75*s,hy,hz+2.6,6.,6.,4.7,crown)
    if cap:
        ball(head-s*5.4,hy,hz+3.,5,5,1.2,crown)
        cyl(head,hy,hz+7,1,.6,white,6)
    for t in (-1,1):
        wave=ri(0,8)<3
        elbow=(x-s*U(2,7),y+t*10,z+(length+3 if wave else 6))
        hand=(x-s*U(9,15),y+t*(U(8,13) if wave else 6),z+(U(22,31) if wave else U(6,11)))
        rod((x,y+t*6,z+length*.79),elbow,3.6,j)
        rod(elbow,hand,2.5,j if ri(0,3) else a)
        ball(*hand,2.6,2.4,2.8,a,7)
for s in [-1,1]:
    X=1600+s*287
    def xx(r):return X+s*(r-287)
    slab(X,0,0,196,698,7,tar)
    for row in range(5):
        d=211+row*37
        z=12+row*7
        slab(xx(d),0,6,37,684,z-6,pewter)
        for t in [-1,1]:
            slab(xx(d),t*183,z,36,305,2,navy)
            slab(xx(d),t*338,z,37,7,6,ivory)
            for k in range(10):
                y=t*(48+k*29)
                slab(xx(d),y,z+2,26,26,3,seat)
                slab(xx(d+11),y,z+4,5,25,11,navy)
                if ri(0,12):spectator(xx(d),y,z+5,s)
        for a in range(3):
            slab(xx(d+12*(a-1)),0,z,12,56,a*2+1,steel)
            slab(xx(d+12*(a-1)-5),0,z+2*a+1,2.3,56,.5,yellow)
        for y in [-330,-28,28,330]:
            rod((xx(d-19),y,z+13),(xx(d+18),y,z+20),1.6,foil)
            cyl(xx(d),y,z,1.6,17,steel,8)
        mesh('Seating tier %d'%row)
    for d,z in [(191,19),(383,51)]:
        slab(xx(d),0,6,9,694,z,pewter)
        slab(xx(d),0,z+6,10,694,2,foil)
        for i in range(-5,6):
            y=i*62
            slab(xx(d),y,z+8,8,59,3,red if i%2 else ivory)
            cyl(xx(d),y+31,z+8,2,12,steel,8)
        slab(xx(d),0,z+20,2.6,687,3,foil)
    mesh('Armco and race rails')
    sc.cycles.samples=6
    render('tribune_'+('east' if s>0 else 'west'),X,10,212,736,2)
# Optical timing gates with protected amber lenses, flanking the painted stripe.
lens=mat('Amber glass','ff9c12',.22,.1,.3,1.2)
core=mat('Filament','fff4c6',emit=2)
for s in [-1,1]:
    X=3000+s*178
    panel(X,0,.2,36,110,8,tar,5)
    panel(X,0,8.2,34,106,5,steel,5)
    panel(X,0,13.2,32,104,8,tyre,4)
    for t in [-1,1]:
        panel(X,t*42,21.2,31,16,2,yellow)
        for a in [-1,1]:cyl(X+a*10,t*42,23.3,2,1.2,pewter,6)
    for i in range(-2,3):
        y=i*16
        cyl(X,y,21.3,7.8,2.6,steel)
        cyl(X,y,24,6.7,1.7,tar)
        ball(X,y,26,5.2,5.2,2.1,lens)
        cyl(X-1,y+1,28,2.5,.4,core)
    # Draped fabric with warp and weft aligned to a metal spar.
    rod((X,0,12),(X+11*s,0,76),2.3,foil)
    rod((X+9*s,0,76),(X+104*s,0,72),2.2,steel)
    ball(X+104*s,0,72,3.5,3.5,3.5,yellow)
    mesh('Timing beacon and spar')
    slab(X+50*s,0,0,235,284,.08,ivory)
    mesh('Gate contact').is_shadow_catcher=True
    key='east' if s>0 else 'west'
    def cloth(i,j):
        u=i/24;v=j/16
        ripple=10*u-1.6*v-phase
        return (X+s*(13+u*87+v*5*sin(5*u-phase)), -v*56+4*sin(8*u-2*v-phase)*v,75-3*u-11*v+sin(ripple)*14*v+3*cos(u*18+v*2-phase)*v)
    for frame in range(8):
        phase=2*pi*frame/8
        for i in range(24):
            for j in range(16):
                p=[cloth(i,j),cloth(i+1,j),cloth(i+1,j+1),cloth(i,j+1)]
                face(p[::-s],(white if (i//4+j//4)%2 else tar))
        for i in range(24):rod(cloth(i,16),cloth(i+1,16),1.28,yellow)
        flag=mesh(key+' fabric %02d'%frame)
        if frame==0:
            flag.visible_camera=False
            sc.cycles.samples=10
            render('beacon_'+key,X+75*s,-26,196,224,2)
            flag.visible_camera=True
        for obj in sc.objects:
            if obj.type=='MESH' and obj!=flag:obj.hide_render=True
        sc.cycles.samples=5
        render('pennant_'+key+str(frame),X+s*57,-5,108,88,1.5)
        for obj in sc.objects:
            if obj.type=='MESH':obj.hide_render=False
        flag.visible_camera=False
        flag.visible_shadow=False
        flag.hide_viewport=(frame!=0)
        flag.hide_render=True
for obj in sc.objects:
    if obj.name.endswith('fabric 00'):
        obj.hide_render=False
        obj.visible_camera=True
        obj.visible_shadow=True
save('Trackside')
