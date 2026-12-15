#!/usr/bin/env python3
"""BQ SQWAD presence ("aura") clips for every hero.

Adds hand-keyed presence animations straight into each hero GLB (no re-export, so meshes,
materials and node names stay byte-identical). Works on any of the hero rigs because poses are
written as world-space rotations + two-bone IK targets measured from each rig's own landmarks.

  python3 tools/aura/presence_clips.py assets/characters/ep/ep.glb [--force]

Only clips the GLB does not already have are added (use --force to replace ours).
World frame (glTF): +Y up, +Z = the hero's front, +X = the hero's left.
"""
import json, struct, sys, math
import numpy as np

FPS = 30.0

# ------------------------------------------------------------------ quaternion helpers (x,y,z,w)
def qmul(a, b):
    ax, ay, az, aw = a; bx, by, bz, bw = b
    return np.array([aw*bx + ax*bw + ay*bz - az*by,
                     aw*by - ax*bz + ay*bw + az*bx,
                     aw*bz + ax*by - ay*bx + az*bw,
                     aw*bw - ax*bx - ay*by - az*bz])
def qconj(q): return np.array([-q[0], -q[1], -q[2], q[3]])
def qnorm(q): return q / np.linalg.norm(q)
def qaxis(axis, deg):
    axis = np.asarray(axis, float); axis = axis / np.linalg.norm(axis)
    h = math.radians(deg) / 2.0
    return np.array([*(axis * math.sin(h)), math.cos(h)])
def qrot(q, v):
    p = np.array([v[0], v[1], v[2], 0.0])
    return qmul(qmul(q, p), qconj(q))[:3]
def qbetween(a, b):
    a = a / np.linalg.norm(a); b = b / np.linalg.norm(b)
    d = float(np.dot(a, b))
    if d > 0.999999: return np.array([0, 0, 0, 1.0])
    if d < -0.999999:
        ax = np.cross(a, [1, 0, 0])
        if np.linalg.norm(ax) < 1e-6: ax = np.cross(a, [0, 1, 0])
        return qaxis(ax, 180)
    c = np.cross(a, b)
    return qnorm(np.array([c[0], c[1], c[2], 1.0 + d]))
def qframe(u0, h0, u1, h1):
    """rotation taking orthonormal-ish frame (u0,h0) onto (u1,h1)."""
    def basis(u, h):
        u = u / np.linalg.norm(u); h = h - u * np.dot(h, u); h /= np.linalg.norm(h)
        return np.stack([u, h, np.cross(u, h)], axis=1)
    m = basis(u1, h1) @ basis(u0, h0).T
    return mat2q(m)
def mat2q(m):
    t = m[0,0] + m[1,1] + m[2,2]
    if t > 0:
        s = math.sqrt(t + 1.0) * 2
        return qnorm(np.array([(m[2,1]-m[1,2])/s, (m[0,2]-m[2,0])/s, (m[1,0]-m[0,1])/s, 0.25*s]))
    i = int(np.argmax([m[0,0], m[1,1], m[2,2]]))
    if i == 0:
        s = math.sqrt(1.0 + m[0,0] - m[1,1] - m[2,2]) * 2
        return qnorm(np.array([0.25*s, (m[0,1]+m[1,0])/s, (m[0,2]+m[2,0])/s, (m[2,1]-m[1,2])/s]))
    if i == 1:
        s = math.sqrt(1.0 + m[1,1] - m[0,0] - m[2,2]) * 2
        return qnorm(np.array([(m[0,1]+m[1,0])/s, 0.25*s, (m[1,2]+m[2,1])/s, (m[0,2]-m[2,0])/s]))
    s = math.sqrt(1.0 + m[2,2] - m[0,0] - m[1,1]) * 2
    return qnorm(np.array([(m[0,2]+m[2,0])/s, (m[1,2]+m[2,1])/s, 0.25*s, (m[1,0]-m[0,1])/s]))
def qslerp(a, b, t):
    d = float(np.dot(a, b))
    if d < 0: b = -b; d = -d
    if d > 0.9995: return qnorm(a + (b - a) * t)
    th = math.acos(d)
    return (a * math.sin((1-t)*th) + b * math.sin(t*th)) / math.sin(th)
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
def R(*steps):
    """R(('x',-30), ('z',10)) -> first rotation listed is applied first (all about world axes)."""
    q = np.array([0, 0, 0, 1.0])
    for ax, deg in steps:
        q = qmul(qaxis({'x': X, 'y': Y, 'z': Z}[ax], deg), q)
    return q

# ------------------------------------------------------------------ GLB io
def load(path):
    b = open(path, 'rb').read()
    jl = struct.unpack('<I', b[12:16])[0]
    j = json.loads(b[20:20+jl])
    off = 20 + jl
    bl, bt = struct.unpack('<II', b[off:off+8])
    return j, bytearray(b[off+8:off+8+bl])
def save(path, j, binb):
    while len(binb) % 4: binb.append(0)
    j['buffers'][0]['byteLength'] = len(binb)
    js = json.dumps(j, separators=(',', ':')).encode()
    while len(js) % 4: js += b' '
    total = 12 + 8 + len(js) + 8 + len(binb)
    out = struct.pack('<III', 0x46546C67, 2, total) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(binb), 0x004E4942) + bytes(binb)
    open(path, 'wb').write(out)

class Rig:
    def __init__(self, j):
        self.j = j
        nodes = j['nodes']
        self.joints = j['skins'][0]['joints']
        self.name = {i: nodes[i].get('name', str(i)) for i in range(len(nodes))}
        self.idx = {nodes[i].get('name'): i for i in self.joints}
        self.parent = {}
        for i, n in enumerate(nodes):
            for c in n.get('children', []): self.parent[c] = i
        self.Lr = {}; self.Lt = {}; self.Ls = {}
        for i in range(len(nodes)):
            n = nodes[i]
            self.Lr[i] = np.array(n.get('rotation', [0, 0, 0, 1.0]), float)
            self.Lt[i] = np.array(n.get('translation', [0, 0, 0.0]), float)
            self.Ls[i] = np.array(n.get('scale', [1, 1, 1.0]), float)
        self.Gr = {}; self.Gp = {}
        def world(i):
            if i in self.Gr: return
            p = self.parent.get(i)
            if p is None:
                self.Gr[i] = self.Lr[i]; self.Gp[i] = self.Lt[i]
            else:
                world(p)
                self.Gr[i] = qmul(self.Gr[p], self.Lr[i])
                self.Gp[i] = self.Gp[p] + qrot(self.Gr[p], self.Lt[i] * self.Ls[p])
        for i in range(len(nodes)): world(i)
        self.order = sorted(self.joints, key=lambda i: self.depth(i))
        g = lambda n: self.Gp[self.idx[n]]
        self.hip_y = g('hips')[1]
        self.k = self.hip_y / 0.83                       # body scale vs EP
        self.upper = {s: np.linalg.norm(g('forearm.'+s) - g('upper_arm.'+s)) for s in 'LR'}
        self.lower = {s: np.linalg.norm(g('hand.'+s) - g('forearm.'+s)) for s in 'LR'}
        self.thigh = {s: np.linalg.norm(g('shin.'+s) - g('thigh.'+s)) for s in 'LR'}
        self.shin = {s: np.linalg.norm(g('foot.'+s) - g('shin.'+s)) for s in 'LR'}
        self.ankle_y = {s: g('foot.'+s)[1] for s in 'LR'}
    def depth(self, i):
        d = 0
        while i in self.parent: i = self.parent[i]; d += 1
        return d
    def has(self, n): return n in self.idx

# ------------------------------------------------------------------ posing
class Pose:
    """r: bone -> world-axis delta rotation (FK in rest axes); hip: world offset (units of k metres);
    arms/legs: IK targets as callables(posed) -> (target, pole)."""
    def __init__(self, r=None, hip=(0, 0, 0), arms=None, legs=None, hands=None):
        self.r = r or {}; self.hip = np.array(hip, float); self.arms = arms or {}; self.legs = legs or {}
        self.hands = hands or {}

def solve(rig, pose):
    """returns bone-name -> world delta D, plus posed world positions."""
    k = rig.k
    r = {n: np.array([0, 0, 0, 1.0]) for n in rig.idx}
    # relaxed arms by default
    r['upper_arm.L'] = R(('z', 6)); r['upper_arm.R'] = R(('z', -6))
    for n, q in pose.r.items():
        if n == 'spine' and rig.has('spine.001'):
            half = qslerp(np.array([0, 0, 0, 1.0]), q, 0.5); r['spine'] = half; r['spine.001'] = half
        elif rig.has(n):
            r[n] = q
    hip_off = pose.hip * k
    def fk():
        D = {}; P = {}
        for i in rig.order:
            n = rig.name[i]; p = rig.parent.get(i)
            pn = rig.name.get(p)
            if pn in rig.idx:
                D[n] = qmul(D[pn], r[n])
                P[n] = P[pn] + qrot(D[pn], rig.Gp[i] - rig.Gp[p])
            else:
                D[n] = r[n]; P[n] = rig.Gp[i] + hip_off
        return D, P
    D, P = fk()
    landmarks = lambda: dict(P=P, D=D, k=k, rig=rig)
    # legs first (feet planted unless told otherwise) so arms can reach knees
    for s in 'LR':
        if s in pose.legs:
            tgt, pole = pose.legs[s](landmarks())
        else:
            tgt, pole = rig.Gp[rig.idx['foot.'+s]].copy(), np.array([0, 0.2, 1.0])
        _ik(rig, r, D, P, 'thigh.'+s, 'shin.'+s, 'foot.'+s, rig.thigh[s], rig.shin[s], np.asarray(tgt, float), np.asarray(pole, float), knee=True)
        D, P = fk()
    for s in 'LR':
        if s in pose.arms:
            tgt, pole = pose.arms[s](landmarks())
            _ik(rig, r, D, P, 'upper_arm.'+s, 'forearm.'+s, 'hand.'+s, rig.upper[s], rig.lower[s], np.asarray(tgt, float), np.asarray(pole, float), knee=False)
            D, P = fk()
    for n, q in pose.hands.items():
        if rig.has(n): r[n] = q
    D, P = fk()
    # feet stay flat-ish: undo the shin's world tilt on the foot unless posed
    for s in 'LR':
        fn = 'foot.' + s
        if fn not in pose.r and rig.has(fn):
            r[fn] = qconj(D['shin.'+s]) if True else r[fn]
            # foot world delta becomes identity (flat as at rest); keep crossed/kneeling feet pointing along shin a bit
            if s in pose.legs: r[fn] = qslerp(np.array([0, 0, 0, 1.0]), r[fn], 0.5)
    D, P = fk()
    return r, D, P

def _ik(rig, r, D, P, a, b, c, la, lb, T, pole, knee):
    S = P[a]
    d_vec = T - S; d = np.linalg.norm(d_vec)
    d = min(max(d, abs(la - lb) + 1e-3), (la + lb) * 0.995)
    dirv = d_vec / (np.linalg.norm(d_vec) + 1e-9)
    cosA = (la*la + d*d - lb*lb) / (2*la*d); cosA = max(-1, min(1, cosA)); sinA = math.sqrt(1 - cosA*cosA)
    pp = pole - dirv * np.dot(pole, dirv)
    if np.linalg.norm(pp) < 1e-6: pp = np.cross(dirv, [1, 0, 0])
    pp /= np.linalg.norm(pp)
    E = S + la * (cosA * dirv + sinA * pp)
    W = S + dirv * d
    u_new = E - S; f_new = W - E
    # parent delta of the upper bone
    ia = rig.idx[a]; pa = rig.name[rig.parent[ia]]
    Dp = D[pa]
    ib, ic = rig.idx[b], rig.idx[c]
    u_rest = rig.Gp[ib] - rig.Gp[ia]; f_rest = rig.Gp[ic] - rig.Gp[ib]
    bend = np.array([0, 0, -1.0]) if knee else np.array([0, 0, 1.0])
    h_rest = np.cross(u_rest, bend)
    h_new = np.cross(u_new, f_new)
    if np.linalg.norm(h_new) < 1e-6: h_new = qrot(Dp, h_rest)
    # express in parent's rest axes (FK-in-rest-axes: D_a = Dp * r_a)
    u_loc = qrot(qconj(Dp), u_new); h_loc = qrot(qconj(Dp), h_new)
    r[a] = qframe(u_rest, h_rest, u_loc, h_loc)
    Da = qmul(Dp, r[a])
    r[b] = qbetween(f_rest, qrot(qconj(Da), f_new))

def local_rot(rig, n, rq):
    i = rig.idx[n]
    G = rig.Gr[i]
    return qnorm(qmul(rig.Lr[i], qmul(qconj(G), qmul(rq, G))))

# ------------------------------------------------------------------ landmark helpers
def lm(L, bone, off=(0, 0, 0), frame=None):
    """posed bone position + offset (k-metres) in the body frame of `frame` bone (default world)."""
    off = np.array(off, float) * L['k']
    if frame: off = qrot(L['D'][frame], off)
    return L['P'][bone] + off
def head(L, off): return lm(L, 'head', off, 'head')
def chest(L, off):
    # the chest joint sits mid-torso on these rigs; work from the sternum (~10 cm higher)
    o = np.array(off, float) + np.array([0, 0.10, 0])
    return lm(L, 'chest', o, 'chest')
def hip(L, off): return lm(L, 'hips', off, 'hips')

def hand_on_hip(s):
    sx = 1 if s == 'L' else -1
    return lambda L: (hip(L, (0.18*sx, 0.07, 0.03)), np.array([sx*1.0, 0.1, -0.3]))
def arms_crossed(s):
    # wrists tucked under the opposite elbow
    if s == 'R': return lambda L: (chest(L, (0.02, -0.08, 0.16)), np.array([-1.0, -0.8, 0.0]))
    return lambda L: (chest(L, (-0.03, -0.05, 0.19)), np.array([1.0, -0.8, 0.0]))
def feet_planted(L):
    return None

# ------------------------------------------------------------------ the clips
def standing(extra_r=None, **kw):
    r = dict(extra_r or {})
    return Pose(r=r, **kw)

def clip_gun_check():
    gun_r = lambda o: (lambda L: (chest(L, o), np.array([-1.0, -1.0, 0.0])))
    gun_l = lambda o: (lambda L: (chest(L, o), np.array([1.0, -1.0, 0.0])))
    look = {'head': R(('x', 24)), 'neck': R(('x', 6)), 'chest': R(('y', -8))}
    return [
        (0.00, standing()),
        (0.45, Pose(r=look, arms={'R': gun_r((-0.05, -0.06, 0.30)), 'L': gun_l((0.02, -0.08, 0.27))})),
        (0.85, Pose(r=look, arms={'R': gun_r((-0.05, -0.05, 0.30)), 'L': gun_l((0.04, -0.03, 0.17))},
                    hands={'hand.R': R(('z', 55))})),
        (1.15, Pose(r=dict(look, chest=R(('y', -8), ('x', 3))), arms={'R': gun_r((-0.05, -0.06, 0.31)), 'L': gun_l((0.02, -0.07, 0.29))},
                    hands={'hand.R': R(('z', 10))})),
        (1.55, Pose(r={'head': R(('x', -4)), 'chest': R(('y', -4))}, arms={'R': gun_r((-0.02, -0.16, 0.40)), 'L': gun_l((0.0, -0.17, 0.37))})),
        (2.05, Pose(r={'head': R(('x', -6))}, arms={'R': gun_r((-0.02, -0.17, 0.40)), 'L': gun_l((0.0, -0.18, 0.37))})),
        (2.70, standing()),
    ], False

def clip_drink():
    cup = lambda o, rot=0: (lambda L: (head(L, o) if o[1] > -0.1 else chest(L, o), np.array([-1.0, -1.0, -0.2])))
    return [
        (0.00, standing(arms={'L': hand_on_hip('L')})),
        (0.55, Pose(arms={'L': hand_on_hip('L'), 'R': cup((-0.10, -0.12, 0.22))}, hands={'hand.R': R(('x', -20))})),
        (1.00, Pose(r={'head': R(('x', -16)), 'neck': R(('x', -6))}, arms={'L': hand_on_hip('L'), 'R': cup((-0.02, 0.02, 0.15))}, hands={'hand.R': R(('x', -60))})),
        (1.70, Pose(r={'head': R(('x', -20)), 'neck': R(('x', -8))}, arms={'L': hand_on_hip('L'), 'R': cup((-0.02, 0.03, 0.14))}, hands={'hand.R': R(('x', -75))})),
        (2.10, Pose(arms={'L': hand_on_hip('L'), 'R': cup((-0.10, -0.12, 0.22))}, hands={'hand.R': R(('x', -20))})),
        (2.70, standing(arms={'L': hand_on_hip('L')})),
    ], False

def clip_phone_call():
    ear = lambda L: (head(L, (-0.085, 0.07, 0.03)), np.array([-1.0, -0.4, 0.7]))
    def p(head_r, hip_x, chest_y):
        return Pose(r={'head': head_r, 'chest': R(('y', chest_y)), 'hips': R(('z', hip_x * -40))}, hip=(hip_x, -0.005, 0),
                    arms={'R': ear, 'L': hand_on_hip('L')}, hands={'hand.R': R(('y', -20))})
    return [
        (0.0, p(R(('z', 10)), 0.02, 0)),
        (1.3, p(R(('z', 12), ('x', 7)), 0.025, -6)),
        (2.6, p(R(('z', 8), ('y', 14)), 0.015, 8)),
        (4.0, p(R(('z', 10)), 0.02, 0)),
    ], True

def clip_lean():
    cross_ankle = lambda L: (L['rig'].Gp[L['rig'].idx['foot.L']] + np.array([0.02, 0.0, 0.12]) * L['k'], np.array([0.3, 0.2, 1.0]))
    def p(hy, hx):
        return Pose(r={'spine': R(('x', -7)), 'chest': R(('x', -3)), 'head': R(('y', hy), ('x', hx))}, hip=(0, -0.01, 0.05),
                    arms={'R': arms_crossed('R'), 'L': arms_crossed('L')}, legs={'R': cross_ankle})
    return [(0.0, p(0, 0)), (1.5, p(16, -3)), (2.8, p(-10, 2)), (4.0, p(0, 0))], True

def clip_arms_crossed():
    wide = {'thigh.L': R(('z', 4)), 'thigh.R': R(('z', -4))}
    def p(hy, br):
        r = {'chest': R(('x', -4 - br)), 'head': R(('y', hy), ('x', -5))}
        return Pose(r=r, arms={'R': arms_crossed('R'), 'L': arms_crossed('L')},
                    legs={'L': lambda L: (L['rig'].Gp[L['rig'].idx['foot.L']] + np.array([0.05, 0, 0]) * L['k'], np.array([0.3, 0.2, 1])),
                          'R': lambda L: (L['rig'].Gp[L['rig'].idx['foot.R']] + np.array([-0.05, 0, 0]) * L['k'], np.array([-0.3, 0.2, 1]))})
    return [(0.0, p(0, 0)), (1.4, p(-14, 1.5)), (2.8, p(12, 0)), (4.0, p(0, 0))], True

def clip_power_pose():
    def p(hx, br):
        return Pose(r={'chest': R(('x', -5 - br)), 'head': R(('x', hx))},
                    arms={'R': hand_on_hip('R'), 'L': hand_on_hip('L')},
                    legs={'L': lambda L: (L['rig'].Gp[L['rig'].idx['foot.L']] + np.array([0.08, 0, 0.01]) * L['k'], np.array([0.4, 0.2, 1])),
                          'R': lambda L: (L['rig'].Gp[L['rig'].idx['foot.R']] + np.array([-0.08, 0, 0.01]) * L['k'], np.array([-0.4, 0.2, 1]))})
    return [(0.0, p(-8, 0)), (2.0, p(-10, 1.5)), (4.0, p(-8, 0))], True

def clip_neck_crack():
    fist = lambda L: (chest(L, (-0.02, -0.06, 0.28)), np.array([-1.0, -1.0, 0]))
    palm = lambda L: (chest(L, (0.03, -0.06, 0.30)), np.array([1.0, -1.0, 0]))
    return [
        (0.00, standing()),
        (0.40, Pose(r={'head': R(('z', -26)), 'neck': R(('z', -8))})),
        (0.75, Pose(r={'head': R(('z', 26)), 'neck': R(('z', 8))})),
        (1.05, Pose(r={'shoulder.L': R(('x', 14)), 'shoulder.R': R(('x', 14)), 'chest': R(('x', -5))})),
        (1.30, Pose(r={'shoulder.L': R(('x', -10)), 'shoulder.R': R(('x', -10)), 'chest': R(('x', -3))})),
        (1.60, Pose(r={'head': R(('x', 6)), 'chest': R(('y', 6))}, arms={'R': fist, 'L': palm})),
        (1.80, Pose(r={'head': R(('x', 4)), 'chest': R(('y', 4), ('x', 2))}, arms={'R': fist, 'L': palm})),
        (2.50, standing(extra_r={'head': R(('x', -4))})),
    ], False

def _seat(rig):
    knee_y = min(rig.Gp[rig.idx['shin.L']][1], rig.Gp[rig.idx['shin.R']][1])
    return (rig.hip_y - (knee_y + 0.03 * rig.k)) / rig.k   # drop in k-metres

def clip_sit(cross=False):
    def p(breath, look, bob):
        def leg(s):
            def f(L):
                rig = L['rig']; base = rig.Gp[rig.idx['foot.'+s]].copy()
                base[2] = L['P']['hips'][2] + rig.thigh[s] * 0.92
                return base, np.array([0, 0.4, 1.0])
            return f
        legs = {'L': leg('L'), 'R': leg('R')}
        arms = {'L': lambda L: (lm(L, 'shin.L', (0.0, 0.05, -0.08)), np.array([1, -0.3, 0.3])),
                'R': lambda L: (lm(L, 'shin.R', (0.0, 0.05, -0.08)), np.array([-1, -0.3, 0.3]))}
        if cross:
            def cr(L):
                rig = L['rig']; kneeL = L['P']['shin.L']
                t = np.array([kneeL[0] + 0.10 * L['k'], rig.ankle_y['R'] + (0.24 + bob) * L['k'], kneeL[2] + 0.07 * L['k']])
                return t, np.array([0.4, 1.0, 0.6])
            legs['R'] = cr
            arms = {'L': lambda L: (lm(L, 'shin.R', (0.03, 0.06, -0.04)), np.array([1, -0.5, 0.2])),
                    'R': lambda L: (lm(L, 'shin.R', (-0.05, 0.07, -0.06)), np.array([-1, -0.5, 0.2]))}
        return Pose(r={'spine': R(('x', -4)), 'chest': R(('x', -2 - breath)), 'head': R(('y', look), ('x', 2))},
                    hip=(0.0, -drop, -0.02), legs=legs, arms=arms)
    return p

def clip_sit_frames(rig, cross):
    global drop
    drop = _seat(rig)
    p = clip_sit(cross)
    return [(0.0, p(0, 0, 0)), (1.6, p(1.5, 14, 0.02)), (3.2, p(0, -10, 0)), (4.8, p(1.5, 0, 0.02)), (6.0, p(0, 0, 0))], True

def clip_hero_landing(rig):
    d = (rig.hip_y * 0.52) / rig.k
    def crouch(dd, head_x, arm_up):
        legs = {'L': lambda L: (L['rig'].Gp[L['rig'].idx['foot.L']] + np.array([0.04, 0, 0.26]) * L['k'], np.array([0.2, 0.3, 1.0])),
                'R': lambda L: (L['rig'].Gp[L['rig'].idx['foot.R']] + np.array([-0.03, 0.02, -0.30]) * L['k'], np.array([0, -0.6, 1.0]))}
        arms = {'R': lambda L: (np.array([L['P']['hips'][0] - 0.12 * L['k'], 0.05 * L['k'], L['P']['hips'][2] + 0.30 * L['k']]), np.array([-1, 0.5, -0.3])),
                'L': lambda L: (chest(L, (0.45, -0.05 + arm_up, -0.25)), np.array([0, -1, -0.5]))}
        return Pose(r={'spine': R(('x', 22)), 'chest': R(('x', 12)), 'head': R(('x', head_x))}, hip=(0, -dd, 0.02), legs=legs, arms=arms)
    air = Pose(r={'chest': R(('x', -6))}, hip=(0, 0, 0),
               arms={'R': lambda L: (chest(L, (-0.42, 0.18, 0.05)), np.array([0, -1, -0.3])), 'L': lambda L: (chest(L, (0.42, 0.18, 0.05)), np.array([0, -1, -0.3]))},
               legs={'L': lambda L: (L['rig'].Gp[L['rig'].idx['foot.L']] + np.array([0, 0.12, 0.06]) * L['k'], np.array([0, 0.3, 1])),
                     'R': lambda L: (L['rig'].Gp[L['rig'].idx['foot.R']] + np.array([0, 0.18, -0.04]) * L['k'], np.array([0, 0.3, 1]))})
    return [(0.0, air), (0.18, crouch(d, 30, 0.0)), (0.30, crouch(d * 1.05, 26, 0.02)), (0.85, crouch(d, -18, 0.05)),
            (1.35, Pose(r={'chest': R(('x', -3)), 'head': R(('x', -6))}, hip=(0, -0.02, 0))), (1.70, standing())], False

def clip_salute():
    brow = lambda L: (head(L, (-0.08, 0.14, 0.10)), np.array([-1.0, 0.0, 0.3]))
    s = Pose(r={'chest': R(('x', -4)), 'head': R(('x', -3))}, arms={'R': brow}, hands={'hand.R': R(('z', -35), ('x', -10))})
    return [(0.0, standing()), (0.35, s), (1.25, s), (1.70, Pose(arms={'R': lambda L: (chest(L, (-0.30, -0.05, 0.25)), np.array([-1, 0, 0]))})), (2.10, standing())], False

def clip_wave():
    up = lambda dx: (lambda L: (lm(L, 'upper_arm.R', (-0.20 + dx, 0.28, 0.08)), np.array([-1.0, -0.5, 0])))
    fr = lambda dx, hz: Pose(r={'head': R(('y', -6))}, arms={'R': up(dx)}, hands={'hand.R': R(('z', hz))})
    return [(0.0, standing()), (0.35, fr(0, 0)), (0.65, fr(-0.06, 18)), (0.95, fr(0.04, -14)), (1.25, fr(-0.06, 18)),
            (1.55, fr(0.04, -14)), (1.85, fr(0, 0)), (2.30, standing())], False

def clip_look_around():
    brow = lambda L: (head(L, (-0.05, 0.15, 0.13)), np.array([-1.0, -0.2, 0.2]))
    return [(0.0, standing()),
            (0.6, Pose(r={'head': R(('y', 38)), 'chest': R(('y', 12))}, arms={'R': brow}, hands={'hand.R': R(('z', -30))})),
            (1.6, Pose(r={'head': R(('y', -36)), 'chest': R(('y', -12))}, arms={'R': brow}, hands={'hand.R': R(('z', -30))})),
            (2.4, Pose(r={'head': R(('y', 0), ('x', -4))}, arms={'R': brow}, hands={'hand.R': R(('z', -30))})),
            (3.2, standing())], False

def clip_point_command():
    aim = lambda L: (lm(L, 'upper_arm.R', (-0.03, 0.06, 0.62)), np.array([0, -1.0, 0]))
    s = Pose(r={'chest': R(('y', 10)), 'head': R(('y', -4))}, arms={'R': aim, 'L': hand_on_hip('L')})
    return [(0.0, standing()), (0.30, s), (1.20, s), (1.70, standing())], False

def clip_war_ready():
    """'ready for war': roll the shoulders, check both wrists/gloves, fists up, then a nod."""
    gl = lambda L: (chest(L, (0.05, -0.04, 0.26)), np.array([1.0, -1.0, 0]))
    gr = lambda L: (chest(L, (-0.02, -0.02, 0.22)), np.array([-1.0, -1.0, 0]))
    up_r = lambda L: (chest(L, (-0.12, 0.12, 0.26)), np.array([-1.0, -1.0, -0.2]))
    up_l = lambda L: (chest(L, (0.12, 0.10, 0.30)), np.array([1.0, -1.0, -0.2]))
    return [(0.0, standing()),
            (0.4, Pose(r={'head': R(('x', 22))}, arms={'L': gl, 'R': gr})),
            (0.9, Pose(r={'head': R(('x', 18), ('y', -8))}, arms={'L': gl, 'R': gr}, hands={'hand.L': R(('y', 40))})),
            (1.3, Pose(r={'head': R(('x', -4)), 'spine': R(('x', 6))}, hip=(0, -0.05, 0), arms={'L': up_l, 'R': up_r})),
            (1.8, Pose(r={'head': R(('x', 6)), 'spine': R(('x', 6))}, hip=(0, -0.05, 0), arms={'L': up_l, 'R': up_r})),
            (2.6, standing(extra_r={'head': R(('x', -4))}))], False


# ------------------------------------------------------------------ SWIMMING (front crawl + treading water)
# Front crawl is keyed standing up; the game tips the whole hero forward to lie flat on the water,
# so "+Z front" becomes "down into the water" and "+Y up" becomes "ahead".
def _lerp_cycle(pts, ph):
    n = len(pts); x = (ph % 1.0) * n; i = int(x) % n; u = x - int(x)
    a = np.array(pts[i][0], float); b = np.array(pts[(i + 1) % n][0], float)
    pa = np.array(pts[i][1], float); pb = np.array(pts[(i + 1) % n][1], float)
    return a + (b - a) * u, pa + (pb - pa) * u

def clip_swim():
    # right-arm stroke in shoulder space (k-metres): reach ahead, catch, pull under the body, push past the hip, high-elbow recovery
    stroke = [((-0.04, 0.53, 0.10), (-1.0, 0.0, -0.3)),
              ((-0.03, 0.30, 0.40), (-1.0, 0.2, 0.0)),
              ((-0.06, -0.10, 0.36), (-1.0, 0.0, 0.4)),
              ((-0.10, -0.46, 0.10), (-0.6, 0.0, -1.0)),
              ((-0.28, 0.12, -0.22), (-0.3, 0.6, -1.0))]
    keys = []
    N = 10; T = 1.3
    for k in range(N + 1):
        ph = k / N
        oR, pR = _lerp_cycle(stroke, ph)
        oL, pL = _lerp_cycle(stroke, ph + 0.5)
        oL = oL * np.array([-1, 1, 1]); pL = pL * np.array([-1, 1, 1])
        roll = 14.0 * math.sin(ph * 2 * math.pi)
        kick = 0.07 * math.sin(ph * 6 * math.pi)
        arm = lambda o, pole, side: (lambda L: (lm(L, 'upper_arm.' + side, tuple(o)), pole))
        leg = lambda dz, side: (lambda L: (L['rig'].Gp[L['rig'].idx['foot.' + side]] + np.array([0, 0.03, dz]) * L['k'], np.array([0, 0.1, 1.0])))
        keys.append((T * ph, Pose(r={'chest': R(('y', roll)), 'spine': R(('y', roll * 0.5)), 'hips': R(('y', -roll * 0.4)),
                                     'head': R(('x', -28), ('y', -roll * 0.6)), 'neck': R(('x', -12))},
                                  arms={'R': arm(oR, pR, 'R'), 'L': arm(oL, pL, 'L')},
                                  legs={'R': leg(kick, 'R'), 'L': leg(-kick, 'L')})))
    return keys, True

def clip_tread_water():
    keys = []
    N = 8; T = 1.6
    for k in range(N + 1):
        ph = k / N
        sweep = math.sin(ph * 2 * math.pi)
        bob = 0.025 * math.sin(ph * 4 * math.pi)
        hand = lambda side, sx: (lambda L: (chest(L, (sx * (0.30 + 0.12 * sweep), -0.20, 0.24 + 0.05 * sweep)), np.array([sx * 1.0, -0.6, 0.0])))
        kick = lambda side, a: (lambda L: (L['rig'].Gp[L['rig'].idx['foot.' + side]] + np.array([0.0, 0.16 + 0.07 * a, -0.10 + 0.08 * a]) * L['k'], np.array([0, 0.2, 1.0])))
        c = math.cos(ph * 2 * math.pi)
        keys.append((T * ph, Pose(r={'head': R(('x', -6)), 'chest': R(('x', 4))}, hip=(0, bob, 0),
                                  arms={'R': hand('R', -1), 'L': hand('L', 1)},
                                  legs={'R': kick('R', c), 'L': kick('L', -c)})))
    return keys, True

def clips_for(rig):
    return {
        'gun_check': clip_gun_check(), 'drink': clip_drink(), 'phone_call': clip_phone_call(),
        'lean': clip_lean(), 'arms_crossed': clip_arms_crossed(), 'power_pose': clip_power_pose(),
        'neck_crack': clip_neck_crack(), 'sit': clip_sit_frames(rig, False), 'sit_crossleg': clip_sit_frames(rig, True),
        'hero_landing': clip_hero_landing(rig), 'salute': clip_salute(), 'wave': clip_wave(),
        'look_around': clip_look_around(), 'point_command': clip_point_command(), 'war_ready': clip_war_ready(),
        'swim': clip_swim(), 'tread_water': clip_tread_water(),
    }

# ------------------------------------------------------------------ sampling + writing
def ease(t): return t * t * (3 - 2 * t)

def bake(rig, keys, loop):
    solved = []
    for t, pose in keys:
        r, D, P = solve(rig, pose)
        solved.append((t, r, pose.hip * rig.k))
    length = keys[-1][0]
    n = max(2, int(round(length * FPS)) + 1)
    times = np.linspace(0, length, n)
    rot = {b: [] for b in rig.idx}; hipt = []
    for t in times:
        i = 0
        while i < len(solved) - 2 and t > solved[i+1][0]: i += 1
        t0, r0, h0 = solved[i]; t1, r1, h1 = solved[i+1]
        u = 0 if t1 == t0 else ease(min(1, max(0, (t - t0) / (t1 - t0))))
        for b in rig.idx:
            rot[b].append(local_rot(rig, b, qslerp(r0[b], r1[b], u)))
        hipt.append(h0 + (h1 - h0) * u)
    # keep quaternion signs continuous
    for b in rot:
        for i in range(1, len(rot[b])):
            if np.dot(rot[b][i], rot[b][i-1]) < 0: rot[b][i] = -rot[b][i]
    return times, rot, hipt

def add_clip(j, binb, rig, name, times, rot, hipt):
    def push(arr, typ, minmax=False):
        arr = np.asarray(arr, np.float32)
        while len(binb) % 4: binb.append(0)
        off = len(binb); binb.extend(arr.tobytes())
        j['bufferViews'].append({'buffer': 0, 'byteOffset': off, 'byteLength': arr.nbytes})
        acc = {'bufferView': len(j['bufferViews']) - 1, 'componentType': 5126, 'count': int(arr.shape[0]), 'type': typ}
        if minmax:
            acc['min'] = [float(arr.min())]; acc['max'] = [float(arr.max())]
        j['accessors'].append(acc)
        return len(j['accessors']) - 1
    tin = push(times, 'SCALAR', True)
    tconst = push(np.array([times[0], times[-1]]), 'SCALAR', True)
    anim = {'name': name, 'channels': [], 'samplers': []}
    def chan(node, path, acc, const=False):
        anim['samplers'].append({'input': tconst if const else tin, 'interpolation': 'LINEAR', 'output': acc})
        anim['channels'].append({'sampler': len(anim['samplers']) - 1, 'target': {'node': node, 'path': path}})
    hips_i = rig.idx['hips']
    for b, i in rig.idx.items():
        chan(i, 'rotation', push(np.array(rot[b]), 'VEC4'))
        if i == hips_i:
            base = rig.Lt[i]; pq = rig.Gr.get(rig.parent.get(i), np.array([0, 0, 0, 1.0])) if rig.parent.get(i) is not None else np.array([0, 0, 0, 1.0])
            tr = [base + qrot(qconj(pq), h) for h in hipt]
            chan(i, 'translation', push(np.array(tr), 'VEC3'))
        else:
            chan(i, 'translation', push(np.array([rig.Lt[i], rig.Lt[i]]), 'VEC3'), const=True)
        chan(i, 'scale', push(np.array([rig.Ls[i], rig.Ls[i]]), 'VEC3'), const=True)
    j['animations'].append(anim)

def main():
    path = sys.argv[1]; force = '--force' in sys.argv
    only = [a.split('=', 1)[1] for a in sys.argv if a.startswith('--only=')]
    j, binb = load(path)
    rig = Rig(j)
    have = {a.get('name') for a in j.get('animations', [])}
    ours = set(clips_for(rig).keys())
    if force:
        j['animations'] = [a for a in j['animations'] if not (a.get('name') in ours and a.get('extras', {}).get('bq_presence'))]
        have = {a.get('name') for a in j.get('animations', [])}
    added = []
    for name, (keys, loop) in clips_for(rig).items():
        if name in have or (only and name not in only[0].split(',')):
            continue
        times, rot, hipt = bake(rig, keys, loop)
        add_clip(j, binb, rig, name, times, rot, hipt)
        j['animations'][-1]['extras'] = {'bq_presence': True, 'loop': loop}
        added.append(name)
    save(path, j, binb)
    print(path, 'added', added)

if __name__ == '__main__':
    main()
