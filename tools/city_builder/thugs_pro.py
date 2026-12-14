"""Landly City street gang — real enemies that replace the old red capsules (Blender).

Built on people_pro (same 12-bone rig and rigid parts as every Landly NPC) and guards_pro (gun models
and the armed clip set: idle_armed, aim, fire, walk_armed, run_armed, crouch_aim, hurt, down, get_up...).
Rugged "bad boys": leather jackets, hoodies, bandana masks, beanies, gold chains, cargo pants, boots,
knuckle wraps, scars. Each one carries a real weapon in the right hand (pistol, SMG, rifle, machete,
bat or sword); gun carriers have a "Muzzle" marker node.

Extra fight clips: fight_idle, jab, cross, kick, slash, slash2, heavy_slash, lunge, spin, taunt, dodge_l,
dodge_r, block, throw.

blender --background --factory-startup --python build_thugs.py -- <out dir> [name ...]"""
import math
import bpy
from mathutils import Matrix, Vector
import people_pro as pp
import guards_pro as gp

def melee_weapon(part, kind, hand, s, mats):
    """Blade/bat along -Y from the grip (down the forearm at rest, forward when the arm swings up)."""
    blk, steel, edge, wood, tape = mats
    hx, hy, hz = hand
    if kind == "bat":
        part.loft([((hx, hy + 0.06, hz + 0.02), 0.017, 0.017), ((hx, hy - 0.25, hz + 0.03), 0.022, 0.022),
                   ((hx, hy - 0.62, hz + 0.045), 0.035, 0.035), ((hx, hy - 0.78, hz + 0.05), 0.033, 0.033)], wood, sides=12)
        part.loft([((hx, hy + 0.07, hz + 0.02), 0.019, 0.019), ((hx, hy - 0.1, hz + 0.024), 0.02, 0.02)], tape, sides=12)
        for i in range(5):  # nails
            part.box((hx + 0.03 * ((i % 2) * 2 - 1), hy - 0.55 - i * 0.04, hz + 0.045), (0.03, 0.006, 0.006), steel)
        return
    grip = 0.13 if kind == "machete" else 0.22
    part.box((hx, hy + grip * 0.25, hz + 0.01), (0.03, grip, 0.035), tape)                # wrapped grip
    if kind == "sword":
        part.box((hx, hy - grip * 0.3, hz + 0.01), (0.04, 0.025, 0.16), blk)              # cross guard
        L = 0.85
        for i in range(10):
            t = i / 9.0
            w = 0.05 * (1.0 - 0.75 * t ** 3)
            part.box((hx, hy - grip * 0.3 - 0.02 - t * L, hz + 0.01), (0.008, L / 9.0 + 0.004, w), steel)
        part.box((hx, hy - grip * 0.3 - 0.02 - L * 0.5, hz + 0.01 + 0.026), (0.004, L * 0.9, 0.006), edge)  # glowing edge
    else:  # machete: wide, flat, slightly curved
        L = 0.48
        for i in range(8):
            t = i / 7.0
            w = 0.055 + 0.03 * t
            part.box((hx, hy - 0.05 - t * L, hz + 0.01 + 0.012 * t), (0.006, L / 7.0 + 0.004, w), steel)
        part.box((hx, hy - 0.05 - L * 0.55, hz + 0.01 - 0.035), (0.004, L * 0.85, 0.006), edge)

def dress(rig, spec, col):
    name = spec["name"]
    s, sk = gp._sk(spec)
    wd = spec.get("build", 1.0)
    hip_y, chest_y, neck_y, prof = gp._prof(spec, s)
    fz = lambda k, e=1.0: prof[k][2] * s * wd * e
    blk = pp.mat("thug_black", (0.02, 0.02, 0.022), 0.6)
    gun = pp.mat("guard_gunmetal", (0.12, 0.13, 0.14), 0.35, 0.7)
    steel = pp.mat("thug_steel", (0.6, 0.62, 0.65), 0.25, 0.9)
    edge = pp.mat("thug_edge", (1.0, 0.25, 0.1), 0.3, emit=2.0)
    gold = pp.mat("npc_gold", (0.95, 0.78, 0.3), 0.3, 0.9)
    wood = pp.mat("thug_wood", (0.42, 0.27, 0.14), 0.75)
    tape = pp.mat("thug_tape", (0.12, 0.1, 0.09), 0.9)
    gacc = pp.mat("thug_red", (0.95, 0.12, 0.1), 0.4, emit=1.2)
    parts = {k: pp.Part() for k in ("chest", "spine", "hips", "head", "forearm.R", "forearm.L", "upper_arm.L", "upper_arm.R", "thigh.R", "thigh.L", "shin.L", "shin.R")}
    C, S, H = parts["chest"], parts["spine"], parts["hips"]
    hc = (0, neck_y + 0.135 * s, 0.012)
    hr = 0.1 * s
    top_y = hc[1] + 0.012 * s
    outer = spec.get("outer")
    if outer in ("leather", "coat", "hoodie", "vest"):
        om = pp.mat(name + "_outer", spec.get("outer_color", (0.06, 0.05, 0.045)), 0.55 if outer in ("leather", "coat") else 0.9)
        e = 1.1
        C.loft([((0, prof[3][0], 0.0), prof[3][1] * s * wd * e, prof[3][2] * s * wd * e * 1.08),
                ((0, prof[4][0], 0.0), prof[4][1] * s * wd * e, prof[4][2] * s * wd * e * 1.08),
                ((0, prof[5][0], 0.0), prof[5][1] * s * wd * e * 1.02, prof[5][2] * s * wd * e * 1.08),
                ((0, prof[6][0] - 0.01 * s, 0.0), prof[6][1] * s * wd * 1.25, prof[6][2] * s * wd * 1.3)], om, sides=18)
        low = prof[0][0] - (0.32 * s if outer == "coat" else 0.0)
        S.loft([((0, low, 0.0), prof[1][1] * s * wd * (1.35 if outer == "coat" else 1.12), prof[1][2] * s * wd * 1.25),
                ((0, prof[2][0], 0.0), prof[2][1] * s * wd * 1.12, prof[2][2] * s * wd * 1.2),
                ((0, prof[3][0] + 0.02 * s, 0.0), prof[3][1] * s * wd * 1.1, prof[3][2] * s * wd * 1.18)], om, sides=18, cap0=False)
        # open front: the shirt/chain shows through a dark strip, zipper or lapels
        tee = pp.mat(name + "_tee", spec.get("top", (0.1, 0.1, 0.1)), 0.85)
        C.box((0, chest_y + 0.06 * s, fz(4, 1.12)), (0.08 * s, 0.28 * s, 0.01), tee)
        S.box((0, prof[2][0] + 0.03 * s, fz(2, 1.22)), (0.07 * s, 0.2 * s, 0.01), tee)
        if outer in ("leather", "coat"):
            for sx in (-1, 1):  # collar
                C.box((sx * 0.07 * s, neck_y - 0.02 * s, fz(6, 1.2)), (0.06 * s, 0.07 * s, 0.015), om)
                S.box((sx * 0.1 * s, prof[2][0], fz(2, 1.22)), (0.07 * s, 0.012 * s, 0.01), steel)  # zips
        if outer == "hoodie":
            hood = om
            C.ellipsoid((0, neck_y + 0.02 * s, -0.07 * s), 0.13 * s, hood, sy=0.6, sz=0.8, rings=6, segs=14, y0=0.3, y1=1.0)
            S.box((0, prof[2][0] - 0.01 * s, fz(2, 1.25)), (0.18 * s, 0.09 * s, 0.015), hood)  # kangaroo pocket
            for sx in (-1, 1):  # drawstrings
                C.box((sx * 0.03 * s, chest_y + 0.12 * s, fz(5, 1.15)), (0.006 * s, 0.1 * s, 0.006), pp.mat("thug_string", (0.9, 0.9, 0.9), 0.6))
        if outer == "vest":  # cut-off biker vest with red patch on the back
            C.box((0, chest_y + 0.08 * s, -fz(4, 1.13)), (0.2 * s, 0.16 * s, 0.01), gacc)
    # gold chain
    if spec.get("chain", True):
        for i in range(13):
            t = (i / 12.0) * math.pi
            x = math.cos(t) * 0.075 * s
            y = neck_y - 0.03 * s - math.sin(t) * 0.12 * s
            C.box((x, y, fz(5, 1.14) + 0.006 - (0.0 if i in (0, 12) else 0.004)), (0.018 * s, 0.018 * s, 0.012), gold)
        C.box((0, neck_y - 0.17 * s, fz(4, 1.18)), (0.04 * s, 0.045 * s, 0.012), gold)   # pendant
    # head gear
    head = spec.get("headgear")
    if head == "beanie":
        bm = pp.mat(name + "_beanie", spec.get("hat_color", (0.05, 0.05, 0.06)), 0.95)
        H.ellipsoid((0, top_y + 0.02 * s, hc[2] - 0.012 * s), hr * 1.13, bm, sy=1.05, sz=1.12, rings=8, segs=18, y0=0.0, y1=0.5)
        H.loft([((0, top_y - 0.0 * s, hc[2] - 0.012 * s), hr * 1.15, hr * 1.18), ((0, top_y + 0.035 * s, hc[2] - 0.012 * s), hr * 1.16, hr * 1.19)], bm, sides=18, cap0=False, cap1=False)
    elif head == "hood":
        hm = pp.mat(name + "_outer", spec.get("outer_color", (0.06, 0.05, 0.045)), 0.9)
        H.ellipsoid((0, hc[1] + 0.03 * s, hc[2] - 0.03 * s), hr * 1.32, hm, sy=1.12, sz=1.12, rings=10, segs=18, y0=0.0, y1=0.62)
        H.loft([((0, hc[1] - 0.06 * s, hc[2] - 0.05 * s), hr * 1.25, hr * 1.1), ((0, hc[1] + 0.06 * s, hc[2] + 0.02 * s), hr * 1.28, hr * 1.2)], hm, sides=18, cap0=False, cap1=False)
    elif head == "bandana_head":
        bm = pp.mat(name + "_bandana", spec.get("hat_color", (0.65, 0.06, 0.06)), 0.85)
        H.ellipsoid((0, top_y + 0.012 * s, hc[2] - 0.012 * s), hr * 1.09, bm, sy=1.0, sz=1.1, rings=8, segs=18, y0=0.0, y1=0.42)
        H.box((0, top_y - 0.02 * s, hc[2] - hr * 1.1), (0.04 * s, 0.07 * s, 0.02 * s), bm)  # knot
    elif head == "cap_back":
        cm = pp.mat(name + "_cap", spec.get("hat_color", (0.05, 0.05, 0.05)), 0.7)
        H.ellipsoid((0, top_y + 0.012 * s, hc[2] - 0.01 * s), hr * 1.1, cm, sy=0.95, sz=1.1, rings=8, segs=18, y0=0.0, y1=0.45)
        H.ellipsoid((0, top_y + 0.02 * s, hc[2] - hr * 0.95), hr * 0.62, cm, sy=0.1, sz=0.75, rings=4, segs=14, y0=0.0, y1=0.5)
    if spec.get("mask"):
        mm = pp.mat(name + "_mask", spec.get("mask_color", (0.05, 0.05, 0.06)), 0.9)
        H.loft([((0, hc[1] - 0.1 * s, hc[2] + 0.0), hr * 0.92, hr * 1.02), ((0, hc[1] - 0.04 * s, hc[2] + 0.004), hr * 1.03, hr * 1.1),
                ((0, hc[1] - 0.005 * s, hc[2] + 0.004), hr * 1.04, hr * 1.12)], mm, sides=18, cap0=False, cap1=False)
        H.ellipsoid((0, hc[1] - 0.1 * s, hc[2] + hr * 0.95), 0.055 * s, mm, sy=1.3, sz=0.35, rings=5, segs=10)  # triangle drape
        if spec.get("mask_skull"):
            H.box((0, hc[1] - 0.05 * s, hc[2] + hr * 1.13), (0.07 * s, 0.012 * s, 0.004), pp.mat("thug_bone", (0.9, 0.88, 0.82), 0.6))
    if spec.get("scar"):
        H.box((0.05 * s, hc[1] + 0.03 * s, hc[2] + hr * 0.93), (0.006 * s, 0.05 * s, 0.004), pp.mat("thug_scar", (0.35, 0.12, 0.1), 0.6))
    # knuckle wraps / gloves
    for sfx in ("L", "R"):
        f1 = sk["forearm." + sfx][2]
        parts["forearm." + sfx].loft([((f1[0], f1[1] + 0.02 * s, f1[2]), 0.032 * s, 0.03 * s), ((f1[0], f1[1] - 0.04 * s, f1[2] + 0.005), 0.034 * s, 0.03 * s)],
                                     pp.mat("thug_wrap", spec.get("wrap", (0.85, 0.82, 0.75)), 0.9), sides=12, cap0=False, cap1=False)
    # tattoo bands on bare arms
    if spec.get("tattoo"):
        ink = pp.mat("thug_ink", (0.05, 0.06, 0.08), 0.6)
        for sfx in ("L", "R"):
            u0, u1 = sk["upper_arm." + sfx][1], sk["upper_arm." + sfx][2]
            for t in (0.45, 0.62):
                c = pp.lerp3(u0, u1, t)
                parts["upper_arm." + sfx].loft([((c[0], c[1] + 0.012 * s, c[2]), 0.046 * s, 0.046 * s), ((c[0], c[1] - 0.012 * s, c[2]), 0.045 * s, 0.045 * s)], ink, sides=12, cap0=False, cap1=False)
    # cargo pockets + knee pads/rips + belt chain
    for sfx, sx in (("L", 1), ("R", -1)):
        th = sk["thigh." + sfx]
        tc = pp.lerp3(th[1], th[2], 0.5)
        parts["thigh." + sfx].box((tc[0] + sx * 0.06 * s, tc[1], tc[2] + 0.01), (0.03 * s, 0.11 * s, 0.09 * s), pp.mat(name + "_legs", spec["legs"], 0.8))
    H.loft([((0.12 * s, hip_y - 0.02 * s, 0.07 * s), 0.008, 0.008), ((0.16 * s, hip_y - 0.12 * s, 0.02 * s), 0.008, 0.008), ((0.13 * s, hip_y - 0.05 * s, -0.08 * s), 0.008, 0.008)], steel, sides=6)
    # holstered pistol on the hip for blade carriers (they can draw it later)
    if spec["weapon"] in ("machete", "bat", "sword"):
        th = sk["thigh.R"]
        tc = pp.lerp3(th[1], th[2], 0.2)
        parts["thigh.R"].box((tc[0] - 0.075 * s, tc[1], tc[2]), (0.035 * s, 0.13 * s, 0.07 * s), blk)
    # weapon in the right hand
    f0, f1 = sk["forearm.R"][1], sk["forearm.R"][2]
    hand = (f1[0] - 0.003, f1[1] - 0.06 * s, f1[2] + 0.005)
    w = spec["weapon"]
    muzzle = None
    if w in ("pistol", "smg", "rifle"):
        muzzle = gp.weapon(parts["forearm.R"], w, hand, s, (blk, gun, steel, gacc))
    else:
        melee_weapon(parts["forearm.R"], w, hand, s, (blk, steel, edge, wood, tape))
    if spec.get("off_hand") == "knife":
        f1l = sk["forearm.L"][2]
        lh = (f1l[0] + 0.003, f1l[1] - 0.06 * s, f1l[2] + 0.005)
        parts["forearm.L"].box((lh[0], lh[1], lh[2]), (0.025, 0.1, 0.03), tape)
        parts["forearm.L"].box((lh[0], lh[1] - 0.14, lh[2]), (0.005, 0.18, 0.035), steel)
    objs = []
    for k, part in parts.items():
        if not part.bm.faces:
            part.bm.free()
            continue
        ob = part.emit("%s_gear_%s" % (name, k.replace(".", "_")), col)
        ob.parent = rig; ob.parent_type = "BONE"; ob.parent_bone = k
        ob.matrix_world = Matrix.Identity(4)
        objs.append(ob)
    mk = bpy.data.objects.new("Muzzle" if muzzle else "BladeTip", None)
    col.objects.link(mk)
    mk.parent = rig; mk.parent_type = "BONE"; mk.parent_bone = "forearm.R"
    tip = muzzle if muzzle else (hand[0], hand[1] - 0.7, hand[2])
    mk.matrix_world = Matrix.Translation(Vector(pp.to_bl(tip)))
    objs.append(mk)
    return objs

def fight_actions(rig, spec):
    P_ = pp.P_
    ma = lambda name, frames: pp.make_action(rig, name, frames)
    def pose(base, **kw):
        d = dict(base); d.update(kw); return P_(**d)
    STANCE = dict(upper_arm_L=(55, 0, -8), forearm_L=(-115, 0, 0), upper_arm_R=(40, 0, 10), forearm_R=(-110, 0, 0),
                  thigh_L=(-14, 0, -5), shin_L=(18, 0, 0), thigh_R=(10, 0, 6), shin_R=(14, 0, 0),
                  spine=(-6, 14, 0), chest=(0, 8, 0), head=(4, -18, 0))
    BLADE = dict(STANCE, upper_arm_R=(45, 0, 25), forearm_R=(-60, 0, 0))
    armed = spec["weapon"] in ("machete", "bat", "sword")
    base = BLADE if armed else STANCE
    ma("fight_idle", [(1, pose(base), -0.04), (16, pose(base, spine=(-8, 16, 0), head=(6, -16, 0)), -0.055), (31, pose(base), -0.04)])
    jab = pose(base, upper_arm_L=(88, 0, -4), forearm_L=(-4, 0, 0), chest=(0, 22, 0), spine=(-10, 20, 0))
    ma("jab", [(1, pose(base), -0.04), (4, jab, -0.05), (7, jab, -0.05), (13, pose(base), -0.04)])
    cross = pose(base, upper_arm_R=(90, 0, 4), forearm_R=(-4, 0, 0), chest=(0, -28, 0), spine=(-14, -18, 0), thigh_R=(22, 0, 6), shin_R=(6, 0, 0))
    ma("cross", [(1, pose(base), -0.04), (5, cross, -0.06), (9, cross, -0.06), (16, pose(base), -0.04)])
    chamber = pose(base, thigh_R=(-70, 0, 4), shin_R=(95, 0, 0), spine=(4, 10, 0))
    kick = pose(base, thigh_R=(-92, 0, 4), shin_R=(6, 0, 0), spine=(14, 10, 0), chest=(6, 0, 0), upper_arm_L=(30, 0, -40), upper_arm_R=(20, 0, 40))
    ma("kick", [(1, pose(base), -0.04), (5, chamber, -0.02), (9, kick, 0.0), (13, kick, 0.0), (17, chamber, -0.02), (23, pose(base), -0.04)])
    wind = pose(base, upper_arm_R=(150, 0, 45), forearm_R=(-70, 0, 0), chest=(0, 30, 0), spine=(4, 15, 0))
    hit = pose(base, upper_arm_R=(55, 0, -35), forearm_R=(-8, 0, 0), chest=(0, -32, 0), spine=(-16, -15, 0), thigh_L=(-30, 0, -5), shin_L=(30, 0, 0))
    ma("slash", [(1, pose(base), -0.04), (6, wind, -0.03), (10, hit, -0.08), (14, hit, -0.08), (22, pose(base), -0.04)])
    wind2 = pose(base, upper_arm_R=(70, 0, 95), forearm_R=(-20, 0, 0), chest=(0, 35, 0))
    hit2 = pose(base, upper_arm_R=(80, 0, -50), forearm_R=(-5, 0, 0), chest=(0, -40, 0), spine=(-10, -20, 0))
    ma("slash2", [(1, pose(base), -0.04), (5, wind2, -0.04), (9, hit2, -0.07), (13, hit2, -0.07), (20, pose(base), -0.04)])
    over = pose(base, upper_arm_R=(175, 0, 10), forearm_R=(-40, 0, 0), upper_arm_L=(170, 0, -10), forearm_L=(-40, 0, 0), spine=(10, 0, 0), chest=(6, 0, 0))
    down = pose(base, upper_arm_R=(70, 0, 5), forearm_R=(-5, 0, 0), upper_arm_L=(65, 0, -5), forearm_L=(-10, 0, 0), spine=(-28, 0, 0), chest=(-10, 0, 0), thigh_L=(-45, 0, -5), shin_L=(50, 0, 0), thigh_R=(25, 0, 5))
    ma("heavy_slash", [(1, pose(base), -0.04), (10, over, 0.0), (16, down, -0.16), (24, down, -0.16), (34, pose(base), -0.04)])
    lunge = pose(base, upper_arm_R=(92, 0, 0), forearm_R=(-3, 0, 0), thigh_L=(-60, 0, -4), shin_L=(55, 0, 0), thigh_R=(35, 0, 4), shin_R=(5, 0, 0), spine=(-22, 0, 0), head=(-10, 0, 0))
    ma("lunge", [(1, pose(base), -0.04), (6, lunge, -0.2), (14, lunge, -0.2), (22, pose(base), -0.04)])
    sp = pose(base, upper_arm_R=(10, 0, 92), forearm_R=(-4, 0, 0), upper_arm_L=(10, 0, -80), forearm_L=(-10, 0, 0), spine=(-10, 0, 0), thigh_L=(-20, 0, -14), thigh_R=(-20, 0, 14), shin_L=(30, 0, 0), shin_R=(30, 0, 0))
    ma("spin", [(1, sp, -0.12), (31, sp, -0.12)])
    taunt = pose(base, upper_arm_L=(20, 0, -70), forearm_L=(-60, 0, 0), upper_arm_R=(20, 0, 70), forearm_R=(-60, 0, 0), chest=(-12, 0, 0), head=(-14, 0, 0), spine=(-4, 0, 0))
    ma("taunt", [(1, pose(base), -0.04), (8, taunt, 0.0), (14, pose(taunt, chest=(-8, 0, 0), head=(-6, 0, 0)), 0.0), (20, taunt, 0.0), (36, pose(base), -0.04)])
    for side, sg in (("l", 1), ("r", -1)):
        dg = pose(base, spine=(-10, 0, 22 * sg), chest=(0, 0, 10 * sg), thigh_L=(-30, 0, -20 * sg), shin_L=(50, 0, 0), thigh_R=(-30, 0, -20 * sg), shin_R=(50, 0, 0))
        ma("dodge_" + side, [(1, pose(base), -0.04), (5, dg, -0.25), (11, dg, -0.25), (17, pose(base), -0.04)])
    blk = pose(base, upper_arm_L=(95, 0, 30), forearm_L=(-95, 0, 0), upper_arm_R=(95, 0, -30), forearm_R=(-95, 0, 0), head=(14, 0, 0), spine=(-8, 0, 0))
    ma("block", [(1, blk, -0.06), (31, blk, -0.06)])
    thr0 = pose(base, upper_arm_R=(160, 0, 20), forearm_R=(-90, 0, 0), chest=(-6, 30, 0))
    thr1 = pose(base, upper_arm_R=(75, 0, 0), forearm_R=(-5, 0, 0), chest=(0, -30, 0), spine=(-14, -10, 0))
    ma("throw", [(1, pose(base), -0.04), (10, thr0, -0.02), (15, thr1, -0.05), (24, pose(base), -0.04)])

JACKET = (0.05, 0.04, 0.035)
GANG = [
    # blade / bat brawlers (city_guard)
    dict(name="thug_brawler_01", height=1.86, build=1.22, skin=(0.25, 0.14, 0.09), hair=(0.02, 0.02, 0.02), top=(0.55, 0.06, 0.06), legs=(0.12, 0.12, 0.13),
         shoes=(0.05, 0.04, 0.03), boots=True, hair_style="buzz", outer="leather", outer_color=JACKET, headgear="bandana_head", hat_color=(0.6, 0.05, 0.05), beard=True,
         scar=True, weapon="machete", uniform="civilian", long_sleeves=True, belt=True),
    dict(name="thug_brawler_02", height=1.8, build=1.15, skin=(0.36, 0.22, 0.14), hair=(0.02, 0.02, 0.02), top=(0.08, 0.08, 0.09), legs=(0.2, 0.22, 0.17),
         shoes=(0.08, 0.06, 0.04), boots=True, hair_style="fade", outer="vest", outer_color=(0.04, 0.035, 0.03), tattoo=True, mask=True, mask_color=(0.05, 0.05, 0.06), mask_skull=True,
         weapon="bat", uniform="civilian", long_sleeves=False),
    dict(name="thug_brawler_03", height=1.83, build=1.1, skin=(0.31, 0.18, 0.11), hair=(0.02, 0.02, 0.02), top=(0.1, 0.1, 0.11), legs=(0.08, 0.08, 0.09),
         shoes=(0.9, 0.9, 0.9), sneaker=True, hair_style="short", outer="hoodie", outer_color=(0.13, 0.13, 0.14), headgear="hood", mask=True, mask_color=(0.55, 0.05, 0.05),
         weapon="sword", off_hand="knife", uniform="civilian", long_sleeves=True),
    # pistol thugs (street_drone slot: fast, ranged)
    dict(name="thug_gunner_01", height=1.78, build=1.05, skin=(0.42, 0.28, 0.18), hair=(0.03, 0.025, 0.02), top=(0.85, 0.85, 0.82), legs=(0.12, 0.14, 0.2),
         shoes=(0.08, 0.08, 0.08), sneaker=True, hair_style="fade", outer="leather", outer_color=(0.25, 0.12, 0.06), headgear="cap_back", hat_color=(0.05, 0.05, 0.05),
         weapon="pistol", uniform="civilian", long_sleeves=True, chain=True),
    dict(name="thug_gunner_02", height=1.75, build=1.0, skin=(0.25, 0.14, 0.09), hair=(0.02, 0.02, 0.02), top=(0.06, 0.06, 0.07), legs=(0.05, 0.05, 0.06),
         shoes=(0.04, 0.04, 0.04), hair_style="afro", headgear="beanie", hat_color=(0.08, 0.08, 0.08), outer="hoodie", outer_color=(0.3, 0.05, 0.06), mask=True,
         weapon="pistol", uniform="civilian", long_sleeves=True),
    # rifle gunmen (elite_guard)
    dict(name="thug_rifle_01", height=1.88, build=1.2, skin=(0.33, 0.2, 0.12), hair=(0.02, 0.02, 0.02), top=(0.07, 0.07, 0.07), legs=(0.18, 0.17, 0.13),
         shoes=(0.06, 0.05, 0.04), boots=True, hair_style="buzz", outer="vest", outer_color=(0.05, 0.05, 0.05), mask=True, mask_color=(0.06, 0.06, 0.06), mask_skull=True,
         headgear="beanie", hat_color=(0.04, 0.04, 0.04), weapon="rifle", tattoo=True, uniform="civilian", long_sleeves=False, gloves=(0.04, 0.04, 0.04)),
    dict(name="thug_rifle_02", height=1.84, build=1.15, skin=(0.45, 0.3, 0.2), hair=(0.05, 0.035, 0.02), top=(0.2, 0.22, 0.16), legs=(0.08, 0.08, 0.09),
         shoes=(0.05, 0.05, 0.05), boots=True, hair_style="short", outer="leather", outer_color=(0.03, 0.03, 0.03), headgear="bandana_head", hat_color=(0.05, 0.05, 0.08),
         beard=True, sunglasses=True, weapon="smg", uniform="civilian", long_sleeves=True, gloves=(0.04, 0.04, 0.04)),
    # gang boss (boss)
    dict(name="thug_boss_01", height=1.96, build=1.32, skin=(0.22, 0.12, 0.08), hair=(0.02, 0.02, 0.02), top=(0.55, 0.05, 0.05), legs=(0.04, 0.04, 0.045),
         shoes=(0.03, 0.03, 0.03), boots=True, hair_style="buzz", outer="coat", outer_color=(0.04, 0.035, 0.03), beard=True, sunglasses=True, scar=True,
         weapon="sword", uniform="civilian", long_sleeves=True, chain=True, gloves=(0.03, 0.03, 0.03)),
]
