"""Detailed Landly City vehicles (Blender modelling with bevels, cut wheel arches and real wheels).

Replaces the flat-panel cars of vehicles.py for traffic and parked cars.
Coordinates in this file are Godot-style: x = right, y = up, z = forward (car faces +Z),
converted to Blender axes when the mesh is made.  Every vehicle stands on y=0 centred on x=z=0.

build(kind, collection, paint=None) -> (body_object, [wheel objects], (L, W, H))
  * body uses material "car_paint" for the recolourable paint (city_life.gd swaps it)
  * wheels are separate objects named wheel_FL / wheel_FR / wheel_RL / wheel_RR with their origin
    on the axle so the game can spin them
join_parked(...) merges a built vehicle into one object for parked cars baked into the city."""
import math
import bpy, bmesh
from mathutils import Vector, Matrix
from citylib import material, MATS

KINDS = ("sedan", "hatchback", "suv", "taxi", "van", "pickup", "bus")

def make_materials():
    material("car_paint", color=(0.85, 0.85, 0.86), rough=0.22, metal=0.6)
    material("taxi_yellow", color=(0.96, 0.74, 0.06), rough=0.25, metal=0.45)
    material("bus_paint", color=(0.08, 0.36, 0.62), rough=0.3, metal=0.4)
    material("bus_white", color=(0.94, 0.95, 0.96), rough=0.3, metal=0.25)
    material("car_glass", color=(0.04, 0.07, 0.10), rough=0.05, metal=0.7)
    material("car_trim", color=(0.035, 0.035, 0.04), rough=0.55)
    material("car_chrome", color=(0.80, 0.81, 0.83), rough=0.12, metal=1.0)
    material("tire", color=(0.025, 0.025, 0.028), rough=0.9)
    material("rim", color=(0.70, 0.71, 0.74), rough=0.22, metal=0.95)
    material("brake", color=(0.30, 0.30, 0.32), rough=0.5, metal=0.7)
    material("headlight", color=(1.0, 0.98, 0.92), emit_color=(1.0, 0.96, 0.88), emit=3.0, rough=0.1)
    material("drl", color=(0.85, 0.95, 1.0), emit_color=(0.8, 0.92, 1.0), emit=5.0, rough=0.1)
    material("taillight", color=(0.45, 0.01, 0.01), emit_color=(0.9, 0.02, 0.02), emit=1.4, rough=0.2)
    material("indicator", color=(1.0, 0.55, 0.05), emit_color=(1.0, 0.5, 0.05), emit=1.2, rough=0.3)
    material("plate", color=(0.93, 0.93, 0.90), rough=0.6)
    material("bus_sign", color=(0.04, 0.04, 0.04), emit_color=(1.0, 0.62, 0.1), emit=2.5)
    material("taxi_sign", color=(1.0, 0.95, 0.75), emit_color=(1.0, 0.9, 0.6), emit=2.0)
    material("checker", color=(0.05, 0.05, 0.05), rough=0.5)
    material("interior", color=(0.08, 0.08, 0.09), rough=0.8)

def G(p):
    """Godot (x, y, z) -> Blender (x, -z, y)."""
    return Vector((p[0], -p[2], p[1]))

# ------------------------------------------------------------------ mesh helpers
class Mesh:
    """Collects bmesh geometry with per-face material names."""
    def __init__(self):
        self.bm = bmesh.new()
        self.mats = []
    def mi(self, name):
        if name not in self.mats:
            self.mats.append(name)
        return self.mats.index(name)
    def face(self, pts, mat):
        vs = [self.bm.verts.new(G(p)) for p in pts]
        f = self.bm.faces.new(vs)
        f.material_index = self.mi(mat)
        return f
    def to_object(self, name, col, smooth_angle=38.0, mods=None):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(bpy.data.materials[m])
        ob = bpy.data.objects.new(name, me)
        col.objects.link(ob)
        return ob

def profile_solid(M, prof, hw, mats_top, mat_cap, mat_bottom=None):
    """Extrude a closed side profile [(z, y)...] across x.  hw(z, y) = half width at that point
    (lets bodies tuck in at the bottom, narrow at the roof and round off in plan).
    mats_top[i] = material of the strip between point i and i+1."""
    n = len(prof)
    R = [(hw(z, y), y, z) for (z, y) in prof]
    L = [(-hw(z, y), y, z) for (z, y) in prof]
    M.face(R, mat_cap)
    M.face(list(reversed(L)), mat_cap)
    for i in range(n):
        j = (i + 1) % n
        m = mats_top[i % len(mats_top)]
        M.face([L[i], L[j], R[j], R[i]], m if m else (mat_bottom or mat_cap))

def box(M, c, s, mat, mats=None):
    """Axis box at c with size s; mats may override 'top', 'front' (+z), 'back', 'side', 'bottom'."""
    x, y, z = c; hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
    mats = mats or {}
    P = lambda a, b, d: (x + a * hx, y + b * hy, z + d * hz)
    M.face([P(-1, 1, -1), P(-1, 1, 1), P(1, 1, 1), P(1, 1, -1)], mats.get("top", mat))
    M.face([P(-1, -1, -1), P(1, -1, -1), P(1, -1, 1), P(-1, -1, 1)], mats.get("bottom", mat))
    M.face([P(-1, -1, 1), P(1, -1, 1), P(1, 1, 1), P(-1, 1, 1)], mats.get("front", mat))
    M.face([P(1, -1, -1), P(-1, -1, -1), P(-1, 1, -1), P(1, 1, -1)], mats.get("back", mat))
    M.face([P(1, -1, 1), P(1, -1, -1), P(1, 1, -1), P(1, 1, 1)], mats.get("side", mat))
    M.face([P(-1, -1, -1), P(-1, -1, 1), P(-1, 1, 1), P(-1, 1, -1)], mats.get("side", mat))

def quad(M, a, b, c, d, mat):
    M.face([a, b, c, d], mat)

def add_bevel(ob, width, segments=3, angle=35.0):
    md = ob.modifiers.new("bevel", "BEVEL")
    md.width = width; md.segments = segments
    md.limit_method = "ANGLE"; md.angle_limit = math.radians(angle)
    md.harden_normals = False
    md.use_clamp_overlap = True
    return md

def apply_all(ob):
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    ob.select_set(True)
    for md in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=md.name)

def smooth(ob, angle=38.0):
    me = ob.data
    for p in me.polygons:
        p.use_smooth = True
    try:
        me.set_sharp_from_angle(angle=math.radians(angle))
    except Exception:
        pass

def cutter_cyl(col, name, center, r, depth, mat="car_trim", axis="x"):
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=r, depth=depth, location=G(center))
    ob = bpy.context.active_object
    ob.name = name
    if axis == "x":
        ob.rotation_euler = (0, math.radians(90), 0)
    ob.data.materials.append(bpy.data.materials[mat])
    for c in ob.users_collection:
        c.objects.unlink(ob)
    col.objects.link(ob)
    return ob

def cutter_box(col, name, center, size, mat="car_trim"):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=G(center))
    ob = bpy.context.active_object
    ob.name = name
    ob.scale = (size[0], size[2], size[1])
    ob.data.materials.append(bpy.data.materials[mat])
    for c in ob.users_collection:
        c.objects.unlink(ob)
    col.objects.link(ob)
    return ob

def boolean_cut(ob, cutters):
    for k, ct in enumerate(cutters):
        md = ob.modifiers.new("cut%d" % k, "BOOLEAN")
        md.operation = "DIFFERENCE"; md.solver = "EXACT"; md.object = ct
        md.material_mode = "TRANSFER"
    apply_all(ob)
    for ct in cutters:
        me = ct.data
        bpy.data.objects.remove(ct, do_unlink=True)
        if me.users == 0:
            bpy.data.meshes.remove(me)

def join(objs, name):
    objs = [o for o in objs if o is not None]
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = name
    ob.data.name = name
    return ob

# ------------------------------------------------------------------ wheels
def make_wheel(col, name, x, z, r, w, rim_mat="rim", spokes=5):
    """Wheel object with its origin on the axle (Godot x along the axle)."""
    M = Mesh()
    out = 1 if x > 0 else -1
    sides = 28
    # tyre: tread with rounded shoulders (profile around the axle)
    prof = [(-w / 2, r * 0.66), (-w / 2, r * 0.9), (-w / 2 + 0.03, r * 0.98), (-w / 2 + 0.06, r),
            (w / 2 - 0.06, r), (w / 2 - 0.03, r * 0.98), (w / 2, r * 0.9), (w / 2, r * 0.66)]
    rings = []
    for k in range(sides):
        a = 2 * math.pi * k / sides
        rings.append([(px * out, math.sin(a) * pr, math.cos(a) * pr) for (px, pr) in prof])
    for k in range(sides):
        A, Bq = rings[k], rings[(k + 1) % sides]
        for i in range(len(prof) - 1):
            M.face([A[i], A[i + 1], Bq[i + 1], Bq[i]], "tire")
    # inner wall disc
    M.face([rings[k][0] for k in range(sides)], "tire")
    # rim: dished barrel + spokes + hub, on the outside face
    xo = out * (w / 2 - 0.035)
    rr = r * 0.66
    lip = [(xo, math.sin(2 * math.pi * k / sides) * rr, math.cos(2 * math.pi * k / sides) * rr) for k in range(sides)]
    lip_in = [(xo - out * 0.05, p[1] * 0.9, p[2] * 0.9) for p in lip]
    for k in range(sides):
        j = (k + 1) % sides
        M.face([lip[k], lip[j], lip_in[j], lip_in[k]], rim_mat)
    back = [(xo - out * 0.08, p[1] * 0.92, p[2] * 0.92) for p in lip]
    M.face(back if out < 0 else list(reversed(back)), "brake")
    # outer rim lip ring between tyre wall and rim
    for k in range(sides):
        j = (k + 1) % sides
        M.face([rings[k][-1], rings[j][-1], lip[j], lip[k]], "tire")
    # spokes
    for s in range(spokes):
        a = 2 * math.pi * s / spokes
        ca, sa = math.cos(a), math.sin(a)
        for side in (-1, 1):
            pass
        tw = 0.035 + r * 0.05
        def P(rad, off, dx):
            # point along spoke direction at radius rad, tangential offset off, axial dx
            return (xo + out * dx - out * 0.02, sa * rad + ca * off, ca * rad - sa * off)
        r0, r1 = r * 0.12, rr * 0.9
        a0, a1 = 0.0, -0.035
        pts_top = [P(r0, -tw * 0.7, a0), P(r1, -tw, a1), P(r1, tw, a1), P(r0, tw * 0.7, a0)]
        pts_bot = [P(r0, -tw * 0.7, a0 - 0.03), P(r1, -tw, a1 - 0.03), P(r1, tw, a1 - 0.03), P(r0, tw * 0.7, a0 - 0.03)]
        M.face(pts_top if out > 0 else list(reversed(pts_top)), rim_mat)
        for i in range(4):
            j = (i + 1) % 4
            M.face([pts_top[i], pts_bot[i], pts_bot[j], pts_top[j]], rim_mat)
    # hub cap
    hub = [(xo + out * 0.005, math.sin(2 * math.pi * k / 12) * r * 0.15, math.cos(2 * math.pi * k / 12) * r * 0.15) for k in range(12)]
    M.face(hub if out > 0 else list(reversed(hub)), "car_chrome")
    ob = M.to_object(name, col)
    smooth(ob, 40)
    # origin on the axle: geometry is built around (0,0,0); place the object at the wheel centre
    ob.location = G((x, r, z))
    return ob

# ------------------------------------------------------------------ details shared by cars
def lights_front(M, W, zf, y, h=0.12, slope=0.0):
    for s in (-1, 1):
        x0, x1 = s * (W / 2 - 0.48), s * (W / 2 - 0.1)
        box(M, ((x0 + x1) / 2, y, zf - 0.02), (abs(x1 - x0), h, 0.06), "headlight", {"top": "car_chrome"})
        box(M, ((x0 + x1) / 2, y - h / 2 - 0.015, zf + 0.008), (abs(x1 - x0), 0.025, 0.04), "drl")
        box(M, (s * (W / 2 - 0.07), y, zf - 0.12), (0.04, h * 0.7, 0.18), "indicator")

def lights_rear(M, W, zr, y, h=0.13, bar=True):
    for s in (-1, 1):
        x0, x1 = s * (W / 2 - 0.46), s * (W / 2 - 0.06)
        box(M, ((x0 + x1) / 2, y, zr + 0.02), (abs(x1 - x0), h, 0.06), "taillight")
        box(M, (s * (W / 2 - 0.03), y, zr + 0.16), (0.05, h * 0.9, 0.3), "taillight")
    if bar:
        box(M, (0, y + h * 0.25, zr + 0.01), (W - 1.0, 0.03, 0.04), "taillight")

def bumper(M, W, z, y, d=0.32, h=0.26, front=True):
    sgn = 1 if front else -1
    box(M, (0, y, z), (W + 0.04, h, d), "car_trim")
    box(M, (0, y + 0.02, z + sgn * d / 2), (0.52, 0.12, 0.012), "plate")
    if front:
        box(M, (0, y - h * 0.15, z + sgn * (d / 2 - 0.02)), (W * 0.5, 0.08, 0.05), "car_trim")

def grille(M, W, zf, y, w=0.9, h=0.2):
    box(M, (0, y, zf - 0.03), (w, h, 0.08), "car_trim")
    box(M, (0, y + h / 2 + 0.01, zf - 0.02), (w + 0.04, 0.025, 0.08), "car_chrome")
    for k in range(3):
        box(M, (0, y - h / 2 + (k + 1) * h / 4, zf + 0.012), (w - 0.06, 0.012, 0.02), "car_chrome")

def mirrors(M, x, y, z, paint):
    for s in (-1, 1):
        box(M, (s * (x + 0.06), y - 0.04, z), (0.12, 0.05, 0.06), "car_trim")
        box(M, (s * (x + 0.16), y, z - 0.02), (0.14, 0.12, 0.08), paint, {"back": "car_glass"})

def door_lines(M, x, y0, y1, zs, mat="car_trim"):
    for s in (-1, 1):
        for z in zs:
            box(M, (s * x, (y0 + y1) / 2, z), (0.012, y1 - y0, 0.012), mat)

def handles(M, x, y, zs):
    for s in (-1, 1):
        for z in zs:
            box(M, (s * x, y, z), (0.02, 0.035, 0.16), "car_chrome")

def pillar(M, chw, y0, y1, z, w, mat="car_trim"):
    """Vertical window pillar strip on both cabin sides, following the cabin's inward lean."""
    for sd in (-1, 1):
        a, b = chw(z, y0) + 0.012, chw(z, y1) + 0.012
        P = [(sd * a, y0, z - w / 2), (sd * a, y0, z + w / 2), (sd * b, y1, z + w / 2), (sd * b, y1, z - w / 2)]
        M.face(P if sd > 0 else list(reversed(P)), mat)

def skirt(M, x, z0, z1, y=0.33):
    for s in (-1, 1):
        box(M, (s * x, y, (z0 + z1) / 2), (0.05, 0.08, z1 - z0), "car_trim")

def windows_side(M, x_of_y, pts, mat="car_glass", out=0.006):
    """Glass panel on both sides; pts = [(z, y)] polygon on the side, x from x_of_y(y)."""
    for s in (-1, 1):
        P = [(s * (x_of_y(y) + out), y, z) for (z, y) in pts]
        M.face(P if s > 0 else list(reversed(P)), mat)

# ------------------------------------------------------------------ vehicle bodies
def _plan_hw(W, L, round_end=0.35):
    """Half width that rounds off the corners in plan and tucks under at the bottom."""
    def hw(z, y):
        base = W / 2
        t = max(0.0, abs(z) - (L / 2 - round_end)) / round_end
        base -= 0.10 * t * t
        if y < 0.42:
            base -= (0.42 - y) * 0.35
        return base
    return hw

def build(kind, col, paint=None):
    make_materials()
    if kind == "taxi":
        paint = "taxi_yellow"
    elif kind == "bus":
        paint = "bus_paint"
    paint = paint or "car_paint"
    fn = {"sedan": _sedan, "taxi": _sedan, "hatchback": _hatch, "suv": _suv,
          "van": _van, "pickup": _pickup, "bus": _bus}[kind]
    return fn(kind, col, paint)

def _finish_body(col, kind, Mb, Md, Mc, paint, bevel=0.07, cutters=()):
    body = Mb.to_object(kind + "_body", col)
    if cutters:
        boolean_cut(body, list(cutters))
    add_bevel(body, bevel, 3, 30)
    apply_all(body)
    smooth(body, 40)
    parts = [body]
    if Mc is not None and len(Mc.bm.faces):
        cab = Mc.to_object(kind + "_cabin", col)
        add_bevel(cab, 0.035, 2, 30)
        apply_all(cab)
        smooth(cab, 40)
        parts.append(cab)
    elif Mc is not None:
        Mc.bm.free()
    det = Md.to_object(kind + "_details", col)
    add_bevel(det, 0.008, 1, 50)
    apply_all(det)
    smooth(det, 50)
    parts.append(det)
    return join(parts, kind)

def arch_cutters(col, W, wz, r, extra=0.07):
    cs = []
    for k, z in enumerate(wz):
        cs.append(cutter_cyl(col, "arch%d" % k, (0, r, z), r + extra, W + 0.6))
    return cs

def wheels_for(col, W, wz, r, w, inset=0.13, rim="rim"):
    out = []
    names = (("wheel_RL", "wheel_RR"), ("wheel_FL", "wheel_FR"))
    for k, z in enumerate(wz):
        front = z > 0
        for s, nm in ((-1, names[1 if front else 0][0]), (1, names[1 if front else 0][1])):
            out.append(make_wheel(col, nm, s * (W / 2 - inset), z, r, w, rim))
    return out

def _sedan(kind, col, paint):
    L, W = 4.6, 1.84
    Mb, Md, Mc = Mesh(), Mesh(), Mesh()
    hw = _plan_hw(W, L)
    lower = [(-2.3, 0.3), (2.22, 0.3), (2.31, 0.42), (2.3, 0.62), (2.16, 0.78), (1.15, 0.92),
             (-1.5, 0.98), (-2.22, 0.92), (-2.31, 0.75), (-2.33, 0.5)]
    profile_solid(Mb, lower, hw, [paint], paint)
    # glasshouse
    cab = [(-1.62, 0.95), (1.18, 0.9), (0.28, 1.41), (-0.82, 1.45)]
    chw = lambda z, y: W / 2 - 0.09 - (y - 0.9) * 0.36
    profile_solid(Mc, cab, chw, ["car_glass", "car_glass", paint, "car_glass"], "car_glass")
    pillar(Md, chw, 0.95, 1.42, -0.18, 0.1)
    _car_details(Md, W, L, paint, belt=0.88, hood_y=0.78, light_y=0.66, rear_y=0.8, doors=[0.15, -1.0], mirror_z=0.95, mirror_y=1.0)
    wz = (-1.4, 1.4); r = 0.34
    cut = arch_cutters(col, W, wz, r)
    ob = _finish_body(col, kind, Mb, Md, Mc, paint, 0.06, cut)
    if kind == "taxi":
        M2 = Mesh()
        box(M2, (0, 1.52, -0.35), (0.85, 0.16, 0.3), "taxi_sign", {"top": "taxi_yellow", "bottom": "car_trim"})
        for s in (-1, 1):
            for k in range(10):
                box(M2, (s * (W / 2 + 0.004), 0.58 + (k % 2) * 0.05, -1.2 + k * 0.24), (0.01, 0.05, 0.12), "checker")
        t = M2.to_object("taxi_extra", col)
        ob = join([ob, t], kind)
    return ob, wheels_for(col, W, wz, r, 0.24), (L, W, 1.45)

def _car_details(Md, W, L, paint, belt, hood_y, light_y, rear_y, doors, mirror_z, mirror_y, grille_w=0.9):
    zf, zr = L / 2, -L / 2
    lights_front(Md, W - 0.12, zf - 0.03, light_y)
    grille(Md, W, zf, light_y - 0.13, grille_w, 0.17)
    bumper(Md, W - 0.06, zf - 0.08, 0.38, 0.3, 0.2, True)
    lights_rear(Md, W - 0.14, zr + 0.04, rear_y - 0.08)
    bumper(Md, W - 0.06, zr + 0.08, 0.4, 0.3, 0.22, False)
    box(Md, (0.45, 0.28, zr + 0.05), (0.09, 0.06, 0.1), "car_chrome")   # exhaust
    door_lines(Md, W / 2 + 0.002, 0.42, belt, doors)
    handles(Md, W / 2 + 0.01, belt - 0.08, [d - 0.25 for d in doors])
    skirt(Md, W / 2 - 0.1, -L / 2 + 1.3, L / 2 - 1.3, 0.36)
    mirrors(Md, W / 2 - 0.12, mirror_y, mirror_z, paint)
    for s in (-1, 1):  # chrome belt strip
        box(Md, (s * (W / 2 - 0.07), belt + 0.02, -0.2), (0.02, 0.02, 2.4), "car_chrome")

def _hatch(kind, col, paint):
    L, W = 3.98, 1.78
    Mb, Md, Mc = Mesh(), Mesh(), Mesh()
    hw = _plan_hw(W, L, 0.3)
    lower = [(-1.99, 0.3), (1.9, 0.3), (1.99, 0.44), (1.98, 0.62), (1.82, 0.78), (0.95, 0.92), (-1.96, 0.98), (-2.0, 0.6)]
    profile_solid(Mb, lower, hw, [paint], paint)
    cab = [(-1.95, 0.96), (0.98, 0.9), (0.08, 1.44), (-1.72, 1.47), (-1.98, 1.18)]
    profile_solid(Mc, cab, lambda z, y: W / 2 - 0.08 - (y - 0.9) * 0.34, ["car_glass", "car_glass", paint, "car_glass", "car_glass"], "car_glass")
    pillar(Md, lambda z, y: W / 2 - 0.08 - (y - 0.9) * 0.34, 0.93, 1.45, -0.42, 0.1)
    pillar(Md, lambda z, y: W / 2 - 0.08 - (y - 0.9) * 0.34, 0.95, 1.44, -1.7, 0.22, paint)
    _car_details(Md, W, L, paint, belt=0.88, hood_y=0.78, light_y=0.66, rear_y=0.9, doors=[0.0, -0.95], mirror_z=0.78, mirror_y=1.0, grille_w=0.8)
    box(Md, (0, 1.47, -1.83), (1.1, 0.05, 0.22), paint)   # roof spoiler
    wz = (-1.26, 1.26); r = 0.32
    ob = _finish_body(col, kind, Mb, Md, Mc, paint, 0.06, arch_cutters(col, W, wz, r))
    return ob, wheels_for(col, W, wz, r, 0.22), (L, W, 1.48)

def _suv(kind, col, paint):
    L, W = 4.75, 1.95
    Mb, Md, Mc = Mesh(), Mesh(), Mesh()
    hw = _plan_hw(W, L, 0.32)
    lower = [(-2.37, 0.42), (2.25, 0.42), (2.38, 0.55), (2.38, 0.8), (2.22, 0.98), (1.3, 1.06), (-2.33, 1.1), (-2.4, 0.75)]
    profile_solid(Mb, lower, hw, [paint], paint)
    cab = [(-2.32, 1.07), (1.32, 1.02), (0.55, 1.74), (-2.18, 1.8), (-2.33, 1.5)]
    chw = lambda z, y: W / 2 - 0.08 - (y - 1.02) * 0.3
    profile_solid(Mc, cab, chw, ["car_glass", "car_glass", paint, "car_glass", "car_glass"], "car_glass")
    pillar(Md, chw, 1.05, 1.76, -0.25, 0.1)
    pillar(Md, chw, 1.07, 1.78, -1.35, 0.14, paint)
    _car_details(Md, W, L, paint, belt=1.0, hood_y=0.98, light_y=0.84, rear_y=1.05, doors=[0.2, -1.05], mirror_z=1.12, mirror_y=1.14, grille_w=1.1)
    for s in (-1, 1):   # roof rails + cladding
        box(Md, (s * 0.68, 1.85, -0.75), (0.05, 0.05, 2.6), "car_chrome")
        for z in (-1.95, 0.45):
            box(Md, (s * 0.68, 1.82, z), (0.06, 0.06, 0.08), "car_trim")
    box(Md, (0, 1.32, -L / 2 - 0.02), (0.5, 0.36, 0.05), "car_trim", {"back": "plate"})
    wz = (-1.5, 1.5); r = 0.4
    ob = _finish_body(col, kind, Mb, Md, Mc, paint, 0.07, arch_cutters(col, W, wz, r, 0.08))
    return ob, wheels_for(col, W, wz, r, 0.28, 0.15), (L, W, 1.86)

def _van(kind, col, paint):
    L, W = 5.0, 1.98
    Mb, Md, Mc = Mesh(), Mesh(), Mesh()
    hw = _plan_hw(W, L, 0.3)
    lower = [(-2.5, 0.35), (2.38, 0.35), (2.5, 0.5), (2.5, 0.92), (2.2, 1.12), (1.45, 1.3), (0.95, 2.1), (0.6, 2.15), (-2.42, 2.15), (-2.5, 2.05)]
    profile_solid(Mb, lower, hw, [paint], paint)
    xs = lambda y: W / 2
    # windscreen (sloped)
    for s in (0,):
        a, b = (1.43, 1.32), (0.95, 2.06)
        P = lambda zz, yy, xx: (xx, yy, zz)
        hwv = W / 2 - 0.12
        Md.face([P(a[0] + 0.03, a[1], -hwv), P(a[0] + 0.03, a[1], hwv), P(b[0] + 0.03, b[1], hwv - 0.02), P(b[0] + 0.03, b[1], -hwv + 0.02)], "car_glass")
    windows_side(Md, xs, [(0.25, 1.35), (1.35, 1.35), (0.92, 2.0), (0.25, 2.0)], "car_glass", 0.006)
    windows_side(Md, xs, [(-1.0, 1.4), (0.1, 1.4), (0.1, 1.95), (-1.0, 1.95)], "car_glass", 0.006)
    # sliding door rail, rear doors split, step
    for s in (-1, 1):
        box(Md, (s * (W / 2 + 0.004), 1.98, -0.6), (0.012, 0.03, 1.9), "car_trim")
    door_lines(Md, W / 2 + 0.004, 0.45, 2.05, [0.2, -1.1])
    box(Md, (0, 1.2, -L / 2 - 0.004), (0.012, 1.6, 0.01), "car_trim")
    box(Md, (0, 1.65, -L / 2 - 0.006), (1.6, 0.5, 0.01), "car_glass")
    lights_front(Md, W - 0.12, L / 2 - 0.03, 0.86)
    grille(Md, W, L / 2, 0.66, 1.1, 0.22)
    bumper(Md, W - 0.04, L / 2 - 0.08, 0.42, 0.3, 0.24, True)
    bumper(Md, W - 0.04, -L / 2 + 0.06, 0.42, 0.3, 0.22, False)
    for s in (-1, 1):
        box(Md, (s * (W / 2 - 0.12), 1.1, -L / 2 - 0.02), (0.16, 0.5, 0.06), "taillight")
    handles(Md, W / 2 + 0.01, 1.18, [0.0, -0.9])
    mirrors(Md, W / 2 - 0.1, 1.4, 1.3, paint)
    box(Md, (0, 2.19, -0.8), (1.5, 0.06, 2.6), "car_trim")  # roof rack
    wz = (-1.65, 1.7); r = 0.36
    ob = _finish_body(col, kind, Mb, Md, Mc, paint, 0.08, arch_cutters(col, W, wz, r, 0.08))
    return ob, wheels_for(col, W, wz, r, 0.24, 0.14), (L, W, 2.15)

def _pickup(kind, col, paint):
    L, W = 5.2, 1.95
    Mb, Md, Mc = Mesh(), Mesh(), Mesh()
    hw = _plan_hw(W, L, 0.28)
    lower = [(-2.6, 0.45), (2.45, 0.45), (2.6, 0.58), (2.6, 0.85), (2.4, 1.02), (1.42, 1.1), (-2.58, 1.14), (-2.62, 0.8)]
    profile_solid(Mb, lower, hw, [paint], paint)
    cab = [(-0.8, 1.08), (1.44, 1.06), (0.78, 1.78), (-0.72, 1.82)]
    chw = lambda z, y: W / 2 - 0.08 - (y - 1.06) * 0.28
    profile_solid(Mc, cab, chw, ["car_glass", "car_glass", paint, "car_glass"], "car_glass")
    pillar(Md, chw, 1.08, 1.8, 0.25, 0.1)
    door_lines(Md, W / 2 + 0.002, 0.5, 1.08, [1.15, 0.2, -0.82])
    handles(Md, W / 2 + 0.01, 0.98, [0.9, -0.05])
    lights_front(Md, W - 0.12, L / 2 - 0.03, 0.9)
    grille(Md, W, L / 2, 0.7, 1.2, 0.26)
    bumper(Md, W, L / 2 - 0.06, 0.5, 0.26, 0.24, True)
    bumper(Md, W, -L / 2 + 0.06, 0.52, 0.26, 0.2, False)
    for s in (-1, 1):
        box(Md, (s * (W / 2 - 0.08), 0.95, -L / 2 + 0.01), (0.12, 0.3, 0.06), "taillight")
        box(Md, (s * (W / 2 - 0.02), 1.17, -1.7), (0.08, 0.05, 1.7), "car_trim")   # bed rails
    skirt(Md, W / 2 - 0.1, -1.15, 1.05, 0.5)
    mirrors(Md, W / 2 - 0.1, 1.18, 1.2, paint)
    # roll bar behind the cab
    for s in (-1, 1):
        box(Md, (s * 0.8, 1.4, -0.95), (0.07, 0.55, 0.07), "car_chrome")
    box(Md, (0, 1.66, -0.95), (1.67, 0.07, 0.07), "car_chrome")
    wz = (-1.7, 1.6); r = 0.42
    cut = arch_cutters(col, W, wz, r, 0.08)
    cut.append(cutter_box(col, "bed", (0, 1.3, -1.69), (W - 0.22, 0.8, 1.75), "car_trim"))
    ob = _finish_body(col, kind, Mb, Md, Mc, paint, 0.06, cut)
    return ob, wheels_for(col, W, wz, r, 0.3, 0.15), (L, W, 1.85)

def _bus(kind, col, paint):
    L, W = 11.5, 2.5
    Mb, Md, Mc = Mesh(), Mesh(), Mesh()
    hw = lambda z, y: W / 2 - (0.06 if abs(z) > L / 2 - 0.15 else 0.0)
    prof = [(-5.75, 0.38), (5.6, 0.38), (5.75, 0.6), (5.78, 2.6), (5.55, 3.05), (-5.6, 3.08), (-5.75, 2.85)]
    profile_solid(Mb, prof, hw, ["car_trim", "bus_white", "bus_white", "bus_white", "bus_white", "bus_white", "bus_white"], "bus_white")
    # paint band + window strip
    for s in (-1, 1):
        box(Md, (s * (W / 2 + 0.004), 0.95, 0), (0.01, 0.9, L - 0.2), paint)
        box(Md, (s * (W / 2 + 0.006), 2.0, -0.4), (0.01, 1.15, L - 1.6), "car_glass")
        for k in range(9):
            box(Md, (s * (W / 2 + 0.012), 2.0, -5.0 + k * 1.15), (0.012, 1.15, 0.08), "car_trim")
        box(Md, (s * (W / 2 + 0.01), 2.62, -0.4), (0.012, 0.06, L - 1.6), "car_chrome")
    # doors (right side, front + middle)
    for z in (4.6, 0.6):
        box(Md, (W / 2 + 0.014, 1.5, z), (0.012, 2.3, 1.1), "car_glass")
        box(Md, (W / 2 + 0.018, 1.5, z), (0.012, 2.3, 0.04), "car_trim")
    # front: windscreen, destination sign, lights, bumper
    box(Md, (0, 1.95, L / 2 + 0.02), (W - 0.2, 1.5, 0.02), "car_glass")
    box(Md, (0, 2.85, L / 2 + 0.02), (W - 0.5, 0.28, 0.03), "bus_sign")
    box(Md, (0, 2.85, -L / 2 - 0.02), (1.2, 0.24, 0.03), "bus_sign")
    for s in (-1, 1):
        box(Md, (s * (W / 2 - 0.3), 0.85, L / 2 + 0.02), (0.36, 0.14, 0.04), "headlight")
        box(Md, (s * (W / 2 - 0.3), 0.72, L / 2 + 0.03), (0.36, 0.03, 0.04), "drl")
        box(Md, (s * (W / 2 - 0.15), 1.1, -L / 2 - 0.02), (0.16, 0.7, 0.04), "taillight")
        box(Md, (s * (W / 2 + 0.2), 2.3, L / 2 - 0.1), (0.06, 0.32, 0.18), "car_trim")  # mirrors
    box(Md, (0, 0.55, L / 2 + 0.05), (W, 0.32, 0.12), "car_trim")
    box(Md, (0, 0.55, -L / 2 - 0.05), (W, 0.32, 0.12), "car_trim")
    box(Md, (0, 1.65, -L / 2 - 0.02), (W - 0.4, 0.9, 0.02), "car_glass")
    box(Md, (0, 3.18, -1.5), (1.6, 0.2, 2.6), "bus_white")    # roof AC pod
    wz = (-3.6, 3.9); r = 0.5
    ob = _finish_body(col, kind, Mb, Md, Mc, paint, 0.1, arch_cutters(col, W, wz, r, 0.08))
    return ob, wheels_for(col, W, wz, r, 0.32, 0.2), (L, W, 3.1)

def join_parked(body, wheels, name):
    """One object per parked car (wheels merged into the body)."""
    return join([body] + wheels, name)
