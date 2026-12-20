"""Owner's photo batch 2 districts (Dec 2026), built into landly_expansion.glb by build_expansion.py.

register(g) receives build_expansion's globals (B, M, mk, palm, apartment, tower, villa, car, take, free,
SW_H, HALF, SHORE, HARB, RC, SOUTH_ST, CROSS_X ...) and adds one builder per photo to g["DISTRICTS"].
Coordinates: x = east, z = north (Godot), metres, y up.  Lots sit at SW_H.

Photo -> district (positions also in scripts/landly_places.gd):
  9  IMG-20261212-WA0032  Transit Square + DAILY MART crossing ...... avenue x=0 / Transit Street z=-205
  10 IMG-20261212-WA0033  Financial District + Central Plaza ........ boulevard east, x 165..270
  11 IMG-20261212-WA0034  Cliffside Estates + castle + yachts ........ west coast north, x -240..-165, z 62..266
  12 IMG-20261212-WA0035  Beachfront Boardwalk + Landly Marina ....... west coast, z -160..55
  13 IMG-20261212-WA0037  Landly City Casino & Hotel ................ x 165..268, z 70..150
  14 IMG-20261212-WA0038  Landly College Library Square ............. x -140..-12, z 168..266
  15 IMG-20261212-WA0039  Landly Avenue (luxury shopping) ........... Transit Street x 60..205
  16 IMG-20261212-WA0040  Landly International Airport + Cargo Port . x 12..268 z 168..268 / harbour
  17 IMG-20261212-WA0041  Landly City Police, Precinct 12 ........... x 222..268, z -150..-66
  18 IMG-20261212-WA0042  Landly City General Hospital .............. x 165..207, z -150..-66"""
import math, random

PARKED26 = []      # (x, y, z, yaw, kind, paint) 2026 cars, built with vehicles_2026 after the city mesh
Q = random.Random(1812)
PASTEL = ("facade_pink", "facade_yellow", "facade_blue", "facade_mint", "facade_coral", "facade_white")

def register(g):
    globals().update(g)
    _materials()
    for fn in (transit_square, landly_avenue, financial_district, casino_hotel, police_hq, general_hospital,
               college_library, airport, cargo_port, beachfront_marina, cliffside_estates):
        g["DISTRICTS"].append(fn)
    core_parked = g["build_parked"]
    def build_parked_all(collection):
        out = core_parked(collection)
        out += _build_parked26(collection)
        return out
    g["build_parked"] = build_parked_all

# ------------------------------------------------------------------ materials
def _lin(c):
    """Colours below are picked as on-screen (sRGB) colours; Blender/glTF want linear values."""
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c)

def mkc(key, color, **kw):
    mk(key, color=_lin(color), **kw)

def _materials():
    for f in ("pink", "yellow", "blue", "mint", "coral", "brick", "grey"):
        mk("facade_" + f, tex="facade_%s_albedo.png" % f, emit_tex="facade_%s_emission.png" % f, emit=1.2, tile=(14, 12.8), rough=0.75)
    for s in ("dailymart", "financial", "plaza", "landly_big", "casino", "hotel", "library", "police", "hospital",
              "emergency", "airport", "port", "marina", "avenue", "estates", "boardwalk",
              "brand0", "brand1", "brand2", "brand3", "brand4", "brand5"):
        mk("sign_" + s, tex="sign_%s_albedo.png" % s, emit_tex="sign_%s_emission.png" % s, emit=2.0, rough=0.5)
    mkc("neon_pink", (1.0, 0.2, 0.75), emit_color=(1.0, 0.18, 0.72), emit=5.0)
    mkc("neon_purple", (0.6, 0.2, 1.0), emit_color=(0.55, 0.2, 1.0), emit=4.5)
    mkc("neon_blue", (0.2, 0.45, 1.0), emit_color=(0.2, 0.45, 1.0), emit=4.5)
    mkc("red_cross", (0.85, 0.05, 0.08), emit_color=(1.0, 0.1, 0.1), emit=1.5)
    mkc("roof_tile", (0.70, 0.34, 0.22), tile=(2, 2), rough=0.85)
    mkc("roof_slate", (0.30, 0.33, 0.38), tile=(2, 2), rough=0.8)
    mkc("castle_stone", (0.68, 0.62, 0.52), tile=(3, 3), rough=0.95)
    mkc("cliff_rock", (0.62, 0.54, 0.44), tile=(6, 6), rough=1.0)
    mkc("hull_white", (0.95, 0.96, 0.97), rough=0.25, metal=0.2)
    mkc("hull_navy", (0.06, 0.12, 0.28), rough=0.35, metal=0.3)
    mkc("hull_red", (0.62, 0.10, 0.08), rough=0.5)
    mkc("teak", (0.62, 0.42, 0.24), tile=(2, 2), rough=0.7)
    mkc("sail", (0.97, 0.97, 0.95), double=True, rough=0.8)
    mkc("plane_white", (0.96, 0.97, 0.98), rough=0.3, metal=0.2)
    mkc("plane_blue", (0.08, 0.28, 0.62), rough=0.3, metal=0.3)
    mkc("runway", (0.16, 0.16, 0.17), tile=(8, 8), rough=0.9)
    mkc("helipad", (0.12, 0.40, 0.22), rough=0.8)
    mkc("crane_yellow", (0.95, 0.72, 0.08), rough=0.5, metal=0.4)
    mkc("crane_red", (0.80, 0.16, 0.10), rough=0.5, metal=0.4)
    for i, c in enumerate(((0.75, 0.18, 0.12), (0.12, 0.35, 0.65), (0.15, 0.55, 0.30), (0.90, 0.60, 0.10),
                           (0.55, 0.55, 0.58), (0.10, 0.45, 0.50), (0.85, 0.85, 0.82), (0.45, 0.20, 0.45))):
        mkc("container%d" % i, c, tile=(2.4, 2.6), rough=0.6, metal=0.4)
    mkc("flag_blue", (0.10, 0.25, 0.60), double=True)
    mkc("flag_gold", (0.95, 0.75, 0.25), double=True)
    mkc("lawn", (0.30, 0.56, 0.22), tile=(4, 4), rough=0.95)
    mkc("bike_red", (0.8, 0.1, 0.1), rough=0.4, metal=0.5)
    mkc("bike_blue", (0.1, 0.3, 0.8), rough=0.4, metal=0.5)
    mkc("parking", (0.20, 0.20, 0.21), tile=(6, 6), rough=0.9)
    mkc("pool", (0.10, 0.62, 0.80), rough=0.05, metal=0.1)

# ------------------------------------------------------------------ shared props
def car26(x, z, yaw, kind=None, paint=None, base_y=None):
    kind = kind or Q.choice(["ev_sedan", "ev_crossover", "supercar", "luxury_suv", "grand_coupe", "ev_sedan"])
    paint = paint or Q.choice(CAR_PAINTS)
    base_y = SW_H if base_y is None else base_y
    dims = {"ev_sedan": (4.75, 1.9, 1.44), "ev_crossover": (4.7, 1.96, 1.66), "supercar": (4.55, 2.02, 1.2),
            "luxury_suv": (4.9, 2.0, 2.0), "grand_coupe": (5.0, 1.95, 1.34), "police_suv": (4.7, 1.96, 1.8),
            "ambulance": (5.0, 1.98, 2.25)}[kind]
    L, W, H = dims
    B.col_box((0, H / 2 + 0.1, 0), (W, H - 0.2, L), xf=Xf((x, base_y, z), yaw))
    PARKED26.append((x, base_y, z, yaw, kind, paint))

def _build_parked26(collection):
    import vehicles_2026, vehicles_pro
    from mathutils import Vector
    out = []
    for i, (x, y, z, yaw, kind, paint) in enumerate(PARKED26):
        p = None if kind in ("police_suv", "ambulance") else paint
        body, wheels, _ = vehicles_2026.build(kind, collection, p)
        ob = vehicles_pro.join_parked(body, wheels, "Parked26_%02d_%s" % (i, kind))
        ob.location = Vector((x, -z, y))
        ob.rotation_euler = (0.0, 0.0, math.radians(yaw))
        out.append(ob)
    if len(out) > 1:
        out = [vehicles_pro.join(out, "ParkedCars2026")]
    return out

def bicycle(x, z, yaw, mat="bike_red"):
    xf = Xf((x, SW_H, z), yaw)
    for dz in (-0.55, 0.55):
        B.cyl((0, 0.35, dz), 0.34, 0.04, M["tire"], 10, xf=Xf(xf.pt((0.02, 0.35, dz)), yaw + 90)) if False else None
        B.box((0, 0.35, dz), (0.04, 0.66, 0.66), M["tire"], xf=xf)
    B.box((0, 0.62, 0), (0.05, 0.05, 1.0), M[mat], xf=xf)
    B.box((0, 0.82, -0.25), (0.05, 0.4, 0.05), M[mat], xf=xf)
    B.box((0, 0.98, -0.25), (0.22, 0.05, 0.25), M["dark"], xf=xf)
    B.box((0, 1.0, 0.45), (0.5, 0.04, 0.04), M["metal"], xf=xf)

def bike_rack(x, z, n=5, yaw=0):
    xf = Xf((x, SW_H, z), yaw)
    for k in range(n):
        p = xf.pt((-n * 0.4 + k * 0.8, 0, 0))
        bicycle(p[0], p[2], yaw + 90, "bike_red" if k % 2 else "bike_blue")

def flagpole(x, z, mat="flag_blue", h=10):
    B.cyl((x, SW_H, z), 0.1, h, M["metal"], 6, r_top=0.06)
    B.card([(x, SW_H + h - 2.2, z), (x + 2.6, SW_H + h - 2.2, z), (x + 2.6, SW_H + h - 0.4, z), (x, SW_H + h - 0.4, z)], M[mat])
    B.col_box((x, SW_H + 1.5, z), (0.3, 3, 0.3))

def pitched_roof(x0, z0, x1, z1, y, h, mat="roof_tile", ridge_x=True):
    """Gable roof on a box top (ridge along x when ridge_x)."""
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    if ridge_x:
        a = [(x0 - 0.3, y, z0 - 0.4), (x1 + 0.3, y, z0 - 0.4), (x1 + 0.3, y + h, cz), (x0 - 0.3, y + h, cz)]
        b = [(x1 + 0.3, y, z1 + 0.4), (x0 - 0.3, y, z1 + 0.4), (x0 - 0.3, y + h, cz), (x1 + 0.3, y + h, cz)]
        B.poly(a, M[mat], outward=(0, 1, -1)); B.poly(b, M[mat], outward=(0, 1, 1))
        B.poly([(x0, y, z0), (x0, y, z1), (x0, y + h, cz)], M["white"], outward=(-1, 0, 0))
        B.poly([(x1, y, z1), (x1, y, z0), (x1, y + h, cz)], M["white"], outward=(1, 0, 0))
    else:
        a = [(x0 - 0.4, y, z1 + 0.3), (x0 - 0.4, y, z0 - 0.3), (cx, y + h, z0 - 0.3), (cx, y + h, z1 + 0.3)]
        b = [(x1 + 0.4, y, z0 - 0.3), (x1 + 0.4, y, z1 + 0.3), (cx, y + h, z1 + 0.3), (cx, y + h, z0 - 0.3)]
        B.poly(a, M[mat], outward=(-1, 1, 0)); B.poly(b, M[mat], outward=(1, 1, 0))
        B.poly([(x0, y, z0), (x1, y, z0), (cx, y + h, z0)], M["white"], outward=(0, 0, -1))
        B.poly([(x1, y, z1), (x0, y, z1), (cx, y + h, z1)], M["white"], outward=(0, 0, 1))

def block(x0, z0, x1, z1, floors, facade, shops=None, balconies=("front", "back"), garden=True):
    apartment(x0, z0, x1, z1, floors, facade, balconies, shops, garden)
    take(x0 - 1.5, z0 - 1.5, x1 + 1.5, z1 + 1.5)

def column_row(x0, x1, z, y0, h, n, r=0.45, mat="white", along_x=True):
    for k in range(n):
        t = k / max(1, n - 1)
        if along_x:
            B.cyl((x0 + (x1 - x0) * t, y0, z), r, h, M[mat], 10)
        else:
            B.cyl((z, y0, x0 + (x1 - x0) * t), r, h, M[mat], 10)

def canopy(x0, z0, x1, z1, y, mat="white", under="lamp", posts=True):
    B.box(((x0 + x1) / 2, y, (z0 + z1) / 2), (x1 - x0, 0.35, z1 - z0), {"side": M[mat], "top": M[mat], "bottom": M[under]})
    if posts:
        for (px, pz) in ((x0 + 0.4, z0 + 0.4), (x1 - 0.4, z0 + 0.4), (x0 + 0.4, z1 - 0.4), (x1 - 0.4, z1 - 0.4)):
            B.cyl((px, SW_H, pz), 0.18, y - SW_H, M["metal"], 8)
            B.col_box((px, SW_H + 1.5, pz), (0.4, 3, 0.4))

def plaza(x0, z0, x1, z1, mat="plaza"):
    B.flat(x0, z0, x1, z1, SW_H + 0.01, M[mat])

def palm_row(x0, z0, x1, z1, n, h=None):
    for k in range(n):
        t = k / max(1, n - 1)
        palm(x0 + (x1 - x0) * t, z0 + (z1 - z0) * t, h)

# ------------------------------------------------------------------ 9  Transit Square + DAILY MART
def transit_square():
    # four corner blocks around the avenue (x=0) / Transit Street (z=-205) crossing, shops at street level
    block(12, -196, 44, -168, 7, "facade_cream", ["left", "back"], ("front", "right"))
    # DAILY MART: red band, big sign on the corner facing the avenue and Transit Street, glass doors
    B.box((11.8, SW_H + 5.1, -182), (0.25, 1.2, 28), M["dailymart_red"] if "dailymart_red" in M else M["awning_red"])
    sign_facing(M["sign_dailymart"], (11.6, SW_H + 5.3, -182), 12, 2.4, (-1, 0))
    sign_facing(M["sign_dailymart"], (28, SW_H + 5.3, -196.4), 12, 2.4, (0, -1))
    for z in (-190, -184, -178, -172):
        cafe_set(8.5, z) if False else None
    for k in range(6):   # produce stands outside the mart
        B.box((10.2, SW_H + 0.5, -192 + k * 2.2), (1.2, 1.0, 1.8), {"side": M["wood"], "top": M["awning_cream"]})
        B.col_box((10.2, SW_H + 0.5, -192 + k * 2.2), (1.2, 1.0, 1.8))
    block(-44, -196, -12, -168, 8, "facade_sand", ["right", "back"], ("front", "left"))
    block(12, -240, 40, -214, 6, "facade_white", ["left", "front"], ("back", "right"))
    block(-40, -240, -12, -214, 9, "facade_terracotta", ["right", "front"], ("back", "left"))
    block(14, -266, 44, -248, 5, "facade_mint", ["left"], ("front", "back"))
    block(-44, -266, -14, -248, 6, "facade_cream", ["right"], ("front", "back"))
    block(48, -196, 56, -168, 5, "facade_yellow", ["back"], ("right",))
    # bus shelters, bikes, palms, kiosks
    bus_stop(10.6, -222, 90); bus_stop(-10.6, -188, -90)
    bike_rack(-10.5, -226, 6, 0); bike_rack(10.5, -160 - 4, 5, 0) if False else bike_rack(30, -198.2, 6, 0)
    for z in (-172, -230, -258):
        palm(-10.4, z); palm(10.4, z)
    for (x, z) in ((10.0, -199), (-10.0, -199), (10.0, -211), (-10.0, -211)):
        planter(x, z, 1.2)
    for (x, z) in ((-30, -199), (-20, -199), (24, -211), (34, -211)):
        bench(x, z, 0 if z > -205 else 180)
    # parked EVs along the avenue
    for k, z in enumerate((-176, -184, -228, -236, -256)):
        car26(-11.4 if k % 2 else 11.4, z, 0, None)

# ------------------------------------------------------------------ 15  Landly Avenue (luxury shopping)
def boutique(x0, x1, zn, zs, floors, facade, brand, face):
    """Elegant 3-5 storey shop building: tall shopfront, stone pilasters, iron balconies, cornice, brand sign."""
    z0, z1 = min(zn, zs), max(zn, zs)
    w, d = x1 - x0, z1 - z0
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    H = 5.2 + (floors - 1) * 3.4
    B.col_box((cx, SW_H + H / 2, cz), (w, H, d))
    zf = z1 if face == "front" else z0; sg = 1 if face == "front" else -1
    if KIT_BUILDINGS:
        # 20 Dec 2026: body, shopfront, pilasters and balconies come from the MegaKit at runtime
        # (scripts/landly_megakit_city.gd); the brand sign + gold board stay in the GLB.
        PLOTS.append({"kind": "boutique", "x0": x0, "z0": z0, "x1": x1, "z1": z1, "floors": floors,
                      "floor_h": H / floors, "facade": facade, "shops": [face], "door_face": face,
                      "district": "landly_avenue"})
        sign_facing(M[brand], (cx, SW_H + 5.6 if floors > 1 else SW_H + 4.6, zf + sg * 0.62), min(6, w - 2), 1.5, (0, sg))
        B.box((cx, SW_H + 5.6, zf + sg * 0.58), (min(6, w - 2) + 0.3, 1.7, 0.04), M["gold"])
        take(x0 - 1, z0 - 1, x1 + 1, z1 + 1)
        return
    B.box((cx, SW_H + H / 2, cz), (w, H, d), {"side": M[facade], "top": M["roof"]}, v_base=SW_H)
    B.box((cx, SW_H + 2.6, zf + sg * 0.06), (w - 1.2, 4.6, 0.1), M["shopfront"], faces=(face,))
    B.box((cx, SW_H + 5.0, zf + sg * 0.2), (w + 0.2, 0.5, 0.4), M["cornice"])
    for px in (x0 + 0.3, x1 - 0.3):
        B.box((px, SW_H + H / 2, zf + sg * 0.2), (0.6, H, 0.4), M["stone"])
    for f in range(1, floors):
        y = SW_H + 5.2 + (f - 1) * 3.4
        B.box((cx, y, zf + sg * 0.6), (w - 2, 0.15, 1.2), M["stone"])
        B.box((cx, y + 0.55, zf + sg * 1.18), (w - 2, 0.9, 0.05), M["metal_dark"])
    B.box((cx, SW_H + H + 0.3, cz), (w + 0.6, 0.6, d + 0.6), M["cornice"])
    sign_facing(M[brand], (cx, SW_H + 5.6 if floors > 1 else SW_H + 4.6, zf + sg * 0.42), min(6, w - 2), 1.5, (0, sg))
    B.box((cx, SW_H + 5.6, zf + sg * 0.38), (min(6, w - 2) + 0.3, 1.7, 0.04), M["gold"])
    take(x0 - 1, z0 - 1, x1 + 1, z1 + 1)

def landly_avenue():
    brands = ["sign_brand%d" % i for i in range(6)]
    facades = ["facade_cream", "facade_sand", "facade_white", "facade_cream", "facade_terracotta"]
    x = 62.0; k = 0
    while x < 200:
        w = Q.choice((14.0, 16.0, 18.0))
        x1 = min(x + w, 205.0)
        if x1 - x < 10:
            break
        boutique(x, x1, -195.5, -171, Q.choice((3, 4, 4, 5)), facades[k % 5], brands[k % 6], "back")
        boutique(x, x1, -214.5, -239, Q.choice((3, 4, 5)), facades[(k + 2) % 5], brands[(k + 3) % 6], "front")
        x = x1 + 2.0; k += 1
    # gateway sign + palms + lamps + parked luxury cars
    for s in (-1, 1):
        B.box((61, SW_H + 4, -205 + s * 7.2), (0.8, 8, 0.8), M["stone"])
        B.col_box((61, SW_H + 4, -205 + s * 7.2), (0.8, 8, 0.8))
    B.box((61, SW_H + 8.3, -205), (1.0, 1.2, 15.2), M["stone"])
    sign_facing(M["sign_avenue"], (60.45, SW_H + 8.3, -205), 9, 1.1, (-1, 0))
    sign_facing(M["sign_avenue"], (61.55, SW_H + 8.3, -205), 9, 1.1, (1, 0))
    for xx in range(66, 204, 12):
        palm(xx, -198.2, 9); palm(xx + 6, -211.8, 9)
    for k, xx in enumerate(range(70, 200, 16)):
        car26(xx + 3, -201.4 if k % 2 else -208.6, 90 if k % 2 else -90, Q.choice(["supercar", "grand_coupe", "luxury_suv"]), base_y=0.0)

# ------------------------------------------------------------------ 10  Financial District + Central Plaza
def financial_district():
    tower(186, 36, 18, 18, 30, "glass_blue")
    tower(244, 42, 22, 20, 38, "glass_teal")
    tower(186, -36, 18, 18, 26, "glass_gold")
    tower(186, 82 - 30, 1, 1, 1) if False else None
    for (cx, cz, w, d) in ((186, 36, 22, 22), (244, 42, 26, 24), (186, -36, 22, 22)):
        take(cx - w / 2 - 2, cz - d / 2 - 2, cx + w / 2 + 2, cz + d / 2 + 2)
    # Central Plaza (south-east of the crossing): paving, fountain, benches, LANDLY CITY sign frame, trees
    plaza(222, -62, 268, -12)
    fountain(245, -36, 5.0)
    for (x, z) in ((228, -20), (262, -20), (228, -56), (262, -56)):
        round_tree(x, z, 1.1)
    for (x, z, yaw) in ((236, -28, 0), (254, -28, 0), (236, -44, 180), (254, -44, 180)):
        bench(x, z, yaw)
    # big illuminated LANDLY CITY sign on twin masts (as in the photo, over the plaza)
    for s in (-1, 1):
        B.box((245 + s * 9, SW_H + 7, -14), (0.6, 14, 0.6), M["metal_dark"])
        B.col_box((245 + s * 9, SW_H + 7, -14), (0.6, 14, 0.6))
    B.box((245, SW_H + 12.5, -14), (19, 3.4, 0.5), M["metal_dark"])
    sign_facing(M["sign_landly_big"], (245, SW_H + 12.5, -13.7), 17, 3.0, (0, 1))
    sign_facing(M["sign_landly_big"], (245, SW_H + 12.5, -14.3), 17, 3.0, (0, -1))
    take(220, -64, 270, -10)
    # street name signs
    for (x, z, mat, n) in ((209, 10, "sign_financial", (-1, 0)), (221, -10, "sign_plaza", (1, 0))):
        B.cyl((x, SW_H, z), 0.08, 3.6, M["pole"], 6)
        sign_facing(M[mat], (x + n[0] * 0.06, SW_H + 3.3, z), 3.6, 0.6, n)
    # office block between towers + executive cars
    block(222, 14, 238, 30, 10, "facade_grey", ["front"], ("right",), False) if False else None
    for k, x in enumerate((176, 184, 192, 236, 244, 252)):
        car26(x, 11.0 if k < 3 else -11.0, 90 if k < 3 else -90, Q.choice(["grand_coupe", "luxury_suv", "ev_sedan"]), base_y=0.0) if False else None

# ------------------------------------------------------------------ 13  Casino & Hotel
def casino_hotel():
    # CASINO: wide neon podium + gold hotel tower, entrance canopy facing Financial Street (x=215)
    x0, x1, z0, z1 = 168.0, 206.0, 72.0, 146.0
    B.box(((x0 + x1) / 2, SW_H + 6, (z0 + z1) / 2), (x1 - x0, 12, z1 - z0), {"side": M["dark"], "top": M["roof"]})
    B.col_box(((x0 + x1) / 2, SW_H + 6, (z0 + z1) / 2), (x1 - x0, 12, z1 - z0))
    for y in (3.0, 6.0, 9.0, 11.6):   # neon bands
        B.box((x1 + 0.08, SW_H + y, (z0 + z1) / 2), (0.1, 0.18, z1 - z0), M["neon_pink" if y != 6.0 else "neon_purple"])
        B.box(((x0 + x1) / 2, SW_H + y, z0 - 0.08), (x1 - x0, 0.18, 0.1), M["neon_pink" if y != 6.0 else "neon_purple"])
    B.box((x1 + 0.06, SW_H + 2.4, 109), (0.1, 4.4, 30), M["shopfront"], faces=("right",))
    sign_facing(M["sign_casino"], (x1 + 0.15, SW_H + 9.6, 109), 22, 5.5, (1, 0))
    sign_facing(M["sign_casino"], ((x0 + x1) / 2, SW_H + 9.0, z0 - 0.15), 20, 5.0, (0, -1))
    canopy(x1 + 0.2, 98, x1 + 6.2, 120, SW_H + 4.6, "gold", "neon_gold")
    tower(187, 116, 20, 18, 30, "glass_gold")
    # HOTEL: east of Financial Street, blue glass + HOTEL crown sign
    tower(245, 108, 20, 20, 34, "glass_blue")
    for n in ((0, -1), (-1, 0)):
        sign_facing(M["sign_hotel"], (245 + n[0] * 10.2, SW_H + 34 * 3.6 - 6, 108 + n[1] * 10.2), 9, 2.8, n)
    canopy(222, 100, 232, 116, SW_H + 4.2, "white", "neon_blue")
    take(166, 70, 208, 148); take(221, 94, 269, 122)
    # luxury cars at the casino door and valet line
    for k, z in enumerate((100, 106, 112, 118)):
        car26(209.8, z, 0, ["supercar", "grand_coupe", "luxury_suv", "supercar"][k], base_y=0.0)
    for k, z in enumerate((126, 132, 138)):
        car26(203, z, 90, ["supercar", "grand_coupe", "ev_sedan"][k])
    palm_row(209.2, 76, 209.2, 94, 3, 10)
    palm_row(209.2, 124, 209.2, 146, 3, 10)

# ------------------------------------------------------------------ 17  Police Precinct 12
def police_hq():
    x0, x1, z0, z1 = 230.0, 266.0, -134.0, -92.0
    apartment(x0, z0, x1, z1, 4, "facade_brick", (), None, False)
    # stone portico with columns + steps facing Financial Street (west)
    B.box((x0 - 3, SW_H + 0.3, (z0 + z1) / 2), (6, 0.6, 16), M["stone"])
    B.col_box((x0 - 3, SW_H + 0.3, (z0 + z1) / 2), (6, 0.6, 16))
    for k in range(5):
        B.cyl((x0 - 4.5, SW_H + 0.6, -121 + k * 3.5), 0.45, 8.0, M["white"], 12)
        B.col_box((x0 - 4.5, SW_H + 4, -121 + k * 3.5), (0.9, 8, 0.9))
    B.box((x0 - 3, SW_H + 9.0, (z0 + z1) / 2), (6.6, 1.4, 17), M["white"])
    sign_facing(M["sign_police"], (x0 - 6.35, SW_H + 9.0, (z0 + z1) / 2), 14, 1.3, (-1, 0))
    sign_facing(M["sign_police"], (x0 - 0.1, SW_H + 12.2, (z0 + z1) / 2 + 12), 9, 2.2, (-1, 0))
    B.box((x0 - 0.05, SW_H + 2.2, (z0 + z1) / 2), (0.1, 3.6, 4.0), M["glass_blue"])
    for s in (-1, 1):
        B.box((x0 - 0.15, SW_H + 3.0, (z0 + z1) / 2 + s * 3), (0.3, 0.4, 0.4), M["neon_blue"])
    flagpole(x0 - 9, -116, "flag_blue", 12); flagpole(x0 - 9, -110, "flag_gold", 12)
    take(x0 - 10, z0 - 1, x1 + 1, z1 + 1)
    # parking lot with police SUVs + motorcycles
    B.flat(224, -150, 266, -138, SW_H + 0.01, M["parking"])
    for k in range(6):
        B.box((228 + k * 6.5, SW_H + 0.02, -144), (0.15, 0.01, 5.5), M["marking"])
        car26(231 + k * 6.5, -144, 0, "police_suv")
    for k in range(4):
        x = 226 + k * 1.4
        B.box((x, SW_H + 0.55, -88), (0.35, 0.7, 2.0), {"side": M["police_white"] if "police_white" in M else M["white"], "top": M["dark"]})
        B.box((x, SW_H + 0.35, -88.9), (0.1, 0.66, 0.66), M["tire"]); B.box((x, SW_H + 0.35, -87.1), (0.1, 0.66, 0.66), M["tire"])
        B.box((x, SW_H + 1.0, -87.4), (0.6, 0.06, 0.06), M["metal"])
        B.box((x, SW_H + 1.15, -87.2), (0.3, 0.12, 0.08), M["neon_blue"])
    take(222, -152, 268, -136)

# ------------------------------------------------------------------ 18  General Hospital
def general_hospital():
    apartment(168, -142, 204, -104, 8, "facade_white", ("back",), None, False)
    apartment(168, -100, 190, -70, 5, "facade_grey", ("left",), None, False)
    take(166, -144, 206, -68)
    y = SW_H + 8 * 3.2
    # rooftop helipad (green deck, white circle + H), lights
    B.box((186, y + 1.2, -123), (16, 0.4, 16), {"side": M["metal_dark"], "top": M["helipad"]})
    for k in range(24):
        a = 2 * math.pi * k / 24
        B.box((186 + 6 * math.cos(a), y + 1.42, -123 + 6 * math.sin(a)), (0.9, 0.04, 0.3), M["marking"], xf=ID)
    B.box((184.2, y + 1.43, -123), (0.6, 0.04, 5), M["marking"]); B.box((187.8, y + 1.43, -123), (0.6, 0.04, 5), M["marking"])
    B.box((186, y + 1.43, -123), (3.6, 0.04, 0.6), M["marking"])
    for (dx, dz) in ((-8, -8), (8, -8), (-8, 8), (8, 8)):
        B.sphere((186 + dx, y + 1.6, -123 + dz), 0.2, M["neon_green"], 2, 5)
    B.col_box((186, y + 1.2, -123), (16, 0.4, 16))
    # red crosses + signs on the facade facing Financial Street (east)
    sign_facing(M["sign_hospital"], (204.15, SW_H + 22.5, -123), 26, 1.8, (1, 0))
    for zz in (-136, -110):
        B.box((204.12, SW_H + 17, zz), (0.1, 3.6, 1.2), M["red_cross"]); B.box((204.12, SW_H + 17, zz), (0.1, 1.2, 3.6), M["red_cross"])
    # emergency bay canopy + ambulances
    canopy(190.2, -98, 204, -80, SW_H + 4.5, "white", "lamp")
    sign_facing(M["sign_emergency"], (204.05, SW_H + 5.2, -89), 9, 1.2, (1, 0))
    sign_facing(M["sign_emergency"], (197, SW_H + 5.2, -79.9), 9, 1.2, (0, 1))
    for k, z in enumerate((-95, -89, -83)):
        car26(197, z, 90, "ambulance")
    for k in range(5):
        car26(172 + k * 4.0, -66.5 + 0.0, 0, None) if False else None
    B.box((204.06, SW_H + 2.2, -123), (0.1, 3.6, 8), M["glass_teal"])

# ------------------------------------------------------------------ 14  College Library Square
def college_library():
    # library: classical hall + columns + dome at the north end of the square
    x0, x1, z0, z1 = -104.0, -36.0, 238.0, 262.0
    B.box(((x0 + x1) / 2, SW_H + 7, (z0 + z1) / 2), (x1 - x0, 14, z1 - z0), {"side": M["stone"], "top": M["roof"]})
    B.col_box(((x0 + x1) / 2, SW_H + 7, (z0 + z1) / 2), (x1 - x0, 14, z1 - z0))
    for k in range(10):   # tall windows
        B.box((x0 + 4 + k * 6.6, SW_H + 6.5, z0 - 0.06), (2.6, 7, 0.1), M["glass_blue"])
    B.box(((x0 + x1) / 2, SW_H + 0.5, z0 - 3.5), (34, 1.0, 7), M["stone"])
    B.col_box(((x0 + x1) / 2, SW_H + 0.5, z0 - 3.5), (34, 1.0, 7))
    column_row(-84, -56, z0 - 5.5, SW_H + 1.0, 11, 8, 0.6, "white")
    for k in range(8):
        B.col_box((-84 + k * 4, SW_H + 6, z0 - 5.5), (1.2, 10, 1.2))
    B.box((-70, SW_H + 12.6, z0 - 4.5), (32, 1.6, 9), M["white"])
    B.poly([(-86, SW_H + 13.4, z0 - 9), (-54, SW_H + 13.4, z0 - 9), (-70, SW_H + 18, z0 - 9)], M["white"], outward=(0, 0, -1))
    sign_facing(M["sign_library"], (-70, SW_H + 12.6, z0 - 9.06), 22, 1.4, (0, -1))
    B.cyl((-70, SW_H + 14, 250), 9, 3, M["white"], 20)
    B.sphere((-70, SW_H + 17, 250), 8.5, M["roof_slate"], 6, 20, sy=0.8)
    B.cyl((-70, SW_H + 23.6, 250), 0.9, 3, M["white"], 10)
    take(x0 - 1, z0 - 10, x1 + 1, z1 + 1)
    # square: paving, lawns, central fountain, trees, benches, bike racks
    plaza(-110, 170, -16, 228)
    fountain(-70, 202, 6.0)
    B.flat(-104, 178, -82, 196, SW_H + 0.03, M["lawn"]); B.flat(-58, 178, -36, 196, SW_H + 0.03, M["lawn"])
    B.flat(-104, 208, -82, 224, SW_H + 0.03, M["lawn"]); B.flat(-58, 208, -36, 224, SW_H + 0.03, M["lawn"])
    for (x, z) in ((-100, 182), (-86, 192), (-54, 182), (-40, 192), (-100, 220), (-40, 220)):
        round_tree(x, z, 1.2)
    for (x, z, yaw) in ((-78, 196, 0), (-62, 196, 0), (-78, 208, 180), (-62, 208, 180)):
        bench(x, z, yaw)
    bike_rack(-90, 230, 8, 0); bike_rack(-50, 230, 8, 0)
    # cafés + student housing on both sides of the square
    block(-138, 170, -116, 230, 5, "facade_terracotta", ["right"], ("left",))
    block(-14, 170, 0, 230, 4, "facade_cream", ["left"], ("right",)) if False else block(-12.5, 172, -8.5, 176, 1, "facade_cream") if False else None
    for z in (176, 188, 200, 212, 224):
        cafe_set(-112, z)
    block(-138, 236, -112, 262, 6, "facade_sand", ["right"], ("front", "back"))
    block(-30, 236, -12, 262, 5, "facade_cream", ["left"], ("front", "back"))
    for z in (174, 186, 198, 210, 222):
        cafe_set(-20, z)
    take(-112, 168, -14, 230)

# ------------------------------------------------------------------ 16  Airport terminal (+ planes)
def jet(x, z, yaw, s=1.0, livery="plane_blue"):
    xf = Xf((x, SW_H, z), yaw, s)
    rings = [((0, 3.2, -16), 0.3), ((0, 3.2, -14), 1.6), ((0, 3.2, 10), 2.0), ((0, 3.3, 14), 1.4), ((0, 3.5, 16), 0.2)]
    rings = [((c[0], c[1], c[2]), r) for (c, r) in rings]
    for i in range(len(rings) - 1):
        (c0, r0), (c1, r1) = rings[i], rings[i + 1]
        # fuselage along z: build as vertical tubes rotated -> use boxes instead for robustness
    B.box((0, 3.2, 0), (3.8, 3.8, 28), {"side": M["plane_white"], "top": M["plane_white"], "bottom": M["plane_white"]}, xf=xf)
    B.box((0, 3.2, 15), (2.6, 2.8, 2.4), M["plane_white"], xf=xf)
    B.box((0, 3.6, 16.6), (1.8, 1.0, 0.8), M["car_glass"], xf=xf)
    B.box((0, 2.3, 0), (3.85, 0.8, 28.05), M[livery], xf=xf)
    B.box((0, 3.6, 0), (3.85, 0.5, 26), M["car_glass"], xf=xf, faces=("left", "right"))
    B.poly([xf.pt((1.9, 2.6, 4)), xf.pt((17, 2.9, -4)), xf.pt((17, 2.9, -6.5)), xf.pt((1.9, 2.6, -3))], M["plane_white"], outward=xf.dir((0, 1, 0)))
    B.poly([xf.pt((-1.9, 2.6, -3)), xf.pt((-17, 2.9, -6.5)), xf.pt((-17, 2.9, -4)), xf.pt((-1.9, 2.6, 4))], M["plane_white"], outward=xf.dir((0, 1, 0)))
    B.poly([xf.pt((1.9, 2.6, 4)), xf.pt((1.9, 2.6, -3)), xf.pt((17, 2.9, -6.5)), xf.pt((17, 2.9, -4))], M["plane_white"], outward=xf.dir((0, -1, 0)))
    B.poly([xf.pt((-1.9, 2.6, -3)), xf.pt((-1.9, 2.6, 4)), xf.pt((-17, 2.9, -4)), xf.pt((-17, 2.9, -6.5))], M["plane_white"], outward=xf.dir((0, -1, 0)))
    for sx in (-7, 7):
        B.box((sx, 1.9, 0), (2.0, 2.0, 4.2), {"side": M["metal"], "top": M["metal"], "bottom": M["metal"]}, xf=xf)
        B.box((sx, 1.9, 2.12), (1.6, 1.6, 0.05), M["dark"], xf=xf)
    B.poly([xf.pt((0, 5.0, -10)), xf.pt((0, 5.0, -15)), xf.pt((0, 11, -16.5)), xf.pt((0, 11, -13.5))], M[livery], outward=xf.dir((1, 0, 0)))
    B.poly([xf.pt((0, 5.0, -15)), xf.pt((0, 5.0, -10)), xf.pt((0, 11, -13.5)), xf.pt((0, 11, -16.5))], M[livery], outward=xf.dir((-1, 0, 0)))
    B.box((0, 4.8, -14.5), (12, 0.25, 3), M["plane_white"], xf=xf)
    for (gx, gz) in ((0, 12), (-2.5, -1), (2.5, -1)):
        B.cyl(xf.pt((gx, 0, gz)), 0.12, 1.4, M["metal"], 6)
        B.box((gx, 0.5, gz), (0.8, 1.0, 1.0), M["tire"], xf=xf)
    B.col_box((0, 3.0, 0), (4, 4, 30), xf=xf)

def airport():
    # terminal: long glass hall with a wave roof (stepped), control tower, gates, parking, taxi rank
    x0, x1, z0, z1 = 30.0, 160.0, 186.0, 214.0
    B.box(((x0 + x1) / 2, SW_H + 7, (z0 + z1) / 2), (x1 - x0, 14, z1 - z0), {"side": M["glass_teal"], "top": M["roof"]}, v_base=SW_H)
    B.col_box(((x0 + x1) / 2, SW_H + 7, (z0 + z1) / 2), (x1 - x0, 14, z1 - z0))
    for k in range(14):   # wave roof segments + fins
        xa = x0 - 2 + k * (x1 - x0 + 4) / 14
        h = 15.0 + 2.2 * math.sin(k / 13 * math.pi)
        B.box((xa + 4.8, SW_H + h, (z0 + z1) / 2), ((x1 - x0 + 4) / 14 + 0.05, 0.8, z1 - z0 + 8), {"side": M["white"], "top": M["white"], "bottom": M["lamp"]})
        B.box((xa, SW_H + 7, z0 - 0.2), (0.4, 14, 0.4), M["mullion"])
    sign_facing(M["sign_airport"], ((x0 + x1) / 2, SW_H + 11.5, z0 - 0.45), 44, 2.4, (0, -1))
    canopy(x0 + 10, z0 - 10, x1 - 10, z0 - 0.3, SW_H + 6, "white", "lamp", posts=False)
    for k in range(9):
        B.cyl((x0 + 12 + k * 13.5, SW_H, z0 - 9), 0.3, 6, M["metal"], 8)
        B.col_box((x0 + 12 + k * 13.5, SW_H + 1.5, z0 - 9), (0.6, 3, 0.6))
    for gx in (48, 95, 142):   # jet bridges
        B.box((gx, SW_H + 5, z1 + 6), (3.2, 3.0, 12), {"side": M["metal"], "top": M["roof"]})
        B.box((gx, SW_H + 2, z1 + 11.5), (0.8, 4, 0.8), M["metal_dark"])
    # control tower
    B.cyl((176, SW_H, 200), 3.0, 34, M["white"], 14)
    B.cyl((176, SW_H + 34, 200), 6.0, 6, M["glass_teal"], 14)
    B.cyl((176, SW_H + 40, 200), 6.5, 1.0, M["white"], 14)
    B.cyl((176, SW_H + 41, 200), 0.2, 6, M["metal"], 6)
    B.sphere((176, SW_H + 47.2, 200), 0.35, M["neon_red"], 3, 6)
    B.col_box((176, SW_H + 17, 200), (6, 34, 6))
    take(x0 - 2, z0 - 12, x1 + 2, z1 + 14); take(168, 192, 184, 208)
    # apron + taxiway + runway, parked jets at the gates
    B.flat(20, 216, 266, 240, SW_H + 0.01, M["concrete"])
    B.flat(20, 244, 266, 264, SW_H + 0.012, M["runway"])
    for k in range(24):
        B.box((28 + k * 10, SW_H + 0.025, 254), (5.0, 0.01, 0.4), M["marking"])
    for xx in (24, 262):
        for k in range(6):
            B.box((xx, SW_H + 0.025, 246.5 + k * 3), (3.0, 0.01, 1.2), M["marking"])
    for k in range(30):
        B.sphere((22 + k * 8.2, SW_H + 0.1, 243.5), 0.14, M["neon_gold"], 2, 4)
        B.sphere((22 + k * 8.2, SW_H + 0.1, 264.5), 0.14, M["neon_gold"], 2, 4)
    for (gx, liv) in ((48, "plane_blue"), (95, "crane_red"), (142, "plane_blue")):
        jet(gx, 230, 180, 0.9, liv)
    jet(210, 254, 90, 1.0, "plane_blue")   # one jet lined up on the runway
    take(18, 214, 268, 266)
    # taxi rank + parking along Airport Road side
    B.flat(14, 168, 160, 175, SW_H + 0.01, M["parking"])
    for k in range(12):
        car(18 + k * 6.0, 171.5, 90, None, SW_H, "taxi") if k % 3 == 0 else car26(18 + k * 6.0, 171.5, 90, None)
    take(12, 166, 162, 177)
    # airport sign at the road
    B.box((8, SW_H + 2.5, 180), (0.4, 5, 0.4), M["metal"]); B.box((8, SW_H + 2.5, 186), (0.4, 5, 0.4), M["metal"])
    sign_facing(M["sign_airport"], (7.7, SW_H + 4.6, 183), 7, 1.0, (-1, 0))

# ------------------------------------------------------------------ 16  Cargo port (harbour)
def gantry_crane(x, z):
    for dz in (-7, 7):
        for dx in (-5, 5):
            B.box((x + dx, SW_H + 13, z + dz), (0.8, 26, 0.8), M["crane_red"])
            B.col_box((x + dx, SW_H + 3, z + dz), (1.0, 6, 1.0))
    B.box((x - 12, SW_H + 26, z), (52, 2.0, 2.4), M["crane_red"])
    B.box((x, SW_H + 22, z), (12, 1.0, 15), M["crane_red"])
    B.box((x - 22, SW_H + 23.5, z), (3, 2.5, 3), {"side": M["white"], "top": M["white"]})
    B.box((x + 6, SW_H + 27.5, z), (5, 3, 4), {"side": M["white"], "top": M["roof"]})
    B.box((x - 30, SW_H + 20, z), (0.2, 6, 0.2), M["metal_dark"])
    B.box((x - 30, SW_H + 16.5, z), (2.4, 0.5, 6), M["crane_yellow"])

def containers(x0, z0, nx, nz, ny, along_x=True):
    for i in range(nx):
        for j in range(nz):
            h = Q.randint(1, ny)
            for k in range(h):
                c = "container%d" % Q.randint(0, 7)
                if along_x:
                    B.box((x0 + i * 6.3, SW_H + 1.3 + k * 2.6, z0 + j * 2.6), (6.1, 2.55, 2.45), M[c])
                else:
                    B.box((x0 + i * 2.6, SW_H + 1.3 + k * 2.6, z0 + j * 6.3), (2.45, 2.55, 6.1), M[c])
            if along_x:
                B.col_box((x0 + i * 6.3, SW_H + 1.3 * h, z0 + j * 2.6), (6.1, 2.6 * h, 2.45))
            else:
                B.col_box((x0 + i * 2.6, SW_H + 1.3 * h, z0 + j * 6.3), (2.45, 2.6 * h, 6.1))

def cargo_ship(x, z):
    xf = Xf((x, -0.45, z), 0)
    L, W = 90, 16
    B.box((0, 2.5, 0), (W, 9, L), {"side": M["hull_navy"], "top": M["deck_wood"] if "deck_wood" in M else M["metal"]}, xf=xf)
    B.box((0, -1.3, 0), (W + 0.05, 1.6, L + 0.05), M["hull_red"], xf=xf, faces=("left", "right", "front", "back"))
    B.poly([xf.pt((-W / 2, 7, L / 2)), xf.pt((W / 2, 7, L / 2)), xf.pt((0, 7, L / 2 + 10))], M["hull_navy"], outward=(0, 1, 0))
    B.poly([xf.pt((-W / 2, -2, L / 2)), xf.pt((0, -2, L / 2 + 10)), xf.pt((0, 7, L / 2 + 10)), xf.pt((-W / 2, 7, L / 2))], M["hull_navy"], outward=(-1, 0, 1))
    B.poly([xf.pt((W / 2, -2, L / 2)), xf.pt((W / 2, 7, L / 2)), xf.pt((0, 7, L / 2 + 10)), xf.pt((0, -2, L / 2 + 10))], M["hull_navy"], outward=(1, 0, 1))
    B.box((0, 12, -L / 2 + 6), (W - 1, 10, 9), {"side": M["white"], "top": M["roof"]}, xf=xf)
    B.box((0, 14.5, -L / 2 + 10.6), (W - 2, 1.4, 0.1), M["car_glass"], xf=xf)
    B.box((0, 20, -L / 2 + 4), (3, 6, 3), M["crane_red"], xf=xf)
    for i in range(6):
        for j in range(5):
            for k in range(Q.randint(1, 3)):
                B.box((-W / 2 + 2 + j * 3, 8.3 + k * 2.6, -L / 2 + 18 + i * 10.5), (2.45, 2.55, 6.1), M["container%d" % Q.randint(0, 7)], xf=xf)

def cargo_port():
    # quay along the harbour (x = -165), cranes, container yard, warehouses, port sign, trucks
    for z in (-250, -222, -194):
        gantry_crane(-150, z)
    containers(-136, -262, 5, 6, 4)
    containers(-104, -262, 4, 6, 3)
    containers(-136, -230, 5, 5, 3)
    containers(-104, -230, 4, 5, 4)
    for (x0, x1) in ((-140, -112), (-108, -80)):
        B.box(((x0 + x1) / 2, SW_H + 5, -184), (x1 - x0, 10, 18), {"side": M["concrete"], "top": M["metal"]})
        B.col_box(((x0 + x1) / 2, SW_H + 5, -184), (x1 - x0, 10, 18))
        for k in range(3):
            B.box((x0 + 5 + k * 9, SW_H + 2.6, -193.06), (6, 5, 0.1), M["metal_dark"])
    B.box((-110, SW_H + 13, -175.2), (30, 3, 0.4), M["dark"])
    sign_facing(M["sign_port"], (-110, SW_H + 13, -174.95), 28, 3, (0, 1))
    take(-162, -268, -66, -172)
    cargo_ship(-200, -228)
    # trucks (cab + container trailer)
    for k, z in enumerate((-266, -240)):
        x = -70.0
        B.box((x, SW_H + 1.6, z + 9), (2.4, 2.8, 2.4), {"side": M["crane_yellow"], "top": M["crane_yellow"]})
        B.box((x, SW_H + 2.0, z), (2.45, 2.55, 12), M["container%d" % k])
        B.col_box((x, SW_H + 1.6, z + 4), (2.5, 3.2, 16))

# ------------------------------------------------------------------ 12  Beachfront boardwalk + marina
def boat(x, z, yaw, L=10, kind="motor"):
    xf = Xf((x, -0.45, z), yaw)
    W = L * 0.32
    B.box((0, 0.5, -L * 0.1), (W, 1.4, L * 0.8), {"side": M["hull_white"], "top": M["teak"]}, xf=xf)
    B.poly([xf.pt((-W / 2, 1.2, L * 0.3)), xf.pt((W / 2, 1.2, L * 0.3)), xf.pt((0, 1.2, L * 0.55))], M["teak"], outward=(0, 1, 0))
    B.poly([xf.pt((-W / 2, -0.2, L * 0.3)), xf.pt((0, 0.3, L * 0.55)), xf.pt((0, 1.2, L * 0.55)), xf.pt((-W / 2, 1.2, L * 0.3))], M["hull_white"], outward=xf.dir((-1, 0, 1)))
    B.poly([xf.pt((W / 2, -0.2, L * 0.3)), xf.pt((W / 2, 1.2, L * 0.3)), xf.pt((0, 1.2, L * 0.55)), xf.pt((0, 0.3, L * 0.55))], M["hull_white"], outward=xf.dir((1, 0, 1)))
    B.box((0, 0.2, -L * 0.1), (W + 0.04, 0.25, L * 0.8), M["hull_navy"], xf=xf, faces=("left", "right", "back"))
    if kind == "motor":
        B.box((0, 1.9, -L * 0.05), (W * 0.75, 1.3, L * 0.35), {"side": M["white"], "top": M["white"]}, xf=xf)
        B.box((0, 2.0, L * 0.13), (W * 0.7, 0.8, 0.05), M["car_glass"], xf=xf)
    else:
        B.cyl(xf.pt((0, 1.2, 0)), 0.1, L * 1.2, M["metal"], 6)
        B.card([xf.pt((0, 2.0, 0.2)), xf.pt((0, 2.0, -L * 0.42)), xf.pt((0, L * 1.1, 0.2)), xf.pt((0, L * 1.1, 0.2))], M["sail"])

def yacht(x, z, yaw, L=40):
    xf = Xf((x, -0.45, z), yaw)
    W = L * 0.2
    B.box((0, 1.2, 0), (W, 3.0, L * 0.8), {"side": M["hull_white"], "top": M["teak"]}, xf=xf)
    B.poly([xf.pt((-W / 2, 2.7, L * 0.4)), xf.pt((W / 2, 2.7, L * 0.4)), xf.pt((0, 2.7, L * 0.62))], M["teak"], outward=(0, 1, 0))
    B.poly([xf.pt((-W / 2, -0.3, L * 0.4)), xf.pt((0, 0.8, L * 0.62)), xf.pt((0, 2.7, L * 0.62)), xf.pt((-W / 2, 2.7, L * 0.4))], M["hull_white"], outward=xf.dir((-1, 0, 1)))
    B.poly([xf.pt((W / 2, -0.3, L * 0.4)), xf.pt((W / 2, 2.7, L * 0.4)), xf.pt((0, 2.7, L * 0.62)), xf.pt((0, 0.8, L * 0.62))], M["hull_white"], outward=xf.dir((1, 0, 1)))
    B.box((0, 1.4, 0), (W + 0.05, 0.6, L * 0.8), M["car_glass"], xf=xf, faces=("left", "right"))
    B.box((0, 4.0, -L * 0.05), (W * 0.85, 2.6, L * 0.5), {"side": M["white"], "top": M["white"]}, xf=xf)
    B.box((0, 4.1, -L * 0.05), (W * 0.86, 1.0, L * 0.48), M["car_glass"], xf=xf, faces=("left", "right", "front"))
    B.box((0, 6.3, -L * 0.1), (W * 0.65, 2.0, L * 0.3), {"side": M["white"], "top": M["white"]}, xf=xf)
    B.box((0, 6.4, -L * 0.1), (W * 0.66, 0.8, L * 0.28), M["car_glass"], xf=xf, faces=("left", "right", "front"))
    B.cyl(xf.pt((0, 7.3, -L * 0.15)), 0.12, 3.5, M["metal"], 6)

def beach_house(x0, x1, z0, z1, floors, facade):
    apartment(x0, z0, x1, z1, floors, facade, ("left",), ["left"], False)
    pitched_roof(x0, z0, x1, z1, SW_H + floors * 3.2 + 0.9, 3.0, Q.choice(("roof_tile", "roof_slate")), False)
    take(x0 - 1, z0 - 0.5, x1 + 1, z1 + 0.5)

def beachfront_marina():
    # sand beach on the shore strip, wooden boardwalk, row of colourful houses facing the sea
    zs, zn = -160.0, 55.0
    B.flat(-240, zs, -226, zn, SW_H + 0.02, M["beach_sand"])
    B.flat(-226, zs, -219, zn, SW_H + 0.25, M["boardwalk"])
    B.col_box((-222.5, SW_H + 0.12, (zs + zn) / 2), (7, 0.26, zn - zs))
    for z in range(int(zs) + 4, int(zn), 9):
        B.box((-219.1, SW_H + 0.75, z), (0.12, 1.0, 0.12), M["wood"])
        streetlight(-218.5, z + 4.5, 90, False) if (z // 9) % 3 == 0 else None
    B.box((-219.1, SW_H + 1.2, (zs + zn) / 2), (0.1, 0.1, zn - zs), M["wood"])
    take(-241, zs, -218, zn)
    z = zs + 2
    k = 0
    while z < zn - 8:
        if -14 < z + 9 and z < 14:     # keep the boulevard clear
            z = 14.0; continue
        w = Q.choice((8.0, 9.0, 10.0))
        beach_house(-214, -196, z, z + w, Q.choice((3, 3, 4)), PASTEL[k % len(PASTEL)])
        if Q.random() < 0.8:
            cafe_set(-216.5, z + w / 2)
        z += w + 0.6; k += 1
    # second row behind (taller pastel apartments)
    block(-190, -150, -170, -110, 6, "facade_coral", ["left"], ("left", "right"))
    block(-190, -104, -170, -60, 5, "facade_blue", ["left"], ("left", "right"))
    block(-190, -54, -170, -16, 6, "facade_yellow", ["left"], ("left", "right"))
    block(-190, 16, -170, 50, 5, "facade_mint", ["left"], ("left", "right"))
    for z in (-158, -105, -57, 52):
        palm(-217.5, z, 10)
    # MARINA: floating piers into the sea, boats + yachts, harbour office with sign
    for (pz, n) in ((-120, 6), (-80, 6), (-40, 5), (30, 5)):
        B.flat(-300, pz - 1.4, -240, pz + 1.4, 0.3, M["deck_wood"])
        B.col_box((-270, 0.15, pz), (60, 0.3, 2.8))
        for k in range(n):
            boat(-250 - k * 9, pz + 6, 0 if k % 2 else 180, Q.choice((9, 10, 12)), "sail" if k % 3 == 1 else "motor")
            if k % 2 == 0:
                boat(-254 - k * 9, pz - 6, 180, Q.choice((8, 10)), "motor")
        for k in range(7):
            B.cyl((-244 - k * 9, -0.6, pz + 1.5), 0.15, 1.6, M["wood"], 6)
    yacht(-320, -20, 90, 44); yacht(-330, 70, 70, 36); yacht(-300, -150, 110, 30)
    B.box((-232, SW_H + 2.2, -60), (8, 4.4, 8), {"side": M["white"], "top": M["roof_slate"]})
    B.col_box((-232, SW_H + 2.2, -60), (8, 4.4, 8))
    sign_facing(M["sign_marina"], (-236.1, SW_H + 3.8, -60), 7, 1.0, (-1, 0))
    sign_facing(M["sign_boardwalk"], (-218.9, SW_H + 3.5, 20), 6, 1.5, (1, 0))
    B.box((-218.9, SW_H + 1.6, 17.2), (0.2, 3.2, 0.2), M["wood"]); B.box((-218.9, SW_H + 1.6, 22.8), (0.2, 3.2, 0.2), M["wood"])

# ------------------------------------------------------------------ 11  Cliffside Estates + castle
def modern_villa(cx, cz, yaw, s=1.0):
    xf = Xf((cx, SW_H, cz), yaw, s)
    B.box((0, 0.05, 0), (26, 0.1, 24), {"top": M["lawn"], "side": M["stone"]}, xf=xf)
    B.box((-3, 2.0, 2), (14, 4.0, 10), {"side": M["white"], "top": M["roof"]}, xf=xf, v_base=SW_H)
    B.box((1, 5.6, 0), (16, 3.2, 9), {"side": M["white"], "top": M["roof"]}, xf=xf, v_base=SW_H)
    B.box((1, 7.3, -1), (18, 0.3, 12), M["white"], xf=xf)
    B.box((-3, 2.0, -3.05), (12, 3.4, 0.08), M["glass_teal"], xf=xf)
    B.box((1, 5.6, -4.55), (14, 2.6, 0.08), M["glass_teal"], xf=xf)
    B.box((-6, 0.2, -8.0), (12, 0.4, 5), {"side": M["white"], "top": M["pool"]}, xf=xf)   # infinity pool (sea side)
    B.box((5, 0.12, -8.0), (6, 0.2, 5), M["teak"], xf=xf)
    for k in range(3):
        B.box((3.5 + k * 1.4, 0.4, -8.5), (0.7, 0.2, 1.8), M["white"], xf=xf)
    B.col_box((-3, 2.0, 2), (14, 4.0, 10), xf=xf); B.col_box((1, 5.6, 0), (16, 3.2, 9), xf=xf)
    p = xf.pt((10, 0, 8)); palm(p[0], p[2], 9)
    p = xf.pt((-11, 0, -9)); palm(p[0], p[2], 10)
    p = xf.pt((9, 0, 4)); car26(p[0], p[2], yaw, Q.choice(["supercar", "luxury_suv", "grand_coupe"]))

def castle(cx, cz):
    W, D, H = 26.0, 24.0, 12.0
    B.box((cx, SW_H + H / 2, cz), (W, H, D), {"side": M["castle_stone"], "top": M["castle_stone"]})
    B.col_box((cx, SW_H + H / 2, cz), (W, H, D))
    for k in range(int(W / 2)):
        for (zz, xx, along) in ((cz - D / 2, None, True), (cz + D / 2, None, True)):
            B.box((cx - W / 2 + 1 + k * 2, SW_H + H + 0.6, zz), (1.0, 1.2, 0.8), M["castle_stone"])
    for k in range(int(D / 2)):
        for xx in (cx - W / 2, cx + W / 2):
            B.box((xx, SW_H + H + 0.6, cz - D / 2 + 1 + k * 2), (0.8, 1.2, 1.0), M["castle_stone"])
    for (dx, dz) in ((-W / 2, -D / 2), (W / 2, -D / 2), (-W / 2, D / 2), (W / 2, D / 2)):
        B.cyl((cx + dx, SW_H, cz + dz), 3.2, H + 6, M["castle_stone"], 14)
        B.tube([((cx + dx, SW_H + H + 6, cz + dz), 3.6), ((cx + dx, SW_H + H + 11, cz + dz), 0.1)], M["roof_slate"], 14)
        B.col_box((cx + dx, SW_H + (H + 6) / 2, cz + dz), (6.4, H + 6, 6.4))
    B.cyl((cx, SW_H + H, cz), 4.0, 10, M["castle_stone"], 14)
    B.tube([((cx, SW_H + H + 10, cz), 4.5), ((cx, SW_H + H + 17, cz), 0.1)], M["roof_slate"], 14)
    for k in range(5):   # arched windows (lit at night via glass)
        B.box((cx - 8 + k * 4, SW_H + 7, cz + D / 2 + 0.06), (1.4, 3.0, 0.1), M["glass_gold"])
        B.box((cx - 8 + k * 4, SW_H + 7, cz - D / 2 - 0.06), (1.4, 3.0, 0.1), M["glass_gold"])
    B.box((cx + W / 2 + 0.06, SW_H + 2.5, cz), (0.1, 5, 4), M["wood"])
    flagpole(cx, cz + 0.1, "flag_gold", H + 18) if False else None
    B.cyl((cx, SW_H + H + 17, cz), 0.08, 4, M["metal"], 5)
    B.card([(cx, SW_H + H + 19, cz), (cx + 2.4, SW_H + H + 19, cz), (cx + 2.4, SW_H + H + 20.6, cz), (cx, SW_H + H + 20.6, cz)], M["flag_gold"])

def cliffside_estates():
    # rocky cliff face from the sea up to the estates, rock outcrops, villas with infinity pools, castle
    for k in range(40):
        z = 62 + k * 5.2
        h = Q.uniform(9, 14)
        x = SHORE - Q.uniform(1.5, 5)
        B.box((x, SW_H - h / 2 + 0.5, z), (Q.uniform(5, 9), h, Q.uniform(5, 7)), {"side": M["cliff_rock"], "top": M["cliff_rock"]}, xf=Xf((0, 0, 0), 0))
        if k % 3 == 0:
            B.sphere((x - Q.uniform(4, 9), -1.0, z + Q.uniform(-2, 2)), Q.uniform(2.5, 4.5), M["cliff_rock"], 4, 7, sy=0.7)
    B.flat(-240, 60, -166, 268, SW_H + 0.02, M["grass"])
    for (cx, cz, yaw) in ((-216, 80, 90), (-182, 80, 90), (-216, 112, 90), (-182, 112, 90), (-216, 144, 90),
                          (-182, 144, 90), (-216, 176, 90), (-182, 176, 90), (-182, 208, 90), (-182, 240, 90)):
        modern_villa(cx, cz, yaw)
        take(cx - 13, cz - 13, cx + 13, cz + 13)
    castle(-218, 236)
    take(-236, 220, -198, 254)
    # estate gate + sign on the ring road side
    for s in (-1, 1):
        B.box((-167, SW_H + 2, 64 + s * 5), (1.2, 4, 1.2), M["stone"]); B.col_box((-167, SW_H + 2, 64 + s * 5), (1.2, 4, 1.2))
    B.box((-167, SW_H + 4.3, 64), (1.0, 0.8, 11), M["stone"])
    sign_facing(M["sign_estates"], (-166.45, SW_H + 4.3, 64), 8, 0.7, (1, 0))
    for k in range(10):
        palm(-168, 74 + k * 19, 10)
    # yachts anchored off the cliffs
    yacht(-290, 120, 20, 48); yacht(-310, 190, 160, 40); yacht(-280, 250, 80, 34)
