"""Builds Landly City (roads, blocks, buildings, landmarks, trees, props, parked cars) in Blender
and exports assets/world/landly_city/models/landly_city.glb.

Run:  blender --background --python build_city.py -- <out.glb>
Textures come from make_textures.py (env LANDLY_TEX, default /tmp/citytex).
Layout keeps every gameplay point used by the game scripts clear (spawn, missions, enemies, boss arena)."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from citylib import *
import vehicles
import vehicles_pro

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/landly_city.glb"
reset_scene()
R = random.Random(2026)
RD = random.Random(4242)   # decoration only, so the layout stays the same as before
PARKED = []                # (x, base_y, z, yaw, kind, paint) built with vehicles_pro after the city mesh
B = Builder(96.0)

SW_H = 0.08       # sidewalk / lot height above the road
# ------------------------------------------------------------------ materials
M = {}
def mk(key, **kw):
    M[key] = material(key, **kw)
mk("asphalt", tex="asphalt_albedo.png", tile=(8, 8), rough=0.9)
mk("marking", color=(0.92, 0.92, 0.88), rough=0.6)
mk("marking_y", color=(0.95, 0.75, 0.15), rough=0.6)
mk("bike_lane", color=(0.30, 0.52, 0.36), rough=0.85)
mk("curb", color=(0.72, 0.71, 0.68), tile=(2, 2), rough=0.8)
mk("sidewalk", tex="sidewalk_albedo.png", tile=(4, 4), rough=0.85)
mk("plaza", tex="plaza_albedo.png", tile=(6, 6), rough=0.7)
mk("grass", tex="grass_albedo.png", tile=(6, 6), rough=0.95)
mk("track", tex="track_albedo.png", tile=(6, 6), rough=0.9)
mk("hq_floor", tex="hq_floor_albedo.png", tile=(6, 6), rough=0.35, metal=0.3)
for f in ("cream", "white", "sand", "terracotta"):
    mk("facade_" + f, tex="facade_%s_albedo.png" % f, emit_tex="facade_%s_emission.png" % f, emit=1.2, tile=(14, 12.8), rough=0.75)
for g in ("blue", "gold", "teal"):
    mk("glass_" + g, tex="glass_%s_albedo.png" % g, emit_tex="glass_%s_emission.png" % g, emit=1.0, tile=(14, 28.8), rough=0.15, metal=0.5)
mk("shopfront", tex="shopfront_albedo.png", emit_tex="shopfront_emission.png", emit=1.5, tile=(16, 4.5), rough=0.3)
mk("roof", color=(0.55, 0.55, 0.53), tile=(6, 6), rough=0.9)
mk("white", color=(0.93, 0.92, 0.89), tile=(4, 4), rough=0.6)
mk("railing", color=(0.55, 0.72, 0.82), alpha=0.35, rough=0.1)
mk("dark", color=(0.06, 0.07, 0.08), tile=(4, 4), rough=0.5)
mk("metal_dark", color=(0.10, 0.12, 0.15), tile=(4, 4), rough=0.35, metal=0.8)
mk("metal", color=(0.55, 0.57, 0.60), tile=(4, 4), rough=0.35, metal=0.8)
mk("neon_cyan", color=(0.1, 0.7, 1.0), emit_color=(0.15, 0.75, 1.0), emit=4.0)
mk("neon_gold", color=(1.0, 0.75, 0.3), emit_color=(1.0, 0.72, 0.3), emit=3.5)
mk("neon_red", color=(1.0, 0.15, 0.1), emit_color=(1.0, 0.12, 0.08), emit=3.0)
mk("neon_green", color=(0.2, 1.0, 0.4), emit_color=(0.2, 1.0, 0.35), emit=3.0)
mk("stone", color=(0.86, 0.80, 0.68), tile=(4, 4), rough=0.8)
mk("gold", color=(0.85, 0.65, 0.30), rough=0.3, metal=1.0)
mk("wood", color=(0.62, 0.42, 0.24), tile=(4, 4), rough=0.7)
mk("awning_red", color=(0.72, 0.16, 0.14), double=True)
mk("awning_teal", color=(0.10, 0.50, 0.52), double=True)
mk("awning_cream", color=(0.93, 0.86, 0.72), double=True)
mk("water", color=(0.15, 0.45, 0.65), rough=0.05, metal=0.2)
mk("hedge", color=(0.16, 0.34, 0.14), tile=(2, 2), rough=0.95)
mk("leaves", tex="leaves.png", clip=True, rough=0.9)
mk("bush", color=(0.22, 0.44, 0.18), rough=0.95)
mk("tree_green", color=(0.24, 0.46, 0.20), rough=0.95)
mk("tree_green2", color=(0.32, 0.52, 0.22), rough=0.95)
mk("palm_frond", tex="palm_frond.png", clip=True, rough=0.85)
mk("palm_trunk", color=(0.50, 0.40, 0.28), tile=(1, 1.5), rough=0.95)
mk("trunk", color=(0.36, 0.26, 0.18), rough=0.95)
mk("pole", color=(0.16, 0.17, 0.19), rough=0.5, metal=0.6)
mk("lamp", color=(1.0, 0.92, 0.75), emit_color=(1.0, 0.85, 0.6), emit=5.0)
mk("concrete", color=(0.62, 0.62, 0.60), tile=(3, 3), rough=0.9)
mk("hazard", color=(0.95, 0.75, 0.1), rough=0.6)
mk("hill", color=(0.36, 0.42, 0.26), rough=1.0)
mk("rock", color=(0.52, 0.47, 0.40), rough=1.0)
mk("sand", color=(0.86, 0.78, 0.60), rough=1.0)
mk("tire", color=(0.04, 0.04, 0.04), rough=0.9)
mk("car_glass", color=(0.05, 0.08, 0.10), rough=0.1, metal=0.4)
mk("headlight", color=(1, 1, 0.95), emit_color=(1, 0.95, 0.85), emit=3.0)
mk("taillight", color=(0.8, 0.05, 0.05), emit_color=(1, 0.1, 0.05), emit=2.0)
CAR_PAINTS = []
for i, c in enumerate([(0.05, 0.05, 0.06), (0.85, 0.86, 0.88), (0.62, 0.64, 0.66), (0.70, 0.08, 0.06), (0.08, 0.18, 0.38), (0.12, 0.28, 0.20)]):
    mk("paint%d" % i, color=c, rough=0.25, metal=0.6); CAR_PAINTS.append("paint%d" % i)
vehicles.make_materials()
mk("military", color=(0.22, 0.27, 0.20), rough=0.8)
mk("bus_white", color=(0.94, 0.95, 0.96), rough=0.3, metal=0.2)
mk("bus_blue", color=(0.10, 0.35, 0.65), rough=0.3, metal=0.3)
for s in ("gate", "college", "hq", "hills", "arena", "defence", "mall", "bus"):
    mk("sign_" + s, tex="sign_%s_albedo.png" % s, emit_tex="sign_%s_emission.png" % s, emit=2.0, rough=0.5)
mk("emblem", tex="emblem_bq.png", clip=True, emit_tex="emblem_bq.png", emit=1.2, rough=0.4)
mk("tower_white", color=(0.92, 0.92, 0.90), rough=0.5)
mk("umbrella", color=(0.95, 0.93, 0.85), double=True)
mk("solar", color=(0.06, 0.10, 0.22), rough=0.15, metal=0.6)
mk("roof_gravel", color=(0.40, 0.40, 0.39), tile=(6, 6), rough=0.95)
mk("cornice", color=(0.90, 0.88, 0.83), tile=(4, 4), rough=0.55)
mk("mullion", color=(0.16, 0.18, 0.21), tile=(4, 4), rough=0.3, metal=0.8)
mk("ac_unit", color=(0.78, 0.79, 0.80), rough=0.5, metal=0.3)
mk("tank", color=(0.88, 0.88, 0.86), rough=0.5)
vehicles_pro.make_materials()

# ------------------------------------------------------------------ layout constants
# Boulevard (E-W, z=0) and Avenue (N-S, x=0, only z<0): median 4 m, 2 lanes each way, sidewalks to 13 m.
BLVD_HALF = 8.4
BLVD_SIDE = 13.0
RING_X = 64.0
RING_ZS = -64.0     # ring road on the gate side
RING_ZN = 72.0      # ring road behind HQ
RING_HALF = 4.5
RING_SIDE = 7.5
EXT = 150.0         # roads run out to the city edge
WORLD = 150.0       # core district half-size (the original walls stood here)
# Dec 2026 batch 2: the city grew to +-270 m (build_expansion.py -> landly_expansion.glb). With EXPANDED the
# core file no longer builds the outer grass plain or the walls at 150 m; the expansion file builds the new
# ground, roads, sea, districts and the outer walls. Set LANDLY_EXPANDED=0 to get the old 150 m city back.
EXPANDED = os.environ.get("LANDLY_EXPANDED", "1") != "0"
HILL_SHIFT = 240.0 if EXPANDED else 0.0

KEEP_CLEAR = [  # gameplay points that must stay walkable: (x, z, radius)
    (0, -34, 4), (26, -26, 6), (34, -26, 3), (-36, -36, 12), (-30, -28, 3), (0, 38, 3), (0, 40, 4), (0, 44, 3),
    (45, -45, 5), (-20, 20, 5), (38, 38, 8), (30, 32, 3), (-38, 38, 8)]

def clear_ok(x0, z0, x1, z1):
    for (x, z, r) in KEEP_CLEAR:
        cx = min(max(x, x0), x1); cz = min(max(z, z0), z1)
        if (cx - x) ** 2 + (cz - z) ** 2 < r * r:
            return False
    return True

# road rectangles (x0, z0, x1, z1)
ROADS = [
    (-EXT, -BLVD_HALF, EXT, BLVD_HALF),                 # boulevard
    (-BLVD_HALF, -EXT, BLVD_HALF, -BLVD_HALF),          # avenue (gate side only)
    (-RING_X - RING_HALF, RING_ZS - RING_HALF, -RING_X + RING_HALF, RING_ZN + RING_HALF),
    (RING_X - RING_HALF, RING_ZS - RING_HALF, RING_X + RING_HALF, RING_ZN + RING_HALF),
    (-RING_X - RING_HALF, RING_ZS - RING_HALF, RING_X + RING_HALF, RING_ZS + RING_HALF),
    (-RING_X - RING_HALF, RING_ZN - RING_HALF, RING_X + RING_HALF, RING_ZN + RING_HALF),
]

# ------------------------------------------------------------------ ground
def build_ground():
    # road surfaces
    for (x0, z0, x1, z1) in ROADS:
        B.flat(x0, z0, x1, z1, 0.0, M["asphalt"])
    # raised lots: split the playable area into cells along road edges, raise every non-road cell
    xs = sorted(set([-WORLD, WORLD] + [r[0] for r in ROADS] + [r[2] for r in ROADS]))
    zs = sorted(set([-WORLD, WORLD] + [r[1] for r in ROADS] + [r[3] for r in ROADS]))
    xs = [x for x in xs if -WORLD <= x <= WORLD]; zs = [z for z in zs if -WORLD <= z <= WORLD]
    def is_road(cx, cz):
        return any(r[0] <= cx <= r[2] and r[1] <= cz <= r[3] for r in ROADS)
    for i in range(len(xs) - 1):
        for j in range(len(zs) - 1):
            x0, x1, z0, z1 = xs[i], xs[i + 1], zs[j], zs[j + 1]
            cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
            if is_road(cx, cz):
                continue
            B.flat(x0, z0, x1, z1, SW_H, M["sidewalk"])
            # curbs on edges that touch a road
            for (edge, nb) in (((x0, z0, x0, z1), (x0 - 0.5, cz)), ((x1, z0, x1, z1), (x1 + 0.5, cz)),
                               ((x0, z0, x1, z0), (cx, z0 - 0.5)), ((x0, z1, x1, z1), (cx, z1 + 0.5))):
                if is_road(*nb):
                    ax, az, bx, bz = edge
                    n = (nb[0] - cx, 0, nb[1] - cz)
                    pts = [(ax, 0, az), (bx, 0, bz), (bx, SW_H, bz), (ax, SW_H, az)]
                    B.poly(pts, M["curb"], outward=n)
            B.col_box(((x0 + x1) / 2, SW_H / 2, (z0 + z1) / 2), (x1 - x0, SW_H, z1 - z0))
    # base collision under everything (road level)
    for gx in range(-3, 3):
        for gz in range(-3, 3):
            B.col_box((gx * 50 + 25, -0.5, gz * 50 + 25), (50, 1.0, 50))
    # outside the playable area: grass plain then hills
    if EXPANDED:
        return
    for (x0, z0, x1, z1) in ((-420, -420, 420, -WORLD), (-420, WORLD, 420, 420), (-420, -WORLD, -WORLD, WORLD), (WORLD, -WORLD, 420, WORLD)):
        B.flat(x0, z0, x1, z1, 0.02, M["grass"])
    # boundary walls (invisible) keep the player inside
    for (c, s) in (((0, 4, -WORLD - 0.5), (2 * WORLD, 8, 1)), ((0, 4, WORLD + 0.5), (2 * WORLD, 8, 1)),
                   ((-WORLD - 0.5, 4, 0), (1, 8, 2 * WORLD)), ((WORLD + 0.5, 4, 0), (1, 8, 2 * WORLD))):
        B.col_box(c, s)

def build_hills():
    rr = random.Random(7)
    segs, rings = 72, 6
    radii = [r + HILL_SHIFT for r in (230, 260, 290, 330, 380, 430)]
    heights = []
    for i in range(rings):
        row = []
        for k in range(segs):
            a = 2 * math.pi * k / segs
            base = [0, 14, 30, 46, 40, 20][i]
            north = max(0.0, -math.sin(a)) if False else 0
            n = math.sin(a * 3 + i) * 6 + math.sin(a * 7 + 2 * i) * 4 + rr.uniform(-3, 3)
            h = max(0.0, base + n * (i > 0))
            if EXPANDED and math.cos(a) < -0.35:
                h = -3.0   # the west opens onto the sea (beachfront, cliffs, marina)
            row.append(h)
        heights.append(row)
    def P(i, k):
        a = 2 * math.pi * (k % segs) / segs
        return (math.cos(a) * radii[i], heights[i][k % segs], math.sin(a) * radii[i])
    for i in range(rings - 1):
        for k in range(segs):
            pts = [P(i, k), P(i, k + 1), P(i + 1, k + 1), P(i + 1, k)]
            if EXPANDED and max(p[1] for p in pts) < 0.0:
                continue
            B.poly(pts, M["hill"], outward=(0, 1, 0), chunk_at=pts[0])
    # LANDLY letters on the hillside behind HQ (+z side), facing the city
    if EXPANDED:   # further out on the bigger hills, scaled up so it still reads from the city
        z = 560; y = 52
        B.card([(60, y - 20, z), (-60, y - 20, z), (-60, y + 9, z - 9), (60, y + 9, z - 9)], M["sign_hills"])
        return
    z = 300; y = 34
    B.card([(26, y - 9, z), (-26, y - 9, z), (-26, y + 4, z - 4), (26, y + 4, z - 4)], M["sign_hills"])

def lane_markings():
    def dashes(axis, fixed, a0, a1, w=0.15, L=3.0, gap=6.0, mat="marking"):
        t = a0
        while t + L <= a1:
            if axis == "x":
                if not (-BLVD_HALF - 3 < t + L / 2 < BLVD_HALF + 3) and not (abs(t + L / 2 - RING_X) < 7 or abs(t + L / 2 + RING_X) < 7):
                    B.flat(t, fixed - w / 2, t + L, fixed + w / 2, 0.012, M[mat])
            else:
                if not (-BLVD_HALF - 3 < t + L / 2 < BLVD_HALF + 3) and not (abs(t + L / 2 - RING_ZS) < 7 or abs(t + L / 2 - RING_ZN) < 7):
                    B.flat(fixed - w / 2, t, fixed + w / 2, t + L, 0.012, M[mat])
            t += L + gap
    for s in (-1, 1):
        dashes("x", s * 5.4, -EXT, EXT)          # boulevard lane dividers
        dashes("z", s * 5.4, -EXT, -BLVD_HALF)   # avenue lane dividers
        # solid edge lines next to the median
        B.flat(-EXT, s * 2.15 - 0.08, EXT, s * 2.15 + 0.08, 0.012, M["marking_y"])
        B.flat(s * 2.15 - 0.08, -EXT, s * 2.15 + 0.08, -BLVD_HALF - 0.5, 0.012, M["marking_y"])
    for x in (-RING_X, RING_X):
        dashes("z", x, RING_ZS, RING_ZN, mat="marking_y")
    for z in (RING_ZS, RING_ZN):
        dashes("x", z, -RING_X, RING_X, mat="marking_y")
    # crosswalks (zebra) around the main junction and ring junctions
    def zebra(cx, cz, along_x, length):
        for k in range(-int(length / 1.2) // 2, int(length / 1.2) // 2 + 1):
            if along_x:
                B.flat(cx + k * 1.2 - 0.3, cz - 2.0, cx + k * 1.2 + 0.3, cz + 2.0, 0.013, M["marking"])
            else:
                B.flat(cx - 2.0, cz + k * 1.2 - 0.3, cx + 2.0, cz + k * 1.2 + 0.3, 0.013, M["marking"])
    zebra(0, -BLVD_HALF - 3, True, 16)
    zebra(-BLVD_HALF - 3, 0, False, 16); zebra(BLVD_HALF + 3, 0, False, 16)
    for x in (-RING_X, RING_X):
        zebra(x - RING_HALF - 3, 0, False, 16); zebra(x + RING_HALF + 3, 0, False, 16)
    zebra(0, RING_ZS - RING_HALF - 3, True, 16); zebra(0, RING_ZS + RING_HALF + 3, True, 16)

def medians():
    # raised planted median on boulevard and avenue
    def median(x0, z0, x1, z1):
        B.box(((x0 + x1) / 2, 0.1, (z0 + z1) / 2), (x1 - x0, 0.2, z1 - z0), {"side": M["curb"], "top": M["grass"]})
        B.col_box(((x0 + x1) / 2, 0.1, (z0 + z1) / 2), (x1 - x0, 0.2, z1 - z0))
    for (a, b) in ((-EXT, -RING_X - 7), (-RING_X + 7, -BLVD_HALF - 6), (BLVD_HALF + 6, RING_X - 7), (RING_X + 7, EXT)):
        median(a, -2, b, 2)
    for (a, b) in ((-EXT, RING_ZS - 7), (RING_ZS + 7, -40), (-28, -BLVD_HALF - 6)):
        median(-2, a, 2, b)
    # spawn island on the avenue: BQ emblem pad
    B.box((0, 0.1, -34), (4, 0.2, 12), {"side": M["curb"], "top": M["hq_floor"]})
    B.col_box((0, 0.1, -34), (4, 0.2, 12))
    # oriented to read correctly from the spawn camera, which looks along +Z
    B.card([(1.8, 0.205, -35.8), (-1.8, 0.205, -35.8), (-1.8, 0.205, -32.2), (1.8, 0.205, -32.2)], M["emblem"])

# ------------------------------------------------------------------ props
def palm(x, z, h=None, yaw=None, base_y=SW_H, collide=True):
    h = h or R.uniform(7.5, 11.0)
    yaw = R.uniform(0, 360) if yaw is None else yaw
    xf = Xf((x, base_y, z), yaw)
    lean = R.uniform(0.2, 0.9)
    rings = []
    for i in range(6):
        t = i / 5
        rings.append(((lean * t * t, h * t, 0), 0.26 - 0.1 * t))
    B.tube(rings, M["palm_trunk"], 6, cap_top=False, xf=xf)
    top = (lean, h, 0)
    for k in range(9):
        a = 2 * math.pi * k / 9 + R.uniform(-0.2, 0.2)
        d = (math.cos(a), 0, math.sin(a))
        L = R.uniform(3.0, 3.8)
        side = v_scale((-d[2], 0, d[0]), 0.55)
        pts = []
        for s in range(4):
            t = s / 3
            pos = v_add(top, (d[0] * L * t, 0.6 * t - 1.9 * t * t, d[2] * L * t))
            pts.append(pos)
        for s in range(3):
            a0, a1 = pts[s], pts[s + 1]
            c = [xf.pt(v_sub(a0, side)), xf.pt(v_add(a0, side)), xf.pt(v_add(a1, side)), xf.pt(v_sub(a1, side))]
            uv = [(s / 3, 0), (s / 3, 1), ((s + 1) / 3, 1), ((s + 1) / 3, 0)]
            B.card(c, M["palm_frond"], uv)
    for k in range(3):
        B.sphere(v_add(top, (0.25 * math.cos(k * 2.1), -0.3, 0.25 * math.sin(k * 2.1))), 0.16, M["trunk"], 3, 5, xf=xf)
    if collide:
        B.col_box((x, base_y + 1.5, z), (0.5, 3, 0.5))

def round_tree(x, z, s=1.0, base_y=SW_H):
    xf = Xf((x, base_y, z), R.uniform(0, 360), s)
    B.cyl((0, 0, 0), 0.22, 2.6, M["trunk"], 6, xf=xf, r_top=0.15, cap=False)
    mat = M["tree_green"] if R.random() < 0.5 else M["tree_green2"]
    B.sphere((0, 3.6, 0), 1.9, mat, 4, 7, xf=xf, sy=0.85)
    B.sphere((0.9, 3.1, 0.4), 1.2, mat, 3, 6, xf=xf)
    B.sphere((-0.7, 3.3, -0.6), 1.3, mat, 3, 6, xf=xf)
    B.col_box((x, base_y + 1.2, z), (0.5 * s, 2.4, 0.5 * s))

def bush(x, z, s=1.0, base_y=SW_H):
    B.sphere((x, base_y + 0.35 * s, z), 0.7 * s, M["bush"], 3, 6, sy=0.6)

def streetlight(x, z, yaw, double=False, base_y=SW_H):
    xf = Xf((x, base_y, z), yaw)
    B.cyl((0, 0, 0), 0.12, 7.5, M["pole"], 6, xf=xf, r_top=0.08)
    arms = (1, -1) if double else (1,)
    for s in arms:
        B.box((0, 7.4, s * 0.9), (0.08, 0.08, 1.8), M["pole"], xf=xf)
        B.box((0, 7.3, s * 1.75), (0.35, 0.15, 0.6), {"side": M["pole"], "top": M["pole"], "bottom": M["lamp"]}, xf=xf)
    B.col_box((x, base_y + 1.5, z), (0.3, 3, 0.3))

def traffic_light(x, z, yaw):
    xf = Xf((x, SW_H, z), yaw)
    B.cyl((0, 0, 0), 0.1, 5.2, M["pole"], 6, xf=xf)
    B.box((0, 5.1, 1.6), (0.08, 0.08, 3.2), M["pole"], xf=xf)
    B.box((0, 4.6, 3.0), (0.35, 1.0, 0.3), M["dark"], xf=xf)
    B.box((0, 4.9, 3.0), (0.2, 0.2, 0.32), M["neon_red"], xf=xf)
    B.box((0, 4.35, 3.0), (0.2, 0.2, 0.32), M["neon_green"], xf=xf)
    B.col_box((x, SW_H + 1.5, z), (0.25, 3, 0.25))

def bench(x, z, yaw, base_y=SW_H):
    xf = Xf((x, base_y, z), yaw)
    B.box((0, 0.45, 0), (1.8, 0.08, 0.5), M["wood"], xf=xf)
    B.box((0, 0.75, -0.22), (1.8, 0.4, 0.06), M["wood"], xf=xf)
    for sx in (-0.8, 0.8):
        B.box((sx, 0.22, 0), (0.08, 0.45, 0.45), M["pole"], xf=xf)
    B.col_box((x, base_y + 0.4, z), (1.0, 0.8, 1.0))

def bin_(x, z):
    B.cyl((x, SW_H, z), 0.28, 0.9, M["metal_dark"], 8)

def planter(x, z, w=1.6, base_y=SW_H):
    B.box((x, base_y + 0.3, z), (w, 0.6, w), {"side": M["concrete"], "top": M["hedge"]})
    bush(x, z, 0.9, base_y + 0.6)
    B.col_box((x, base_y + 0.3, z), (w, 0.6, w))

def cafe_set(x, z, base_y=SW_H):
    xf = Xf((x, base_y, z), R.uniform(0, 90))
    B.cyl((0, 0, 0), 0.04, 2.3, M["pole"], 5, xf=xf)
    B.tube([((0, 2.0, 0), 1.4), ((0, 2.5, 0), 0.05)], M["umbrella"], 8, cap_top=False, xf=xf)
    B.cyl((0, 0.7, 0), 0.45, 0.05, M["white"], 8, xf=xf)
    for k in range(3):
        a = k * 2.09
        B.box((math.cos(a) * 0.85, 0.45, math.sin(a) * 0.85), (0.4, 0.06, 0.4), M["metal"], xf=xf)

def bus_stop(x, z, yaw):
    xf = Xf((x, SW_H, z), yaw)
    B.box((0, 2.6, 0), (4.0, 0.12, 1.6), {"side": M["metal"], "top": M["metal"], "bottom": M["lamp"]}, xf=xf)
    B.box((0, 1.3, -0.75), (4.0, 2.4, 0.05), M["railing"], xf=xf)
    for sx in (-1.9, 1.9):
        B.box((sx, 1.3, -0.7), (0.08, 2.6, 0.08), M["pole"], xf=xf)
    B.box((0, 0.45, -0.5), (2.6, 0.08, 0.4), M["wood"], xf=xf)
    B.box((2.3, 1.4, 0.0), (0.6, 2.8, 0.1), M["sign_bus"], xf=xf)
    B.col_box((x, SW_H + 1.2, z), (1.0, 2.4, 1.0), xf=ID)

def fountain(x, z, r=3.0, base_y=SW_H):
    B.cyl((x, base_y, z), r, 0.5, M["stone"], 16)
    B.cyl((x, base_y + 0.45, z), r - 0.3, 0.06, M["water"], 16)
    B.cyl((x, base_y, z), 0.5, 1.6, M["stone"], 8)
    B.cyl((x, base_y + 1.6, z), 1.0, 0.2, M["stone"], 10)
    B.cyl((x, base_y + 1.75, z), 0.9, 0.04, M["water"], 10)
    B.col_box((x, base_y + 0.25, z), (2 * r * 0.9, 0.5, 2 * r * 0.9))

def bollards(x0, z0, x1, z1, n):
    for i in range(n):
        t = i / max(1, n - 1)
        B.cyl((x0 + (x1 - x0) * t, SW_H, z0 + (z1 - z0) * t), 0.12, 0.9, M["metal"], 6)

# parked car (same proportions as the traffic models)
def car(x, z, yaw, paint=None, base_y=0.0, kind=None):
    """Parked vehicle: same detailed models as the traffic in the game (vehicles_pro.py), added after the city mesh."""
    paint = paint or R.choice(CAR_PAINTS)
    kind = kind or R.choice(["sedan", "sedan", "hatchback", "suv", "taxi", "van", "pickup"])
    dims = {"sedan": (4.6, 1.84, 1.45), "taxi": (4.6, 1.84, 1.45), "hatchback": (3.98, 1.78, 1.48), "suv": (4.75, 1.95, 1.86),
            "van": (5.0, 1.98, 2.15), "pickup": (5.2, 1.95, 1.85)}[kind]
    L, W, H = dims
    xf = Xf((x, base_y, z), yaw)
    B.col_box((0, H / 2 + 0.1, 0), (W, H - 0.2, L), xf=xf)
    PARKED.append((x, base_y, z, yaw, kind, paint))

def build_parked(collection):
    from mathutils import Vector
    out = []
    for i, (x, y, z, yaw, kind, paint) in enumerate(PARKED):
        body, wheels, _ = vehicles_pro.build(kind, collection, paint)
        ob = vehicles_pro.join_parked(body, wheels, "ParkedCar_%02d_%s" % (i, kind))
        ob.location = Vector((x, -z, y))
        ob.rotation_euler = (0.0, 0.0, math.radians(yaw))
        out.append(ob)
    if len(out) > 1:   # one mesh for all parked cars keeps draw calls low on phones
        out = [vehicles_pro.join(out, "ParkedCars")]
    return out

# ------------------------------------------------------------------ buildings
def snap(v, step=3.5):
    return max(step, round(v / step) * step)

def roof_clutter(x0, z0, x1, z1, y, garden=True):
    """Rooftop services so roofs don't read as flat slabs: AC units, water tank, stair hut, antenna, solar panels."""
    w, d = x1 - x0, z1 - z0
    B.flat(x0 + 0.3, z0 + 0.3, x1 - 0.3, z1 - 0.3, y + 0.02, M["roof_gravel"])
    # AC units along the back edge
    n = max(1, min(6, int(w / 3.2)))
    for k in range(n):
        ax = x0 + 1.4 + k * 2.3
        if ax > x0 + (w * 0.32 if garden and w > 8 else w - 1.2):
            break
        B.box((ax, y + 0.5, z0 + 1.1), (1.5, 1.0, 1.0), {"side": M["ac_unit"], "top": M["metal"]})
        B.cyl((ax, y + 1.0, z0 + 1.1), 0.36, 0.06, M["dark"], 8)
    # stair / lift hut with a door
    if w > 7 and d > 7:
        hx, hz = x1 - 2.4, z1 - 2.2
        B.box((hx, y + 1.4, hz), (3.0, 2.8, 2.6), {"side": M["concrete"], "top": M["roof"]})
        B.box((hx - 1.51, y + 1.1, hz), (0.04, 2.1, 1.0), M["metal_dark"])
        B.box((hx, y + 2.9, hz), (3.2, 0.2, 2.8), M["cornice"])
    # water tank on legs
    if w > 9 and d > 9 and RD.random() < 0.7:
        tx, tz = x1 - 2.0, z0 + 2.2
        for (lx, lz) in ((-0.7, -0.7), (0.7, -0.7), (-0.7, 0.7), (0.7, 0.7)):
            B.box((tx + lx, y + 0.6, tz + lz), (0.12, 1.2, 0.12), M["metal"])
        B.cyl((tx, y + 1.2, tz), 1.05, 1.8, M["tank"], 10)
    # antenna mast with aviation light
    if RD.random() < 0.6:
        ax, az = x0 + 1.0, z1 - 1.0
        B.cyl((ax, y, az), 0.08, 5.5, M["metal"], 5, r_top=0.03)
        B.sphere((ax, y + 5.6, az), 0.14, M["neon_red"], 2, 5)
    # solar panels on big roofs without a garden
    if w > 14 and d > 10 and not garden:
        for r in range(int((d - 5) / 2.4)):
            zz = z0 + 3.0 + r * 2.4
            xa, xb = x0 + 3.0, x1 - 4.5
            if xb - xa < 2:
                break
            B.card([(xa, y + 0.35, zz), (xb, y + 0.35, zz), (xb, y + 1.05, zz + 1.3), (xa, y + 1.05, zz + 1.3)], M["solar"])
            B.box(((xa + xb) / 2, y + 0.2, zz + 0.1), (xb - xa, 0.4, 0.08), M["metal"])

def facade_trim(x0, z0, x1, z1, y0, H, floors, plain_faces, shop_faces=()):
    """Stone plinth, corner pilasters, top cornice and floor bands on faces without balconies."""
    w, d = x1 - x0, z1 - z0
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    for face, (c, sz) in (("front", ((cx, y0 + 0.35, z1 + 0.06), (w + 0.24, 0.7, 0.12))), ("back", ((cx, y0 + 0.35, z0 - 0.06), (w + 0.24, 0.7, 0.12))),
                          ("right", ((x1 + 0.06, y0 + 0.35, cz), (0.12, 0.7, d))), ("left", ((x0 - 0.06, y0 + 0.35, cz), (0.12, 0.7, d)))):
        if face not in shop_faces:
            B.box(c, sz, M["stone"])
    for (px, pz) in ((x0, z0), (x1, z0), (x0, z1), (x1, z1)):
        B.box((px, y0 + H / 2, pz), (0.55, H, 0.55), M["cornice"])
    for (c, sz) in (((cx, y0 + H - 0.2, z1 + 0.15), (w + 0.6, 0.4, 0.3)), ((cx, y0 + H - 0.2, z0 - 0.15), (w + 0.6, 0.4, 0.3)),
                    ((x1 + 0.15, y0 + H - 0.2, cz), (0.3, 0.4, d)), ((x0 - 0.15, y0 + H - 0.2, cz), (0.3, 0.4, d))):
        B.box(c, sz, M["cornice"])
    for f in range(1, floors):
        y = y0 + f * 3.2
        for face in plain_faces:
            if face == "front":
                B.box((cx, y, z1 + 0.05), (w, 0.14, 0.1), M["cornice"])
            elif face == "back":
                B.box((cx, y, z0 - 0.05), (w, 0.14, 0.1), M["cornice"])
            elif face == "right":
                B.box((x1 + 0.05, y, cz), (0.1, 0.14, d), M["cornice"])
            else:
                B.box((x0 - 0.05, y, cz), (0.1, 0.14, d), M["cornice"])

# 20 Dec 2026 city rebuild: with LANDLY_KIT_BUILDINGS=1 (default) the box apartment blocks and glass towers
# are NOT modelled here any more. Their plots go to data/landly_city_plots.json and the game builds them at
# runtime from the Quaternius Downtown City MegaKit (CC0) — scripts/landly_megakit_city.gd. Collision stays here.
KIT_BUILDINGS = os.environ.get("LANDLY_KIT_BUILDINGS", "1") != "0"
PLOTS = []

def apartment(x0, z0, x1, z1, floors, facade=None, balconies=("front", "back"), shops_on=None, roof_garden=True):
    """Axis aligned mid-rise apartment block: facade texture, balcony slabs with glass rails, roof parapet,
    penthouse and roof greenery. shops_on = list of faces ('front' = +z, 'back' = -z, 'left', 'right')."""
    assert clear_ok(x0, z0, x1, z1), ("blocked gameplay point", x0, z0, x1, z1)
    facade = facade or R.choice(["facade_cream", "facade_white", "facade_sand", "facade_cream", "facade_white", "facade_terracotta"])
    y0 = SW_H; H = floors * 3.2
    if KIT_BUILDINGS:
        for face in (shops_on or ()):
            R.choice(["awning_red", "awning_teal", "awning_cream"])   # keep the layout random stream identical
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        B.col_box((cx, y0 + H / 2, cz), (x1 - x0, H, z1 - z0))
        PLOTS.append({"kind": "apartment", "x0": x0, "z0": z0, "x1": x1, "z1": z1, "floors": floors, "floor_h": 3.2,
                      "facade": facade, "shops": list(shops_on or ()), "balconies": list(balconies)})
        return
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2; w, d = x1 - x0, z1 - z0
    B.box((cx, y0 + H / 2, cz), (w, H, d), {"side": M[facade], "top": M["roof"], "bottom": None}, v_base=y0)
    B.col_box((cx, y0 + H / 2, cz), (w, H, d))
    facade_trim(x0, z0, x1, z1, y0, H, floors, [f for f in ("front", "back", "left", "right") if f not in balconies], shops_on or ())
    roof_clutter(x0, z0, x1, z1, y0 + H, roof_garden and w > 8 and d > 8)
    # parapet
    B.box((cx, y0 + H + 0.45, cz), (w + 0.3, 0.9, d + 0.3), {"side": M["white"], "top": M["white"]}, faces=("front", "back", "left", "right", "top")) if False else None
    for (c, s) in (((cx, y0 + H + 0.45, z0 + 0.15), (w, 0.9, 0.3)), ((cx, y0 + H + 0.45, z1 - 0.15), (w, 0.9, 0.3)),
                   ((x0 + 0.15, y0 + H + 0.45, cz), (0.3, 0.9, d)), ((x1 - 0.15, y0 + H + 0.45, cz), (0.3, 0.9, d))):
        B.box(c, s, M["white"])
    # balconies: slab + glass rail per floor, broken into bays
    for face in balconies:
        if face in ("front", "back"):
            zf = z1 if face == "front" else z0; sgn = 1 if face == "front" else -1
            for f in range(1, floors):
                y = y0 + f * 3.2
                B.box((cx, y - 0.1, zf + sgn * 0.7), (w - 1.0, 0.2, 1.4), M["white"])
                B.box((cx, y + 0.5, zf + sgn * 1.38), (w - 1.0, 1.0, 0.04), M["railing"])
        else:
            xfc = x1 if face == "right" else x0; sgn = 1 if face == "right" else -1
            for f in range(1, floors):
                y = y0 + f * 3.2
                B.box((xfc + sgn * 0.7, y - 0.1, cz), (1.4, 0.2, d - 1.0), M["white"])
                B.box((xfc + sgn * 1.38, y + 0.5, cz), (0.04, 1.0, d - 1.0), M["railing"])
    # ground floor shops
    for face in (shops_on or ()):
        if face in ("front", "back"):
            zf = z1 + 0.06 if face == "front" else z0 - 0.06
            B.box((cx, y0 + 2.25, zf), (w - 0.6, 4.5, 0.1), M["shopfront"], faces=(face,))
            aw = R.choice(["awning_red", "awning_teal", "awning_cream"])
            sgn = 1 if face == "front" else -1
            B.card([(x0 + 0.5, y0 + 4.6, zf), (x1 - 0.5, y0 + 4.6, zf), (x1 - 0.5, y0 + 3.9, zf + sgn * 1.8), (x0 + 0.5, y0 + 3.9, zf + sgn * 1.8)], M[aw])
        else:
            xfc = x1 + 0.06 if face == "right" else x0 - 0.06
            B.box((xfc, y0 + 2.25, cz), (0.1, 4.5, d - 0.6), M["shopfront"], faces=(face,))
            aw = R.choice(["awning_red", "awning_teal", "awning_cream"])
            sgn = 1 if face == "right" else -1
            B.card([(xfc, y0 + 4.6, z0 + 0.5), (xfc, y0 + 4.6, z1 - 0.5), (xfc + sgn * 1.8, y0 + 3.9, z1 - 0.5), (xfc + sgn * 1.8, y0 + 3.9, z0 + 0.5)], M[aw])
    # roof: penthouse + pergola + planters
    if roof_garden and w > 8 and d > 8:
        pw, pd = w * 0.4, d * 0.45
        B.box((cx - w * 0.15, y0 + H + 1.5, cz), (pw, 3.0, pd), {"side": M["glass_teal"], "top": M["white"]}, v_base=y0 + H)
        for k in range(4):
            B.box((cx + w * 0.22, y0 + H + 2.6, cz - d * 0.3 + k * d * 0.2), (w * 0.3, 0.12, 0.12), M["wood"])
        bush(cx + w * 0.3, cz + d * 0.3, 1.0, y0 + H)
        bush(cx + w * 0.1, cz - d * 0.32, 0.8, y0 + H)

def tower(cx, cz, w, d, floors, glass=None, crown=True):
    assert clear_ok(cx - w / 2, cz - d / 2, cx + w / 2, cz + d / 2)
    glass = glass or R.choice(["glass_blue", "glass_gold", "glass_teal", "glass_blue"])
    y0 = SW_H; H = floors * 3.6
    if KIT_BUILDINGS:
        B.col_box((cx, y0 + 3, cz), (w + 4, 6, d + 4))
        B.col_box((cx, y0 + H / 2, cz), (w, H, d))
        PLOTS.append({"kind": "tower", "x0": cx - w / 2, "z0": cz - d / 2, "x1": cx + w / 2, "z1": cz + d / 2,
                      "floors": floors, "floor_h": 3.6, "glass": glass, "podium": 2.0})
        return
    # podium
    B.box((cx, y0 + 3, cz), (w + 4, 6, d + 4), {"side": M["stone"], "top": M["roof"]})
    B.col_box((cx, y0 + 3, cz), (w + 4, 6, d + 4))
    B.box((cx, y0 + 6 + (H - 6) / 2, cz), (w, H - 6, d), {"side": M[glass], "top": M["roof"]}, v_base=y0)
    B.col_box((cx, y0 + H / 2, cz), (w, H, d))
    if floors > 14:
        H2 = floors * 3.6 * 0.25
        B.box((cx, y0 + H + H2 / 2, cz), (w * 0.7, H2, d * 0.7), {"side": M[glass], "top": M["roof"]}, v_base=y0)
        H += H2
    tower_skin(cx, cz, w, d, y0 + 6, y0 + floors * 3.6)
    B.box((cx, y0 + 6.05, cz), (w + 4.1, 0.12, d + 4.1), M["neon_gold"] if glass == "glass_gold" else M["neon_cyan"])
    if crown:
        B.box((cx, y0 + H + 1.2, cz), (w * 0.45, 2.4, d * 0.45), {"side": M["metal_dark"], "top": M["roof"]})
        B.cyl((cx, y0 + H + 2.4, cz), 0.25, 9 + floors * 0.3, M["metal"], 6, r_top=0.04)
        B.sphere((cx, y0 + H + 11.5 + floors * 0.3, cz), 0.35, M["neon_red"], 3, 6)
        for s in (-1, 1):
            B.box((cx + s * w * 0.3, y0 + H + 2, cz), (0.4, 4, d * 0.5), M["metal"])
        B.box((cx, y0 + H + 0.3, cz), (w * 0.72, 0.6, d * 0.72), M["neon_gold"] if glass == "glass_gold" else M["neon_cyan"])

def tower_skin(cx, cz, w, d, y_lo, y_hi):
    """Vertical mullion fins and floor spandrels on the glass shaft (curtain-wall look)."""
    h = y_hi - y_lo
    for (ax, n, L) in (("x", max(3, int(w / 2.8)), w), ("z", max(3, int(d / 2.8)), d)):
        for k in range(n + 1):
            t = -L / 2 + k * L / n
            if ax == "x":
                for zf, sg in ((cz + d / 2, 1), (cz - d / 2, -1)):
                    B.box((cx + t, y_lo + h / 2, zf + sg * 0.12), (0.16, h, 0.24), M["mullion"])
            else:
                for xf_, sg in ((cx + w / 2, 1), (cx - w / 2, -1)):
                    B.box((xf_ + sg * 0.12, y_lo + h / 2, cz + t), (0.24, h, 0.16), M["mullion"])
    y = y_lo + 10.8
    while y < y_hi - 1:
        B.box((cx, y, cz + d / 2 + 0.06), (w, 0.35, 0.12), M["mullion"])
        B.box((cx, y, cz - d / 2 - 0.06), (w, 0.35, 0.12), M["mullion"])
        B.box((cx + w / 2 + 0.06, y, cz), (0.12, 0.35, d), M["mullion"])
        B.box((cx - w / 2 - 0.06, y, cz), (0.12, 0.35, d), M["mullion"])
        y += 10.8

def villa(cx, cz, yaw):
    xf = Xf((cx, SW_H, cz), yaw)
    B.box((0, 0.05, 0), (22, 0.1, 22), {"top": M["grass"], "side": M["grass"]}, xf=xf)
    B.box((-2, 1.7, 2), (12, 3.4, 8), {"side": M["facade_white"], "top": M["roof"]}, xf=xf, v_base=SW_H)
    B.box((2, 4.9, 1), (10, 3.0, 7), {"side": M["facade_white"], "top": M["roof"]}, xf=xf, v_base=SW_H)
    B.box((2, 6.5, 1), (11, 0.25, 8), M["white"], xf=xf)
    B.box((-2, 1.7, -2.05), (8, 2.6, 0.06), M["glass_teal"], xf=xf, v_base=SW_H)
    B.box((4.5, 0.12, -6), (8, 0.25, 4), {"side": M["white"], "top": M["water"]}, xf=xf)
    for (c, s) in (((0, 0.6, 10.8), (22, 1.2, 0.4)), ((10.8, 0.6, 0), (0.4, 1.2, 22)), ((-10.8, 0.6, 0), (0.4, 1.2, 22))):
        B.box(c, s, M["hedge"], xf=xf)
    B.col_box((-2, 1.7, 2), (12, 3.4, 8), xf=xf)
    for (c, s) in (((0, 0.6, 10.8), (22, 1.2, 0.4)), ((10.8, 0.6, 0), (0.4, 1.2, 22)), ((-10.8, 0.6, 0), (0.4, 1.2, 22))):
        B.col_box(c, s, xf=xf)
    p = xf.pt((-7, 0, -8)); palm(p[0], p[2])
    p = xf.pt((8, 0, 6)); palm(p[0], p[2])
    car(*[xf.pt((-6, 0, -9))[i] for i in (0, 2)], yaw + 90, base_y=SW_H)

# ------------------------------------------------------------------ landmarks
def landly_gate(z):
    """Welcome arch over the avenue at the city entrance (both faces signed)."""
    for s in (-1, 1):
        x = s * 16.5
        B.box((x, SW_H + 7, z), (4, 14, 4), {"side": M["stone"], "top": M["stone"]})
        B.box((x, SW_H + 0.6, z), (4.6, 1.2, 4.6), M["stone"])
        B.box((x, SW_H + 14.4, z), (4.6, 0.8, 4.6), M["gold"])
        B.sphere((x, SW_H + 15.6, z), 0.8, M["lamp"], 4, 8)
        B.col_box((x, SW_H + 7, z), (4.6, 14, 4.6))
        for k in range(3):
            B.box((x, SW_H + 3 + k * 4, z - s * 0 - 2.02), (2.6, 0.12, 0.05), M["neon_gold"])
            B.box((x, SW_H + 3 + k * 4, z + 2.02), (2.6, 0.12, 0.05), M["neon_gold"])
    B.box((0, SW_H + 12.5, z), (37, 3.4, 2.4), {"side": M["stone"], "top": M["stone"], "bottom": M["neon_gold"]})
    B.box((0, SW_H + 14.4, z), (37.5, 0.5, 2.8), M["gold"])
    # sign panels, readable from both sides
    B.card([(-10, SW_H + 11.1, z - 1.25), (10, SW_H + 11.1, z - 1.25), (10, SW_H + 13.9, z - 1.25), (-10, SW_H + 13.9, z - 1.25)][::1], M["sign_gate"],
           uvs=[(1, 0), (0, 0), (0, 1), (1, 1)]) if False else None
    _sign_both(M["sign_gate"], 0, SW_H + 12.5, z, 20, 2.8, 1.22)
    for s in (-1, 1):
        for k in range(4):
            palm(s * (22 + k * 5), z + R.uniform(-1, 1), 10)

def _sign_both(mat, cx, cy, z, w, h, off):
    # face towards +z
    B.card([(cx - w / 2, cy - h / 2, z + off), (cx + w / 2, cy - h / 2, z + off), (cx + w / 2, cy + h / 2, z + off), (cx - w / 2, cy + h / 2, z + off)], mat)
    # face towards -z
    B.card([(cx + w / 2, cy - h / 2, z - off), (cx - w / 2, cy - h / 2, z - off), (cx - w / 2, cy + h / 2, z - off), (cx + w / 2, cy + h / 2, z - off)], mat)

def sign_facing(mat, center, w, h, normal):
    """Flat sign quad centred at center, facing normal (x or z axis)."""
    cx, cy, cz = center
    nx, nz = normal
    right = (-nz, nx) if False else (nz * -1 if False else 0, 0)
    # right vector = cross(up, n) = (n.z, 0, -n.x)
    rx, rz = nz, -nx
    p = lambda u, v: (cx + rx * u, cy + v, cz + rz * u)
    B.card([p(-w / 2, -h / 2), p(w / 2, -h / 2), p(w / 2, h / 2), p(-w / 2, h / 2)], mat)

def hq():
    """BQ SQWAD headquarters at the north end of the avenue, plaza in front."""
    # plaza
    B.flat(-13, 13, 13, 64.5, SW_H + 0.005, M["hq_floor"])
    B.card([(-4, SW_H + 0.01, 41), (4, SW_H + 0.01, 41), (4, SW_H + 0.01, 33), (-4, SW_H + 0.01, 33)], M["emblem"])
    for z in range(18, 47, 7):
        for s in (-1, 1):
            palm(s * 10.5, z, 9)
            if z < 44:
                streetlight(s * 7.5, z + 3.5, 90 if s < 0 else -90)
    for s in (-1, 1):
        fountain(s * 6.5, 24, 2.4)
        for k in range(3):
            planter(s * 11.5, 50 + k * 4, 1.4)
    # building: z 48..64; wings + central glass spire
    zc = 56.5
    for s in (-1, 1):
        B.box((s * 9, SW_H + 6, zc), (8, 12, 15), {"side": M["metal_dark"], "top": M["roof"]})
        B.col_box((s * 9, SW_H + 6, zc), (8, 12, 15))
        for k in range(4):
            B.box((s * 9, SW_H + 2 + k * 3, zc - 7.52), (7, 0.15, 0.05), M["neon_cyan"])
        B.box((s * 13.02, SW_H + 6, zc), (0.05, 11, 0.2), M["neon_cyan"])
    B.box((0, SW_H + 17, zc + 1), (10, 34, 12), {"side": M["glass_blue"], "top": M["metal_dark"]}, v_base=SW_H)
    B.col_box((0, SW_H + 17, zc + 1), (10, 34, 12))
    for s in (-1, 1):
        B.box((s * 5.05, SW_H + 17, zc + 1), (0.2, 34, 12.2), M["metal_dark"])
        B.box((s * 5.16, SW_H + 17, zc - 5.0), (0.06, 33, 0.25), M["neon_cyan"])
    B.box((0, SW_H + 35, zc + 1), (6, 2, 8), M["metal_dark"])
    B.cyl((0, SW_H + 36, zc + 1), 0.3, 8, M["metal"], 6, r_top=0.05)
    B.sphere((0, SW_H + 44.2, zc + 1), 0.45, M["neon_red"], 3, 6)
    # entrance: glass doors, canopy with cyan underglow, sign and emblem
    B.box((0, SW_H + 2.2, zc - 5.05), (8, 4.4, 0.1), M["glass_teal"], v_base=SW_H)
    B.box((0, SW_H + 4.7, zc - 8.5), (14, 0.5, 7), {"side": M["metal_dark"], "top": M["metal_dark"], "bottom": M["neon_cyan"]})
    for s in (-1, 1):
        B.cyl((s * 6.5, SW_H, zc - 11.5), 0.2, 4.5, M["metal"], 8)
        B.col_box((s * 6.5, SW_H + 2, zc - 11.5), (0.4, 4, 0.4))
    sign_facing(M["sign_hq"], (0, SW_H + 8.2, zc - 5.12), 9.6, 2.4, (0, -1))
    sign_facing(M["emblem"], (0, SW_H + 15.5, zc - 5.12), 6, 6, (0, -1))
    B.card([(1, 0, 0)] * 4, M["neon_cyan"]) if False else None

def college(cx, cz):
    """Landly College: cream upper floors, glass ground floor, timber canopy, palms (east-facing entrance)."""
    w, d = 36, 22
    B.box((cx, SW_H + 0.15, cz), (w + 16, 0.3, d + 16), {"side": M["plaza"], "top": M["plaza"]})
    B.col_box((cx, SW_H + 0.15, cz), (w + 16, 0.3, d + 16))
    y0 = SW_H + 0.3
    B.box((cx, y0 + 2.5, cz), (w - 2, 5, d - 2), {"side": M["glass_teal"], "top": M["roof"]}, v_base=y0)
    B.box((cx, y0 + 5 + 4.8, cz), (w, 9.6, d), {"side": M["facade_white"], "top": M["roof"]}, v_base=y0 + 5)
    B.col_box((cx, y0 + 7.3, cz), (w, 14.6, d))
    B.box((cx + 2, y0 + 15.1, cz), (w + 8, 0.6, d + 6), {"side": M["wood"], "top": M["roof"], "bottom": M["wood"]})
    sign_facing(M["sign_college"], (cx + w / 2 + 0.05, y0 + 6.3, cz), 14, 2.2, (1, 0))
    for k in range(-2, 3):
        palm(cx + w / 2 + 6, cz + k * 5, 8)
    B.box((cx + w / 2 + 3, y0 + 0.2, cz), (6, 0.4, 10), M["stone"])

def landly_tower(cx, cz):
    B.cyl((cx, SW_H, cz), 3.5, 3, M["stone"], 12)
    B.cyl((cx, SW_H + 3, cz), 1.6, 52, M["tower_white"], 10, r_top=1.2)
    B.col_box((cx, SW_H + 10, cz), (4, 20, 4))
    B.cyl((cx, SW_H + 52, cz), 6, 1.2, M["tower_white"], 16, r_top=7.5)
    B.cyl((cx, SW_H + 53.2, cz), 7.5, 2.2, M["glass_blue"], 16, r_top=7.0)
    B.cyl((cx, SW_H + 55.4, cz), 7.0, 0.8, M["tower_white"], 16, r_top=4.0)
    B.cyl((cx, SW_H + 56.2, cz), 0.4, 12, M["metal"], 6, r_top=0.05)
    B.sphere((cx, SW_H + 68.4, cz), 0.5, M["neon_red"], 3, 6)
    B.cyl((cx, SW_H + 53.0, cz), 7.6, 0.15, M["neon_gold"], 16)

def arena(cx, cz):
    """Tactical arena: floor, perimeter walls with openings, cover barriers, floodlights, sign."""
    B.flat(cx - 13, cz - 13, cx + 13, cz + 13, SW_H + 0.006, M["concrete"])
    for k in range(-12, 13, 4):
        B.flat(cx + k - 0.06, cz - 13, cx + k + 0.06, cz + 13, SW_H + 0.01, M["neon_green"])
    walls = [((cx - 7.5, cz - 13), (11, 0.5)), ((cx + 7.5, cz - 13), (11, 0.5)), ((cx - 7.5, cz + 13), (11, 0.5)), ((cx + 7.5, cz + 13), (11, 0.5)),
             ((cx - 13, cz - 7.5), (0.5, 11)), ((cx - 13, cz + 7.5), (0.5, 11)), ((cx + 13, cz - 7.5), (0.5, 11)), ((cx + 13, cz + 7.5), (0.5, 11))]
    for (p, s) in walls:
        B.box((p[0], SW_H + 1.1, p[1]), (s[0], 2.2, s[1]), {"side": M["concrete"], "top": M["hazard"]})
        B.col_box((p[0], SW_H + 1.1, p[1]), (s[0], 2.2, s[1]))
    for (bx, bz, yaw) in ((-6, -4, 0), (6, -4, 0), (0, 2, 90), (-8, 6, 0), (8, 6, 0), (0, -9, 0), (-3, 9, 90)):
        xf = Xf((cx + bx, SW_H, cz + bz), yaw)
        B.box((0, 0.6, 0), (3.0, 1.2, 0.8), {"side": M["concrete"], "top": M["hazard"]}, xf=xf)
        B.col_box((0, 0.6, 0), (3.0, 1.2, 0.8), xf=xf)
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = cx + sx * 12.5, cz + sz * 12.5
            B.cyl((x, SW_H, z), 0.18, 11, M["pole"], 6)
            B.box((x, SW_H + 11, z), (2.0, 1.0, 0.4), {"side": M["pole"], "top": M["pole"], "front": M["lamp"], "back": M["lamp"]})
    sign_facing(M["sign_arena"], (cx, SW_H + 3.3, cz + 13.3), 9, 1.4, (0, 1))
    B.box((cx, SW_H + 3.3, cz + 13.1), (9.4, 1.8, 0.2), M["metal_dark"])

def defence(x0, z0, x1, z1):
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    B.flat(x0, z0, x1, z1, SW_H + 0.006, M["concrete"])
    # walls with a gate gap on the west side (towards the market)
    segs = [((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x0, z1), (x1, z1)), ((x0, z0), (x0, cz - 4)), ((x0, cz + 4), (x0, z1))]
    for (a, b) in segs:
        c = ((a[0] + b[0]) / 2, SW_H + 1.6, (a[1] + b[1]) / 2)
        s = (max(0.5, abs(b[0] - a[0])), 3.2, max(0.5, abs(b[1] - a[1])))
        B.box(c, s, {"side": M["military"], "top": M["concrete"]})
        B.col_box(c, s)
    # low HQ building in the back corner, helipad, watchtower, trucks
    B.box((x1 - 5, SW_H + 2.5, z0 + 6), (8, 5, 10), {"side": M["military"], "top": M["roof"]})
    B.col_box((x1 - 5, SW_H + 2.5, z0 + 6), (8, 5, 10))
    sign_facing(M["sign_defence"], (x1 - 9.05, SW_H + 4.0, z0 + 6), 6, 0.9, (-1, 0))
    B.cyl((cx + 2, SW_H, z1 - 6), 4, 0.06, M["concrete"], 16)
    B.flat(cx + 1.4, z1 - 7.5, cx + 1.8, z1 - 4.5, SW_H + 0.07, M["marking"])
    B.flat(cx + 2.2, z1 - 7.5, cx + 2.6, z1 - 4.5, SW_H + 0.07, M["marking"])
    B.flat(cx + 1.8, z1 - 6.2, cx + 2.2, z1 - 5.8, SW_H + 0.07, M["marking"])
    tx, tz = x0 + 2, z1 - 2
    for sx in (-1, 1):
        for sz in (-1, 1):
            B.box((tx + sx, SW_H + 3, tz + sz), (0.2, 6, 0.2), M["military"])
    B.box((tx, SW_H + 6.4, tz), (3, 1.2, 3), {"side": M["military"], "top": M["roof"]})
    B.col_box((tx, SW_H + 3, tz), (2.4, 6, 2.4))
    for k in range(2):
        xf = Xf((x1 - 4, SW_H, cz + 3 + k * 4), 90)
        B.box((0, 1.3, 0.5), (2.3, 1.8, 5), M["military"], xf=xf)
        B.box((0, 1.5, -2.6), (2.3, 2.2, 1.6), {"side": M["car_glass"], "top": M["military"]}, xf=xf)
        for sz in (-2, 0, 2):
            for sx in (-1.1, 1.1):
                B.box((sx, 0.45, sz), (0.35, 0.9, 0.9), M["tire"], xf=xf)
        B.col_box((0, 1.3, 0), (2.4, 2.6, 6.6), xf=xf)

def training_ground(cx, cz):
    B.flat(cx - 14, cz - 13, cx + 14, cz + 13, SW_H + 0.006, M["track"])
    B.flat(cx - 11, cz - 10, cx + 11, cz + 10, SW_H + 0.012, M["grass"])
    for (a, b, c, d) in ((cx - 0.06, cz - 10, cx + 0.06, cz + 10), (cx - 11, cz - 10, cx + 11, cz - 9.88), (cx - 11, cz + 9.88, cx + 11, cz + 10),
                         (cx - 11, cz - 10, cx - 10.88, cz + 10), (cx + 10.88, cz - 10, cx + 11, cz + 10)):
        B.flat(a, b, c, d, SW_H + 0.016, M["marking"])
    for k in range(16):
        a = 2 * math.pi * k / 16
        B.flat(cx + 2.6 * math.cos(a) - 0.06, cz + 2.6 * math.sin(a) - 0.06, cx + 2.6 * math.cos(a) + 0.06, cz + 2.6 * math.sin(a) + 0.06, SW_H + 0.016, M["marking"])
    for s in (-1, 1):
        xf = Xf((cx + s * 9, SW_H, cz), 0)
        B.box((0, 1.2, 0), (0.12, 2.4, 0.12), M["white"], xf=Xf((cx + s * 10.8, SW_H, cz - 1.8)))
        B.box((0, 1.2, 0), (0.12, 2.4, 0.12), M["white"], xf=Xf((cx + s * 10.8, SW_H, cz + 1.8)))
        B.box((0, 2.4, 0), (0.12, 0.12, 3.7), M["white"], xf=Xf((cx + s * 10.8, SW_H, cz)))
    # stands on the north edge
    for k in range(4):
        B.box((cx, SW_H + 0.4 + k * 0.45, cz + 14.2 + k * 0.8), (22, 0.8 + k * 0.9, 0.8), {"side": M["concrete"], "top": M["awning_teal"]})
    B.col_box((cx, SW_H + 1.0, cz + 15.4), (22, 2.0, 3.2))

def market(cx, cz):
    """Boulevard Market plaza with stalls and cafe tables around a clear centre."""
    B.flat(cx - 11, cz - 11, cx + 11, cz + 11, SW_H + 0.006, M["plaza"])
    for k in range(8):
        a = 2 * math.pi * k / 8 + 0.4
        x, z = cx + math.cos(a) * 10, cz + math.sin(a) * 10
        if not clear_ok(x - 1.6, z - 1.6, x + 1.6, z + 1.6):
            continue
        xf = Xf((x, SW_H, z), -math.degrees(a) + 90)
        B.box((0, 0.5, 0), (2.6, 1.0, 1.4), M["wood"], xf=xf)
        for sx in (-1.2, 1.2):
            for sz in (-0.6, 0.6):
                B.box((sx, 1.2, sz), (0.08, 2.4, 0.08), M["pole"], xf=xf)
        B.card([xf.pt((-1.5, 2.6, -0.9)), xf.pt((1.5, 2.6, -0.9)), xf.pt((1.5, 2.2, 1.1)), xf.pt((-1.5, 2.2, 1.1))], M[R.choice(["awning_red", "awning_teal", "awning_cream"])])
        B.col_box((0, 0.8, 0), (2.6, 1.6, 1.4), xf=xf)
    for (dx, dz) in ((-7, 7), (7, 7), (-7, -7)):
        if clear_ok(cx + dx - 1, cz + dz - 1, cx + dx + 1, cz + dz + 1):
            cafe_set(cx + dx, cz + dz)

def park(cx, cz, r=10):
    B.flat(cx - r, cz - r, cx + r, cz + r, SW_H + 0.006, M["grass"])
    B.flat(cx - r, cz - 1.2, cx + r, cz + 1.2, SW_H + 0.012, M["plaza"])
    B.flat(cx - 1.2, cz - r, cx + 1.2, cz + r, SW_H + 0.012, M["plaza"])
    fountain(cx, cz, 2.8)
    for (dx, dz) in ((-6, -6), (6, -6), (-6, 6), (6, 6)):
        round_tree(cx + dx, cz + dz, R.uniform(0.9, 1.2))
    for (dx, dz, yaw) in ((-4, -2, 0), (4, -2, 0), (-4, 2, 180), (4, 2, 180)):
        bench(cx + dx, cz + dz, yaw)

# ------------------------------------------------------------------ street dressing
def dress_boulevards():
    # median palms and double lamps
    def median_points(axis, a0, a1, step):
        t = a0
        while t <= a1:
            yield t
            t += step
    for t in median_points("x", -EXT + 6, EXT - 6, 12):
        if abs(t) < 18 or abs(abs(t) - RING_X) < 10:
            continue
        palm(t, 0, base_y=0.2)
        if int(t) % 24 == 6:
            pass
    for t in median_points("x", -EXT + 12, EXT - 12, 24):
        if abs(t) < 18 or abs(abs(t) - RING_X) < 10:
            continue
        streetlight(t + 6, 0, 0, double=True, base_y=0.2)
    for t in median_points("z", -EXT + 6, -20, 12):
        if abs(t - RING_ZS) < 10 or -46 < t < -14 or abs(t + 90) < 6:
            continue
        palm(0, t, base_y=0.2)
    # sidewalk palms + lamps on both sides of the boulevard and the avenue
    for side in (-1, 1):
        for t in median_points("x", -EXT + 4, EXT - 4, 12):
            if abs(t) < 15 or abs(abs(t) - RING_X) < 9:
                continue
            palm(t, side * 12.2)
            if int(t + EXT) % 24 == 4:
                streetlight(t + 6, side * 9.2, 90 if side > 0 else -90)
        for t in median_points("z", -EXT + 4, -15, 12):
            if abs(t - RING_ZS) < 9 or abs(t + 90) < 4:
                continue
            palm(side * 12.2, t)
            streetlight(side * 9.2, t + 6, 0 if side > 0 else 180)
    # bike lanes (green strip along boulevard sidewalks)
    for side in (-1, 1):
        for (a, b) in ((-EXT, -RING_X - RING_SIDE), (-RING_X + RING_SIDE, -BLVD_SIDE), (BLVD_SIDE, RING_X - RING_SIDE), (RING_X + RING_SIDE, EXT)):
            z0, z1 = sorted((side * BLVD_HALF, side * (BLVD_HALF + 1.6)))
            B.flat(a, z0, b, z1, SW_H + 0.004, M["bike_lane"])
    # ring roads: round trees and lamps
    for x in (-RING_X, RING_X):
        for side in (-1, 1):
            for z in range(int(RING_ZS) + 10, int(RING_ZN) - 6, 16):
                if abs(z) < 16:
                    continue
                round_tree(x + side * 6.4, z, 0.9)
                streetlight(x + side * 5.2, z + 8, 90 if side > 0 else -90)
    for z in (RING_ZS, RING_ZN):
        for side in (-1, 1):
            for x in range(-int(RING_X) + 10, int(RING_X) - 6, 16):
                if abs(x) < 16:
                    continue
                round_tree(x, z + side * 6.4, 0.9)
                streetlight(x + 8, z + side * 5.2, 0 if side > 0 else 180)
    # traffic lights at the main junction
    traffic_light(BLVD_HALF + 1, -BLVD_HALF - 1, 0)
    traffic_light(-BLVD_HALF - 1, -BLVD_HALF - 1, 90)
    traffic_light(-BLVD_HALF - 1, BLVD_HALF + 1, 180)
    traffic_light(BLVD_HALF + 1, BLVD_HALF + 1, 270)
    # bus stops, benches, bins
    bus_stop(30, 11.0, 0); bus_stop(-30, -11.0, 180); bus_stop(11.0, -48, 90); bus_stop(-11.0, -20, 270)
    for x in (-44, -20, 20, 44):
        bench(x, 11.6, 180); bench(x + 1, -11.6, 0); bin_(x + 2.5, 11.6); bin_(x - 2.5, -11.6)

# ------------------------------------------------------------------ districts
def districts():
    Z0 = BLVD_SIDE + 1.0   # first buildable line beside the boulevard
    # ----- SE: commercial boulevard market + defence compound
    market(26, -26)
    apartment(14.5, -21.5, 21.5, -45.5 + 0, 3, "facade_sand", balconies=("left",), shops_on=("left",)) if False else None
    apartment(42, -21.5, 56, -14.5, 3, "facade_sand", balconies=("back",), shops_on=("front",))
    apartment(14.5, -55.5, 21.5, -34, 4, "facade_cream", balconies=("right",), shops_on=("left",))
    apartment(24, -56, 36.5, -42, 7, "facade_white", balconies=("front",), shops_on=("front",))
    defence(39, -57, 57, -38)
    for (x, z) in ((14.5, -14.5),):
        pass
    planter(18, -17); planter(36, -17); cafe_set(20, -18); cafe_set(33, -19)
    # ----- SW: tactical arena + apartments along the boulevard and the avenue
    arena(-36, -36)
    apartment(-56.5, -21.5, -21.5, -14.5, 5, "facade_cream", balconies=("front",), shops_on=("front",))
    apartment(-21.5, -56.5, -14.5, -28, 6, "facade_white", balconies=("right",), shops_on=("right",))
    round_tree(-52, -54); round_tree(-18, -24); bench(-56, -26, 90)
    # ----- NE: residential blocks around a park (mission point)
    park(38, 38, 10)
    apartment(15.5, 56, 56.5, 64.5, 7, "facade_white", balconies=("back",))
    apartment(22, 14.5, 56.5, 21.5, 6, "facade_cream", balconies=("front", "back"), shops_on=("front",))
    apartment(14.5, 27, 21.5, 50, 5, "facade_sand", balconies=("right",))
    apartment(50, 27, 56.5, 52, 4, "facade_terracotta", balconies=("left",))
    # ----- NW: training ground + residential
    training_ground(-38, 38)
    apartment(-56.5, 56.5, -15.5, 64.5, 6, "facade_cream", balconies=("back",))
    apartment(-56.5, 14.5, -28, 21.5, 2, "facade_sand", balconies=(), shops_on=("front",))
    apartment(-21.5, 28, -14.5, 50, 4, "facade_white", balconies=("left",))
    planter(-20, 16); planter(-14.8, 22)
    # ----- HQ
    hq()
    # ----- outer west: villas + college + Landly Tower
    for (z, yaw) in ((30, 90), (55, 90), (80, 90), (105, 90), (130, 90)):
        villa(-84, z, yaw)
    for (z, yaw) in ((30, 270), (55, 270), (80, 270), (105, 270)):
        villa(-118, z, yaw)
    college(-96, -40)
    landly_tower(-110, 4 + 20)
    # ----- outer east: downtown glass towers
    for (x, z, w, d, fl) in ((88, -40, 14, 14, 18), (112, -40, 16, 14, 24), (88, 30, 14, 16, 14), (112, 30, 14, 14, 28),
                             (88, 60, 14, 14, 10), (112, 64, 16, 14, 16), (136, 0 + 40, 10, 10, 12), (88, -100, 14, 14, 12), (114, -105, 14, 18, 20)):
        tower(x, z, w, d, fl)
    for x in (84, 116):
        apartment(x - 10, -24, x + 10, -15, 5, None, balconies=("back",), shops_on=("front",))
        apartment(x - 10, 15, x + 10, 22, 4, None, balconies=("front",), shops_on=("back",))
    # ----- outer north (behind HQ): apartments and towers
    for x in (-50, -20, 20, 50):
        apartment(x - 12, 80, x + 12, 92, R.choice([5, 6, 7, 8]), None, balconies=("front", "back"))
        apartment(x - 12, 104, x + 12, 116, R.choice([6, 8, 9]), None, balconies=("front",))
    tower(0, 108, 16, 16, 22, "glass_gold")
    # ----- outer south: residential along the avenue, gate
    for side in (-1, 1):
        for (z0, z1) in ((-84, -72), (-120, -100)):
            apartment(side * 16 if side > 0 else -40, z0, 40 if side > 0 else -16, z1, R.choice([4, 5, 6]), None, balconies=("left", "right") if False else ("front", "back"), shops_on=("right",) if side < 0 else ("left",))
        apartment(side * 48 if side > 0 else -72, -120, 72 if side > 0 else -48, -100, R.choice([5, 7]), None)
    landly_gate(-94.0)
    # parked cars along the outer north street and in front of shops
    for x in range(-56, 57, 7):
        if abs(x) < 16:
            continue
        car(x, RING_ZN + 6.2 if False else 76.5, 90 if x % 2 else 270, base_y=SW_H)
    for z in (-28, -35, -42, -49):
        car(24.5 + 0, z, 0, base_y=SW_H) if False else None

def scatter_trees_outer():
    for _ in range(140):
        x = R.uniform(-145, 145); z = R.uniform(-145, 145)
        if max(abs(x), abs(z)) < 75:
            continue
        if any(r[0] - 3 < x < r[2] + 3 and r[1] - 3 < z < r[3] + 3 for r in ROADS):
            continue
        if not _free(x, z, 2.5):
            continue
        (palm if R.random() < 0.5 else round_tree)(x, z)
        _taken.append((x - 2, z - 2, x + 2, z + 2))
    for _ in range(0 if EXPANDED else 160):   # that ring is now the expansion districts
        a = R.uniform(0, 2 * math.pi); rr = R.uniform(170, 225)
        x, z = math.cos(a) * rr, math.sin(a) * rr
        round_tree(x, z, R.uniform(1.0, 1.6), base_y=0.02)

_taken = []
def _free(x, z, r):
    # crude overlap test against collision boxes already placed
    for ck, (verts, faces) in B.cols.items():
        for i in range(0, len(verts), 8):
            xs = [v[0] for v in verts[i:i + 8]]; zs = [v[2] for v in verts[i:i + 8]]; ys = [v[1] for v in verts[i:i + 8]]
            if max(ys) < 0.3:
                continue
            if min(xs) - r < x < max(xs) + r and min(zs) - r < z < max(zs) + r:
                return False
    return all(not (a - r < x < c + r and b - r < z < d + r) for (a, b, c, d) in _taken)

# ------------------------------------------------------------------ build
build_ground()
build_hills()
lane_markings()
medians()
districts()
dress_boulevards()
scatter_trees_outer()

col = bpy.data.collections.new("LandlyCity"); bpy.context.scene.collection.children.link(col)
objs = B.emit("City", col)
parked = build_parked(col)
print("objects", len(objs), "triangles", B.tris, "parked cars", len(parked))
os.makedirs(os.path.dirname(OUT) or ".", exist_ok=True)
if KIT_BUILDINGS:
    import json
    _pp = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "landly_city_plots.json")
    json.dump({"source": "tools/city_builder/build_city.py", "plots": PLOTS}, open(_pp, "w"), indent=1)
    print("plots", len(PLOTS), "->", _pp)
export_glb(OUT)
print("exported", OUT, os.path.getsize(OUT))
