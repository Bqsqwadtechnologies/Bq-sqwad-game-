"""Vehicle geometry for Landly City (Blender, via citylib.Builder).

Vehicles face +Z (Godot/glTF forward), stand on y=0 and are centred on x=0, z=0.
build_vehicle(B, kind, xf, paint) adds one vehicle to a Builder; used for the parked cars baked
into the city and for the separate traffic models exported by build_actors.py."""
import math
from citylib import material, Xf, ID, v_cross, v_sub, v_dot, v_norm

KINDS = ("sedan", "hatchback", "suv", "taxi", "van", "pickup", "bus")

def make_materials():
    material("car_paint", color=(0.85, 0.85, 0.86), rough=0.28, metal=0.55)
    material("taxi_yellow", color=(0.95, 0.72, 0.08), rough=0.3, metal=0.4)
    material("bus_paint", color=(0.10, 0.42, 0.62), rough=0.35, metal=0.35)
    material("car_glass", color=(0.05, 0.08, 0.11), rough=0.08, metal=0.6)
    material("car_trim", color=(0.05, 0.05, 0.055), rough=0.6)
    material("car_chrome", color=(0.75, 0.76, 0.78), rough=0.18, metal=1.0)
    material("tire", color=(0.03, 0.03, 0.03), rough=0.92)
    material("rim", color=(0.62, 0.63, 0.66), rough=0.3, metal=0.9)
    material("headlight", color=(1.0, 0.98, 0.9), emit_color=(1.0, 0.95, 0.85), emit=2.5, rough=0.2)
    material("taillight", color=(0.7, 0.04, 0.03), emit_color=(1.0, 0.08, 0.05), emit=1.6, rough=0.3)
    material("indicator", color=(1.0, 0.55, 0.05), emit_color=(1.0, 0.5, 0.05), emit=0.8, rough=0.3)
    material("plate", color=(0.92, 0.92, 0.88), rough=0.6)
    material("bus_sign", color=(0.05, 0.05, 0.05), emit_color=(1.0, 0.62, 0.1), emit=2.0)
    material("white_roof", color=(0.92, 0.92, 0.9), rough=0.5)
    material("taxi_sign", color=(1.0, 0.95, 0.75), emit_color=(1.0, 0.9, 0.6), emit=1.5)

def solid_profile(B, prof, hw_of_y, mats_edges, cap_mat, xf):
    """Extrude a convex side profile [(z, y), ...] (counter-clockwise seen from +X) across X.
    hw_of_y(y) gives the half width at height y (lets cabins taper inward).
    mats_edges[i] is the material of the strip from point i to i+1 (None = skip)."""
    n = len(prof)
    R = [xf.pt((hw_of_y(y), y, z)) for (z, y) in prof]
    L = [xf.pt((-hw_of_y(y), y, z)) for (z, y) in prof]
    cen = xf.pt((0, sum(p[1] for p in prof) / n, sum(p[0] for p in prof) / n))
    B.poly(R, cap_mat, outward=xf.dir((1, 0, 0)))
    B.poly(list(reversed(L)), cap_mat, outward=xf.dir((-1, 0, 0)))
    for i in range(n):
        m = mats_edges[i % len(mats_edges)]
        if m is None:
            continue
        j = (i + 1) % n
        q = [L[i], L[j], R[j], R[i]]
        mid = [(q[0][k] + q[2][k]) / 2 for k in range(3)]
        B.poly(q, m, outward=v_sub(mid, cen))

def wheel(B, x, z, r, w, xf, sides=12):
    """Wheel with axle along X: tread, sidewalls and a rim disc on the outside."""
    out = 1 if x > 0 else -1
    x_in, x_out = x - out * w / 2, x + out * w / 2
    ring = [(r * math.cos(2 * math.pi * k / sides), r * math.sin(2 * math.pi * k / sides)) for k in range(sides)]
    c = xf.pt((x, r, z))
    for k in range(sides):
        a, b = ring[k], ring[(k + 1) % sides]
        q = [xf.pt((x_in, r + a[1], z + a[0])), xf.pt((x_in, r + b[1], z + b[0])),
             xf.pt((x_out, r + b[1], z + b[0])), xf.pt((x_out, r + a[1], z + a[0]))]
        mid = xf.pt((x, r + (a[1] + b[1]) / 2, z + (a[0] + b[0]) / 2))
        B.poly(q, "tire", outward=v_sub(mid, c))
    B.poly([xf.pt((x_out, r + p[1], z + p[0])) for p in ring], "tire", outward=xf.dir((out, 0, 0)))
    B.poly([xf.pt((x_in, r + p[1], z + p[0])) for p in ring], "tire", outward=xf.dir((-out, 0, 0)))
    rr = r * 0.62
    B.poly([xf.pt((x_out + out * 0.006, r + p[1] * rr / r, z + p[0] * rr / r)) for p in ring], "rim", outward=xf.dir((out, 0, 0)))

def side_card(B, x, z0, z1, y0, y1, mat, xf):
    """Thin decal on the left (x<0) or right (x>0) side of a body."""
    s = 1 if x > 0 else -1
    pts = [xf.pt((x, y0, z0)), xf.pt((x, y0, z1)), xf.pt((x, y1, z1)), xf.pt((x, y1, z0))]
    B.poly(pts, mat, outward=xf.dir((s, 0, 0)))

def end_card(B, z, x0, x1, y0, y1, mat, xf):
    s = 1 if z > 0 else -1
    pts = [xf.pt((x0, y0, z)), xf.pt((x1, y0, z)), xf.pt((x1, y1, z)), xf.pt((x0, y1, z))]
    B.poly(pts, mat, outward=xf.dir((0, 0, s)))

def car_lights(B, L, W, y, xf, front_z=None, rear_z=None):
    fz = front_z if front_z is not None else L / 2 + 0.012
    rz = rear_z if rear_z is not None else -L / 2 - 0.012
    for s in (-1, 1):
        end_card(B, fz, s * (W / 2 - 0.42), s * (W / 2 - 0.08), y, y + 0.13, "headlight", xf)
        end_card(B, rz, s * (W / 2 - 0.4), s * (W / 2 - 0.06), y + 0.02, y + 0.16, "taillight", xf)
    end_card(B, fz, -0.38, 0.38, y - 0.04, y + 0.12, "car_trim", xf)    # grille
    end_card(B, rz + 0.001 * (-1), -0.26, 0.26, y - 0.2, y - 0.06, "plate", xf)
    end_card(B, fz + 0.001, -0.26, 0.26, y - 0.24, y - 0.12, "plate", xf)

def mirrors(B, W, y, z, paint, xf):
    for s in (-1, 1):
        B.box((s * (W / 2 + 0.08), y, z), (0.16, 0.12, 0.08), {"side": paint, "top": paint, "bottom": None}, xf=xf)

def build_vehicle(B, kind, xf=ID, paint=None):
    """Returns (length, width, height) of the vehicle built."""
    if kind == "taxi":
        paint = "taxi_yellow"
    elif kind == "bus":
        paint = "bus_paint"
    paint = paint or "car_paint"
    if kind in ("sedan", "taxi"):
        L, W = 4.5, 1.82
        lower = [(-L / 2, 0.3), (L / 2 - 0.1, 0.3), (L / 2, 0.55), (L / 2 - 0.08, 0.76), (1.05, 0.93), (-1.55, 0.97), (-L / 2 + 0.05, 0.9), (-L / 2, 0.55)]
        solid_profile(B, lower, lambda y: W / 2, [ "car_trim", paint, paint, paint, paint, paint, paint, paint], paint, xf)
        cab = [(-1.5, 0.96), (1.0, 0.93), (0.12, 1.43), (-0.95, 1.44)]
        solid_profile(B, cab, lambda y: W / 2 - 0.06 - (y - 0.93) * 0.3, [None, "car_glass", paint, "car_glass"], "car_glass", xf)
        for s in (-1, 1):  # door seams and sill
            side_card(B, s * (W / 2 + 0.003), 0.05, 0.08, 0.38, 0.92, "car_trim", xf)
            side_card(B, s * (W / 2 + 0.003), -1.05, -1.02, 0.38, 0.94, "car_trim", xf)
            side_card(B, s * (W / 2 + 0.003), -1.6, 1.6, 0.3, 0.38, "car_trim", xf)
            side_card(B, s * (W / 2 + 0.004), 0.45, 0.62, 0.78, 0.8, "car_chrome", xf)
            side_card(B, s * (W / 2 + 0.004), -0.6, -0.43, 0.78, 0.8, "car_chrome", xf)
        car_lights(B, L, W, 0.62, xf)
        mirrors(B, W, 1.0, 0.95, paint, xf)
        for sx in (-1, 1):
            for sz in (-1.38, 1.38):
                wheel(B, sx * (W / 2 - 0.1), sz, 0.33, 0.24, xf)
        if kind == "taxi":
            B.box((0, 1.52, -0.4), (0.9, 0.18, 0.32), {"side": "taxi_sign", "top": "taxi_yellow", "bottom": None}, xf=xf)
            for s in (-1, 1):
                side_card(B, s * (W / 2 + 0.004), -1.4, 1.2, 0.55, 0.62, "car_trim", xf)
        return (L, W, 1.45)
    if kind == "hatchback":
        L, W = 3.95, 1.76
        lower = [(-L / 2, 0.3), (L / 2 - 0.1, 0.3), (L / 2, 0.55), (L / 2 - 0.1, 0.76), (0.95, 0.92), (-L / 2 + 0.05, 0.98), (-L / 2, 0.55)]
        solid_profile(B, lower, lambda y: W / 2, ["car_trim", paint, paint, paint, paint, paint, paint], paint, xf)
        cab = [(-L / 2 + 0.08, 0.97), (0.9, 0.92), (0.05, 1.48), (-L / 2 + 0.2, 1.48)]
        solid_profile(B, cab, lambda y: W / 2 - 0.06 - (y - 0.92) * 0.25, [None, "car_glass", paint, "car_glass"], "car_glass", xf)
        for s in (-1, 1):
            side_card(B, s * (W / 2 + 0.003), -0.15, -0.12, 0.38, 0.95, "car_trim", xf)
            side_card(B, s * (W / 2 + 0.003), -1.4, 1.4, 0.3, 0.38, "car_trim", xf)
        car_lights(B, L, W, 0.62, xf)
        mirrors(B, W, 1.0, 0.85, paint, xf)
        for sx in (-1, 1):
            for sz in (-1.22, 1.22):
                wheel(B, sx * (W / 2 - 0.1), sz, 0.31, 0.22, xf)
        return (L, W, 1.48)
    if kind == "suv":
        L, W = 4.75, 1.95
        lower = [(-L / 2, 0.42), (L / 2 - 0.1, 0.42), (L / 2, 0.7), (L / 2 - 0.1, 1.0), (1.2, 1.12), (-L / 2 + 0.05, 1.14), (-L / 2, 0.7)]
        solid_profile(B, lower, lambda y: W / 2, ["car_trim", paint, paint, paint, paint, paint, paint], paint, xf)
        cab = [(-L / 2 + 0.1, 1.13), (1.15, 1.12), (0.45, 1.8), (-L / 2 + 0.2, 1.8)]
        solid_profile(B, cab, lambda y: W / 2 - 0.05 - (y - 1.12) * 0.15, [None, "car_glass", paint, "car_glass"], "car_glass", xf)
        for s in (-1, 1):
            B.box((s * 0.72, 1.86, -0.3), (0.05, 0.06, 2.6), "car_trim", xf=xf)     # roof rails
            side_card(B, s * (W / 2 + 0.003), -L / 2 + 0.3, L / 2 - 0.3, 0.42, 0.56, "car_trim", xf)
            side_card(B, s * (W / 2 + 0.003), 0.15, 0.18, 0.56, 1.12, "car_trim", xf)
            side_card(B, s * (W / 2 + 0.003), -1.0, -0.97, 0.56, 1.14, "car_trim", xf)
        car_lights(B, L, W, 0.86, xf)
        mirrors(B, W, 1.25, 1.1, paint, xf)
        for sx in (-1, 1):
            for sz in (-1.48, 1.48):
                wheel(B, sx * (W / 2 - 0.1), sz, 0.4, 0.28, xf)
        return (L, W, 1.86)
    if kind == "van":
        L, W = 5.0, 1.98
        lower = [(-L / 2, 0.38), (L / 2 - 0.1, 0.38), (L / 2, 0.7), (L / 2 - 0.15, 1.0), (1.6, 1.12), (-L / 2, 1.12)]
        solid_profile(B, lower, lambda y: W / 2, ["car_trim", paint, paint, paint, paint, paint], paint, xf)
        cab = [(-L / 2, 1.11), (1.6, 1.11), (1.0, 2.15), (-L / 2, 2.15)]
        solid_profile(B, cab, lambda y: W / 2 - 0.02, [None, "car_glass", paint, paint], paint, xf)
        for s in (-1, 1):
            side_card(B, s * (W / 2 - 0.015), 0.4, 1.35, 1.25, 1.95, "car_glass", xf)
            side_card(B, s * (W / 2 + 0.003), -0.4, -0.37, 0.4, 2.1, "car_trim", xf)
            side_card(B, s * (W / 2 + 0.004), -2.2, -0.6, 1.3, 1.75, "car_trim", xf) if s < 0 else None
        car_lights(B, L, W, 0.82, xf)
        mirrors(B, W, 1.35, 1.4, paint, xf)
        for sx in (-1, 1):
            for sz in (-1.6, 1.6):
                wheel(B, sx * (W / 2 - 0.1), sz, 0.36, 0.25, xf)
        return (L, W, 2.15)
    if kind == "pickup":
        L, W = 5.2, 1.95
        lower = [(-L / 2, 0.45), (L / 2 - 0.1, 0.45), (L / 2, 0.75), (L / 2 - 0.1, 1.05), (1.5, 1.15), (-L / 2, 1.15)]
        solid_profile(B, lower, lambda y: W / 2, ["car_trim", paint, paint, paint, None, paint], paint, xf)
        # bed: floor slightly lower and dark, cabin front half
        B.box((0, 1.05, -1.25), (W - 0.2, 0.04, 2.5), "car_trim", xf=xf)
        cab = [(-0.25, 1.14), (1.45, 1.14), (0.75, 1.85), (-0.2, 1.85)]
        solid_profile(B, cab, lambda y: W / 2 - 0.06, [None, "car_glass", paint, "car_glass"], "car_glass", xf)
        B.box((0, 1.15 + 0.005, 0.6), (W, 0.01, 1.8), paint, xf=xf)
        for s in (-1, 1):
            side_card(B, s * (W / 2 + 0.003), -L / 2 + 0.2, L / 2 - 0.2, 0.45, 0.58, "car_trim", xf)
            side_card(B, s * (W / 2 + 0.003), 0.55, 0.58, 0.58, 1.14, "car_trim", xf)
        car_lights(B, L, W, 0.9, xf)
        mirrors(B, W, 1.3, 1.3, paint, xf)
        for sx in (-1, 1):
            for sz in (-1.7, 1.6):
                wheel(B, sx * (W / 2 - 0.1), sz, 0.42, 0.3, xf)
        return (L, W, 1.85)
    if kind == "bus":
        L, W, H = 11.5, 2.5, 3.1
        body = [(-L / 2, 0.35), (L / 2, 0.35), (L / 2, H - 0.1), (L / 2 - 0.15, H), (-L / 2 + 0.1, H), (-L / 2, H - 0.1)]
        solid_profile(B, body, lambda y: W / 2, ["car_trim", paint, paint, "white_roof", paint, paint], paint, xf)
        for s in (-1, 1):
            side_card(B, s * (W / 2 + 0.004), -L / 2 + 0.4, L / 2 - 1.2, 1.35, 2.6, "car_glass", xf)
            side_card(B, s * (W / 2 + 0.005), -L / 2, L / 2, 0.35, 0.65, "car_trim", xf)
            side_card(B, s * (W / 2 + 0.006), -L / 2 + 0.3, L / 2 - 0.3, 2.75, 2.85, "white_roof", xf)
            for zw in range(-4, 5, 2):
                side_card(B, s * (W / 2 + 0.006), zw - 0.04, zw + 0.04, 1.35, 2.6, paint, xf)
        side_card(B, W / 2 + 0.006, 3.6, 4.6, 0.5, 2.7, "car_glass", xf)     # front door (kerb side)
        side_card(B, W / 2 + 0.006, -1.0, 0.1, 0.5, 2.7, "car_glass", xf)    # rear door
        end_card(B, L / 2 + 0.006, -1.1, 1.1, 1.2, 2.6, "car_glass", xf)
        end_card(B, L / 2 + 0.008, -0.9, 0.9, 2.66, 2.92, "bus_sign", xf)
        end_card(B, -L / 2 - 0.006, -1.0, 1.0, 1.8, 2.6, "car_glass", xf)
        car_lights(B, L, W, 0.7, xf)
        for sx in (-1, 1):
            for sz in (-3.6, 3.9):
                wheel(B, sx * (W / 2 - 0.15), sz, 0.5, 0.32, xf)
        return (L, W, H)
    raise ValueError(kind)
