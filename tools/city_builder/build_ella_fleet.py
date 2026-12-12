"""Ella's hire fleet: convoy cars, a private jet and a superyacht.
blender --background --factory-startup --python build_ella_fleet.py -- assets/world/landly_city/models
Writes <out>/ella_fleet/<id>.glb. Cars reuse the detailed traffic-car builder (vehicles_pro) with Ella's
paint schemes plus security dressing (emerald light bars, push bars, antennas). Everything faces +Z in Godot.
Jet and yacht are built from shaped primitives; the yacht has a "Deck" marker where Ella stands."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
from citylib import reset_scene, export_glb, material
import vehicles_pro as vp

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/fleet"
DIR = os.path.join(OUT, "ella_fleet")
os.makedirs(DIR, exist_ok=True)

def paints():
    material("ella_black", color=(0.012, 0.013, 0.016), rough=0.12, metal=0.75)
    material("ella_pearl", color=(0.9, 0.91, 0.93), rough=0.15, metal=0.55)
    material("ella_emerald", color=(0.02, 0.42, 0.2), rough=0.18, metal=0.7)
    material("ella_gunmetal", color=(0.1, 0.11, 0.12), rough=0.35, metal=0.8)
    material("ella_glow", color=(0.1, 1.0, 0.45), emit_color=(0.1, 1.0, 0.45), emit=6.0, rough=0.2)
    material("ella_blue_glow", color=(0.2, 0.5, 1.0), emit_color=(0.2, 0.5, 1.0), emit=6.0, rough=0.2)

def dress_car(col, L, W, H, push_bar=True, light_bar=True, antenna=True, beacon="ella_glow"):
    M = vp.Mesh()
    if light_bar:
        vp.box(M, (0, H + 0.04, 0.3), (1.0, 0.07, 0.18), "car_trim")
        vp.box(M, (0, H + 0.06, 0.3), (0.9, 0.05, 0.14), beacon)
    if push_bar:
        for s in (-1, 1):
            vp.box(M, (s * 0.45, 0.62, L / 2 + 0.12), (0.08, 0.5, 0.08), "car_trim")
        vp.box(M, (0, 0.78, L / 2 + 0.14), (1.0, 0.08, 0.08), "car_trim")
        vp.box(M, (0, 0.5, L / 2 + 0.14), (1.1, 0.08, 0.08), "car_trim")
    if antenna:
        for s in (-1, 1):
            vp.box(M, (s * 0.5, H + 0.3, -L / 2 + 0.5), (0.025, 0.6, 0.025), "car_trim")
    for s in (-1, 1):   # emerald underglow strips / grille strobes
        vp.box(M, (s * (W / 2 - 0.06), 0.27, 0.0), (0.012, 0.025, L * 0.45), "ella_glow")
    return M.to_object("dressing", col)

CARS = [
    ("convoy_suv", "suv", "ella_black", dict()),
    ("armored_suv", "suv", "ella_gunmetal", dict(beacon="ella_blue_glow")),
    ("executive_sedan", "sedan", "ella_pearl", dict(push_bar=False, light_bar=False)),
    ("escort_van", "van", "ella_black", dict()),
    ("tactical_pickup", "pickup", "ella_gunmetal", dict(antenna=True)),
    ("emerald_coupe", "hatchback", "ella_emerald", dict(push_bar=False, light_bar=False, antenna=False)),
]

for cid, kind, paint, opts in CARS:
    reset_scene()
    col = bpy.context.scene.collection
    vp.make_materials(); paints()
    body, wheels, dims = vp.build(kind, col, paint)
    L, W, H = dims
    extra = dress_car(col, L, W, H, **opts)
    path = os.path.join(DIR, cid + ".glb")
    export_glb(path, [body, extra] + wheels)
    print("fleet", cid, os.path.getsize(path))

# ------------------------------------------------------------------ primitive helpers (jet, yacht)
def G(x, y, z):
    return (x, -z, y)

def prim(kind, m, loc, scale=(1, 1, 1), rot=(0, 0, 0), smooth=True, **kw):
    getattr(bpy.ops.mesh, "primitive_%s_add" % kind)(**kw)
    o = bpy.context.active_object
    o.location = G(*loc); o.scale = (scale[0], scale[2], scale[1]); o.rotation_euler = rot
    o.data.materials.append(bpy.data.materials[m])
    if smooth:
        for p in o.data.polygons:
            p.use_smooth = True
    return o

def finish(parts, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    parts[0].name = name
    return parts[0]

# ------------------------------------------------------------------ private jet (faces +Z, ~19 m)
reset_scene(); vp.make_materials(); paints()
material("jet_white", color=(0.93, 0.94, 0.95), rough=0.2, metal=0.3)
P = []
P.append(prim("uv_sphere", "jet_white", (0, 2.2, 0), (1.15, 1.2, 9.0), segments=40, ring_count=20))                 # fuselage
P.append(prim("cone", "jet_white", (0, 2.45, -9.6), (1, 1, 1), rot=(math.radians(-90), 0, 0), vertices=32, radius1=0.9, radius2=0.25, depth=3.2))
P.append(prim("uv_sphere", "car_glass", (0, 2.65, 7.4), (0.7, 0.55, 0.9), segments=24, ring_count=12))              # cockpit
for sx in (-1, 1):
    for k in range(8):                                                                                               # cabin windows
        P.append(prim("uv_sphere", "car_glass", (sx * 1.12, 2.45, 4.6 - k * 1.1), (0.05, 0.17, 0.22), segments=10, ring_count=6))
    P.append(prim("cube", "ella_emerald", (sx * 1.13, 1.95, 0.5), (0.02, 0.06, 7.5), smooth=False))                  # cheat line
    P.append(prim("cube", "jet_white", (sx * 4.3, 1.55, -0.6), (3.6, 0.12, 1.4), rot=(0, 0, math.radians(sx * 25)), smooth=False))   # wings
    P.append(prim("cube", "ella_glow", (sx * 7.7, 1.85, -2.2), (0.06, 0.6, 0.5), smooth=False))                       # winglets
    P.append(prim("cylinder", "ella_gunmetal", (sx * 1.7, 2.7, -6.2), (1, 1, 1), rot=(math.radians(90), 0, 0), vertices=24, radius=0.55, depth=2.6))  # engines
    P.append(prim("cylinder", "car_trim", (sx * 1.7, 2.7, -4.88), (1, 1, 1), rot=(math.radians(90), 0, 0), vertices=24, radius=0.45, depth=0.05))
    P.append(prim("cube", "jet_white", (sx * 2.0, 4.5, -10.0), (1.6, 0.08, 0.7), smooth=False))                     # T-tail stabiliser
    P.append(prim("cylinder", "car_chrome", (sx * 1.6, 0.55, -0.6), (1, 1, 1), rot=(0, 0, 0), vertices=10, radius=0.06, depth=1.1))   # main gear
    P.append(prim("cylinder", "tire", (sx * 1.6, 0.3, -0.6), (1, 1, 1), rot=(0, math.radians(90), 0), vertices=16, radius=0.3, depth=0.25))
P.append(prim("cube", "jet_white", (0, 3.6, -9.2), (0.12, 1.5, 1.2), rot=(math.radians(-30), 0, 0), smooth=False))        # fin
P.append(prim("cube", "ella_emerald", (0, 4.0, -9.6), (0.13, 0.5, 0.6), rot=(math.radians(-30), 0, 0), smooth=False))     # BQ fin flash
P.append(prim("cylinder", "car_chrome", (0, 0.65, 6.4), (1, 1, 1), vertices=10, radius=0.05, depth=1.0))
P.append(prim("cylinder", "tire", (0, 0.25, 6.4), (1, 1, 1), rot=(0, math.radians(90), 0), vertices=16, radius=0.22, depth=0.2))
P.append(prim("cube", "car_trim", (-1.13, 1.6, 5.6), (0.03, 0.8, 0.45), smooth=False))                             # airstair door
jet = finish(P, "PrivateJet")
export_glb(os.path.join(DIR, "private_jet.glb"))
print("fleet private_jet")

# ------------------------------------------------------------------ superyacht (faces +Z, ~30 m)
reset_scene(); vp.make_materials(); paints()
material("yacht_hull", color=(0.96, 0.96, 0.97), rough=0.18, metal=0.2)
material("yacht_teak", color=(0.45, 0.28, 0.14), rough=0.6)
material("yacht_dark", color=(0.03, 0.035, 0.04), rough=0.2, metal=0.5)
material("pool_water", color=(0.1, 0.6, 0.75), emit_color=(0.05, 0.4, 0.5), emit=0.6, rough=0.05)
P = []
hull = prim("cube", "yacht_hull", (0, 1.1, 0), (3.2, 1.4, 14.0), subdivs=0) if False else None
bpy.ops.mesh.primitive_cube_add(); hull = bpy.context.active_object
hull.data.materials.append(bpy.data.materials["yacht_hull"])
import bmesh
bm = bmesh.new(); bm.from_mesh(hull.data)
for v in bm.verts:
    gx, gz, gy = v.co.x, -v.co.y, v.co.z   # blender -> godot
    z = gz * 14.0
    x = gx * 3.2 * (1.0 - max(0.0, z / 14.0) ** 2 * 0.92)          # pointed bow
    y = (gy + 1.0) * 1.3 - 0.3
    if gy < 0:
        x *= 0.55                                                   # V hull keel
    v.co = Vector(G(x, y, z))
bm.to_mesh(hull.data); bm.free()
mod = hull.modifiers.new("s", "SUBSURF"); mod.levels = 2
bpy.context.view_layer.objects.active = hull; bpy.ops.object.modifier_apply(modifier="s")
for p in hull.data.polygons:
    p.use_smooth = True
P.append(hull)
P.append(prim("cube", "yacht_teak", (0, 2.32, -1.0), (2.9, 0.04, 11.5), smooth=False))                             # main deck
P.append(prim("cube", "yacht_hull", (0, 3.4, -1.5), (2.4, 1.05, 6.5)))                                               # superstructure 1
P.append(prim("cube", "yacht_dark", (0, 3.45, -1.5), (2.42, 0.45, 6.3), smooth=False))                              # window band
P.append(prim("cube", "yacht_hull", (0, 4.8, -2.4), (1.9, 0.5, 4.2)))                                                # bridge deck
P.append(prim("cube", "yacht_dark", (0, 4.85, 1.0), (1.85, 0.42, 0.9), rot=(math.radians(-35), 0, 0), smooth=False)) # bridge windscreen
P.append(prim("cube", "yacht_hull", (0, 5.7, -3.4), (1.4, 0.12, 2.6), smooth=False))                                 # sun deck hardtop
P.append(prim("cylinder", "yacht_dark", (0, 6.4, -3.6), (1, 1, 1), vertices=16, radius=0.35, depth=1.2))             # radar mast
P.append(prim("cube", "ella_glow", (0, 6.95, -3.6), (0.9, 0.05, 0.08), smooth=False))
P.append(prim("cube", "pool_water", (0, 2.4, -10.0), (1.6, 0.06, 1.6), smooth=False))                               # aft jacuzzi
P.append(prim("cube", "yacht_teak", (0, 2.36, 9.0), (1.4, 0.05, 2.2), smooth=False))                                 # bow lounge
for sx in (-1, 1):
    P.append(prim("cube", "ella_emerald", (sx * 2.85, 1.5, -1.0), (0.03, 0.12, 11.0), smooth=False))                # hull stripe
    P.append(prim("cube", "car_chrome", (sx * 2.85, 2.85, -1.0), (0.03, 0.03, 11.0), smooth=False))                 # rail
    for k in range(5):
        P.append(prim("cube", "yacht_dark", (sx * 2.5, 1.7, 4.0 - k * 2.6), (0.02, 0.18, 0.8), smooth=False))        # hull windows
yacht = finish(P, "Superyacht")
deck = bpy.data.objects.new("Deck", None); bpy.context.scene.collection.objects.link(deck); deck.location = G(0, 2.36, 8.4)
export_glb(os.path.join(DIR, "superyacht.glb"))
print("fleet superyacht")
print("FLEET DONE")
