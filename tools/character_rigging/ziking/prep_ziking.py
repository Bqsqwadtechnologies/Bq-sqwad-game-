# Make ziking_static.glb from the TRELLIS mesh: centre it, scale him to 1.88 m, smooth shading.
# Run: blender --background --python prep_ziking.py -- --src trellis_1.glb --out ziking_static.glb
import bpy, sys, numpy as np
from mathutils import Vector
arg = lambda k, d: sys.argv[sys.argv.index(k)+1] if k in sys.argv else d
SRC = arg('--src', 'trellis_1.glb'); OUT = arg('--out', 'ziking_static.glb')
HEIGHT = 1.88
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
obj = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
mw = obj.matrix_world.copy(); obj.parent = None; obj.matrix_world = mw
for o in [o for o in bpy.context.scene.objects if o.type != 'MESH']: bpy.data.objects.remove(o)
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = obj; obj.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
co = np.array([v.co[:] for v in obj.data.vertices]); mn = co.min(0); mx = co.max(0)
s = HEIGHT/(mx[2]-mn[2]); c = (mn+mx)/2
for v in obj.data.vertices: v.co = Vector(((v.co.x-c[0])*s, (v.co.y-c[1])*s, (v.co.z-c[2])*s))
co = np.array([v.co[:] for v in obj.data.vertices]); print('size', co.max(0)-co.min(0), 'verts', len(co))
for p in obj.data.polygons: p.use_smooth = True
obj.name = 'Ziking_Mesh'
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True)
print('DONE')
