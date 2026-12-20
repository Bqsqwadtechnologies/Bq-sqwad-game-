"""Render Landly City (Blender GLBs + MegaKit pieces placed by the game) without a GPU.
1) godot --headless --path . -s res://tools/city_builder/preview/dump_kit_instances.gd -- /tmp/kit_instances.json
2) blender -b --python tools/city_builder/preview/render_kit_city.py -- /tmp/kit_instances.json OUT_DIR name:cx,cy,cz,tx,ty,tz[,lens] ...
   Camera position / target are Godot coordinates (x east, y up, z north... as in the game)."""
import bpy, json, sys, os, math
from mathutils import Matrix, Vector
a = sys.argv[sys.argv.index("--") + 1:]
INST, OUT, SHOTS = a[0], a[1], a[2:]
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
M = os.path.join(ROOT, "assets/world/landly_city")
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
def imp(p):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=p)
    return [o for o in bpy.data.objects if o not in before]
for g in ("models/landly_city.glb", "models/landly_expansion.glb", "models/landly_expansion_east.glb"):
    for o in imp(os.path.join(M, g)):
        if "colonly" in o.name.lower() or "collision" in o.name.lower():
            o.hide_render = True
kit = {o.name: o for o in imp(os.path.join(M, "megakit/landly_megakit.glb")) if o.type == "MESH"}
for o in kit.values():
    o.hide_render = True
C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))   # Godot -> Blender axes
Ci = C.inverted()
data = json.load(open(INST))
coll = bpy.data.collections.new("Kit"); sc.collection.children.link(coll)
for name, t in data["instances"]:
    src = kit.get(name)
    if src is None: continue
    T = Matrix(((t[0], t[3], t[6], t[9]), (t[1], t[4], t[7], t[10]), (t[2], t[5], t[8], t[11]), (0, 0, 0, 1)))
    o = bpy.data.objects.new(name, src.data); o.matrix_world = C @ T @ Ci; coll.objects.link(o)
roof = bpy.data.materials.new("roof"); roof.diffuse_color = (0.42, 0.42, 0.41, 1)
roof.use_nodes = True; roof.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.15, 0.15, 0.145, 1)
for r in data.get("roofs", []):
    bpy.ops.mesh.primitive_cube_add(location=(r[0], -r[2], r[1]))
    o = bpy.context.active_object; o.scale = (r[3] / 2, r[5] / 2, r[4] / 2); o.data.materials.append(roof)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
sky = w.node_tree.nodes.new("ShaderNodeTexSky")
try: sky.sky_type = "NISHITA"
except Exception: pass
w.node_tree.links.new(sky.outputs[0], w.node_tree.nodes["Background"].inputs[0])
w.node_tree.nodes["Background"].inputs[1].default_value = 0.35
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sc.collection.objects.link(sun)
sun.data.energy = 4.0; sun.rotation_euler = (math.radians(50), 0, math.radians(35))
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 48; sc.cycles.use_denoising = True
sc.render.resolution_x, sc.render.resolution_y = 1280, 720
sc.view_settings.view_transform = "AgX" if "AgX" in [i.identifier for i in sc.view_settings.bl_rna.properties["view_transform"].enum_items] else "Filmic"
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.clip_end = 2000
os.makedirs(OUT, exist_ok=True)
for s in SHOTS:
    name, v = s.split(":"); v = [float(x) for x in v.split(",")]
    p = Vector((v[0], -v[2], v[1])); t = Vector((v[3], -v[5], v[4]))
    cam.location = p; cam.rotation_euler = (t - p).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = v[6] if len(v) > 6 else 24
    sc.render.filepath = os.path.join(OUT, name + ".jpg"); sc.render.image_settings.file_format = "JPEG"
    bpy.ops.render.render(write_still=True); print("RENDERED", sc.render.filepath)
