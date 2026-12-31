# the new ones: the floater (red, hangs in the air on four wings), the queen (left half, the board mirrors it), small things 16 columns wide, two more guns
import cairocffi as c, math, json, os, sys, numpy as np

sys.path.insert(0, ".")
from PIL import Image
import art
from art import grad, rad, ell, fill, poly, limb, surf
import beetle as B, fistpic


def canvas(w=160):
    s = c.ImageSurface(c.FORMAT_ARGB32, w * 4, 240 * 4)
    x = c.Context(s)
    x.scale(4, 4)
    return s, x


def sample(s, cols):  # -1 transparent, else BBGGGRR0 (the lowest bit of red is lost). A column is 5 units, a row 7.5
    W = s.get_width()
    a = np.frombuffer(s.get_data(), np.uint8).reshape(960, W, 4).astype(float).reshape(32, 30, W // 20, 20, 4).mean((1, 3))
    al = a[..., 3] / 255
    rgb = np.where(al[..., None] > 0, a[..., 2::-1] / np.maximum(al[..., None], 1e-6), 0) / 255
    q = lambda v, n: np.clip(np.round(v * n), 0, n).astype(int)
    o = np.where(al < 0.5, -1, q(rgb[..., 2], 3) << 6 | q(rgb[..., 1], 7) << 3 | np.clip(np.round(rgb[..., 0] * 7 / 2), 0, 3).astype(int) << 1)
    o[0] = -1
    o[31] = -1
    return o[:, :cols]


DK = (0.16, 0.02, 0.01)
FIRE = [(0, (1, 1, 0.75)), (0.35, (1, 0.85, 0.2)), (0.7, (1, 0.45, 0.05)), (1, (0.75, 0.12, 0.02))]
CRIM = [(0, (1, 0.45, 0.25)), (0.5, (0.85, 0.14, 0.08)), (1, (0.3, 0.02, 0.04))]
STEEL = [(0, (0.12, 0.16, 0.3)), (0.5, (0.45, 0.6, 0.8)), (1, (0.1, 0.12, 0.22))]


def wing(x, cx, cy, l, w, rot, col=((0.55, 0.95, 1), (0.2, 0.55, 0.75))):
    x.save()
    x.translate(cx, cy)
    x.rotate(rot)
    poly(x, [(0, -3), (l * 0.35, -w * 0.75), (l * 0.8, -w * 0.7), (l, -w * 0.1), (l * 0.85, w * 0.45), (l * 0.4, w * 0.35), (0, 3)])
    fill(x, grad(0, -w, l, w, [(0, col[0]), (1, col[1])]), (0.05, 0.2, 0.32), 2.6)
    x.set_source_rgb(0.08, 0.35, 0.5)
    x.set_line_width(2.4)
    x.move_to(0, 0)
    x.line_to(l * 0.92, -w * 0.12)
    x.move_to(l * 0.4, -w * 0.06)
    x.line_to(l * 0.75, -w * 0.5)
    x.move_to(l * 0.4, -w * 0.03)
    x.line_to(l * 0.72, w * 0.3)
    x.stroke()
    x.restore()


def floater(flap, attack):
    s, x = canvas()
    up = flap == 0
    for a in (-1, 1):
        x.save()
        x.translate(80, 0)
        x.scale(a, 1)
        wing(x, 16, 84, 62, 30, -0.75 if up else 0.02)
        wing(x, 16, 98, 54, 24, -0.25 if up else 0.48, ((0.45, 0.8, 0.95), (0.15, 0.4, 0.65)))
        x.restore()
    d = 3 if up else -3
    for a, l in ((-1, 0), (1, 4)):  # legs hang down
        for i, (px, py) in enumerate(((18, 168), (8, 178))):
            limb(
                x,
                [(80 + a * px, py - 14 + d), (80 + a * (px + 12), py + 4 + d + l), (80 + a * (px + 5), py + 22 + d - l)],
                7,
                (0.35, 0.05, 0.05),
                (0.85, 0.3, 0.15),
            )
    ell(x, 80, 138 + d, 36, 44)
    fill(x, rad(80, 138 + d, 48, CRIM, 68, 118), DK, 3)
    ell(x, 80, 146 + d, 24 if not attack else 27, 30 if not attack else 33)
    fill(x, rad(80, 146 + d, 34, FIRE), (0.5, 0.1, 0), 2.6)  # the furnace
    x.set_source_rgb(0.55, 0.1, 0.02)
    x.set_line_width(4)
    for y in (134, 150, 164):
        x.move_to(60, y + d)
        x.curve_to(70, y + 7 + d, 90, y + 7 + d, 100, y + d)
        x.stroke()
    for a in (-1, 1):
        poly(x, [(80 + a * 18, 62 + d), (80 + a * 44, 34 + d), (80 + a * 34, 74 + d)])
        fill(x, grad(0, 34, 0, 74, [(0, (1, 0.9, 0.5)), (1, (0.55, 0.25, 0.05))]), DK, 2.6)  # horns
    ell(x, 80, 80 + d, 37, 31)
    fill(x, rad(80, 80 + d, 40, CRIM, 68, 64), DK, 3)
    ell(x, 80, 74 + d, 21, 17)
    fill(x, rad(80, 74 + d, 22, [(0, (1, 1, 0.9)), (0.45, (1, 0.95, 0.3)), (1, (1, 0.5, 0.05))]), (0.2, 0.02, 0), 3)  # one big eye
    ell(x, 80, 75 + d, 5, 12)
    fill(x, (0.25, 0, 0), None)
    for a in (-1, 1):
        ell(x, 80 + a * 29, 68 + d, 6, 6.5)
        fill(x, rad(80 + a * 29, 68 + d, 7, [(0, (1, 0.95, 0.5)), (1, (1, 0.5, 0.05))]), (0.2, 0.02, 0), 2)
    if attack:
        ell(x, 80, 104 + d, 19, 14)
        fill(x, rad(80, 104 + d, 18, FIRE), (0.2, 0, 0), 3)
        for a in (-1, 1):
            poly(x, [(80 + a * 20, 92 + d), (80 + a * 9, 94 + d), (80 + a * 15, 108 + d)])
            fill(x, (1, 0.95, 0.8), DK, 1.6)
    else:
        for a in (-1, 1):
            poly(x, [(80 + a * 3, 96 + d), (80 + a * 17, 93 + d), (80 + a * 12, 110 + d)])
            fill(x, (1, 0.95, 0.8), DK, 1.6)
    return s


def floater_dead():
    s, x = canvas()
    ell(x, 80, 227, 68, 7)
    fill(x, (0.85, 0.35, 0.03), None)
    wing(x, 52, 212, -48, 18, 0.05)
    wing(x, 104, 214, 50, 20, -0.12)
    ell(x, 84, 210, 40, 20)
    fill(x, grad(0, 190, 0, 232, CRIM), DK, 3)
    ell(x, 88, 212, 22, 11)
    fill(x, rad(88, 212, 22, [(0, (0.6, 0.3, 0.1)), (1, (0.25, 0.08, 0.02))]), (0.3, 0.05, 0), 2.4)
    ell(x, 42, 212, 20, 16)
    fill(x, rad(42, 212, 21, CRIM), DK, 3)
    x.set_source_rgb(1, 0.9, 0.4)
    x.set_line_width(4)
    x.move_to(35, 205)
    x.line_to(48, 218)
    x.move_to(48, 205)
    x.line_to(35, 218)
    x.stroke()
    return s


# ---- the queen on a canvas of 320 x 240, only the left half is kept
GOLD = [(0, (1, 0.95, 0.55)), (0.4, (0.95, 0.7, 0.15)), (1, (0.4, 0.2, 0.02))]
WINE = [(0, (0.95, 0.3, 0.5)), (0.5, (0.6, 0.06, 0.25)), (1, (0.18, 0, 0.1))]


def queen(flap, attack, hurt=False):
    s, x = canvas(320)
    up = flap == 0
    C = 160
    for a in (-1, 1):
        x.save()
        x.translate(C, 0)
        x.scale(a, 1)
        wing(x, 30, 92, 122, 56, -0.62 if up else -0.12, ((1, 0.85, 0.45), (0.8, 0.35, 0.1)))
        wing(x, 30, 120, 112, 44, -0.12 if up else 0.36, ((0.95, 0.6, 0.3), (0.6, 0.2, 0.08)))
        x.restore()
    for a in (-1, 1):  # legs
        limb(x, [(C + a * 34, 184), (C + a * 70, 196), (C + a * 74, 226)], 13, (0.35, 0.05, 0.12), (0.9, 0.35, 0.3))
        limb(x, [(C + a * 20, 196), (C + a * 40, 212), (C + a * 38, 229)], 12, (0.3, 0.04, 0.1), (0.8, 0.3, 0.25))
    ell(x, C, 160, 66, 62)
    fill(x, rad(C, 160, 72, WINE, C - 22, 128), (0.1, 0, 0.05), 4)  # the body
    for px, py, r in ((-40, 138, 11), (-26, 166, 13), (-44, 186, 10), (0, 150, 14), (0, 184, 14), (-20, 204, 11)):  # eggs glow through
        for a in (-1, 1) if px else (1,):
            ell(x, C + a * px, py, r, r * 1.15)
            fill(x, rad(C + a * px, py, r + 1, [(0, (1, 1, 0.75)), (0.5, (1, 0.8, 0.2)), (1, (0.8, 0.3, 0.05))]), (0.3, 0.05, 0.02), 2.4)
    lift = -34 if attack else 0  # arms with scythes
    for a in (-1, 1):
        limb(x, [(C + a * 50, 128), (C + a * 88, 128 + lift * 0.5), (C + a * 96, 96 + lift)], 15, (0.4, 0.06, 0.12), (0.95, 0.4, 0.35))
        x.save()
        x.translate(C + a * 96, 96 + lift)
        x.scale(a, 1)
        x.rotate(-0.25 if attack else 0.1)
        poly(x, [(-9, 6), (8, 8), (24, -14), (22, -44), (10, -66), (12, -38), (2, -14)])
        fill(x, grad(-9, 0, 24, 0, [(0, (1, 1, 0.85)), (1, (0.6, 0.5, 0.45))]), (0.15, 0.05, 0.05), 3)
        x.restore()
        limb(x, [(C + a * 48, 150), (C + a * 80, 160), (C + a * 92, 142 - lift * 0.3)], 11, (0.35, 0.05, 0.12), (0.85, 0.35, 0.3))
    for i, (px, h) in enumerate(((0, 8), (-22, 14), (-42, 26))):  # crown
        for a in (-1, 1) if px else (1,):
            poly(x, [(C + a * px - 9, 62), (C + a * px + a * (px and 6), h + 0), (C + a * px + 9, 62)])
            fill(x, grad(0, h, 0, 62, GOLD), (0.25, 0.1, 0), 2.8)
    ell(x, C, 84, 58, 38)
    fill(x, rad(C, 84, 60, WINE, C - 18, 64), (0.1, 0, 0.05), 4)
    poly(x, [(C - 52, 62), (C, 54), (C + 52, 62), (C + 44, 74), (C, 66), (C - 44, 74)])
    fill(x, grad(C - 52, 0, C + 52, 0, [(0, (0.5, 0.28, 0.03)), (0.5, (1, 0.95, 0.5)), (1, (0.5, 0.28, 0.03))]), (0.25, 0.1, 0), 2.6)
    for a in (-1, 1):
        ell(x, C + a * 30, 86, 19, 17)
        fill(
            x,
            rad(
                C + a * 30,
                86,
                20,
                [(0, (1, 1, 0.9)), (0.45, (0.4, 1, 0.5)), (1, (0, 0.5, 0.2))] if not hurt else [(0, (1, 1, 1)), (1, (1, 0.6, 0.5))],
            ),
            (0.05, 0.05, 0),
            3,
        )
        ell(x, C + a * 27, 88, 4.5, 11)
        fill(x, (0.02, 0.12, 0.02), None)
        ell(x, C + a * 10, 76, 5.5, 5.5)
        fill(x, (0.5, 1, 0.55), (0.05, 0.15, 0.05), 2)
    if attack:
        ell(x, C, 112, 24, 17)
        fill(x, rad(C, 112, 24, FIRE), (0.2, 0, 0), 3)
    for a in (-1, 1):
        poly(x, [(C + a * 6, 104), (C + a * 30, 102), (C + a * 34, 124), (C + a * (10 if not attack else 22), 138), (C + a * 20, 120)])
        fill(x, (1, 0.95, 0.8), (0.2, 0.05, 0), 2.6)
    return s


def queen_dead():
    s, x = canvas(320)
    C = 160
    ell(x, C, 228, 150, 7)
    fill(x, (0.85, 0.45, 0.05), None)
    for a in (-1, 1):
        x.save()
        x.translate(C, 0)
        x.scale(a, 1)
        wing(x, 40, 212, 104, 26, -0.08, ((1, 0.85, 0.45), (0.8, 0.35, 0.1)))
        x.restore()
        limb(x, [(C + a * 30, 204), (C + a * 44, 172), (C + a * 62, 160)], 11, (0.35, 0.05, 0.12), (0.85, 0.35, 0.3))
        limb(x, [(C + a * 64, 212), (C + a * 82, 188), (C + a * 100, 184)], 10, (0.35, 0.05, 0.12), (0.85, 0.35, 0.3))
    ell(x, C, 202, 74, 28)
    fill(x, grad(0, 172, 0, 232, WINE), (0.1, 0, 0.05), 4)
    for px, py, r in ((-40, 200, 9), (-18, 212, 10), (0, 194, 10)):
        for a in (-1, 1) if px else (1,):
            ell(x, C + a * px, py, r, r)
            fill(x, rad(C + a * px, py, r, [(0, (0.7, 0.5, 0.2)), (1, (0.35, 0.15, 0.03))]), (0.2, 0.05, 0.02), 2.4)
    for px, h in ((0, 150), (-22, 156)):
        for a in (-1, 1) if px else (1,):
            poly(x, [(C + a * px - 8, 182), (C + a * px + a * (px and 6), h), (C + a * px + 8, 182)])
            fill(x, grad(0, h, 0, 182, GOLD), (0.25, 0.1, 0), 2.8)
    return s


# ---- small things, 80 x 240
VEN = [(0, (1, 1, 0.85)), (0.4, (0.85, 1, 0.25)), (1, (0.2, 0.7, 0.05))]


def ball(p, ramp, line, drops, r=22):
    s, x = canvas(80)
    cx, cy = 40, 112
    for dx, dy, q in drops:
        ell(x, cx + dx, cy + dy, q, q * 1.2)
        fill(x, ramp[1][1], line, 2)
    x.save()
    x.translate(cx, cy)
    x.rotate(0.5 if p else -0.3)
    x.scale(1.1, 0.95)
    ell(x, 0, 0, r, r * 1.2)
    x.restore()
    fill(x, rad(cx, cy, r * 1.2, ramp, cx - 6, cy - 8), line, 3)
    return s


def star(n, r0, r1, ramp, line, hole=0, cy=118):
    s, x = canvas(80)
    cx = 40
    pts = []
    for i in range(2 * n):
        r = r0 if i % 4 == 0 else r0 * 0.8
        r = r if i % 2 == 0 else r1
        t = i * math.pi / n + 0.2
        pts.append((cx + r * math.cos(t), cy + r * 1.25 * math.sin(t)))
    poly(x, pts)
    fill(x, rad(cx, cy, r0, ramp), line, 3)
    if hole:
        x.set_operator(c.OPERATOR_CLEAR)
        ell(x, cx, cy, hole, hole * 1.25)
        x.fill()
        x.set_operator(c.OPERATOR_OVER)
    return s


def box(col, sign):
    s, x = canvas(80)
    poly(x, [(8, 190), (72, 190), (76, 231), (4, 231)])
    fill(x, grad(4, 0, 76, 0, col), (0.12, 0.06, 0), 3)
    poly(x, [(8, 190), (72, 190), (66, 180), (14, 180)])
    fill(x, col[1][1], (0.12, 0.06, 0), 3)
    sign(x)
    return s


def nails():
    def f(x):
        for i in range(4):
            limb(x, [(18 + i * 14, 176), (20 + i * 13, 196)], 5, (0.45, 0.5, 0.6), (0.95, 0.97, 1))

    return box([(0, (0.7, 0.45, 0.05)), (0.4, (1, 0.85, 0.25)), (1, (0.55, 0.32, 0.02))], f)


def aid():
    def f(x):
        poly(x, [(34, 196), (46, 196), (46, 206), (58, 206), (58, 216), (46, 216), (46, 226), (34, 226), (34, 216), (22, 216), (22, 206), (34, 206)])
        fill(x, (0.9, 0.05, 0.05), None)

    return box([(0, (0.8, 0.8, 0.85)), (0.4, (1, 1, 1)), (1, (0.6, 0.6, 0.7))], f)


def cells():
    s, x = canvas(80)
    for cx in (22, 58):
        poly(x, [(cx - 13, 182), (cx + 13, 182), (cx + 13, 230), (cx - 13, 230)])
        fill(x, grad(cx - 13, 0, cx + 13, 0, [(0, (0.05, 0.35, 0.7)), (0.4, (0.5, 1, 1)), (1, (0.05, 0.25, 0.6))]), (0.02, 0.05, 0.2), 3)
        poly(x, [(cx - 14, 176), (cx + 14, 176), (cx + 14, 186), (cx - 14, 186)])
        fill(x, (0.75, 0.78, 0.85), (0.05, 0.05, 0.15), 2.4)
        poly(x, [(cx - 14, 222), (cx + 14, 222), (cx + 14, 231), (cx - 14, 231)])
        fill(x, (0.5, 0.52, 0.6), (0.05, 0.05, 0.15), 2.4)
    return s


def stand():  # the guns lie on it at the height of his eyes, his own gun would hide them on the floor
    s, x = canvas(80)
    g = [(0, (0.28, 0.42, 0.66)), (0.4, (0.57, 0.71, 1)), (1, (0.1, 0.2, 0.4))]
    k = (0.02, 0.04, 0.12)
    poly(x, [(24, 170), (56, 170), (60, 222), (20, 222)])
    fill(x, grad(20, 0, 60, 0, g), k, 3)
    poly(x, [(23, 188), (57, 188), (58, 203), (22, 203)])
    fill(x, (1, 0.86, 0.1), None)
    poly(x, [(8, 162), (72, 162), (72, 172), (8, 172)])
    fill(x, grad(8, 0, 72, 0, g), k, 3)
    poly(x, [(10, 221), (70, 221), (74, 231), (6, 231)])
    fill(x, grad(6, 0, 74, 0, g), k, 3)
    x.translate(0, -70)
    return s, x


def mg():
    s, x = stand()
    poly(x, [(4, 196), (48, 192), (48, 204), (4, 206)])
    fill(x, grad(0, 192, 0, 206, [(0, (0.7, 0.75, 0.85)), (1, (0.15, 0.17, 0.25))]), (0.03, 0.03, 0.08), 3)
    poly(x, [(40, 186), (74, 190), (76, 212), (60, 212), (54, 230), (44, 230), (46, 210), (38, 210)])
    fill(x, grad(0, 186, 0, 230, [(0, (0.55, 0.6, 0.72)), (1, (0.12, 0.14, 0.22))]), (0.03, 0.03, 0.08), 3)
    poly(x, [(24, 206), (38, 206), (36, 229), (20, 229)])
    fill(x, grad(20, 0, 38, 0, [(0, (0.75, 0.45, 0.05)), (0.5, (1, 0.9, 0.3)), (1, (0.6, 0.35, 0.02))]), (0.12, 0.06, 0), 3)
    return s


def pg():
    s, x = stand()
    poly(x, [(6, 192), (50, 186), (76, 192), (76, 212), (58, 214), (54, 230), (44, 230), (44, 214), (6, 210)])
    fill(x, grad(0, 186, 0, 230, [(0, (0.9, 0.95, 1)), (0.5, (0.55, 0.62, 0.75)), (1, (0.2, 0.24, 0.36))]), (0.03, 0.05, 0.12), 3)
    for cx in (14, 27, 40):
        ell(x, cx, 200, 5, 9)
        fill(x, rad(cx, 200, 9, [(0, (1, 1, 1)), (0.5, (0.3, 1, 1)), (1, (0.05, 0.4, 0.8))]), (0.02, 0.15, 0.3), 2)
    return s


def ng():  # his first gun, from the side: barrel, block, handle, the yellow tank
    s, x = stand()
    poly(x, [(3, 193), (34, 191), (34, 203), (3, 204)])
    fill(x, grad(0, 191, 0, 204, [(0, (0.75, 0.78, 0.9)), (1, (0.18, 0.2, 0.3))]), (0.03, 0.03, 0.08), 3)
    poly(x, [(28, 187), (70, 187), (74, 193), (74, 209), (60, 210), (56, 230), (44, 230), (46, 210), (28, 208)])
    fill(x, grad(0, 187, 0, 230, [(0, (0.72, 0.76, 0.9)), (0.45, (0.45, 0.48, 0.62)), (1, (0.14, 0.15, 0.24))]), (0.03, 0.03, 0.08), 3)
    poly(x, [(20, 206), (42, 206), (41, 226), (21, 226)])
    fill(x, grad(20, 0, 42, 0, [(0, (0.75, 0.45, 0.05)), (0.45, (1, 0.88, 0.28)), (1, (0.6, 0.35, 0.02))]), (0.14, 0.07, 0), 3)
    return s


def key():  # stands upright, so that he sees it from afar
    s, x = canvas(80)
    dk = (0.25, 0.1, 0)

    def bar(p):
        poly(x, p)
        fill(x, grad(28, 0, 52, 0, [(0, (0.7, 0.42, 0.03)), (0.45, (1, 0.95, 0.5)), (1, (0.75, 0.45, 0.05))]), dk, 3)

    bar([(34, 150), (46, 150), (46, 228), (34, 228)])
    bar([(46, 196), (64, 196), (64, 207), (46, 207)])
    bar([(46, 215), (68, 215), (68, 227), (46, 227)])
    ell(x, 40, 128, 27, 32)
    fill(x, rad(34, 118, 40, [(0, (1, 1, 0.7)), (0.5, (1, 0.85, 0.2)), (1, (0.7, 0.4, 0.03))]), dk, 3)
    x.set_operator(c.OPERATOR_CLEAR)
    ell(x, 40, 126, 11, 13)
    x.fill()
    x.set_operator(c.OPERATOR_OVER)
    ell(x, 40, 126, 11, 13)
    x.set_source_rgb(*dk)
    x.set_line_width(3)
    x.stroke()
    return s


PLAS = [(0, (1, 1, 1)), (0.4, (0.5, 1, 1)), (1, (0.1, 0.35, 0.95))]


def blasthalf():  # left half of a ball of light, the right one is its mirror image
    s = c.ImageSurface(c.FORMAT_ARGB32, 160 * 4, 240 * 4)
    x = c.Context(s)
    x.scale(4, 4)
    cx, cy = 80, 118
    pts = []
    for i in range(24):
        r = (74 if i % 4 == 0 else 62) if i % 2 == 0 else 40
        t = i * math.pi / 12 + math.pi / 2
        pts.append((cx + r * math.cos(t), cy + r * 1.2 * math.sin(t)))
    poly(x, pts)
    fill(x, rad(cx, cy, 74, [(0, (1, 1, 1)), (0.3, (0.75, 1, 1)), (0.6, (0.25, 0.75, 1)), (1, (0.15, 0.15, 0.8))]), (0.05, 0.1, 0.5), 3)
    return s


def things():
    g = (0.06, 0.35, 0.02)
    f = (0.45, 0.05, 0)
    p = (0.05, 0.1, 0.5)
    L = [
        ball(0, VEN, g, ((-26, -10, 6), (24, 20, 6))),
        key(),
        star(9, 36, 15, [(0, (1, 1, 0.8)), (0.35, (0.75, 1, 0.2)), (1, (0.15, 0.6, 0.05))], g),
        ng(),
        nails(),
        aid(),
        cells(),
        mg(),
        pg(),
        ball(0, FIRE, f, ((-28, 8, 7), (20, -28, 6)), 24),
        ball(1, PLAS, p, ((26, -6, 5), (-20, 26, 5)), 23),
        blasthalf(),
    ]
    return [sample(s, 16) for s in L]


# ---- guns, 128 x 132 dots
def mgun(W, H, fire=False):
    s, x = surf(W, H)
    x.scale(W * 4 / 128, H * 6 / 132)
    if fire:
        pts = []
        for i in range(12):
            r = (36 if i % 4 == 0 else 20) if i % 2 == 0 else 9
            a = i * math.pi / 6
            pts.append((64 + r * math.cos(a) * 0.86, 28 + r * math.sin(a) * 0.8))
        poly(x, pts)
        fill(x, rad(64, 28, 34, [(0, (1, 1, 1)), (0.4, (1, 0.9, 0.35)), (1, (1, 0.4, 0.05))]), None)
    poly(x, [(46, 70), (82, 70), (92, 132), (36, 132)])
    fill(x, grad(36, 0, 92, 0, [(0, (0.08, 0.1, 0.16)), (0.35, (0.42, 0.48, 0.6)), (0.6, (0.25, 0.28, 0.38)), (1, (0.05, 0.06, 0.1))]))  # receiver
    for cx, cy in ((52, 40), (76, 40), (64, 33)):
        poly(x, [(cx - 6, cy), (cx + 6, cy), (cx + 8, 86), (cx - 8, 86)])
        fill(x, grad(cx - 7, 0, cx + 7, 0, [(0, (0.15, 0.17, 0.25)), (0.4, (0.8, 0.85, 0.95)), (1, (0.12, 0.13, 0.2))]), (0.02, 0.02, 0.05), 2)
        ell(x, cx, cy, 6, 4)
        fill(x, (1, 0.7, 0.2) if fire else (0.05, 0.05, 0.08), (0.02, 0.02, 0.05), 1.5)
    poly(x, [(44, 64), (84, 64), (85, 72), (43, 72)])
    fill(x, (0.12, 0.13, 0.2), (0.02, 0.02, 0.05), 2)
    for i in range(6):
        poly(x, [(22 + i * 4, 92 + i * 3), (30 + i * 4, 88 + i * 3), (34 + i * 4, 101 + i * 3), (26 + i * 4, 105 + i * 3)])
        fill(x, (1, 0.8, 0.2) if i % 2 else (0.8, 0.5, 0.08), (0.25, 0.12, 0), 1.6)  # the belt
    poly(x, [(20, 108), (44, 100), (46, 132), (20, 132)])
    fill(x, grad(20, 0, 46, 0, [(0, (0.12, 0.2, 0.1)), (0.5, (0.35, 0.5, 0.25)), (1, (0.1, 0.16, 0.08))]))
    poly(x, [(86, 94), (102, 88), (113, 101), (119, 132), (86, 132)])
    fill(x, grad(86, 0, 119, 0, [(0, (0.75, 0.42, 0.25)), (0.5, (0.95, 0.62, 0.42)), (1, (0.45, 0.2, 0.12))]))
    x.set_source_rgb(0.4, 0.17, 0.1)
    x.set_line_width(2.5)
    for y in (102, 112, 122):
        x.move_to(87, y)
        x.line_to(101, y - 3)
        x.stroke()
    return s


def pgun(W, H, fire=False):
    s, x = surf(W, H)
    x.scale(W * 4 / 128, H * 6 / 132)
    if fire:
        ell(x, 64, 30, 31, 24)
        fill(x, rad(64, 30, 32, [(0, (1, 1, 1)), (0.45, (0.6, 1, 1)), (1, (0.1, 0.3, 0.95))]), None)
    poly(x, [(46, 34), (82, 34), (94, 132), (34, 132)])
    fill(x, grad(34, 0, 94, 0, [(0, (0.3, 0.34, 0.48)), (0.35, (0.95, 0.97, 1)), (0.6, (0.68, 0.74, 0.86)), (1, (0.22, 0.25, 0.38))]))
    ell(x, 64, 35, 17, 8.5)
    fill(x, (0.05, 0.1, 0.3))
    ell(x, 64, 35, 10, 5)
    fill(x, (1, 1, 1) if fire else (0.2, 0.85, 1), None)
    for y, w in ((50, 15), (64, 16.5), (78, 18)):
        poly(x, [(64 - w, y), (64 + w, y), (64 + w + 1, y + 7), (64 - w - 1, y + 7)])
        fill(
            x,
            grad(64 - w, 0, 64 + w, 0, [(0, (0.05, 0.35, 0.8)), (0.5, (0.7, 1, 1)), (1, (0.05, 0.35, 0.8))]) if not fire else (0.95, 1, 1),
            (0.03, 0.12, 0.35),
            2,
        )
    poly(x, [(24, 86), (44, 78), (42, 132), (20, 132)])
    fill(x, grad(20, 0, 44, 0, [(0, (0.05, 0.3, 0.6)), (0.5, (0.35, 0.95, 1)), (1, (0.05, 0.25, 0.55))]))
    poly(x, [(88, 94), (103, 88), (114, 101), (119, 132), (88, 132)])
    fill(x, grad(88, 0, 119, 0, [(0, (0.75, 0.42, 0.25)), (0.5, (0.95, 0.62, 0.42)), (1, (0.45, 0.2, 0.12))]))
    x.set_source_rgb(0.4, 0.17, 0.1)
    x.set_line_width(2.5)
    for y in (102, 112, 122):
        x.move_to(89, y)
        x.line_to(102, y - 3)
        x.stroke()
    return s


def gunpics(f):
    n, g = art.sample(f(32, 22), 32, 22), art.sample(f(32, 22, True), 32, 22)
    for q in (n, g):
        for y in range(22):
            for x in range(32):
                if q[y, x] and not (5 <= y < 12 and 11 <= x < 20 or y >= 12 and 5 <= x < 30) and not (q is g and y < 10):
                    q[y, x] = 0
    for y in range(22):
        for x in range(32):
            if y < 10 and not 8 <= x < 24:
                g[y, x] = 0
            if y < 10 and g[y, x] == 0:
                g[y, x] = n[y, x]
            if y >= 10:
                g[y, x] = n[y, x]
    return [n.tolist(), g.tolist()]


if __name__ == "__main__":
    o = json.load(open("first.json"))
    E = [[-1] * 32 for _ in range(32)]
    A = {"biter": o["biter"], "spitter": o["spitter"], "gun": o["gun"]}
    # (its bank has room for one picture of the spitter, which is needed on the queen's floor)
    A["floater"] = [
        sample(floater(0, 0), 32).tolist(),
        sample(floater(1, 0), 32).tolist(),
        sample(floater(0, 1), 32).tolist(),
        sample(floater(1, 1), 32).tolist(),
        o["spitter"][4],
        sample(floater_dead(), 32).tolist(),
    ]
    # two of flight, one that strikes, the spitter dead and from the front (hers takes the place of its bank), dead
    A["queen"] = [sample(q, 32).tolist() for q in (queen(0, 0), queen(1, 0), queen(0, 1))] + [
        o["spitter"][5],
        o["spitter"][0],
        sample(queen_dead(), 32).tolist(),
    ]
    A["small"] = [t.tolist() for t in things()]
    A["guns"] = [o["gun"], gunpics(mgun), gunpics(pgun)]
    A["fist"] = (
        fistpic.fist().tolist() if os.path.exists(fistpic.PHOTO) else json.load(open("pictures.json"))["fist"]
    )  # without the photo: the one that is there
    json.dump(A, open("pictures.json", "w"))

    # python3 new.py sheet.png also saves a sheet to look at: pixel 4 x 6
    if len(sys.argv) < 2:
        sys.exit()

    def pal(p, none=-1, k=2, bg=(70, 60, 75)):
        p = np.array(p)
        r = p & 7
        r = np.where(r > 0, r | 1, 0) if none == -1 else r
        im = np.dstack([r * 255 // 7, (p >> 3 & 7) * 255 // 7, (p >> 6 & 3) * 255 // 3]).astype(np.uint8)
        im[p == none] = bg
        return Image.fromarray(im).resize((p.shape[1] * 2 * k, p.shape[0] * 3 * k), Image.NEAREST)

    rows = [
        [pal(q) for i, q in enumerate(A["floater"]) if i != 4] + [pal(A["biter"][0])],
        [pal([l + l[::-1] for l in q]) for i, q in enumerate(A["queen"]) if i != 4],
        [pal(t) for t in A["small"][:11]] + [pal([l + l[::-1] for l in A["small"][11]])],
        [pal(q, 0) for g in A["guns"] for q in g],
    ]
    H = sum(max(i.height for i in r) + 8 for r in rows)
    W = max(sum(i.width + 8 for i in r) for r in rows)
    sh = Image.new("RGB", (W, H), (70, 60, 75))
    Y = 0
    for r in rows:
        X = 0
        for i in r:
            sh.paste(i, (X, Y))
            X += i.width + 8
        Y += max(i.height for i in r) + 8
    sh.save(sys.argv[1])
