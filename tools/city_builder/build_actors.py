"""Exports Landly City traffic vehicles and rigged citizens as separate GLB files.
blender --background --factory-startup --python build_actors.py -- <output dir>
Writes <out>/vehicles/<kind>.glb and <out>/people/citizen_XX.glb."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from citylib import Builder, Xf, reset_scene, export_glb
import vehicles, people

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/actors"
os.makedirs(os.path.join(OUT, "vehicles"), exist_ok=True)
os.makedirs(os.path.join(OUT, "people"), exist_ok=True)

def clear_objects():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)
    for a in list(bpy.data.armatures):
        bpy.data.armatures.remove(a)
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)

reset_scene()
col = bpy.context.scene.collection
for kind in vehicles.KINDS:
    vehicles.make_materials()
    B = Builder(1000.0)
    dims = vehicles.build_vehicle(B, kind)
    objs = B.emit(kind, col)
    path = os.path.join(OUT, "vehicles", kind + ".glb")
    export_glb(path, objs)
    print("vehicle", kind, "tris", B.tris, "dims", dims, os.path.getsize(path))
    clear_objects()

for spec in people.CITIZENS:
    rig, objs = people.build_citizen(spec, col)
    path = os.path.join(OUT, "people", spec["name"] + ".glb")
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                              export_apply=False, export_animations=True, export_animation_mode="NLA_TRACKS",
                              export_force_sampling=True, export_frame_range=False, export_materials="EXPORT",
                              export_cameras=False, export_lights=False, export_skins=False)
    print("citizen", spec["name"], os.path.getsize(path))
    clear_objects()
print("ACTORS DONE")
