"""Landly City people, second generation (Blender).

Replaces the old faceted 7-sided citizens with smooth, proportioned humans: lofted torsos with a
real chest/waist/hip profile, muscled limbs, faces (eyes with whites and irises, brows, nose, lips,
ears), proper hair styles and full uniforms: police, army, helicopter pilot, bodyguard, paramedic,
business and everyday civilians.

Rigging stays the proven Landly approach: a 12-bone armature with rigid body parts parented to the
bones (limbs can never stretch or tear), joints hidden by overlapping rounded caps.
Clips: idle, walk, run, talk, wave, salute, guard, radio, point, look_around, clap, sit.
Positions are authored in Godot coordinates (y up, +z = facing) and converted to Blender (x, -z, y).

blender --background --factory-startup --python build_people_pro.py -- <out dir>"""
import math, os
import bpy, bmesh
from mathutils import Matrix, Vector, Euler

HERE = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(HERE, "npc_textures")

def to_bl(p):
    return Vector((p[0], -p[2], p[1]))

# ------------------------------------------------------------------ materials
_MATS = {}
def srgb(c):
    return tuple(pow(v, 2.2) for v in c)

def mat(name, color, rough=0.7, metal=0.0, tex=None, emit=0.0):
    if name in _MATS:
        return _MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*srgb(color), 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if tex:
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = bpy.data.images.get(tex) or bpy.data.images.load(os.path.join(TEX, tex))
        nt.links.new(tn.outputs["Color"], b.inputs["Base Color"])
    if emit > 0.0:
        b.inputs["Emission Color"].default_value = (*srgb(color), 1.0)
        b.inputs["Emission Strength"].default_value = emit
    _MATS[name] = m
    return m

# ------------------------------------------------------------------ geometry
class Part:
    """Collects smooth geometry for one bone."""
    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.mats = []

    def mi(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def face(self, vs, m, uvs=None, smooth=True):
        try:
            f = self.bm.faces.new(vs)
        except ValueError:
            return None
        f.material_index = self.mi(m)
        f.smooth = smooth
        if uvs:
            for l, uv in zip(f.loops, uvs):
                l[self.uv].uv = uv
        return f

    def loft(self, rings, m, sides=16, cap0=True, cap1=True, smooth=True, uv_scale=1.0):
        """rings: list of (center (godot), rx, rz[, axis_up]) along a path; the cross-section is an
        ellipse perpendicular to the path direction (x radius rx, depth radius rz)."""
        loops = []
        n = len(rings)
        for i, r in enumerate(rings):
            c = Vector(r[0]); rx, rz = r[1], r[2]
            a = Vector(rings[min(i + 1, n - 1)][0]) - Vector(rings[max(i - 1, 0)][0])
            d = a.normalized() if a.length > 1e-6 else Vector((0, 1, 0))
            ref = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
            ux = ref.cross(d).normalized()   # roughly +x
            if ux.x < 0 and abs(ux.x) > 0.3:
                ux = -ux
            uz = d.cross(ux).normalized()
            if uz.z < 0 and abs(uz.z) > 0.3:
                uz = -uz
            ring = []
            for k in range(sides):
                t = 2 * math.pi * k / sides
                p = c + ux * (math.sin(t) * rx) + uz * (math.cos(t) * rz)
                ring.append(self.bm.verts.new(to_bl(p)))
            loops.append(ring)
        for i in range(n - 1):
            for k in range(sides):
                k2 = (k + 1) % sides
                vs = [loops[i][k], loops[i][k2], loops[i + 1][k2], loops[i + 1][k]]
                uvs = [(k / sides, i / (n - 1) * uv_scale), ((k + 1) / sides, i / (n - 1) * uv_scale),
                       ((k + 1) / sides, (i + 1) / (n - 1) * uv_scale), (k / sides, (i + 1) / (n - 1) * uv_scale)]
                self.face(vs, m, uvs, smooth)
        if cap0:
            self.face(list(reversed(loops[0])), m, None, smooth)
        if cap1:
            self.face(loops[-1], m, None, smooth)
        return loops

    def ellipsoid(self, c, r, m, sy=1.0, sz=1.0, rings=10, segs=16, y0=0.0, y1=1.0, smooth=True):
        """Ellipsoid; y0..y1 (0 = top, 1 = bottom) trims it into a dome / bowl."""
        c = Vector(c)
        verts = []
        ri = [y0 + (y1 - y0) * i / rings for i in range(rings + 1)]
        for i, f in enumerate(ri):
            th = math.pi * f
            row = []
            for j in range(segs):
                ph = 2 * math.pi * j / segs
                p = c + Vector((r * math.sin(th) * math.sin(ph), r * sy * math.cos(th), r * sz * math.sin(th) * math.cos(ph)))
                row.append(self.bm.verts.new(to_bl(p)))
            verts.append(row)
        for i in range(rings):
            for j in range(segs):
                j2 = (j + 1) % segs
                self.face([verts[i][j], verts[i + 1][j], verts[i + 1][j2], verts[i][j2]], m,
                          [(j / segs, ri[i]), (j / segs, ri[i + 1]), ((j + 1) / segs, ri[i + 1]), ((j + 1) / segs, ri[i])], smooth)
        if y0 > 0.001:
            self.face(list(reversed(verts[0])), m, None, smooth)
        if y1 < 0.999:
            self.face(verts[-1], m, None, smooth)

    def box(self, c, s, m, smooth=False, yaw=0.0):
        c = Vector(c); hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
        cy, sy = math.cos(yaw), math.sin(yaw)
        def P(x, y, z):
            return to_bl(c + Vector((x * cy + z * sy, y, -x * sy + z * cy)))
        v = [self.bm.verts.new(P(x, y, z)) for x in (-hx, hx) for y in (-hy, hy) for z in (-hz, hz)]
        for q in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
            self.face([v[i] for i in q], m, None, smooth)

    def emit(self, name, col):
        me = bpy.data.meshes.new(name)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces[:])
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(name, me)
        col.objects.link(ob)
        return ob

# ------------------------------------------------------------------ skeleton
def skeleton(h):
    s = h / 1.75
    hip = 0.95 * s; chest = 1.25 * s; neck = 1.47 * s; sh = 1.42 * s
    return s, {
        "hips": (None, (0, hip - 0.05 * s, 0), (0, hip + 0.08 * s, 0)),
        "spine": ("hips", (0, hip + 0.08 * s, 0), (0, chest, 0)),
        "chest": ("spine", (0, chest, 0), (0, neck, 0)),
        "head": ("chest", (0, neck, 0), (0, h, 0)),
        "upper_arm.L": ("chest", (0.2 * s, sh, 0), (0.225 * s, sh - 0.29 * s, -0.01)),
        "forearm.L": ("upper_arm.L", (0.225 * s, sh - 0.29 * s, -0.01), (0.235 * s, sh - 0.54 * s, 0.03)),
        "upper_arm.R": ("chest", (-0.2 * s, sh, 0), (-0.225 * s, sh - 0.29 * s, -0.01)),
        "forearm.R": ("upper_arm.R", (-0.225 * s, sh - 0.29 * s, -0.01), (-0.235 * s, sh - 0.54 * s, 0.03)),
        "thigh.L": ("hips", (0.095 * s, hip - 0.05 * s, 0), (0.1 * s, 0.5 * s, 0.015)),
        "shin.L": ("thigh.L", (0.1 * s, 0.5 * s, 0.015), (0.1 * s, 0.085 * s, -0.01)),
        "thigh.R": ("hips", (-0.095 * s, hip - 0.05 * s, 0), (-0.1 * s, 0.5 * s, 0.015)),
        "shin.R": ("thigh.R", (-0.1 * s, 0.5 * s, 0.015), (-0.1 * s, 0.085 * s, -0.01)),
    }

def lerp3(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))

# ------------------------------------------------------------------ person
def build_person(spec, col):
    name = spec["name"]; h = spec["height"]; fem = spec.get("female", False); wd = spec.get("build", 1.0)
    s, sk = skeleton(h)
    P = {k: Part() for k in sk}
    skin = mat(name + "_skin", spec["skin"], 0.55)
    skin_dark = mat(name + "_lip", tuple(c * 0.62 for c in spec["skin"]), 0.5)
    hair = mat(name + "_hair", spec.get("hair", (0.05, 0.04, 0.035)), 0.85)
    top = mat(name + "_top", spec["top"], 0.8, tex=spec.get("top_tex"))
    legs = mat(name + "_legs", spec["legs"], 0.8, tex=spec.get("legs_tex"))
    shoe = mat(name + "_shoe", spec.get("shoes", (0.08, 0.08, 0.09)), 0.35)
    white = mat("npc_eye_white", (0.95, 0.94, 0.92), 0.3)
    iris = mat("npc_iris", (0.12, 0.07, 0.04), 0.2)
    gold = mat("npc_gold", (0.95, 0.78, 0.3), 0.3, 0.9)
    black = mat("npc_black", (0.05, 0.05, 0.06), 0.45)
    steel = mat("npc_steel", (0.55, 0.57, 0.6), 0.35, 0.8)
    acc = mat(name + "_accent", spec.get("accent", (0.9, 0.9, 0.9)), 0.5, emit=spec.get("accent_emit", 0.0))
    uni = spec.get("uniform", "civilian")

    hip_y = sk["hips"][1][1] + 0.05 * s
    chest_y = sk["chest"][1][1]
    neck_y = sk["head"][1][1]
    # torso profile (y, half width, half depth); female: narrower waist, chest volume, wider hips
    if fem:
        prof = [(hip_y - 0.09 * s, 0.155, 0.105), (hip_y, 0.175, 0.115), (hip_y + 0.1 * s, 0.135, 0.095),
                (chest_y - 0.02 * s, 0.15, 0.115), (chest_y + 0.07 * s, 0.165, 0.125), (chest_y + 0.15 * s, 0.17, 0.105),
                (neck_y - 0.02 * s, 0.1, 0.075), (neck_y + 0.01 * s, 0.055, 0.05)]
    else:
        prof = [(hip_y - 0.09 * s, 0.15, 0.1), (hip_y, 0.165, 0.11), (hip_y + 0.1 * s, 0.15, 0.1),
                (chest_y - 0.02 * s, 0.17, 0.115), (chest_y + 0.08 * s, 0.195, 0.125), (chest_y + 0.16 * s, 0.205, 0.11),
                (neck_y - 0.02 * s, 0.11, 0.08), (neck_y + 0.01 * s, 0.06, 0.055)]
    def ring(y, w, d, extra=1.0):
        return ((0, y, 0.005), w * s * wd * extra, d * s * wd * extra)
    # pelvis (legs material = trousers/skirt), belly (top), chest (top)
    # each lower piece ends tucked inside the piece above, so no two surfaces overlap (no z-fighting)
    P["hips"].loft([ring(*prof[0]), ring(*prof[1]), ring(prof[1][0] + 0.04 * s, prof[1][1], prof[1][2], 0.93)], legs)
    P["spine"].loft([ring(prof[1][0] + 0.02 * s, prof[1][1], prof[1][2], 1.012), ring(*prof[2], 1.012), ring(prof[3][0] + 0.025 * s, prof[3][1], prof[3][2], 0.95)], top)
    P["chest"].loft([ring(*prof[3]), ring(*prof[4]), ring(*prof[5]), ring(*prof[6])], top, cap1=False)
    P["chest"].loft([ring(*prof[6], 0.95), ring(*prof[7])], skin if uni not in ("pilot",) else top)
    # shoulders (rounded caps)
    for sx in (-1, 1):
        P["chest"].ellipsoid((sx * 0.178 * s * wd, chest_y + 0.14 * s, -0.005), 0.058 * s * wd, top, sy=0.85, sz=1.05, rings=8, segs=14)
    if fem and uni in ("civilian", "business"):
        pass
    # waist belt
    belt_y = hip_y + 0.055 * s
    if spec.get("belt", True):
        P["hips"].loft([((0, belt_y - 0.022 * s, 0.005), prof[1][1] * s * wd * 1.04, prof[1][2] * s * wd * 1.06),
                        ((0, belt_y + 0.022 * s, 0.005), prof[1][1] * s * wd * 1.03, prof[1][2] * s * wd * 1.05)], black, sides=18, cap0=False, cap1=False)
        P["hips"].box((0, belt_y, prof[1][2] * s * wd * 1.07), (0.05 * s, 0.035 * s, 0.01), steel if uni != "army" else black)

    # ---- uniform pieces on the torso
    front_z = lambda y_k, extra=1.0: prof[y_k][2] * s * wd * extra
    if uni == "police":
        vest = mat(name + "_vest", (0.07, 0.08, 0.1), 0.6)
        P["chest"].loft([ring(prof[3][0], prof[3][1], prof[3][2], 1.08), ring(*prof[4], 1.08), ring(prof[5][0] - 0.01 * s, prof[5][1] * 0.9, prof[5][2], 1.1)], vest, sides=16)
        P["spine"].loft([ring(prof[2][0], prof[2][1], prof[2][2], 1.09), ring(prof[3][0] + 0.02 * s, prof[3][1], prof[3][2], 1.08)], vest, sides=16)
        P["chest"].box((0, chest_y + 0.05 * s, front_z(4, 1.12)), (0.26 * s, 0.045 * s, 0.01), acc)   # reflective POLICE band
        P["chest"].box((0.07 * s, chest_y + 0.13 * s, front_z(4, 1.1)), (0.035 * s, 0.045 * s, 0.012), gold)  # badge
        P["chest"].box((-0.1 * s, chest_y + 0.15 * s, front_z(5, 1.1)), (0.035 * s, 0.07 * s, 0.03), black)  # shoulder radio
        P["hips"].box((-0.17 * s, belt_y - 0.05 * s, 0.02), (0.045 * s, 0.12 * s, 0.07 * s), black)        # holster
        P["hips"].box((0.17 * s, belt_y - 0.03 * s, 0.03), (0.04 * s, 0.07 * s, 0.05 * s), black)          # cuffs pouch
    elif uni == "army":
        vest = mat(name + "_vest", (0.33, 0.33, 0.22), 0.8)
        P["chest"].loft([ring(prof[3][0], prof[3][1], prof[3][2], 1.1), ring(*prof[4], 1.1), ring(prof[5][0] - 0.01 * s, prof[5][1] * 0.88, prof[5][2], 1.12)], vest, sides=16)
        P["spine"].loft([ring(prof[2][0], prof[2][1], prof[2][2], 1.1), ring(prof[3][0] + 0.02 * s, prof[3][1], prof[3][2], 1.1)], vest, sides=16)
        for i, x in enumerate((-0.09, -0.03, 0.03, 0.09)):   # magazine pouches
            P["spine"].box((x * s, prof[2][0] + 0.04 * s, front_z(2, 1.2)), (0.05 * s, 0.09 * s, 0.035 * s), vest)
        P["chest"].box((0.0, chest_y + 0.1 * s, -front_z(4, 1.12)), (0.24 * s, 0.26 * s, 0.07 * s), vest)    # back pack
        # rifle slung across the back
        rifle = Part()
        P["chest"].box((0.0, chest_y + 0.02 * s, -front_z(4, 1.32)), (0.06 * s, 0.75 * s, 0.05 * s), black, yaw=0.0)
        P["chest"].box((0.0, chest_y + 0.3 * s, -front_z(4, 1.32)), (0.03 * s, 0.25 * s, 0.03 * s), steel)
        P["hips"].box((-0.17 * s, belt_y - 0.05 * s, 0.02), (0.045 * s, 0.12 * s, 0.07 * s), vest)
    elif uni in ("bodyguard", "business"):
        shirt = mat("npc_shirt_white", (0.94, 0.94, 0.95), 0.5)
        tie = mat(name + "_tie", spec.get("tie", (0.06, 0.06, 0.08)), 0.4)
        # open V of the jacket: white shirt panel + tie
        P["chest"].loft([((0, chest_y + 0.02 * s, front_z(4, 1.0) + 0.002), 0.02 * s, 0.005), ((0, neck_y - 0.03 * s, front_z(5, 0.95) + 0.002), 0.06 * s, 0.005)], shirt, sides=8)
        if spec.get("tie_on", True):
            P["chest"].loft([((0, chest_y + 0.0 * s, front_z(4, 1.05)), 0.016 * s, 0.006), ((0, neck_y - 0.05 * s, front_z(5, 1.0)), 0.012 * s, 0.006)], tie, sides=8)
        # jacket hem flares over the hips
        P["spine"].loft([ring(prof[2][0] + 0.05 * s, prof[2][1], prof[2][2], 1.06), ring(prof[1][0] - 0.06 * s, prof[1][1], prof[1][2], 1.12)], top, sides=16, cap0=False, cap1=False)
        P["chest"].box((-0.085 * s, chest_y + 0.12 * s, front_z(5, 1.05)), (0.035 * s, 0.03 * s, 0.006), white if uni == "business" else steel)  # pocket square / pin
    elif uni == "pilot":
        harness = mat("npc_harness", (0.12, 0.12, 0.1), 0.6)
        for sx in (-1, 1):
            P["chest"].box((sx * 0.07 * s, chest_y + 0.06 * s, front_z(4, 1.04)), (0.035 * s, 0.32 * s, 0.01), harness)
        P["spine"].box((0, prof[2][0], front_z(2, 1.06)), (0.2 * s, 0.035 * s, 0.01), harness)
        P["chest"].box((-0.1 * s, chest_y + 0.12 * s, front_z(5, 1.04)), (0.06 * s, 0.04 * s, 0.006), acc)   # name patch
        P["chest"].box((0.1 * s, chest_y + 0.12 * s, front_z(5, 1.04)), (0.05 * s, 0.05 * s, 0.006), mat("npc_flag", (0.1, 0.55, 0.25), 0.5))
    elif uni == "paramedic":
        for yy in (chest_y + 0.02 * s, prof[2][0]):
            k = 4 if yy > chest_y else 2
            part = P["chest"] if yy > chest_y else P["spine"]
            part.loft([((0, yy - 0.015 * s, 0.005), prof[k][1] * s * wd * 1.03, prof[k][2] * s * wd * 1.04),
                       ((0, yy + 0.015 * s, 0.005), prof[k][1] * s * wd * 1.03, prof[k][2] * s * wd * 1.04)], acc, sides=18, cap0=False, cap1=False)
        P["chest"].box((0.0, chest_y + 0.12 * s, front_z(5, 1.04)), (0.06 * s, 0.02 * s, 0.006), white)
        P["chest"].box((0.0, chest_y + 0.12 * s, front_z(5, 1.04)), (0.02 * s, 0.06 * s, 0.006), white)
    elif uni == "civilian":
        if spec.get("jacket"):
            jk = mat(name + "_jacket", spec["jacket"], 0.75)
            P["chest"].loft([ring(prof[3][0], prof[3][1], prof[3][2], 1.05), ring(*prof[4], 1.05), ring(*prof[5], 1.06)], jk, sides=16)
            P["spine"].loft([ring(prof[1][0] + 0.03 * s, prof[1][1], prof[1][2], 1.06), ring(prof[3][0] + 0.02 * s, prof[3][1], prof[3][2], 1.05)], jk, sides=16)
            top_sleeve = jk
        if spec.get("bag"):
            bagm = mat(name + "_bag", spec["bag"], 0.7)
            P["chest"].box((0, chest_y + 0.02 * s, -front_z(4, 1.0) - 0.06 * s), (0.26 * s, 0.32 * s, 0.11 * s), bagm, smooth=False)
            for sx in (-1, 1):
                P["chest"].box((sx * 0.09 * s, chest_y + 0.08 * s, front_z(4, 1.02)), (0.025 * s, 0.25 * s, 0.006), bagm)
        if spec.get("skirt"):
            sm = mat(name + "_skirt", spec["skirt"], 0.75)
            P["hips"].loft([((0, hip_y + 0.03 * s, 0.005), 0.18 * s * wd, 0.12 * s * wd), ((0, 0.6 * s, 0.01), 0.25 * s * wd, 0.19 * s * wd)], sm, sides=18, cap0=False, cap1=True)

    sleeve = mat(name + "_jacket", spec["jacket"], 0.75) if (uni == "civilian" and spec.get("jacket")) else top
    long_sleeves = spec.get("long_sleeves", uni != "civilian" or bool(spec.get("jacket")))

    # ---- head
    hc = (0, neck_y + 0.135 * s, 0.012); hr = 0.1 * s * (0.97 if fem else 1.0)
    H = P["head"]
    H.loft([((0, neck_y - 0.03 * s, -0.005), 0.052 * s, 0.05 * s), ((0, neck_y + 0.07 * s, 0.0), 0.05 * s, 0.05 * s)], skin, sides=12)
    # skull + jaw: egg shape
    H.ellipsoid((hc[0], hc[1] + 0.012 * s, hc[2] - 0.006), hr, skin, sy=1.12, sz=1.08, rings=12, segs=18)
    H.ellipsoid((0, hc[1] - 0.055 * s, hc[2] + 0.025 * s), hr * 0.62, skin, sy=0.85, sz=0.95, rings=8, segs=14)  # jaw/chin
    fz = hc[2] + hr * 1.0
    for sx in (-1, 1):
        ex = sx * 0.036 * s
        H.ellipsoid((ex, hc[1] + 0.012 * s, fz - 0.017 * s), 0.0155 * s, white, sy=0.75, sz=0.6, rings=6, segs=10)
        H.ellipsoid((ex, hc[1] + 0.012 * s, fz - 0.009 * s), 0.0085 * s, iris, sy=1.0, sz=0.5, rings=5, segs=8)
        H.box((ex, hc[1] + 0.037 * s, fz - 0.008 * s), (0.034 * s, 0.007 * s, 0.01 * s), hair, yaw=0.0)  # brow
        H.ellipsoid((sx * hr * 1.0, hc[1] + 0.0, hc[2] - 0.01 * s), 0.024 * s, skin, sy=1.35, sz=0.55, rings=6, segs=10)  # ear
    H.ellipsoid((0, hc[1] - 0.012 * s, fz - 0.002 * s), 0.016 * s, skin, sy=1.4, sz=1.1, rings=6, segs=10)  # nose
    H.ellipsoid((0, hc[1] - 0.05 * s, fz - 0.016 * s), 0.021 * s, skin_dark, sy=0.32, sz=0.5, rings=5, segs=10)  # lips

    hs = spec.get("hair_style", "short")
    top_y = hc[1] + 0.012 * s
    if hs in ("short", "buzz", "fade"):
        H.ellipsoid((0, top_y + 0.028 * s, hc[2] - 0.012 * s), hr * (1.06 if hs == "short" else 1.035), hair, sy=1.0, sz=1.1, rings=8, segs=18, y0=0.0, y1=0.5)
        H.ellipsoid((0, top_y - 0.005 * s, hc[2] - 0.045 * s), hr * 1.02, hair, sy=1.05, sz=1.05, rings=8, segs=18, y0=0.0, y1=0.6)
    elif hs == "afro":
        H.ellipsoid((0, top_y + 0.06 * s, hc[2] - 0.03 * s), hr * 1.3, hair, sy=0.92, sz=1.0, rings=9, segs=18, y0=0.0, y1=0.56)
    elif hs in ("bun", "ponytail", "long", "braids"):
        H.ellipsoid((0, top_y + 0.028 * s, hc[2] - 0.014 * s), hr * 1.07, hair, sy=1.0, sz=1.1, rings=8, segs=18, y0=0.0, y1=0.5)
        H.ellipsoid((0, top_y - 0.005 * s, hc[2] - 0.045 * s), hr * 1.05, hair, sy=1.08, sz=1.05, rings=8, segs=18, y0=0.0, y1=0.62)
        if hs == "bun":
            H.ellipsoid((0, top_y + 0.07 * s, hc[2] - 0.09 * s), 0.05 * s, hair, rings=8, segs=12)
        elif hs == "ponytail":
            H.loft([((0, top_y + 0.02 * s, hc[2] - 0.1 * s), 0.035 * s, 0.035 * s), ((0, top_y - 0.1 * s, hc[2] - 0.14 * s), 0.03 * s, 0.03 * s), ((0, top_y - 0.22 * s, hc[2] - 0.12 * s), 0.012 * s, 0.012 * s)], hair, sides=10)
        elif hs == "long":
            H.loft([((0, top_y - 0.02 * s, hc[2] - 0.05 * s), 0.11 * s, 0.07 * s), ((0, top_y - 0.14 * s, hc[2] - 0.08 * s), 0.12 * s, 0.05 * s), ((0, top_y - 0.27 * s, hc[2] - 0.07 * s), 0.1 * s, 0.03 * s)], hair, sides=14)
        else:  # braids down the back
            for bx in (-0.05, -0.017, 0.017, 0.05):
                H.loft([((bx * s, top_y - 0.02 * s, hc[2] - 0.085 * s), 0.014 * s, 0.014 * s), ((bx * 1.3 * s, top_y - 0.17 * s, hc[2] - 0.11 * s), 0.012 * s, 0.012 * s), ((bx * 1.4 * s, top_y - 0.3 * s, hc[2] - 0.09 * s), 0.009 * s, 0.009 * s)], hair, sides=8)

    hat = spec.get("hat")
    if hat == "police_cap":
        capm = mat(name + "_cap", spec.get("hat_color", (0.08, 0.1, 0.18)), 0.5)
        H.loft([((0, top_y + 0.055 * s, hc[2] - 0.01 * s), hr * 1.08, hr * 1.1), ((0, top_y + 0.115 * s, hc[2] - 0.005 * s), hr * 1.2, hr * 1.24)], capm, sides=18)
        H.loft([((0, top_y + 0.065 * s, hc[2] - 0.01 * s), hr * 1.095, hr * 1.115), ((0, top_y + 0.08 * s, hc[2] - 0.01 * s), hr * 1.11, hr * 1.135)], acc, sides=18, cap0=False, cap1=False)
        H.ellipsoid((0, top_y + 0.058 * s, hc[2] + hr * 0.92), hr * 0.6, black, sy=0.08, sz=0.7, rings=4, segs=14, y0=0.5, y1=1.0)  # visor
        H.box((0, top_y + 0.1 * s, hc[2] + hr * 1.18), (0.03 * s, 0.035 * s, 0.01), gold)
    elif hat == "army_helmet":
        hm = mat(name + "_helmet", (0.32, 0.33, 0.22), 0.75, tex=spec.get("top_tex"))
        H.ellipsoid((0, top_y + 0.035 * s, hc[2] - 0.015 * s), hr * 1.24, hm, sy=0.9, sz=1.08, rings=9, segs=18, y0=0.0, y1=0.5)
        H.box((0, top_y + 0.08 * s, hc[2] + hr * 1.12), (0.04 * s, 0.03 * s, 0.03 * s), black)   # NVG mount
    elif hat == "beret":
        bm = mat(name + "_beret", spec.get("hat_color", (0.5, 0.08, 0.1)), 0.8)
        H.ellipsoid((0.02 * s, top_y + 0.085 * s, hc[2] - 0.01 * s), hr * 1.12, bm, sy=0.35, sz=1.0, rings=6, segs=16)
    elif hat == "pilot_helmet":
        hm = mat(name + "_helmet", spec.get("hat_color", (0.88, 0.88, 0.86)), 0.35)
        H.ellipsoid((0, hc[1] + 0.02 * s, hc[2] - 0.012 * s), hr * 1.3, hm, sy=1.04, sz=1.12, rings=10, segs=18, y0=0.0, y1=0.62)
        visor = mat("npc_visor", (0.05, 0.08, 0.12), 0.08, 0.6)
        H.ellipsoid((0, hc[1] + 0.035 * s, hc[2] + hr * 0.5), hr * 0.95, visor, sy=0.42, sz=0.62, rings=6, segs=14, y0=0.35, y1=0.85)
        H.box((-hr * 1.05, hc[1] - 0.05 * s, hc[2] + 0.05 * s), (0.012 * s, 0.012 * s, 0.09 * s), black)  # mic boom
    elif hat == "cap":
        cm = mat(name + "_cap", spec.get("hat_color", (0.8, 0.2, 0.2)), 0.7)
        H.ellipsoid((0, top_y + 0.012 * s, hc[2] - 0.01 * s), hr * 1.1, cm, sy=0.95, sz=1.1, rings=8, segs=18, y0=0.0, y1=0.45)
        H.ellipsoid((0, top_y + 0.02 * s, hc[2] + hr * 0.9), hr * 0.65, cm, sy=0.1, sz=0.8, rings=4, segs=14, y0=0.5, y1=1.0)
    if spec.get("sunglasses"):
        glass = mat("npc_sunglass", (0.02, 0.02, 0.025), 0.05, 0.7)
        for sx in (-1, 1):
            H.ellipsoid((sx * 0.036 * s, hc[1] + 0.012 * s, fz - 0.004 * s), 0.021 * s, glass, sy=0.7, sz=0.3, rings=5, segs=10)
        H.box((0, hc[1] + 0.02 * s, fz - 0.003 * s), (0.03 * s, 0.005 * s, 0.006 * s), glass)
    if spec.get("earpiece"):
        H.loft([((-hr * 1.02, hc[1] - 0.005 * s, hc[2]), 0.006 * s, 0.006 * s), ((-hr * 0.95, hc[1] - 0.12 * s, hc[2] - 0.04 * s), 0.003 * s, 0.003 * s)], mat("npc_coil", (0.75, 0.8, 0.85), 0.3), sides=6)
    if spec.get("beard"):
        H.ellipsoid((0, hc[1] - 0.06 * s, hc[2] + 0.03 * s), hr * 0.66, hair, sy=0.6, sz=0.92, rings=6, segs=14, y0=0.4, y1=1.0)

    # ---- arms
    for sx, sfx in ((1, "L"), (-1, "R")):
        ua, fa = "upper_arm." + sfx, "forearm." + sfx
        a0, a1 = sk[ua][1], sk[ua][2]
        f0, f1 = sk[fa][1], sk[fa][2]
        r0 = (0.052 if fem else 0.06) * s * wd
        P[ua].loft([(lerp3(a0, a1, -0.05), r0 * 0.95, r0 * 0.95), (lerp3(a0, a1, 0.3), r0, r0 * 0.95), (lerp3(a0, a1, 1.0), r0 * 0.72, r0 * 0.72)], sleeve if long_sleeves or uni == "civilian" else skin, sides=14)
        P[ua].ellipsoid(a1, r0 * 0.73, sleeve if long_sleeves else skin, rings=6, segs=12)  # elbow
        fr = r0 * 0.74
        fore = sleeve if long_sleeves else skin
        P[fa].loft([(lerp3(f0, f1, 0.0), fr, fr), (lerp3(f0, f1, 0.35), fr * 1.03, fr * 0.95), (lerp3(f0, f1, 0.92), fr * 0.66, fr * 0.6)], fore, sides=14)
        if long_sleeves:
            P[fa].loft([(lerp3(f0, f1, 0.86), fr * 0.66, fr * 0.6), (lerp3(f0, f1, 1.0), fr * 0.58, fr * 0.55)], skin, sides=12)
        gloves = spec.get("gloves")
        handm = mat(name + "_glove", gloves, 0.6) if gloves else skin
        hand_c = (f1[0] + sx * 0.003, f1[1] - 0.06 * s, f1[2] + 0.005)
        P[fa].ellipsoid(hand_c, 0.042 * s, handm, sy=1.45, sz=0.62, rings=8, segs=12)
        P[fa].ellipsoid((hand_c[0] - sx * 0.0, hand_c[1] + 0.012 * s, hand_c[2] + 0.03 * s), 0.016 * s, handm, sy=1.8, sz=0.9, rings=5, segs=8)  # thumb
        # epaulettes / cuff stripes
        if False:
            P["chest"].box((sx * 0.17 * s * wd, sk["chest"][1][1] + 0.205 * s, 0.0), (0.09 * s, 0.012 * s, 0.05 * s), black if uni == "police" else top)
        if uni == "paramedic":
            P[ua].loft([(lerp3(a0, a1, 0.55), r0 * 1.03, r0 * 1.0), (lerp3(a0, a1, 0.68), r0 * 0.98, r0 * 0.95)], acc, sides=14, cap0=False, cap1=False)

    # ---- legs
    for sx, sfx in ((1, "L"), (-1, "R")):
        th, shn = "thigh." + sfx, "shin." + sfx
        t0, t1 = sk[th][1], sk[th][2]
        s0, s1 = sk[shn][1], sk[shn][2]
        rt = (0.085 if fem else 0.088) * s * wd
        leg_m = skin if spec.get("bare_legs") else legs
        P[th].loft([(lerp3(t0, t1, -0.12), rt * 0.95, rt * 0.95), (lerp3(t0, t1, 0.25), rt, rt * 0.98), (lerp3(t0, t1, 1.0), rt * 0.62, rt * 0.62)], leg_m, sides=14)
        P[th].ellipsoid(t1, rt * 0.63, leg_m, rings=6, segs=12)  # knee
        rs = rt * 0.62
        boots = spec.get("boots", uni in ("police", "army", "pilot", "paramedic"))
        P[shn].loft([(lerp3(s0, s1, 0.0), rs, rs), (lerp3(s0, s1, 0.3), rs * 1.08, rs * 1.15), (lerp3(s0, s1, 0.95), rs * 0.6, rs * 0.62)], leg_m, sides=14)
        if uni == "army":   # knee pad
            P[shn].ellipsoid((s0[0], s0[1] - 0.03 * s, s0[2] + rs * 0.85), rs * 0.75, black, sy=1.2, sz=0.5, rings=6, segs=10)
        foot_y = 0.045 * s
        if boots:
            P[shn].loft([(lerp3(s0, s1, 0.62), rs * 0.85, rs * 0.9), ((s1[0], foot_y + 0.02 * s, s1[2]), rs * 0.82, rs * 0.92)], shoe, sides=14)
        heel = (s1[0], foot_y, s1[2] - 0.02 * s)
        toe = (s1[0], foot_y - 0.005 * s, s1[2] + 0.16 * s)
        P[shn].loft([(heel, 0.045 * s, 0.045 * s), (lerp3(heel, toe, 0.5), 0.05 * s, 0.045 * s), (toe, 0.042 * s, 0.03 * s)], shoe, sides=12)
        P[shn].box((s1[0], 0.006 * s, s1[2] + 0.06 * s), (0.1 * s, 0.012 * s, 0.24 * s), black if not spec.get("sneaker") else white)  # sole

    # ---- armature + parts
    arm_data = bpy.data.armatures.new(name + "_rig")
    rig = bpy.data.objects.new(name, arm_data)
    col.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = {}
    for k, (par, hd, tl) in sk.items():
        b = arm_data.edit_bones.new(k)
        b.head = to_bl(hd); b.tail = to_bl(tl); b.roll = 0.0
        eb[k] = b
    for k, (par, hd, tl) in sk.items():
        if par:
            eb[k].parent = eb[par]
            eb[k].use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    objs = [rig]
    for k, part in P.items():
        ob = part.emit("%s_%s" % (name, k.replace(".", "_")), col)
        ob.parent = rig
        ob.parent_type = "BONE"
        ob.parent_bone = k
        ob.matrix_world = Matrix.Identity(4)
        objs.append(ob)
    make_actions(rig, spec)
    return rig, objs

# ------------------------------------------------------------------ animation
def key_pose(rig, frame, rots, hips_y=0.0, hips_z=0.0):
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
        r = rots.get(pb.name, (0, 0, 0))
        if pb.name.startswith("upper_arm"):
            r = (-r[0], r[1], r[2])   # pose tables use +X = swing forward; the arm bones' X axis is mirrored
        pb.rotation_euler = Euler(tuple(math.radians(a) for a in r), "XYZ")
        pb.keyframe_insert("rotation_euler", frame=frame)
        if pb.name == "hips":
            pb.location = Vector((0, hips_y, hips_z))
            pb.keyframe_insert("location", frame=frame)

def make_action(rig, name, frames):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data_create()
    rig.animation_data.action = act
    for fr in frames:
        f, rots, bob = fr[0], fr[1], fr[2]
        key_pose(rig, f, rots, hips_y=bob, hips_z=(fr[3] if len(fr) > 3 else 0.0))
    tr = rig.animation_data.nla_tracks.new()
    tr.name = name
    tr.strips.new(name, int(frames[0][0]), act)
    rig.animation_data.action = None
    return act

REST = {"upper_arm.L": (3, 0, -5), "upper_arm.R": (3, 0, 5), "forearm.L": (-12, 0, 0), "forearm.R": (-12, 0, 0)}

def P_(**kw):
    d = dict(REST)
    for k, v in kw.items():
        d[k.replace("_L", ".L").replace("_R", ".R")] = v
    return d

def cycle(n, frames_per, fn):
    return [(1 + i * frames_per, *fn(i / n)) for i in range(n + 1)]

def make_actions(rig, spec):
    stiff = 0.6 if spec.get("uniform") in ("army", "police", "bodyguard") else 1.0
    def walk(t, amp=1.0, arm=1.0):
        sw = math.sin(t * 2 * math.pi)
        kn = max(0.0, math.sin(t * 2 * math.pi + 1.2)); kn2 = max(0.0, math.sin(t * 2 * math.pi + 1.2 + math.pi))
        return P_(thigh_L=(-28 * sw * amp, 0, 0), shin_L=(42 * kn * amp, 0, 0), thigh_R=(28 * sw * amp, 0, 0), shin_R=(42 * kn2 * amp, 0, 0),
                  upper_arm_L=(22 * sw * arm * stiff, 0, -6), forearm_L=(-16 - 10 * max(0, sw), 0, 0),
                  upper_arm_R=(-22 * sw * arm * stiff, 0, 6), forearm_R=(-16 - 10 * max(0, -sw), 0, 0),
                  spine=(-3, 3 * sw, 0), chest=(0, -5 * sw, 0), head=(2, 2 * sw, 0)), abs(math.cos(t * 2 * math.pi)) * 0.03
    make_action(rig, "walk", cycle(8, 4, lambda t: walk(t)))
    def run(t):
        sw = math.sin(t * 2 * math.pi)
        kn = max(0.0, math.sin(t * 2 * math.pi + 1.0)); kn2 = max(0.0, math.sin(t * 2 * math.pi + 1.0 + math.pi))
        return P_(thigh_L=(-50 * sw - 10, 0, 0), shin_L=(25 + 70 * kn, 0, 0), thigh_R=(50 * sw - 10, 0, 0), shin_R=(25 + 70 * kn2, 0, 0),
                  upper_arm_L=(45 * sw, 0, -8), forearm_L=(-75, 0, 0), upper_arm_R=(-45 * sw, 0, 8), forearm_R=(-75, 0, 0),
                  spine=(-12, 6 * sw, 0), chest=(-3, -8 * sw, 0), head=(10, 0, 0)), abs(math.cos(t * 2 * math.pi)) * 0.06
    make_action(rig, "run", cycle(8, 2, run))
    idle = []
    for i, f in enumerate((1, 31, 61)):
        k = 1 if i == 1 else 0
        idle.append((f, P_(spine=(1.5 * k, 0, 0), chest=(1.5 * k, 0, 0), head=(-2 * k, 4 * k, 0),
                           upper_arm_L=(3, 0, -5 - 2 * k), upper_arm_R=(3, 0, 5 + 2 * k)), 0.004 * k))
    make_action(rig, "idle", idle)
    talk = []
    for i, f in enumerate((1, 13, 25, 37, 49)):
        g = (0, 1, 0, -1, 0)[i]
        talk.append((f, P_(upper_arm_R=(35 + 15 * g, 0, 12), forearm_R=(-60 - 20 * g, 0, 0), upper_arm_L=(12 - 10 * g, 0, -8),
                           forearm_L=(-30 + 12 * g, 0, 0), head=(-3 * g, 8 * g, 3 * g), chest=(0, 4 * g, 0)), 0.0))
    make_action(rig, "talk", talk)
    wave = []
    for i, f in enumerate((1, 9, 17, 25, 33)):
        g = (0, 1, -1, 1, 0)[i]
        wave.append((f, P_(upper_arm_L=(10, 0, -150), forearm_L=(0, 0, -25 * g - 10), head=(-4, 0, 0)), 0.0))
    make_action(rig, "wave", wave)
    sal = P_(upper_arm_R=(20, 0, 80), forearm_R=(-135, 40, 0), upper_arm_L=(0, 0, -3), forearm_L=(-4, 0, 0), chest=(-2, 0, 0), head=(-3, 0, 0))
    make_action(rig, "salute", [(1, P_(upper_arm_L=(0, 0, -3), forearm_L=(-4, 0, 0), upper_arm_R=(0, 0, 3), forearm_R=(-4, 0, 0)), 0.0), (9, sal, 0.0), (40, sal, 0.0), (48, P_(upper_arm_L=(0, 0, -3), forearm_L=(-4, 0, 0), upper_arm_R=(0, 0, 3), forearm_R=(-4, 0, 0)), 0.0)])
    guard = []
    for i, f in enumerate((1, 41, 81)):
        k = (0, 1, 0)[i]
        look = (0, 25, -25)[i]
        guard.append((f, P_(upper_arm_L=(28, 0, 12), forearm_L=(-70, -35, 0), upper_arm_R=(28, 0, -12), forearm_R=(-70, 35, 0),
                            thigh_L=(0, 0, -6), thigh_R=(0, 0, 6), head=(0, look, 0), chest=(1 * k, 0, 0)), 0.003 * k))
    make_action(rig, "guard", guard)
    radio = []
    for i, f in enumerate((1, 21, 41)):
        k = (0, 1, 0)[i]
        radio.append((f, P_(upper_arm_R=(25, 0, 55), forearm_R=(-140, 0, 0), head=(5, -10 + 6 * k, 6), upper_arm_L=(5, 0, -6)), 0.0))
    make_action(rig, "radio", radio)
    point = P_(upper_arm_R=(80, 0, 10), forearm_R=(-5, 0, 0), head=(0, -6, 0), chest=(0, -10, 0))
    make_action(rig, "point", [(1, dict(REST), 0.0), (10, point, 0.0), (36, point, 0.0), (46, dict(REST), 0.0)])
    look = []
    for i, f in enumerate((1, 25, 49, 73, 97)):
        y = (0, 50, 0, -50, 0)[i]
        look.append((f, P_(head=(0, y, 0), chest=(0, y * 0.3, 0)), 0.0))
    make_action(rig, "look_around", look)
    clap = []
    for i in range(7):
        k = i % 2
        clap.append((1 + i * 5, P_(upper_arm_L=(45, 0, 18 - 8 * k), forearm_L=(-60, -30 - 12 * k, 0), upper_arm_R=(45, 0, -18 + 8 * k), forearm_R=(-60, 30 + 12 * k, 0)), 0.0))
    make_action(rig, "clap", clap)
    sitp = P_(thigh_L=(85, 0, -4), shin_L=(-85, 0, 0), thigh_R=(85, 0, 4), shin_R=(-85, 0, 0), upper_arm_L=(20, 0, -8), forearm_L=(-40, 0, 0), upper_arm_R=(20, 0, 8), forearm_R=(-40, 0, 0))
    make_action(rig, "sit", [(1, sitp, -0.42, -0.08), (31, sitp, -0.425, -0.08)])

# ------------------------------------------------------------------ cast
POLICE_BLUE = (0.12, 0.18, 0.34)
CAST = [
    # everyday civilians (replace citizen_01..08)
    dict(name="citizen_01", height=1.79, build=1.04, skin=(0.36, 0.22, 0.14), hair=(0.03, 0.025, 0.02), top=(0.15, 0.36, 0.62), legs=(0.14, 0.16, 0.24), shoes=(0.92, 0.92, 0.9), sneaker=True, hair_style="fade", uniform="civilian", long_sleeves=False),
    dict(name="citizen_02", height=1.66, female=True, build=0.95, skin=(0.47, 0.31, 0.2), hair=(0.05, 0.035, 0.03), top=(0.86, 0.42, 0.32), legs=(0.2, 0.22, 0.3), skirt=(0.2, 0.22, 0.3), bare_legs=True, shoes=(0.2, 0.1, 0.08), hair_style="bun", uniform="civilian", long_sleeves=False, bag=(0.6, 0.35, 0.2), belt=False),
    dict(name="citizen_03", height=1.83, build=1.1, skin=(0.25, 0.14, 0.09), hair=(0.025, 0.022, 0.02), top=(0.9, 0.9, 0.88), jacket=(0.22, 0.25, 0.3), legs=(0.18, 0.16, 0.13), hair_style="buzz", uniform="civilian", beard=True, bag=(0.32, 0.2, 0.1)),
    dict(name="citizen_04", height=1.7, female=True, build=0.95, skin=(0.58, 0.4, 0.27), hair=(0.17, 0.12, 0.08), top=(0.95, 0.88, 0.7), legs=(0.25, 0.32, 0.5), shoes=(0.9, 0.9, 0.9), sneaker=True, hair_style="long", uniform="civilian", long_sleeves=False),
    dict(name="citizen_05", height=1.76, build=1.0, skin=(0.31, 0.18, 0.11), hair=(0.05, 0.04, 0.035), top=(0.95, 0.75, 0.2), legs=(0.12, 0.12, 0.14), shoes=(0.1, 0.1, 0.1), hair_style="short", hat="cap", hat_color=(0.12, 0.2, 0.45), uniform="civilian", long_sleeves=False),
    dict(name="citizen_06", height=1.6, female=True, build=0.92, skin=(0.42, 0.27, 0.17), hair=(0.04, 0.03, 0.025), top=(0.3, 0.6, 0.45), jacket=(0.85, 0.82, 0.74), legs=(0.18, 0.18, 0.22), hair_style="braids", uniform="civilian", bag=(0.75, 0.2, 0.25)),
    dict(name="citizen_07", height=1.85, build=1.15, skin=(0.36, 0.22, 0.14), hair=(0.03, 0.025, 0.02), top=(0.62, 0.15, 0.18), legs=(0.1, 0.1, 0.12), shoes=(0.9, 0.3, 0.1), sneaker=True, hair_style="afro", uniform="civilian", long_sleeves=False),
    dict(name="citizen_08", height=1.68, female=True, build=0.95, skin=(0.25, 0.14, 0.09), hair=(0.025, 0.022, 0.02), top=(0.55, 0.3, 0.7), legs=(0.15, 0.2, 0.18), skirt=(0.95, 0.75, 0.2), bare_legs=True, shoes=(0.95, 0.95, 0.95), sneaker=True, hair_style="afro", uniform="civilian", long_sleeves=False, belt=False),
    # services
    dict(name="police_01", height=1.8, build=1.08, skin=(0.33, 0.2, 0.12), hair=(0.03, 0.025, 0.02), top=POLICE_BLUE, legs=(0.07, 0.08, 0.12), accent=(0.85, 1.0, 0.2), accent_emit=0.6, hair_style="buzz", hat="police_cap", uniform="police"),
    dict(name="police_02", height=1.7, female=True, build=1.0, skin=(0.45, 0.29, 0.18), hair=(0.03, 0.025, 0.02), top=POLICE_BLUE, legs=(0.07, 0.08, 0.12), accent=(0.85, 1.0, 0.2), accent_emit=0.6, hair_style="bun", hat="police_cap", uniform="police"),
    dict(name="soldier_01", height=1.82, build=1.12, skin=(0.3, 0.18, 0.11), hair=(0.03, 0.025, 0.02), top=(0.6, 0.6, 0.5), top_tex="camo_woodland.png", legs=(0.6, 0.6, 0.5), legs_tex="camo_woodland.png", shoes=(0.14, 0.11, 0.08), gloves=(0.1, 0.1, 0.08), hair_style="buzz", hat="army_helmet", uniform="army"),
    dict(name="soldier_02", height=1.76, build=1.06, skin=(0.4, 0.26, 0.16), hair=(0.03, 0.025, 0.02), top=(0.6, 0.6, 0.6), top_tex="camo_urban.png", legs=(0.6, 0.6, 0.6), legs_tex="camo_urban.png", shoes=(0.08, 0.08, 0.08), gloves=(0.08, 0.08, 0.08), hair_style="buzz", hat="beret", hat_color=(0.45, 0.06, 0.08), uniform="army"),
    dict(name="pilot_01", height=1.78, build=1.02, skin=(0.36, 0.22, 0.14), hair=(0.03, 0.025, 0.02), top=(0.3, 0.34, 0.24), legs=(0.3, 0.34, 0.24), shoes=(0.1, 0.08, 0.06), gloves=(0.12, 0.1, 0.08), accent=(0.9, 0.9, 0.85), hair_style="short", hat="pilot_helmet", uniform="pilot"),
    dict(name="bodyguard_01", height=1.9, build=1.2, skin=(0.25, 0.14, 0.09), hair=(0.02, 0.02, 0.02), top=(0.06, 0.06, 0.07), legs=(0.06, 0.06, 0.07), shoes=(0.03, 0.03, 0.03), hair_style="buzz", sunglasses=True, earpiece=True, uniform="bodyguard"),
    dict(name="bodyguard_02", height=1.86, build=1.16, skin=(0.36, 0.22, 0.14), hair=(0.02, 0.02, 0.02), top=(0.07, 0.07, 0.08), legs=(0.07, 0.07, 0.08), shoes=(0.03, 0.03, 0.03), hair_style="fade", beard=True, sunglasses=True, earpiece=True, uniform="bodyguard", tie=(0.05, 0.35, 0.2)),
    dict(name="paramedic_01", height=1.72, female=True, build=1.0, skin=(0.33, 0.2, 0.12), hair=(0.03, 0.025, 0.02), top=(0.1, 0.4, 0.3), legs=(0.1, 0.4, 0.3), accent=(0.85, 1.0, 0.25), accent_emit=0.5, hair_style="ponytail", uniform="paramedic"),
    dict(name="business_01", height=1.69, female=True, build=0.95, skin=(0.5, 0.33, 0.21), hair=(0.06, 0.04, 0.03), top=(0.15, 0.17, 0.25), legs=(0.15, 0.17, 0.25), skirt=(0.15, 0.17, 0.25), bare_legs=True, shoes=(0.4, 0.05, 0.08), hair_style="long", uniform="business", tie_on=False, belt=False),
]
