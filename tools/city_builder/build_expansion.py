"""Landly City expansion (owner's photo batch 2, Dec 2026): the city grows from +-150 m to +-270 m.

Builds assets/world/landly_city/models/landly_expansion.glb with the new ground, roads, sea, harbour,
outer walls and the photo districts (Transit Square, Financial District, Cliffside Estates, Beachfront
Marina, Casino & Hotel, College Library Square, Landly Avenue, Airport Terminal + Cargo Port, Police HQ,
General Hospital). It reuses every material and helper of build_city.py (apartment, tower, palm, ...).

Run:  python3 tools/city_builder/make_textures.py /tmp/citytex
      blender --background --factory-startup --python tools/city_builder/build_expansion.py -- assets/world/landly_city/models/landly_expansion.glb
Rebuild landly_city.glb too after changing the edge (it no longer builds walls/plain at 150 m)."""
import sys, os, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
_src = open(os.path.join(HERE, "build_city.py")).read().split("# ------------------------------------------------------------------ build\n")[0]
_ns = {"__file__": os.path.join(HERE, "build_city.py"), "__name__": "landly_core"}
exec(compile(_src, "build_city.py", "exec"), _ns)
globals().update(_ns)          # B, M, R, SW_H, palm, apartment, tower, car ... (same objects the helpers use)
import bpy

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/landly_expansion.glb"
X = random.Random(1213)        # expansion layout randomness (independent of the core city)

# ------------------------------------------------------------------ layout
HALF = 270.0                   # new playable half-size (north, east, south)
SHORE = -240.0                 # west coast: sea for x < SHORE
HARB = -165.0                  # south-west harbour basin: water where x < HARB and z < HARB
CORE = 150.0
RC, RH = 157.0, 5.0            # outer "Landly Ring Road" centre line and half width
SOUTH_ST = -205.0              # Transit Street (south band, east-west)
CROSS_X = 215.0                # Financial Street (east band, north-south)

EROADS = [
    (-RC - RH, RC - RH, RC + RH, RC + RH),        # ring north
    (-RC - RH, -RC - RH, RC + RH, -RC + RH),      # ring south
    (RC - RH, -RC - RH, RC + RH, RC + RH),        # ring east
    (-RC - RH, -RC - RH, -RC + RH, RC + RH),      # ring west
    (CORE, -BLVD_HALF, HALF, BLVD_HALF),          # boulevard east (Financial District)
    (SHORE, -BLVD_HALF, -CORE, BLVD_HALF),        # boulevard west (to the beach)
    (-BLVD_HALF, -HALF, BLVD_HALF, -CORE),        # avenue south (Transit Square, Landly Avenue)
    (-5.5, RC + RH, 5.5, HALF),                   # Airport Road (north)
    (CROSS_X - 4.5, SOUTH_ST - 5, CROSS_X + 4.5, 140.0),   # Financial Street
    (-60.0, SOUTH_ST - 5, HALF, SOUTH_ST + 5),    # Transit Street
]

def in_core(x, z):
    return abs(x) < CORE and abs(z) < CORE

def is_water(x, z):
    return x < SHORE or (x < HARB and z < HARB)

def is_eroad(x, z):
    return any(r[0] <= x <= r[2] and r[1] <= z <= r[3] for r in EROADS)

def in_band(x, z):
    return -HALF <= z <= HALF and SHORE <= x <= HALF and not in_core(x, z) and not is_water(x, z)

def road_hits(x0, z0, x1, z1, pad=0.0):
    return any(not (r[2] + pad <= x0 or r[0] - pad >= x1 or r[3] + pad <= z0 or r[1] - pad >= z1) for r in EROADS)

TAKEN = []                     # footprints of district buildings (x0, z0, x1, z1) so dressing keeps clear
def take(x0, z0, x1, z1):
    TAKEN.append((min(x0, x1), min(z0, z1), max(x0, x1), max(z0, z1)))

def free(x, z, r=1.5):
    if not in_band(x, z) or is_eroad(x, z):
        return False
    if road_hits(x - r, z - r, x + r, z + r):
        return False
    return all(not (a - r < x < c + r and b - r < z < d + r) for (a, b, c, d) in TAKEN)

# ------------------------------------------------------------------ extra materials
mk("seawall", color=(0.2957, 0.2633, 0.214), tile=(3, 3), rough=0.95)
mk("beach_sand", color=(0.8481, 0.6739, 0.3672), tile=(4, 4), rough=1.0)
mk("boardwalk", color=(0.2633, 0.1193, 0.0397), tile=(2, 2), rough=0.85)
mk("deck_wood", color=(0.3931, 0.1873, 0.0732), tile=(2, 2), rough=0.8)
mk("sea", color=(0.0039, 0.0835, 0.214), rough=0.12, metal=0.0)   # deep Mediterranean blue (linear)
mk("bike_green", color=(0.20, 0.58, 0.32), rough=0.85)
mk("crosswalk", color=(0.95, 0.95, 0.92), rough=0.6)

# ------------------------------------------------------------------ ground
def build_ground_ext():
    for (x0, z0, x1, z1) in EROADS:
        B.flat(x0, z0, x1, z1, 0.0, M["asphalt"])
        B.col_box(((x0 + x1) / 2, -0.5, (z0 + z1) / 2), (x1 - x0, 1.0, z1 - z0))
    xs = sorted(set([SHORE, HARB, -CORE, CORE, HALF] + [r[0] for r in EROADS] + [r[2] for r in EROADS]))
    zs = sorted(set([-HALF, HARB, -CORE, CORE, HALF] + [r[1] for r in EROADS] + [r[3] for r in EROADS]))
    xs = [x for x in xs if SHORE <= x <= HALF]; zs = [z for z in zs if -HALF <= z <= HALF]
    for i in range(len(xs) - 1):
        for j in range(len(zs) - 1):
            x0, x1, z0, z1 = xs[i], xs[i + 1], zs[j], zs[j + 1]
            cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
            if not in_band(cx, cz) or is_eroad(cx, cz):
                continue
            B.flat(x0, z0, x1, z1, SW_H, M["sidewalk"])
            B.col_box((cx, SW_H / 2 - 0.5, cz), (x1 - x0, SW_H + 1.0, z1 - z0))
            for (edge, nb) in (((x0, z0, x0, z1), (x0 - 0.5, cz)), ((x1, z0, x1, z1), (x1 + 0.5, cz)),
                               ((x0, z0, x1, z0), (cx, z0 - 0.5)), ((x0, z1, x1, z1), (cx, z1 + 0.5))):
                ax, az, bx, bz = edge
                n = (nb[0] - cx, 0, nb[1] - cz)
                if is_eroad(*nb) or (in_core(*nb) and False):
                    B.poly([(ax, 0, az), (bx, 0, bz), (bx, SW_H, bz), (ax, SW_H, az)], M["curb"], outward=n)
                elif is_water(*nb):
                    B.poly([(ax, -1.2, az), (bx, -1.2, bz), (bx, SW_H, bz), (ax, SW_H, az)], M["seawall"], outward=n)
                    # quay edge kerb
                    if abs(ax - bx) < 0.01:
                        s = 1 if nb[0] < cx else -1
                        B.box((ax + s * 0.25, SW_H + 0.12, (az + bz) / 2), (0.5, 0.24, abs(bz - az)), M["stone"])
                    else:
                        s = 1 if nb[1] < cz else -1
                        B.box(((ax + bx) / 2, SW_H + 0.12, az + s * 0.25), (abs(bx - ax), 0.24, 0.5), M["stone"])
    # sea + harbour (water sits below the quay, the old waterfront water joins it in the south-west)
    B.flat(-1400, -1400, SHORE, 1400, -0.45, M["sea"])
    B.flat(SHORE, -1400, HARB, HARB, -0.45, M["sea"])
    # outer grass plain to the hills (north, south, east)
    for (x0, z0, x1, z1) in ((SHORE, HALF, 1000, 1000), (HARB, -1000, 1000, -HALF), (HALF, -HALF, 1000, HALF)):
        B.flat(x0, z0, x1, z1, 0.02, M["grass"])
    # invisible walls: outer edge and along the water
    W = 8.0
    for (c, s) in (((HALF + 0.5, W / 2, 0), (1, W, 2 * HALF)),
                   (((SHORE + HALF) / 2, W / 2, HALF + 0.5), (HALF - SHORE, W, 1)),
                   (((HARB + HALF) / 2, W / 2, -HALF - 0.5), (HALF - HARB, W, 1)),
                   ((SHORE - 0.5, W / 2, (HARB + HALF) / 2), (1, W, HALF - HARB)),
                   (((SHORE + HARB) / 2, W / 2, HARB - 0.5), (HARB - SHORE, W, 1)),
                   ((HARB - 0.5, W / 2, (-HALF + HARB) / 2), (1, W, HARB + HALF))):
        B.col_box(c, s)

def _crossings(r):
    """Intervals along road r (on its long axis) where other roads cross it."""
    x0, z0, x1, z1 = r
    along_x = (x1 - x0) >= (z1 - z0)
    out = []
    for o in EROADS + list(ROADS):
        if o is r or o == r:
            continue
        if along_x:
            if o[1] <= (z0 + z1) / 2 <= o[3] and not (o[2] < x0 or o[0] > x1) and (o[2] - o[0]) < (x1 - x0):
                out.append((o[0], o[2]))
        else:
            if o[0] <= (x0 + x1) / 2 <= o[2] and not (o[3] < z0 or o[1] > z1) and (o[3] - o[1]) < (z1 - z0):
                out.append((o[1], o[3]))
    return out

def _clear_of(t, ivs, pad=3.0):
    return all(not (a - pad < t < b + pad) for (a, b) in ivs)

def markings_ext():
    for r in EROADS:
        x0, z0, x1, z1 = r
        along_x = (x1 - x0) >= (z1 - z0)
        ivs = _crossings(r)
        if along_x:
            cz = (z0 + z1) / 2; hw = (z1 - z0) / 2; a, b = x0, x1
        else:
            cx = (x0 + x1) / 2; hw = (x1 - x0) / 2; a, b = z0, z1
        t = a + 1.0
        while t + 3.0 < b:
            if _clear_of(t + 1.5, ivs, 4.0):
                if hw > 6:      # 4-lane with median: dashes between the two lanes each way
                    offs = (-hw / 2 - 0.5, hw / 2 + 0.5)
                else:
                    offs = ()
                for o in offs:
                    if along_x:
                        B.flat(t, cz + o - 0.08, t + 3.0, cz + o + 0.08, 0.012, M["marking"])
                    else:
                        B.flat(cx + o - 0.08, t, cx + o + 0.08, t + 3.0, 0.012, M["marking"])
            t += 9.0
        if hw <= 6:             # two-lane roads: double yellow centre line
            segs = []
            s0 = a
            for (p, q) in sorted(ivs):
                if p - 4 > s0:
                    segs.append((s0, p - 4))
                s0 = max(s0, q + 4)
            if s0 < b:
                segs.append((s0, b))
            for (p, q) in segs:
                for o in (-0.18, 0.18):
                    if along_x:
                        B.flat(p, cz + o - 0.06, q, cz + o + 0.06, 0.012, M["marking_y"])
                    else:
                        B.flat(cx + o - 0.06, p, cx + o + 0.06, q, 0.012, M["marking_y"])
        # zebra crossings before each crossing
        for (p, q) in ivs:
            for edge in (p - 3.2, q + 3.2):
                if not (a < edge < b):
                    continue
                for k in range(int(hw * 2 / 1.0)):
                    o = -hw + 0.5 + k * 1.0
                    if along_x:
                        B.flat(edge - 1.6, cz + o - 0.25, edge + 1.6, cz + o + 0.25, 0.014, M["crosswalk"])
                    else:
                        B.flat(cx + o - 0.25, edge - 1.6, cx + o + 0.25, edge + 1.6, 0.014, M["crosswalk"])

def medians_ext():
    def median(x0, z0, x1, z1):
        B.box(((x0 + x1) / 2, 0.1, (z0 + z1) / 2), (x1 - x0, 0.2, z1 - z0), {"side": M["curb"], "top": M["grass"]})
        B.col_box(((x0 + x1) / 2, 0.1, (z0 + z1) / 2), (x1 - x0, 0.2, z1 - z0))
    for (a, b) in ((CORE, RC - RH - 6), (RC + RH + 6, CROSS_X - 4.5 - 6), (CROSS_X + 4.5 + 6, HALF)):
        median(a, -2, b, 2)
        x = a + 6
        while x < b - 4:
            palm(x, 0, base_y=0.2); x += 16
    for (a, b) in ((SHORE + 4, -RC - RH - 6), (-RC + RH + 6, -CORE)):
        median(a, -2, b, 2)
        x = a + 6
        while x < b - 4:
            palm(x, 0, base_y=0.2); x += 16
    for (a, b) in ((-HALF, SOUTH_ST - 5 - 6), (SOUTH_ST + 5 + 6, -RC - RH - 6), (-RC + RH + 6, -CORE)):
        median(-2, a, 2, b)
        z = a + 6
        while z < b - 4:
            palm(0, z, base_y=0.2); z += 16

def street_dress_ext():
    """Street lights both sides of every new road, traffic lights at crossings."""
    for r in EROADS:
        x0, z0, x1, z1 = r
        along_x = (x1 - x0) >= (z1 - z0)
        ivs = _crossings(r)
        a, b = (x0, x1) if along_x else (z0, z1)
        t = a + 8
        while t < b - 4:
            if _clear_of(t, ivs, 8.0):
                for s in (-1, 1):
                    if along_x:
                        px, pz = t, (z0 if s < 0 else z1) + s * 1.0
                        yaw = 90 if s < 0 else 270
                    else:
                        px, pz = (x0 if s < 0 else x1) + s * 1.0, t
                        yaw = 0 if s < 0 else 180
                    if in_band(px, pz) and not is_eroad(px, pz):
                        streetlight(px, pz, yaw + (180 if not along_x else 0))
            t += 26
    done = set()
    for r in EROADS:
        for (p, q) in _crossings(r):
            pass
    # traffic lights at the main crossings (corners)
    for (cx, cz) in ((RC, 0), (-RC, 0), (0, -RC), (0, SOUTH_ST), (CROSS_X, 0), (CROSS_X, SOUTH_ST), (0, RC)):
        for (sx, sz, yaw) in ((1, 1, 0), (-1, -1, 180), (1, -1, 90), (-1, 1, 270)):
            px, pz = cx + sx * 10.5, cz + sz * 10.5
            if in_band(px, pz) and not is_eroad(px, pz):
                traffic_light(px, pz, yaw)

def outer_scenery():
    for _ in range(260):
        a = X.uniform(0, 2 * math.pi); rr = X.uniform(HALF + 25, 470)
        x, z = math.cos(a) * rr, math.sin(a) * rr
        if x < SHORE + 10 or (x < HARB and z < HARB):
            continue
        if max(abs(x), abs(z)) < HALF + 15:
            continue
        round_tree(x, z, X.uniform(1.0, 1.7), base_y=0.02)

# ------------------------------------------------------------------ districts (added one by one)
DISTRICTS = []
def district(fn):
    DISTRICTS.append(fn)
    return fn

try:
    from expansion_districts import register as _register_districts
    _register_districts(globals())
except ImportError as e:
    print("no districts module yet:", e)

# ------------------------------------------------------------------ build
build_ground_ext()
markings_ext()
medians_ext()
for fn in DISTRICTS:
    print("district", fn.__name__)
    fn()
street_dress_ext()
outer_scenery()

col = bpy.data.collections.new("LandlyExpansion"); bpy.context.scene.collection.children.link(col)
objs = B.emit("Exp", col)
parked = build_parked(col)
print("objects", len(objs), "triangles", B.tris, "parked cars", len(parked))
os.makedirs(os.path.dirname(OUT) or ".", exist_ok=True)
# Two files (west half + parked cars / east half) keep each GLB small enough to push and to stream on phones.
def _chunk_x(o):
    try:
        return int(o.name.split("Collision_")[-1].split("_")[0]) if "Collision_" in o.name else int(o.name.split("_")[1])
    except (ValueError, IndexError):
        return -1
east = [o for o in objs if _chunk_x(o) >= 0]
west = [o for o in objs if _chunk_x(o) < 0] + list(parked)
OUT_EAST = OUT.replace(".glb", "_east.glb")
export_glb(OUT, west)
export_glb(OUT_EAST, east)
print("exported", OUT, os.path.getsize(OUT), OUT_EAST, os.path.getsize(OUT_EAST))
# 20 Dec 2026: with LANDLY_KIT_BUILDINGS=1 (default) the district apartment blocks, towers and Landly Avenue
# boutiques are not modelled in the GLB; the game builds them from the MegaKit (scripts/landly_megakit_city.gd).
import json
_pp = os.path.join(HERE, "..", "..", "data", "landly_expansion_plots.json")
json.dump({"source": "tools/city_builder/build_expansion.py", "plots": PLOTS}, open(_pp, "w"), indent=1)
print("plots", len(PLOTS), "->", _pp)
