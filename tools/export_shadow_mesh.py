"""Export a low-cost occluder from the editable Blender car. Units are the vehicle's original units."""
import bpy,sys,struct
from pathlib import Path
out=Path(sys.argv[sys.argv.index('--')+1])
scene=bpy.context.scene
graph=bpy.context.evaluated_depsgraph_get()
count=0
with out.open('wb') as f:
    for obj in scene.objects:
        # Keep the hull, glazing, mirrors, aero pieces, skirts and tailpipes.
        # Steering and tire contacts have their own transforms at runtime.
        if not obj.name.startswith(('01 |','02 |','04 |','07 |','08 |','09 |','10 |','11 |','Aero mirror','Sill fin','Wing highlight','Front splitter lip')):
            continue
        ev=obj.evaluated_get(graph)
        mesh=ev.to_mesh()
        mesh.calc_loop_triangles()
        points=[ev.matrix_world @ v.co for v in mesh.vertices]
        print(obj.name,len(mesh.loop_triangles))
        for t in mesh.loop_triangles:
            for i in t.vertices:
                f.write(struct.pack('fff',*points[i]))
            count+=1
        ev.to_mesh_clear()
print('Projected triangles',count)
if count<300:raise RuntimeError('Check the vehicle collection')
