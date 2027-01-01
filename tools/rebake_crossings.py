"""Patch the original editable ForestCircuit scene and re-render bridge tile regions.
Run from the project root: blender -b build/ForestCircuit.blend -t 6 --python tools/rebake_crossings.py -- 9 8 3
The original scene remains a reference; structures.py also generates the corrected geometry from scratch.
"""
import bpy, math, sys, json, os
from pathlib import Path
from mathutils import Vector
sys.path.insert(0,str(Path.cwd()))
from crossing_geometry import approach_faces
mods=json.loads(Path('DriftRush/route.json').read_text()); sc=bpy.context.scene
indices=[int(i) for i in sys.argv[sys.argv.index('--')+1:]] if '--' in sys.argv else [9,8,3]
work=Path(os.environ.get('BRIDGE_OUTPUT','work/crossing_repair')); work.mkdir(parents=True,exist_ok=True)
for i in indices:
    old=bpy.data.objects[f'02 | High road {i:02}']; me=old.data; desc=mods[i]['crossing']; top=150. if i==3 else 113.
    verts=[]; polys=[]; mids=[]; removed=0
    def append(v,m):
        start=len(verts); verts.extend(tuple(x) for x in v); polys.append(tuple(range(start,len(verts))));mids.append(m)
    for p in me.polygons:
        coords=[me.vertices[v].co.copy() for v in p.vertices]
        # The old, duplicated longitudinal black "joint" slabs overlap past the deck.
        if (me.materials[p.material_index].name=='Carbon' or (i in (8,9) and me.materials[p.material_index].name in ('Zinc','Hazard yellow'))) and min(v.z for v in coords)>=top-.01 and max(v.z for v in coords)<top+1.0:
            removed+=1; continue
        append(coords,p.material_index)
    assert removed>0, (i,'expected obsolete seam geometry')
    material={'road':'Basalt','paint':'Edge paint','edge':'Paver seam'}
    for poly,kind in approach_faces(i,desc):
        append(poly,me.materials.find(material[kind]))
    new=bpy.data.meshes.new(old.name+' corrected'); new.from_pydata(verts,[],polys)
    for m in me.materials:new.materials.append(m)
    new.polygons.foreach_set('material_index',mids);new.update()
    uv=new.uv_layers.new(name='Surface')
    for p in new.polygons:
        a,b,c=map(abs,p.normal);u,v=(1,2) if a>max(b,c) else (0,2) if b>c else (0,1)
        for n,ix in zip(p.loop_indices,p.vertices):
            co=new.vertices[ix].co;uv.data[n].uv=(co[u]/1024.,co[v]/1024.)
    old.data=new
    print('BRIDGE',i,'removed',removed,'faces; added',len(approach_faces(i,desc)),flush=True)
    tilt=math.radians(22); y=8192*i+4096
    sc.camera.location=(mods[i]['center'],y/math.cos(tilt)-4500*math.sin(tilt),4500*math.cos(tilt))
    sc.camera.data.ortho_scale=8192.;w,h=2016,3584
    sc.render.resolution_x=w;sc.render.resolution_y=h;sc.render.resolution_percentage=100
    sc.cycles.samples=4;sc.render.image_settings.file_format='PNG';sc.render.image_settings.color_mode='RGB'
    x=(480-mods[i]['center']+2304)*.4375; y=(8192-desc['y'])*.4375
    if i==3:
        rect=[0,max(0,int(y-650)),w,min(h,int(y+650))]
    else:
        rect=[max(0,int(x-560)),max(0,int(y-440)),min(w,int(x+620)),min(h,int(y+500))]
    x0,y0,x1,y1=rect;sc.render.use_border=True;sc.render.use_crop_to_border=True
    # Pixel coordinates in the original tile; Blender render border has bottom origin.
    sc.render.border_min_x=x0/w;sc.render.border_max_x=x1/w;sc.render.border_min_y=1-y1/h;sc.render.border_max_y=1-y0/h
    sc.render.filepath=str((work/f'bridge{i}.png').resolve());bpy.ops.render.render(write_still=True)
    (work/f'bridge{i}.json').write_text(json.dumps(rect))
