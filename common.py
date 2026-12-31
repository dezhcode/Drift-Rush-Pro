import bpy, math, mathutils, random, os, sys
from math import *
from mathutils import Vector
from random import uniform as U, choice as pick, randint as ri
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.samples=6
sc.cycles.max_bounces=2
sc.cycles.diffuse_bounces=1
sc.cycles.glossy_bounces=1
sc.cycles.use_denoising=False
sc.cycles.use_adaptive_sampling=False
sc.render.resolution_percentage=100
sc.render.image_settings.file_format='PNG'
sc.render.image_settings.color_mode='RGBA'
sc.render.film_transparent=True
sc.view_settings.view_transform='Standard'
sc.world=bpy.data.worlds.new('Softbox sky')
sc.world.use_nodes=True
sky=sc.world.node_tree.nodes.get('Background')
sky.inputs[0].default_value=(.82,.89,1,1)
sky.inputs[1].default_value=.58
def light(sun=3.0):
    data=bpy.data.lights.new('Sunlight','SUN'); data.energy=sun; data.angle=radians(7)
    o=bpy.data.objects.new('Sunlight',data); sc.collection.objects.link(o)
    o.rotation_euler=Vector((.54,-.58,-1)).to_track_quat('-Z','Y').to_euler()
    data.color=(1,.92,.78)
    return o
def camera(deg):
    c=bpy.data.cameras.new('Follow'); c.type='ORTHO';c.clip_start=.1; c.clip_end=100000
    o=bpy.data.objects.new('Follow',c); sc.collection.objects.link(o); sc.camera=o
    o.rotation_euler.x=radians(deg)
    return o
def rgb(col):
    return tuple((v/255.)**2.2 for v in bytes.fromhex(col))+(1,)
mats=[]
def mat(name,col,rough=.65,metal=0.,shine=.18,emit=0):
    m=bpy.data.materials.new(name);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=rgb(col)
    p.inputs['Roughness'].default_value=rough
    p.inputs['Metallic'].default_value=metal
    p.inputs['Specular IOR Level'].default_value=shine
    if emit:
        p.inputs['Emission Color'].default_value=rgb(col)
        p.inputs['Emission Strength'].default_value=emit
    m.diffuse_color=rgb(col);mats.append(m)
    return len(mats)-1
def face(pts,m):
    ix=len(verts); verts.extend(pts); faces.append(tuple(range(ix,ix+len(pts)))); colors.append(m)
def mesh(name,autosmooth=False):
    me=bpy.data.meshes.new(name)
    me.from_pydata(verts,[],faces)
    for m in mats: me.materials.append(m)
    me.polygons.foreach_set('material_index',colors)
    if autosmooth:me.polygons.foreach_set('use_smooth',[True]*len(colors))
    me.update()
    o=bpy.data.objects.new(name,me); sc.collection.objects.link(o)
    verts.clear();faces.clear();colors.clear()
    return o
verts=[];faces=[];colors=[]
def slab(x,y,z,w,h,d,m,a=0):
    u,v=cos(a),sin(a)
    A=[(x+i*w*u/2-j*h*v/2,y+i*w*v/2+j*h*u/2,z) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    B=[(xx,yy,z+d) for xx,yy,_ in A]; face(B,m)
    for i in range(4): face([A[i-1],A[i],B[i],B[i-1]],m)
def ring(x,y,r,z,n=24,start=0):
    return [(x+cos(2*pi*i/n+start)*r,y+sin(2*pi*i/n+start)*r,z) for i in range(n)]
def connect(A,B,m):
    for i in range(len(A)):face([A[i-1],A[i],B[i],B[i-1]],m)
def cyl(x,y,z,r,h,m,n=18):
    a=ring(x,y,r,z,n);b=ring(x,y,r,z+h,n)
    connect(a,b,m);face(b,m)
def save(name):
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath('build/'+name+'.blend'),compress=True)
def shoot(name):
    sc.render.filepath=os.path.abspath(name+'.png')
    bpy.ops.render.render(write_still=True)
