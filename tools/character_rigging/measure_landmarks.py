# Print a character mesh's size and body slices so bones can be placed on real landmarks.
# Run: blender --background --python measure_landmarks.py -- --src hero_static.glb
import bpy, sys, numpy as np
src = sys.argv[sys.argv.index('--src') + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
pts = []
for o in bpy.context.scene.objects:
    if o.type == 'MESH':
        pts += [(o.matrix_world @ v.co)[:] for v in o.data.vertices]
co = np.array(pts)
lo, hi = co.min(0), co.max(0)
print("bounds X", lo[0], hi[0], "Y", lo[1], hi[1], "Z", lo[2], hi[2])
print("height", hi[2] - lo[2], "(Blender Z is up; glTF front is usually -Y)")
# Width of the body at each height: narrow points are neck, waist, knees, ankles; wide points are shoulders and hands.
for z in np.arange(hi[2], lo[2], -(hi[2] - lo[2]) / 48):
    s = co[np.abs(co[:, 2] - z) < 0.01]
    if len(s):
        left, right = s[s[:, 0] > 0], s[s[:, 0] < 0]
        print(f"z={z:+.3f} width={s[:,0].max()-s[:,0].min():.3f} depth={s[:,1].max()-s[:,1].min():.3f} "
              f"left_x={left[:,0].max() if len(left) else 0:+.3f} right_x={right[:,0].min() if len(right) else 0:+.3f} n={len(s)}")
