"""Parts that all insects share: eyes, claws, legs and wings."""

import math
import random
import numpy as np
from mathutils import Vector
from kit import M, ball, loft, mesh


def eye(c, r, look, mat):
    """look: the place it stares at"""
    o = ball("eye", (0, 0, 0), 1, M[mat], 64)
    o.scale = (r, r, r) if np.isscalar(r) else r
    o.location = c
    d = Vector(look) - Vector(c)
    o.rotation_euler = (-d).to_track_quat("Y", "Z").to_euler()
    return o


def claw(p, q, r, mat):
    """a bent spike from p to q"""
    p, q = np.array(p, float), np.array(q, float)
    d = q - p
    side = np.cross(d, (0, 1, 0))
    side /= np.linalg.norm(side) + 1e-9
    mid = p + d * 0.5 + side * np.linalg.norm(d) * 0.16
    return loft("claw", [(*p, r), (*mid, r * 0.72), (*q, r * 0.04)], M[mat], 16, 12)


def limb(pts, mat, spikes=0, seed=1, joint=True):
    """A leg or an arm: thick at the joints, spikes along it. pts: its joints as [(x, y, z, radius)]"""
    o = []
    rng = random.Random(seed)
    for i in range(len(pts) - 1):
        a, b = np.array(pts[i], float), np.array(pts[i + 1], float)
        L = np.linalg.norm(b[:3] - a[:3])
        o.append(
            loft(
                "limb",
                [
                    (*a[:3], a[3] * 0.7),
                    (*(a[:3] * 0.86 + b[:3] * 0.14), a[3] * 1.05),
                    (*(a[:3] * 0.55 + b[:3] * 0.45), a[3] * 0.95),
                    (*(a[:3] * 0.12 + b[:3] * 0.88), b[3] * 0.62),
                    (*b[:3], b[3] * 0.78),
                ],
                M[mat],
                30,
                18,
                wob=0.012,
                seed=seed + i,
            )
        )
        if joint:
            o.append(ball("joint", a[:3], a[3] * 0.92, M[mat], 24))
        for k in range(spikes):
            t = 0.2 + 0.65 * k / max(1, spikes - 1)
            p = a[:3] * (1 - t) + b[:3] * t
            d = (b[:3] - a[:3]) / L
            s = np.cross(d, (0, 1, 0))
            s /= np.linalg.norm(s) + 1e-9
            if s[2] < 0:
                s = -s
            r = a[3] * (1 - t) + b[3] * t
            e = p + s * (r * 2.3 + 0.05 * rng.random()) + d * r * 1.1
            o.append(claw(p + s * r * 0.5, e, r * 0.36, mat))
    return o


def wing(root, tip, width, mat, sag=0, seed=0, back=0.25):
    """a membrane between a strong front edge and a curved rear edge"""
    root, tip = np.array(root, float), np.array(tip, float)
    d = tip - root
    L = np.linalg.norm(d)
    d /= L
    down = np.array([0, 0, -1.0]) - d * (-d[2])
    down /= np.linalg.norm(down)
    V = []
    F = []
    n, m = 44, 26
    for i in range(n):
        t = i / (n - 1)
        lead = root + d * L * t - down * math.sin(t * math.pi) * L * 0.1
        w = width * max(0, math.sin((0.06 + 0.94 * t) ** 0.8 * math.pi)) ** 0.62 * (0.55 + 0.5 * t)
        for j in range(m):
            u = j / (m - 1)
            p = lead + down * w * u - d * w * 0.35 * u * u
            p = p + np.array([0, 1, 0]) * (
                back * t * t + sag * u * (1 - u) * 2 + 0.05 * math.sin(9 * t + 3 * u + seed) + 0.035 * math.sin(17 * u + 5 * t)
            )
            V.append(p)
    for i in range(n - 1):
        for j in range(m - 1):
            F.append((i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j))
    frame = M["wine" if mat == "orange wing" else "red"]
    o = [mesh("wing", V, F, M[mat])]
    edge = [(*V[i * m], 0.075 * (1 - i / (n - 1) * 0.75)) for i in range(0, n, 4)] + [(*V[(n - 1) * m], 0.012)]
    o.append(loft("edge", edge, frame, 60, 10))
    for k in (6, 12, 18):  # ribs
        pts = []
        for i in range(2, n, 5):
            pts.append((*V[i * m + min(m - 1, int(k * (0.4 + 0.6 * i / n)))], 0.028 * (1 - i / n * 0.7)))
        o.append(loft("rib", pts, frame, 40, 8))
    return o
