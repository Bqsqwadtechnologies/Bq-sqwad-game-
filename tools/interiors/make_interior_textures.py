"""Seamless PBR textures for the Landly home / office interiors (albedo + normal map), 512x512.
Run: python3 tools/interiors/make_interior_textures.py assets/world/interiors/textures"""
import sys, os, numpy as np
from PIL import Image
OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/itex"
os.makedirs(OUT, exist_ok=True)
N = 512
rng = np.random.default_rng(77)

def noise(scale, octaves=4, seed=0):
    """Tileable value noise (sum of octaves)."""
    r = np.random.default_rng(seed)
    out = np.zeros((N, N))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        s = max(1, int(scale * 2 ** o))
        g = r.random((s, s))
        # bicubic-ish upsample with wrap
        img = Image.fromarray((g * 255).astype(np.uint8))
        big = np.asarray(img.resize((N, N), Image.BICUBIC), dtype=float) / 255.0
        # make tileable: blend with rolled copy
        out += amp * big
        tot += amp
        amp *= 0.5
    out /= tot
    return (out - out.min()) / (out.max() - out.min() + 1e-6)

def tile_fix(a):
    # cross-fade edges so the map tiles without a seam
    w = N // 8
    b = a.copy()
    rx = np.roll(a, N // 2, axis=1); ry = np.roll(a, N // 2, axis=0)
    t = np.clip(np.abs(np.linspace(-1, 1, N)) * 4 - 3, 0, 1)
    tx = t[None, :] if a.ndim == 2 else t[None, :, None]
    ty = t[:, None] if a.ndim == 2 else t[:, None, None]
    b = b * (1 - tx) + rx * tx
    b = b * (1 - ty) + np.roll(b, N // 2, axis=0) * ty
    return b

def normal_from(h, strength=4.0):
    dx = np.roll(h, -1, 1) - np.roll(h, 1, 1)
    dy = np.roll(h, -1, 0) - np.roll(h, 1, 0)
    nx, ny, nz = -dx * strength, -dy * strength, np.ones_like(h)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    n = np.stack([nx / l, ny / l, nz / l], -1)
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)

def save(name, rgb, height, strength=4.0):
    rgb = np.clip(rgb, 0, 1)
    Image.fromarray((rgb * 255).astype(np.uint8)).save(os.path.join(OUT, name + "_albedo.png"))
    Image.fromarray(normal_from(height, strength)).save(os.path.join(OUT, name + "_normal.png"))

def col(c): return np.array(c, dtype=float)[None, None, :] / 255.0

def planks(base, dark, plank_w=64, seed=1):
    y, x = np.mgrid[0:N, 0:N]
    row = x // plank_w
    off = (row * 197) % N
    yy = (y + off) % N
    plank_len = 256
    seg = yy // plank_len
    pid = row * 7 + seg
    tone = (np.sin(pid * 12.9898) * 43758.5453) % 1.0
    grain_n = noise(6, 3, seed)
    grain = np.sin((x % plank_w) * 0.35 + grain_n * 18 + np.sin(yy * 0.02 + pid) * 2.0) * 0.5 + 0.5
    v = 0.55 + 0.25 * grain + 0.25 * (tone - 0.5)
    rgb = col(base) * v[..., None] + col(dark) * (1 - v[..., None]) * 0.35
    gap = ((x % plank_w) < 2) | ((yy % plank_len) < 2)
    rgb[gap] *= 0.35
    h = grain * 0.25 - gap.astype(float)
    return rgb, h

o, h = planks((196, 150, 102), (90, 55, 30), seed=3); save("oak_floor", o, h, 3.0)
o, h = planks((122, 78, 48), (40, 22, 12), plank_w=86, seed=5); save("walnut_floor", o, h, 3.0)

def marble(base, vein, seed=9, tiles=0):
    n = noise(3, 6, seed)
    y, x = np.mgrid[0:N, 0:N]
    v = np.abs(np.sin((x + y) * 0.012 + n * 9.0))
    v = v ** 0.18
    rgb = col(base) * v[..., None] + col(vein) * (1 - v[..., None])
    rgb *= (0.94 + 0.06 * noise(16, 2, seed + 1))[..., None]
    h = (1 - v) * 0.2
    if tiles:
        g = ((x % (N // tiles)) < 2) | ((y % (N // tiles)) < 2)
        rgb[g] = col((200, 198, 192))[0, 0]
        h = h - g.astype(float) * 0.8
    return rgb, h
o, h = marble((236, 234, 230), (120, 120, 126), 9, tiles=2); save("marble_tile", tile_fix(o), tile_fix(h), 2.5)
o, h = marble((40, 40, 44), (150, 150, 150), 11); save("granite_dark", tile_fix(o), tile_fix(h), 1.5)

def tiles(base, grout, n_t=8, seed=4):
    y, x = np.mgrid[0:N, 0:N]
    s = N // n_t
    g = ((x % s) < 3) | ((y % s) < 3)
    v = 0.92 + 0.08 * noise(10, 2, seed)
    rgb = col(base) * v[..., None]
    rgb[g] = col(grout)[0, 0]
    h = -g.astype(float) + noise(30, 1, seed) * 0.05
    return rgb, h
o, h = tiles((232, 236, 238), (170, 170, 168), 8); save("subway_tile", o, h, 3.0)

def fabric(base, seed=6, weave=3):
    y, x = np.mgrid[0:N, 0:N]
    w = (np.sin(x * np.pi / weave) * np.sin(y * np.pi / weave)) * 0.5 + 0.5
    n = noise(24, 3, seed)
    v = 0.82 + 0.1 * w + 0.12 * (n - 0.5)
    return col(base) * v[..., None], w * 0.3 + n * 0.2
for name, c in (("fabric_grey", (128, 128, 132)), ("fabric_navy", (38, 52, 86)), ("fabric_sand", (196, 178, 150)),
                ("fabric_green", (64, 92, 74))):
    o, h = fabric(c, seed=hash(name) % 100); save(name, o, h, 2.0)

def plaster(base, seed=8):
    n = noise(8, 5, seed)
    v = 0.95 + 0.06 * (n - 0.5)
    return col(base) * v[..., None], n * 0.25
o, h = plaster((236, 230, 220)); save("plaster", o, h, 1.2)

def leather(base, seed=12):
    n = noise(40, 3, seed)
    cr = np.abs(noise(20, 2, seed + 3) - 0.5) < 0.02
    v = 0.85 + 0.15 * n
    rgb = col(base) * v[..., None]
    rgb[cr] *= 0.8
    return rgb, n * 0.3 - cr.astype(float) * 0.2
o, h = leather((92, 56, 34)); save("leather_brown", o, h, 2.0)
o, h = leather((30, 30, 32), 14); save("leather_black", o, h, 2.0)

def carpet(base, seed=15):
    n = noise(60, 2, seed); m = noise(6, 3, seed + 1)
    v = 0.8 + 0.15 * n + 0.08 * (m - 0.5)
    return col(base) * v[..., None], n * 0.4
o, h = carpet((176, 160, 140)); save("rug_wool", o, h, 2.0)

def brushed(base, seed=16):
    y, x = np.mgrid[0:N, 0:N]
    s = np.asarray(Image.fromarray((rng.random((N, 4)) * 255).astype(np.uint8)).resize((N, N), Image.BILINEAR), float) / 255
    v = 0.9 + 0.1 * s
    return col(base) * v[..., None], s * 0.1
o, h = brushed((200, 202, 206)); save("steel_brushed", o, h, 1.0)
print("textures ->", OUT, len(os.listdir(OUT)))

def veneer(base, dark, seed=21):
    """Continuous wood grain for furniture (no plank gaps)."""
    y, x = np.mgrid[0:N, 0:N]
    n = noise(4, 4, seed)
    g = np.sin(x * 0.09 + n * 14.0 + np.sin(y * 0.012) * 3.0) * 0.5 + 0.5
    fine = noise(64, 1, seed + 2)
    v = 0.6 + 0.28 * g + 0.12 * fine
    rgb = col(base) * v[..., None] + col(dark) * (1 - v[..., None]) * 0.3
    return tile_fix(rgb), tile_fix(g * 0.15)
o, h = veneer((190, 146, 100), (90, 55, 30)); save("oak_veneer", o, h, 1.5)
o, h = veneer((110, 70, 44), (40, 22, 12), 23); save("walnut_veneer", o, h, 1.5)
print("veneers done")
