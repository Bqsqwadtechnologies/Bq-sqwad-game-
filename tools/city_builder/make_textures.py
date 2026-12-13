"""Paints the Landly City texture set (facades, ground, signs, foliage) with Pillow.
Run: python3 make_textures.py <out_dir>
Every texture is original and procedural, styled after the Landly City reference photos
(cream apartment blocks with balconies, blue-gold glass towers, palm boulevards)."""
import sys, os, random, math
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = sys.argv[1] if len(sys.argv) > 1 else "textures"
os.makedirs(OUT, exist_ok=True)
FONT_DIR = None
for d in ["/usr/share/fonts/truetype/dejavu"]:
    if os.path.isdir(d):
        FONT_DIR = d
def font(size, bold=True, serif=False):
    names = (["DejaVuSerif-Bold.ttf"] if serif else ["DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"])
    for n in names:
        for d in [FONT_DIR or "", "/usr/share/fonts/truetype/dejavu"]:
            p = os.path.join(d, n)
            if os.path.exists(p):
                return ImageFont.truetype(p, size)
    return ImageFont.load_default()

def noise(im, amount=10, seed=1):
    r = random.Random(seed)
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            p = px[x, y]
            n = r.randint(-amount, amount)
            px[x, y] = tuple(max(0, min(255, c + n)) for c in p[:3]) + tuple(p[3:])
    return im

def save(im, name):
    im.save(os.path.join(OUT, name), optimize=True)

def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))

# ---------------------------------------------------------------- apartment facade
# One tile = 4 bays x 4 floors. Bay 3.5 m, floor 3.2 m -> tile covers 14 m x 12.8 m.
def apartment(name, wall, frame, seed, lit_chance=0.35):
    W, H = 1024, 936  # keeps 14:12.8 ratio
    r = random.Random(seed)
    im = Image.new("RGB", (W, H), wall)
    em = Image.new("RGB", (W, H), (0, 0, 0))
    d = ImageDraw.Draw(im); de = ImageDraw.Draw(em)
    bw, fh = W / 4, H / 4
    for fy in range(4):
        for bx in range(4):
            x0, y0 = bx * bw, fy * fh
            # big window / balcony door
            wx0, wx1 = x0 + bw * 0.12, x0 + bw * 0.88
            wy0, wy1 = y0 + fh * 0.16, y0 + fh * 0.86
            d.rectangle([wx0 - 6, wy0 - 6, wx1 + 6, wy1 + 6], fill=frame)
            lit = r.random() < lit_chance
            top = (40, 58, 74) if not lit else (255, 214, 150)
            bot = (22, 32, 44) if not lit else (226, 160, 92)
            for yy in range(int(wy0), int(wy1)):
                t = (yy - wy0) / (wy1 - wy0)
                d.line([wx0, yy, wx1, yy], fill=lerp(top, bot, t))
                if lit:
                    de.line([wx0, yy, wx1, yy], fill=lerp((255, 200, 130), (200, 130, 70), t))
            # mullions
            for k in (1, 2):
                mx = wx0 + (wx1 - wx0) * k / 3
                d.line([mx, wy0, mx, wy1], fill=frame, width=5)
                de.line([mx, wy0, mx, wy1], fill=(0, 0, 0), width=5)
            # sky reflection streak on unlit glass
            if not lit:
                d.polygon([(wx0 + 10, wy1), (wx0 + 50, wy0), (wx0 + 80, wy0), (wx0 + 40, wy1)], fill=(64, 86, 104))
            # slab edge (balconies are real geometry, this is the shadow line under them)
            d.rectangle([x0, y0 + fh - 10, x0 + bw, y0 + fh], fill=lerp(wall, (90, 80, 70), 0.45))
    noise(im, 6, seed)
    im = im.filter(ImageFilter.SMOOTH)
    save(im, name + "_albedo.png"); save(em, name + "_emission.png")

apartment("facade_cream", (232, 222, 204), (70, 70, 72), 11)
apartment("facade_white", (240, 238, 232), (50, 52, 56), 12, 0.3)
apartment("facade_sand", (214, 192, 160), (88, 72, 58), 13, 0.4)
apartment("facade_terracotta", (196, 140, 108), (60, 48, 42), 14, 0.35)
# batch 2 (Dec 2026): colourful beach houses (photo 12), red-brick precinct (17), hospital white-blue (18)
apartment("facade_pink", (236, 168, 176), (250, 250, 248), 31, 0.35)
apartment("facade_yellow", (244, 206, 96), (250, 250, 248), 32, 0.35)
apartment("facade_blue", (120, 176, 222), (250, 250, 248), 33, 0.35)
apartment("facade_mint", (150, 214, 186), (250, 250, 248), 34, 0.35)
apartment("facade_coral", (240, 132, 98), (250, 250, 248), 35, 0.35)
apartment("facade_brick", (150, 72, 52), (238, 232, 220), 36, 0.3)
apartment("facade_grey", (176, 180, 186), (40, 44, 50), 37, 0.4)

# ---------------------------------------------------------------- glass tower facade
def glass(name, top, bot, mull, seed, lit_chance=0.25):
    W = H = 1024  # 8 panels x 8 floors, 1.75 m x 3.6 m -> 14 m x 28.8 m (non-square UV handled in Blender)
    r = random.Random(seed)
    im = Image.new("RGB", (W, H)); em = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(im); de = ImageDraw.Draw(em)
    for y in range(H):
        t = y / H
        d.line([0, y, W, y], fill=lerp(top, bot, t))
    # sky reflection gradient blobs
    for _ in range(6):
        cx, cy, rr = r.randint(0, W), r.randint(0, H), r.randint(120, 300)
        blob = Image.new("L", (W, H), 0)
        ImageDraw.Draw(blob).ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=60)
        blob = blob.filter(ImageFilter.GaussianBlur(80))
        im = Image.composite(Image.new("RGB", (W, H), (255, 230, 190)), im, blob)
    d = ImageDraw.Draw(im)
    pw, ph = W / 8, H / 8
    for fy in range(8):
        for bx in range(8):
            if r.random() < lit_chance:
                x0, y0 = bx * pw + 4, fy * ph + 14
                de.rectangle([x0, y0, x0 + pw - 8, y0 + ph - 26], fill=(250, 220, 170))
                d.rectangle([x0, y0, x0 + pw - 8, y0 + ph - 26], fill=lerp(d.im.getpixel((int(x0), int(y0))) if False else top, (255, 220, 160), 0.55))
    for bx in range(9):
        d.line([bx * pw, 0, bx * pw, H], fill=mull, width=5)
    for fy in range(9):
        d.rectangle([0, fy * ph - 7, W, fy * ph + 7], fill=mull)
    save(im, name + "_albedo.png"); save(em, name + "_emission.png")

glass("glass_blue", (120, 165, 205), (36, 62, 96), (48, 54, 62), 21)
glass("glass_gold", (230, 196, 140), (110, 84, 56), (60, 52, 44), 22)
glass("glass_teal", (120, 190, 196), (30, 72, 84), (40, 48, 52), 23)

# ---------------------------------------------------------------- shopfront (ground floor) 4 shops across 16 m x 4.5 m
def shopfront():
    W, H = 1024, 288
    im = Image.new("RGB", (W, H), (60, 58, 56)); em = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(im); de = ImageDraw.Draw(em)
    names = ["CAFE", "FASHION", "PHARMACY", "TECH"]
    cols = [(196, 120, 60), (180, 60, 90), (40, 150, 110), (40, 120, 200)]
    sw = W / 4
    f = font(30)
    for i in range(4):
        x0 = i * sw
        d.rectangle([x0 + 10, 70, x0 + sw - 10, H - 6], fill=(30, 34, 38))
        for y in range(80, H - 10):
            t = (y - 80) / (H - 90)
            c = lerp((255, 222, 170), (210, 150, 90), t)
            d.line([x0 + 18, y, x0 + sw - 18, y], fill=c)
            de.line([x0 + 18, y, x0 + sw - 18, y], fill=lerp((230, 190, 130), (150, 100, 60), t))
        d.line([x0 + sw / 2, 80, x0 + sw / 2, H - 10], fill=(30, 34, 38), width=6)
        d.rectangle([x0 + 10, 12, x0 + sw - 10, 62], fill=cols[i])
        de.rectangle([x0 + 10, 12, x0 + sw - 10, 62], fill=tuple(int(c * 0.6) for c in cols[i]))
        tw = d.textlength(names[i], font=f)
        d.text((x0 + sw / 2 - tw / 2, 18), names[i], fill=(255, 255, 255), font=f)
        de.text((x0 + sw / 2 - tw / 2, 18), names[i], fill=(255, 255, 255), font=f)
    save(im, "shopfront_albedo.png"); save(em, "shopfront_emission.png")
shopfront()

# ---------------------------------------------------------------- ground materials (tile every 8 m)
def asphalt():
    W = 512
    r = random.Random(3)
    im = Image.new("RGB", (W, W), (54, 56, 60))
    px = im.load()
    for y in range(W):
        for x in range(W):
            n = r.randint(-14, 14)
            px[x, y] = (54 + n, 56 + n, 60 + n)
    im = im.filter(ImageFilter.GaussianBlur(0.7))
    save(im, "asphalt_albedo.png")
asphalt()

def pavers(name, base, joint, size=8, seed=4):
    W = 512
    r = random.Random(seed)
    im = Image.new("RGB", (W, W), joint); d = ImageDraw.Draw(im)
    s = W / size
    for j in range(size):
        off = (s / 2) if j % 2 else 0
        for i in range(-1, size + 1):
            x0 = i * s + off
            v = r.randint(-12, 12)
            d.rectangle([x0 + 2, j * s + 2, x0 + s - 2, j * s + s - 2], fill=tuple(c + v for c in base))
    noise(im, 5, seed)
    save(im, name + "_albedo.png")
pavers("sidewalk", (196, 188, 172), (150, 142, 130))
pavers("plaza", (220, 214, 202), (170, 162, 150), 4, 5)
pavers("hq_floor", (52, 60, 72), (20, 120, 170), 4, 6)

def grass():
    W = 512
    r = random.Random(7)
    im = Image.new("RGB", (W, W), (84, 128, 58)); px = im.load()
    for y in range(W):
        for x in range(W):
            n = r.randint(-18, 18)
            px[x, y] = (84 + n // 2, 128 + n, 58 + n // 3)
    im = im.filter(ImageFilter.GaussianBlur(1.0))
    save(im, "grass_albedo.png")
grass()

def track():
    W = 512
    im = Image.new("RGB", (W, W), (176, 72, 54))
    noise(im, 12, 8)
    save(im, "track_albedo.png")
track()

# ---------------------------------------------------------------- foliage cards with alpha
def palm_frond():
    W, H = 512, 128
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    # midrib along x
    for i in range(0, 60):
        t = i / 60
        x = 20 + t * (W - 40)
        L = 52 * math.sin(math.pi * min(1, t * 1.15)) + 6
        for side in (-1, 1):
            d.line([x, H / 2, x + 22, H / 2 + side * L], fill=(46 + int(30 * t), 110 + int(30 * t), 40, 255), width=5)
    d.line([20, H / 2, W - 20, H / 2], fill=(110, 100, 50, 255), width=5)
    save(im, "palm_frond.png")
palm_frond()

def leaves():
    W = 512
    r = random.Random(9)
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for _ in range(900):
        x, y = r.randint(10, W - 10), r.randint(10, W - 10)
        if (x - W / 2) ** 2 + (y - W / 2) ** 2 > (W / 2 - 14) ** 2:
            continue
        g = r.randint(90, 150)
        d.ellipse([x - 9, y - 6, x + 9, y + 6], fill=(40 + g // 4, g, 40, 255))
    save(im, "leaves.png")
leaves()

# ---------------------------------------------------------------- signs
def sign(name, title, sub, W, H, bg, fg, serif=True, glow=(255, 214, 140)):
    im = Image.new("RGB", (W, H), bg); em = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(im); de = ImageDraw.Draw(em)
    f1 = font(int(H * 0.42), serif=serif); f2 = font(int(H * 0.14), serif=serif)
    tw = d.textlength(title, font=f1)
    d.text((W / 2 - tw / 2, H * 0.12), title, fill=fg, font=f1)
    de.text((W / 2 - tw / 2, H * 0.12), title, fill=glow, font=f1)
    if sub:
        sw = d.textlength(sub, font=f2)
        d.text((W / 2 - sw / 2, H * 0.68), sub, fill=fg, font=f2)
        de.text((W / 2 - sw / 2, H * 0.68), sub, fill=glow, font=f2)
        d.line([W * 0.18, H * 0.64, W * 0.82, H * 0.64], fill=fg, width=3)
    save(im, name + "_albedo.png"); save(em, name + "_emission.png")

sign("sign_gate", "LANDLY CITY", "W E L C O M E   H O M E", 1024, 256, (34, 30, 26), (236, 200, 130))
sign("sign_college", "LANDLY COLLEGE", None, 1024, 160, (40, 40, 44), (240, 240, 240), glow=(230, 230, 230))
sign("sign_hq", "BQ SQWAD", "H E A D Q U A R T E R S", 1024, 256, (14, 20, 30), (90, 220, 255), serif=False, glow=(60, 200, 255))
sign("sign_hills", "LANDLY", None, 1024, 256, (0, 0, 0), (245, 245, 240), serif=False, glow=(0, 0, 0))
sign("sign_bus", "Landly City", "ELECTRIC  MOBILITY", 512, 128, (240, 244, 248), (30, 90, 160), serif=False, glow=(0, 0, 0))
sign("sign_arena", "TACTICAL ARENA", None, 1024, 160, (30, 36, 30), (120, 240, 140), serif=False, glow=(80, 220, 110))
sign("sign_defence", "LANDLY DEFENCE", None, 1024, 160, (32, 38, 34), (230, 230, 220), serif=False, glow=(200, 200, 190))
sign("sign_mall", "BOULEVARD MARKET", None, 1024, 160, (30, 26, 22), (255, 200, 100), serif=False)
# batch 2 signs (one per photo place)
sign("sign_dailymart", "DAILY MART", "OPEN 24 HOURS", 1024, 200, (200, 30, 36), (255, 255, 255), serif=False, glow=(255, 240, 240))
sign("sign_financial", "FINANCIAL DISTRICT", None, 1024, 160, (20, 40, 70), (255, 255, 255), serif=False, glow=(230, 240, 255))
sign("sign_plaza", "CENTRAL PLAZA", None, 1024, 160, (20, 40, 70), (255, 255, 255), serif=False, glow=(230, 240, 255))
sign("sign_landly_big", "LANDLY CITY", None, 1024, 200, (10, 14, 22), (255, 255, 255), serif=False, glow=(255, 255, 255))
sign("sign_casino", "LANDLY CITY CASINO", "& HOTEL", 1024, 256, (40, 6, 40), (255, 80, 210), serif=False, glow=(255, 60, 200))
sign("sign_hotel", "HOTEL", None, 512, 160, (10, 10, 30), (90, 200, 255), serif=False, glow=(80, 190, 255))
sign("sign_library", "LANDLY COLLEGE LIBRARY", None, 1024, 160, (60, 50, 40), (250, 240, 220), glow=(250, 230, 190))
sign("sign_police", "LANDLY CITY POLICE", "P R E C I N C T   1 2", 1024, 256, (14, 26, 60), (255, 255, 255), serif=False, glow=(200, 220, 255))
sign("sign_hospital", "LANDLY CITY GENERAL HOSPITAL", None, 1024, 160, (245, 248, 250), (200, 20, 30), serif=False, glow=(255, 60, 60))
sign("sign_emergency", "EMERGENCY", None, 1024, 160, (200, 20, 30), (255, 255, 255), serif=False, glow=(255, 230, 230))
sign("sign_airport", "LANDLY INTERNATIONAL AIRPORT", None, 1024, 160, (14, 30, 60), (255, 255, 255), serif=False, glow=(220, 235, 255))
sign("sign_port", "PORT OF LANDLY", "CARGO TERMINAL", 1024, 256, (16, 50, 80), (255, 210, 60), serif=False, glow=(255, 200, 60))
sign("sign_marina", "LANDLY MARINA", None, 1024, 160, (20, 70, 110), (255, 255, 255), serif=False, glow=(220, 240, 255))
sign("sign_avenue", "LANDLY AVENUE", None, 1024, 160, (24, 22, 20), (236, 200, 130), glow=(255, 214, 140))
sign("sign_estates", "CLIFFSIDE ESTATES", None, 1024, 160, (40, 34, 28), (236, 210, 160), glow=(240, 210, 150))
sign("sign_boardwalk", "BEACHFRONT", "B O A R D W A L K", 1024, 256, (0, 120, 150), (255, 250, 230), serif=False, glow=(255, 240, 200))
for i, (nm, bg, fg) in enumerate((("MAISON", (20, 20, 20), (236, 210, 160)), ("AURUM", (60, 40, 20), (255, 220, 150)),
                                  ("VELOUR", (90, 10, 30), (255, 230, 230)), ("LUXE", (10, 10, 10), (255, 255, 255)),
                                  ("ORO & CO", (16, 40, 34), (230, 210, 150)), ("NOVA", (240, 240, 240), (20, 20, 20)))):
    sign("sign_brand%d" % i, nm, None, 512, 128, bg, fg, serif=(i % 2 == 0), glow=fg)

# BQ emblem (red/gold swirl in the spirit of the HQ wall art; original drawing)
def emblem():
    W = 512
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.ellipse([16, 16, W - 16, W - 16], fill=(16, 22, 32, 255), outline=(60, 200, 255, 255), width=14)
    d.pieslice([90, 90, W - 90, W - 90], 200, 340, fill=(220, 40, 40, 255))
    d.pieslice([90, 90, W - 90, W - 90], 20, 160, fill=(240, 180, 40, 255))
    f = font(150, serif=False)
    tw = d.textlength("BQ", font=f)
    d.text((W / 2 - tw / 2, W / 2 - 92), "BQ", fill=(255, 255, 255, 255), font=f)
    im.save(os.path.join(OUT, "emblem_bq.png"))
emblem()
print("textures written to", OUT, len(os.listdir(OUT)))
