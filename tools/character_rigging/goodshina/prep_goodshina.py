# Make goodshina_static.glb: scale to game height, print the reference photo's front details back on
# (BQ chest logo, gold belt buckle, yellow mask, face) over the front of the torso and head, bake one albedo.
# Run: blender --background --python prep_goodshina.py -- --src goodshina_trellis.glb --photo goodshina_cut_full.png --out goodshina_static.glb
import bpy, sys, numpy as np
from mathutils import Vector
arg = lambda k, d: sys.argv[sys.argv.index(k)+1] if k in sys.argv else d
SRC = arg('--src', 'goodshina_trellis.glb'); PHOTO = arg('--photo', 'goodshina_cut_full.png'); OUT = arg('--out', 'goodshina_static.glb')
HEIGHT = 1.70
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
obj = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
mw = obj.matrix_world.copy(); obj.parent = None; obj.matrix_world = mw
for o in [o for o in bpy.context.scene.objects if o.type != 'MESH']: bpy.data.objects.remove(o)
bpy.ops.object.select_all(action='DESELECT')
bpy.context.view_layer.objects.active = obj; obj.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
co = np.array([v.co[:] for v in obj.data.vertices]); mn = co.min(0); mx = co.max(0)
s = HEIGHT/(mx[2]-mn[2]); c = (mn+mx)/2
for v in obj.data.vertices: v.co = Vector(((v.co.x-c[0])*s, (v.co.y-c[1])*s, (v.co.z-c[2])*s))
co = np.array([v.co[:] for v in obj.data.vertices]); mn = co.min(0); mx = co.max(0); print('size', mx-mn)
photo = bpy.data.images.load(PHOTO)
W, H = photo.size; px = np.array(photo.pixels[:]).reshape(H, W, 4); al = px[:, :, 3] > 0.5
ys, xs = np.where(al); x0, x1 = xs.min()/W, (xs.max()+1)/W; y0, y1 = ys.min()/H, (ys.max()+1)/H
print('photo box', x0, x1, y0, y1)
me = obj.data; orig_uv = me.uv_layers[0].name
pu = me.uv_layers.new(name='proj')
for poly in me.polygons:
    for li in poly.loop_indices:
        p = me.vertices[me.loops[li].vertex_index].co
        ux = (p.x-mn[0])/(mx[0]-mn[0]); uz = (p.z-mn[2])/(mx[2]-mn[2])
        pu.data[li].uv = (x0+ux*(x1-x0), y0+uz*(y1-y0))
mat = obj.active_material; nt = mat.node_tree; N = nt.nodes; L = nt.links
bsdf = [n for n in N if n.type == 'BSDF_PRINCIPLED'][0]
base_out = bsdf.inputs['Base Color'].links[0].from_socket
geo = N.new('ShaderNodeNewGeometry'); sep = N.new('ShaderNodeSeparateXYZ'); L.new(geo.outputs['True Normal'], sep.inputs[0])
neg = N.new('ShaderNodeMath'); neg.operation = 'MULTIPLY'; neg.inputs[1].default_value = -1; L.new(sep.outputs[1], neg.inputs[0])
mr = N.new('ShaderNodeMapRange'); mr.inputs['From Min'].default_value = 0.55; mr.inputs['From Max'].default_value = 0.85; L.new(neg.outputs[0], mr.inputs['Value'])
sp = N.new('ShaderNodeSeparateXYZ'); L.new(geo.outputs['Position'], sp.inputs[0])
zr = N.new('ShaderNodeMapRange'); zr.inputs['From Min'].default_value = mn[2]+0.47*HEIGHT; zr.inputs['From Max'].default_value = mn[2]+0.52*HEIGHT; L.new(sp.outputs[2], zr.inputs['Value'])
# keep hands/arms from the model: only print on the central body column
xa = N.new('ShaderNodeMath'); xa.operation = 'ABSOLUTE'; L.new(sp.outputs[0], xa.inputs[0])
xr = N.new('ShaderNodeMapRange'); xr.inputs['From Min'].default_value = 0.13; xr.inputs['From Max'].default_value = 0.10; L.new(xa.outputs[0], xr.inputs['Value'])
mul = N.new('ShaderNodeMath'); mul.operation = 'MULTIPLY'; L.new(mr.outputs[0], mul.inputs[0]); L.new(zr.outputs[0], mul.inputs[1])
mul2 = N.new('ShaderNodeMath'); mul2.operation = 'MULTIPLY'; L.new(mul.outputs[0], mul2.inputs[0]); L.new(xr.outputs[0], mul2.inputs[1])
uvn = N.new('ShaderNodeUVMap'); uvn.uv_map = 'proj'
pt = N.new('ShaderNodeTexImage'); pt.image = photo; pt.extension = 'CLIP'; L.new(uvn.outputs[0], pt.inputs[0])
amul = N.new('ShaderNodeMath'); amul.operation = 'MULTIPLY'; L.new(mul2.outputs[0], amul.inputs[0]); L.new(pt.outputs['Alpha'], amul.inputs[1])
mix = N.new('ShaderNodeMix'); mix.data_type = 'RGBA'; L.new(amul.outputs[0], mix.inputs['Factor']); L.new(base_out, mix.inputs[6]); L.new(pt.outputs['Color'], mix.inputs[7])
em = N.new('ShaderNodeEmission'); L.new(mix.outputs[2], em.inputs[0])
out = [n for n in N if n.type == 'OUTPUT_MATERIAL'][0]; L.new(em.outputs[0], out.inputs[0])
img = bpy.data.images.new('goodshina_albedo', 2048, 2048); tn = N.new('ShaderNodeTexImage'); tn.image = img
uo = N.new('ShaderNodeUVMap'); uo.uv_map = orig_uv; L.new(uo.outputs[0], tn.inputs[0])
for n in N: n.select = False
tn.select = True; N.active = tn
me.uv_layers.active = me.uv_layers[orig_uv]
bpy.ops.object.select_all(action='DESELECT'); obj.select_set(True); bpy.context.view_layer.objects.active = obj
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 1; sc.render.bake.margin = 8
bpy.ops.object.bake(type='EMIT')
me.uv_layers.remove(me.uv_layers['proj'])
for n in list(N):
    if n not in (bsdf, out): N.remove(n)
t2 = N.new('ShaderNodeTexImage'); t2.image = img; L.new(t2.outputs[0], bsdf.inputs['Base Color']); L.new(bsdf.outputs[0], out.inputs[0])
bsdf.inputs['Roughness'].default_value = 0.7; bsdf.inputs['Metallic'].default_value = 0.0
img.pack(); obj.name = 'Goodshina_Mesh'
for p in obj.data.polygons: p.use_smooth = True
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True)
print('DONE')
