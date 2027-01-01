"""What a fight leaves in the air: a broken tusk, splinters, slime, pieces of shell."""

import math
import random
import numpy as np
from mathutils import Euler, Vector
from kit import M, ball, group, loft, mesh, spline


def broken(pts, end, out, slope, seed, lines, seg=72, n=110, bite=0.0165, run=0.085):
    """A piece of a tusk with a broken end, hollow, with marrow in it. pts: [(x, y, z, radius)], end: 0 the first point, 1 the last one
    out: the side on which the break slopes away, slope: how far. lines: where cracks run on from the edge, in degrees
    """
    rng = random.Random(seed)
    s = spline(pts, n)
    C = s[:, :3]
    r = np.maximum(s[:, 3], 1e-4)
    T = np.gradient(C, axis=0)
    T /= np.linalg.norm(T, axis=1)[:, None]
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))]
    ic = (n - 1) * end
    Lc = L[ic]
    sg = -1 if end else 1
    out = np.array(out, float)
    o = []
    U = np.array([(lambda v: v / np.linalg.norm(v))(out - t * np.dot(out, t)) for t in T])
    W = np.cross(T, U)
    th = np.linspace(0, 2 * math.pi, seg, endpoint=False)
    opn = (1 + np.cos(th)) / 2

    def teeth(k, q):
        x = np.sort(np.array([(i + q.uniform(-0.32, 0.32)) * 2 * math.pi / k for i in range(k)]))
        y = np.array([(1 if i % 2 else -1) * q.uniform(0.45, 1.25) for i in range(k)])
        return np.interp(th, np.r_[x[-1] - 2 * math.pi, x, x[0] + 2 * math.pi], np.r_[y[-1], y, y[0]])

    g = slope * opn + bite * teeth(13, random.Random(seed)) + 0.0055 * teeth(27, rng)
    g -= g.min()
    V = []
    dirv = lambda i, a: U[i] * math.cos(a) + W[i] * math.sin(a)
    for i in range(n):
        f = max(0, 1 - abs(L[i] - Lc) / max(run, 1.4 * g.max()))
        for j in range(seg):
            V.append(C[i] + dirv(i, th[j]) * r[i] + T[i] * sg * g[j] * f)
    F = [(x * seg + j, x * seg + (j + 1) % seg, (x + 1) * seg + (j + 1) % seg, (x + 1) * seg + j) for x in range(n - 1) for j in range(seg)]
    far = 0 if end else n - 1
    V.append(C[far])
    F += [(n * seg, far * seg + j, far * seg + (j + 1) % seg) for j in range(seg)]
    o.append(mesh("jaw", V, F, M["bone"]))
    ring = np.array(V[ic * seg : (ic + 1) * seg])
    t = T[ic] * sg
    mid = float(g.mean())
    cap = lambda q, dp, nz: [
        C[ic] + dirv(ic, th[j]) * r[ic] * q + t * (g[j] * (0.35 + 0.65 * q) + mid * 0.65 * (1 - q) + dp + nz * rng.uniform(-1, 1))
        for j in range(seg)
    ]
    q = [(j, (j + 1) % seg, seg + (j + 1) % seg, seg + j) for j in range(seg)]
    R2 = cap(0.76, 0.003, 0.0022)
    o.append(mesh("jawrim", list(ring) + R2, q, M["bone"]))
    R3 = cap(0.7, 0.012, 0.002)
    R4 = cap(0.36, 0.03, 0.003)
    o.append(
        mesh(
            "jawin",
            R2 + R3 + R4 + [C[ic] + t * (mid + 0.036)],
            q + [tuple(v + seg for v in w) for w in q] + [(2 * seg + j, 2 * seg + (j + 1) % seg, 3 * seg) for j in range(seg)],
            M["marrow"],
        )
    )
    for a0 in lines:  # fine cracks that run on from the edge
        ph = math.radians(a0 + rng.uniform(-6, 6))
        ln = rng.uniform(0.045, 0.09)
        x = ph
        P = []
        for z in range(9):
            i = int(np.clip(np.searchsorted(L, Lc + sg * (np.interp(ph % (2 * math.pi), th, g) + ln * z / 8 - 0.006)), 0, n - 1))
            x += rng.uniform(-0.13, 0.13) if z else 0
            P.append((*(C[i] + dirv(i, x) * r[i] * 1.003), 0.0034 * (1 - z / 8) ** 0.7 + 0.0006))
        o.append(loft("hair", P, M["crack"], 40, 7))
    return o


def chips(at, d, n, L, seed, s):
    """n splinters that fly from at towards d, L far"""
    rng = random.Random(seed)
    P = []
    d = np.array(d, float)
    d /= np.linalg.norm(d)
    for i in range(n):
        v = d * 1.05 + np.array([rng.gauss(0, 0.55) for _ in range(3)])
        v /= np.linalg.norm(v)
        t = rng.uniform(0.22, 1.15)
        p = np.array(at, float) + v * L * t
        a = s * rng.uniform(0.45, 1.15) * (1.15 - 0.35 * t)
        w = a * rng.uniform(0.28, 0.5)
        h = a * rng.uniform(0.16, 0.3)
        R = np.array(Euler([rng.uniform(0, 6.3) for _ in range(3)]).to_matrix())
        V = [
            np.array(q) * [a, w, h] + [0, 0, 0]
            for q in (
                (-1, -0.6, -0.5),
                (-0.7, 0.9, -0.4),
                (0.9, 0.35, -0.3),
                (0.6, -0.8, -0.5),
                (-0.8, -0.3, 0.7),
                (-0.2, 0.6, 0.8),
                (1.25, 0.0, 0.25),
                (0.1, -0.6, 0.9),
            )
        ]
        V = [R @ (q * (1 + np.array([rng.uniform(-0.2, 0.2) for _ in range(3)]))) + p for q in V]
        P.append(
            mesh("chip", V, [(0, 1, 2, 3), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 3), (3, 6, 7), (0, 3, 7, 4), (4, 7, 6, 5)], M["bone"], False)
        )
    return group("SHARDS", P)


def splash(at, d, n, L, seed):
    """slime that bursts out of at, mostly towards d: threads and drops"""
    rng = random.Random(seed)
    P = []
    d = np.array(d, float)
    d /= np.linalg.norm(d)
    at = np.array(at, float)
    for i in range(n):
        v = d * 0.9 + np.array([rng.gauss(0, 0.62) for _ in range(3)])
        v /= np.linalg.norm(v)
        l = L * rng.uniform(0.35, 1.25)
        r = rng.uniform(0.012, 0.034)
        g = np.array([0, 0, -0.35 * l * rng.random()])
        pts = [(*at, r * 2.2)]
        for t in (0.3, 0.6, 0.85, 1.0):
            pts.append((*(at + v * l * t + g * t * t + np.array([rng.gauss(0, 0.02) for _ in range(3)]) * t), r * (1.5 - 1.35 * t)))
        P.append(loft("sp", pts, M["slime"], 22, 8))
        for k in range(rng.randint(1, 4)):
            t = rng.uniform(1.05, 1.9)
            q = rng.uniform(0.008, 0.034)
            P.append(
                ball("dr", at + v * l * t + g * t * t + np.array([rng.gauss(0, 0.05) for _ in range(3)]), (q, q, q * 1.3), M["slime"], 12)
            )
    return group("SPLASH", P)


def shards(at, d, n, L, seed, s=0.12):
    """pieces of shell in the air"""
    rng = random.Random(seed)
    P = []
    d = np.array(d, float)
    d /= np.linalg.norm(d)
    for i in range(n):
        v = d * 0.7 + np.array([rng.gauss(0, 0.7) for _ in range(3)])
        v /= np.linalg.norm(v)
        p = np.array(at) + v * L * rng.uniform(0.4, 1.2)
        a, b = s * rng.uniform(0.4, 1.2), s * rng.uniform(0.3, 0.8)
        R = Euler([rng.uniform(0, 6.3) for _ in range(3)]).to_matrix()
        V = []
        F = []
        m = 7
        for y in range(m):
            for x in range(m):
                u, w = 2 * x / (m - 1) - 1, 2 * y / (m - 1) - 1
                q = 1 - 0.3 * abs(w) * rng.uniform(0.7, 1.2)
                V.append(np.array(R @ Vector((a * u * q, b * w, 0.35 * a * (1 - u * u)))) + p)
        for y in range(m - 1):
            for x in range(m - 1):
                F.append((y * m + x, y * m + x + 1, (y + 1) * m + x + 1, (y + 1) * m + x))
        P.append(mesh("sh", V, F, M["teal"]))
    return group("SHARDS", P)
