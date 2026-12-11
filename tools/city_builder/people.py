"""Rigged low-poly Landly City citizens (Blender).

Each citizen is an armature with 12 bones and rigid body parts parented to the bones (no skin
weights, so limbs can never stretch). Actions: idle, walk, talk, wave. Godot imports them as one
AnimationPlayer per model. Positions are authored in Godot coordinates (y up, +z = facing)."""
import math
import bpy
from mathutils import Matrix, Vector, Euler
from citylib import Builder, Xf, material, to_bl, MATS

# name: (parent, head (godot xyz), tail)
def skeleton(h):
    s = h / 1.75
    hip = 0.95 * s; chest = 1.32 * s; neck = 1.50 * s; sh = 1.44 * s; head_top = h
    return {
        "hips": (None, (0, hip - 0.05 * s, 0), (0, hip + 0.08 * s, 0)),
        "spine": ("hips", (0, hip + 0.08 * s, 0), (0, chest, 0)),
        "chest": ("spine", (0, chest, 0), (0, neck, 0)),
        "head": ("chest", (0, neck, 0), (0, head_top, 0)),
        "upper_arm.L": ("chest", (0.19 * s, sh, 0), (0.22 * s, sh - 0.29 * s, 0)),
        "forearm.L": ("upper_arm.L", (0.22 * s, sh - 0.29 * s, 0), (0.23 * s, sh - 0.55 * s, 0.02)),
        "upper_arm.R": ("chest", (-0.19 * s, sh, 0), (-0.22 * s, sh - 0.29 * s, 0)),
        "forearm.R": ("upper_arm.R", (-0.22 * s, sh - 0.29 * s, 0), (-0.23 * s, sh - 0.55 * s, 0.02)),
        "thigh.L": ("hips", (0.1 * s, hip - 0.04 * s, 0), (0.1 * s, 0.5 * s, 0.01)),
        "shin.L": ("thigh.L", (0.1 * s, 0.5 * s, 0.01), (0.1 * s, 0.09 * s, -0.01)),
        "thigh.R": ("hips", (-0.1 * s, hip - 0.04 * s, 0), (-0.1 * s, 0.5 * s, 0.01)),
        "shin.R": ("thigh.R", (-0.1 * s, 0.5 * s, 0.01), (-0.1 * s, 0.09 * s, -0.01)),
    }

def limb(B, a, b, r0, r1, mat, sides=7):
    """Tapered cylinder from point a to b (any direction)."""
    ax = Vector(b) - Vector(a); n = ax.normalized()
    ref = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))
    u = n.cross(ref).normalized(); v = n.cross(u)
    ring = lambda c, r: [tuple(Vector(c) + (u * math.cos(2 * math.pi * k / sides) + v * math.sin(2 * math.pi * k / sides)) * r) for k in range(sides)]
    A, Bb = ring(a, r0), ring(b, r1)
    for k in range(sides):
        q = [A[k], A[(k + 1) % sides], Bb[(k + 1) % sides], Bb[k]]
        mid = (Vector(q[0]) + Vector(q[2])) / 2
        out = mid - (Vector(a) + Vector(b)) / 2
        out = out - n * out.dot(n)
        B.poly(q, mat, outward=tuple(out))
    B.poly(list(reversed(A)), mat, outward=tuple(-n))
    B.poly(Bb, mat, outward=tuple(n))

def blob(B, c, r, mat, sy=1.0, sz=1.0, rings=6, segs=10):
    for i in range(rings):
        for j in range(segs):
            def P(ii, jj):
                th = math.pi * ii / rings; ph = 2 * math.pi * jj / segs
                return (c[0] + r * math.sin(th) * math.cos(ph), c[1] + r * sy * math.cos(th), c[2] + r * sz * math.sin(th) * math.sin(ph))
            pts = [P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)]
            if i == 0: pts = [pts[0], pts[1], pts[2]]
            elif i == rings - 1: pts = [pts[0], pts[1], pts[3]]
            cen = [sum(p[k] for p in pts) / len(pts) for k in range(3)]
            B.poly(pts, mat, outward=(cen[0] - c[0], cen[1] - c[1], cen[2] - c[2]))

def slab(B, c, s, mat):
    B.box(c, s, {"side": mat, "top": mat, "bottom": mat})

def build_citizen(spec, collection):
    """spec: dict(name, height, build (0.85..1.2 width), skin, hair, shirt, pants, shoes, hair_style,
    outfit ('tee','jacket','dress','uniform'), bag)."""
    name = spec["name"]; h = spec["height"]; s = h / 1.75; wd = spec.get("build", 1.0)
    # skin/hair specs are linear values; clothing specs are sRGB (picked by eye) and converted
    lin = lambda c: tuple(pow(v, 2.2) for v in c)
    mk = lambda key, col, rough=0.75: material("%s_%s" % (name, key), color=col, rough=rough)
    skin = mk("skin", spec["skin"], 0.6); hair = mk("hair", spec["hair"], 0.8)
    shirt = mk("shirt", lin(spec["shirt"])); pants = mk("pants", lin(spec["pants"])); shoes = mk("shoes", lin(spec["shoes"]), 0.5)
    eye = material("npc_eye", color=(0.03, 0.03, 0.035), rough=0.3)
    white = material("npc_white", color=(0.95, 0.95, 0.93), rough=0.5)
    sk = skeleton(h)
    parts = {k: Builder(1000.0) for k in sk}
    P = lambda k, i: sk[k][1] if i == 0 else sk[k][2]
    outfit = spec.get("outfit", "tee")
    # torso
    hip_y = sk["hips"][1][1]; chest_y = sk["chest"][1][1]; neck_y = sk["head"][1][1]
    slab(parts["hips"], (0, hip_y + 0.03 * s, 0), (0.34 * s * wd, 0.2 * s, 0.2 * s), pants)
    limb(parts["spine"], (0, hip_y + 0.1 * s, 0), (0, chest_y, 0.005), 0.15 * s * wd, 0.17 * s * wd, shirt, 8)
    limb(parts["chest"], (0, chest_y, 0.005), (0, neck_y - 0.02 * s, 0), 0.17 * s * wd, 0.2 * s * wd, shirt, 8)
    blob(parts["chest"], (0, neck_y - 0.04 * s, 0), 0.2 * s * wd, shirt, sy=0.35, rings=4, segs=10)
    if outfit == "jacket":
        for side in (-1, 1):
            limb(parts["chest"], (side * 0.06 * s, chest_y - 0.02, 0.17 * s * wd), (side * 0.07 * s, neck_y - 0.06 * s, 0.17 * s * wd), 0.012, 0.012, white, 4)
    if outfit == "uniform":
        slab(parts["chest"], (0, chest_y + 0.08 * s, 0.18 * s * wd), (0.08 * s, 0.06 * s, 0.01), material("npc_badge", color=(0.9, 0.75, 0.2), rough=0.3, metal=0.8))
    if outfit == "dress":
        limb(parts["hips"], (0, hip_y + 0.08 * s, 0), (0, 0.55 * s, 0), 0.17 * s * wd, 0.27 * s * wd, shirt, 10)
    if spec.get("bag"):
        slab(parts["chest"], (0, chest_y + 0.02, -0.2 * s * wd), (0.28 * s, 0.34 * s, 0.12 * s), mk("bag", lin(spec["bag"]), 0.7))
    # neck + head
    limb(parts["head"], (0, neck_y - 0.02, 0), (0, neck_y + 0.07 * s, 0), 0.05 * s, 0.05 * s, skin, 6)
    hc = (0, neck_y + 0.15 * s, 0.01); hr = 0.11 * s
    blob(parts["head"], hc, hr, skin, sy=1.18, sz=1.05)
    for side in (-1, 1):
        slab(parts["head"], (side * 0.04 * s, hc[1] + 0.015 * s, hc[2] + hr * 1.0), (0.025 * s, 0.022 * s, 0.01), eye)
        slab(parts["head"], (side * hr * 0.98, hc[1], hc[2]), (0.02 * s, 0.05 * s, 0.035 * s), skin)
    slab(parts["head"], (0, hc[1] - 0.06 * s, hc[2] + hr * 0.93), (0.045 * s, 0.01 * s, 0.01), mk("lip", tuple(c * 0.7 for c in spec["skin"]), 0.6))
    hs = spec.get("hair_style", "short")
    if hs == "short":
        blob(parts["head"], (hc[0], hc[1] + 0.035 * s, hc[2] - 0.012), hr * 1.07, hair, sy=0.9, rings=4, segs=10)
    elif hs == "bun":
        blob(parts["head"], (hc[0], hc[1] + 0.03 * s, hc[2] - 0.015), hr * 1.08, hair, sy=0.95, rings=4, segs=10)
        blob(parts["head"], (0, hc[1] + 0.12 * s, hc[2] - 0.09 * s), 0.055 * s, hair)
    elif hs == "long":
        blob(parts["head"], (hc[0], hc[1] + 0.03 * s, hc[2] - 0.015), hr * 1.09, hair, sy=0.95, rings=4, segs=10)
        slab(parts["head"], (0, hc[1] - 0.08 * s, hc[2] - 0.07 * s), (0.22 * s, 0.26 * s, 0.07 * s), hair)
    elif hs == "cap":
        blob(parts["head"], (hc[0], hc[1] + 0.045 * s, hc[2] - 0.01), hr * 1.06, hair, sy=0.8, rings=4, segs=10)
        slab(parts["head"], (0, hc[1] + 0.06 * s, hc[2] + 0.11 * s), (0.18 * s, 0.015, 0.1 * s), hair)
    elif hs == "bald":
        pass
    # arms
    sleeve_long = outfit in ("jacket", "uniform")
    for side, sfx in ((1, "L"), (-1, "R")):
        ua, fa = "upper_arm." + sfx, "forearm." + sfx
        a0, a1 = P(ua, 0), P(ua, 1)
        blob(parts[ua], a0, 0.065 * s * wd, shirt, rings=4, segs=8)
        limb(parts[ua], a0, a1, 0.055 * s * wd, 0.045 * s, shirt if sleeve_long or outfit == "tee" else skin, 7)
        f0, f1 = P(fa, 0), P(fa, 1)
        limb(parts[fa], f0, f1, 0.042 * s, 0.035 * s, shirt if sleeve_long else skin, 7)
        blob(parts[fa], (f1[0], f1[1] - 0.05 * s, f1[2]), 0.045 * s, skin, sy=1.3, rings=4, segs=7)
        # legs
        th, sh = "thigh." + sfx, "shin." + sfx
        t0, t1 = P(th, 0), P(th, 1)
        legmat = skin if outfit == "dress" else pants
        limb(parts[th], t0, t1, 0.085 * s * wd, 0.062 * s, legmat, 7)
        s0, s1 = P(sh, 0), P(sh, 1)
        limb(parts[sh], s0, s1, 0.058 * s, 0.045 * s, legmat, 7)
        slab(parts[sh], (s1[0], 0.045 * s, s1[2] + 0.05 * s), (0.1 * s, 0.09 * s, 0.26 * s), shoes)
    # armature
    arm_data = bpy.data.armatures.new(name + "_rig")
    rig = bpy.data.objects.new(name, arm_data)
    collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = {}
    for k, (par, hd, tl) in sk.items():
        b = arm_data.edit_bones.new(k)
        b.head = to_bl(hd); b.tail = to_bl(tl)
        b.roll = 0.0
        eb[k] = b
    for k, (par, hd, tl) in sk.items():
        if par:
            eb[k].parent = eb[par]
            eb[k].use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    objs = [rig]
    for k, B in parts.items():
        made = B.emit("%s_%s" % (name, k.replace(".", "_")), collection)
        for ob in made:
            ob.parent = rig
            ob.parent_type = "BONE"
            ob.parent_bone = k
            ob.matrix_world = Matrix.Identity(4)
            objs.append(ob)
    make_actions(rig, spec)
    return rig, objs

def key_pose(rig, frame, rots, hips_y=0.0, hips_z=0.0):
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
        r = rots.get(pb.name, (0, 0, 0))
        pb.rotation_euler = Euler(tuple(math.radians(a) for a in r), "XYZ")
        pb.keyframe_insert("rotation_euler", frame=frame)
        if pb.name == "hips":
            pb.location = Vector((0, hips_y, hips_z))
            pb.keyframe_insert("location", frame=frame)

def make_action(rig, name, frames):
    """frames: list of (frame, rots, hips_bob). Bone local axes: X = bend forward/back for limbs
    pointing down (Blender bone roll 0), Z = sideways."""
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data_create()
    rig.animation_data.action = act
    for (f, rots, bob) in frames:
        key_pose(rig, f, rots, hips_y=bob)
    try:
        for fc in act.fcurves:
            for kp in fc.keyframe_points:
                kp.interpolation = "BEZIER"
    except Exception:
        pass
    tr = rig.animation_data.nla_tracks.new()
    tr.name = name
    st = tr.strips.new(name, int(frames[0][0]), act)
    rig.animation_data.action = None
    return act

def make_actions(rig, spec):
    ph = spec.get("phase", 0)
    A = 1.0
    # Bones point down for legs/arms: rotating +X swings the limb forward (towards +Z in Godot).
    def walk_pose(t):
        sw = math.sin(t * 2 * math.pi)
        kn = max(0.0, math.sin(t * 2 * math.pi + 1.2))
        kn2 = max(0.0, math.sin(t * 2 * math.pi + 1.2 + math.pi))
        return {
            "thigh.L": (-28 * sw, 0, 0), "shin.L": (40 * kn, 0, 0),
            "thigh.R": (28 * sw, 0, 0), "shin.R": (40 * kn2, 0, 0),
            "upper_arm.L": (24 * sw, 0, -6), "forearm.L": (-18 - 10 * max(0, sw), 0, 0),
            "upper_arm.R": (-24 * sw, 0, 6), "forearm.R": (-18 - 10 * max(0, -sw), 0, 0),
            "spine": (-4, 3 * sw, 0), "chest": (0, -5 * sw, 0), "head": (2, 2 * sw, 0),
        }, abs(math.cos(t * 2 * math.pi)) * 0.035
    fr = []
    for i in range(9):
        t = i / 8.0
        p, bob = walk_pose(t)
        fr.append((1 + i * 4, p, bob))
    make_action(rig, "walk", fr)
    idle = []
    for i, f in enumerate((1, 31, 61)):
        k = 1 if i == 1 else 0
        idle.append((f, {"spine": (1.5 * k, 0, 0), "chest": (1.5 * k, 0, 0), "head": (-2 * k, 4 * k, 0),
                         "upper_arm.L": (2, 0, -4 - 2 * k), "upper_arm.R": (2, 0, 4 + 2 * k),
                         "forearm.L": (-10, 0, 0), "forearm.R": (-10, 0, 0)}, 0.005 * k))
    make_action(rig, "idle", idle)
    talk = []
    for i, f in enumerate((1, 13, 25, 37, 49)):
        g = (0, 1, 0, -1, 0)[i]
        talk.append((f, {"upper_arm.R": (35 + 15 * g, 0, 15), "forearm.R": (-55 - 20 * g, 0, 0),
                         "upper_arm.L": (10 - 10 * g, 0, -8), "forearm.L": (-25 + 10 * g, 0, 0),
                         "head": (-3 * g, 8 * g, 3 * g), "chest": (0, 4 * g, 0)}, 0.0))
    make_action(rig, "talk", talk)
    wave = []
    for i, f in enumerate((1, 9, 17, 25, 33)):
        g = (0, 1, -1, 1, 0)[i]
        wave.append((f, {"upper_arm.L": (10, 0, -150), "forearm.L": (0, 0, -25 * g - 10),
                         "upper_arm.R": (2, 0, 4), "forearm.R": (-10, 0, 0), "head": (-4, 0, 0)}, 0.0))
    make_action(rig, "wave", wave)

CITIZENS = [
    dict(name="citizen_01", height=1.78, build=1.05, skin=(0.36, 0.22, 0.14), hair=(0.03, 0.025, 0.02), shirt=(0.15, 0.36, 0.62), pants=(0.12, 0.13, 0.18), shoes=(0.9, 0.9, 0.88), hair_style="short", outfit="tee"),
    dict(name="citizen_02", height=1.66, build=0.92, skin=(0.47, 0.31, 0.2), hair=(0.05, 0.035, 0.03), shirt=(0.85, 0.42, 0.32), pants=(0.2, 0.22, 0.3), shoes=(0.2, 0.1, 0.08), hair_style="bun", outfit="dress"),
    dict(name="citizen_03", height=1.82, build=1.1, skin=(0.25, 0.14, 0.09), hair=(0.025, 0.022, 0.02), shirt=(0.22, 0.24, 0.26), pants=(0.16, 0.14, 0.12), shoes=(0.08, 0.08, 0.08), hair_style="bald", outfit="jacket", bag=(0.35, 0.2, 0.1)),
    dict(name="citizen_04", height=1.7, build=0.95, skin=(0.58, 0.4, 0.27), hair=(0.17, 0.12, 0.08), shirt=(0.95, 0.88, 0.7), pants=(0.25, 0.3, 0.45), shoes=(0.85, 0.85, 0.85), hair_style="long", outfit="tee"),
    dict(name="citizen_05", height=1.76, build=1.0, skin=(0.31, 0.18, 0.11), hair=(0.12, 0.13, 0.15), shirt=(0.12, 0.2, 0.3), pants=(0.12, 0.2, 0.3), shoes=(0.05, 0.05, 0.05), hair_style="cap", outfit="uniform"),
    dict(name="citizen_06", height=1.6, build=0.9, skin=(0.64, 0.46, 0.32), hair=(0.07, 0.045, 0.03), shirt=(0.3, 0.6, 0.45), pants=(0.85, 0.82, 0.75), shoes=(0.6, 0.35, 0.2), hair_style="long", outfit="jacket", bag=(0.75, 0.2, 0.25)),
    dict(name="citizen_07", height=1.84, build=1.15, skin=(0.36, 0.22, 0.14), hair=(0.03, 0.025, 0.02), shirt=(0.62, 0.15, 0.18), pants=(0.1, 0.1, 0.12), shoes=(0.9, 0.3, 0.1), hair_style="cap", outfit="tee"),
    dict(name="citizen_08", height=1.68, build=0.95, skin=(0.25, 0.14, 0.09), hair=(0.025, 0.022, 0.02), shirt=(0.95, 0.75, 0.2), pants=(0.15, 0.2, 0.18), shoes=(0.95, 0.95, 0.95), hair_style="bun", outfit="dress"),
]
