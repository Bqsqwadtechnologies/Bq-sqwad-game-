# Rig + animate a hero in Blender. EP is the worked example: re-measure and edit the bone positions for each new character.
# Run: blender --background --python rig_character.py -- --src hero_static.glb --out hero.glb
import bpy, math, mathutils, numpy as np, sys
SRC = sys.argv[sys.argv.index('--src')+1] if '--src' in sys.argv else 'ep_static.glb'
OUT = sys.argv[sys.argv.index('--out')+1] if '--out' in sys.argv else 'ep.glb'
FPS = 30
bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene
scn.render.fps = FPS
bpy.ops.import_scene.gltf(filepath=SRC)
obj = [o for o in scn.objects if o.type == 'MESH'][0]
obj.name = "EP_Mesh"
# 1. Feet on the ground: move the mesh so its lowest point is at Z=0
bpy.context.view_layer.objects.active = obj
obj.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
co = np.array([v.co[:] for v in obj.data.vertices])
dz = -co[:, 2].min()
for v in obj.data.vertices:
    v.co.z += dz
print("lifted mesh by", dz, "height", co[:, 2].max() + dz)
Z = lambda z: z + dz  # convert measured coords (original centre-origin) to feet-origin

# 2. Skeleton placed from measured body slices (front of EP faces -Y, his left is +X)
arm_data = bpy.data.armatures.new("EP_Skeleton")
arm = bpy.data.objects.new("EP_Rig", arm_data)
scn.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='EDIT')
eb = arm_data.edit_bones
def bone(name, h, t, parent=None):
    b = eb.new(name)
    b.head = (h[0], h[1], Z(h[2])); b.tail = (t[0], t[1], Z(t[2]))
    if parent: b.parent = eb[parent]
    b.align_roll(mathutils.Vector((0, -1, 0)) if abs(b.vector.normalized().y) < 0.9 else mathutils.Vector((0, 0, 1)))
    return b
bone("hips",  (0, 0.01, -0.12), (0, 0.01, 0.05))
bone("spine", (0, 0.01, 0.05), (0, 0.01, 0.27), "hips")
bone("chest", (0, 0.01, 0.27), (0, 0.0, 0.50), "spine")
bone("neck",  (0, 0.0, 0.50), (0, -0.01, 0.63), "chest")
bone("head",  (0, -0.01, 0.63), (0, -0.01, 0.95), "neck")
for s, x in (("L", 1), ("R", -1)):
    bone(f"shoulder.{s}", (0.04*x, 0.0, 0.52), (0.17*x, 0.0, 0.53), "chest")
    bone(f"upper_arm.{s}", (0.17*x, 0.0, 0.53), (0.22*x, 0.0, 0.33), f"shoulder.{s}")
    bone(f"forearm.{s}", (0.22*x, 0.0, 0.33), (0.26*x, -0.02, 0.15), f"upper_arm.{s}")
    bone(f"hand.{s}", (0.26*x, -0.02, 0.15), (0.28*x, -0.03, 0.06), f"forearm.{s}")
    bone(f"thigh.{s}", (0.12*x, 0.03, -0.12), (0.14*x, 0.06, -0.52), "hips")
    bone(f"shin.{s}", (0.14*x, 0.06, -0.52), (0.17*x, 0.07, -0.86), f"thigh.{s}")
    bone(f"foot.{s}", (0.17*x, 0.07, -0.86), (0.18*x, -0.12, -0.94), f"shin.{s}")
segs = {b.name: (b.head.copy(), b.tail.copy()) for b in eb}
bpy.ops.object.mode_set(mode='OBJECT')

def seg_dist(p, a, b):
    ab = b - a; t = max(0.0, min(1.0, (p - a).dot(ab) / ab.dot(ab)))
    return (p - (a + ab * t)).length
# 3. Skin weights: Blender bone-heat (follows the surface), then fill any vertex heat missed by distance
# heat needs a watertight surface: weight a voxel-remeshed proxy, then transfer weights to the real mesh
proxy = obj.copy(); proxy.data = obj.data.copy(); proxy.name = "EP_Proxy"; scn.collection.objects.link(proxy)
proxy.parent = None
for m in list(proxy.modifiers): proxy.modifiers.remove(m)
proxy.vertex_groups.clear()
rm = proxy.modifiers.new("Remesh", 'REMESH'); rm.mode = 'VOXEL'; rm.voxel_size = float(sys.argv[sys.argv.index('--voxel')+1]) if '--voxel' in sys.argv else 0.008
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
print('groups on mesh', len(obj.vertex_groups))
# Hands in the source mesh are fused to the hips. Hard-split the lower arm from the body and cut the faces that join them.
import bmesh
gi = {g.index: g.name for g in obj.vertex_groups}
ARMS = ("forearm", "hand")
split_z = Z(0.30)
side_arm = {}
for v in obj.data.vertices:
    a = sum(g.weight for g in v.groups if gi[g.group].split(".")[0] in ARMS)
    t = sum(g.weight for g in v.groups) or 1.0
    side_arm[v.index] = (v.co.z < split_z) and a / t > 0.5
for v in obj.data.vertices:
    if v.co.z >= split_z: continue
    keep_arm = side_arm[v.index]
    for g in list(v.groups):
        is_arm = gi[g.group].split(".")[0] in ARMS or gi[g.group].startswith("upper_arm")
        if is_arm != keep_arm:
            obj.vertex_groups[g.group].remove([v.index])
bm = bmesh.new(); bm.from_mesh(obj.data)
cut = [f for f in bm.faces if f.calc_center_median().z < split_z and len({side_arm[v.index] for v in f.verts}) > 1]
print("faces cut between hands and hips:", len(cut))
bmesh.ops.delete(bm, geom=cut, context='FACES_ONLY')
bm.to_mesh(obj.data); bm.free()
for v in obj.data.vertices:
    if sum(g.weight for g in v.groups) < 1e-4:
        n = min(segs, key=lambda n: seg_dist(v.co, *segs[n])); obj.vertex_groups[n].add([v.index], 1.0, 'REPLACE')
bpy.ops.object.select_all(action='DESELECT'); obj.select_set(True); bpy.context.view_layer.objects.active = obj
bpy.ops.object.vertex_group_normalize_all(lock_active=False)
missing = 0
for v in obj.data.vertices:
    if sum(g.weight for g in v.groups) < 1e-4:
        missing += 1
        n = min(segs, key=lambda n: seg_dist(v.co, *segs[n]))
        obj.vertex_groups[n].add([v.index], 1.0, 'REPLACE')
print("weights done; vertices filled by distance:", missing, "of", len(obj.data.vertices))
# 4. Animations. Positive X rotation swings a bone forward (limbs) / bends forward (spine).
pb = arm.pose.bones
for b in pb: b.rotation_mode = 'XYZ'
arm.animation_data_create()
D = math.radians
def pose(frame, rots, loc=None):
    for n, r in rots.items():
        pb[n].rotation_euler = tuple(D(a) for a in r)
        pb[n].keyframe_insert("rotation_euler", frame=frame)
    if loc is not None:
        pb["hips"].location = loc  # bone-local: y = up, z = forward
        pb["hips"].keyframe_insert("location", frame=frame)
ALL = [b.name for b in pb]
def clip(name, keys):
    act = bpy.data.actions.new(name)
    arm.animation_data.action = act
    for b in pb:
        b.rotation_euler = (0, 0, 0); b.location = (0, 0, 0)
    for f, rots, loc in keys:
        full = {n: (0, 0, 0) for n in ALL}; full.update(rots)
        pose(f, full, loc if loc is not None else (0, 0, 0))
    t = arm.animation_data.nla_tracks.new(); t.name = name
    t.strips.new(name, 1, act)
    arm.animation_data.action = None
REST_ARMS = {"upper_arm.L": (0, 0, 0), "upper_arm.R": (0, 0, 0)}
# --- loops
k = []
for f in range(1, 62, 15):
    s = math.sin((f - 1) / 60 * 2 * math.pi)
    k.append((f, {"chest": (1.5*s, 0, 0), "head": (-1*s, 2*s, 0), "upper_arm.L": (2*s, 0, 0), "upper_arm.R": (2*s, 0, 0), "forearm.L": (6, 0, 0), "forearm.R": (6, 0, 0)}, (0, 0.004*s, 0)))
clip("idle", k)
def gait(name, length, stride, knee, armsw, elbow, lean, bounce, twist):
    k = []
    for f in range(1, length + 2, 2):
        ph = (f - 1) / length * 2 * math.pi; s, c = math.sin(ph), math.cos(ph)
        k.append((f, {
            "hips": (lean*0.5, 0, 0), "spine": (lean*0.3, twist*s, 0), "chest": (lean*0.4, twist*s, 0), "head": (-lean*0.8, 0, 0),
            "thigh.L": (stride*s, 0, 0), "thigh.R": (-stride*s, 0, 0),
            "shin.L": (-knee*max(0, -c), 0, 0), "shin.R": (-knee*max(0, c), 0, 0),
            "foot.L": (knee*0.3*max(0, -c), 0, 0), "foot.R": (knee*0.3*max(0, c), 0, 0),
            "upper_arm.L": (-armsw*s, 0, 0), "upper_arm.R": (armsw*s, 0, 0),
            "forearm.L": (elbow, 0, 0), "forearm.R": (elbow, 0, 0)}, (0, -bounce*abs(s), 0)))
    clip(name, k)
gait("walk", 32, 24, 40, 18, 15, 3, 0.012, 4)
gait("run", 20, 42, 75, 40, 70, 14, 0.03, 7)
gait("speed_run", 14, 55, 95, 60, 90, 30, 0.04, 10)   # Super Speed sprint
k = []
for f in range(1, 50, 8):
    t = (f - 1) / 48 * 2 * math.pi
    k.append((f, {"head": (4*math.sin(2*t), 4*math.cos(t), 0), "upper_arm.R": (25 + 12*math.sin(t), 0, 0), "forearm.R": (55 + 15*math.cos(t), 0, 0), "upper_arm.L": (8, 0, 0), "forearm.L": (20, 0, 0), "chest": (2*math.sin(t), 3*math.sin(t), 0)}, None))
clip("talk", k)
# --- one-shots
crouch = {"thigh.L": (45, 0, 0), "thigh.R": (45, 0, 0), "shin.L": (-80, 0, 0), "shin.R": (-80, 0, 0), "foot.L": (35, 0, 0), "foot.R": (35, 0, 0), "spine": (12, 0, 0), "upper_arm.L": (-30, 0, 0), "upper_arm.R": (-30, 0, 0)}
clip("jump", [(1, {}, None), (5, crouch, (0, -0.16, 0)),
    (10, {"thigh.L": (-5, 0, 0), "thigh.R": (-5, 0, 0), "upper_arm.L": (60, 0, 0), "upper_arm.R": (60, 0, 0), "forearm.L": (20, 0, 0), "forearm.R": (20, 0, 0)}, (0, 0.02, 0)),
    (16, {"thigh.L": (55, 0, 0), "thigh.R": (30, 0, 0), "shin.L": (-70, 0, 0), "shin.R": (-50, 0, 0), "upper_arm.L": (40, 0, 0), "upper_arm.R": (40, 0, 0), "forearm.L": (40, 0, 0), "forearm.R": (40, 0, 0)}, None),
    (22, dict(crouch, **{"upper_arm.L": (10, 0, 0), "upper_arm.R": (10, 0, 0)}), (0, -0.10, 0)), (27, {}, None)])
guard = {"upper_arm.L": (35, 0, 0), "upper_arm.R": (35, 0, 0), "forearm.L": (95, 0, 0), "forearm.R": (95, 0, 0), "thigh.L": (15, 0, 0), "thigh.R": (-10, 0, 0), "shin.L": (-20, 0, 0), "shin.R": (-15, 0, 0)}
def punch(side, twist):
    o = "L" if side == "R" else "R"
    d = dict(guard); d.update({f"upper_arm.{side}": (85, 0, 0), f"forearm.{side}": (5, 0, 0), "chest": (5, twist, 0), "spine": (3, twist*0.5, 0)})
    return d
# Rapid Strike: three-hit speed combo (basic attack)
clip("attack", [(1, {}, None), (4, guard, (0, -0.04, 0)), (7, punch("R", -22), (0, -0.04, 0.03)), (10, guard, (0, -0.04, 0)),
    (13, punch("L", 22), (0, -0.04, 0.03)), (16, guard, (0, -0.04, 0)), (19, punch("R", -28), (0, -0.05, 0.06)), (24, guard, (0, -0.04, 0)), (30, {}, None)])
# Blade Shot / Energy Blade Projection: charge at the hip, thrust both arms forward
charge = {"upper_arm.R": (-35, 0, 0), "forearm.R": (100, 0, 0), "upper_arm.L": (20, 0, 0), "forearm.L": (90, 0, 0), "chest": (-6, 30, 0), "spine": (0, 15, 0), "thigh.L": (20, 0, 0), "shin.L": (-25, 0, 0), "thigh.R": (-12, 0, 0)}
thrust = {"upper_arm.R": (92, 0, 0), "forearm.R": (0, 0, 0), "hand.R": (-25, 0, 0), "upper_arm.L": (88, 0, 0), "forearm.L": (5, 0, 0), "hand.L": (-25, 0, 0), "chest": (10, -12, 0), "spine": (4, -6, 0), "thigh.L": (30, 0, 0), "shin.L": (-30, 0, 0), "thigh.R": (-20, 0, 0)}
clip("blade_shot", [(1, {}, None), (9, charge, (0, -0.06, 0)), (12, charge, (0, -0.07, 0)), (15, thrust, (0, -0.07, 0.08)), (22, thrust, (0, -0.06, 0.08)), (32, {}, None)])
# Speed Burst: low launch crouch then explosive forward lean
launch = {"spine": (25, 0, 0), "chest": (15, 0, 0), "head": (-25, 0, 0), "thigh.L": (70, 0, 0), "shin.L": (-90, 0, 0), "thigh.R": (-30, 0, 0), "shin.R": (-20, 0, 0), "upper_arm.L": (-50, 0, 0), "upper_arm.R": (50, 0, 0), "forearm.L": (30, 0, 0), "forearm.R": (80, 0, 0)}
clip("speed_burst", [(1, {}, None), (5, crouch, (0, -0.18, 0)), (9, launch, (0, -0.10, 0.10)), (16, launch, (0, -0.08, 0.10)), (24, {}, None)])
# Electric Surge: gather energy with arms in, then burst outward with arms wide
gather = {"upper_arm.L": (40, 0, 0), "upper_arm.R": (40, 0, 0), "forearm.L": (110, 0, 0), "forearm.R": (110, 0, 0), "spine": (15, 0, 0), "chest": (10, 0, 0), "head": (15, 0, 0), "thigh.L": (25, 0, 0), "thigh.R": (25, 0, 0), "shin.L": (-40, 0, 0), "shin.R": (-40, 0, 0)}
burst = {"upper_arm.L": (20, 0, 75), "upper_arm.R": (20, 0, -75), "forearm.L": (10, 0, 0), "forearm.R": (10, 0, 0), "hand.L": (-30, 0, 0), "hand.R": (-30, 0, 0), "spine": (-8, 0, 0), "chest": (-10, 0, 0), "head": (-15, 0, 0), "thigh.L": (5, 0, 0), "thigh.R": (5, 0, 0)}
clip("electric_surge", [(1, {}, None), (10, gather, (0, -0.08, 0)), (18, gather, (0, -0.09, 0)), (22, burst, (0, 0.01, 0)), (32, burst, (0, 0.01, 0)), (42, {}, None)])
# Dodge / dash step
clip("dodge", [(1, {}, None), (4, {"spine": (20, 0, 0), "chest": (10, 0, 0), "thigh.L": (50, 0, 0), "shin.L": (-70, 0, 0), "thigh.R": (-25, 0, 0), "upper_arm.L": (-30, 0, 0), "upper_arm.R": (40, 0, 0), "forearm.R": (60, 0, 0)}, (0, -0.12, 0.05)), (12, {"spine": (10, 0, 0)}, (0, -0.05, 0)), (16, {}, None)])
# Hurt recoil
clip("hurt", [(1, {}, None), (4, {"spine": (-12, 0, 0), "chest": (-10, 0, 0), "head": (-20, 0, 0), "upper_arm.L": (25, 0, 0), "upper_arm.R": (25, 0, 0), "forearm.L": (60, 0, 0), "forearm.R": (60, 0, 0), "thigh.L": (10, 0, 0), "shin.L": (-15, 0, 0)}, (0, -0.03, -0.05)), (16, {}, None)])
# Defeat: drop to the knees and slump (holds last pose)
clip("defeat", [(1, {}, None), (8, {"spine": (-10, 0, 0), "head": (-15, 0, 0), "upper_arm.L": (20, 0, 0), "upper_arm.R": (20, 0, 0)}, (0, -0.03, 0)),
    (22, {"thigh.L": (85, 0, 0), "thigh.R": (85, 0, 0), "shin.L": (-95, 0, 0), "shin.R": (-95, 0, 0), "foot.L": (10, 0, 0), "foot.R": (10, 0, 0), "spine": (20, 0, 0), "chest": (15, 0, 0), "head": (25, 0, 0), "upper_arm.L": (10, 0, 0), "upper_arm.R": (10, 0, 0)}, (0, -0.42, 0)),
    (45, {"thigh.L": (85, 0, 0), "thigh.R": (85, 0, 0), "shin.L": (-95, 0, 0), "shin.R": (-95, 0, 0), "foot.L": (10, 0, 0), "foot.R": (10, 0, 0), "spine": (35, 0, 0), "chest": (25, 0, 0), "head": (35, 0, 0), "upper_arm.L": (5, 0, 0), "upper_arm.R": (5, 0, 0)}, (0, -0.45, 0))])
# Victory: fist raised high
clip("victory", [(1, {}, None), (10, {"upper_arm.R": (175, 0, 0), "forearm.R": (10, 0, 0), "chest": (-6, 0, 0), "head": (-12, 0, 0), "upper_arm.L": (10, 0, 15)}, (0, 0.01, 0)),
    (32, {"upper_arm.R": (170, 0, 0), "forearm.R": (25, 0, 0), "chest": (-6, 0, 0), "head": (-12, 0, 0), "upper_arm.L": (10, 0, 15)}, (0, 0.01, 0)), (42, {}, None)])
for a in bpy.data.actions: a.use_fake_user = True
if "--preview" in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=OUT.replace('.glb', '_rig.blend'))
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=True, export_animation_mode='NLA_TRACKS', export_def_bones=False, export_skins=True, export_yup=True)
print("EXPORTED", OUT, [a.name for a in bpy.data.actions])
