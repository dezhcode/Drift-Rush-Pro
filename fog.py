"""Offline light transport through a noise-modulated volume and pine canopy."""
import os,sys,random
sys.path.insert(0,os.getcwd())
from common import *
random.seed(421)
sc.cycles.samples=24
sc.cycles.volume_bounces=1
sc.cycles.volume_step_rate=2
sc.cycles.volume_max_steps=72
sc.world.node_tree.nodes['Background'].inputs[1].default_value=.25
sc.render.resolution_x=512;sc.render.resolution_y=512
cam=camera(22);cam.location=(0,-4500*sin(radians(22)),4500*cos(radians(22)))
cam.data.ortho_scale=1640
sun=light(11.5);sun.data.angle=radians(2.4)
sun.rotation_euler=Vector((.93,-.48,-.43)).to_track_quat('-Z','Y').to_euler()
sun.data.color=(1,.72,.39)
bpy.ops.mesh.primitive_cube_add(size=2,location=(0,0,178))
vol=bpy.context.object;vol.scale=(1080,1080,172);vol.name='Hill mist • single scattering'
mist=bpy.data.materials.new('Hill mist');mist.use_nodes=True
vol.data.materials.append(mist)
tr=mist.node_tree;tr.nodes.clear()
def n(t,x,y):
    p=tr.nodes.new('ShaderNode'+t);p.location=(x,y);return p
out=n('OutputMaterial',500,0)
scatter=n('VolumeScatter',240,0)
scatter.inputs['Color'].default_value=(.86,.92,1,1)
scatter.inputs['Anisotropy'].default_value=.12
coords=n('TexCoord',-810,0)
nz=n('TexNoise',-540,0);nz.inputs['Scale'].default_value=4.7;nz.inputs['Detail'].default_value=3
density=n('Math',-160,0);density.operation='MULTIPLY';density.inputs[1].default_value=.0034
tr.links.new(coords.outputs['Generated'],nz.inputs[0]);tr.links.new(nz.outputs[0],density.inputs[0])
tr.links.new(density.outputs[0],scatter.inputs['Density']);tr.links.new(scatter.outputs[0],out.inputs['Volume'])
# Shadow casters are hidden to the view ray, while still interrupting sunlight.
for i in range(43):
    x=U(-1160,620);y=U(-460,1230)
    bpy.ops.mesh.primitive_cone_add(vertices=9,radius1=U(40,120),radius2=5,depth=U(170,420),location=(x,y,510))
    o=bpy.context.object;o.visible_camera=False;o.visible_diffuse=False
    o.name='Canopy occluder'
for j in range(8):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(U(-980,700),U(-530,1200),640))
    ob=bpy.context.object;ob.scale=(U(70,146),U(80,265),U(86,202));ob.visible_camera=False
sc.render.filepath='//Sunshafts.png'
save('MountainMist')
shoot('DriftRush/art/mist')
