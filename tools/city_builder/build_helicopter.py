"""BQ Sqwad tech helicopter (Ella's ride) — Blender build script.
blender --background --factory-startup --python build_helicopter.py -- <out.glb>
Faces +Z in Godot. Child objects "MainRotor" and "TailRotor" are spun by the game; "RopeAnchor" marks
the door winch the rappel rope hangs from."""
import bpy, bmesh, math, sys
from mathutils import Vector, Matrix

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/bq_helicopter.glb"
for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob)

def mat(name, col, rough=0.4, metal=0.0, emit=0.0, alpha=1.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*col, 1); b.inputs["Emission Strength"].default_value = emit
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
        m.surface_render_method = "BLENDED"
    return m
BODY = mat("heli_body", (0.03, 0.035, 0.04), 0.25, 0.6)
TRIM = mat("heli_trim", (0.05, 0.9, 0.3), 0.3, 0.0, 3.0)
GLASS = mat("heli_glass", (0.05, 0.12, 0.16), 0.05, 0.8)
METAL = mat("heli_metal", (0.35, 0.37, 0.4), 0.3, 0.9)
DARK = mat("heli_dark", (0.015, 0.015, 0.018), 0.5)
LIGHT_R = mat("heli_light_r", (1.0, 0.1, 0.1), 0.3, 0, 6)
LIGHT_W = mat("heli_light_w", (1.0, 1.0, 0.9), 0.3, 0, 6)

def G(x, y, z):  # godot -> blender
    return (x, -z, y)

def obj_from(prim, m, loc, scale=(1, 1, 1), rot=(0, 0, 0), smooth=True, name=None, sub=0):
    prim()
    o = bpy.context.active_object
    o.location = G(*loc); o.scale = scale; o.rotation_euler = rot
    o.data.materials.append(m)
    if smooth:
        for p in o.data.polygons: p.use_smooth = True
    if sub:
        md = o.modifiers.new("s", "SUBSURF"); md.levels = sub
    if name: o.name = name
    return o

parts = []
# fuselage: elongated sphere (blender Y = -godot Z: nose at godot +Z => blender -Y)
f = obj_from(lambda: bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16), BODY, (0, 1.4, 0.4), (1.05, 2.4, 1.0), name="Fuselage")
parts.append(f)
# cockpit glass (front, upper)
parts.append(obj_from(lambda: bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16), GLASS, (0, 1.65, 1.55), (0.9, 1.05, 0.8)))
# side windows / door frame
for sx in (-1, 1):
    parts.append(obj_from(lambda: bpy.ops.mesh.primitive_cube_add(), GLASS, (sx * 0.98, 1.6, 0.2), (0.04, 0.75, 0.4), smooth=False))
    parts.append(obj_from(lambda: bpy.ops.mesh.primitive_cube_add(), TRIM, (sx * 1.0, 1.05, 0.4), (0.03, 1.5, 0.035), smooth=False))  # glowing green stripe
# engine housing on top
parts.append(obj_from(lambda: bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12), BODY, (0, 2.35, -0.3), (0.62, 1.2, 0.35)))
# tail boom
tb = obj_from(lambda: bpy.ops.mesh.primitive_cone_add(vertices=20, radius1=0.42, radius2=0.14, depth=4.2), BODY, (0, 1.75, -3.6), (1, 1, 1), rot=(math.radians(-90), 0, 0))
parts.append(tb)
parts.append(obj_from(lambda: bpy.ops.mesh.primitive_cube_add(), TRIM, (0, 1.75, -3.3), (0.36, 1.4, 0.03), smooth=False))
# vertical fin + horizontal stabiliser
parts.append(obj_from(lambda: bpy.ops.mesh.primitive_cube_add(), BODY, (0, 2.4, -5.55), (0.06, 0.32, 0.75), rot=(math.radians(-25), 0, 0), smooth=False))
parts.append(obj_from(lambda: bpy.ops.mesh.primitive_cube_add(), BODY, (0, 1.8, -5.0), (0.9, 0.35, 0.04), smooth=False))
# skids
for sx in (-1, 1):
    parts.append(obj_from(lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.06, depth=3.6), METAL, (sx * 0.95, 0.1, 0.35), rot=(math.radians(90), 0, 0)))
    for z in (-0.5, 1.2):
        parts.append(obj_from(lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.045, depth=0.75), METAL, (sx * 0.85, 0.45, z), rot=(0, math.radians(-sx * 20), 0)))
# nav lights
parts.append(obj_from(lambda: bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.07), LIGHT_R, (0, 2.75, -5.85)))
parts.append(obj_from(lambda: bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.1), LIGHT_W, (0, 0.55, 2.45)))
# mast
parts.append(obj_from(lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.1, depth=0.5), METAL, (0, 2.85, -0.1)))
body = parts[0]
for o in parts:
    for m in o.modifiers:
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier=m.name)
bpy.ops.object.select_all(action="DESELECT")
for o in parts:
    o.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
body.name = "HelicopterBody"

def rotor(name, center, radius, blades, axis):
    root = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(root)
    root.location = G(*center)
    hub = obj_from(lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.16, depth=0.12), DARK, (0, 0, 0))
    hub.location = (0, 0, 0)
    blades_objs = [hub]
    for i in range(blades):
        a = 2 * math.pi * i / blades
        b = obj_from(lambda: bpy.ops.mesh.primitive_cube_add(), DARK, (0, 0, 0), (radius / 2, 0.11, 0.018), smooth=False)
        b.location = (math.cos(a) * radius / 2, math.sin(a) * radius / 2, 0)
        b.rotation_euler = (math.radians(4), 0, a)
        blades_objs.append(b)
        tip = obj_from(lambda: bpy.ops.mesh.primitive_cube_add(), TRIM, (0, 0, 0), (0.12, 0.112, 0.02), smooth=False)
        tip.location = (math.cos(a) * (radius - 0.1), math.sin(a) * (radius - 0.1), 0)
        tip.rotation_euler = (0, 0, a)
        blades_objs.append(tip)
    bpy.ops.object.select_all(action="DESELECT")
    for o in blades_objs: o.select_set(True)
    bpy.context.view_layer.objects.active = hub
    bpy.ops.object.join()
    hub.name = name + "Blades"
    hub.parent = root
    if axis == "x":
        root.rotation_euler = (0, math.radians(90), 0)
    return root
rotor("MainRotor", (0, 3.12, -0.1), 4.6, 4, "y")
rotor("TailRotor", (0.2, 2.35, -5.55), 0.75, 3, "x")
anchor = bpy.data.objects.new("RopeAnchor", None); bpy.context.scene.collection.objects.link(anchor)
anchor.location = G(1.05, 1.0, 0.3)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=False, export_yup=True, export_apply=True,
                          export_animations=False, export_cameras=False, export_lights=False)
print("HELI OK", OUT)
