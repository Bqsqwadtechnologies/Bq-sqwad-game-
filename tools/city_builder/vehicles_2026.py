"""Landly City 2026 cars (Blender).  Same conventions as vehicles_pro.py (Godot axes, car faces +Z,
stands on y=0, body paint material "car_paint" so traffic can recolour it, wheels wheel_FL/FR/RL/RR).

2026 design language: full-width LED light bars front and back, flush door handles, glass roofs,
big two-tone aero wheels, short overhangs, fastback roofs on EVs, low wide supercars.

KINDS_2026:
  ev_sedan      - fastback electric saloon (light bar, glass roof, aero wheels)
  ev_crossover  - electric family crossover
  supercar      - low mid-engine supercar with rear wing + side intakes
  luxury_suv    - big square luxury off-roader (spare wheel, roof lights)
  grand_coupe   - long luxury coupe with chrome grille
  police_suv    - Landly City Police SUV, roof light bar (red/blue) + livery
  ambulance     - Landly General ambulance van, red/white livery + roof lights"""
import math
from vehicles_pro import (Mesh, profile_solid, box, pillar, _plan_hw, _finish_body, arch_cutters,
                          wheels_for, mirrors, door_lines, skirt, bumper, make_materials, cutter_box)
from citylib import material

KINDS_2026 = ("ev_sedan", "ev_crossover", "supercar", "luxury_suv", "grand_coupe", "police_suv", "ambulance")

def mats_2026():
    make_materials()
    material("lightbar", color=(1.0, 1.0, 1.0), emit_color=(0.92, 0.97, 1.0), emit=6.0, rough=0.1)
    material("lightbar_red", color=(0.6, 0.0, 0.02), emit_color=(1.0, 0.03, 0.05), emit=3.0, rough=0.15)
    material("aero_rim", color=(0.12, 0.12, 0.14), rough=0.3, metal=0.8)
    material("glass_roof", color=(0.02, 0.03, 0.05), rough=0.03, metal=0.8)
    material("carbon", color=(0.03, 0.03, 0.035), rough=0.35, metal=0.3)
    material("police_blue", color=(0.05, 0.12, 0.35), rough=0.3, metal=0.4)
    material("police_white", color=(0.95, 0.96, 0.97), rough=0.28, metal=0.3)
    material("siren_red", color=(0.7, 0.0, 0.0), emit_color=(1.0, 0.05, 0.05), emit=5.0)
    material("siren_blue", color=(0.0, 0.1, 0.7), emit_color=(0.1, 0.3, 1.0), emit=5.0)
    material("amb_red", color=(0.85, 0.06, 0.06), rough=0.3, metal=0.3)
    material("amb_yellow", color=(0.98, 0.84, 0.10), rough=0.35, metal=0.2)
    material("decal_white", color=(0.97, 0.97, 0.97), rough=0.4)

def _lightbars(M, W, zf, zr, yf, yr):
    box(M, (0, yf, zf - 0.01), (W - 0.18, 0.045, 0.05), "lightbar")
    for s in (-1, 1):
        box(M, (s * (W / 2 - 0.25), yf - 0.05, zf - 0.03), (0.3, 0.06, 0.05), "headlight")
    box(M, (0, yr, zr + 0.01), (W - 0.12, 0.06, 0.05), "lightbar_red")

def _flush(M, x, y, zs):
    for s in (-1, 1):
        for z in zs:
            box(M, (s * x, y, z), (0.008, 0.03, 0.18), "car_trim")

def _ev_sedan(kind, col, paint):
    L, W = 4.75, 1.9
    Mb, Md, Mc = Mesh(), Mesh(), Mesh()
    hw = _plan_hw(W, L, 0.4)
    lower = [(-2.36, 0.28), (2.26, 0.28), (2.38, 0.42), (2.36, 0.6), (2.12, 0.74), (1.2, 0.86),
             (-1.6, 0.94), (-2.3, 0.9), (-2.38, 0.7), (-2.4, 0.46)]
    profile_solid(Mb, lower, hw, [paint], paint)
    cab = [(-2.05, 0.92), (1.22, 0.85), (0.35, 1.38), (-0.6, 1.44)]
    chw = lambda z, y: W / 2 - 0.1 - (y - 0.86) * 0.4
    profile_solid(Mc, cab, chw, ["car_glass", "car_glass", "glass_roof", "car_glass"], "car_glass")
    pillar(Md, chw, 0.92, 1.4, -0.2, 0.08)
    _lightbars(Md, W, L / 2 - 0.06, -L / 2 + 0.08, 0.66, 0.84)
    bumper(Md, W - 0.08, L / 2 - 0.1, 0.36, 0.26, 0.18, True)
    bumper(Md, W - 0.08, -L / 2 + 0.1, 0.38, 0.26, 0.2, False)
    door_lines(Md, W / 2 + 0.002, 0.4, 0.86, [0.2, -0.95])
    _flush(Md, W / 2 + 0.006, 0.8, [-0.1, -1.2])
    skirt(Md, W / 2 - 0.1, -1.1, 1.1, 0.33)
    mirrors(Md, W / 2 - 0.14, 0.98, 0.95, paint)
    box(Md, (0, 0.95, -2.28), (1.3, 0.03, 0.14), paint)   # duck-tail
    wz = (-1.45, 1.45); r = 0.35
    ob = _finish_body(col, kind, Mb, Md, Mc, paint, 0.07, arch_cutters(col, W, wz, r))
    return ob, wheels_for(col, W, wz, r, 0.25, 0.13, "aero_rim"), (L, W, 1.44)

def _ev_crossover(kind, col, paint):
    L, W = 4.7, 1.96
    Mb, Md, Mc = Mesh(), Mesh(), Mesh()
    hw = _plan_hw(W, L, 0.38)
    lower = [(-2.35, 0.36), (2.22, 0.36), (2.36, 0.5), (2.35, 0.74), (2.1, 0.92), (1.25, 1.0),
             (-2.25, 1.06), (-2.37, 0.8)]
    profile_solid(Mb, lower, hw, [paint], paint)
    cab = [(-2.25, 1.04), (1.27, 0.98), (0.45, 1.6), (-1.75, 1.66), (-2.3, 1.36)]
    chw = lambda z, y: W / 2 - 0.09 - (y - 1.0) * 0.32
    profile_solid(Mc, cab, chw, ["car_glass", "car_glass", "glass_roof", "car_glass", "car_glass"], "car_glass")
    pillar(Md, chw, 1.02, 1.62, -0.3, 0.09)
    pillar(Md, chw, 1.04, 1.64, -1.5, 0.18, paint)
    _lightbars(Md, W, L / 2 - 0.05, -L / 2 + 0.07, 0.86, 1.02)
    bumper(Md, W - 0.06, L / 2 - 0.1, 0.44, 0.3, 0.22, True)
    bumper(Md, W - 0.06, -L / 2 + 0.1, 0.46, 0.3, 0.22, False)
    for s in (-1, 1):   # black wheel-arch cladding strip
        box(Md, (s * (W / 2 + 0.004), 0.4, 0), (0.02, 0.1, L - 0.6), "car_trim")
    door_lines(Md, W / 2 + 0.002, 0.46, 1.0, [0.25, -1.0])
    _flush(Md, W / 2 + 0.006, 0.94, [0.0, -1.25])
    mirrors(Md, W / 2 - 0.12, 1.1, 1.08, paint)
    wz = (-1.48, 1.48); r = 0.39
    ob = _finish_body(col, kind, Mb, Md, Mc, paint, 0.08, arch_cutters(col, W, wz, r, 0.08))
    return ob, wheels_for(col, W, wz, r, 0.27, 0.15, "aero_rim"), (L, W, 1.66)

def _supercar(kind, col, paint):
    L, W = 4.55, 2.02
    Mb, Md, Mc = Mesh(), Mesh(), Mesh()
    hw = _plan_hw(W, L, 0.45)
    lower = [(-2.28, 0.22), (2.2, 0.2), (2.3, 0.3), (2.24, 0.46), (1.3, 0.72), (0.9, 0.8),
             (-1.7, 0.86), (-2.22, 0.84), (-2.3, 0.6)]
    profile_solid(Mb, lower, hw, [paint], paint)
    cab = [(-1.35, 0.84), (0.95, 0.78), (0.05, 1.18), (-0.75, 1.2)]
    chw = lambda z, y: W / 2 - 0.22 - (y - 0.8) * 0.6
    profile_solid(Mc, cab, chw, ["car_glass", "car_glass", "car_glass", "car_glass"], "car_glass")
    for s in (-1, 1):
        box(Md, (s * (W / 2 + 0.0), 0.55, -0.55), (0.05, 0.22, 0.7), "carbon")      # side intakes
        box(Md, (s * (W / 2 - 0.3), 0.5, 2.18), (0.42, 0.04, 0.08), "lightbar")    # arrow headlights
        box(Md, (s * (W / 2 - 0.35), 0.44, 2.2), (0.3, 0.05, 0.05), "headlight")
        box(Md, (s * 0.55, 1.08, -2.0), (0.06, 0.24, 0.08), "carbon")             # wing posts
        box(Md, (s * 0.35, 0.3, -2.28), (0.14, 0.09, 0.08), "car_chrome")          # quad pipes
    box(Md, (0, 1.22, -2.05), (1.8, 0.04, 0.32), "carbon")                          # rear wing
    box(Md, (0, 0.74, -2.26), (W - 0.2, 0.05, 0.05), "lightbar_red")
    box(Md, (0, 0.25, 2.18), (W - 0.2, 0.06, 0.18), "carbon")                       # splitter
    box(Md, (0, 0.3, -2.22), (W - 0.3, 0.12, 0.12), "carbon")                       # diffuser
    box(Md, (0, 0.95, -1.2), (0.9, 0.02, 0.8), "car_glass")                         # engine glass
    mirrors(Md, W / 2 - 0.25, 0.92, 0.75, paint)
    wz = (-1.36, 1.32); r = 0.35
    ob = _finish_body(col, kind, Mb, Md, Mc, paint, 0.06, arch_cutters(col, W, wz, r, 0.06))
    return ob, wheels_for(col, W, wz, r, 0.3, 0.14, "aero_rim"), (L, W, 1.2)

def _luxury_suv(kind, col, paint):
    L, W = 4.9, 2.0
    Mb, Md, Mc = Mesh(), Mesh(), Mesh()
    hw = lambda z, y: W / 2 - (0.04 if abs(z) > L / 2 - 0.12 else 0.0) - (0.06 if y < 0.5 else 0.0)
    lower = [(-2.45, 0.45), (2.4, 0.45), (2.45, 0.6), (2.45, 1.08), (1.45, 1.14), (-2.42, 1.16), (-2.47, 0.8)]
    profile_solid(Mb, lower, hw, [paint], paint)
    cab = [(-2.38, 1.14), (1.4, 1.12), (1.05, 1.95), (-2.32, 1.98)]
    chw = lambda z, y: W / 2 - 0.06 - (y - 1.12) * 0.08
    profile_solid(Mc, cab, chw, ["car_glass", "car_glass", paint, "car_glass"], "car_glass")
    for z in (0.5, -0.65, -1.75):
        pillar(Md, chw, 1.14, 1.96, z, 0.12, paint)
    for s in (-1, 1):
        box(Md, (s * (W / 2 - 0.3), 0.98, L / 2), (0.32, 0.28, 0.06), "headlight")   # round-ish lamps
        box(Md, (s * (W / 2 - 0.3), 0.98, L / 2 + 0.02), (0.36, 0.04, 0.04), "lightbar")
        box(Md, (s * (W / 2 + 0.02), 0.95, 0), (0.03, 0.04, L - 0.4), "car_chrome")
        box(Md, (s * (W / 2 + 0.05), 0.42, 0), (0.12, 0.05, 1.6), "car_trim")        # running boards
        box(Md, (s * (W / 2 - 0.12), 1.0, -L / 2 - 0.01), (0.18, 0.4, 0.04), "taillight")
    box(Md, (0, 0.9, L / 2 + 0.01), (0.9, 0.32, 0.05), "car_chrome")                  # grille
    for k in range(4):
        box(Md, (0, 0.78 + k * 0.08, L / 2 + 0.04), (0.84, 0.02, 0.02), "car_trim")
    box(Md, (0, 0.58, L / 2 + 0.04), (W, 0.24, 0.16), "car_trim")
    box(Md, (0, 0.58, -L / 2 - 0.04), (W, 0.24, 0.16), "car_trim")
    box(Md, (0, 2.04, 1.0), (1.3, 0.08, 0.12), "lightbar")                          # roof light bar
    door_lines(Md, W / 2 + 0.002, 0.5, 1.14, [1.2, 0.0, -1.2])
    mirrors(Md, W / 2 - 0.08, 1.38, 1.25, paint)
    wz = (-1.5, 1.5); r = 0.43
    ob = _finish_body(col, kind, Mb, Md, Mc, paint, 0.05, arch_cutters(col, W, wz, r, 0.09))
    # spare wheel on the tailgate
    from vehicles_pro import make_wheel, join, G
    sp = make_wheel(col, "spare", 0.01, -L / 2 - 0.16, 0.42, 0.26, "rim")
    sp.rotation_euler = (0.0, 0.0, math.radians(90))
    sp.location = G((0, 1.2, -L / 2 - 0.16))
    ob = join([ob, sp], kind)
    return ob, wheels_for(col, W, wz, r, 0.3, 0.16), (L, W, 2.0)

def _grand_coupe(kind, col, paint):
    L, W = 5.0, 1.95
    Mb, Md, Mc = Mesh(), Mesh(), Mesh()
    hw = _plan_hw(W, L, 0.45)
    lower = [(-2.5, 0.3), (2.4, 0.3), (2.5, 0.44), (2.48, 0.66), (2.3, 0.78), (1.1, 0.88),
             (-1.8, 0.92), (-2.45, 0.86), (-2.52, 0.6)]
    profile_solid(Mb, lower, hw, [paint], paint)
    cab = [(-1.95, 0.9), (0.95, 0.86), (0.05, 1.32), (-0.95, 1.34)]
    chw = lambda z, y: W / 2 - 0.12 - (y - 0.88) * 0.42
    profile_solid(Mc, cab, chw, ["car_glass", "car_glass", "glass_roof", "car_glass"], "car_glass")
    pillar(Md, chw, 0.9, 1.3, -0.45, 0.1)
    box(Md, (0, 0.56, L / 2 - 0.02), (0.75, 0.3, 0.06), "car_chrome")                # tall chrome grille
    for k in range(6):
        box(Md, (-0.3 + k * 0.12, 0.56, L / 2 + 0.01), (0.02, 0.28, 0.02), "car_trim")
    for s in (-1, 1):
        box(Md, (s * (W / 2 - 0.3), 0.7, L / 2 - 0.12), (0.4, 0.06, 0.06), "lightbar")
        box(Md, (s * (W / 2 - 0.3), 0.64, L / 2 - 0.12), (0.34, 0.06, 0.05), "headlight")
        box(Md, (s * (W / 2 - 0.08), 0.84, 0.0), (0.02, 0.02, 3.6), "car_chrome")
        box(Md, (s * 0.5, 0.28, -2.48), (0.18, 0.08, 0.06), "car_chrome")
    box(Md, (0, 0.78, -L / 2 + 0.03), (W - 0.15, 0.05, 0.05), "lightbar_red")
    bumper(Md, W - 0.08, -L / 2 + 0.1, 0.4, 0.26, 0.2, False)
    door_lines(Md, W / 2 + 0.002, 0.4, 0.88, [0.4, -0.95])
    _flush(Md, W / 2 + 0.006, 0.82, [0.1])
    mirrors(Md, W / 2 - 0.14, 0.98, 0.88, paint)
    wz = (-1.55, 1.6); r = 0.36
    ob = _finish_body(col, kind, Mb, Md, Mc, paint, 0.07, arch_cutters(col, W, wz, r))
    return ob, wheels_for(col, W, wz, r, 0.27, 0.13), (L, W, 1.34)

def _police_suv(kind, col, paint):
    ob, wheels, dims = _ev_crossover(kind, col, "police_white")
    from vehicles_pro import join
    M = Mesh()
    L, W = 4.7, 1.96
    for s in (-1, 1):
        box(M, (s * (W / 2 + 0.008), 0.72, -0.1), (0.012, 0.3, 3.4), "police_blue")
        box(M, (s * (W / 2 + 0.012), 0.72, 0.4), (0.012, 0.14, 1.2), "decal_white")   # "POLICE" panel
        box(M, (s * 0.28, 1.74, -0.4), (0.5, 0.1, 0.24), "siren_red" if s < 0 else "siren_blue")
    box(M, (0, 1.69, -0.4), (1.2, 0.04, 0.3), "car_trim")
    box(M, (0, 0.5, L / 2 + 0.12), (1.3, 0.3, 0.1), "car_trim")                       # push bar
    ex = M.to_object("police_extra", col)
    return join([ob, ex], kind), wheels, (L, W, 1.8)

def _ambulance(kind, col, paint):
    from vehicles_pro import _van, join
    ob, wheels, dims = _van(kind, col, "decal_white")
    M = Mesh()
    L, W = 5.0, 1.98
    for s in (-1, 1):
        box(M, (s * (W / 2 + 0.01), 0.8, -0.2), (0.012, 0.2, 4.4), "amb_red")
        for k in range(10):
            box(M, (s * (W / 2 + 0.014), 0.6, -2.2 + k * 0.45), (0.012, 0.16, 0.22), "amb_yellow" if k % 2 else "amb_red")
        box(M, (s * (W / 2 + 0.016), 1.55, -1.3), (0.012, 0.5, 0.14), "amb_red")      # red cross
        box(M, (s * (W / 2 + 0.016), 1.55, -1.3), (0.012, 0.14, 0.5), "amb_red")
        box(M, (s * 0.7, 2.24, 0.75), (0.25, 0.1, 0.18), "siren_red" if s < 0 else "siren_blue")
        box(M, (s * 0.85, 2.0, -2.5), (0.15, 0.12, 0.05), "siren_red")
    box(M, (0, 1.55, -L / 2 - 0.02), (0.14, 0.5, 0.012), "amb_red")
    box(M, (0, 1.55, -L / 2 - 0.02), (0.5, 0.14, 0.012), "amb_red")
    ex = M.to_object("amb_extra", col)
    return join([ob, ex], kind), wheels, (L, W, 2.25)

def build(kind, col, paint=None):
    mats_2026()
    paint = paint or "car_paint"
    fn = {"ev_sedan": _ev_sedan, "ev_crossover": _ev_crossover, "supercar": _supercar,
          "luxury_suv": _luxury_suv, "grand_coupe": _grand_coupe, "police_suv": _police_suv,
          "ambulance": _ambulance}[kind]
    return fn(kind, col, paint)
