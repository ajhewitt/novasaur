"""The exterminator. Every joint can be placed, the left hand can hold something, and his clothes follow."""

import math
import bpy
import numpy as np
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree
from kit import M, ball, box, cyl, fuse, link, loft, mesh, spline

# a fighting stance: where hips, hands, elbows, knees and ankles are (meters, he looks along +Y), how trunk and head are turned
STANCE = dict(
    pelvis=((0, 0, 0.86), -6, 4, -5),
    chest=(-9, 9, -11),
    head=(-66, 2, 4),
    RE=(0.47, -0.13, 1.17),
    RH=(0.66, 0.2, 1.27),
    LE=(-0.5, -0.03, 1.27),
    LH=(-0.73, 0.13, 1.5),
    KL=(-0.37, 0.15, 0.5),
    AL=(-0.63, 0.08, 0.125),
    KR=(0.33, 0.12, 0.49),
    AR=(0.43, -0.2, 0.125),
    FL=(-0.55, 0.83),
    FR=(0.55, 0.83),
    gun=(0.6, 0.76, 0.24),
)


def turned(pivot, to, yaw=0, pitch=0, roll=0):
    """a matrix that turns things around pivot and puts pivot at to. In degrees: yaw to the left, pitch back, roll to the right"""
    d = math.radians
    return (
        Matrix.Translation(Vector(to))
        @ Matrix.Rotation(d(yaw), 4, "Z")
        @ Matrix.Rotation(d(pitch), 4, "X")
        @ Matrix.Rotation(d(roll), 4, "Y")
        @ Matrix.Translation(-Vector(pivot))
    )


def tube(name, pts, mat, n=48, seg=32, power=2.4):
    """like loft, but it says at every point where its side is: pts=[(position, direction of the side, r1, r2)]"""
    s = spline([(*p, *q, a, b) for p, q, a, b in pts], n)
    P = s[:, :3]
    Q = s[:, 3:6]
    R = s[:, 6:]
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1)[:, None]
    V = []
    for i in range(n):
        q = Q[i] - T[i] * np.dot(Q[i], T[i])
        q /= np.linalg.norm(q)
        w = np.cross(q, T[i])
        for j in range(seg):
            a = 2 * math.pi * j / seg
            c, sn = math.cos(a), math.sin(a)
            e = 2 / power
            V.append(P[i] + q * math.copysign(abs(c) ** e, c) * R[i, 0] + w * math.copysign(abs(sn) ** e, sn) * R[i, 1])
    F = [(i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j) for i in range(n - 1) for j in range(seg)]
    V += [P[0], P[-1]]
    a, b = len(V) - 2, len(V) - 1
    F += [(a, (j + 1) % seg, j) for j in range(seg)] + [(b, (n - 1) * seg + j, (n - 1) * seg + (j + 1) % seg) for j in range(seg)]
    return mesh(name, V, F, mat)


def folds(o, segs, joints, flat, amp=0.0125):
    """Cloth: rings around trunk and limbs, more of them at the joints, few on the back where the print is.
    segs: (from, to, a number that sets the pattern), joints: (place, how much, how far), flat: the matrix of the back"""
    dg = bpy.context.evaluated_depsgraph_get()
    m = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    o.modifiers.clear()
    o.data = m
    n = len(m.vertices)
    P = np.empty(n * 3)
    m.vertices.foreach_get("co", P)
    P = P.reshape(-1, 3)
    Q = np.empty(n * 3)
    m.vertices.foreach_get("normal", Q)
    Q = Q.reshape(-1, 3)
    best = np.full(n, 1e9)
    S = np.zeros(n)
    for a, b, start in segs:  # how far every point is along the nearest segment
        a, b = np.array(a), np.array(b)
        L = np.linalg.norm(b - a)
        d = (b - a) / L
        t = np.clip((P - a) @ d, 0, L)
        r = np.linalg.norm(P - a - t[:, None] * d, axis=1)
        k = r < best
        best[k] = r[k]
        S[k] = start + t[k]
    bend = np.full(n, 0.42)
    for j, w, s in joints:
        bend += w * np.exp(-((np.linalg.norm(P - np.array(j), axis=1) / s) ** 2))
    I = np.array(flat.inverted())
    L = P @ I[:3, :3].T + I[:3, 3]
    back = (np.abs(L[:, 0]) < 0.17) & (L[:, 2] > 1.22) & (L[:, 2] < 1.52) & (L[:, 1] < 0)
    bend[back] *= 0.25
    D = np.empty(n)
    for i in range(n):
        x, y, z = P[i]
        s = S[i]
        a = noise.noise(Vector((x * 3.4, y * 3.4 + z * 3.4, s * 12.5)))
        b = noise.noise(Vector((x * 7 + 9, y * 7 + z * 7, s * 21)))
        c = noise.noise(Vector((x * 5 + 3, y * 5, z * 5)))
        D[i] = (1 - abs(a) * 2.3) + 0.5 * (1 - abs(b) * 2.3) + 0.7 * c - 0.8
    P += Q * (D * amp * bend)[:, None]
    m.vertices.foreach_set("co", P.reshape(-1))
    m.update()
    m.polygons.foreach_set("use_smooth", [True] * len(m.polygons))
    return o


def bones(sh, w, pole, l1=0.385, l2=0.385):
    """the elbow between shoulder and wrist. It points towards pole"""
    sh, w, pole = [np.array(v, float) for v in (sh, w, pole)]
    D = w - sh
    L = min(np.linalg.norm(D), 0.995 * (l1 + l2))
    D /= np.linalg.norm(D)
    a = (l1 * l1 - l2 * l2 + L * L) / 2 / L
    q = pole - D * np.dot(pole, D)
    return sh + D * a + q / np.linalg.norm(q) * math.sqrt(max(l1 * l1 - a * a, 0))


def trunk(p):
    """the matrices of hips, chest and head"""
    at, *turn = p["pelvis"]
    hips = turned((0, 0, 1.0), at, *turn)
    chest = turned((0, 0, 1.16), hips @ Vector((0, 0, 1.16)), *p["chest"])
    return hips, chest, turned((0, 0, 1.57), chest @ Vector((0, -0.005, 1.57)), *p["head"])


def shoulder(side=-1, pose={}):
    return np.array(trunk({**STANCE, **pose})[1] @ Vector((side * 0.205, -0.01, 1.455)))


def hand_axes(F, N):
    """of a left hand, at right angles: where the fingers point, out of the palm, towards the thumb"""
    F, N = np.array(F, float), np.array(N, float)
    F /= np.linalg.norm(F)
    N -= F * np.dot(N, F)
    N /= np.linalg.norm(N)
    return F, N, np.cross(N, F)


HAND = 1.38  # the size of his left hand, in its glove
# A bar lies in the crook between thumb and first finger: so far along the fingers, so far towards the thumb. The third number
# is the way from there to the middle of the grip
CROOK = 0.064, 0.030, 0.035


def grasp(W, F, N, el, bar, g, k=HAND):
    """A left hand in a rubber glove that holds a round bar. The wrist is straight, the bar comes out between thumb and first
    finger, the fingers go around one side and the thumb around the other.
    W: wrist, F and N: where the fingers and the palm point, el: elbow
    bar: [(x, y, z, radius)] from the end at the thumb on, g: which of them is the middle of the grip"""
    W = np.array(W, float)
    F, N, T = hand_axes(F, N)
    P = lambda f, t, n=0: W + (F * f + T * t + N * n) * k
    d = (W - el) / np.linalg.norm(W - el)
    mt = M["glove"]
    o = []
    Q = np.array([q[:3] for q in bar], float)[::-1]
    Rq = np.array([q[3] for q in bar], float)[::-1]
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))]
    g = len(Q) - 1 - g
    L -= L[g]  # now + is towards the thumb
    C = lambda a: np.array([np.interp(a * k, L, Q[:, j]) for j in range(3)])
    B = lambda a: (lambda v: v / np.linalg.norm(v))(C(a + 0.012) - C(a - 0.012))
    R = lambda a: np.interp(a * k, L, Rq)

    def pos(th, q, a):
        b = B(a)
        e1 = -N + b * np.dot(N, b)
        e1 /= np.linalg.norm(e1)
        e2 = np.cross(b, e1)
        e2 = e2 if np.dot(e2, T) < 0 else -e2
        th = math.radians(th)
        return C(a) + (e1 * math.cos(th) + e2 * math.sin(th)) * (R(a) + q * k)

    o.append(
        tube(
            "palm",
            [
                (W - d * 0.05 * k, T, 0.031 * k, 0.0255 * k),
                (W, T, 0.0305 * k, 0.0225 * k),
                (P(0.03, 0.002), T, 0.0375 * k, 0.021 * k),
                (P(0.06, 0.001), T, 0.0435 * k, 0.0185 * k),
                (P(0.083, -0.001), T, 0.0425 * k, 0.0145 * k),
            ],
            mt,
            30,
            28,
            2.8,
        )
    )
    o += [ball("pad", P(0.036, -0.022, 0.009), (0.0185 * k,) * 3, mt, 18), ball("pad", P(0.034, 0.026, 0.007), (0.0195 * k,) * 3, mt, 18)]
    KN = ((0.086, 0.0325, 0.0139), (0.0895, 0.0107, 0.0143), (0.085, -0.0116, 0.0138), (0.075, -0.0325, 0.0125))
    AK = [np.dot(P(f, t, -0.001) - C(0), B(0)) / k for f, t, r in KN]
    am = sum(AK) / 4 - 0.004
    be = math.degrees(math.acos(np.clip(np.dot(B(0), F), -1, 1)))
    tw = np.clip((be - 45) / 25, 0, 1)  # 1: the bar lies straight across the hand. The fingers lie side by side around it
    for i, (f, t, r) in enumerate(KN):
        a = am + (0.041, 0.0137, -0.0137, -0.040)[i]
        K = P(f, t, -0.001)
        aK = AK[i]
        pts = [
            (*P(f - 0.018, t * 0.97, 0.001), r * k),
            (*K, r * 1.08 * k),
            (*pos(84, r + 0.006, 0.35 * aK + 0.65 * a), r * 0.99 * k),
            (*pos(124, r + 0.003, a), r * 1.03 * k),
            (*pos(163, r, a), r * 0.94 * k),
            (*pos(198, r - 0.001, a), r * 0.8 * k),
        ]
        o += [
            loft("fing", pts, mt, 44, 16, up=tuple(B(a))),
            ball("knuckle", P(f - 0.003, t, -0.004), (r * 1.17 * k,) * 3, mt, 16),
            ball("joint", pts[3][:3], (r * 1.07 * k,) * 3, mt, 16),
            ball("tip", pts[-1][:3], (r * 0.8 * k,) * 3, mt, 14),
        ]
    th = [
        (*P(0.014, 0.02, 0.008), 0.0185 * k),
        (*pos(-50 + 4 * tw, 0.0172, -0.004 + 0.017 * tw), 0.0172 * k),
        (*pos(-83, 0.0152, 0.027 + 0.006 * tw), 0.0157 * k),
        (*pos(-112 - 8 * tw, 0.0128, 0.052 - 0.007 * tw), 0.0125 * k),
    ]
    o += [
        loft("thumb", th, mt, 36, 16),
        ball("joint", th[2][:3], (0.0166 * k,) * 3, mt, 16),
        ball("tip", th[3][:3], (0.0126 * k,) * 3, mt, 14),
    ]
    o.append(
        loft(
            "web",
            [
                (*pos(-52, 0.012, 0.004), 0.0125 * k),
                (*pos(-16, 0.0105, 0.021), 0.0118 * k),
                (*pos(18, 0.0105, 0.034), 0.0118 * k),
                (*pos(52, 0.0125, 0.039), 0.0125 * k),
            ],
            mt,
            24,
            14,
        )
    )
    glove = fuse(o, "glove", mt, 0.0029, 2)
    return [
        glove,
        loft(
            "glove",
            [
                (*(W - d * 0.14), 0.08),
                (*(W - d * 0.131), 0.083),
                (*(W - d * 0.12), 0.081),
                (*(W - d * 0.065), 0.06),
                (*(W - d * 0.015), 0.047),
            ],
            mt,
            22,
            28,
        ),
    ]


def lay(suit, T, way, w=0.02, th=0.0055, n=90):
    """A strap that lies on the overall, pulled tight. T: the matrix of the chest
    way: (side, height, 0) up his back, then (side, None, angle) over the shoulder and down the front"""
    b = BVHTree.FromPolygons([v.co for v in suit.data.vertices], [p.vertices for p in suit.data.polygons])
    R = T.to_3x3()
    q = spline([(x, z, 0) if z is not None else (x, 1.40, f) for x, z, f in way], n)
    O = []
    D = []
    r = []
    for x, z, f in q:  # f: 0 straight at his back, 90 from above, 180 from the front
        f = math.radians(min(max(f, 0), 180))
        d = Vector((0, -math.cos(f), math.sin(f)))
        o = Vector((x, -0.015, z))
        h = b.ray_cast(T @ (o + d * 0.6), (R @ -d).normalized())
        O.append(o)
        D.append(d)
        r.append(0.6 - h[3] if h[0] else np.nan)
    r = np.array(r)
    i = np.arange(n)
    g = ~np.isnan(r)
    r = np.interp(i, i[g], r[g]) + th + 0.002
    m = r.copy()
    for _ in range(400):
        m[1:-1] = np.maximum(r[1:-1], 0.5 * (m[:-2] + m[2:]) - 0.0002)
    for _ in range(60):  # no kinks, even if it presses into the cloth a little
        m[1:-1] = np.maximum(r[1:-1] - 0.0025, 0.25 * m[:-2] + 0.5 * m[1:-1] + 0.25 * m[2:])
    P = np.array([np.array(T @ (o + d * k)) for o, d, k in zip(O, D, m)])
    N = []
    for v, d in zip(P, D):
        c = b.find_nearest(Vector(v), 0.2)
        k = Vector(v) - c[0]
        N.append(np.array((k if k.length > 1e-4 else R @ d).normalized()))
    N = np.array(N)
    for _ in range(90):
        N[1:-1] = (N[:-2] + 2 * N[1:-1] + N[2:]) / 4
        N /= np.linalg.norm(N, axis=1)[:, None]
    t = np.gradient(P, axis=0)
    t /= np.linalg.norm(t, axis=1)[:, None]
    S = np.cross(t, N)
    S /= np.linalg.norm(S, axis=1)[:, None]
    N = np.cross(S, t)
    V = []
    K = 16
    for v, a, c in zip(P, S, N):
        for j in range(K):
            u = 2 * math.pi * j / K
            cu, su = math.cos(u), math.sin(u)
            V.append(v + a * math.copysign(abs(cu) ** 0.5, cu) * w + c * math.copysign(abs(su) ** 0.5, su) * th)
    return mesh(
        "strap",
        V,
        [(i * K + j, i * K + (j + 1) % K, (i + 1) * K + (j + 1) % K, (i + 1) * K + j) for i in range(n - 1) for j in range(K)],
        M["leather"],
    )


SUSPENDERS = {
    -1: [
        (-0.118, 1.06, 0),
        (-0.13, 1.14, 0),
        (-0.145, 1.22, 0),
        (-0.15, 1.32, 0),
        (-0.1415, 1.42, 0),
        (-0.134, None, 35),
        (-0.13, None, 80),
        (-0.13, None, 130),
        (-0.134, None, 175),
    ],
    1: [
        (0.118, 1.06, 0),
        (0.132, 1.14, 0),
        (0.152, 1.22, 0),
        (0.166, 1.32, 0),
        (0.168, 1.42, 0),
        (0.158, None, 35),
        (0.15, None, 80),
        (0.146, None, 130),
        (0.146, None, 175),
    ],
}


def around(zf, zb, w, n=61):
    """a strap around the back of his head. zf, zb: its height in front and behind"""
    o = []
    for t in np.linspace(-1, 1, n):
        f = math.radians(148 * t)
        z = zb + (zf - zb) * (1 - math.cos(f)) / 2
        d = np.array((math.sin(f), -math.cos(f)))
        r = []
        # how far out are head and hair along d, seen from (0, 0.02)?
        for (cx, cy, cz), (rx, ry, rz) in (((0, 0.03, 1.7), (0.082, 0.1, 0.115)), ((0, 0.012, 1.69), (0.087, 0.094, 0.085))):
            k = 1 - ((z - cz) / rz) ** 2
            if k <= 0:
                continue
            p = np.array((0 - cx, 0.02 - cy))
            A = (d[0] / rx) ** 2 + (d[1] / ry) ** 2
            B = 2 * (p[0] * d[0] / rx**2 + p[1] * d[1] / ry**2)
            D = B * B - 4 * A * ((p[0] / rx) ** 2 + (p[1] / ry) ** 2 - k)
            r.append((-B + math.sqrt(max(D, 0))) / 2 / A)
        o.append((d[0] * (max(r) + 0.004), 0.02 + d[1] * (max(r) + 0.004), z, 0.0042, w))
    return loft("strap", o, M["black"], 160, 12, up=(0, 0, 1), power=3.5)


def key(x=0.158, y=-0.107, z=1.012):
    """the key of the elevator on its ring, the ring in a loop on the belt"""
    c = lambda x, y, z, r, q, tilt=0, k=1: [
        (x + r * math.cos(t), y + tilt * r * math.sin(t), z + k * r * math.sin(t), q) for t in np.linspace(0, 2 * math.pi, 25)
    ]
    a = np.array((x + 0.004, y - 0.016, z - 0.079))
    b = np.array((x + 0.03, y - 0.02, z - 0.182))
    d = (b - a) / np.linalg.norm(b - a)
    n = np.cross(d, (0, -1, 0))
    n /= np.linalg.norm(n)
    n = n if n[0] > 0 else -n
    o = []
    o += [
        loft(
            "loop",
            [
                (x, y + 0.004, z + 0.052, 0.011, 0.003),
                (x, y - 0.008, z + 0.05, 0.011, 0.003),
                (x, y - 0.01, z + 0.02, 0.011, 0.003),
                (x, y - 0.01, z - 0.012, 0.011, 0.003),
                (x, y - 0.002, z - 0.018, 0.011, 0.003),
            ],
            M["leather"],
            30,
            10,
            up=(0, 1, 0),
            power=4,
        ),
        loft("ring", c(x, y - 0.009, z - 0.03, 0.026, 0.0042, 0.12), M["gold"], 48, 8),
        loft("keyb", c(x + 0.002, y - 0.015, z - 0.066, 0.021, 0.0062, 0.1, 0.85), M["gold"], 48, 10),
    ]
    o += [
        cyl("key", tuple(a), tuple(b), 0.0072, M["gold"], 14),
        cyl("keyc", tuple(a + d * 0.006), tuple(a + d * 0.016), 0.011, M["gold"], 14),
    ]
    for t, w in ((0.76, 0.021), (0.93, 0.028)):
        q = a + (b - a) * t
        m = loft("keyt", [(*(q + n * 0.002), 0.0085, 0.0042), (*(q + n * w), 0.0085, 0.0042)], M["gold"], 4, 12, up=(0, 1, 0), power=6)
        o.append(m)
    return o


def exterminator(at=(0, 0, 0), pose={}, holds=None, cable=()):
    """Gives him and his gun.
    pose: what differs from STANCE. holds: what the left hand has, as dict(W, F, N, pole, bar, g), see grasp() and bones()
    cable: places in the world between the pack on his back and the gun"""
    p = {**STANCE, **pose}
    V = lambda q: np.array(q, float)
    P = []
    X = Vector((1, 0, 0))
    Tp, Tc, Th = trunk(p)
    root = bpy.data.objects.new("HERO", None)
    link(root)
    E = {}
    for n, T in (("pelvis", Tp), ("chest", Tc), ("head", Th)):
        e = bpy.data.objects.new("H" + n, None)
        link(e)
        e.matrix_world = T
        E[n] = e
    # overall: trunk with a twist, limbs from joint to joint
    side = lambda T: np.array(T.to_3x3() @ X)
    mid = lambda a, b: (np.array(a) + np.array(b)) / 2
    q = lambda T, x, y, z: np.array(T @ Vector((x, y, z)))
    k = [
        tube(
            "s",
            [
                (q(Tp, 0, 0.0, 0.88), side(Tp), 0.165, 0.13),
                (q(Tp, 0, -0.005, 1.0), side(Tp), 0.19, 0.145),
                (mid(q(Tp, 0, -0.01, 1.12), q(Tc, 0, -0.01, 1.12)), mid(side(Tp), side(Tc)), 0.174, 0.132),
                (q(Tc, 0, -0.02, 1.28), side(Tc), 0.2, 0.145),
                (q(Tc, 0, -0.02, 1.42), side(Tc), 0.235, 0.145),
                (q(Tc, 0, -0.01, 1.5), side(Tc), 0.17, 0.11),
                (q(Tc, 0, 0.0, 1.56), side(Tc), 0.075, 0.07),
            ],
            M["overall"],
        )
    ]
    J = {}
    segs = [(q(Tp, 0, 0, 0.95), q(Tc, 0, 0, 1.5), 0)]
    joints = [(mid(q(Tp, 0, 0, 1.1), q(Tc, 0, 0, 1.1)), 0.9, 0.16)]
    for a, n, w in ((-1, "L", (0.9188, 1.71946, 2.551114, 2.936114)), (1, "R", (3.876944, 4.666279, 5.531885, 6.294976))):
        h = q(Tp, a * 0.1, 0.0, 0.95)
        kn, an = V(p["K" + n]), V(p["A" + n])
        sh = q(Tc, a * 0.205, -0.01, 1.455)
        el, ha = V(p[n + "E"]), V(p[n + "H"])
        full = n == "L" and holds
        if full:
            ha = V(holds["W"])
            el = bones(sh, ha, holds["pole"])
        d = (an - kn) / np.linalg.norm(an - kn)
        J[n] = (h, kn, an, sh, el, ha)
        k.append(
            loft(
                "s",
                [
                    (*h, 0.125, 0.13),
                    (*(h * 0.55 + kn * 0.45), 0.114, 0.12),
                    (*kn, 0.09, 0.097),
                    (*(kn * 0.45 + an * 0.55), 0.084, 0.09),
                    (*(an - d * 0.1), 0.05, 0.05),
                ],
                M["overall"],
                44,
                24,
                up=(0, 1, 0),
            )
        )
        k.append(ball("s", sh, (0.1, 0.1, 0.098), M["overall"], 28))
        he = ha - (ha - el) / np.linalg.norm(ha - el) * (0.105 if full else 0)
        k.append(
            loft(
                "s",
                [(*sh, 0.09), (*(sh * 0.5 + el * 0.5), 0.084), (*el, 0.077), (*(el * 0.5 + he * 0.5), 0.068), (*he, 0.057)],
                M["overall"],
                44,
                22,
            )
        )
        segs += [(h, kn, w[0]), (kn, an, w[1]), (sh, el, w[2]), (el, ha, w[3])]
        joints += [(kn, 1.0, 0.13), (an - d * 0.15, 1.0, 0.12), (el, 0.6 if full else 1.0, 0.12), (h, 0.9, 0.14), (sh, 0.5, 0.12)]
    suit = folds(fuse(k, "suit", M["overall"], 0.0085, 5), segs, joints, Tc)
    P.append(suit)
    # the print follows the back
    for nd in M["overall"].node_tree.nodes:
        if nd.type == "TEX_COORD" and any(l.to_node.type == "SEPXYZ" for l in nd.outputs["Object"].links):
            nd.object = E["chest"]
    for a, n in ((-1, "L"), (1, "R")):
        h, kn, an, sh, el, ha = J[n]
        up = (kn - an) / np.linalg.norm(kn - an)
        f = V((*p["F" + n], 0))
        f /= np.linalg.norm(f)
        g = lambda u, v, w=0: an + up * u + f * v + V((0, 0, w))
        P.append(
            loft(
                "boot",
                [(*g(0.215, 0), 0.112, 0.114), (*g(0.15, 0), 0.098, 0.102), (*g(0.06, 0), 0.084, 0.09), (*g(-0.03, 0.0), 0.08, 0.088)],
                M["rubber"],
                24,
                24,
                up=(0, 1, 0),
            )
        )
        P.append(loft("cuff", [(*g(0.232, 0), 0.118, 0.12), (*g(0.2, 0), 0.118, 0.12)], M["black"], 8, 24, up=(0, 1, 0)))
        z = an[2] - 0.065
        b = [an + f * t for t in (-0.1, -0.02, 0.13, 0.24)]
        P.append(
            loft(
                "boot",
                [
                    (b[0][0], b[0][1], z, 0.06, 0.05),
                    (b[1][0], b[1][1], z + 0.01, 0.088, 0.07),
                    (b[2][0], b[2][1], z + 0.005, 0.092, 0.062),
                    (b[3][0], b[3][1], z - 0.01, 0.06, 0.045),
                ],
                M["rubber"],
                24,
                24,
            )
        )
        P.append(
            loft(
                "sole",
                [
                    (b[0][0] - f[0] * 0.02, b[0][1] - f[1] * 0.02, z - 0.045, 0.06, 0.014),
                    (b[1][0], b[1][1], z - 0.045, 0.09, 0.014),
                    (b[2][0], b[2][1], z - 0.045, 0.095, 0.014),
                    (b[3][0] + f[0] * 0.02, b[3][1] + f[1] * 0.02, z - 0.045, 0.06, 0.014),
                ],
                M["black"],
                24,
                20,
                power=3.5,
            )
        )
        d = (ha - el) / np.linalg.norm(ha - el)
        if n == "L" and holds:
            P += grasp(ha, holds["F"], holds["N"], el, holds["bar"], holds["g"])
            continue
        P.append(loft("glove", [(*(ha - d * 0.07), 0.078), (*ha, 0.068), (*(ha + d * 0.035), 0.05)], M["rubber"], 16, 20))
        P.append(ball("fist", ha + d * 0.075, (0.058, 0.064, 0.064), M["rubber"], 28))
        sd = np.cross(d, (0, 1, 0))
        sd /= np.linalg.norm(sd)
        for i in range(4):
            w = ha + d * (0.05 + 0.027 * i) + V((0, 0.05, 0))
            if n == "L":
                e = w + d * 0.05 + V((0, 0.05, 0.02))
                P.append(
                    loft(
                        "fing",
                        [(*(w - sd * 0.02), 0.017), (*e, 0.0165), (*(e + d * 0.035 + V((0, 0.0, -0.03))), 0.012)],
                        M["rubber"],
                        14,
                        12,
                    )
                )
            else:
                P.append(
                    loft(
                        "fing",
                        [(*(w - sd * 0.035), 0.016), (*w + V((0, 0.012, 0)), 0.0175), (*(w + sd * 0.035), 0.015)],
                        M["rubber"],
                        10,
                        12,
                    )
                )
    # upper body: collar, straps, pack
    C = [
        loft("collar", [(0, -0.012, 1.525, 0.098, 0.092), (0, -0.005, 1.585, 0.088, 0.083)], M["overall"], 10, 24, up=(0, 1, 0)),
        box("pack", (0, -0.2, 1.06), (0.3, 0.1, 0.19), M["steel"], bevel=0.022),
    ]
    for a in (-1, 1):
        P.append(lay(suit, Tc, SUSPENDERS[a]))
        C.append(
            loft(
                "cell",
                [
                    (a * 0.078, -0.262, 0.985, 0.03),
                    (a * 0.078, -0.262, 1.0, 0.047),
                    (a * 0.078, -0.262, 1.13, 0.047),
                    (a * 0.078, -0.262, 1.145, 0.03),
                ],
                M["cyan"],
                16,
                24,
                up=(0, 1, 0),
            )
        )
        for z in (0.985, 1.032, 1.08, 1.145):
            C.append(
                loft(
                    "cage",
                    [(a * 0.078 + 0.052 * math.cos(t), -0.262 + 0.052 * math.sin(t), z, 0.0065) for t in np.linspace(0, 2 * math.pi, 17)],
                    M["silver"],
                    36,
                    8,
                )
            )
    C += [
        cyl("valve", (0, -0.245, 1.12), (0, -0.275, 1.12), 0.017, M["gold"], 16),
        cyl("port", (0.13, -0.2, 1.09), (0.178, -0.2, 1.092), 0.023, M["silver"], 20),
    ]
    for o in C:
        o.parent = E["chest"]
    B = [
        loft(
            "belt",
            [(0.2 * math.cos(t), -0.005 + 0.155 * math.sin(t), 1.035, 0.008, 0.026) for t in np.linspace(0, 2 * math.pi, 33)],
            M["leather"],
            80,
            12,
            power=4,
        ),
        *key(),
    ]
    for o in B:
        o.parent = E["pelvis"]
    # head: hard hat, goggles, respirator
    A = [
        loft("neck", [(0, -0.005, 1.5, 0.062), (0, 0.02, 1.64, 0.058)], M["skin"], 10, 20, up=(0, 1, 0)),
        ball("head", (0, 0.03, 1.7), (0.082, 0.1, 0.115), M["skin"], 36),
        ball("hair", (0, 0.012, 1.69), (0.087, 0.094, 0.085), M["hair"], 32),
        loft("nose", [(0, 0.115, 1.745, 0.012), (0, 0.138, 1.705, 0.017), (0, 0.148, 1.685, 0.015)], M["skin"], 12, 12),
    ]
    for a in (-1, 1):
        A += [ball("ear", (a * 0.084, 0.035, 1.69), (0.014, 0.026, 0.034), M["skin"], 16)]
        A += [
            cyl("can", (a * 0.045, 0.135, 1.635), (a * 0.105, 0.165, 1.622), 0.036, M["rubber"], 24),
            cyl("canf", (a * 0.103, 0.164, 1.6225), (a * 0.112, 0.1685, 1.6205), 0.037, M["filter"], 24),
            ball("lens", (a * 0.034, 0.128, 1.728), (0.032, 0.014, 0.026), M["lens"], 24),
        ]
    A += [around(1.722, 1.708, 0.0135), around(1.648, 1.655, 0.0095)]  # the straps of goggles and mask
    A += [
        loft(
            "mask",
            [(0, 0.09, 1.665, 0.05, 0.05), (0, 0.135, 1.645, 0.052, 0.042), (0, 0.165, 1.63, 0.034, 0.03), (0, 0.18, 1.625, 0.018, 0.018)],
            M["rubber"],
            20,
            24,
        ),
        loft(
            "gog",
            [
                (-0.078, 0.09, 1.728, 0.024, 0.034),
                (-0.03, 0.122, 1.73, 0.022, 0.036),
                (0.03, 0.122, 1.73, 0.022, 0.036),
                (0.078, 0.09, 1.728, 0.024, 0.034),
            ],
            M["rubber"],
            24,
            16,
            up=(0, 0, 1),
            power=3,
        ),
    ]
    A += [
        ball("hat", (0, 0.02, 1.752), (0.122, 0.142, 0.125), M["hat"], 48, fn=lambda u: 1 if u.z > -0.05 else 0.02),
        loft(
            "brim",
            [
                (
                    0.135 * math.cos(t),
                    0.025 + 0.165 * math.sin(t) + (0.03 if math.sin(t) > 0.3 else 0),
                    1.749 - 0.012 * math.sin(t) ** 2,
                    0.02,
                    0.007,
                )
                for t in np.linspace(0, 2 * math.pi, 33)
            ],
            M["hat"],
            80,
            10,
        ),
        loft(
            "band",
            [(0.1218 * math.cos(t), 0.02 + 0.1418 * math.sin(t), 1.771, 0.0032, 0.0075) for t in np.linspace(0, 2 * math.pi, 49)],
            M["black"],
            120,
            10,
            power=3,
        ),
        cyl("lamp", (0, 0.15, 1.797), (0, 0.2, 1.802), 0.034, M["steel"]),
        ball("lampg", (0, 0.2, 1.802), (0.03, 0.014, 0.03), M["lamp"], 20),
    ]
    for x in (-0.036, 0, 0.036):
        A.append(
            loft(
                "ridge",
                [
                    (x, -0.115, 1.782, 0.01),
                    (x, -0.08, 1.847, 0.013),
                    (x, 0.02, 1.882 - 0.1 * abs(x), 0.014),
                    (x, 0.12, 1.847, 0.013),
                    (x, 0.155, 1.787, 0.01),
                ],
                M["hat"],
                36,
                10,
            )
        )
    for o in A:
        o.parent = E["head"]
    G = gun()
    ha = J["R"][5]
    d = Vector(p["gun"])
    G.matrix_world = (
        Matrix.Translation(Vector(ha) + d.normalized() * 0.09 + Vector((0, 0.02, 0.06))) @ d.to_track_quat("Y", "Z").to_matrix().to_4x4()
    )
    bpy.context.view_layer.update()
    a = Tc @ Vector((0.17, -0.2, 1.092))
    o = Tc.to_3x3() @ Vector((1, 0, 0))
    b = G.matrix_world @ Vector((0, 0.092, -0.055))
    w = G.matrix_world.to_3x3() @ Vector((0, 0, -1))
    at0 = Vector(at)
    c = [*a, 0.016], [*(a + o * 0.03), 0.016], *[[*(Vector(q) - at0), 0.016] for q in cable], [*(b + w * 0.06), 0.016], [*b, 0.016]
    P.append(loft("hose", c, M["rubber"], 90, 14))
    P.append(cyl("ferrule", tuple(b + w * 0.045), tuple(b), 0.023, M["silver"], 20))
    for o in P + [G] + list(E.values()):
        o.parent = root
    root.location = at
    bpy.context.view_layer.update()
    return root, G


def gun():
    """the plasma gun, points along +Y"""
    g = [
        box("gb", (0, 0.05, 0), (0.085, 0.36, 0.12), M["silver"], bevel=0.022),
        box("gt", (0, 0.03, 0.075), (0.05, 0.27, 0.045), M["steel"], bevel=0.012),
        box("stock", (0, -0.2, -0.01), (0.055, 0.2, 0.085), M["rubber"], bevel=0.018),
        loft("grip", [(0, -0.03, -0.05, 0.026, 0.034), (0, -0.06, -0.15, 0.026, 0.034)], M["rubber"], 12, 16, up=(0, 1, 0)),
        loft("fgrip", [(0, 0.19, -0.05, 0.024, 0.03), (0, 0.2, -0.13, 0.024, 0.03)], M["rubber"], 12, 16, up=(0, 1, 0)),
        cyl("bar", (0, 0.2, 0), (0, 0.58, 0), 0.034, M["steel"], 28),
        cyl("tube", (0, 0.24, 0), (0, 0.54, 0), 0.044, M["bright cyan"], 28),
    ]
    for i in range(6):
        y = 0.25 + 0.055 * i
        g.append(
            loft(
                "coil", [(0.058 * math.cos(t), y, 0.058 * math.sin(t), 0.013) for t in np.linspace(0, 2 * math.pi, 17)], M["silver"], 40, 10
            )
        )
    g += [
        loft(
            "muz",
            [(0, 0.54, 0, 0.05), (0, 0.6, 0, 0.064), (0, 0.67, 0, 0.078), (0, 0.672, 0, 0.066), (0, 0.62, 0, 0.05)],
            M["silver"],
            30,
            28,
        ),
        box("sight", (0, 0.12, 0.115), (0.016, 0.05, 0.035), M["steel"], bevel=0.004),
        box("win", (0.043, 0.05, 0.012), (0.004, 0.17, 0.04), M["cyan"]),
        box("win", (-0.043, 0.05, 0.012), (0.004, 0.17, 0.04), M["cyan"]),
        ball("gball", (0, 0.7, 0), 0.05, M["plasma"], 24),
    ]
    e = bpy.data.objects.new("GUN", None)
    link(e)
    for o in g:
        o.parent = e
    return e
