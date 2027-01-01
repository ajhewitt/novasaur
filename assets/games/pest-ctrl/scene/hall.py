"""The nest on floor 5, and the elevator that he comes from."""

import math
import random
import numpy as np
from mathutils import Vector, noise
from kit import M, ball, box, loft, mesh


def nest():
    """floor, ceiling, back wall and the pillars between them"""
    mesh("floor", [(-16, -9, 0), (16, -9, 0), (16, 24, 0), (-16, 24, 0)], [(0, 1, 2, 3)], M["floor"])
    sheet("ceiling", (-16, -5, 9), (32, 0, 0), (0, 30, 0), 70, 70, 1.1, 0.33, 3)
    sheet("wall", (-18, 22, -1), (36, 0, 0), (0, 0, 12), 60, 30, 1.2, 0.3, 8)
    for seed, (x, y, r) in enumerate(
        (
            (-4.7, 1.2, 0.85),
            (4.9, 1.6, 0.85),
            (-5.4, 6.5, 1),
            (5.6, 7, 1),
            (-4.2, 12, 1),
            (4.4, 12.5, 1),
            (-8.5, 3.5, 1.2),
            (8.8, 4.2, 1.2),
            (-1.6, 17.5, 1),
            (2.4, 18, 1),
            (-9, 11, 1.3),
            (9, 11, 1.3),
        ),
        1,
    ):
        pillar(x, y, r, seed)


def sheet(name, p, u, v, n, m, bumps, scale, seed):
    """a wall of wax: from corner p along u and v, in n by m pieces"""
    p, u, v = Vector(p), Vector(u), Vector(v)
    V = [p + u * (i / n) + v * (j / m) for i in range(n + 1) for j in range(m + 1)]
    V = [q + noise.noise_vector(q * scale + Vector((seed, seed * 2, 0))) * bumps for q in V]
    F = [(i * (m + 1) + j, i * (m + 1) + j + 1, (i + 1) * (m + 1) + j + 1, (i + 1) * (m + 1) + j) for i in range(n) for j in range(m)]
    return mesh(name, V, F, M["nest"])


def pillar(x, y, r, seed):
    """from the floor to the ceiling, wide at both ends"""
    rng = random.Random(seed)
    p = []
    for z, k in ((-0.3, 2.1), (0.35, 1.35), (1.6, 1.0), (3.4, 0.86), (5.4, 0.95), (7.4, 1.35), (8.7, 2.2), (9.6, 3.4)):
        p.append(
            (
                x + rng.uniform(-0.14, 0.14),
                y + rng.uniform(-0.14, 0.14),
                z,
                r * k * rng.uniform(0.92, 1.08),
                r * k * rng.uniform(0.92, 1.08),
            )
        )
    return loft("pillar", p, M["nest"], 90, 56, wob=0.32, seed=seed)


def clutch(x, y, n, r, seed):
    """n eggs on a heap of slime with radius r"""
    rng = random.Random(seed)
    eggs = []
    for _ in range(4000):
        if len(eggs) == n:
            break
        a = rng.uniform(0, 6.3)
        d = r * math.sqrt(rng.random())
        e = rng.uniform(0.13, 0.3) * (1.15 - 0.5 * d / r)
        p = (x + d * math.cos(a), y + d * math.sin(a), e * 0.8 + (r - d) * 0.32 * rng.random())
        if all(sum((v - w) ** 2 for v, w in zip(p, q)) > (0.82 * (e + f)) ** 2 for q, f in eggs):
            eggs.append((p, e))
    for p, e in eggs:
        ball("egg", p, (e, e, e * 1.25), M["egg"], 28, (rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0))
    ball("slime", (x, y, -0.02), (r * 1.25, r * 1.15, 0.22), M["wine2"], 40, fn=lambda u: 1 + 0.12 * math.sin(7 * math.atan2(u.y, u.x)))


def elevator(y=-5.7, w=2.06, h=2.38):
    """the door frame, seen from inside the car: w wide, h high"""
    d = 0.16
    for a in (-1, 1):
        box("jamb", (a * (w / 2 + 0.5), y, h / 2), (1, d, h + 1.4), M["gun"], bevel=0.012)
        box("stripes", (a * (w / 2 + 0.045), y - d / 2 - 0.004, h / 2), (0.085, 0.012, h), M["hazard"], bevel=0.003)
        box("door", (a * (w / 2 + 0.47), y + 0.14, h / 2), (1, 0.045, h + 0.4), M["steel"], bevel=0.006)
        for z in np.arange(0.2, h, 0.32):
            ball("rivet", (a * (w / 2 + 0.13), y - d / 2 - 0.005, z), (0.013, 0.008, 0.013), M["steel"], 14)
    box("head", (0, y, h + 0.6), (w + 2.6, d + 0.02, 1.2), M["gun"], bevel=0.014)
    box("lip", (0, y - d / 2 - 0.01, h + 0.012), (w + 0.18, 0.03, 0.03), M["steel"], bevel=0.004)
    box("sill", (0, y, -0.02), (w + 1.2, 0.34, 0.06), M["steel"], bevel=0.006)
    box("stripes", (0, y - 0.14, 0.004), (w, 0.07, 0.02), M["hazard"])
