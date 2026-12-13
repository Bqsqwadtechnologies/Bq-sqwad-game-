"""Exports the 2026 Landly City cars to <out>/vehicles/<kind>.glb.
blender --background --factory-startup --python build_vehicles_2026.py -- assets/world/landly_city/models"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from citylib import reset_scene, export_glb
import vehicles_2026

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/actors"
only = sys.argv[sys.argv.index("--") + 2:] if "--" in sys.argv else []
os.makedirs(os.path.join(OUT, "vehicles"), exist_ok=True)
for kind in vehicles_2026.KINDS_2026:
    if only and kind not in only:
        continue
    reset_scene()
    col = bpy.context.scene.collection
    body, wheels, dims = vehicles_2026.build(kind, col)
    tris = sum(len(p.vertices) - 2 for o in [body] + wheels for p in o.data.polygons)
    path = os.path.join(OUT, "vehicles", kind + ".glb")
    export_glb(path, [body] + wheels)
    print("vehicle", kind, "tris", tris, "dims", dims, os.path.getsize(path))
print("VEHICLES 2026 DONE")
