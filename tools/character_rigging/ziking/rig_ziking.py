# Rig + animate Ziking in Blender: 29-bone skeleton (fingers, thumbs, toes, extra spine bone, sword/muzzle sockets),
# his Ash Steel Sword (in his fist / sheathed on his back), scabbard and strap, and 23 animation clips. Same framework as rig_goodshina.py.
# Run: blender --background --python rig_ziking.py -- --src ziking_static.glb --out ziking.glb
import bpy, bmesh, math, mathutils, numpy as np, sys
from mathutils import Vector
arg = lambda k, d: sys.argv[sys.argv.index(k)+1] if k in sys.argv else d
SRC = arg('--src', 'ziking_static.glb'); OUT = arg('--out', 'ziking.glb')
FPS = 30
bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene
scn.render.fps = FPS
bpy.ops.import_scene.gltf(filepath=SRC)
obj = [o for o in scn.objects if o.type == 'MESH'][0]
obj.name = "Ziking_Mesh"
bpy.context.view_layer.objects.active = obj
obj.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
# One level of plain subdivision so joints bend smoothly
sub = obj.modifiers.new("Sub", 'SUBSURF'); sub.subdivision_type = 'SIMPLE'; sub.levels = 1
bpy.ops.object.modifier_apply(modifier="Sub")
co = np.array([v.co[:] for v in obj.data.vertices])
dz = -co[:, 2].min()
for v in obj.data.vertices:
    v.co.z += dz
print("verts", len(obj.data.vertices), "height", co[:, 2].max() + dz)
Z = lambda z: z + dz

# ---------------- skeleton (measured with measure_landmarks.py; centre-origin, front faces -Y, his left is +X)
arm_data = bpy.data.armatures.new("Ziking_Skeleton")
arm = bpy.data.objects.new("Ziking_Rig", arm_data)
scn.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='EDIT')
eb = arm_data.edit_bones
def bone(name, h, t, parent=None, deform=True):
    b = eb.new(name)
    b.head = (h[0], h[1], Z(h[2])); b.tail = (t[0], t[1], Z(t[2]))
    if parent: b.parent = eb[parent]
    b.align_roll(mathutils.Vector((0, -1, 0)) if abs(b.vector.normalized().y) < 0.9 else mathutils.Vector((0, 0, 1)))
    b.use_deform = deform
    return b
bone("hips",      (0, 0.02, -0.13), (0, 0.02, 0.05))
bone("spine",     (0, 0.02, 0.05), (0, 0.02, 0.22), "hips")
bone("spine.001", (0, 0.02, 0.22), (0, 0.02, 0.40), "spine")
bone("chest",     (0, 0.02, 0.40), (0, 0.02, 0.62), "spine.001")
bone("neck",      (0, 0.0, 0.62), (0, -0.01, 0.72), "chest")
bone("head",      (0, -0.01, 0.72), (0, 0.0, 0.94), "neck")
ARM = {"L": ((0.19, 0.02, 0.57), (0.27, 0.0, 0.25), (0.33, -0.03, 0.0), (0.315, -0.04, -0.10), (0.30, -0.05, -0.18), (0.31, -0.06, -0.03), (0.29, -0.09, -0.09)),
       "R": ((-0.19, 0.02, 0.57), (-0.27, 0.05, 0.25), (-0.34, 0.03, 0.0), (-0.33, 0.0, -0.10), (-0.32, -0.02, -0.18), (-0.32, -0.02, -0.03), (-0.30, -0.05, -0.09))}
LEG = {"L": ((0.10, 0.0, -0.13), (0.17, 0.0, -0.47), (0.23, 0.03, -0.80), (0.26, -0.08, -0.91), (0.27, -0.17, -0.93)),
       "R": ((-0.10, 0.02, -0.13), (-0.175, 0.04, -0.47), (-0.235, 0.05, -0.80), (-0.26, -0.08, -0.91), (-0.27, -0.17, -0.93))}
for s in ("L", "R"):
    sh, el, wr, kn_, ft, th0, th1 = ARM[s]; hp, kn, an, ba, tt = LEG[s]
    x = 1 if s == "L" else -1
    bone(f"shoulder.{s}", (0.04*x, 0.02, 0.58), sh, "chest")
    bone(f"upper_arm.{s}", sh, el, f"shoulder.{s}")
    bone(f"forearm.{s}", el, wr, f"upper_arm.{s}")
    bone(f"hand.{s}", wr, kn_, f"forearm.{s}")
    bone(f"fingers.{s}", kn_, ft, f"hand.{s}")
    bone(f"thumb.{s}", th0, th1, f"hand.{s}")
    bone(f"thigh.{s}", hp, kn, "hips")
    bone(f"shin.{s}", kn, an, f"thigh.{s}")
    bone(f"foot.{s}", an, ba, f"shin.{s}")
    bone(f"toe.{s}", ba, tt, f"foot.{s}")
# Sockets: the sword in his right fist, the sheathed sword on his back, where Control Bolts leave his hand
PALM_R = (-0.335, -0.01, -0.065)
bone("weapon.R", PALM_R, (PALM_R[0], PALM_R[1]-0.12, PALM_R[2]), "hand.R", deform=False)
BACK_GUARD = (-0.17, 0.19, 0.66)
bone("sword_back", BACK_GUARD, (BACK_GUARD[0]+0.05, BACK_GUARD[1], BACK_GUARD[2]-0.10), "chest", deform=False)
bone("muzzle.R", (-0.33, -0.03, -0.12), (-0.33, -0.15, -0.12), "hand.R", deform=False)
segs = {b.name: (b.head.copy(), b.tail.copy()) for b in eb if b.use_deform}
bpy.ops.object.mode_set(mode='OBJECT')
print("bones", len(arm_data.bones))

def seg_dist(p, a, b):
    ab = b - a; t = max(0.0, min(1.0, (p - a).dot(ab) / ab.dot(ab)))
    return (p - (a + ab * t)).length
# ---------------- skin weights: bone heat on a watertight voxel proxy, transferred to the real mesh
proxy = obj.copy(); proxy.data = obj.data.copy(); proxy.name = "Ziking_Proxy"; scn.collection.objects.link(proxy)
proxy.parent = None
for m in list(proxy.modifiers): proxy.modifiers.remove(m)
proxy.vertex_groups.clear()
rm = proxy.modifiers.new("Remesh", 'REMESH'); rm.mode = 'VOXEL'; rm.voxel_size = float(arg('--voxel', '0.008'))
bpy.ops.object.select_all(action='DESELECT'); proxy.select_set(True); bpy.context.view_layer.objects.active = proxy
bpy.ops.object.modifier_apply(modifier="Remesh")
dec = proxy.modifiers.new("Dec", 'DECIMATE'); dec.ratio = 0.5; bpy.ops.object.modifier_apply(modifier="Dec")
print("proxy verts", len(proxy.data.vertices))
bpy.ops.object.select_all(action='DESELECT'); proxy.select_set(True); arm.select_set(True); bpy.context.view_layer.objects.active = arm
bpy.ops.object.parent_set(type='ARMATURE_AUTO')
dt = obj.modifiers.new("DT", 'DATA_TRANSFER'); dt.object = proxy; dt.use_vert_data = True
dt.data_types_verts = {'VGROUP_WEIGHTS'}; dt.vert_mapping = 'POLYINTERP_NEAREST'
dt.layers_vgroup_select_src = 'ALL'; dt.layers_vgroup_select_dst = 'NAME'
bpy.ops.object.select_all(action='DESELECT'); obj.select_set(True); bpy.context.view_layer.objects.active = obj
bpy.ops.object.modifier_move_to_index(modifier="DT", index=0)
bpy.ops.object.datalayout_transfer(modifier="DT")
bpy.ops.object.modifier_apply(modifier="DT")
bpy.data.objects.remove(proxy)
obj.parent = arm
mod = obj.modifiers.new('Armature', 'ARMATURE'); mod.object = arm
# Lower arms hang free of the body below the elbows; make sure no torso/leg weight leaks onto them and vice versa
gi = {g.index: g.name for g in obj.vertex_groups}
ARMS = ("forearm", "hand", "fingers", "thumb")
split_z = Z(0.22)
for v in obj.data.vertices:
    if v.co.z >= split_z: continue
    a = sum(g.weight for g in v.groups if gi[g.group].split(".")[0] in ARMS)
    t = sum(g.weight for g in v.groups) or 1.0
    keep_arm = a / t > 0.5
    for g in list(v.groups):
        is_arm = gi[g.group].split(".")[0] in ARMS or gi[g.group].startswith("upper_arm")
        if is_arm != keep_arm:
            obj.vertex_groups[g.group].remove([v.index])
bpy.ops.object.select_all(action='DESELECT'); obj.select_set(True); bpy.context.view_layer.objects.active = obj
bpy.ops.object.vertex_group_normalize_all(lock_active=False)
missing = 0
for v in obj.data.vertices:
    if sum(g.weight for g in v.groups) < 1e-4:
        missing += 1
        n = min(segs, key=lambda n: seg_dist(v.co, *segs[n]))
        g = obj.vertex_groups.get(n) or obj.vertex_groups.new(name=n)
        g.add([v.index], 1.0, 'REPLACE')
print("weights done; vertices filled by distance:", missing, "of", len(obj.data.vertices))

# ---------------- Ash Steel Sword + scabbard (modelled along +Z, guard at the origin)
def mat(name, color, metal, rough, emit=None, strength=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1); b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rough
    if emit is not None:
        b.inputs["Emission Color"].default_value = (*emit, 1); b.inputs["Emission Strength"].default_value = strength
    return m
M_STEEL = mat("Ash_Steel", (0.56, 0.58, 0.60), 1.0, 0.28)
M_EDGE = mat("Ash_Edge", (0.86, 0.88, 0.90), 1.0, 0.12)
M_BLUE = mat("BQ_Blue_Glow", (0.06, 0.45, 1.0), 0.0, 0.3, (0.08, 0.55, 1.0), 4.0)
M_GUN = mat("Gunmetal", (0.17, 0.18, 0.20), 0.9, 0.35)
M_GRIP = mat("Grip_Black", (0.03, 0.03, 0.035), 0.0, 0.8)
M_ASH = mat("Ash_Band", (0.42, 0.43, 0.45), 0.6, 0.45)
M_SCAB = mat("Scabbard", (0.04, 0.045, 0.055), 0.2, 0.55)

def add_mesh(name, verts, faces, material):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(name, me); scn.collection.objects.link(o); o.data.materials.append(material)
    return o
def prism(name, profile, z0, z1, material, scale_top=1.0):
    n = len(profile)
    verts = [(x, y, z0) for x, y in profile] + [(x*scale_top, y*scale_top, z1) for x, y in profile]
    faces = [list(range(n))[::-1], list(range(n, 2*n))] + [[i, (i+1) % n, n+(i+1) % n, n+i] for i in range(n)]
    return add_mesh(name, verts, faces, material)
def circle(r, n=12, sx=1.0, sy=1.0):
    return [(r*sx*math.cos(2*math.pi*i/n), r*sy*math.sin(2*math.pi*i/n)) for i in range(n)]
def blade_parts(tag):
    L, W, T = 0.86, 0.022, 0.006   # blade length, half-width, half-thickness
    tip = L + 0.09
    # diamond cross-section blade with a pointed tip
    sec = [(-W, 0), (0, -T), (W, 0), (0, T)]
    verts = [(x, y, 0.02) for x, y in sec] + [(x*0.92, y*0.9, L) for x, y in sec] + [(0, 0, tip)]
    faces = [[0, 1, 2, 3][::-1]] + [[i, (i+1) % 4, 4+(i+1) % 4, 4+i] for i in range(4)] + [[4+i, 4+(i+1) % 4, 8] for i in range(4)]
    blade = add_mesh(f"blade_{tag}", verts, faces, M_STEEL)
    # bright honed edges and a glowing BQ-blue fuller down the middle of each face
    e1 = prism(f"edgeL_{tag}", [(-W-0.002, -0.0015), (-W+0.006, -0.0015), (-W+0.006, 0.0015), (-W-0.002, 0.0015)], 0.02, L, M_EDGE)
    e2 = prism(f"edgeR_{tag}", [(W-0.006, -0.0015), (W+0.002, -0.0015), (W+0.002, 0.0015), (W-0.006, 0.0015)], 0.02, L, M_EDGE)
    f1 = prism(f"fuller_{tag}", [(-0.005, -T-0.0012), (0.005, -T-0.0012), (0.005, T+0.0012), (-0.005, T+0.0012)], 0.05, L*0.8, M_BLUE)
    guard = prism(f"guard_{tag}", circle(0.07, 8, 1.0, 0.30), -0.012, 0.02, M_GUN)
    core = prism(f"core_{tag}", circle(0.018, 10, 1.0, 1.0), -0.016, 0.024, M_BLUE)
    grip = prism(f"grip_{tag}", circle(0.016, 10), -0.20, -0.012, M_GRIP)
    b1 = prism(f"band1_{tag}", circle(0.0185, 10), -0.07, -0.055, M_ASH)
    b2 = prism(f"band2_{tag}", circle(0.0185, 10), -0.15, -0.135, M_ASH)
    pommel = prism(f"pommel_{tag}", circle(0.026, 8), -0.235, -0.20, M_GUN, 0.75)
    gem = prism(f"gem_{tag}", circle(0.012, 8), -0.243, -0.234, M_BLUE)
    parts = [blade, e1, e2, f1, guard, core, grip, b1, b2, pommel, gem]
    bpy.ops.object.select_all(action='DESELECT')
    for p in parts: p.select_set(True)
    bpy.context.view_layer.objects.active = blade
    bpy.ops.object.join()
    return blade
def rigid_to_bone(o, bone_name, matrix):
    o.matrix_world = matrix
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for p in o.data.polygons: p.use_smooth = False
    g = o.vertex_groups.new(name=bone_name); g.add([v.index for v in o.data.vertices], 1.0, 'REPLACE')
    o.parent = arm
    m = o.modifiers.new('Armature', 'ARMATURE'); m.object = arm
# In his fist: grip centred in the palm, blade pointing forward
hand_sword = blade_parts("hand"); hand_sword.name = "Ziking_Sword_Hand"
rigid_to_bone(hand_sword, "weapon.R", mathutils.Matrix.Translation((PALM_R[0], PALM_R[1] - 0.10, Z(PALM_R[2]))) @ mathutils.Matrix.Rotation(math.radians(90), 4, 'X'))
# On his back: hilt over the right shoulder, blade running down to the left hip
d = Vector((0.43, 0.0, -0.90)).normalized()
back_rot = Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4()
back_sword = blade_parts("back"); back_sword.name = "Ziking_Sword_Back"
rigid_to_bone(back_sword, "sword_back", mathutils.Matrix.Translation((BACK_GUARD[0], BACK_GUARD[1], Z(BACK_GUARD[2]))) @ back_rot)
scab = prism("Ziking_Scabbard", circle(0.03, 12, 1.0, 0.35), 0.03, 0.93, M_SCAB, 0.8)
mouth = prism("scab_mouth", circle(0.034, 12, 1.0, 0.40), 0.0, 0.05, M_GUN)
chape = prism("scab_chape", circle(0.026, 12, 1.0, 0.35), 0.88, 0.96, M_GUN, 0.5)
strip = prism("scab_strip", [(-0.004, -0.012), (0.004, -0.012), (0.004, 0.012), (-0.004, 0.012)], 0.1, 0.85, M_BLUE)
strip.location = (0.0, 0.0, 0.0)
bpy.ops.object.select_all(action='DESELECT')
for p in (scab, mouth, chape, strip): p.select_set(True)
bpy.context.view_layer.objects.active = scab; bpy.ops.object.join()
rigid_to_bone(scab, "sword_back", mathutils.Matrix.Translation((BACK_GUARD[0], BACK_GUARD[1] + 0.008, Z(BACK_GUARD[2]))) @ back_rot)
# strap across the chest, skinned to the chest so it moves with him
strap_pts = [(-0.21, 0.17, 0.62), (-0.24, 0.0, 0.58), (-0.17, -0.155, 0.45), (0.0, -0.17, 0.30), (0.16, -0.155, 0.16), (0.23, 0.0, 0.10), (0.17, 0.165, 0.10)]
sv = []; sf = []
for i, (x, y, z) in enumerate(strap_pts):
    sv += [(x, y, Z(z) + 0.022), (x, y, Z(z) - 0.022)]
    if i: sf.append([2*i-2, 2*i-1, 2*i+1, 2*i])
strap = add_mesh("Ziking_Strap", sv, sf, M_GRIP)
for v in strap.data.vertices:  # push slightly off the body
    v.co.x *= 1.06; v.co.y *= 1.10
strap.modifiers.new("Solid", 'SOLIDIFY').thickness = 0.006
bpy.ops.object.select_all(action='DESELECT'); strap.select_set(True); bpy.context.view_layer.objects.active = strap
bpy.ops.object.modifier_apply(modifier="Solid")
g = strap.vertex_groups.new(name="chest"); g.add([v.index for v in strap.data.vertices], 1.0, 'REPLACE')
strap.parent = arm; strap.modifiers.new('Armature', 'ARMATURE').object = arm
for b in ("weapon.R", "sword_back", "muzzle.R"):
    arm_data.bones[b].use_deform = True   # sockets drive the rigid sword meshes

# ---------------- animations. Positive X rotation swings a bone forward (limbs) / bends forward (spine).
pb = arm.pose.bones
for b in pb: b.rotation_mode = 'XYZ'
arm.animation_data_create()
D = math.radians
ALL = [b.name for b in pb]
def pose(frame, rots, loc=None):
    for n, r in rots.items():
        pb[n].rotation_euler = tuple(D(a) for a in r)
        pb[n].keyframe_insert("rotation_euler", frame=frame)
    pb["hips"].location = loc if loc is not None else (0, 0, 0)  # bone-local: y = up, z = forward
    pb["hips"].keyframe_insert("location", frame=frame)
def clip(name, keys):
    act = bpy.data.actions.new(name)
    arm.animation_data.action = act
    for b in pb:
        b.rotation_euler = (0, 0, 0); b.location = (0, 0, 0)
    for f, rots, loc in keys:
        full = {n: (0, 0, 0) for n in ALL}; full.update(rots)
        pose(f, full, loc)
    t = arm.animation_data.nla_tracks.new(); t.name = name
    t.strips.new(name, 1, act)
    arm.animation_data.action = None
def M(*ds):
    out = {}
    for d_ in ds: out.update(d_)
    return out
FIST = {"fingers.L": (55, 0, 0), "fingers.R": (55, 0, 0), "thumb.L": (25, 0, 0), "thumb.R": (25, 0, 0)}
GRIP_R = {"fingers.R": (70, 0, 0), "thumb.R": (35, 0, 0)}
OPEN_R = {"fingers.R": (-15, 0, 0), "thumb.R": (-10, 0, 0)}
# --- loops
k = []
for f in range(1, 62, 15):
    s = math.sin((f - 1) / 60 * 2 * math.pi)
    k.append((f, M({"chest": (1.5*s, 0, 0), "spine.001": (0.8*s, 0, 0), "head": (-1*s, 2*s, 0), "upper_arm.L": (2*s, 0, 4), "upper_arm.R": (2*s, 0, -4),
                    "forearm.L": (8, 0, 0), "forearm.R": (8, 0, 0)}, FIST), (0, 0.004*s, 0)))
clip("idle", k)
SWORD_GUARD = {"upper_arm.R": (32, 0, -12), "forearm.R": (72, 0, 0), "hand.R": (-10, 0, 0), "upper_arm.L": (35, 0, 8), "forearm.L": (95, 0, 0),
               "chest": (2, 14, 0), "spine.001": (1, 6, 0), "head": (0, -12, 0), "thigh.L": (18, 0, 4), "shin.L": (-22, 0, 0), "thigh.R": (-12, 0, -4), "shin.R": (-16, 0, 0), "foot.L": (4, 0, 0)}
k = []
for f in range(1, 62, 15):
    s = math.sin((f - 1) / 60 * 2 * math.pi)
    p = dict(SWORD_GUARD); p["chest"] = (2 + 1.5*s, 14, 0); p["forearm.R"] = (72 + 3*s, 0, 0)
    k.append((f, M(p, GRIP_R, {"fingers.L": (55, 0, 0)}), (0, -0.03 + 0.004*s, 0)))
clip("sword_idle", k)
def gait(name, length, stride, knee, armsw, elbow, lean, bounce, twist):
    k = []
    for f in range(1, length + 2, 2):
        ph = (f - 1) / length * 2 * math.pi; s, c = math.sin(ph), math.cos(ph)
        k.append((f, M({
            "hips": (lean*0.4, 0, 0), "spine": (lean*0.2, twist*s*0.5, 0), "spine.001": (lean*0.2, twist*s*0.5, 0), "chest": (lean*0.3, twist*s, 0), "head": (-lean*0.8, 0, 0),
            "thigh.L": (stride*s, 0, 0), "thigh.R": (-stride*s, 0, 0),
            "shin.L": (-knee*max(0, -c), 0, 0), "shin.R": (-knee*max(0, c), 0, 0),
            "foot.L": (knee*0.3*max(0, -c), 0, 0), "foot.R": (knee*0.3*max(0, c), 0, 0),
            "toe.L": (-12*max(0, s), 0, 0), "toe.R": (-12*max(0, -s), 0, 0),
            "upper_arm.L": (-armsw*s, 0, 5), "upper_arm.R": (armsw*s, 0, -5),
            "forearm.L": (elbow, 0, 0), "forearm.R": (elbow, 0, 0)}, FIST), (0, -bounce*abs(s), 0)))
    clip(name, k)
gait("walk", 32, 24, 40, 18, 15, 3, 0.012, 4)
gait("run", 20, 42, 75, 40, 70, 14, 0.03, 7)
gait("sprint", 16, 52, 92, 55, 88, 24, 0.04, 9)
k = []
for f in range(1, 50, 8):
    t = (f - 1) / 48 * 2 * math.pi
    k.append((f, {"head": (4*math.sin(2*t), 4*math.cos(t), 0), "upper_arm.R": (25 + 12*math.sin(t), 0, -6), "forearm.R": (55 + 15*math.cos(t), 0, 0),
                  "upper_arm.L": (8, 0, 4), "forearm.L": (20, 0, 0), "chest": (2*math.sin(t), 3*math.sin(t), 0), "fingers.R": (10, 0, 0)}, None))
clip("talk", k)
# --- one-shots
crouch = {"thigh.L": (45, 0, 0), "thigh.R": (45, 0, 0), "shin.L": (-80, 0, 0), "shin.R": (-80, 0, 0), "foot.L": (35, 0, 0), "foot.R": (35, 0, 0), "spine": (12, 0, 0), "upper_arm.L": (-30, 0, 0), "upper_arm.R": (-30, 0, 0)}
clip("jump", [(1, {}, None), (5, crouch, (0, -0.16, 0)),
    (10, {"thigh.L": (-5, 0, 0), "thigh.R": (-5, 0, 0), "toe.L": (20, 0, 0), "toe.R": (20, 0, 0), "upper_arm.L": (60, 0, 0), "upper_arm.R": (60, 0, 0), "forearm.L": (20, 0, 0), "forearm.R": (20, 0, 0)}, (0, 0.02, 0)),
    (16, {"thigh.L": (55, 0, 0), "thigh.R": (30, 0, 0), "shin.L": (-70, 0, 0), "shin.R": (-50, 0, 0), "upper_arm.L": (40, 0, 0), "upper_arm.R": (40, 0, 0), "forearm.L": (40, 0, 0), "forearm.R": (40, 0, 0)}, None),
    (22, dict(crouch, **{"upper_arm.L": (10, 0, 0), "upper_arm.R": (10, 0, 0)}), (0, -0.10, 0)), (27, {}, None)])
guard = M({"upper_arm.L": (35, 0, 0), "upper_arm.R": (35, 0, 0), "forearm.L": (95, 0, 0), "forearm.R": (95, 0, 0), "thigh.L": (15, 0, 0), "thigh.R": (-10, 0, 0), "shin.L": (-20, 0, 0), "shin.R": (-15, 0, 0)}, FIST)
def punch(side, twist):
    d_ = dict(guard); d_.update({f"upper_arm.{side}": (85, 0, 0), f"forearm.{side}": (5, 0, 0), "chest": (5, twist, 0), "spine.001": (3, twist*0.5, 0)})
    return d_
# Close Combat: jab, cross
clip("attack", [(1, {}, None), (4, guard, (0, -0.04, 0)), (7, punch("L", 20), (0, -0.04, 0.03)), (11, guard, (0, -0.04, 0)),
    (14, punch("R", -28), (0, -0.05, 0.06)), (19, guard, (0, -0.04, 0)), (25, {}, None)])
# Front kick (every third close-combat press)
kick = M(guard, {"thigh.R": (95, 0, 0), "shin.R": (-8, 0, 0), "foot.R": (-25, 0, 0), "toe.R": (-15, 0, 0), "spine": (-10, 0, 0), "thigh.L": (-5, 0, 0), "shin.L": (-10, 0, 0)})
clip("kick", [(1, {}, None), (5, M(guard, {"thigh.R": (70, 0, 0), "shin.R": (-95, 0, 0)}), (0, -0.03, 0)), (9, kick, (0, 0.0, -0.03)), (15, kick, (0, 0.0, -0.03)),
    (20, M(guard, {"thigh.R": (60, 0, 0), "shin.R": (-90, 0, 0)}), (0, -0.03, 0)), (28, {}, None)])
# Block: forearms up in front of the face
blk = M({"upper_arm.L": (70, 0, 20), "upper_arm.R": (70, 0, -20), "forearm.L": (120, 0, 0), "forearm.R": (120, 0, 0), "head": (10, 0, 0), "spine": (8, 0, 0),
         "thigh.L": (25, 0, 0), "shin.L": (-30, 0, 0), "thigh.R": (5, 0, 0), "shin.R": (-25, 0, 0)}, FIST)
clip("block", [(1, {}, None), (5, blk, (0, -0.06, 0)), (20, blk, (0, -0.06, 0)), (28, {}, None)])
# Sword draw: reach over the right shoulder for the hilt (frame 8), then whip the blade round into guard
reach = M({"upper_arm.R": (155, 0, -25), "forearm.R": (125, 0, 0), "hand.R": (10, 0, 0), "head": (0, -20, 0), "chest": (-4, -10, 0),
           "upper_arm.L": (20, 0, 10), "forearm.L": (40, 0, 0)}, GRIP_R)
clip("sword_draw", [(1, M(FIST), None), (8, reach, (0, -0.01, 0)), (12, M(reach, {"upper_arm.R": (130, 0, -40), "forearm.R": (60, 0, 0)}), (0, -0.02, 0)),
    (18, M(SWORD_GUARD, GRIP_R), (0, -0.03, 0))])
clip("sword_sheathe", [(1, M(SWORD_GUARD, GRIP_R), (0, -0.03, 0)), (7, M(reach, {"upper_arm.R": (130, 0, -40), "forearm.R": (60, 0, 0)}), (0, -0.02, 0)),
    (12, reach, (0, -0.01, 0)), (20, M(FIST), None)])
# Sword combo: overhead cut, horizontal cut, rising cut
wind1 = M(GRIP_R, {"upper_arm.R": (165, 0, -10), "forearm.R": (45, 0, 0), "hand.R": (20, 0, 0), "upper_arm.L": (40, 0, 10), "forearm.L": (90, 0, 0), "chest": (-8, 10, 0), "spine.001": (-4, 0, 0),
                   "thigh.L": (20, 0, 0), "shin.L": (-25, 0, 0), "thigh.R": (-15, 0, 0)})
cut1 = M(GRIP_R, {"upper_arm.R": (55, 0, 5), "forearm.R": (5, 0, 0), "hand.R": (25, 0, 0), "upper_arm.L": (20, 0, 10), "forearm.L": (70, 0, 0), "chest": (14, -6, 0), "spine.001": (8, 0, 0),
                  "thigh.L": (45, 0, 0), "shin.L": (-45, 0, 0), "thigh.R": (-25, 0, 0), "shin.R": (-10, 0, 0)})
wind2 = M(GRIP_R, {"upper_arm.R": (75, 0, -75), "forearm.R": (30, 0, 0), "hand.R": (0, 0, 20), "upper_arm.L": (40, 0, 10), "forearm.L": (90, 0, 0), "chest": (0, 35, 0), "spine.001": (0, 15, 0),
                   "thigh.L": (25, 0, 0), "shin.L": (-25, 0, 0), "thigh.R": (-10, 0, 0)})
cut2 = M(GRIP_R, {"upper_arm.R": (85, 0, 25), "forearm.R": (10, 0, 0), "hand.R": (0, 0, -25), "upper_arm.L": (10, 0, 30), "forearm.L": (60, 0, 0), "chest": (4, -40, 0), "spine.001": (2, -18, 0),
                  "thigh.L": (35, 0, 0), "shin.L": (-35, 0, 0), "thigh.R": (-20, 0, 0)})
wind3 = M(GRIP_R, {"upper_arm.R": (-20, 0, -30), "forearm.R": (30, 0, 0), "hand.R": (-30, 0, 0), "chest": (10, -25, 0), "spine": (10, 0, 0),
                   "thigh.L": (45, 0, 0), "shin.L": (-70, 0, 0), "thigh.R": (20, 0, 0), "shin.R": (-60, 0, 0), "upper_arm.L": (30, 0, 20), "forearm.L": (80, 0, 0)})
cut3 = M(GRIP_R, {"upper_arm.R": (170, 0, -5), "forearm.R": (10, 0, 0), "hand.R": (10, 0, 0), "chest": (-10, 15, 0), "head": (-10, 0, 0),
                  "thigh.L": (15, 0, 0), "thigh.R": (-10, 0, 0), "foot.L": (-10, 0, 0), "upper_arm.L": (10, 0, 35), "forearm.L": (30, 0, 0)})
clip("sword_attack", [(1, M(SWORD_GUARD, GRIP_R), (0, -0.03, 0)), (5, wind1, (0, -0.02, 0)), (9, cut1, (0, -0.10, 0.08)), (13, cut1, (0, -0.10, 0.08)),
    (17, wind2, (0, -0.06, 0.04)), (21, cut2, (0, -0.07, 0.08)), (25, cut2, (0, -0.07, 0.08)), (29, wind3, (0, -0.18, 0.04)),
    (33, cut3, (0, 0.02, 0.10)), (38, cut3, (0, 0.02, 0.10)), (46, M(SWORD_GUARD, GRIP_R), (0, -0.03, 0))])
# Heavy spin slash: blade held out to the side, full turn, finish low
out = M(GRIP_R, {"upper_arm.R": (60, 0, -80), "forearm.R": (8, 0, 0), "hand.R": (0, 0, 0), "upper_arm.L": (40, 0, 40), "forearm.L": (60, 0, 0), "spine": (8, 0, 0),
                 "thigh.L": (35, 0, 0), "shin.L": (-50, 0, 0), "thigh.R": (25, 0, 0), "shin.R": (-45, 0, 0)})
k = [(1, M(SWORD_GUARD, GRIP_R), (0, -0.03, 0)), (6, M(wind2, {"spine": (10, 0, 0)}), (0, -0.12, 0))]
for i, f in enumerate((10, 14, 18, 22)):
    p = dict(out); p["hips"] = (0, -90*(i+1), 0)
    k.append((f, p, (0, -0.14, 0)))
k += [(27, M(cut1, {"hips": (0, -360, 0)}), (0, -0.20, 0.06)), (34, M(cut1, {"hips": (0, -360, 0)}), (0, -0.20, 0.06)), (42, M(SWORD_GUARD, GRIP_R, {"hips": (0, -360, 0)}), (0, -0.03, 0))]
clip("sword_heavy", k)
# Control Bolt (FIRE): arm snaps out straight, open palm
aim = M(OPEN_R, {"upper_arm.R": (88, 0, 3), "forearm.R": (0, 0, 0), "hand.R": (-55, 0, 0), "upper_arm.L": (40, 0, 10), "forearm.L": (90, 0, 0), "fingers.L": (55, 0, 0),
                 "chest": (2, -18, 0), "spine.001": (0, -8, 0), "head": (0, 14, 0), "thigh.L": (20, 0, 0), "shin.L": (-20, 0, 0), "thigh.R": (-12, 0, 0)})
clip("shoot", [(1, {}, None), (3, aim, (0, -0.03, 0)), (5, M(aim, {"upper_arm.R": (95, 0, 3), "chest": (-4, -18, 0)}), (0, -0.03, -0.03)), (11, aim, (0, -0.03, 0)), (16, {}, None)])
# Control: both hands thrust forward to seize the enemy, then clench and pull them in
seize = M({"upper_arm.L": (85, 0, -8), "upper_arm.R": (85, 0, 8), "forearm.L": (5, 0, 0), "forearm.R": (5, 0, 0), "hand.L": (-60, 0, 0), "hand.R": (-60, 0, 0),
           "fingers.L": (-15, 0, 0), "fingers.R": (-15, 0, 0), "spine": (6, 0, 0), "thigh.L": (35, 0, 0), "shin.L": (-35, 0, 0), "thigh.R": (-20, 0, 0)})
pull = M(FIST, {"upper_arm.L": (55, 0, 10), "upper_arm.R": (55, 0, -10), "forearm.L": (80, 0, 0), "forearm.R": (80, 0, 0), "chest": (-8, 0, 0), "head": (-6, 0, 0),
                "thigh.L": (20, 0, 0), "shin.L": (-25, 0, 0), "thigh.R": (-10, 0, 0)})
clip("control", [(1, {}, None), (6, seize, (0, -0.05, 0.05)), (14, seize, (0, -0.06, 0.05)), (19, pull, (0, -0.04, -0.03)), (28, pull, (0, -0.04, -0.03)), (36, {}, None)])
# Control Guard: cross the forearms in an X, then spread the arms as the blue shield flares
xcross = M(FIST, {"upper_arm.L": (80, 0, 30), "upper_arm.R": (80, 0, -30), "forearm.L": (105, 0, 0), "forearm.R": (105, 0, 0), "head": (10, 0, 0), "spine": (10, 0, 0),
                  "thigh.L": (30, 0, 0), "thigh.R": (30, 0, 0), "shin.L": (-45, 0, 0), "shin.R": (-45, 0, 0), "foot.L": (15, 0, 0), "foot.R": (15, 0, 0)})
spread = {"upper_arm.L": (30, 0, 70), "upper_arm.R": (30, 0, -70), "forearm.L": (15, 0, 0), "forearm.R": (15, 0, 0), "hand.L": (-30, 0, 0), "hand.R": (-30, 0, 0),
          "fingers.L": (-15, 0, 0), "fingers.R": (-15, 0, 0), "chest": (-10, 0, 0), "head": (-10, 0, 0), "thigh.L": (10, 0, 6), "thigh.R": (10, 0, -6)}
clip("control_guard", [(1, {}, None), (6, xcross, (0, -0.10, 0)), (12, xcross, (0, -0.11, 0)), (17, spread, (0, 0.0, 0)), (30, spread, (0, 0.0, 0)), (38, {}, None)])
# Command Shockwave (ultimate): leap up with the fist raised, slam it into the ground on one knee
up = M(FIST, {"upper_arm.R": (170, 0, -10), "forearm.R": (15, 0, 0), "upper_arm.L": (60, 0, 30), "forearm.L": (40, 0, 0), "chest": (-10, 0, 0), "head": (-15, 0, 0),
              "thigh.L": (60, 0, 0), "shin.L": (-90, 0, 0), "thigh.R": (10, 0, 0), "shin.R": (-30, 0, 0), "toe.R": (25, 0, 0)})
slam = M(FIST, {"upper_arm.R": (60, 0, -10), "forearm.R": (10, 0, 0), "upper_arm.L": (-30, 0, 45), "forearm.L": (20, 0, 0),
                "spine": (30, 0, 0), "spine.001": (10, 0, 0), "chest": (10, 0, 0), "head": (-10, 0, 0),
                "thigh.L": (85, 0, 0), "shin.L": (-90, 0, 0), "foot.L": (5, 0, 0), "thigh.R": (25, 0, 0), "shin.R": (-115, 0, 0), "foot.R": (55, 0, 0), "toe.R": (30, 0, 0)})
clip("command_wave", [(1, {}, None), (6, crouch, (0, -0.16, 0)), (12, up, (0, 0.18, 0)), (16, up, (0, 0.20, 0)), (21, slam, (0, -0.45, 0.06)), (36, slam, (0, -0.45, 0.06)), (46, {}, None)])
# Rally: leader point forward, then fist pump
point = M({"upper_arm.R": (100, 0, -15), "forearm.R": (0, 0, 0), "hand.R": (-10, 0, 0), "fingers.R": (0, 0, 0), "upper_arm.L": (10, 0, 15), "forearm.L": (95, 0, 0), "hand.L": (0, 0, 30),
           "chest": (-4, -12, 0), "head": (-4, 10, 0)})
pump = M(FIST, {"upper_arm.R": (165, 0, -15), "forearm.R": (40, 0, 0), "upper_arm.L": (10, 0, 15), "forearm.L": (95, 0, 0), "chest": (-8, 0, 0), "head": (-14, 0, 0)})
clip("rally", [(1, {}, None), (7, point, None), (20, point, None), (26, pump, (0, 0.02, 0)), (31, M(pump, {"forearm.R": (70, 0, 0)}), None), (36, pump, (0, 0.02, 0)), (46, {}, None)])
clip("dodge", [(1, {}, None), (4, {"spine": (20, 0, 0), "chest": (10, 0, 0), "thigh.L": (50, 0, 0), "shin.L": (-70, 0, 0), "thigh.R": (-25, 0, 0), "upper_arm.L": (-30, 0, 0), "upper_arm.R": (40, 0, 0), "forearm.R": (60, 0, 0)}, (0, -0.12, 0.05)), (12, {"spine": (10, 0, 0)}, (0, -0.05, 0)), (16, {}, None)])
clip("hurt", [(1, {}, None), (4, {"spine": (-12, 0, 0), "chest": (-10, 0, 0), "head": (-20, 0, 0), "upper_arm.L": (25, 0, 0), "upper_arm.R": (25, 0, 0), "forearm.L": (60, 0, 0), "forearm.R": (60, 0, 0), "thigh.L": (10, 0, 0), "shin.L": (-15, 0, 0)}, (0, -0.03, -0.05)), (16, {}, None)])
kneel = {"thigh.L": (85, 0, 0), "thigh.R": (85, 0, 0), "shin.L": (-95, 0, 0), "shin.R": (-95, 0, 0), "foot.L": (10, 0, 0), "foot.R": (10, 0, 0)}
clip("defeat", [(1, {}, None), (8, {"spine": (-10, 0, 0), "head": (-15, 0, 0), "upper_arm.L": (20, 0, 0), "upper_arm.R": (20, 0, 0)}, (0, -0.03, 0)),
    (22, M(kneel, {"spine": (20, 0, 0), "chest": (15, 0, 0), "head": (25, 0, 0), "upper_arm.L": (10, 0, 0), "upper_arm.R": (10, 0, 0)}), (0, -0.42, 0)),
    (45, M(kneel, {"spine": (35, 0, 0), "chest": (25, 0, 0), "head": (35, 0, 0), "upper_arm.L": (5, 0, 0), "upper_arm.R": (5, 0, 0)}), (0, -0.45, 0))])
vic = M(FIST, {"upper_arm.R": (172, 0, -6), "forearm.R": (12, 0, 0), "chest": (-6, 0, 0), "head": (-12, 0, 0), "upper_arm.L": (10, 0, 15), "forearm.L": (20, 0, 0)})
clip("victory", [(1, {}, None), (10, vic, (0, 0.01, 0)), (32, M(vic, {"forearm.R": (25, 0, 0)}), (0, 0.01, 0)), (42, {}, None)])
for a in bpy.data.actions: a.use_fake_user = True
if "--preview" in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=OUT.replace('.glb', '_rig.blend'))
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=True, export_animation_mode='NLA_TRACKS', export_def_bones=False, export_skins=True, export_yup=True)
print("EXPORTED", OUT, len(bpy.data.actions), sorted(a.name for a in bpy.data.actions))
