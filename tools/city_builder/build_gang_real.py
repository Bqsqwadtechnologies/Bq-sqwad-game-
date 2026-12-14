"""Real-human Landly gang enemies (replaces the old box-built thugs).

Each gang member starts as a photoreal reference picture (tools/city_builder/gang_refs/ref_*.jpg), which TRELLIS
turns into a textured 3D body (gang_refs/trellis.py). This script then:
  1. scales the body to the gang member's height with the feet on the ground,
  2. measures the body (wrists, elbows, knees, ankles, shoulders) and builds the same 12-bone skeleton every
     Landly NPC uses, placed on the measured joints,
  3. skins the body to it with bone-heat weights, then lowers the arms to the NPC rest pose so every NPC
     animation (walk, run, armed idle, aim, fire, slash, lunge, spin, kick, dodge, hurt, down...) fits,
  4. puts the real weapon in the right hand (pistol, SMG, rifle, machete, bat or sword) with a Muzzle/BladeTip
     marker for shots and sword trails, and exports a skinned GLB.

blender --background --factory-startup --python build_gang_real.py -- --src body.glb --name thug_brawler_01 --out out.glb
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix
import people_pro as pp, guards_pro as gp, thugs_pro as tp

argv = sys.argv[sys.argv.index("--") + 1:]
arg = lambda k, d=None: argv[argv.index(k) + 1] if k in argv else d
SRC, NAME, OUT = arg("--src"), arg("--name"), arg("--out")
WEAPON = arg("--weapon")
FACES = int(arg("--faces", "16000"))
spec = dict(next(g for g in tp.GANG if g["name"] == NAME))
if WEAPON:
    spec["weapon"] = WEAPON
H = spec["height"]

bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene
scn.render.fps = 30
col = scn.collection
bpy.ops.import_scene.gltf(filepath=SRC)
body = [o for o in scn.objects if o.type == "MESH"][0]
mw = body.matrix_world.copy(); body.parent = None; body.matrix_world = mw
for o in [o for o in scn.objects if o != body]:
    bpy.data.objects.remove(o)
bpy.ops.object.select_all(action="DESELECT")
bpy.context.view_layer.objects.active = body; body.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
body.name = NAME + "_body"

# --- optional clothing recolour: shift the hue of the strongly coloured cloth (shirt, bandana) and darken or
# lighten the black leather so members built from the same scanned body still read as different people
HUE = arg("--hue"); DARK = float(arg("--leather", "1.0"))
if HUE is not None or DARK != 1.0:
    import colorsys
    for m in body.data.materials:
        if not m or not m.use_nodes:
            continue
        for n in m.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image and n.image.size[0] > 0:
                img = n.image.copy(); img.name = NAME + "_tex"
                px = np.array(img.pixels[:], dtype=np.float32).reshape(-1, 4)
                rgb = px[:, :3]
                mx_ = rgb.max(1); mn_ = rgb.min(1); sat = (mx_ - mn_) / np.maximum(mx_, 1e-4)
                r_, g_, b_ = rgb[:, 0], rgb[:, 1], rgb[:, 2]
                cloth = (sat > 0.5) & (mx_ > 0.12) & (r_ == mx_) & (g_ < 0.45 * r_)   # red cloth only, not skin
                if HUE is not None:
                    h = float(HUE)
                    # rotate hue with a simple RGB matrix (Rodrigues about the grey axis)
                    c, s_ = math.cos(math.radians(h)), math.sin(math.radians(h))
                    o = (1 - c) / 3.0; q = math.sqrt(1 / 3.0) * s_
                    M = np.array([[c + o, o - q, o + q], [o + q, c + o, o - q], [o - q, o + q, c + o]], np.float32)
                    rgb[cloth] = np.clip(rgb[cloth] @ M.T, 0, 1)
                if DARK != 1.0:
                    dark = (mx_ < 0.18) & (sat < 0.45)
                    rgb[dark] = np.clip(rgb[dark] * DARK, 0, 1)
                px[:, :3] = rgb
                img.pixels[:] = px.ravel().tolist()
                img.pack()
                n.image = img

# --- tidy + lighten the mesh for a crowd of enemies
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.remove_doubles(threshold=0.0005)
bpy.ops.object.mode_set(mode="OBJECT")
nf = len(body.data.polygons)
if nf > FACES:
    dec = body.modifiers.new("dec", "DECIMATE"); dec.ratio = FACES / nf
    bpy.ops.object.modifier_apply(modifier="dec")
for p in body.data.polygons:
    p.use_smooth = True

# --- scale to height, feet on the ground, centred
co = np.array([v.co[:] for v in body.data.vertices])
mn, mx = co.min(0), co.max(0)
s = H / (mx[2] - mn[2])
cx, cy = (mn[0] + mx[0]) / 2, (mn[1] + mx[1]) / 2
for v in body.data.vertices:
    v.co = Vector(((v.co.x - cx) * s, (v.co.y - cy) * s, (v.co.z - mn[2]) * s))
co = np.array([v.co[:] for v in body.data.vertices])
print("body size", co.max(0) - co.min(0), "faces", len(body.data.polygons))

# --- measure joints from the front silhouette (dense surface samples, not the sparse vertices)
def surface_points(n=250000):
    me = body.data; me.calc_loop_triangles()
    tri = np.array([[me.vertices[i].co[:] for i in t.vertices] for t in me.loop_triangles])
    a_ = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1) * 0.5
    idx = np.random.default_rng(1).choice(len(tri), n, p=a_ / a_.sum())
    r1 = np.sqrt(np.random.default_rng(2).random(n))[:, None]; r2 = np.random.default_rng(3).random(n)[:, None]
    t = tri[idx]
    return t[:, 0] * (1 - r1) + t[:, 1] * r1 * (1 - r2) + t[:, 2] * r1 * r2
pts = surface_points()
k = H / 1.75
BIN = 0.006
def intervals(z, side, dz=0.008):
    """Occupied x intervals (|x|, outward) at height z on one side, as (inner, outer, mean y)."""
    sl = pts[(np.abs(pts[:, 2] - z) < dz) & (pts[:, 0] * side > 0.0)]
    if len(sl) == 0:
        return []
    ax = sl[:, 0] * side
    bins = np.floor(ax / BIN).astype(int)
    occ = np.zeros(bins.max() + 2, bool); occ[bins] = True
    out = []; i = 0
    while i < len(occ):
        if occ[i]:
            j = i
            while j + 1 < len(occ) and (occ[j + 1] or (j + 2 < len(occ) and occ[j + 2])):
                j += 1
            sel = (bins >= i) & (bins <= j)
            out.append((i * BIN, (j + 1) * BIN, float(sl[sel, 1].mean())))
            i = j + 1
        else:
            i += 1
    return out

ARM = {}
for side in (1, -1):
    rows = []
    for z in np.arange(0.30 * H, 0.86 * H, 0.01):
        iv = intervals(z, side)
        if len(iv) >= 2 and iv[-1][0] - iv[-2][1] > 0.008:
            rows.append((z, iv[-1][0], iv[-1][1], iv[-1][2], iv[-2][1]))
    rows = np.array(rows)
    # keep the longest run of consecutive rows (the hanging arm), from the hand up to the armpit
    runs = np.split(rows, np.where(np.diff(rows[:, 0]) > 0.025)[0] + 1)
    run = max(runs, key=len)
    z_low, z_pit = run[0, 0], run[-1, 0]
    cx = (run[:, 1] + run[:, 2]) / 2
    fit = np.polyfit(run[:, 0], cx, 1)
    fin = np.polyfit(run[:, 0], run[:, 1], 1)
    fy = np.polyfit(run[:, 0], run[:, 3], 1)
    mid = (run[:, 1] + run[:, 4]) / 2          # halfway across the gap between body and arm
    ARM[side] = dict(z_low=z_low, z_pit=z_pit, cx=lambda z, f=fit: float(np.polyval(f, z)),
                     split=lambda z, r=run, m=mid: float(np.interp(z, r[:, 0], m)),
                     inner=lambda z, f=fin, r=run: float(np.interp(z, r[:, 0], r[:, 1], left=np.polyval(f, z), right=np.polyval(f, z))),
                     y=lambda z, f=fy: float(np.polyval(f, z)))
    print("arm side", side, "hand bottom", round(z_low, 3), "armpit", round(z_pit, 3), "x@pit", round(ARM[side]["cx"](z_pit), 3))

def leg_center(z, side):
    iv = [v for v in intervals(z, side) if v[1] < 0.3 * k]
    if not iv:
        iv = intervals(z, side)
    v = max(iv, key=lambda q: q[1] - q[0])
    return np.array([side * (v[0] + v[1]) / 2, v[2], z])

sh_z = 0.811 * H
hip_z = 0.513 * H
neck_z = 0.84 * H
chest_z = 0.714 * H
chest_w = max(v[1] for v in intervals(0.76 * H, 1, 0.01)[:-1] or [(0, 0.2 * k, 0)])
mid_y = float(np.median(pts[np.abs(pts[:, 2] - 0.72 * H) < 0.01][:, 1]))
J = {}
for side, sfx in ((1, "L"), (-1, "R")):
    A = ARM[side]
    # the hand often touches the thigh in the silhouette, so joint heights come from body proportions
    wz = 0.505 * H
    ez = 0.648 * H
    J["shoulder." + sfx] = np.array([side * (A["cx"](sh_z) - 0.02 * k), mid_y, sh_z])
    J["elbow." + sfx] = np.array([side * A["cx"](ez), mid_y + 0.025 * k, ez])
    J["wrist." + sfx] = np.array([side * A["cx"](wz), mid_y - 0.005 * k, wz])
    J["knee." + sfx] = leg_center(0.285 * H, side)
    J["ankle." + sfx] = leg_center(0.06 * H, side)
print("joints", {k_: np.round(v, 3).tolist() for k_, v in J.items()}, "chest_w", round(chest_w, 3))

B = {}
B["hips"] = (None, (0, mid_y, hip_z - 0.05 * k), (0, mid_y, hip_z + 0.08 * k))
B["spine"] = ("hips", (0, mid_y, hip_z + 0.08 * k), (0, mid_y, chest_z))
B["chest"] = ("spine", (0, mid_y, chest_z), (0, mid_y, neck_z))
B["head"] = ("chest", (0, mid_y, neck_z), (0, mid_y, H))
for side, sfx in ((1, "L"), (-1, "R")):
    B["upper_arm." + sfx] = ("chest", tuple(J["shoulder." + sfx]), tuple(J["elbow." + sfx]))
    B["forearm." + sfx] = ("upper_arm." + sfx, tuple(J["elbow." + sfx]), tuple(J["wrist." + sfx]))
    kn = J["knee." + sfx]; an = J["ankle." + sfx]
    hp = np.array([kn[0] * 0.85, mid_y, hip_z - 0.05 * k])
    an = np.array([an[0], an[1], 0.085 * k])
    B["thigh." + sfx] = ("hips", tuple(hp), tuple(kn))
    B["shin." + sfx] = ("thigh." + sfx, tuple(kn), tuple(an))

def make_rig(bones, name):
    ad = bpy.data.armatures.new(name + "_rig")
    rig = bpy.data.objects.new(name, ad)
    col.objects.link(rig)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = rig; rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = {}
    for n, (par, hd, tl) in bones.items():
        b = ad.edit_bones.new(n); b.head = Vector(hd); b.tail = Vector(tl); b.roll = 0.0; eb[n] = b
    for n, (par, hd, tl) in bones.items():
        if par:
            eb[n].parent = eb[par]; eb[n].use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig

rig0 = make_rig(B, NAME + "_measure")
bpy.ops.object.select_all(action="DESELECT")
body.select_set(True); rig0.select_set(True)
bpy.context.view_layer.objects.active = rig0
bpy.ops.object.parent_set(type="ARMATURE_AUTO")
print("vertex groups", [g.name for g in body.vertex_groups])
# Bone heat lets the arms grab the jacket/torso (the coat stretches like a cape when an arm swings), and the
# torso grab the arms. Below the armpit, where the arm hangs clear of the body, give every vertex cleanly to
# either the arm (upper arm / forearm by height, blended at the elbow) or the torso.
G = {g.name: g.index for g in body.vertex_groups}
arm_groups = {G[n] for n in ("upper_arm.L", "forearm.L", "upper_arm.R", "forearm.R")}
def seg_dist(p, a, b):
    ab = b - a
    t = min(1.0, max(0.0, float(np.dot(p - a, ab) / max(np.dot(ab, ab), 1e-9))))
    return float(np.linalg.norm(p - (a + ab * t)))
def smooth(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)
# Geodesic (over the mesh surface) distance from clearly-arm and clearly-body seeds. A jacket hem that only
# touches the hand in space is still far from the arm along the surface, so it stays with the body.
import heapq
nv = len(body.data.vertices)
VC = np.array([v.co[:] for v in body.data.vertices])
adj = [[] for _ in range(nv)]
for e in body.data.edges:
    a_, b_ = e.vertices
    d_ = float(np.linalg.norm(VC[a_] - VC[b_]))
    adj[a_].append((b_, d_)); adj[b_].append((a_, d_))
def dijkstra(seeds):
    dist = np.full(nv, np.inf); hq = []
    for s_ in seeds:
        dist[s_] = 0.0; hq.append((0.0, s_))
    heapq.heapify(hq)
    while hq:
        d_, u = heapq.heappop(hq)
        if d_ > dist[u]:
            continue
        for w_, l_ in adj[u]:
            nd = d_ + l_
            if nd < dist[w_]:
                dist[w_] = nd; heapq.heappush(hq, (nd, w_))
    return dist
GEO = {}
for side, sfx in ((1, "L"), (-1, "R")):
    A = ARM[side]
    el = np.array(B["forearm." + sfx][1])
    zm = (A["z_low"] + A["z_pit"]) / 2       # mid forearm, where the arm hangs clear of the body
    arm_seed = [i for i in range(nv) if VC[i, 0] * side > 0 and abs(VC[i, 2] - zm) < 0.05 * k
                and abs(VC[i, 0]) > A["split"](VC[i, 2]) + 0.006]
    body_seed = [i for i in range(nv) if VC[i, 0] * side >= 0 and abs(VC[i, 0]) < 0.6 * A["split"](min(VC[i, 2], A["z_pit"]))
                 and 0.42 * H < VC[i, 2] < A["z_pit"]]
    GEO[side] = (dijkstra(arm_seed), dijkstra(body_seed))
    print("geodesic seeds", sfx, len(arm_seed), len(body_seed))
# Skin colour per vertex (from the baked texture): fingers resting on the pocket are skin, the trousers are not.
SKIN = np.zeros(nv, bool)
_img = None
for m in body.data.materials:
    if m and m.use_nodes:
        for n in m.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image and n.image.size[0] > 0:
                _img = n.image
if _img is not None and body.data.uv_layers:
    W_, H_ = _img.size
    IP = np.array(_img.pixels[:], dtype=np.float32).reshape(H_, W_, 4)
    uvl = body.data.uv_layers.active.data
    for lp in body.data.loops:
        u, vv = uvl[lp.index].uv
        r_, g_, b_ = IP[min(H_ - 1, max(0, int(vv * H_))), min(W_ - 1, max(0, int(u * W_))), :3]
        mx_ = max(r_, g_, b_); mn_ = min(r_, g_, b_)
        if mx_ > 0.06 and (mx_ - mn_) / max(mx_, 1e-4) > 0.28 and r_ >= g_ >= b_ * 0.8 and r_ > b_ * 1.25 and g_ > 0.45 * r_:
            SKIN[lp.vertex_index] = True
for v in body.data.vertices:
    side = 1 if v.co.x > 0 else -1
    sfx = "L" if side > 0 else "R"
    A = ARM[side]
    z = v.co.z
    if z > A["z_pit"] + 0.04 * k or z < 0.33 * H:
        continue
    ga, gb = GEO[side][0][v.index], GEO[side][1][v.index]
    if not np.isfinite(ga) and not np.isfinite(gb):
        on_arm = 0.0
    else:
        on_arm = 1.0 if ga < gb else 0.0     # hard split; the seam is cut below (rigid limb like a mannequin)
    if on_arm == 0.0 and SKIN[v.index] and 0.36 * H < z < A["z_low"] + 0.04 * k and abs(v.co.x) > 0.17 * k:
        on_arm = 1.0                          # fingers on the pocket
    if on_arm == 0.0 and z < A["z_low"] + 0.04 * k:
        # the hand itself (fused to the pocket): anything hugging the forearm/hand line goes with the arm
        p = np.array(v.co[:])
        el = np.array(B["forearm." + sfx][1]); wr = np.array(B["forearm." + sfx][2])
        tip = wr + (wr - el) / max(np.linalg.norm(wr - el), 1e-6) * 0.19 * k
        if seg_dist(p, wr, tip) < 0.085 * k and abs(p[0]) > A["cx"](z) - 0.05 * k:
            on_arm = 1.0
    near_pit = smooth(A["z_pit"] - 0.03 * k, A["z_pit"] + 0.04 * k, z)   # blend back to bone heat at the armpit
    keep = near_pit
    old = {ge.group: ge.weight for ge in v.groups}
    ez = J["elbow." + sfx][2]
    fw = 1.0 - smooth(ez - 0.05 * k, ez + 0.05 * k, z)
    clean = {}
    if on_arm > 0.0:
        clean[G["forearm." + sfx]] = on_arm * fw
        clean[G["upper_arm." + sfx]] = on_arm * (1 - fw)
    if on_arm < 1.0:
        tor = {g: w for g, w in old.items() if g not in arm_groups}
        tot = sum(tor.values())
        if tot < 1e-4:
            tor = {G["chest" if z > chest_z - 0.05 * k else ("spine" if z > hip_z + 0.05 * k else "hips")]: 1.0}; tot = 1.0
        for g, w in tor.items():
            clean[g] = clean.get(g, 0.0) + (1 - on_arm) * w / tot
    for g in list(old.keys()):
        body.vertex_groups[g].remove([v.index])
    allg = set(old) | set(clean)
    for g in allg:
        w = keep * old.get(g, 0.0) + (1 - keep) * clean.get(g, 0.0)
        if w > 1e-4:
            body.vertex_groups[g].add([v.index], w, "REPLACE")

# Where TRELLIS fused the hanging hand to the hip/pocket, triangles bridge arm and body; when the arm swings they
# stretch into a long strip. Drop triangles whose corners belong to different sides of the split (below the armpit).
import bmesh
armw = np.zeros(len(body.data.vertices))
for v in body.data.vertices:
    armw[v.index] = sum(ge.weight for ge in v.groups if ge.group in arm_groups)
bm_ = bmesh.new(); bm_.from_mesh(body.data); bm_.faces.ensure_lookup_table()
kill = []
for f in bm_.faces:
    ws = [armw[v.index] for v in f.verts]
    zs = [v.co.z for v in f.verts]
    if max(ws) - min(ws) > 0.5 and max(zs) < min(ARM[1]["z_pit"], ARM[-1]["z_pit"]) - 0.05 * k:
        kill.append(f)
bmesh.ops.delete(bm_, geom=kill, context="FACES_ONLY")
bm_.to_mesh(body.data); bm_.free()
print("bridge faces removed", len(kill))

# --- lower the arms to the NPC rest pose (nearly straight down, slightly out) so the shared clips fit
bpy.ops.object.select_all(action="DESELECT")
bpy.context.view_layer.objects.active = rig0; rig0.select_set(True)
bpy.ops.object.mode_set(mode="POSE")
newB = dict(B)
for side, sfx in ((1, "L"), (-1, "R")):
    par, sh, el = B["upper_arm." + sfx]; _, _, wr = B["forearm." + sfx]
    sh, el, wr = Vector(sh), Vector(el), Vector(wr)
    d = (wr - sh)
    cur = math.atan2(d.x * side, -d.z)            # outward swing from vertical
    target = math.radians(5.0)
    ang = cur - target
    # rotate the whole arm about the forward axis (Y) at the shoulder
    R = Matrix.Rotation(ang * side, 4, "Y")
    pb = rig0.pose.bones["upper_arm." + sfx]
    pb.rotation_mode = "XYZ"
    # pose-space rotation: convert world rotation to bone local
    bm = pb.bone.matrix_local.to_3x3()
    pb.rotation_euler = (bm.inverted() @ R.to_3x3() @ bm).to_euler("XYZ")
    rot = lambda p: sh + (R.to_3x3() @ (p - sh))
    el2, wr2 = rot(el), rot(wr)
    newB["upper_arm." + sfx] = (par, tuple(sh), tuple(el2))
    newB["forearm." + sfx] = ("upper_arm." + sfx, tuple(el2), tuple(wr2))
    print("arm", sfx, "lowered by", round(math.degrees(ang), 1))
bpy.ops.object.mode_set(mode="OBJECT")
bpy.context.view_layer.update()
bpy.ops.object.select_all(action="DESELECT")
bpy.context.view_layer.objects.active = body; body.select_set(True)
mod = [m for m in body.modifiers if m.type == "ARMATURE"][0]
bpy.ops.object.modifier_apply(modifier=mod.name)
body.parent = None
bpy.data.objects.remove(rig0)

# --- final rig with zero-roll bones, same as every Landly NPC
rig = make_rig(newB, NAME)
body.parent = rig
m = body.modifiers.new("Armature", "ARMATURE"); m.object = rig
objs = [rig, body]

# --- weapon in the right hand
blk = pp.mat("thug_black", (0.02, 0.02, 0.022), 0.6)
gun = pp.mat("guard_gunmetal", (0.12, 0.13, 0.14), 0.35, 0.7)
steel = pp.mat("thug_steel", (0.6, 0.62, 0.65), 0.25, 0.9)
edge = pp.mat("thug_edge", (1.0, 0.25, 0.1), 0.3, emit=2.0)
wood = pp.mat("thug_wood", (0.42, 0.27, 0.14), 0.75)
tape = pp.mat("thug_tape", (0.12, 0.1, 0.09), 0.9)
gacc = pp.mat("thug_red", (0.95, 0.12, 0.1), 0.4, emit=1.2)
wrb = Vector(newB["forearm.R"][2])
# blender -> game coords: (x, z, -y)
hand = (wrb.x, wrb.z - 0.07 * k, -wrb.y + 0.01)
part = pp.Part()
w = spec["weapon"]
muzzle = None
if w in ("pistol", "smg", "rifle"):
    muzzle = gp.weapon(part, w, hand, k, (blk, gun, steel, gacc))
else:
    tp.melee_weapon(part, w, hand, k, (blk, steel, edge, wood, tape))
wob = part.emit(NAME + "_weapon", col)
wob.parent = rig; wob.parent_type = "BONE"; wob.parent_bone = "forearm.R"; wob.matrix_world = Matrix.Identity(4)
objs.append(wob)
if spec.get("off_hand") == "knife":
    wl = Vector(newB["forearm.L"][2]); lh = (wl.x, wl.z - 0.07 * k, -wl.y + 0.01)
    kp = pp.Part()
    kp.box(lh, (0.025, 0.1, 0.03), tape); kp.box((lh[0], lh[1] - 0.14, lh[2]), (0.005, 0.18, 0.035), steel)
    kob = kp.emit(NAME + "_knife", col)
    kob.parent = rig; kob.parent_type = "BONE"; kob.parent_bone = "forearm.L"; kob.matrix_world = Matrix.Identity(4)
    objs.append(kob)
mk = bpy.data.objects.new("Muzzle" if muzzle else "BladeTip", None)
col.objects.link(mk)
mk.parent = rig; mk.parent_type = "BONE"; mk.parent_bone = "forearm.R"
tip = muzzle if muzzle else (hand[0], hand[1] - 0.7, hand[2])
mk.matrix_world = Matrix.Translation(pp.to_bl(tip))
objs.append(mk)

# --- clips
pp.make_actions(rig, spec)
gp.armed_actions(rig, spec)
tp.fight_actions(rig, spec)

bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_yup=True,
                          export_apply=False, export_animations=True, export_animation_mode="NLA_TRACKS",
                          export_force_sampling=True, export_frame_range=False, export_materials="EXPORT",
                          export_cameras=False, export_lights=False, export_skins=True, export_image_format="JPEG")
print("GANG", NAME, os.path.getsize(OUT))
