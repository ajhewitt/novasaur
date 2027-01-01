"""The three kinds of beetles from the game: biter, spitter, floater. They look along -Y and are about 2 high."""

import math
import random
import numpy as np
from mathutils import Vector
from debris import broken
from insects import claw, eye, limb, wing
from kit import M, ball, fuse, group, loft, place, spline


def pincer(w, d, s, mat):
    """two curved claws at w that open along d"""
    w = np.array(w, float)
    d = np.array(d, float)
    d /= np.linalg.norm(d)
    sd = np.cross(d, (0, 1, 0))
    sd /= np.linalg.norm(sd) + 1e-9
    o = [ball("pincer", w, 0.075 * s, M[mat], 20)]
    for k, l in ((1, 0.36), (-1, 0.27)):
        o.append(
            loft(
                "pincer",
                [
                    (*w, 0.055 * s),
                    (*(w + d * l * 0.4 * s + sd * k * 0.13 * s), 0.062 * s),
                    (*(w + d * l * 0.85 * s + sd * k * 0.12 * s), 0.036 * s),
                    (*(w + d * l * 1.12 * s + sd * k * 0.015 * s), 0.004),
                ],
                M[mat],
                24,
                12,
            )
        )
    return o


def biter(at, s=1, rz=0, step=0.0, armup=1.0, seed=0, tilt=0, roll=0, arms={}, legs={}, bare=(), shell=False, snap=None):
    """It runs at you on two legs and bites.
    at, s, rz, tilt, roll: where it stands, its size, how it is turned. step: which leg is in front. armup: how high the arms are
    arms: side (-1 left, 1 right) -> (elbow, wrist, direction of the claws) in the world. legs: side -> (knee, foot) in its own space
    bare: sides without the small arm. shell: its back is seen, with spots and a seam
    snap: one of its tusks is broken off: the piece, the stump, and what each break looks like"""
    rng = random.Random(seed)
    P = []
    add = P.append
    S = (-1, 1)
    seg = lambda u: 1 + 0.028 * math.sin(19 * u.z)
    I = place(at, s, rz, tilt, roll).inverted()
    loc = lambda p: tuple(I @ Vector(p))
    dr = lambda v: tuple((I.to_3x3() @ Vector(v)).normalized())
    add(ball("back", (0, 0.1, 0.98), (0.5, 0.36, 0.64), M["teal"], 48))
    add(ball("belly", (0, -0.13, 0.9), (0.31, 0.24, 0.46), M["peach"], 56, fn=seg))
    if shell:
        # the seam lies on the shell
        add(
            loft(
                "seam",
                [(0, 0.1 + 0.36 * math.sqrt(1 - ((z - 0.98) / 0.64) ** 2) - 0.004, z, 0.013) for z in np.linspace(1.56, 0.365, 15)],
                M["black"],
                50,
                10,
            )
        )
        for a in S:
            for x, z, r in ((0.17, 1.2, 0.075), (0.25, 0.92, 0.085), (0.15, 0.66, 0.07)):
                u = Vector((a * x / 0.5, 0, (z - 0.98) / 0.64))
                y = 0.1 + 0.36 * math.sqrt(max(0, 1 - u.x**2 - u.z**2))
                add(
                    ball(
                        "spot",
                        (a * x, y - 0.004, z),
                        (r, 0.022, r * 1.15),
                        M["orange"],
                        24,
                        (math.atan2((z - 0.98) / 0.64**2, (y - 0.1) / 0.36**2), 0, -math.atan2(a * x / 0.5**2, (y - 0.1) / 0.36**2)),
                    )
                )
    add(
        fuse(
            [
                ball("c", (0, 0.02, 1.46), (0.37, 0.29, 0.2), M["teal"], 36),
                ball("c", (0, -0.1, 1.72), (0.3, 0.27, 0.2), M["teal"], 36),
                ball("c", (-0.17, -0.24, 1.79), (0.14, 0.13, 0.13), M["teal"], 24),
                ball("c", (0.17, -0.24, 1.79), (0.14, 0.13, 0.13), M["teal"], 24),
            ],
            "head",
            M["teal"],
            0.025,
            5,
        )
    )
    add(ball("m", (0, -0.3, 1.53), (0.17, 0.075, 0.13), M["mouth"], 20))
    for a in S:
        # the edge of a wing case runs out into a point at both ends
        add(
            loft(
                "rim",
                [
                    (a * 0.2, -0.15, 1.44, 0.006),
                    (a * 0.29, -0.235, 1.32, 0.043),
                    (a * 0.43, -0.18, 0.95, 0.06),
                    (a * 0.28, -0.2, 0.47, 0.045),
                    (a * 0.19, -0.17, 0.37, 0.006),
                ],
                M["teal"],
                40,
                12,
            )
        )
        add(eye((a * 0.17, -0.325, 1.8), 0.115, (a * 0.6, -9, 1.0), "yellow eye"))
        add(
            loft(
                "brow",
                [
                    (a * 0.01, -0.44, 1.765, 0.03, 0.03),
                    (a * 0.11, -0.47, 1.84, 0.05, 0.035),
                    (a * 0.24, -0.43, 1.91, 0.055, 0.035),
                    (a * 0.4, -0.27, 1.99, 0.01, 0.01),
                ],
                M["teal"],
                24,
                12,
            )
        )
        jaw = [
            (a * 0.17, -0.3, 1.63, 0.05),
            (a * 0.33, -0.44, 1.53, 0.055),
            (a * 0.34, -0.58, 1.33, 0.042),
            (a * 0.2, -0.68, 1.13, 0.024),
            (a * 0.05, -0.7, 1.05, 0.003),
        ]
        if snap and snap["side"] == a:
            jaw = snap["piece"]
            P += broken(snap["stump"], 1, dr(snap["stump_out"]), snap["stump_slope"], snap["seed"], (-75, -20, 40)) + broken(
                jaw, 0, dr(snap["out"]), snap["slope"], snap["seed"] + 7, (-40, 8, 52)
            )
        else:
            add(loft("jaw", jaw, M["bone"], 36, 12))
        sp = spline(jaw, 30)
        for k in range(4):
            if snap and snap["side"] == a and abs(8 + 4 * k - snap["grip"]) < 4:
                continue  # no tooth where a hand holds it
            q = sp[8 + 4 * k]
            add(claw(q[:3], q[:3] + np.array([-a * (0.1 - 0.01 * k), -0.02, 0.03]), 0.026 - 0.002 * k, "bone"))
        for k in range(2):
            add(claw((a * (0.035 + 0.065 * k), -0.37, 1.66), (a * (0.03 + 0.06 * k), -0.42, 1.5 - 0.02 * k), 0.02, "bone"))
            add(claw((a * (0.05 + 0.06 * k), -0.35, 1.42), (a * (0.045 + 0.055 * k), -0.39, 1.53), 0.016, "bone"))
        add(loft("ant", [(a * 0.1, -0.22, 1.9, 0.018), (a * 0.2, -0.36, 2.16, 0.014), (a * 0.44, -0.44, 2.27, 0.008)], M["orange"], 24, 8))
        if a in arms:
            el, w, d = arms[a]
            el, w, d = loc(el), loc(w), dr(d)
        else:
            h = armup * (1 + 0.25 * rng.uniform(-1, 1))
            el = (a * (0.66 + 0.06 * rng.random()), -0.16, 1.28)
            w = (a * (0.72 + 0.08 * rng.random()), -0.4, 1.3 + 0.45 * h)
            d = (a * 0.25, -0.25, 1)
        P += limb([(a * 0.33, -0.02, 1.46, 0.075), (*el, 0.07), (*w, 0.055)], "orange", 3, seed + 3)
        P += pincer(w, d, 1.25, "red")
        if a not in bare:
            P += limb([(a * 0.34, -0.16, 1.14, 0.05), (a * 0.56, -0.38, 1.02, 0.045), (a * 0.4, -0.6, 0.98, 0.03)], "orange", 2, seed + 5)
            add(claw((a * 0.4, -0.6, 0.98), (a * 0.3, -0.74, 0.95), 0.026, "bone"))
        t = step * a
        kn, ft = legs.get(a, ((a * 0.42, -0.14 - 0.2 * t, 0.46 + 0.06 * max(0, t)), (a * 0.36, 0.02 - 0.32 * t, 0.07 + 0.12 * max(0, t))))
        P += limb([(a * 0.2, 0.02, 0.52, 0.095), (*kn, 0.085), (*ft, 0.055)], "orange", 3, seed + 7)
        for k in (-1, 0, 1):
            add(claw(ft, (ft[0] + 0.11 * k, ft[1] - 0.22, ft[2] - 0.055), 0.03, "bone"))
    return group("BITER", P, at, s, rz, tilt, roll)


def spitter(at, s=1, rz=0, seed=0):
    """It stands back and spits venom"""
    P = []
    add = P.append
    S = (-1, 1)
    add(ball("back", (0, 0.1, 0.92), (0.46, 0.34, 0.5), M["violet"], 48))
    add(ball("belly", (0, -0.12, 0.86), (0.37, 0.28, 0.42), M["sac"], 56, fn=lambda u: 1 + 0.03 * math.sin(17 * u.z)))
    add(
        fuse(
            [
                ball("c", (0, 0.0, 1.36), (0.33, 0.27, 0.2), M["violet"], 36),
                ball("c", (0, -0.1, 1.6), (0.3, 0.26, 0.2), M["violet"], 36),
                loft("c", [(0, -0.25, 1.58, 0.15, 0.12), (0, -0.5, 1.5, 0.1, 0.09), (0, -0.74, 1.38, 0.085, 0.08)], M["violet"], 20, 20),
            ],
            "head",
            M["violet"],
            0.025,
            5,
        )
    )
    add(ball("m", (0, -0.75, 1.375), (0.065, 0.035, 0.06), M["venom"], 16))
    for a in S:
        add(eye((a * 0.17, -0.29, 1.68), 0.088, (a * 0.9, -9, 1.0), "red eye"))
        add(
            loft(
                "brow", [(a * 0.03, -0.38, 1.67, 0.022), (a * 0.15, -0.4, 1.735, 0.036), (a * 0.3, -0.25, 1.79, 0.008)], M["violet"], 18, 10
            )
        )
        add(loft("horn", [(a * 0.2, -0.05, 1.74, 0.05), (a * 0.3, -0.06, 1.92, 0.035), (a * 0.3, -0.14, 2.06, 0.004)], M["bone"], 20, 10))
        P += limb([(a * 0.32, -0.02, 1.32, 0.06), (a * 0.62, -0.14, 1.12, 0.055), (a * 0.66, -0.34, 1.42, 0.045)], "violet", 2, seed + 1)
        P += pincer((a * 0.66, -0.34, 1.42), (a * 0.1, -0.4, 1), 0.8, "bone")
        for y, x in ((-0.12, 0.34), (0.22, 0.42)):
            P += limb(
                [(a * 0.22, y, 0.5, 0.08), (a * (x + 0.2), y - 0.06, 0.5, 0.07), (a * (x + 0.14), y - 0.1, 0.05, 0.045)],
                "violet",
                2,
                seed + 9,
            )
    for k, (z, r) in enumerate(((1.3, 0.018), (1.18, 0.03), (1.02, 0.02), (0.8, 0.034))):
        add(ball("d", (0.01 * k, -0.77 - 0.01 * k, z), (r, r, r * 1.6), M["venom"], 14))
    return group("SPITTER", P, at, s, rz)


def floater(at, s=1, rz=0, tilt=0, flap=1, seed=0, roll=0):
    """One eye, four wings. It throws fire. flap: how high the wings are"""
    P = []
    add = P.append
    S = (-1, 1)
    add(
        fuse(
            [ball("c", (0, 0, 0.32), (0.33, 0.3, 0.33), M["red"], 40), ball("c", (0, 0, -0.02), (0.22, 0.2, 0.2), M["red"], 32)],
            "head",
            M["red"],
            0.025,
            5,
        )
    )
    add(ball("belly", (0, -0.02, -0.4), (0.33, 0.3, 0.42), M["ember"], 56, fn=lambda u: 1 + 0.03 * math.sin(15 * u.z)))
    add(eye((0, -0.2, 0.36), 0.2, (0, -9, 0.0), "yellow eye"))
    P += [
        loft(
            "lid",
            [(a * 0.0, -0.43, 0.44, 0.045, 0.05), (a * 0.14, -0.38, 0.52, 0.06, 0.05), (a * 0.3, -0.18, 0.62, 0.02, 0.02)],
            M["red"],
            22,
            12,
        )
        for a in S
    ]
    for a in S:
        add(loft("horn", [(a * 0.18, -0.05, 0.56, 0.07), (a * 0.34, -0.06, 0.78, 0.05), (a * 0.3, -0.16, 1.02, 0.005)], M["bone"], 24, 12))
        add(claw((a * 0.08, -0.28, 0.1), (a * 0.05, -0.38, -0.1), 0.035, "bone"))
        add(claw((a * 0.16, -0.24, 0.12), (a * 0.14, -0.3, -0.02), 0.025, "bone"))
        for k in range(3):
            P += limb(
                [
                    (a * (0.1 + 0.07 * k), -0.1 + 0.1 * k, -0.62, 0.04),
                    (a * (0.26 + 0.07 * k), -0.24 + 0.1 * k, -0.86, 0.035),
                    (a * (0.17 + 0.05 * k), -0.16 + 0.12 * k, -1.12, 0.018),
                ],
                "red",
                0,
                seed + k,
                False,
            )
        P += wing((a * 0.16, 0.16, 0.3), (a * 1.25, 0.36, 0.62 + 0.62 * flap), 0.72, "blue wing", 0.05, seed + a, 0.1)
        P += wing((a * 0.18, 0.18, 0.08), (a * 1.0, 0.34, 0.0 + 0.2 * flap), 0.52, "blue wing", 0.05, seed + a + 9, 0.1)
    return group("FLOATER", P, at, s, rz, tilt, roll)
