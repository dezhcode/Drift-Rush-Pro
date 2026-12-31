"""Material passes 1 to 5. Baking in Cycles leaves the runtime free for driving."""
import bpy,os,math,mathutils
from math import sin,cos,radians
def enhance(sc,mats,road,grounds,stone,sea,sun,sky,limit=5):
    def load(name):
        path='maps/'
        img=bpy.data.images.load(os.path.abspath(path+name+'.png'), check_existing=True)
        img.colorspace_settings.name='Non-Color'
        img.pack()
        return img
    # Independent facet UVs preserve crack relief even on near-vertical faces.
    for ob in list(sc.objects):
        if ob.type!='MESH':continue
        mode=any(s in ob.name.lower() for s in ('rock','stones','ridge','embank'))
        if not mode and not ob.name.startswith('02 |'):continue
        me=ob.data
        uv=me.uv_layers.new(name='Stone' if mode else 'Surface')
        coords=[tuple(v.co) for v in me.vertices]
        for face in me.polygons:
            a,b,c=map(abs,face.normal)
            u,v=(1,2) if a>max(b,c) else (0,2) if b>c else (0,1)
            for n,i in zip(face.loop_indices,face.vertices):
                pt=coords[i]
                uv.data[n].uv=(pt[u]/(290 if mode else 1024),pt[v]/(290 if mode else 1024))
    for idx in [road]+grounds+stone:
        m=mats[idx]
        tr=m.node_tree
        p=tr.nodes.get('Principled BSDF')
        base=p.inputs['Base Color']
        col=base.links[0].from_socket if base.links else tuple(base.default_value)
        def node(typ,label):
            n=tr.nodes.new('ShaderNode'+typ);n.label=label
            n.location=(-1200+240*((len(tr.nodes)-1)%5),-250-190*((len(tr.nodes)-1)//5))
            return n
        def val(inp,v):
            if isinstance(v,bpy.types.NodeSocket):tr.links.new(v,inp)
            else:inp.default_value=v
        def mix(a,b,f,label,mode='MIX'):
            n=node('MixRGB',label);n.blend_type=mode
            for i,o in enumerate((f,a,b)):val(n.inputs[i],o)
            return n.outputs[0]
        def mathop(op,x,y):
            n=node('Math',op);n.operation=op
            val(n.inputs[0],x);val(n.inputs[1],y)
            return n.outputs[0]
        def tex(name):
            n=node('TexImage',name);n.image=load(name)
            n.extension='REPEAT';n.interpolation='Linear'
            return n.outputs[0]
        def normal(name,amount):
            n=node('NormalMap',name);n.space='TANGENT'
            val(n.inputs['Color'],tex(name));val(n.inputs['Strength'],amount)
            val(p.inputs['Normal'],n.outputs[0])
        if idx==road and limit>=1:
            asphalt=tex('Pavement')
            r=node('ValToRGB','Mineral aggregate and tarmac')
            r.color_ramp.elements[0].color=(.012,.014,.023,1)
            r.color_ramp.elements[1].color=(.225,.225,.222,1)
            r.color_ramp.elements.new(.51).color=(.076,.081,.092,1)
            val(r.inputs[0],asphalt)
            col=mix(col,r.outputs[0],.8,'Aggregate')
            val(p.inputs['Roughness'],.77)
            normal('Aggregate',.42)
        if idx in grounds and limit>=1:
            pos=node('NewGeometry','World position').outputs['Position']
            soil=node('TexNoise','Exposed soil pockets')
            val(soil.inputs[0],pos);val(soil.inputs['Scale'],.0049);val(soil.inputs['Detail'],5)
            r=node('ValToRGB','Loam mask')
            r.color_ramp.elements[0].position=.548
            r.color_ramp.elements[1].position=.699
            val(r.inputs[0],soil.outputs[0])
            t=node('TexNoise','Granular soil');val(t.inputs[0],pos);val(t.inputs['Scale'],.166);val(t.inputs['Detail'],3)
            earth=mix((.077,.033,.018,1),(.43,.249,.099,1),t.outputs[0],'Dirt grain')
            col=mix(col,earth,mathop('MULTIPLY',r.outputs[0],.23 if idx==grounds[6] else .66),'Soil islands')
            b=node('Bump','Dry grit')
            val(b.inputs['Height'],t.outputs[0]);val(b.inputs['Strength'],.25);val(b.inputs['Distance'],.34)
            val(p.inputs['Normal'],b.outputs[0])
        if idx in stone and limit>=2:
            normal('Granite_normal',1.32)
            col=mix(col,tex('Granite_cavity'),.93,'Mineral fissures','MULTIPLY')
            val(p.inputs['Roughness'],.77)
        if idx==road and limit>=3:
            # A dry aggregate surface throughout the circuit. Preserve the fine
            # normal map and contact shading without any coat or emission.
            val(p.inputs['Roughness'],.88)
            val(p.inputs['Coat Weight'],0.)
            val(p.inputs['Specular IOR Level'],.09)
            val(p.inputs['Emission Strength'],0.)
        if limit>=4:
            ao=node('AmbientOcclusion','Contact occlusion')
            ao.samples=2
            val(ao.inputs['Distance'],56.0 if idx==road else 75.)
            col=mix(col,ao.outputs['AO'],.64,'Crevice shadows','MULTIPLY')
        val(base,col)
    if limit>=5:
        sun.rotation_euler=mathutils.Vector((.93,-.48,-.683)).to_track_quat('-Z','Y').to_euler()
        sun.data.energy=4.18;sun.data.angle=radians(11.7);sun.data.color=(1.,.69,.406)
        sky.inputs[0].default_value=(.57,.70,1.,1.)
        sky.inputs[1].default_value=.555
        sc.render.image_settings.color_depth='8'
    print('Finished surface passes up to',limit,flush=True)
