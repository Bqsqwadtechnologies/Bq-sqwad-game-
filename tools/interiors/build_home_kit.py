"""Landly interior furniture kit (homes, apartments, offices) -> assets/world/interiors/kit/*.glb
Run: blender --background --factory-startup --python tools/interiors/build_home_kit.py -- assets/world/interiors/kit
Every model faces Godot +Z (Blender -Y), sits on the floor at y=0 and is centred on x.
Material names (M_oak, M_fabric_grey, M_marble ...) are swapped in Godot for the textured, triplanar
materials of scripts/bq_home_kit.gd, so the GLBs stay small. Named nodes the game drives:
  tv/Screen (TV picture), fridge/FridgeDoor (hinge at its origin), door/DoorLeaf (hinge at its origin),
  microwave/MicroDoor, wardrobe/WardrobeDoorL+R."""
import bpy, bmesh, math, os, sys
OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/kit"
os.makedirs(OUT, exist_ok=True)
MATS = {}

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()

def mat(name, color, rough=0.6, metal=0.0, emit=0.0, alpha=1.0):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit > 0:
        b.inputs["Emission Color"].default_value = (*color, 1.0)
        b.inputs["Emission Strength"].default_value = emit
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
        m.surface_render_method = "BLENDED"
    MATS[name] = m
    return m

# common palette (names are what Godot keys on)
def P(n):
    return {
        "M_oak": ((0.62, 0.45, 0.29), 0.55), "M_walnut": ((0.32, 0.19, 0.11), 0.5),
        "M_white_lacquer": ((0.92, 0.92, 0.9), 0.3), "M_matte_black": ((0.04, 0.04, 0.045), 0.5),
        "M_fabric_grey": ((0.45, 0.45, 0.47), 0.95), "M_fabric_navy": ((0.12, 0.17, 0.3), 0.95),
        "M_fabric_sand": ((0.72, 0.65, 0.54), 0.95), "M_fabric_green": ((0.22, 0.33, 0.26), 0.95),
        "M_leather_brown": ((0.33, 0.19, 0.11), 0.45), "M_leather_black": ((0.06, 0.06, 0.065), 0.4),
        "M_marble": ((0.9, 0.89, 0.87), 0.15), "M_granite": ((0.12, 0.12, 0.13), 0.2),
        "M_steel": ((0.78, 0.79, 0.8), 0.3, 1.0), "M_chrome": ((0.9, 0.9, 0.92), 0.08, 1.0),
        "M_brass": ((0.85, 0.65, 0.3), 0.25, 1.0), "M_glass": ((0.75, 0.85, 0.9), 0.05, 0.0, 0.0, 0.3),
        "M_screen": ((0.02, 0.02, 0.03), 0.1), "M_plastic_white": ((0.95, 0.95, 0.95), 0.4),
        "M_ceramic": ((0.97, 0.97, 0.96), 0.15), "M_linen": ((0.93, 0.92, 0.88), 0.9),
        "M_leaf": ((0.12, 0.36, 0.14), 0.7), "M_soil": ((0.18, 0.12, 0.08), 1.0),
        "M_terracotta": ((0.62, 0.32, 0.2), 0.8), "M_lamp_glow": ((1.0, 0.86, 0.62), 0.5, 0.0, 3.0),
        "M_fridge_light": ((0.85, 0.92, 1.0), 0.4, 0.0, 2.0), "M_book_a": ((0.55, 0.12, 0.1), 0.8),
        "M_book_b": ((0.1, 0.25, 0.45), 0.8), "M_book_c": ((0.85, 0.75, 0.5), 0.8), "M_rug": ((0.68, 0.61, 0.53), 1.0),
        "M_art": ((0.8, 0.5, 0.3), 0.7), "M_food_rice": ((0.86, 0.38, 0.12), 0.8), "M_food_green": ((0.3, 0.6, 0.2), 0.8),
        "M_food_red": ((0.75, 0.1, 0.08), 0.6), "M_food_bread": ((0.82, 0.62, 0.36), 0.9), "M_juice": ((1.0, 0.55, 0.05), 0.2, 0.0, 0.0, 0.85),
        "M_milk": ((0.97, 0.97, 0.95), 0.5), "M_water": ((0.7, 0.85, 1.0), 0.05, 0.0, 0.0, 0.45),
        "M_red_can": ((0.8, 0.05, 0.05), 0.3, 0.8), "M_green_can": ((0.1, 0.6, 0.25), 0.3, 0.8),
        "M_rubber": ((0.03, 0.03, 0.03), 0.9), "M_led_blue": ((0.2, 0.6, 1.0), 0.3, 0.0, 4.0),
        "M_mesh_black": ((0.05, 0.05, 0.06), 0.8), "M_concrete": ((0.6, 0.6, 0.58), 0.9),
    }[n]

def M(n):
    v = P(n)
    return mat(n, v[0], v[1], v[2] if len(v) > 2 else 0.0, v[3] if len(v) > 3 else 0.0, v[4] if len(v) > 4 else 1.0)

def _finish(ob, m, bevel, segs, parent):
    if m is not None:
        ob.data.materials.append(M(m) if isinstance(m, str) else m)
    if bevel > 0:
        md = ob.modifiers.new("bev", "BEVEL"); md.width = bevel; md.segments = segs; md.limit_method = "ANGLE"
        md.harden_normals = False
    if parent is not None:
        ob.parent = parent
    for p in ob.data.polygons:
        p.use_smooth = bevel > 0 or ob.get("smooth", False)
    return ob

def box(name, sx, sy, sz, x, y, z, m, bevel=0.008, segs=2, parent=None):
    """size in Godot terms: sx width (x), sy height (y), sz depth (z); position Godot (x, y_bottom, z)."""
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, -z, y + sy / 2))
    ob = bpy.context.active_object; ob.name = name
    ob.scale = (sx, sz, sy)
    bpy.ops.object.transform_apply(scale=True)
    return _finish(ob, m, bevel, segs, parent)

def cyl(name, r, h, x, y, z, m, verts=32, axis="Y", r2=None, bevel=0.0, parent=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=(0, 0, 0))
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=h, location=(0, 0, 0))
    ob = bpy.context.active_object; ob.name = name
    if axis == "X":
        ob.rotation_euler = (0, math.pi / 2, 0)
    elif axis == "Z":
        ob.rotation_euler = (math.pi / 2, 0, 0)
    bpy.ops.object.transform_apply(rotation=True)
    if axis == "Y":
        ob.location = (x, -z, y + h / 2)
    else:
        ob.location = (x, -z, y)
    for p in ob.data.polygons:
        p.use_smooth = True
    md = ob.modifiers.new("ws", "WEIGHTED_NORMAL") if False else None
    return _finish(ob, m, bevel, 2, parent)

def sphere(name, r, x, y, z, m, sx=1, sy=1, sz=1, seg=24, parent=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=seg // 2, radius=r, location=(x, -z, y))
    ob = bpy.context.active_object; ob.name = name
    ob.scale = (sx, sz, sy)
    bpy.ops.object.transform_apply(scale=True)
    for p in ob.data.polygons:
        p.use_smooth = True
    return _finish(ob, m, 0, 0, parent)

def empty(name, x, y, z, parent=None):
    ob = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = (x, -z, y)
    if parent is not None:
        ob.parent = parent
    return ob

def export(name):
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, export_yup=True,
                              export_materials="EXPORT", export_image_format="NONE" if False else "AUTO")
    print("kit", name, os.path.getsize(path))

def item(fn):
    clear(); fn(); export(fn.__name__)
    return fn

# ------------------------------------------------------------------ living room
def legs4(w, d, h, inset, m, r=0.022, taper=True):
    for sx in (-1, 1):
        for sz in (-1, 1):
            cyl("leg", r, h, sx * (w / 2 - inset), 0, sz * (d / 2 - inset), m, 16, r2=r * 0.7 if taper else None)

@item
def sofa():
    w, d = 2.3, 0.98
    legs4(w, d, 0.1, 0.1, "M_walnut")
    box("frame", w, 0.3, d, 0, 0.1, 0, "M_fabric_grey", 0.03, 3)
    for i in range(3):
        cx = -w / 2 + 0.2 + (w - 0.4) / 3 * (i + 0.5)
        box("seat%d" % i, (w - 0.4) / 3 - 0.015, 0.16, d - 0.28, cx, 0.4, 0.1, "M_fabric_grey", 0.06, 4)
        box("back%d" % i, (w - 0.4) / 3 - 0.02, 0.44, 0.2, cx, 0.42, -d / 2 + 0.2, "M_fabric_grey", 0.08, 4)
    box("backrest", w, 0.42, 0.16, 0, 0.38, -d / 2 + 0.08, "M_fabric_grey", 0.05, 3)
    for sx in (-1, 1):
        box("arm", 0.2, 0.3, d, sx * (w / 2 - 0.1), 0.38, 0, "M_fabric_grey", 0.07, 4)
    # throw pillows
    for sx, m in ((-0.75, "M_fabric_navy"), (0.78, "M_fabric_sand")):
        p = box("pillow", 0.44, 0.42, 0.14, sx, 0.52, -d / 2 + 0.32, m, 0.07, 4)
        p.rotation_euler = (0.25, 0, 0.12 * (1 if sx > 0 else -1))

@item
def armchair():
    w, d = 0.86, 0.86
    legs4(w, d, 0.14, 0.08, "M_walnut")
    box("frame", w, 0.24, d, 0, 0.14, 0, "M_leather_brown", 0.03, 3)
    box("seat", w - 0.28, 0.13, d - 0.24, 0, 0.38, 0.06, "M_leather_brown", 0.05, 4)
    box("back", w - 0.06, 0.48, 0.16, 0, 0.38, -d / 2 + 0.08, "M_leather_brown", 0.06, 4)
    for sx in (-1, 1):
        box("arm", 0.14, 0.26, d, sx * (w / 2 - 0.07), 0.38, 0, "M_leather_brown", 0.05, 4)

@item
def coffee_table():
    box("top", 1.2, 0.04, 0.62, 0, 0.38, 0, "M_marble", 0.01, 2)
    box("shelf", 1.08, 0.025, 0.5, 0, 0.1, 0, "M_walnut", 0.005)
    for sx in (-1, 1):
        for sz in (-1, 1):
            box("leg", 0.03, 0.38, 0.03, sx * 0.55, 0, sz * 0.27, "M_matte_black", 0.004)
    box("book", 0.24, 0.035, 0.3, -0.3, 0.42, 0.05, "M_book_b", 0.004)
    box("book2", 0.22, 0.03, 0.28, -0.29, 0.455, 0.04, "M_book_c", 0.004)
    cyl("vase", 0.06, 0.2, 0.32, 0.42, -0.06, "M_ceramic", 24, r2=0.04)
    sphere("flowers", 0.09, 0.32, 0.66, -0.06, "M_leaf", 1.2, 0.8, 1.2, 12)

@item
def tv_unit():
    box("cab", 2.0, 0.46, 0.45, 0, 0.08, 0, "M_walnut", 0.006)
    for i in range(4):
        box("door%d" % i, 0.485, 0.4, 0.01, -0.75 + i * 0.5, 0.11, 0.226, "M_oak", 0.003)
        box("grip%d" % i, 0.2, 0.012, 0.015, -0.75 + i * 0.5, 0.47, 0.232, "M_matte_black", 0.002)
    for sx in (-1, 1):
        box("foot", 0.05, 0.08, 0.36, sx * 0.9, 0, 0, "M_matte_black", 0.004)
    # soundbar + console + plant
    box("soundbar", 0.9, 0.06, 0.09, 0, 0.54, 0.1, "M_mesh_black", 0.015, 3)
    box("console", 0.26, 0.06, 0.3, 0.72, 0.54, 0.0, "M_plastic_white", 0.01, 3)
    box("console_led", 0.2, 0.004, 0.004, 0.72, 0.565, 0.152, "M_led_blue", 0)

@item
def tv():
    """65-inch TV, screen 1.44 x 0.81 m, its bottom edge at y=0, mounted on a wall at z=0."""
    box("bezel", 1.47, 0.84, 0.035, 0, 0, 0.02, "M_matte_black", 0.004)
    box("back", 1.2, 0.6, 0.04, 0, 0.12, -0.02, "M_matte_black", 0.01)
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, -0.0385, 0.42))
    s = bpy.context.active_object; s.name = "Screen"
    s.rotation_euler = (math.pi / 2, 0, 0); s.scale = (1.44, 0.81, 1)
    bpy.ops.object.transform_apply(rotation=True, scale=True)
    s.data.materials.append(M("M_screen"))

@item
def rug():
    box("rug", 2.6, 0.012, 1.8, 0, 0, 0, "M_rug", 0.004)

@item
def floor_lamp():
    cyl("base", 0.16, 0.025, 0, 0, 0, "M_matte_black", 32, bevel=0.005)
    cyl("pole", 0.012, 1.5, 0, 0.02, 0, "M_brass", 12)
    cyl("shade", 0.22, 0.3, 0, 1.38, 0, "M_linen", 32, r2=0.16)
    sphere("bulb", 0.05, 0, 1.45, 0, "M_lamp_glow")

@item
def pendant_lamp():
    cyl("cord", 0.004, 0.8, 0, -0.8, 0, "M_matte_black", 8)
    cyl("shade", 0.2, 0.18, 0, -0.98, 0, "M_brass", 32, r2=0.03)
    sphere("bulb", 0.05, 0, -0.98, 0, "M_lamp_glow")

@item
def plant():
    cyl("pot", 0.2, 0.42, 0, 0, 0, "M_terracotta", 32, r2=0.24, bevel=0.01)
    cyl("soil", 0.22, 0.02, 0, 0.4, 0, "M_soil", 24)
    import random
    R = random.Random(5)
    for i in range(26):
        a = R.uniform(0, math.tau); h = R.uniform(0.6, 1.5); rr = R.uniform(0.05, 0.35)
        lf = sphere("leaf%d" % i, 0.16, math.cos(a) * rr, h, math.sin(a) * rr, "M_leaf", 1.0, 0.18, 0.45, 10)
        lf.rotation_euler = (R.uniform(-0.6, 0.6), R.uniform(-0.6, 0.6), a)
    cyl("stem", 0.012, 1.2, 0, 0.4, 0, "M_leaf", 6)

@item
def bookshelf():
    w, h, d = 1.2, 2.0, 0.36
    box("left", 0.03, h, d, -w / 2, 0, 0, "M_oak", 0.003)
    box("right", 0.03, h, d, w / 2, 0, 0, "M_oak", 0.003)
    box("backp", w, h, 0.01, 0, 0, -d / 2, "M_white_lacquer", 0)
    import random
    R = random.Random(9)
    for s in range(6):
        y = s * 0.38
        box("shelf%d" % s, w, 0.025, d, 0, y, 0, "M_oak", 0.003)
        if s == 5:
            break
        x = -w / 2 + 0.05
        while x < w / 2 - 0.12:
            bw = R.uniform(0.025, 0.05); bh = R.uniform(0.2, 0.31)
            if R.random() < 0.12:
                x += 0.12; continue
            box("bk", bw, bh, R.uniform(0.18, 0.24), x + bw / 2, y + 0.025, 0.02, R.choice(("M_book_a", "M_book_b", "M_book_c", "M_matte_black", "M_linen")), 0.002)
            x += bw + 0.003

@item
def wall_art():
    box("frame", 1.0, 0.7, 0.03, 0, 0, 0.015, "M_matte_black", 0.003)
    box("canvas", 0.92, 0.62, 0.01, 0, 0.04, 0.032, "M_art", 0)

@item
def curtains():
    for sx in (-1, 1):
        for i in range(7):
            cyl("fold", 0.05, 2.5, sx * (0.9 + i * 0.07), 0.05, 0.0 + (i % 2) * 0.03, "M_linen", 12)
    cyl("rod", 0.015, 2.4, 0, 2.6, 0.0, "M_brass", 12, axis="X")

# ------------------------------------------------------------------ dining / kitchen
@item
def dining_table():
    box("top", 1.9, 0.045, 0.95, 0, 0.725, 0, "M_walnut", 0.008)
    for sx in (-1, 1):
        box("legA", 0.06, 0.725, 0.06, sx * 0.85, 0, 0.38, "M_walnut", 0.004)
        box("legB", 0.06, 0.725, 0.06, sx * 0.85, 0, -0.38, "M_walnut", 0.004)
    box("runner", 1.2, 0.004, 0.32, 0, 0.77, 0, "M_linen", 0)
    cyl("bowl", 0.16, 0.08, 0, 0.774, 0, "M_ceramic", 32, r2=0.1)
    for i, m in enumerate(("M_food_red", "M_food_green", "M_juice", "M_food_red")):
        sphere("fruit", 0.04, -0.05 + (i % 2) * 0.09, 0.84, -0.04 + (i // 2) * 0.08, m, seg=12)

@item
def dining_chair():
    for sx in (-1, 1):
        cyl("legF", 0.018, 0.45, sx * 0.2, 0, 0.2, "M_walnut", 12, r2=0.014)
        cyl("legB", 0.018, 0.9, sx * 0.2, 0, -0.2, "M_walnut", 12, r2=0.014)
    box("seat", 0.46, 0.07, 0.46, 0, 0.44, 0, "M_fabric_sand", 0.025, 3)
    box("back", 0.44, 0.3, 0.04, 0, 0.6, -0.21, "M_walnut", 0.01)

@item
def base_cabinet():
    """0.6 m kitchen base module (worktop is a separate stretched box in Godot)."""
    box("body", 0.6, 0.78, 0.58, 0, 0.1, 0, "M_white_lacquer", 0.003)
    box("plinth", 0.6, 0.1, 0.52, 0, 0, -0.03, "M_matte_black", 0)
    box("door", 0.594, 0.74, 0.018, 0, 0.12, 0.299, "M_white_lacquer", 0.003)
    box("handle", 0.3, 0.012, 0.02, 0, 0.82, 0.318, "M_steel", 0.003)

@item
def sink_cabinet():
    box("body", 0.8, 0.78, 0.58, 0, 0.1, 0, "M_white_lacquer", 0.003)
    box("plinth", 0.8, 0.1, 0.52, 0, 0, -0.03, "M_matte_black", 0)
    for sx in (-1, 1):
        box("door", 0.394, 0.74, 0.018, sx * 0.2, 0.12, 0.299, "M_white_lacquer", 0.003)
        box("handle", 0.012, 0.25, 0.02, sx * 0.03, 0.55, 0.318, "M_steel", 0.003)
    # basin sits in the worktop (worktop top at 0.92)
    box("basin", 0.56, 0.02, 0.42, 0, 0.905, 0.0, "M_steel", 0.01)
    box("basin_in", 0.5, 0.01, 0.36, 0, 0.9, 0.0, "M_mesh_black", 0)
    cyl("tap", 0.018, 0.32, 0, 0.92, -0.24, "M_chrome", 16)
    cyl("spout", 0.013, 0.24, 0, 1.22, -0.13, "M_chrome", 12, axis="Z")
    cyl("lever", 0.008, 0.1, 0.05, 1.12, -0.24, "M_chrome", 8, axis="X")

@item
def hob_cabinet():
    box("body", 0.6, 0.78, 0.58, 0, 0.1, 0, "M_white_lacquer", 0.003)
    box("plinth", 0.6, 0.1, 0.52, 0, 0, -0.03, "M_matte_black", 0)
    box("oven", 0.58, 0.58, 0.02, 0, 0.18, 0.3, "M_matte_black", 0.004)
    box("oven_glass", 0.48, 0.32, 0.005, 0, 0.3, 0.312, "M_glass", 0)
    box("oven_handle", 0.46, 0.02, 0.03, 0, 0.7, 0.33, "M_steel", 0.005)
    box("hob", 0.58, 0.006, 0.52, 0, 0.922, 0, "M_screen", 0.002)
    for sx in (-1, 1):
        for sz in (-1, 1):
            cyl("ring", 0.08 if sz > 0 else 0.1, 0.002, sx * 0.14, 0.928, sz * 0.12, "M_granite", 32)

@item
def wall_cabinet():
    box("body", 0.6, 0.7, 0.34, 0, 0, 0, "M_white_lacquer", 0.003)
    box("door", 0.594, 0.69, 0.018, 0, 0.005, 0.179, "M_white_lacquer", 0.003)
    box("handle", 0.3, 0.012, 0.02, 0, 0.04, 0.198, "M_steel", 0.003)

@item
def range_hood():
    box("hood", 0.7, 0.12, 0.5, 0, 0, 0.0, "M_steel", 0.01)
    cyl("chimney", 0.14, 0.7, 0, 0.12, -0.08, "M_steel", 4)
    box("lightbar", 0.5, 0.005, 0.05, 0, -0.003, 0.18, "M_lamp_glow", 0)

@item
def fridge():
    """Tall stainless fridge. FridgeDoor's origin is its hinge (left edge, front) - rotate it on y to open.
    Food on the shelves is visible when the door swings open."""
    w, h, d = 0.8, 1.9, 0.7
    box("body", w, h - 0.04, d - 0.06, 0, 0.04, -0.03, "M_steel", 0.01)
    box("inner", w - 0.06, h - 0.16, 0.02, 0, 0.1, -d / 2 + 0.02, "M_plastic_white", 0)
    box("feet", w - 0.04, 0.04, d - 0.1, 0, 0, -0.03, "M_rubber", 0)
    box("lining", w - 0.06, h - 0.16, d - 0.14, 0, 0.1, -0.02, "M_plastic_white", 0)
    box("light", 0.3, 0.02, 0.04, 0, h - 0.1, 0.1, "M_fridge_light", 0)
    for i, y in enumerate((0.45, 0.85, 1.25, 1.6)):
        box("shelf%d" % i, w - 0.08, 0.012, d - 0.2, 0, y, 0.04, "M_glass", 0.002)
    # food: rice bowl, juice, milk, eggs box, cans, fruit, cake
    cyl("rice_bowl", 0.1, 0.08, -0.2, 0.86, 0.06, "M_ceramic", 24, r2=0.07)
    sphere("rice", 0.09, -0.2, 0.95, 0.06, "M_food_rice", 1, 0.35, 1, 16)
    cyl("juice", 0.045, 0.26, 0.15, 0.46, 0.12, "M_juice", 20)
    cyl("milk", 0.045, 0.24, 0.25, 0.46, 0.0, "M_milk", 20)
    for i in range(4):
        cyl("can%d" % i, 0.033, 0.12, -0.26 + i * 0.075, 0.46, 0.14, "M_red_can" if i % 2 else "M_green_can", 16)
    box("eggs", 0.26, 0.07, 0.11, 0.12, 1.26, 0.05, "M_food_bread", 0.01)
    for i in range(5):
        sphere("apple%d" % i, 0.038, -0.25 + i * 0.07, 1.3, 0.1, "M_food_red" if i % 2 else "M_food_green", seg=12)
    cyl("cake", 0.1, 0.08, 0.15, 1.61, 0.05, "M_food_bread", 24)
    box("veg_drawer", w - 0.1, 0.28, d - 0.2, 0, 0.12, 0.02, "M_glass", 0.01)
    door = empty("FridgeDoor", -w / 2, 0.04, d / 2 - 0.02)
    box("door_panel", w, h - 0.04, 0.05, w / 2, 0, 0.0, "M_steel", 0.012, parent=door)
    box("door_lining", w - 0.08, h - 0.2, 0.06, w / 2, 0.08, -0.05, "M_plastic_white", 0.01, parent=door)
    for y in (0.4, 0.8, 1.2):
        box("bin", w - 0.12, 0.08, 0.08, w / 2, y, -0.1, "M_glass", 0.005, parent=door)
        for i in range(3):
            cyl("bottle", 0.03, 0.24, w / 2 - 0.2 + i * 0.2, y + 0.01, -0.1, ("M_water", "M_juice", "M_green_can")[i], 14, parent=door)
    box("handle", 0.025, 0.9, 0.04, w - 0.06, 0.6, 0.06, "M_chrome", 0.008, parent=door)
    box("display", 0.12, 0.08, 0.004, w / 2, 1.35, 0.027, "M_led_blue", 0, parent=door)

@item
def microwave():
    box("body", 0.5, 0.3, 0.38, 0, 0, 0, "M_steel", 0.01)
    door = empty("MicroDoor", -0.25, 0.01, 0.19)
    box("door", 0.36, 0.28, 0.02, 0.18, 0, 0, "M_screen", 0.004, parent=door)
    box("panel", 0.12, 0.26, 0.005, 0.18, 0.02, 0.192 - 0.19, "M_matte_black", 0)
    box("pad", 0.1, 0.18, 0.004, 0.19, 0.05, 0.195, "M_led_blue", 0)

@item
def kettle():
    cyl("body", 0.08, 0.2, 0, 0.02, 0, "M_steel", 24, r2=0.07)
    cyl("base", 0.09, 0.02, 0, 0, 0, "M_matte_black", 24)
    box("handle", 0.02, 0.16, 0.06, -0.1, 0.04, 0, "M_matte_black", 0.008)

@item
def plate_food():
    cyl("plate", 0.12, 0.015, 0, 0, 0, "M_ceramic", 32, r2=0.1)
    sphere("rice", 0.075, -0.02, 0.025, 0, "M_food_rice", 1.2, 0.35, 1, 16)
    for i in range(3):
        sphere("plantain%d" % i, 0.03, 0.06, 0.03, -0.04 + i * 0.035, "M_food_bread", 1.6, 0.4, 0.8, 10)
    sphere("salad", 0.03, -0.04, 0.04, 0.06, "M_food_green", 1.3, 0.6, 1, 10)

@item
def juice_glass():
    cyl("glass", 0.035, 0.13, 0, 0, 0, "M_glass", 20, r2=0.04)
    cyl("juice", 0.031, 0.1, 0, 0.005, 0, "M_juice", 20, r2=0.036)

# ------------------------------------------------------------------ bedroom
@item
def bed():
    w, l = 1.7, 2.15
    box("frame", w + 0.08, 0.3, l, 0, 0.08, 0, "M_walnut", 0.01)
    box("mattress", w, 0.24, l - 0.1, 0, 0.36, 0.04, "M_linen", 0.06, 4)
    box("duvet", w + 0.04, 0.08, l - 0.7, 0, 0.56, 0.32, "M_fabric_navy", 0.04, 4)
    box("fold", w + 0.04, 0.09, 0.3, 0, 0.56, -0.2, "M_linen", 0.04, 4)
    for sx in (-1, 1):
        box("pillow", 0.66, 0.16, 0.42, sx * 0.4, 0.6, -l / 2 + 0.32, "M_linen", 0.07, 4)
        cyl("foot", 0.025, 0.08, sx * w / 2, 0, l / 2 - 0.08, "M_matte_black", 12)
        cyl("foot", 0.025, 0.08, sx * w / 2, 0, -l / 2 + 0.08, "M_matte_black", 12)
    box("headboard", w + 0.3, 1.2, 0.1, 0, 0.08, -l / 2 - 0.02, "M_fabric_grey", 0.04, 4)

@item
def nightstand():
    box("body", 0.5, 0.5, 0.4, 0, 0.06, 0, "M_walnut", 0.006)
    box("drawer", 0.46, 0.2, 0.01, 0, 0.32, 0.2, "M_oak", 0.003)
    box("grip", 0.14, 0.012, 0.015, 0, 0.42, 0.208, "M_brass", 0.002)
    legs4(0.5, 0.4, 0.06, 0.04, "M_matte_black", 0.012, False)
    cyl("lamp_base", 0.07, 0.25, 0.1, 0.56, -0.02, "M_ceramic", 24, r2=0.05)
    cyl("lamp_shade", 0.13, 0.17, 0.1, 0.8, -0.02, "M_linen", 24, r2=0.1)
    sphere("bulb", 0.035, 0.1, 0.86, -0.02, "M_lamp_glow")

@item
def wardrobe():
    w, h, d = 1.8, 2.3, 0.6
    box("body", w, h, d, 0, 0, 0, "M_white_lacquer", 0.004)
    for sx, nm in ((-1, "WardrobeDoorL"), (1, "WardrobeDoorR")):
        hinge = empty(nm, sx * w / 2, 0.02, d / 2 + 0.01)
        box("leaf", w / 2 - 0.006, h - 0.04, 0.02, -sx * (w / 4), 0, 0, "M_oak", 0.003, parent=hinge)
        box("grip", 0.015, 0.5, 0.02, -sx * (w / 2 - 0.08), 0.9, 0.02, "M_brass", 0.003, parent=hinge)

# ------------------------------------------------------------------ doors / office
@item
def door():
    """Front door: frame 1.1 x 2.3 m standing on y=0, face at z=0. DoorLeaf hinge is on the left."""
    box("jambL", 0.1, 2.3, 0.18, -0.55, 0, 0, "M_matte_black", 0.004)
    box("jambR", 0.1, 2.3, 0.18, 0.55, 0, 0, "M_matte_black", 0.004)
    box("head", 1.2, 0.12, 0.18, 0, 2.3, 0, "M_matte_black", 0.004)
    box("step", 1.6, 0.06, 0.6, 0, 0, 0.32, "M_concrete", 0.01)
    box("mat", 0.9, 0.012, 0.5, 0, 0.06, 0.34, "M_rug", 0.003)
    box("lamp", 0.12, 0.22, 0.1, 0.78, 1.95, 0.1, "M_matte_black", 0.01)
    box("lamp_glow", 0.08, 0.16, 0.02, 0.78, 1.98, 0.15, "M_lamp_glow", 0)
    leaf = empty("DoorLeaf", -0.5, 0.0, 0.02)
    box("panel", 1.0, 2.28, 0.055, 0.5, 0.01, 0, "M_walnut", 0.006, parent=leaf)
    for i in range(3):
        box("groove", 0.86, 0.012, 0.004, 0.5, 0.5 + i * 0.6, 0.029, "M_matte_black", 0, parent=leaf)
    box("glass", 0.12, 1.4, 0.006, 0.18, 0.5, 0.029, "M_glass", 0, parent=leaf)
    box("pull", 0.03, 0.8, 0.05, 0.86, 0.7, 0.06, "M_brass", 0.01, parent=leaf)

@item
def reception_desk():
    box("front", 2.8, 1.08, 0.08, 0, 0, 0.32, "M_walnut", 0.01)
    box("top", 3.0, 0.04, 0.9, 0, 1.08, 0.0, "M_marble", 0.006)
    box("work", 2.8, 0.03, 0.6, 0, 0.74, -0.1, "M_white_lacquer", 0.004)
    box("strip", 2.7, 0.02, 0.01, 0, 0.05, 0.365, "M_lamp_glow", 0)
    box("monitor", 0.55, 0.33, 0.03, -0.6, 0.85, -0.2, "M_matte_black", 0.004)
    box("monitor_glow", 0.52, 0.3, 0.004, -0.6, 0.865, -0.183, "M_led_blue", 0)

@item
def office_chair():
    cyl("base", 0.3, 0.04, 0, 0.04, 0, "M_matte_black", 5)
    cyl("gas", 0.03, 0.36, 0, 0.08, 0, "M_chrome", 12)
    box("seat", 0.5, 0.09, 0.48, 0, 0.44, 0, "M_mesh_black", 0.03, 3)
    box("back", 0.46, 0.6, 0.05, 0, 0.58, -0.25, "M_mesh_black", 0.03, 3)

@item
def vending_machine():
    box("body", 0.9, 1.9, 0.8, 0, 0, 0, "M_red_can", 0.02, 3)
    box("glass", 0.62, 1.4, 0.01, -0.1, 0.35, 0.405, "M_glass", 0)
    for r in range(5):
        for c in range(5):
            cyl("item", 0.03, 0.12, -0.36 + c * 0.13, 0.42 + r * 0.27, 0.2, ("M_green_can", "M_red_can", "M_juice", "M_water", "M_milk")[(r + c) % 5], 12)
    box("pad", 0.16, 0.4, 0.01, 0.33, 0.9, 0.405, "M_matte_black", 0.004)
    box("slot", 0.6, 0.16, 0.02, -0.1, 0.12, 0.405, "M_matte_black", 0.004)
    box("light", 0.6, 0.02, 0.02, -0.1, 1.76, 0.39, "M_fridge_light", 0)

@item
def water_cooler():
    box("body", 0.32, 1.0, 0.32, 0, 0, 0, "M_plastic_white", 0.02, 3)
    cyl("bottle", 0.14, 0.42, 0, 1.0, 0, "M_water", 24)
    box("tap", 0.06, 0.05, 0.04, 0, 0.8, 0.18, "M_led_blue", 0.005)

@item
def lounge_bench():
    box("seat", 1.8, 0.14, 0.6, 0, 0.32, 0, "M_leather_black", 0.04, 3)
    box("base", 1.7, 0.32, 0.5, 0, 0, 0, "M_steel", 0.005)

@item
def bath_vanity():
    box("cab", 1.0, 0.55, 0.48, 0, 0.3, 0, "M_walnut", 0.005)
    box("top", 1.0, 0.03, 0.5, 0, 0.85, 0, "M_marble", 0.004)
    cyl("basin", 0.2, 0.12, 0, 0.88, 0.0, "M_ceramic", 32, r2=0.17)
    cyl("tap", 0.012, 0.22, 0, 0.88, -0.2, "M_chrome", 12)
    box("mirror", 0.9, 0.8, 0.02, 0, 1.15, -0.23, "M_chrome", 0.004)
