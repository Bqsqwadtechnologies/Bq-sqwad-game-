"""Grand street entrances for Landly homes, apartment blocks and offices -> assets/world/interiors/kit/
Run: blender --background --factory-startup --python tools/interiors/build_entrances.py -- assets/world/interiors/kit
Reuses the helpers and material palette of build_home_kit.py (only its helper section is executed).
Every entrance stands on y=0 with the building wall at z=0 and faces Godot +Z. Nodes the game drives:
  DoorLeafL (hinge on the left jamb), DoorLeafR (hinge on the right jamb), Foyer (lit hall behind the leaves).
entrance_house  - villa / house: 2.0 x 2.9 m walnut double door, glass transom + side lights, stone
                  surround, portico on two columns, lanterns, topiary planters, two shallow steps.
entrance_lobby  - apartments / offices: 2.4 x 3.0 m steel-and-glass double doors, side glass, granite
                  cladding, cantilever glass canopy with light strip, bollards and planters."""
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "build_home_kit.py")).read()
src = src.split("# ------------------------------------------------------------------ living room")[0]
exec(compile(src, "build_home_kit_helpers", "exec"))
OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/kit"
os.makedirs(OUT, exist_ok=True)

def foyer_glow():
    return mat("M_foyer", (1.0, 0.82, 0.58), 0.6, 0.0, 1.2)

def stone():
    return mat("M_stone_cream", (0.83, 0.79, 0.71), 0.75)

def raised_panel(parent, w, h, x, y, z, m):
    box("rail", w, 0.03, 0.02, x, y, z, m, 0.004, parent=parent)
    box("rail", w, 0.03, 0.02, x, y + h - 0.03, z, m, 0.004, parent=parent)
    box("stile", 0.03, h, 0.02, x - w / 2 + 0.015, y, z, m, 0.004, parent=parent)
    box("stile", 0.03, h, 0.02, x + w / 2 - 0.015, y, z, m, 0.004, parent=parent)
    box("field", w - 0.1, h - 0.1, 0.012, x, y + 0.05, z - 0.004, m, 0.01, parent=parent)

def lantern(x, y, z):
    box("lantern_arm", 0.05, 0.05, 0.22, x, y + 0.42, z + 0.11, "M_matte_black", 0.004)
    box("lantern_back", 0.16, 0.5, 0.03, x, y, z + 0.015, "M_matte_black", 0.004)
    box("lantern_cage", 0.22, 0.42, 0.22, x, y - 0.02, z + 0.2, "M_matte_black", 0.004)
    box("lantern_glass", 0.18, 0.34, 0.18, x, y + 0.02, z + 0.2, "M_lamp_glow", 0.0)
    cyl("lantern_cap", 0.15, 0.08, x, y + 0.4, z + 0.2, "M_matte_black", 4, r2=0.02)

def planter(x, z, tall=True):
    box("planter", 0.7, 0.75, 0.7, x, 0, z, "M_granite", 0.02, 2)
    box("soil", 0.62, 0.02, 0.62, x, 0.73, z, "M_soil", 0)
    if tall:
        cyl("trunk", 0.03, 0.6, x, 0.74, z, "M_walnut", 10)
        sphere("topiary", 0.42, x, 1.65, z, "M_leaf", 1, 1.15, 1, 20)
        sphere("topiary2", 0.3, x, 2.35, z, "M_leaf", 1, 1.1, 1, 18)
    else:
        sphere("shrub", 0.38, x, 0.95, z, "M_leaf", 1.2, 0.8, 1.2, 18)

@item
def entrance_house():
    W, H = 2.0, 2.9            # door opening
    # lit hall seen when the doors swing open
    foyer = empty("Foyer", 0, 0, 0.0)
    box("foyer_light", W + 0.9, H + 0.6, 0.01, 0, 0.0, 0.005, foyer_glow(), 0, parent=foyer)
    # stone surround with pilasters and a cornice
    box("surround_l", 0.42, H + 0.75, 0.16, -(W / 2 + 0.66), 0.12, 0.08, stone(), 0.01)
    box("surround_r", 0.42, H + 0.75, 0.16, (W / 2 + 0.66), 0.12, 0.08, stone(), 0.01)
    box("surround_top", W + 1.74, 0.38, 0.16, 0, H + 0.87, 0.08, stone(), 0.01)
    box("cornice", W + 2.0, 0.1, 0.26, 0, H + 1.25, 0.13, stone(), 0.02)
    # frame, side lights and transom
    for sx in (-1, 1):
        box("jamb", 0.08, H + 0.62, 0.2, sx * (W / 2 + 0.04), 0.12, 0.1, "M_matte_black", 0.004)
        box("sidelight_frame", 0.06, H + 0.62, 0.18, sx * (W / 2 + 0.43), 0.12, 0.09, "M_matte_black", 0.004)
        box("sidelight", 0.31, H - 0.1, 0.012, sx * (W / 2 + 0.24), 0.32, 0.06, "M_glass", 0)
        box("sidelight_base", 0.31, 0.2, 0.1, sx * (W / 2 + 0.24), 0.12, 0.06, "M_walnut", 0.006)
        for k in range(4):
            box("muntin", 0.3, 0.02, 0.02, sx * (W / 2 + 0.24), 0.9 + k * 0.6, 0.07, "M_matte_black", 0)
    box("transom_bar", W + 0.94, 0.08, 0.2, 0, H + 0.12, 0.1, "M_matte_black", 0.004)
    box("transom", W, 0.44, 0.012, 0, H + 0.2, 0.06, "M_glass", 0)
    box("transom_head", W + 0.94, 0.08, 0.2, 0, H + 0.66, 0.1, "M_matte_black", 0.004)
    for k in range(1, 4):
        box("transom_bar_v", 0.02, 0.44, 0.02, -W / 2 + k * W / 4, H + 0.2, 0.07, "M_matte_black", 0)
    # two shallow steps and a landing
    box("step_low", W + 3.4, 0.06, 2.9, 0, 0, 1.45, stone(), 0.01)
    box("step_high", W + 2.6, 0.06, 2.3, 0, 0.06, 1.15, stone(), 0.01)
    box("mat", 1.5, 0.012, 0.75, 0, 0.12, 0.6, "M_rug", 0.003)
    # portico: two columns + canopy
    for sx in (-1, 1):
        cx = sx * (W / 2 + 1.0)
        box("col_base", 0.46, 0.18, 0.46, cx, 0.12, 2.0, stone(), 0.02)
        cyl("column", 0.17, H + 0.9, cx, 0.3, 2.0, stone(), 28)
        for k in range(8):
            a = k / 8 * math.tau
            box("flute", 0.025, H + 0.8, 0.02, cx + math.cos(a) * 0.168, 0.35, 2.0 + math.sin(a) * 0.168, mat("M_stone_shadow", (0.7, 0.66, 0.59), 0.8), 0)
        box("col_cap", 0.48, 0.16, 0.48, cx, H + 1.2, 2.0, stone(), 0.02)
    box("canopy", W + 3.0, 0.3, 2.55, 0, H + 1.36, 1.24, stone(), 0.03)
    box("canopy_fascia", W + 3.1, 0.12, 0.1, 0, H + 1.32, 2.55, "M_matte_black", 0.005)
    box("canopy_soffit_light", 1.2, 0.01, 0.5, 0, H + 1.355, 1.3, "M_lamp_glow", 0)
    # lanterns, house plaque, planters
    lantern(-(W / 2 + 1.05), 2.3, 0.16)
    lantern((W / 2 + 1.05), 2.3, 0.16)
    box("plaque", 0.42, 0.28, 0.03, W / 2 + 0.66, 1.6, 0.17, "M_brass", 0.006)
    planter(-(W / 2 + 1.9), 0.9)
    planter((W / 2 + 1.9), 0.9)
    planter(-(W / 2 + 1.4), 2.7, False)
    planter((W / 2 + 1.4), 2.7, False)
    # the two leaves (hinged at the jambs, 1.0 m each)
    for name, hx, sgn in (("DoorLeafL", -W / 2, 1), ("DoorLeafR", W / 2, -1)):
        leaf = empty(name, hx, 0.12, 0.07)
        lw = W / 2 - 0.01
        cx = sgn * lw / 2
        box("leaf", lw, H - 0.02, 0.06, cx, 0.0, 0.0, "M_walnut", 0.006, parent=leaf)
        raised_panel(leaf, lw - 0.24, 0.9, cx, 0.22, 0.035, "M_walnut")
        raised_panel(leaf, lw - 0.24, 1.1, cx, 1.3, 0.035, "M_walnut")
        box("glass_slot", lw - 0.34, 0.24, 0.008, cx, 2.5, 0.033, "M_glass", 0, parent=leaf)
        box("kick", lw - 0.04, 0.12, 0.008, cx, 0.02, 0.034, "M_brass", 0.002, parent=leaf)
        px = sgn * (lw - 0.1)
        box("pull", 0.035, 1.1, 0.035, px, 0.9, 0.11, "M_brass", 0.012, parent=leaf)
        box("pull_post", 0.02, 0.02, 0.06, px, 0.95, 0.07, "M_brass", 0, parent=leaf)
        box("pull_post", 0.02, 0.02, 0.06, px, 1.95, 0.07, "M_brass", 0, parent=leaf)
        box("lock", 0.05, 0.12, 0.02, px, 1.1, 0.04, "M_brass", 0.004, parent=leaf)

@item
def entrance_lobby():
    W, H = 2.4, 3.0
    foyer = empty("Foyer", 0, 0, 0.0)
    box("foyer_light", W + 2.4, H + 0.7, 0.01, 0, 0.0, 0.005, mat("M_foyer", (1.0, 0.86, 0.66), 0.6, 0.0, 1.4), 0, parent=foyer)
    # granite cladding portal
    box("clad_l", 0.6, H + 1.4, 0.2, -(W / 2 + 1.5), 0, 0.1, "M_granite", 0.01)
    box("clad_r", 0.6, H + 1.4, 0.2, (W / 2 + 1.5), 0, 0.1, "M_granite", 0.01)
    box("clad_top", W + 3.6, 0.7, 0.2, 0, H + 0.7, 0.1, "M_granite", 0.01)
    # steel storefront frame
    for x in (-(W / 2 + 1.2), -W / 2, 0.0, W / 2, (W / 2 + 1.2)):
        box("mullion", 0.08, H + 0.7, 0.16, x, 0, 0.08, "M_steel", 0.003)
    box("sill", W + 2.5, 0.06, 0.18, 0, 0, 0.09, "M_steel", 0.003)
    box("head", W + 2.5, 0.08, 0.18, 0, H, 0.09, "M_steel", 0.003)
    box("top", W + 2.5, 0.06, 0.18, 0, H + 0.64, 0.09, "M_steel", 0.003)
    for sx in (-1, 1):
        box("side_glass", 1.1, H - 0.06, 0.012, sx * (W / 2 + 0.6), 0.06, 0.06, "M_glass", 0)
        box("side_band", 1.1, 0.08, 0.014, sx * (W / 2 + 0.6), 1.1, 0.07, mat("M_frost", (0.95, 0.97, 1.0), 0.4), 0)
    box("transom", W + 2.4, 0.58, 0.012, 0, H + 0.06, 0.06, "M_glass", 0)
    # cantilever glass canopy with a light strip and tie rods
    cz = 2.6
    box("canopy_beam", W + 4.2, 0.14, 0.14, 0, H + 0.95, 0.1, "M_steel", 0.004)
    for x in (-(W / 2 + 1.6), -(W / 4), (W / 4), (W / 2 + 1.6)):
        box("canopy_arm", 0.08, 0.1, cz, x, H + 0.95, cz / 2, "M_steel", 0.003)
        rod = cyl("tie_rod", 0.012, 2.4, x, 0, 0, "M_chrome", 8)
        rod.rotation_euler = (math.radians(-55), 0, 0)
        rod.location = (x, -cz / 2 - 0.1, H + 1.85)
    box("canopy_glass", W + 4.2, 0.03, cz, 0, H + 1.05, cz / 2, "M_glass", 0)
    box("canopy_edge", W + 4.2, 0.18, 0.06, 0, H + 0.92, cz, "M_steel", 0.003)
    box("canopy_strip", W + 3.8, 0.02, 0.06, 0, H + 0.9, cz - 0.1, "M_lamp_glow", 0)
    # entrance floor, step, bollards and planters
    box("landing", W + 5.0, 0.08, 3.2, 0, 0, 1.6, "M_granite", 0.01)
    box("mat", 2.2, 0.012, 1.1, 0, 0.08, 0.75, "M_rug", 0.003)
    for sx in (-1, 1):
        for k in range(2):
            cyl("bollard", 0.09, 0.9, sx * (W / 2 + 1.2 + k * 1.2), 0.08, 3.4, "M_steel", 20)
            cyl("bollard_light", 0.092, 0.06, sx * (W / 2 + 1.2 + k * 1.2), 0.82, 3.4, "M_lamp_glow", 20)
        planter(sx * (W / 2 + 2.3), 1.2)
    # double glass doors (hinged at the outer stiles)
    for name, hx, sgn in (("DoorLeafL", -W / 2 + 0.04, 1), ("DoorLeafR", W / 2 - 0.04, -1)):
        leaf = empty(name, hx, 0.06, 0.09)
        lw = W / 2 - 0.05
        cx = sgn * lw / 2
        box("glass", lw - 0.1, H - 0.2, 0.012, cx, 0.1, 0.0, "M_glass", 0, parent=leaf)
        box("stile_o", 0.06, H - 0.08, 0.05, sgn * 0.03, 0.0, 0.0, "M_steel", 0.003, parent=leaf)
        box("stile_i", 0.06, H - 0.08, 0.05, sgn * (lw - 0.03), 0.0, 0.0, "M_steel", 0.003, parent=leaf)
        box("rail_b", lw, 0.16, 0.05, cx, 0.0, 0.0, "M_steel", 0.003, parent=leaf)
        box("rail_t", lw, 0.08, 0.05, cx, H - 0.16, 0.0, "M_steel", 0.003, parent=leaf)
        bar = cyl("pull_bar", 0.018, 1.6, sgn * (lw - 0.14), 0.55, 0.08, "M_chrome", 16)
        bar.parent = leaf
        box("pull_post", 0.02, 0.02, 0.07, sgn * (lw - 0.14), 0.7, 0.045, "M_chrome", 0, parent=leaf)
        box("pull_post", 0.02, 0.02, 0.07, sgn * (lw - 0.14), 2.0, 0.045, "M_chrome", 0, parent=leaf)
