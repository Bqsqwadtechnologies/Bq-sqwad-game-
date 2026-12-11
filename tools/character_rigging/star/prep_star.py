# Make star_static.glb: scale to game height, put the reference photo's front details back on (logo, chest star, mask), single albedo.
import bpy,sys,math,numpy as np
from mathutils import Vector
HEIGHT=1.75
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath='star_trellis.glb')
obj=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]
bpy.context.view_layer.objects.active=obj;obj.select_set(True)
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
co=np.array([v.co[:] for v in obj.data.vertices]);mn=co.min(0);mx=co.max(0)
s=HEIGHT/(mx[2]-mn[2]);c=(mn+mx)/2
for v in obj.data.vertices: v.co=Vector(((v.co.x-c[0])*s,(v.co.y-c[1])*s,(v.co.z-c[2])*s))
co=np.array([v.co[:] for v in obj.data.vertices]);mn=co.min(0);mx=co.max(0);print('size',mx-mn)
# photo silhouette box
photo=bpy.data.images.load('/tmp/work/star_cut.png')
W,H=photo.size;px=np.array(photo.pixels[:]).reshape(H,W,4);al=px[:,:,3]>0.5
ys,xs=np.where(al);x0,x1=xs.min()/W,(xs.max()+1)/W;y0,y1=ys.min()/H,(ys.max()+1)/H  # blender pixels rows bottom-up
print('photo box',x0,x1,y0,y1)
# UV map 'proj': front orthographic projection into the photo
me=obj.data;orig_uv=me.uv_layers[0].name
pu=me.uv_layers.new(name='proj')
for poly in me.polygons:
    for li in poly.loop_indices:
        p=me.vertices[me.loops[li].vertex_index].co
        ux=(p.x-mn[0])/(mx[0]-mn[0]); uz=(p.z-mn[2])/(mx[2]-mn[2])
        ub=x0+ux*(x1-x0); vb=y0+uz*(y1-y0)
        uh=0.3861+(ux-0.3236)/0.3592*0.0866; vh=0.8239+(uz-0.848)/0.0705*0.0587
        t=min(1,max(0,(uz-0.79)/0.03)); u=ub*(1-t)+uh*t; v=vb*(1-t)+vh*t
        pu.data[li].uv=(u,v)
mat=obj.active_material;nt=mat.node_tree;N=nt.nodes;L=nt.links
bsdf=[n for n in N if n.type=='BSDF_PRINCIPLED'][0]
base_link=bsdf.inputs['Base Color'].links[0];base_out=base_link.from_socket
# front factor = smoothstep on -normal.y, limited to torso+head heights (keep boots/legs from model)
geo=N.new('ShaderNodeNewGeometry');sep=N.new('ShaderNodeSeparateXYZ');L.new(geo.outputs['True Normal'],sep.inputs[0])
neg=N.new('ShaderNodeMath');neg.operation='MULTIPLY';neg.inputs[1].default_value=-1;L.new(sep.outputs[1],neg.inputs[0])
mr=N.new('ShaderNodeMapRange');mr.inputs['From Min'].default_value=0.55;mr.inputs['From Max'].default_value=0.85;L.new(neg.outputs[0],mr.inputs['Value'])
sp=N.new('ShaderNodeSeparateXYZ');L.new(geo.outputs['Position'],sp.inputs[0])
zr=N.new('ShaderNodeMapRange');zr.inputs['From Min'].default_value=mn[2]+0.48*HEIGHT;zr.inputs['From Max'].default_value=mn[2]+0.53*HEIGHT;L.new(sp.outputs[2],zr.inputs['Value'])
mul=N.new('ShaderNodeMath');mul.operation='MULTIPLY';L.new(mr.outputs[0],mul.inputs[0]);L.new(zr.outputs[0],mul.inputs[1])
uvn=N.new('ShaderNodeUVMap');uvn.uv_map='proj'
pt=N.new('ShaderNodeTexImage');pt.image=photo;pt.extension='CLIP';L.new(uvn.outputs[0],pt.inputs[0])
amul=N.new('ShaderNodeMath');amul.operation='MULTIPLY';L.new(mul.outputs[0],amul.inputs[0]);L.new(pt.outputs['Alpha'],amul.inputs[1])
mix=N.new('ShaderNodeMix');mix.data_type='RGBA';L.new(amul.outputs[0],mix.inputs['Factor']);L.new(base_out,mix.inputs[6]);L.new(pt.outputs['Color'],mix.inputs[7])
em=N.new('ShaderNodeEmission');L.new(mix.outputs[2],em.inputs[0])
out=[n for n in N if n.type=='OUTPUT_MATERIAL'][0]
L.new(em.outputs[0],out.inputs[0])
# bake into new image on original uv
img=bpy.data.images.new('star_albedo',2048,2048);tn=N.new('ShaderNodeTexImage');tn.image=img
uo=N.new('ShaderNodeUVMap');uo.uv_map=orig_uv;L.new(uo.outputs[0],tn.inputs[0])
for n in N: n.select=False
tn.select=True;N.active=tn
me.uv_layers.active=me.uv_layers[orig_uv]
bpy.ops.object.select_all(action='DESELECT');obj.select_set(True);bpy.context.view_layer.objects.active=obj
sc=bpy.context.scene;sc.render.engine='CYCLES';sc.cycles.device='CPU';sc.cycles.samples=1
sc.render.bake.margin=8
bpy.ops.object.bake(type='EMIT')
img.filepath_raw='/tmp/work/star_albedo.png';img.file_format='PNG';img.save()
# rebuild a clean material
me.uv_layers.remove(me.uv_layers['proj'])
for n in list(N):
    if n not in (bsdf,out): N.remove(n)
t2=N.new('ShaderNodeTexImage');t2.image=img;L.new(t2.outputs[0],bsdf.inputs['Base Color']);L.new(bsdf.outputs[0],out.inputs[0])
bsdf.inputs['Roughness'].default_value=0.7;bsdf.inputs['Metallic'].default_value=0.0
img.pack()
obj.name='Star_Mesh'
for p in obj.data.polygons: p.use_smooth=True
bpy.ops.export_scene.gltf(filepath='/tmp/work/star_static.glb',export_format='GLB',use_selection=True)
print('DONE')
