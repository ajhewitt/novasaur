"""The queen: three stories of chitin, a crown and a belly full of eggs."""

import math
import random
import bpy
import numpy as np
from mathutils import Vector
from insects import claw, eye, limb, wing
from kit import M, ball, fuse, link, loft, spline


def blade(pts, w=0.17, t=0.05, n=64):
    """flat and sharp, for scythes and jaws. pts: [(x, y, z, scale)]"""
    return loft("blade", [(x, y, z, w * k, t * k) for x, y, z, k in pts], M["bone"], n, 20, up=(0, 1, 0), power=1.25)


def queen(T, arms={}):
    """T: where she stands, as a matrix
    arms: side (-1 left, 1 right) -> (elbow, wrist, points of the scythe) in the world. An arm that is not in it is raised and waits"""
    parts = []
    add = parts.append
    S = (-1, 1)
    I = T.inverted()
    loc = lambda p: tuple(I @ Vector(p))
    # body: belly, waist, chest, neck
    belly = lambda u: 1 + 0.045 * math.sin(9 * u.z + 0.6) * (1 - abs(u.z)) + 0.03 * math.cos(5 * math.atan2(u.y, u.x))
    skin = [
        ball("b", (0, 0.15, 2.05), (1.5, 1.32, 1.62), M["wine"], 72, fn=belly),
        ball("b", (0, -0.02, 3.5), (1.02, 0.85, 0.62), M["wine"], 48),
        ball("b", (0, -0.12, 4.0), (1.12, 0.9, 0.6), M["wine"], 48),
        loft("b", [(0, -0.05, 3.8, 0.8, 0.7), (0, -0.3, 4.6, 0.62, 0.56)], M["wine"], 12, 28),
    ]
    for a in S:
        skin += [
            ball("b", (a * 0.92, -0.1, 4.05), (0.52, 0.5, 0.46), M["wine"], 36),
            ball("b", (a * 1.0, 0.2, 2.95), (0.5, 0.5, 0.45), M["wine"], 36),
        ]
    add(fuse(skin, "queenbody", M["wine"], 0.05, 8))
    # plates over the shoulders and down the sides
    for a in S:
        for k in range(5):
            z = 3.05 - 0.5 * k
            x = 1.28 + 0.2 * math.sin(1.1 + k * 0.55)
            add(
                loft(
                    "plate",
                    [
                        (a * (x - 0.55), -0.5, z + 0.3, 0.03, 0.03),
                        (a * (x - 0.1), -0.42, z + 0.27, 0.2, 0.07),
                        (a * (x + 0.18), 0.1, z + 0.05, 0.24, 0.08),
                        (a * (x + 0.2), 0.7, z - 0.1, 0.1, 0.05),
                    ],
                    M["wine2"],
                    26,
                    16,
                    up=(0, 0, 1),
                )
            )
        add(
            loft(
                "should",
                [
                    (a * 0.5, -0.7, 4.42, 0.1, 0.05),
                    (a * 1.0, -0.62, 4.48, 0.3, 0.09),
                    (a * 1.52, -0.3, 4.25, 0.3, 0.1),
                    (a * 1.75, 0.1, 3.85, 0.12, 0.05),
                ],
                M["wine2"],
                30,
                16,
            )
        )
        for k in range(3):
            add(claw((a * (1.1 + 0.24 * k), -0.35, 4.5 - 0.13 * k), (a * (1.42 + 0.42 * k), -0.45, 5.02 - 0.2 * k), 0.1, "gold"))
    # eggs glow in the belly
    rng = random.Random(5)
    eggs = []
    tries = 0
    while len(eggs) < 74 and tries < 30000:
        tries += 1
        th = rng.uniform(-1.12, 1.12)
        ph = rng.uniform(-1.05, 1.15)
        r = rng.uniform(0.2, 0.32) if len(eggs) < 16 else rng.uniform(0.1, 0.2) if len(eggs) < 42 else rng.uniform(0.06, 0.1)
        u = np.array([math.sin(th) * math.cos(ph), -math.cos(th) * math.cos(ph), math.sin(ph)])
        p = np.array([0, 0.15, 2.05]) + u * np.array([1.45, 1.27, 1.57])
        if all(np.linalg.norm(p - q) > 0.86 * (r + k) for q, k in eggs):
            eggs.append((p, r))
    for p, r in eggs:
        add(ball("egg", p, (r, r * 0.9, r * 1.12), M["egg"], 32))
        add(ball("eggrim", p + np.array([0, 0.02, 0]), (r * 1.16, r * 0.62, r * 1.28), M["wine2"], 28))
    # head
    hd = [ball("h", (0, -0.55, 5.0), (1.08, 0.82, 0.68), M["wine"], 64), ball("h", (0, -0.95, 4.72), (0.62, 0.62, 0.46), M["wine"], 40)]
    for a in S:
        hd += [
            ball("h", (a * 0.6, -0.95, 5.05), (0.56, 0.5, 0.5), M["wine"], 40),
            ball("h", (a * 0.75, -0.75, 4.62), (0.4, 0.45, 0.34), M["wine"], 36),
        ]
    add(fuse(hd, "queenhead", M["wine"], 0.04, 8))
    for a in S:
        add(eye((a * 0.6, -1.24, 5.05), 0.41, (a * 0.05, -9, 1.6), "green eye"))
        add(eye((a * 0.17, -1.42, 5.36), 0.105, (a * 0.1, -9, 2.2), "green eye"))
        add(eye((a * 0.3, -1.36, 5.55), 0.07, (a * 0.2, -9, 2.2), "green eye"))
        add(
            loft(
                "brow",
                [
                    (a * 0.02, -1.55, 4.98, 0.07, 0.08),
                    (a * 0.3, -1.72, 5.24, 0.17, 0.12),
                    (a * 0.72, -1.6, 5.5, 0.2, 0.12),
                    (a * 1.15, -1.2, 5.72, 0.13, 0.09),
                    (a * 1.5, -0.75, 5.95, 0.01, 0.01),
                ],
                M["wine2"],
                40,
                18,
            )
        )
        add(
            loft(
                "brow2",
                [(a * 0.2, -1.3, 5.4, 0.1, 0.1), (a * 0.7, -1.25, 5.62, 0.16, 0.1), (a * 1.1, -0.9, 5.75, 0.05, 0.05)],
                M["wine"],
                30,
                16,
            )
        )
        add(
            loft(
                "cheek",
                [(a * 0.98, -1.2, 4.95, 0.1, 0.08), (a * 0.95, -1.35, 4.62, 0.13, 0.1), (a * 0.68, -1.5, 4.42, 0.1, 0.08)],
                M["wine2"],
                24,
                16,
            )
        )
        # jaws
        add(
            loft("jawroot", [(a * 0.5, -1.2, 4.62, 0.26), (a * 0.86, -1.52, 4.36, 0.27), (a * 1.04, -1.78, 4.02, 0.19)], M["wine2"], 24, 20)
        )
        jaw = [
            (a * 0.98, -1.72, 4.12, 0.95),
            (a * 1.13, -2.05, 3.62, 1.15),
            (a * 0.98, -2.38, 3.06, 0.9),
            (a * 0.62, -2.58, 2.66, 0.55),
            (a * 0.16, -2.66, 2.5, 0.03),
        ]
        add(blade(jaw, 0.155, 0.09, 60))
        sp = spline(jaw, 40)
        for k in range(7):
            q = sp[8 + 4 * k]
            r = 0.075 - 0.005 * k
            add(claw(q[:3] - np.array([a * 0.05, 0, 0]), q[:3] + np.array([-a * (0.3 - 0.012 * k), -0.03, 0.03 + 0.02 * k]), r, "bone"))
        rng2 = random.Random(9 if a > 0 else 10)
        for k in range(6):
            x = 0.055 + 0.1 * k
            L = (0.3, 0.42, 0.78, 0.4, 0.3, 0.22)[k] * rng2.uniform(0.9, 1.1)
            add(
                claw(
                    (a * x, -1.5 + 0.05 * k * k * 0.3, 4.74 - 0.014 * k),
                    (a * (x * 0.95 + rng2.uniform(-0.02, 0.02)), -1.7 + 0.03 * k, 4.72 - L),
                    (0.055, 0.06, 0.085, 0.06, 0.055, 0.045)[k],
                    "bone",
                )
            )
        for k in range(5):
            x = 0.08 + 0.115 * k
            L = (0.24, 0.34, 0.3, 0.6, 0.26)[k] * rng2.uniform(0.9, 1.1)
            add(
                claw(
                    (a * x, -1.46 + 0.03 * k, 3.74 + 0.04 * k),
                    (a * (x * 0.95), -1.62 + 0.03 * k, 3.77 + L),
                    (0.05, 0.055, 0.05, 0.08, 0.045)[k],
                    "bone",
                )
            )
        add(
            loft(
                "palp",
                [(a * 0.52, -1.4, 3.98, 0.07), (a * 0.66, -1.78, 3.7, 0.055), (a * 0.5, -2.02, 3.36, 0.03), (a * 0.4, -2.08, 3.2, 0.008)],
                M["wine2"],
                26,
                10,
            )
        )
        parts += [
            loft(
                "ant",
                [(a * 0.35, -1.05, 5.55, 0.06), (a * 0.9, -1.6, 6.35, 0.045), (a * 1.75, -2.0, 6.6, 0.032), (a * 2.35, -2.0, 6.25, 0.015)],
                M["wine2"],
                50,
                10,
            )
        ]
    add(ball("mouth", (0, -1.18, 4.24), (0.62, 0.26, 0.5), M["mouth"], 32))
    add(ball("gorge", (0, -1.34, 4.2), (0.26, 0.12, 0.2), M["throat"], 24))
    add(
        loft(
            "lip",
            [(-0.66, -1.25, 4.6, 0.06), (-0.3, -1.5, 4.74, 0.1), (0, -1.6, 4.76, 0.12), (0.3, -1.5, 4.74, 0.1), (0.66, -1.25, 4.6, 0.06)],
            M["wine2"],
            36,
            14,
        )
    )
    add(
        loft(
            "lip",
            [
                (-0.7, -1.15, 4.12, 0.07),
                (-0.36, -1.42, 3.76, 0.12),
                (0, -1.5, 3.66, 0.14),
                (0.36, -1.42, 3.76, 0.12),
                (0.7, -1.15, 4.12, 0.07),
            ],
            M["wine2"],
            36,
            14,
        )
    )
    # crown
    ring = [(1.02 * math.cos(t), -0.52 + 0.8 * math.sin(t), 5.52 + 0.12 * math.cos(2 * t)) for t in np.linspace(0, 2 * math.pi, 25)]
    add(loft("crown", [(*p, 0.075, 0.13) for p in ring], M["gold"], 90, 16))
    add(loft("crown2", [(p[0] * 1.03, p[1] * 1.03 + 0.015, p[2] + 0.15, 0.03, 0.03) for p in ring], M["gold"], 90, 10))
    for k, (x, h) in enumerate(((0, 1.45), (-0.42, 1.18), (0.42, 1.18), (-0.8, 0.98), (0.8, 0.98), (-1.03, 0.72), (1.03, 0.72))):
        y = -0.52 - 0.8 * math.sqrt(max(0, 1 - (x / 1.03) ** 2))
        add(
            loft(
                "spike",
                [(x, y, 5.5, 0.15, 0.09), (x * 1.06, y - 0.03, 5.5 + h * 0.45, 0.1, 0.07), (x * 1.2, y + 0.06, 5.5 + h, 0.005, 0.005)],
                M["gold"],
                30,
                14,
                power=1.5,
            )
        )
        add(ball("gem", (x, y - 0.11, 5.58), (0.075, 0.05, 0.1), M["egg"], 20))
        add(ball("knob", (x * 1.2, y + 0.06, 5.5 + h), 0.035, M["gold"], 14))
    # arms with scythes, small arms, legs
    for a in S:
        if a in arms:
            el, w, bl = arms[a]
            el, w = loc(el), loc(w)
            parts += limb([(a * 1.15, -0.2, 4.15, 0.32), (*el, 0.27), (*w, 0.21)], "wine", 5, 11)
            bl = [(*loc(b[:3]), b[3]) for b in bl]
            add(blade(bl, 0.24, 0.06, 90))
            sp = spline(bl, 60)
            for k in range(5):
                u = sp[10 + 5 * k]
                v = sp[13 + 5 * k]
                d = v[:3] - u[:3]
                d /= np.linalg.norm(d)
                n = np.cross(d, (0, 1, 0))
                n /= np.linalg.norm(n)
                n = n if n[2] > 0 else -n
                add(claw(u[:3] + n * 0.12, u[:3] + n * 0.46 + d * 0.16, 0.06, "bone"))
        else:
            parts += limb([(a * 1.15, -0.2, 4.15, 0.3), (a * 2.3, -0.75, 3.75, 0.26), (a * 2.72, -1.4, 4.75, 0.2)], "wine", 5, 11)
            add(
                blade(
                    [
                        (a * 2.66, -1.34, 4.45, 0.9),
                        (a * 3.02, -1.5, 5.05, 1.5),
                        (a * 3.0, -1.75, 5.75, 1.5),
                        (a * 2.5, -2.05, 6.22, 1.05),
                        (a * 1.8, -2.35, 6.12, 0.6),
                        (a * 1.32, -2.6, 5.72, 0.04),
                    ],
                    0.21,
                    0.055,
                    80,
                )
            )
            for k in range(4):
                z = 4.8 + 0.28 * k
                add(claw((a * (2.95 + 0.07 * k), -1.45 - 0.07 * k, z), (a * (3.27 + 0.05 * k), -1.5 - 0.07 * k, z + 0.24), 0.06, "bone"))
        parts += limb([(a * 1.05, -0.6, 3.45, 0.19), (a * 1.95, -1.45, 3.0, 0.16), (a * 1.45, -2.35, 2.75, 0.12)], "wine", 3, 21)
        for k in (-1, 0, 1):
            add(claw((a * 1.45, -2.33, 2.75), (a * (1.18 + 0.12 * k), -2.85, 2.6 + 0.16 * k), 0.06, "bone"))
        parts += limb(
            [(a * 1.15, -0.15, 2.9, 0.27), (a * 2.75, -0.75, 3.1, 0.25), (a * 2.95, -1.35, 1.2, 0.17), (a * 2.75, -1.6, 0.12, 0.1)],
            "wine",
            5,
            31,
        )
        for k in (-1, 1):
            add(claw((a * 2.75, -1.6, 0.14), (a * (2.75 + 0.22 * k), -2.0, 0.02), 0.08, "bone"))
        parts += limb([(a * 1.0, 0.6, 2.5, 0.25), (a * 2.15, 0.9, 2.4, 0.22), (a * 2.15, 0.9, 0.1, 0.12)], "wine", 4, 41)
        parts += wing((a * 0.5, 0.6, 4.2), (a * 4.5, 1.3, 7.6), 2.5, "orange wing", 0.16, 3 if a > 0 else 4, 0.35)
        parts += wing((a * 0.6, 0.75, 3.6), (a * 4.6, 1.3, 4.7), 2.2, "orange wing", 0.14, 7 if a > 0 else 8, 0.3)
    e = bpy.data.objects.new("QUEEN", None)
    link(e)
    e.matrix_world = T
    for p in parts:
        p.parent = e
    return e
