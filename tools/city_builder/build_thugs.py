"""Exports the Landly street gang (thugs_pro.GANG) as rigged, animated GLB enemies.
blender --background --factory-startup --python build_thugs.py -- <out dir> [name ...]"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import people_pro, guards_pro, thugs_pro

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp/thugs_out"
ONLY = set(argv[1:])
os.makedirs(OUT, exist_ok=True)

def clear():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.armatures, bpy.data.actions):
        for x in list(coll):
            coll.remove(x)
    people_pro._MATS.clear() if hasattr(people_pro, "_MATS") else None

clear()
col = bpy.context.scene.collection
bpy.context.scene.render.fps = 30
for spec in thugs_pro.GANG:
    if ONLY and spec["name"] not in ONLY:
        continue
    rig, objs = people_pro.build_person(spec, col)
    objs += thugs_pro.dress(rig, spec, col)
    guards_pro.armed_actions(rig, spec)
    thugs_pro.fight_actions(rig, spec)
    path = os.path.join(OUT, spec["name"] + ".glb")
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                              export_apply=False, export_animations=True, export_animation_mode="NLA_TRACKS",
                              export_force_sampling=True, export_frame_range=False, export_materials="EXPORT",
                              export_cameras=False, export_lights=False, export_skins=False, export_image_format="JPEG")
    print("thug", spec["name"], os.path.getsize(path))
    clear()
print("THUGS DONE")
