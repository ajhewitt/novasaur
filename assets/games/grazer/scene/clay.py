"""Smooth bodies: balls, bones and tubes that melt into each other like clay.

    c = Clay()
    c.egg((0, 0, 1), (0.4, 0.3, 0.5))
    c.bone((0, 0, 1), (0.5, 0, 1.2), 0.1, 0.08, melt=0.1)
    c.cut.ball((0, -0.3, 1.1), 0.1)
    c.mesh("body", M["green"], 0.012, ((-1, -1, 0), (1, 1, 2)))

Every part is a function that tells how far a point is from its surface. That makes it easy to melt, cut and offset them. The skin
is where the distance is zero.
"""

import numpy as np
from mathutils import Euler
from skimage.measure import marching_cubes
from kit import mesh, spline


def melted(a, b, k):
    """the smaller one of two distances, with a round transition as wide as k"""
    if k <= 0:
        return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def turned(rot):
    return np.array(rot, float) if np.ndim(rot) == 2 else np.array(Euler(rot).to_matrix())


def ball(c, r):
    c = np.array(c, float)
    return lambda p: np.linalg.norm(p - c, axis=1) - r


def egg(c, r, rot=(0, 0, 0)):
    c, r, m = np.array(c, float), np.array(r, float), turned(rot)

    def f(p):
        q = (p - c) @ m
        a, b = np.linalg.norm(q / r, axis=1), np.linalg.norm(q / (r * r), axis=1)
        return a * (a - 1) / np.maximum(b, 1e-9)

    return f


def bone(a, b, ra, rb):
    """two balls and what is between them"""
    a, b = np.array(a, float), np.array(b, float)
    ba = b - a
    l2 = ba @ ba
    if l2 < 1e-12 or l2 <= (ra - rb) ** 2:
        return ball(a, ra) if ra > rb else ball(b, rb)
    rr = ra - rb
    a2, il2 = l2 - rr * rr, 1 / l2

    def f(p):
        pa = p - a
        y = pa @ ba
        z = y - l2
        q = pa * l2 - y[:, None] * ba
        x2 = np.einsum("ij,ij->i", q, q)
        y2, z2 = y * y * l2, z * z * l2
        k = np.sign(rr) * rr * rr * x2
        d = (np.sqrt(np.maximum(x2 * a2 * il2, 0)) + y * rr) * il2 - ra
        d = np.where(np.sign(y) * a2 * y2 < k, np.sqrt(x2 + y2) * il2 - ra, d)
        return np.where(np.sign(z) * a2 * z2 > k, np.sqrt(x2 + z2) * il2 - rb, d)

    return f


def tube(pts, n=40, melt=0.0):
    """[(x, y, z, radius)], smooth between them"""
    s = spline(pts, n) if len(pts) > 2 else np.array(pts, float)
    parts = [bone(s[i, :3], s[i + 1, :3], max(s[i, 3], 1e-3), max(s[i + 1, 3], 1e-3)) for i in range(len(s) - 1)]

    def f(p):
        d = parts[0](p)
        for q in parts[1:]:
            d = melted(d, q(p), melt)
        return d

    return f


class Clay:
    def __init__(s, cutter=True):
        s.parts = []
        if cutter:
            s.cut = Clay(False)

    def add(s, f, melt=0.06):
        s.parts.append((f, melt))
        return s

    def ball(s, c, r, melt=0.06):
        return s.add(ball(c, r), melt)

    def egg(s, c, r, rot=(0, 0, 0), melt=0.06):
        return s.add(egg(c, r, rot), melt)

    def bone(s, a, b, ra, rb, melt=0.06):
        return s.add(bone(a, b, ra, rb), melt)

    def tube(s, pts, n=40, melt=0.06):
        return s.add(tube(pts, n), melt)

    def __call__(s, p):
        d = None
        for f, k in s.parts:
            d = f(p) if d is None else melted(d, f(p), k)
        if getattr(s, "cut", None) and s.cut.parts:
            for f, k in s.cut.parts:
                d = -melted(-d, f(p), k)
        return d

    def mesh(s, name, mat, size, room, only=None, soft=0.02):
        """The skin as an object. size: how fine. room: two corners around it. only: another shape, keep what is inside of it, with
        edges as round as soft"""
        field = s if only is None else lambda p: -melted(-s(p), -only(p), soft)
        return skin(field, name, mat, size, room)


def skin(field, name, mat, size, room):
    lo, hi = np.array(room[0], float) - size * np.array((0.313, 0.427, 0.271)), np.array(room[1], float)  # off the round numbers, or some triangles have no area
    n = np.ceil((hi - lo) / size).astype(int) + 1
    B = 12  # blocks of 12 x 12 x 12 points. Those that are far from the surface need only one value
    m = (n + B - 1) // B
    n = m * B
    axis = [lo[i] + size * np.arange(n[i]) for i in range(3)]
    mid = [lo[i] + size * (np.arange(m[i]) * B + (B - 1) / 2) for i in range(3)]
    C = np.stack(np.meshgrid(*mid, indexing="ij"), -1).reshape(-1, 3)
    d = field(C)
    near = np.abs(d) < size * B * 1.35
    V = np.repeat(np.repeat(np.repeat(d.reshape(m), B, 0), B, 1), B, 2).astype(np.float32)
    I = np.argwhere(near.reshape(m))
    for k in range(0, len(I), 60):
        J = I[k : k + 60]
        pts = []
        for i, j, l in J:
            g = np.meshgrid(axis[0][i * B : i * B + B], axis[1][j * B : j * B + B], axis[2][l * B : l * B + B], indexing="ij")
            pts.append(np.stack(g, -1).reshape(-1, 3))
        v = field(np.concatenate(pts)).reshape(len(J), B, B, B)
        for (i, j, l), b in zip(J, v):
            V[i * B : i * B + B, j * B : j * B + B, l * B : l * B + B] = b
    if V.min() > 0 or V.max() < 0:
        raise ValueError(name + " is empty")
    v, f, _, _ = marching_cubes(V, 0, spacing=(size,) * 3)
    return mesh(name, v + lo, f[:, ::-1], mat)
