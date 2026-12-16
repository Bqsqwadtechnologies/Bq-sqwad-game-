"""Ella's armed security detail (Blender) — third-generation bodyguards.

Built on people_pro (same 12-bone rig, rigid parts on bones, so the guards share the Landly NPC tech)
but dressed and equipped as a professional close-protection team:
  * bodyguard_01 / 02 — tailored black suits with satin lapels, white shirt, slim tie, emerald BQ lapel pin,
    leather gloves, coiled earpiece, sunglasses, compact carbine.
  * bodyguard_03 — black suit, earpiece, sunglasses, carbine (owner: every guard wears a suit).
  * bodyguard_05 / 06 — female agents in black trouser suits (braids / ponytail), carbine / SMG.
  * bodyguard_04 — female agent in a black trouser suit, low bun, submachine gun.
Every guard holds a real weapon in the right hand (rigid on forearm.R) with a "Muzzle" marker node where
shots leave the barrel.

Extra clips on top of the people_pro set: idle_armed, aim, fire, walk_armed, run_armed, crouch_aim,
open_door, stop, push, escort_run, cover_ella, hurt, down, get_up, sit_ride, signal.

blender --background --factory-startup --python build_guards.py -- <out dir>"""
import math
import bpy
from mathutils import Matrix, Vector
import people_pro as pp

def _sk(spec):
    s, sk = pp.skeleton(spec["height"])
    return s, sk

def _prof(spec, s):
    fem = spec.get("female", False)
    hip_y = s * 0.95
    chest_y = s * 1.25
    neck_y = s * 1.47
    if fem:
        return hip_y, chest_y, neck_y, [(hip_y - 0.09 * s, 0.155, 0.105), (hip_y, 0.175, 0.115), (hip_y + 0.1 * s, 0.135, 0.095),
                (chest_y - 0.02 * s, 0.15, 0.115), (chest_y + 0.07 * s, 0.165, 0.125), (chest_y + 0.15 * s, 0.17, 0.105),
                (neck_y - 0.02 * s, 0.1, 0.075), (neck_y + 0.01 * s, 0.055, 0.05)]
    return hip_y, chest_y, neck_y, [(hip_y - 0.09 * s, 0.15, 0.1), (hip_y, 0.165, 0.11), (hip_y + 0.1 * s, 0.15, 0.1),
            (chest_y - 0.02 * s, 0.17, 0.115), (chest_y + 0.08 * s, 0.195, 0.125), (chest_y + 0.16 * s, 0.205, 0.11),
            (neck_y - 0.02 * s, 0.11, 0.08), (neck_y + 0.01 * s, 0.06, 0.055)]

def weapon(part, kind, hand, s, mats):
    """Weapon in rest-pose space: grip at the hand, barrel along the forearm direction (-Y at rest),
    sights toward +Z (they face up when the arm is raised to aim), magazine toward -Z."""
    blk, gun, steel, acc = mats
    hx, hy, hz = hand
    if kind == "pistol":
        part.box((hx, hy - 0.02, hz + 0.0), (0.03, 0.11, 0.04), blk)               # grip
        part.box((hx, hy - 0.1, hz + 0.035), (0.032, 0.2, 0.045), gun)             # slide
        part.box((hx, hy - 0.2, hz + 0.035), (0.012, 0.012, 0.012), steel)
        return (hx, hy - 0.215, hz + 0.035)
    length = 0.62 if kind == "rifle" else 0.46
    # receiver + handguard along -Y, stock back toward the elbow (+Y)
    part.box((hx, hy - 0.06, hz + 0.04), (0.05, 0.26, 0.075), blk)                  # receiver
    part.box((hx, hy - 0.28, hz + 0.045), (0.055, 0.22 if kind == "rifle" else 0.12, 0.065), gun)   # handguard
    part.box((hx, hy - length + 0.1, hz + 0.045), (0.022, 0.26, 0.022), steel)   # barrel
    part.box((hx, hy - length - 0.04, hz + 0.045), (0.035, 0.05, 0.035), blk)     # muzzle brake
    part.box((hx, hy + 0.13, hz + 0.03), (0.04, 0.16, 0.07), blk)                  # stock
    part.box((hx, hy + 0.22, hz + 0.02), (0.045, 0.03, 0.1), gun)                  # butt pad
    part.box((hx, hy + 0.0, hz - 0.03), (0.03, 0.05, 0.08), blk)                   # pistol grip
    part.box((hx, hy - 0.12, hz - 0.035), (0.03, 0.06, 0.12 if kind == "rifle" else 0.1), gun)  # magazine
    part.box((hx, hy - 0.08, hz + 0.095), (0.035, 0.09, 0.04), blk)               # optic body
    part.box((hx, hy - 0.08, hz + 0.118), (0.025, 0.012, 0.012), acc)             # optic glow
    part.box((hx + 0.03, hy - 0.3, hz + 0.045), (0.012, 0.05, 0.02), acc)         # weapon light / laser
    return (hx, hy - length - 0.07, hz + 0.045)

def dress(rig, spec, col):
    """Adds suit details, armour and the weapon as extra rigid parts on the existing bones."""
    name = spec["name"]
    s, sk = _sk(spec)
    wd = spec.get("build", 1.0)
    hip_y, chest_y, neck_y, prof = _prof(spec, s)
    fz = lambda k, e=1.0: prof[k][2] * s * wd * e
    top = pp.mat(name + "_top", spec["top"], 0.8)
    satin = pp.mat(name + "_satin", tuple(min(1.0, c * 1.6 + 0.02) for c in spec["top"]), 0.35)
    shirt = pp.mat("guard_shirt", spec.get("shirt", (0.94, 0.94, 0.95)), 0.5)
    blk = pp.mat("guard_black", (0.02, 0.02, 0.025), 0.5)
    gun = pp.mat("guard_gunmetal", (0.12, 0.13, 0.14), 0.35, 0.7)
    steel = pp.mat("npc_steel", (0.55, 0.57, 0.6), 0.35, 0.8)
    acc = pp.mat("guard_emerald", (0.12, 0.95, 0.45), 0.3, emit=2.5)
    parts = {k: pp.Part() for k in ("chest", "spine", "hips", "head", "forearm.R", "forearm.L", "thigh.R", "thigh.L", "shin.L", "shin.R")}
    C, S, H = parts["chest"], parts["spine"], parts["hips"]
    style = spec.get("style", "suit")
    if style == "suit":
        # satin lapels: two tapered strips running from the shoulders to the button point
        for sx in (-1, 1):
            for i in range(6):
                t = i / 5.0
                y = chest_y + 0.17 * s - t * 0.26 * s
                x = sx * (0.085 - 0.06 * t) * s
                C.box((x, y, fz(4, 1.03) - 0.004 + 0.004 * t), (0.03 * s, 0.05 * s, 0.008), satin)
            # flap pockets and cuff edge
            S.box((sx * 0.1 * s, hip_y + 0.03 * s, fz(1, 1.13)), (0.1 * s, 0.018 * s, 0.01), satin)
        C.box((0.1 * s, chest_y + 0.12 * s, fz(5, 1.07)), (0.02 * s, 0.02 * s, 0.01), acc)       # emerald lapel pin
        for k in range(2):                                                                     # buttons
            S.box((0, prof[2][0] - 0.01 * s - k * 0.07 * s, fz(2, 1.08)), (0.016 * s, 0.016 * s, 0.008), blk)
        # shirt collar points
        for sx in (-1, 1):
            C.box((sx * 0.035 * s, neck_y - 0.035 * s, fz(6, 1.05)), (0.04 * s, 0.03 * s, 0.01), shirt)
        # concealed holster bulge under the left arm + belt radio
        H.box((0.17 * s, hip_y + 0.0 * s, -0.02), (0.05 * s, 0.1 * s, 0.07 * s), blk)
    else:
        vest = pp.mat(name + "_carrier", (0.05, 0.055, 0.06), 0.85)
        pouch = pp.mat(name + "_pouch", (0.07, 0.075, 0.08), 0.9)
        C.loft([((0, prof[3][0], 0.005), prof[3][1] * s * wd * 1.12, prof[3][2] * s * wd * 1.22),
                ((0, prof[4][0], 0.005), prof[4][1] * s * wd * 1.1, prof[4][2] * s * wd * 1.22),
                ((0, prof[5][0] - 0.01 * s, 0.005), prof[5][1] * s * wd * 0.92, prof[5][2] * s * wd * 1.2)], vest, sides=16)
        S.loft([((0, prof[2][0], 0.005), prof[2][1] * s * wd * 1.13, prof[2][2] * s * wd * 1.22),
                ((0, prof[3][0] + 0.02 * s, 0.005), prof[3][1] * s * wd * 1.12, prof[3][2] * s * wd * 1.22)], vest, sides=16)
        for i, x in enumerate((-0.1, -0.035, 0.035, 0.1)):
            S.box((x * s, prof[2][0] + 0.03 * s, fz(2, 1.38)), (0.055 * s, 0.1 * s, 0.04 * s), pouch)
            S.box((x * s, prof[2][0] + 0.085 * s, fz(2, 1.38)), (0.058 * s, 0.015 * s, 0.045 * s), vest)
        C.box((0, chest_y + 0.1 * s, fz(4, 1.27)), (0.09 * s, 0.09 * s, 0.01), acc)            # BQ shield patch
        C.box((-0.09 * s, chest_y + 0.16 * s, fz(5, 1.25)), (0.035 * s, 0.07 * s, 0.03), blk)   # shoulder radio
        for sx in (-1, 1):                                                                     # shoulder straps
            C.box((sx * 0.1 * s, chest_y + 0.2 * s, 0.0), (0.05 * s, 0.02 * s, prof[5][2] * s * wd * 2.3), vest)
        C.box((0, chest_y + 0.08 * s, -fz(4, 1.22)), (0.24 * s, 0.24 * s, 0.04 * s), vest)     # back plate
        H.box((0, hip_y + 0.055 * s, 0.0), (prof[1][1] * s * wd * 2.15, 0.05 * s, prof[1][2] * s * wd * 2.2), blk)  # battle belt
        th = sk["thigh.R"]
        tc = pp.lerp3(th[1], th[2], 0.35)
        parts["thigh.R"].box((tc[0] - 0.07 * s, tc[1], tc[2] + 0.0), (0.05 * s, 0.17 * s, 0.08 * s), blk)    # thigh holster
        for sfx in ("L", "R"):                                                                 # knee pads
            s0 = sk["shin." + sfx][1]
            parts["shin." + sfx].ellipsoid((s0[0], s0[1] - 0.03 * s, s0[2] + 0.06 * s), 0.055 * s, blk, sy=1.25, sz=0.55, rings=6, segs=10)
        # headset band
        hc_y = neck_y + 0.135 * s
        hr = 0.1 * s
        parts["head"].loft([((0, hc_y + 0.02 * s, 0.0), hr * 1.12, hr * 1.12), ((0, hc_y + 0.035 * s, 0.0), hr * 1.12, hr * 1.12)], blk, sides=16, cap0=False, cap1=False)
        for sx in (-1, 1):
            parts["head"].ellipsoid((sx * hr * 1.08, hc_y, 0.01), 0.03 * s, blk, sy=1.1, sz=1.0, rings=6, segs=10)
    # weapon in the right hand
    f0, f1 = sk["forearm.R"][1], sk["forearm.R"][2]
    hand = (f1[0] - 0.003, f1[1] - 0.06 * s, f1[2] + 0.005)
    muzzle = weapon(parts["forearm.R"], spec.get("weapon", "rifle"), hand, s, (blk, gun, steel, acc))
    objs = []
    for k, part in parts.items():
        if not part.bm.faces:
            part.bm.free()
            continue
        ob = part.emit("%s_gear_%s" % (name, k.replace(".", "_")), col)
        ob.parent = rig; ob.parent_type = "BONE"; ob.parent_bone = k
        ob.matrix_world = Matrix.Identity(4)
        objs.append(ob)
    m = bpy.data.objects.new("Muzzle", None)
    col.objects.link(m)
    m.parent = rig; m.parent_type = "BONE"; m.parent_bone = "forearm.R"
    m.matrix_world = Matrix.Translation(Vector(pp.to_bl(muzzle)))
    objs.append(m)
    return objs

def armed_actions(rig, spec):
    P_ = pp.P_
    act = pp.make_action
    ma = lambda name, frames: act(rig, name, frames)
    # Pose tables: +X on an upper arm swings it forward; forearm -X bends the elbow.
    LOW = dict(upper_arm_R=(30, 0, 8), forearm_R=(-45, 0, 0), upper_arm_L=(28, 0, 28), forearm_L=(-50, 0, 0), chest=(0, 8, 0))
    AIM = dict(upper_arm_R=(84, 0, 8), forearm_R=(-8, 0, 0), upper_arm_L=(70, 0, 38), forearm_L=(-22, 0, 0),
               chest=(0, 14, 0), spine=(-2, 6, 0), head=(0, -18, 0), thigh_L=(-6, 0, -5), thigh_R=(6, 0, 5))
    def pose(base, **kw):
        d = dict(base); d.update(kw); return P_(**d)
    idle = []
    for i, f in enumerate((1, 31, 61)):
        k = (0, 1, 0)[i]
        idle.append((f, pose(LOW, spine=(1.2 * k, 0, 0), head=(0, 10 * (k - 0.5), 0)), 0.004 * k))
    ma("idle_armed", idle)
    aim = []
    for i, f in enumerate((1, 21, 41)):
        k = (0, 1, 0)[i]
        aim.append((f, pose(AIM, spine=(-2 + 0.8 * k, 6, 0)), 0.003 * k))
    ma("aim", aim)
    rec = pose(AIM, upper_arm_R=(92, 0, 8), forearm_R=(-14, 0, 0), upper_arm_L=(76, 0, 38), chest=(-4, 14, 0), head=(-3, -18, 0))
    ma("fire", [(1, pose(AIM), 0.0), (3, rec, -0.004), (6, pose(AIM), 0.0), (8, rec, -0.004), (12, pose(AIM), 0.0)])
    def walk(t, run=False):
        sw = math.sin(t * 2 * math.pi)
        kn = max(0.0, math.sin(t * 2 * math.pi + 1.2)); kn2 = max(0.0, math.sin(t * 2 * math.pi + 1.2 + math.pi))
        a = 1.7 if run else 1.0
        base = AIM if run else LOW
        d = dict(base)
        d.update(thigh_L=(-28 * sw * a - (8 if run else 0), 0, 0), shin_L=(42 * kn * a + (15 if run else 0), 0, 0),
                 thigh_R=(28 * sw * a - (8 if run else 0), 0, 0), shin_R=(42 * kn2 * a + (15 if run else 0), 0, 0),
                 spine=(-(10 if run else 3), 4 * sw, 0))
        if run:
            d.update(upper_arm_R=(45, 0, 8), forearm_R=(-35, 0, 0), upper_arm_L=(40, 0, 32), forearm_L=(-40, 0, 0), head=(6, -10, 0))
        return P_(**d), abs(math.cos(t * 2 * math.pi)) * (0.055 if run else 0.025)
    ma("walk_armed", pp.cycle(8, 4, lambda t: walk(t)))
    ma("run_armed", pp.cycle(8, 2, lambda t: walk(t, True)))
    crouch = pose(AIM, thigh_L=(70, 0, -6), shin_L=(-100, 0, 0), thigh_R=(20, 0, 8), shin_R=(-95, 0, 0), spine=(-8, 8, 0))
    ma("crouch_aim", [(1, crouch, -0.38), (31, pose(AIM, thigh_L=(70, 0, -6), shin_L=(-100, 0, 0), thigh_R=(20, 0, 8), shin_R=(-95, 0, 0), spine=(-6, 8, 0)), -0.37), (61, crouch, -0.38)])
    reach = pose(LOW, upper_arm_L=(70, 0, -30), forearm_L=(-25, 0, 0), chest=(0, -20, 0), spine=(-6, -10, 0), thigh_L=(-15, 0, 0), shin_L=(20, 0, 0))
    pull = pose(LOW, upper_arm_L=(35, 0, -70), forearm_L=(-40, 0, 0), chest=(0, -35, 0), spine=(-2, -18, 0))
    ma("open_door", [(1, pose(LOW), 0.0), (12, reach, -0.01), (18, reach, -0.01), (32, pull, 0.0), (60, pull, 0.0)])
    stop = pose(LOW, upper_arm_L=(88, 0, -4), forearm_L=(-12, 0, 0), chest=(-4, -6, 0), spine=(-5, 0, 0), head=(-6, 0, 0), thigh_L=(-18, 0, 0), shin_L=(10, 0, 0))
    ma("stop", [(1, pose(LOW), 0.0), (8, stop, 0.0), (40, stop, 0.0), (50, pose(LOW), 0.0)])
    push0 = pose(LOW, upper_arm_L=(60, 0, 8), forearm_L=(-80, 0, 0), spine=(-2, 0, 0))
    push1 = pose(LOW, upper_arm_L=(90, 0, 4), forearm_L=(-5, 0, 0), spine=(-14, 0, 0), chest=(-6, -10, 0), thigh_L=(-30, 0, 0), shin_L=(10, 0, 0), thigh_R=(20, 0, 0))
    ma("push", [(1, push0, 0.0), (7, push1, -0.02), (14, push1, -0.02), (26, pose(LOW), 0.0)])
    def esc(t):
        sw = math.sin(t * 2 * math.pi)
        kn = max(0.0, math.sin(t * 2 * math.pi + 1.0)); kn2 = max(0.0, math.sin(t * 2 * math.pi + 1.0 + math.pi))
        return P_(thigh_L=(-48 * sw - 10, 0, 0), shin_L=(25 + 65 * kn, 0, 0), thigh_R=(48 * sw - 10, 0, 0), shin_R=(25 + 65 * kn2, 0, 0),
                  upper_arm_L=(60, 0, -20), forearm_L=(-15, 0, 0), upper_arm_R=(35, 0, 10), forearm_R=(-40, 0, 0),
                  spine=(-14, 4 * sw, 0), chest=(-4, 18, 0), head=(8, 20, 0)), abs(math.cos(t * 2 * math.pi)) * 0.055
    ma("escort_run", pp.cycle(8, 2, esc))
    cov = pose(LOW, upper_arm_L=(95, 0, 60), forearm_L=(-30, 0, 0), spine=(-18, 0, 0), chest=(-6, 20, 0), thigh_L=(30, 0, 0), shin_L=(-40, 0, 0), thigh_R=(10, 0, 0), shin_R=(-30, 0, 0), head=(14, 0, 0))
    ma("cover_ella", [(1, cov, -0.12), (31, pose(cov and LOW, upper_arm_L=(95, 0, 58), forearm_L=(-32, 0, 0), spine=(-17, 0, 0), chest=(-6, 20, 0), thigh_L=(30, 0, 0), shin_L=(-40, 0, 0), thigh_R=(10, 0, 0), shin_R=(-30, 0, 0), head=(10, 15, 0)), -0.12), (61, cov, -0.12)])
    hurt = pose(LOW, spine=(14, 0, 0), chest=(10, -12, 6), head=(16, 8, 0), upper_arm_L=(20, 0, -40))
    ma("hurt", [(1, pose(LOW), 0.0), (5, hurt, -0.03), (16, pose(LOW), 0.0)])
    kneel = pose(LOW, thigh_L=(80, 0, 0), shin_L=(-110, 0, 0), thigh_R=(-10, 0, 0), shin_R=(-100, 0, 0), spine=(20, 0, 0), head=(20, 0, 0))
    lie = P_(spine=(-80, 0, 0), chest=(-6, 0, 0), head=(-10, 20, 0), upper_arm_L=(150, 0, -30), upper_arm_R=(150, 0, 30), forearm_L=(-10, 0, 0), forearm_R=(-10, 0, 0), thigh_L=(10, 0, -6), thigh_R=(-6, 0, 6))
    ma("down", [(1, pose(LOW), 0.0), (8, kneel, -0.45), (18, lie, -0.82, -0.2), (40, lie, -0.82, -0.2)])
    ma("get_up", [(1, lie, -0.82, -0.2), (14, kneel, -0.45), (30, pose(LOW), 0.0)])
    sitp = P_(thigh_L=(85, 0, -4), shin_L=(-85, 0, 0), thigh_R=(85, 0, 4), shin_R=(-85, 0, 0), upper_arm_L=(25, 0, -8), forearm_L=(-50, 0, 0), upper_arm_R=(35, 0, 8), forearm_R=(-55, 0, 0))
    ma("sit_ride", [(1, sitp, -0.42, -0.08), (31, sitp, -0.42, -0.08)])
    # close-quarters fighting: a jab-cross with the free hand and a front kick
    guardp = pose(LOW, upper_arm_L=(70, 0, 20), forearm_L=(-100, 0, 0), chest=(0, 15, 0))
    jab = pose(LOW, upper_arm_L=(88, 0, 4), forearm_L=(-8, 0, 0), chest=(0, -18, 0), spine=(-6, 0, 0))
    ma("punch", [(1, pose(LOW), 0.0), (5, guardp, 0.0), (9, jab, 0.0), (14, guardp, 0.0), (18, jab, 0.0), (26, pose(LOW), 0.0)])
    chamber = pose(LOW, thigh_R=(75, 0, 0), shin_R=(-95, 0, 0), spine=(8, 0, 0), upper_arm_L=(60, 0, 25), forearm_L=(-90, 0, 0))
    kick = pose(LOW, thigh_R=(88, 0, 0), shin_R=(-4, 0, 0), spine=(14, 0, 0), upper_arm_L=(60, 0, 25), forearm_L=(-90, 0, 0))
    ma("kick", [(1, pose(LOW), 0.0), (7, chamber, 0.0), (11, kick, 0.0), (17, chamber, 0.0), (24, pose(LOW), 0.0)])
    sig = pose(LOW, upper_arm_L=(20, 0, -100), forearm_L=(-60, 0, 0), head=(0, -30, 0))
    ma("signal", [(1, pose(LOW), 0.0), (8, sig, 0.0), (14, pose(LOW, upper_arm_L=(20, 0, -80), forearm_L=(-90, 0, 0), head=(0, -30, 0)), 0.0), (20, sig, 0.0), (30, pose(LOW), 0.0)])

SUIT = (0.03, 0.03, 0.035)
GUARDS = [
    dict(name="bodyguard_01", height=1.9, build=1.2, skin=(0.25, 0.14, 0.09), hair=(0.02, 0.02, 0.02), top=SUIT, legs=SUIT, shoes=(0.02, 0.02, 0.02),
         hair_style="fade", sunglasses=True, earpiece=True, uniform="bodyguard", tie=(0.02, 0.02, 0.025), gloves=(0.03, 0.03, 0.03), accent=(0.12, 0.95, 0.45), style="suit", weapon="rifle"),
    dict(name="bodyguard_02", height=1.86, build=1.16, skin=(0.36, 0.22, 0.14), hair=(0.02, 0.02, 0.02), top=SUIT, legs=SUIT, shoes=(0.02, 0.02, 0.02),
         hair_style="buzz", beard=True, sunglasses=True, earpiece=True, uniform="bodyguard", tie=(0.03, 0.2, 0.12), gloves=(0.03, 0.03, 0.03), style="suit", weapon="rifle"),
    dict(name="bodyguard_03", height=1.88, build=1.22, skin=(0.42, 0.28, 0.18), hair=(0.03, 0.025, 0.02), top=SUIT, legs=SUIT, shoes=(0.02, 0.02, 0.02),
         hair_style="short", sunglasses=True, earpiece=True, uniform="bodyguard", tie=(0.02, 0.02, 0.025), gloves=(0.03, 0.03, 0.03), style="suit", weapon="rifle"),
    dict(name="bodyguard_04", height=1.74, female=True, build=1.0, skin=(0.3, 0.17, 0.1), hair=(0.02, 0.018, 0.016), top=SUIT, legs=SUIT, shoes=(0.02, 0.02, 0.02),
         hair_style="bun", sunglasses=True, earpiece=True, uniform="bodyguard", tie_on=False, shirt=(0.03, 0.03, 0.035), gloves=(0.03, 0.03, 0.03), belt=False, style="suit", weapon="smg"),
    dict(name="bodyguard_05", height=1.72, female=True, build=1.0, skin=(0.25, 0.14, 0.09), hair=(0.02, 0.018, 0.016), top=SUIT, legs=SUIT, shoes=(0.02, 0.02, 0.02),
         hair_style="braids", sunglasses=True, earpiece=True, uniform="bodyguard", tie_on=False, shirt=(0.93, 0.93, 0.94), gloves=(0.03, 0.03, 0.03), belt=False, style="suit", weapon="rifle"),
    dict(name="bodyguard_06", height=1.76, female=True, build=1.02, skin=(0.47, 0.31, 0.2), hair=(0.03, 0.022, 0.018), top=SUIT, legs=SUIT, shoes=(0.02, 0.02, 0.02),
         hair_style="ponytail", sunglasses=True, earpiece=True, uniform="bodyguard", tie_on=False, shirt=(0.03, 0.03, 0.035), gloves=(0.03, 0.03, 0.03), belt=False, style="suit", weapon="smg"),
]
