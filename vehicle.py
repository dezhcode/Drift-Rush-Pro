import os,sys
sys.path.insert(0,os.getcwd())
from common import *
random.seed(5)
sun=light(2.42)
sky.inputs[1].default_value=.55
lemon=mat('Sunflower lacquer','ffc000',.22,.19,.29)
gold=mat('Chrome yellow','ffce0a',.19,.25,.32)
amber=mat('Lower sill','db7a03',.31,.24)
carbon=mat('Carbon black','0c0f17',.45,.05,.23)
glass=mat('Smoked glass','091327',.21,.38,.28)
metal=mat('Graphite metal','373841',.26,.66,.23)
tire=mat('Sport tire','101019',.8,.0,.08)
red=mat('Cherry LED','ff190a',.28,.13,.25,1.65)
white=mat('Xenon','fcfdff',.24,.5,.5,.32)
orange=mat('Power ring','ff7500',.26,.2,.2,1.7)
silver=mat('Forged aluminum','b9b7bf',.34,.64)
# Sculpted coupé profile, x across, y from bumper to nose
def curve(seq,t):
    for p,q in zip(seq,seq[1:]):
        if t<=q[0]:
            k=(t-p[0])/(q[0]-p[0])
            return [mix+(end-mix)*k for mix,end in zip(p[1:],q[1:])]
    return seq[-1][1:]
profile=[(-89,29,25),(-86,36,28),(-80,40,30),(-69,42,31),(-52,42,31),(-28,39,30),(9,38,28),(29,43,28),(35,42,28),(39,41,27),(57,40,26),(69,40,25),(72,40,24),(80,36,21),(87,27,19),(89,18,18)]
def shell(profile,func,name):
    ys=[v[0] for v in profile];last=None
    for y in ys:
        row=func(y,*curve(profile,y))
        if last:
            for i,((a,m),(b,_)) in enumerate(zip(last,row)):
                face([last[i-1][0],a,b,row[i-1][0]],m)
        if y==ys[0]:face([x[0] for x in reversed(row)],amber)
        last=row
    face([x[0] for x in row],lemon)
    o=mesh(name,True)
    import bmesh
    bm=bmesh.new();bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.015)
    bm.to_mesh(o.data);bm.free()
    return o
def deck(y,w,h):
    return [((x,y,z),m) for x,z,m in [
        (-w*.95,6,carbon),(-w,12,amber),(-w,h-5,lemon),(-w*.947,h-2,lemon),(-w*.85,h,gold),(-w*.68,h-.6,lemon),(-w*.64,h,lemon),(-w*.35,h+1.6,lemon),(w*.24,h+1.6,lemon),(w*.35,h+1.6,carbon),(w*.68,h,lemon),(w*.87,h,lemon),(w*.96,h-2,lemon),(w,h-7,gold),(w,12,lemon),(w*.95,6,amber)]]
o=shell(profile,deck,'01 | Veloce • monocoque')
cabin=[(-60,28,30,31),(-54,32,31,34),(-34,34,30,47),(-30,34,30,49),(-25,35,29,50.4),(-6,35,28,51),(8,35,28,50),(11,35,28,49.5),(34,34,27,34),(40,32,26,28)]
def roof(y,w,base,z):
    vis=y<=-34 or y>=11
    paint=glass if vis else lemon
    alt=glass if vis else carbon
    bend= 5 if y>11 else -4 if y<-25 else 0
    return [((x*w,y+bend*(1-abs(x)**2),base+(z-base)*e),m) for x,e,m in [
        (-1.04,-.2,lemon),(-1,.11,lemon),(-.855,.90,glass),(-.817,.97,lemon),(-.77,1,gold),(-.64,1.02,paint),(-.31,1.036,paint),(.28,1.036,paint),(.41,1.03,alt),(.66,1.02,paint),(.77,1,paint),(.82,.97,gold),(.855,.90,lemon),(1,.11,glass),(1.04,-.2,lemon)]]
shell(cabin,roof,'02 | Swept glazing • roof stripe')
def ell(name,c,scales,m,phi=0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,location=c)
    obj=bpy.context.object;obj.name=name;obj.scale=scales;obj.rotation_euler.z=phi;obj.data.materials.append(mats[m])
    for p in obj.data.polygons:p.use_smooth=True
pivots=[]
for s in [-1,1]:
    for y in (-55,52):
        before=set(sc.objects)
        bpy.ops.mesh.primitive_cylinder_add(vertices=32,radius=12,depth=8,rotation=(0,pi/2,0),location=(s*35,y,12))
        wheel=bpy.context.object;wheel.name='03 | Racing slick';wheel.data.materials.append(mats[tire])
        for r,d,m in [(9,39.2,metal),(6,39.4,carbon),(2,39.8,silver)]:
            bpy.ops.mesh.primitive_cylinder_add(vertices=32,radius=r,depth=1,rotation=(0,pi/2,0),location=(s*d,y,12))
            bpy.context.object.data.materials.append(mats[m])
        for a in range(5):
            phi=2*pi*a/5
            bpy.ops.mesh.primitive_cube_add(size=1,location=(s*39.7,y+4*cos(phi),12+4*sin(phi)),rotation=(phi,0,0))
            spoke=bpy.context.object;spoke.dimensions=(1,7,1.25);spoke.data.materials.append(mats[silver])
        if y>0:
            obj=bpy.data.objects.new('Steering knuckle '+str(s),None)
            sc.collection.objects.link(obj)
            obj.location=(s*35,y,12)
            obj.empty_display_size=7
            for part in set(sc.objects)-before-{obj}:
                part.parent=obj
                part.location-=obj.location
                part.location.x*=1.7
                part.scale=(1.29,1.29,1.65) if part.type=='MESH' and 'Cylinder' in part.data.name else part.scale
            obj.location.x=s*33
            pivots.append(obj)
    ell('04 | Mirror mount',(s*39,24,31),(6,2,2),carbon,-s*.44)
    ell('04 | Mirror',(s*44,21,32),(5,3,2.4),lemon,-s*.23)
    ell('05 | Daylight bezel',(s*30,78,19),(4.5,11,4.2),metal,s*.69)
    ell('05 | Headlamp',(s*30,79,20),(3.1,10,3.8),white,s*.69)
    ell('06 | Rear lens',(s*25,-84,22),(14.6,4.7,5.4),carbon,s*.28)
    ell('06 | Stop lamp',(s*25,-86,23),(12.3,3.8,4.3),red,s*.24)
    slab(s*39,0,7,5.4,72,5,carbon)
    slab(s*18,-75,29,3,6,8,metal)
    slab(s*38,-74,36,2,11,4,metal)
    ell('07 | Exhaust',(s*18,-88,7),(4.7,4,4.7),silver)
    ell('07 | Tailpipe',(s*18,-90,7),(3.4,3.5,3.4),carbon)
slab(0,-75,36,77,8,3,carbon)
slab(0,-78,38,77,1.5,1.8,metal)
slab(0,-87,8,54,6,7,carbon)
slab(0,-89,16,15,2,6,silver)
slab(0,86,6,51,7,4,carbon)
a=mesh('08 | Aerodynamic package')
bev=a.modifiers.new('Soft edges','BEVEL');bev.width=.75;bev.segments=3

# Front intake slots, engine vents, split LED inserts, door handles and front splitter
for side in [-1,1]:
    for j in range(3):
        ell("Bonnet louvre",(22*side,53+j*3,26.92-j*.45),(5.8, .83,.54),metal,side*.1)
    ell('Door latch',(side*36,-18,33),(1.2,5,1.3),silver)
    for j in [-1,0,1]:
        ell('LED',(side*(25+j*5.45),-87+j*1.1,24.5),(1.66,1.43,3.8),red)
    ell('Brake duct',(side*31,80,12),(5,5,3),carbon)
    ell("Side skirt",(side*39,0,8),(2.7,34,2),metal)
    ell('Wing end',(side*37.7,-74,39),(1.22,6.6,2.4),carbon)
slab(0,-29,51,14,1.65,.6,carbon)
slab(0,-29.4,51.58,12,.6,.35,red)
slab(0,87,7,54,6,2,carbon)
mesh('09 | Aero details')
for idx in (lemon,gold):
    shader=mats[idx].node_tree.nodes.get('Principled BSDF')
    shader.inputs['Coat Weight'].default_value=.5
    shader.inputs['Coat Roughness'].default_value=.16
def softbox(loc,size,power):
    data=bpy.data.lights.new('Softbox','AREA');data.energy=power;data.shape='RECTANGLE';data.size=size;data.size_y=210
    o=bpy.data.objects.new('Softbox',data);sc.collection.objects.link(o);o.location=loc
    o.rotation_euler=Vector([-v for v in loc]).to_track_quat('-Z','Y').to_euler()
softbox((-160,20,110),38,18000);softbox((190,-20,125),18,17000)
cam=camera(12);cam.location=(0,-500*sin(radians(12)),500*cos(radians(12)))
cam.data.ortho_scale=212
sc.render.resolution_x=246;sc.render.resolution_y=424
sc.cycles.samples=36
sc.cycles.samples=48
# Roof roundel and hand-set racing numerals
cyl(-6,-9,53,14,1,white,48)
cyl(-6,-9,54,13,1,carbon,48)
for dx,dy,w,h,ang in [(-5,6,7,2,0),(-5,-6,7,2,0),(-8,0,2,12,0),(-2,0,2,12,0),(4,6,8,2,0),(5,0,2.4,13,-.37)]:
    slab(-6+dx,-9+dy,55,w,h,.7,white,ang)
for s in [-1,1]:
    slab(41*s,-74,36,3,14,6,red)
    slab(28*s,-75,40,3.8,8,1,gold)
    slab(35*s,76,9,13,4,2,carbon)
    slab(31*s,84,8,12,5,2,carbon)
    slab(22*s,39,28,8,2,1,carbon)
    slab(22*s,42,28,8,2,1,carbon)
mesh("10 | Number 07 and aero fins")
sc.render.filepath='//Racer.png'
save('Racer')
# Steerable front assemblies get their own top view tread in Godot.
for pivot in pivots:
    for child in pivot.children:child.hide_render=True
shoot('DriftRush/art/coupe')

# Directional sun and side softboxes move relative to the body for a 16-sample light field
from mathutils import Matrix
lights=[(ob,ob.matrix_world.copy()) for ob in sc.objects if ob.type=='LIGHT']
sc.cycles.samples=22
sc.render.resolution_x=184
sc.render.resolution_y=318
for k in range(16):
    for ob,matx in lights:
        ob.matrix_world=Matrix.Rotation(k*2*pi/16,4,'Z') @ matx
    shoot('DriftRush/art/angle%02d'%k)
