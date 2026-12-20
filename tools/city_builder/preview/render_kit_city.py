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
import numpy as np
coll = bpy.data.collections.new("Kit"); sc.collection.children.link(coll)
by_piece = {}
for name, t in data["instances"]:
    if name in kit:
        T = Matrix(((t[0], t[3], t[6], t[9]), (t[1], t[4], t[7], t[10]), (t[2], t[5], t[8], t[11]), (0, 0, 0, 1)))
        by_piece.setdefault(name, []).append(np.array(C @ T @ Ci))
# one merged mesh per kit piece (30k separate objects make Blender crawl)
for name, mats in by_piece.items():
    src = kit[name].data
    nv, nl, npo = len(src.vertices), len(src.loops), len(src.polygons)
    co = np.empty(nv * 3, np.float32); src.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    lv = np.empty(nl, np.int32); src.loops.foreach_get("vertex_index", lv)
    ls = np.empty(npo, np.int32); src.polygons.foreach_get("loop_start", ls)
    lt = np.empty(npo, np.int32); src.polygons.foreach_get("loop_total", lt)
    mi = np.empty(npo, np.int32); src.polygons.foreach_get("material_index", mi)
    uvs = []
    for uvl in src.uv_layers:
        u = np.empty(nl * 2, np.float32); uvl.data.foreach_get("uv", u); uvs.append(u)
    k = len(mats); A = np.stack(mats)                       # (k,4,4)
    hom = np.c_[co, np.ones(nv)]                             # (nv,4)
    allco = np.einsum("kij,nj->kni", A, hom)[:, :, :3].reshape(-1, 3)
    me = bpy.data.meshes.new(name + "_all")
    me.vertices.add(nv * k); me.vertices.foreach_set("co", allco.astype(np.float32).ravel())
    me.loops.add(nl * k); me.loops.foreach_set("vertex_index", (lv[None, :] + (np.arange(k) * nv)[:, None]).ravel().astype(np.int32))
    me.polygons.add(npo * k)
    me.polygons.foreach_set("loop_start", (ls[None, :] + (np.arange(k) * nl)[:, None]).ravel().astype(np.int32))
    me.polygons.foreach_set("material_index", np.tile(mi, k))
    for j, u in enumerate(uvs):
        layer = me.uv_layers.new(name=src.uv_layers[j].name); layer.data.foreach_set("uv", np.tile(u, k))
    for m in src.materials: me.materials.append(m)
    me.update(); me.validate()
    o = bpy.data.objects.new(name + "_all", me); coll.objects.link(o)
    print("merged", name, k)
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
w.node_tree.nodes["Background"].inputs[1].default_value = 1.0
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sc.collection.objects.link(sun)
sun.data.energy = 3.5; sun.rotation_euler = (math.radians(50), 0, math.radians(35))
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
