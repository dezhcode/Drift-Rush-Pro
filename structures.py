"""Crossovers and canyon structures. Keep the deck surface on its plan projection."""
from common import *
def build(L,crossings,road,steel,chrome,edge,black,gold,paint,red,fence,stone):
    iron=mat('Weathered steel','38475a',.51,.39)
    vermilion=mat('Truss paint','c64325',.46,.13)
    reflector=mat('Cat eyes','ff9226',.4,0,.2,.29)
    def rod(p,q,r,m):
        u=Vector(q)-Vector(p)
        x=u.orthogonal().normalized()*r
        y=u.normalized().cross(x)
        rows=[[Vector(z)+cos(i*pi/4)*x+sin(i*pi/4)*y for i in range(8)] for z in [p,q]]
        connect(*rows,m);face(rows[1],m)
    for idx,desc in crossings.items():
        a=desc['angle']
        d=Vector((sin(a),cos(a),0));n=Vector((cos(a),-sin(a),0))
        c=Vector((480,L*idx+desc['y'],0))
        h=desc['half']
        def at(t,u,z):
            return c+d*t+n*u+Vector((0,-(z-6)*sin(radians(22)),z))
        def box(t,u,z,w,l,th,m):
            p=at(t,u,z+th)
            slab(p.x,p.y,z,l,w,th,m,pi/2-a)
        cross=idx==3
        span=3200 if cross else 476
        Z=150 if cross else 113
        for sign in [-1,1]:
            for pt in range(330,span,530):
                p=at(pt*sign,0,Z-36)
                slab(p.x,p.y,-60,75,h*1.86,Z+25,stone[2],pi/2-a)
                slab(p.x,p.y,Z-44,103,h*1.97,19,iron,pi/2-a)
            box(0,sign*(h-16),Z-31,31,2*span,27,vermilion)
        box(0,0,Z-17,2*h,span*2,16,edge)
        box(0,0,Z-1,2*h-11,span*2,1,road)
        for sign in [-1,1]:
            box(0,sign*(h-22),Z,6,span*2,.3,paint)
            box(0,sign*(h-6),Z,13,span*2,14,steel)
            box(0,sign*(h-6),Z+14,11,span*2,4,chrome)
            for k in range(-span+20,span,62):
                box(k,sign*(h-6),Z+18,11,8,3,iron)
                box(k,sign*(h-6),Z+21,8,4,1,reflector)
            for t in range(-span+67,span,175):
                box(t,0,Z,1.8,h*1.78,.45,black)
        if cross:
            for j in range(-span,span,98):
                box(j,0,Z+.3,5,52,.3,paint)
        else:
            for s in [-1,1]:
                for j in range(3):
                    box(s*(span-43-j*13),0,Z+.5,4,294,.2,steel if j!=1 else gold)
                for q in [-1,1]:
                    box(q*(span-24),s*173,Z+18,19,50,5,black)
                    for i in range(-1,2):
                        box(q*(span-24)+i*14,s*173,Z+23,18,6,.5,gold)
        mesh('02 | High road %02d'%idx)
    # Deep river pass. Red suspension pylons rest on broad stone piers and
    # the main cables fall in a parabola to a shallow central saddle.
    base=6*L+1530
    slab(480,base,-35,365,1550,39,iron)
    for s in [-1,1]:
        x=480+s*197
        for j in range(18):
            fence((480,base-774+86*j,0),(480,base-688+86*j,0),s,True)
        for dy in [-498,498]:
            y=base+dy
            slab(x,y,-271,84,108,271,stone[1])
            slab(x,y,-8,75,92,18,iron)
            slab(x,y,10,46,64,174,vermilion)
            for z in (18,93,163):
                slab(x,y,z,53,70,7,iron)
                slab(x,y,z+7,53,70,2,chrome)
            slab(x,y,184,47,63,4,red)
            for j in [-1,1]:cyl(x,y+21*j,188,6,4,reflector)
        def cable(t):
            z=47+142*(t/498)**2 if abs(t)<=498 else 189-(abs(t)-498)*.48
            return (x,base+t,z)
        for y in range(-780,780,20):
            rod(cable(y),cable(y+20),4,vermilion)
            if y%60==0:
                rod((x,base+y,-12),cable(y),1.85,steel)
                slab(x,base+y,7,19,10,7,iron)
        slab(x,base,-23,14,1580,31,vermilion)
        for j in range(-7,8):
            slab(x,base+j*101,9,15,37,5,paint)
    mesh('11 | Suspension viaduct')
