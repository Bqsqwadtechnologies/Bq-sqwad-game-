"""Shared geometry helpers for the Landly City Blender build scripts.

All positions are authored in Godot coordinates (x right, y up, z towards the camera)
and converted to Blender (x, -z, y) when meshes are created, so numbers in the layout
match the positions used by the game scripts (missions, enemies, spawn)."""
import math, os, random
import bpy

TEX_DIR = os.environ.get("LANDLY_TEX", "/tmp/citytex")

def v_add(a, b): return (a[0] + b[0], a[1] + b[1], a[2] + b[2])
def v_sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def v_scale(a, s): return (a[0] * s, a[1] * s, a[2] * s)
def v_dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def v_cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def v_len(a): return math.sqrt(v_dot(a, a))
def v_norm(a):
    l = v_len(a)
    return (a[0] / l, a[1] / l, a[2] / l) if l > 1e-9 else (0.0, 1.0, 0.0)
UP = (0.0, 1.0, 0.0)

class Xf:
    """Yaw rotation (degrees, around +Y) then translation."""
    def __init__(self, pos=(0, 0, 0), yaw=0.0, scale=1.0):
        self.p = pos; self.s = scale
        a = math.radians(yaw); self.c = math.cos(a); self.sn = math.sin(a)
    def dir(self, v):
        return (v[0] * self.c + v[2] * self.sn, v[1], -v[0] * self.sn + v[2] * self.c)
    def pt(self, v):
        v = v_scale(v, self.s)
        r = self.dir(v)
        return (r[0] + self.p[0], r[1] + self.p[1], r[2] + self.p[2])
    def then(self, local_pos, yaw=0.0):
        """Child transform: offset in this frame, extra yaw."""
        a = math.degrees(math.atan2(self.sn, self.c))
        return Xf(self.pt(local_pos), a + yaw, self.s)
ID = Xf()

# ------------------------------------------------------------------ materials
MATS = {}
def _img(name):
    path = os.path.join(TEX_DIR, name)
    img = bpy.data.images.get(name) or bpy.data.images.load(path)
    return img

def material(name, color=(0.8, 0.8, 0.8), tex=None, tile=(1.0, 1.0), emit_tex=None, emit_color=None,
             emit=0.0, rough=0.7, metal=0.0, alpha=1.0, clip=False, double=False):
    if name in MATS:
        return name
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    out = nt.nodes.get("Material Output")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if tex:
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = _img(tex)
        nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
        if clip:
            rn = nt.nodes.new("ShaderNodeMath"); rn.operation = "ROUND"
            nt.links.new(tn.outputs["Alpha"], rn.inputs[0])
            nt.links.new(rn.outputs[0], bsdf.inputs["Alpha"])
    if emit_tex:
        en = nt.nodes.new("ShaderNodeTexImage"); en.image = _img(emit_tex)
        nt.links.new(en.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit if emit > 0 else 1.0
    elif emit_color is not None:
        bsdf.inputs["Emission Color"].default_value = (*emit_color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        try:
            m.surface_render_method = "BLENDED"
        except Exception:
            pass
    m.use_backface_culling = not (double or clip or alpha < 1.0)
    m["tile"] = list(tile)
    MATS[name] = m
    return name

def tile_of(mat):
    return tuple(MATS[mat]["tile"])

# ------------------------------------------------------------------ mesh builder
class Builder:
    def __init__(self, chunk=64.0):
        self.chunk = chunk
        self.parts = {}   # (chunk, mat) -> [verts, faces, uvs]
        self.cols = {}    # chunk -> [verts, faces]
        self.tris = 0
    def _ck(self, p):
        return (int(math.floor(p[0] / self.chunk)), int(math.floor(p[2] / self.chunk)))
    def _buf(self, key, mat):
        k = (key, mat)
        if k not in self.parts:
            self.parts[k] = [[], [], []]
        return self.parts[k]

    def poly(self, pts, mat, uvs=None, outward=None, chunk_at=None):
        if outward is not None:
            n = v_cross(v_sub(pts[1], pts[0]), v_sub(pts[2], pts[0]))
            if v_dot(n, outward) < 0:
                pts = list(reversed(pts))
                if uvs: uvs = list(reversed(uvs))
        if uvs is None:
            uvs = self.auto_uv(pts, mat)
        c = chunk_at or pts[0]
        b = self._buf(self._ck(c), mat)
        base = len(b[0])
        b[0].extend(pts); b[1].append(tuple(range(base, base + len(pts)))); b[2].append(uvs)
        self.tris += len(pts) - 2

    def auto_uv(self, pts, mat, v_base=0.0):
        tw, th = tile_of(mat)
        n = v_norm(v_cross(v_sub(pts[1], pts[0]), v_sub(pts[2], pts[0])))
        if abs(n[1]) > 0.7:
            return [(p[0] / tw, -p[2] / th) for p in pts]
        right = v_norm(v_cross(UP, n))
        return [(v_dot(p, right) / tw, (p[1] - v_base) / th) for p in pts]

    def quad_wall(self, a, b, y0, y1, mat, v_base=0.0, u0=None):
        """Vertical wall from point a to b (x,z), outward normal on the right when walking a->b... computed so
        the face points away from the side of 'inside' given by order: a->b counter-clockwise around a building."""
        p0 = (a[0], y0, a[1]); p1 = (b[0], y0, b[1]); p2 = (b[0], y1, b[1]); p3 = (a[0], y1, a[1])
        pts = [p0, p1, p2, p3]
        tw, th = tile_of(mat)
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        uu = 0.0 if u0 is None else u0
        uvs = [(uu / tw, (y0 - v_base) / th), ((uu + L) / tw, (y0 - v_base) / th),
               ((uu + L) / tw, (y1 - v_base) / th), (uu / tw, (y1 - v_base) / th)]
        self.poly(pts, mat, uvs)

    def box(self, c, s, mats, xf=ID, v_base=None, faces="all", chunk_at=None):
        """c=center, s=size (local). mats: str or dict side/top/bottom/front/back."""
        if isinstance(mats, str):
            mats = {"side": mats, "top": mats, "bottom": None}
        hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
        P = lambda x, y, z: xf.pt((c[0] + x, c[1] + y, c[2] + z))
        vb = (xf.pt((c[0], c[1] - hy, c[2]))[1]) if v_base is None else v_base
        defs = {
            "top": ((0, 1, 0), [P(-hx, hy, hz), P(hx, hy, hz), P(hx, hy, -hz), P(-hx, hy, -hz)]),
            "bottom": ((0, -1, 0), [P(-hx, -hy, -hz), P(hx, -hy, -hz), P(hx, -hy, hz), P(-hx, -hy, hz)]),
            "front": ((0, 0, 1), [P(-hx, -hy, hz), P(hx, -hy, hz), P(hx, hy, hz), P(-hx, hy, hz)]),
            "back": ((0, 0, -1), [P(hx, -hy, -hz), P(-hx, -hy, -hz), P(-hx, hy, -hz), P(hx, hy, -hz)]),
            "right": ((1, 0, 0), [P(hx, -hy, hz), P(hx, -hy, -hz), P(hx, hy, -hz), P(hx, hy, hz)]),
            "left": ((-1, 0, 0), [P(-hx, -hy, -hz), P(-hx, -hy, hz), P(-hx, hy, hz), P(-hx, hy, -hz)]),
        }
        ca = chunk_at or xf.pt(c)
        for key, (n, pts) in defs.items():
            if faces != "all" and key not in faces:
                continue
            m = mats.get(key) or (mats.get("side") if key not in ("top", "bottom") else mats.get(key))
            if m is None:
                continue
            nn = xf.dir(n)
            if key in ("top", "bottom"):
                uvs = self.auto_uv(pts, m)
            else:
                tw, th = tile_of(m)
                right = v_norm(v_cross(UP, nn))
                uvs = [(v_dot(p, right) / tw, (p[1] - vb) / th) for p in pts]
            self.poly(pts, m, uvs, chunk_at=ca)

    def tube(self, rings, mat, sides=8, cap_top=True, cap_bottom=False, xf=ID, u_scale=1.0):
        """rings: list of ((x,y,z) centre, radius) in local space, vertical-ish axis."""
        ca = xf.pt(rings[0][0])
        tw, th = tile_of(mat)
        acc = 0.0
        for i in range(len(rings) - 1):
            (c0, r0), (c1, r1) = rings[i], rings[i + 1]
            seg = v_len(v_sub(c1, c0))
            for k in range(sides):
                a0 = 2 * math.pi * k / sides; a1 = 2 * math.pi * (k + 1) / sides
                q = [xf.pt((c0[0] + r0 * math.cos(a0), c0[1], c0[2] + r0 * math.sin(a0))),
                     xf.pt((c0[0] + r0 * math.cos(a1), c0[1], c0[2] + r0 * math.sin(a1))),
                     xf.pt((c1[0] + r1 * math.cos(a1), c1[1], c1[2] + r1 * math.sin(a1))),
                     xf.pt((c1[0] + r1 * math.cos(a0), c1[1], c1[2] + r1 * math.sin(a0)))]
                mid = xf.dir((math.cos((a0 + a1) / 2), 0, math.sin((a0 + a1) / 2)))
                uvs = [(k / sides * u_scale, acc / th), ((k + 1) / sides * u_scale, acc / th),
                       ((k + 1) / sides * u_scale, (acc + seg) / th), (k / sides * u_scale, (acc + seg) / th)]
                self.poly(q, mat, uvs, outward=mid, chunk_at=ca)
            acc += seg
        for (cap, idx, n) in ((cap_top, -1, (0, 1, 0)), (cap_bottom, 0, (0, -1, 0))):
            if not cap:
                continue
            c, r = rings[idx]
            if r <= 0.001:
                continue
            pts = [xf.pt((c[0] + r * math.cos(2 * math.pi * k / sides), c[1], c[2] + r * math.sin(2 * math.pi * k / sides))) for k in range(sides)]
            self.poly(pts, mat, outward=xf.dir(n), chunk_at=ca)

    def cyl(self, c, r, h, mat, sides=8, xf=ID, r_top=None, cap=True):
        self.tube([((c[0], c[1], c[2]), r), ((c[0], c[1] + h, c[2]), r if r_top is None else r_top)], mat, sides, cap, False, xf)

    def sphere(self, c, r, mat, rings=5, segs=8, xf=ID, sy=1.0):
        ca = xf.pt(c)
        def P(i, j):
            th = math.pi * i / rings; ph = 2 * math.pi * j / segs
            return xf.pt((c[0] + r * math.sin(th) * math.cos(ph), c[1] + r * sy * math.cos(th), c[2] + r * math.sin(th) * math.sin(ph)))
        for i in range(rings):
            for j in range(segs):
                pts = [P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)]
                if i == 0: pts = [pts[0], pts[1], pts[2]]
                elif i == rings - 1: pts = [pts[0], pts[1], pts[3]]
                cen = v_scale(v_add(v_add(pts[0], pts[1]), pts[2]), 1 / 3)
                self.poly(pts, mat, outward=v_sub(cen, ca), chunk_at=ca)

    def flat(self, x0, z0, x1, z1, y, mat, up=True, chunk_at=None):
        pts = [(x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0)]
        self.poly(pts, mat, outward=(0, 1 if up else -1, 0), chunk_at=chunk_at or ((x0 + x1) / 2, y, (z0 + z1) / 2))

    def card(self, corners, mat, uvs=((0, 0), (1, 0), (1, 1), (0, 1)), chunk_at=None):
        """Explicit quad (bottom-left, bottom-right, top-right, top-left as seen from the front)."""
        self.poly(list(corners), mat, list(uvs), chunk_at=chunk_at)

    # ---- collision (separate, invisible)
    def col_box(self, c, s, xf=ID):
        hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
        P = lambda x, y, z: xf.pt((c[0] + x, c[1] + y, c[2] + z))
        k = self._ck(xf.pt(c))
        b = self.cols.setdefault(k, [[], []])
        base = len(b[0])
        for x in (-hx, hx):
            for y in (-hy, hy):
                for z in (-hz, hz):
                    b[0].append(P(x, y, z))
        # vertex index = ix*4 + iy*2 + iz
        F = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        for f in F:
            b[1].append(tuple(base + i for i in f))

    # ---- emit Blender objects
    def emit(self, prefix, collection):
        objs = []
        for (ck, mat), (verts, faces, uvs) in sorted(self.parts.items(), key=lambda kv: (kv[0][0], kv[0][1])):
            name = "%s_%d_%d_%s" % (prefix, ck[0], ck[1], mat)
            objs.append(_make_obj(name, verts, faces, collection, [mat], uvs))
        for ck, (verts, faces) in self.cols.items():
            name = "%sCollision_%d_%d-colonly" % (prefix, ck[0], ck[1])
            objs.append(_make_obj(name, verts, faces, collection, [], None))
        return objs

def to_bl(p):
    return (p[0], -p[2], p[1])

def _make_obj(name, verts, faces, collection, mats, uvs):
    me = bpy.data.meshes.new(name)
    me.from_pydata([to_bl(v) for v in verts], [], faces)
    if uvs is not None:
        uvl = me.uv_layers.new(name="UVMap")
        li = 0
        for fi, poly in enumerate(me.polygons):
            for k, loop in enumerate(poly.loop_indices):
                uvl.data[loop].uv = uvs[fi][k]
    for m in mats:
        me.materials.append(MATS[m])
    me.validate(clean_customdata=False)
    me.update()
    for poly in me.polygons:
        poly.use_smooth = False
    ob = bpy.data.objects.new(name, me)
    collection.objects.link(ob)
    return ob

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()

def export_glb(path, objects=None):
    bpy.ops.object.select_all(action="DESELECT")
    kw = dict(filepath=path, export_format="GLB", export_yup=True, export_apply=True,
              export_texcoords=True, export_normals=True, export_materials="EXPORT",
              export_image_format="AUTO", export_extras=False, export_cameras=False, export_lights=False)
    if objects is not None:
        for o in objects:
            o.select_set(True)
        kw["use_selection"] = True
    bpy.ops.export_scene.gltf(**kw)
