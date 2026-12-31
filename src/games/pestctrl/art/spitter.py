# the second kind: a violet bombardier with a glowing sac and a snout. Same canvas and format as beetle.py (160 x 240 units, 32 x 32 texels)
import cairocffi as c, math, json, numpy as np
from PIL import Image
from art import grad, rad, ell, fill, poly, limb
import beetle as B
from beetle import canvas, sample

LEG, LEGH = (0.30, 0.10, 0.42), (0.72, 0.42, 0.95)
DK = (0.10, 0.02, 0.16)
SHELL = [(0, (0.28, 0.05, 0.42)), (0.5, (0.72, 0.22, 0.95)), (1, (0.20, 0.03, 0.30))]
HEAD = [(0, (0.85, 0.45, 1)), (0.65, (0.50, 0.12, 0.75)), (1, (0.18, 0.03, 0.28))]
SAC = [(0, (1, 1, 0.62)), (0.45, (0.72, 1, 0.16)), (1, (0.16, 0.55, 0.04))]


def foot(x, cx, y, w=20):
    poly(x, [(cx - w / 2, y), (cx - w / 3, y - 7), (cx + w / 3, y - 7), (cx + w / 2, y), (cx + w / 2 - 3, y + 6), (cx - w / 2 + 3, y + 6)])
    fill(x, (0.20, 0.05, 0.30), DK)


def claw(x, cx, cy, a):
    poly(x, [(cx - 6 * a, cy + 6), (cx - 9 * a, cy - 10), (cx - 2 * a, cy - 20), (cx - 1 * a, cy - 8), (cx + 8 * a, cy - 14), (cx + 7 * a, cy + 5)])
    fill(x, (0.98, 0.82, 0.25), DK)


def eye(x, cx, cy, look=0, r=10):
    ell(x, cx, cy, r, r)
    fill(x, rad(cx, cy, r + 1, [(0, (1, 1, 0.9)), (0.5, (1, 0.35, 0.25)), (1, (0.75, 0.05, 0.05))]), DK, 2.4)
    ell(x, cx + look, cy + 1, 3, 5.4)
    fill(x, (0.15, 0, 0.05), None)


def horns(x, cy, cx=80):
    for a in (-1, 1):
        poly(x, [(cx + a * 20, cy + 12), (cx + a * 40, cy - 14), (cx + a * 32, cy + 18)])
        fill(x, (0.98, 0.82, 0.25), DK)


def snout(x, cx, cy, up=0, drip=0):
    poly(x, [(cx - 11, cy - 10), (cx + 11, cy - 10), (cx + 8, cy + 18 - up), (cx - 8, cy + 18 - up)])
    fill(x, grad(cx - 11, 0, cx + 11, 0, [(0, (0.35, 0.08, 0.5)), (0.45, (0.85, 0.5, 1)), (1, (0.25, 0.05, 0.4))]), DK)
    ell(x, cx, cy + 18 - up, 8 + drip * 3, 5 + drip * 4)
    fill(x, (0.25, 0.75, 0.05) if not drip else rad(cx, cy + 18 - up, 14, SAC), DK, 2)
    if drip:
        poly(x, [(cx - 3, cy + 24 - up), (cx + 3, cy + 24 - up), (cx, cy + 38 - up)])
        fill(x, (0.72, 1, 0.16), None)


def legs(x, d):
    limb(x, [(60, 176), (38, 190), (34, 224)], 11, LEG, LEGH)
    foot(x, 33, 226)
    limb(x, [(100, 176), (122, 190 - d), (126, 224 - 2 * d)], 11, LEG, LEGH)
    foot(x, 127, 226 - 2 * d)
    limb(x, [(70, 182), (62, 202), (64, 224 - 2 * d)], 10, LEG, LEGH)
    foot(x, 64, 226 - 2 * d, 16)
    limb(x, [(90, 182), (98, 202), (96, 224)], 10, LEG, LEGH)
    foot(x, 96, 226, 16)


def front(attack=False):
    s, x = canvas()
    legs(x, 0 if attack else 7)
    ell(x, 80, 140, 50, 50)
    fill(x, grad(30, 0, 130, 0, SHELL), DK, 3)
    g = 1.12 if attack else 1
    ell(x, 80, 146, 34 * g, 38 * g)
    fill(x, rad(80, 146, 42 * g, SAC, 70, 128), (0.10, 0.35, 0.02), 3)
    x.set_source_rgb(0.12, 0.45, 0.03)
    x.set_line_width(4)
    for y in (132, 150, 167):
        x.move_to(52, y)
        x.curve_to(66, y + 8, 94, y + 8, 108, y)
        x.stroke()
    if attack:
        limb(x, [(44, 118), (20, 112), (14, 84)], 10, LEG, LEGH)
        limb(x, [(116, 118), (140, 112), (146, 84)], 10, LEG, LEGH)
        claw(x, 14, 80, 1)
        claw(x, 146, 80, -1)
    else:
        limb(x, [(44, 118), (24, 134), (18, 112)], 10, LEG, LEGH)
        limb(x, [(116, 118), (138, 140), (142, 120)], 10, LEG, LEGH)
        claw(x, 18, 108, 1)
        claw(x, 142, 116, -1)
    y = 62 if attack else 70
    horns(x, y - 22)
    ell(x, 80, y, 34, 28)
    fill(x, rad(80, y, 36, HEAD, 68, y - 14), DK, 3)
    if attack:
        for a in (-1, 1):
            ell(x, 80 + a * 24, y + 16, 13, 11)
            fill(x, rad(80 + a * 24, y + 16, 14, SAC), DK, 2)
    for a in (-1, 1):
        eye(x, 80 + a * 19, y - 6, -a * 2)
    snout(x, 80, y + 18, 0 if not attack else 4, 1 if attack else 0)
    return s


def back():
    s, x = canvas()
    legs(x, 7)
    limb(x, [(44, 118), (22, 134), (18, 114)], 10, LEG, LEGH)
    limb(x, [(116, 118), (140, 140), (142, 122)], 10, LEG, LEGH)
    claw(x, 18, 108, 1)
    claw(x, 142, 116, -1)
    horns(x, 48)
    ell(x, 80, 70, 31, 25)
    fill(x, rad(80, 70, 33, HEAD, 70, 58), DK, 3)
    ell(x, 80, 138, 51, 54)
    fill(x, rad(80, 138, 60, [(0, (0.95, 0.55, 1)), (0.45, (0.62, 0.16, 0.88)), (1, (0.18, 0.02, 0.28))], 62, 110), DK, 3)
    x.set_source_rgb(0.12, 0.02, 0.2)
    x.set_line_width(4.5)
    x.move_to(80, 86)
    x.line_to(80, 191)
    x.stroke()
    for yy in (112, 136, 160):
        for a in (-1, 1):
            poly(x, [(80 + a * 8, yy), (80 + a * 40, yy - 6), (80 + a * 42, yy + 5), (80 + a * 8, yy + 9)])
            fill(x, (1, 0.85, 0.2), None)
    return s


def side(b):  # to the left
    s, x = canvas()
    F = [(112, 178), (122, 200), (118, 224)] if b else [(112, 178), (134, 196), (140, 222)]
    R = [(70, 178), (56, 198), (48, 224)] if b else [(70, 178), (66, 200), (72, 224)]
    M = [(90, 184), (86, 204), (80, 224)] if b else [(90, 184), (100, 204), (104, 224)]
    limb(x, M, 10, (0.2, 0.05, 0.3), (0.45, 0.2, 0.6))
    foot(x, M[2][0] - 3, 226, 16)
    ell(x, 96, 136, 42, 54, 0.12)
    fill(x, grad(56, 0, 140, 0, [(0, (0.45, 0.1, 0.65)), (0.5, (0.9, 0.45, 1)), (1, (0.2, 0.03, 0.3))]), DK, 3)
    for yy in (108, 132, 156):
        poly(x, [(98, yy), (134, yy - 2), (135, yy + 8), (98, yy + 9)])
        fill(x, (1, 0.85, 0.2), None)
    ell(x, 66, 146, 23, 39, 0.06)
    fill(x, rad(66, 146, 40, SAC, 58, 130), (0.10, 0.35, 0.02), 3)
    for L in (F, R):
        limb(x, L, 11, LEG, LEGH)
        foot(x, L[2][0] - 3, 226, 18)
    ay = 0 if b else 8
    limb(x, [(74, 116), (46, 132 - ay), (28, 114 - ay)], 10, LEG, LEGH)
    claw(x, 25, 108 - ay, 1)
    poly(x, [(88, 48), (118, 22), (100, 62)])
    fill(x, (0.98, 0.82, 0.25), DK)
    ell(x, 76, 70, 30, 27)
    fill(x, rad(76, 70, 33, HEAD, 64, 58), DK, 3)
    eye(x, 62, 62, -3)
    poly(x, [(56, 70), (60, 88), (28, 98), (24, 84)])
    fill(x, grad(0, 68, 0, 98, [(0, (0.85, 0.5, 1)), (1, (0.3, 0.06, 0.45))]), DK)
    ell(x, 26, 91, 5, 8)
    fill(x, (0.25, 0.75, 0.05), DK, 2)
    return s


def dead():
    s, x = canvas()
    ell(x, 78, 226, 66, 8)
    fill(x, (0.45, 0.85, 0.08), None)
    ell(x, 84, 214, 54, 17)
    fill(x, grad(0, 198, 0, 232, [(0, (0.95, 0.6, 1)), (0.4, (0.6, 0.16, 0.85)), (1, (0.18, 0.02, 0.28))]), DK)
    for px, r in ((58, -0.5), (80, 0.1), (102, 0.5)):
        limb(x, [(px, 204), (px + 22 * r, 184), (px + 22 * r - 9, 172)], 9, LEG, LEGH)
    ell(x, 30, 212, 19, 15)
    fill(x, rad(30, 212, 20, HEAD), DK)
    x.set_source_rgb(1, 0.9, 0.3)
    x.set_line_width(4)
    x.move_to(23, 205)
    x.line_to(34, 216)
    x.move_to(34, 205)
    x.line_to(23, 216)
    x.stroke()
    return s


def spitter():
    return [sample(s) for s in (front(), back(), side(0), side(1), front(True), dead())]


# --- what flies and lies about ------------------------------------------------------------
def blob(p):
    s, x = canvas()
    cx, cy = 80, 112
    a = 0.5 if p else -0.3
    for i, (dx, dy, r) in enumerate(((30, -14, 6), (-28, 16, 7), (-22, -24, 5)) if p else ((-30, -10, 7), (27, 20, 6), (22, -26, 5))):
        ell(x, cx + dx, cy + dy, r, r * 1.2)
        fill(x, (0.45, 0.95, 0.1), (0.08, 0.35, 0.02), 2)
    x.save()
    x.translate(cx, cy)
    x.rotate(a)
    x.scale(1.12, 0.92)
    ell(x, 0, 0, 22, 27)
    x.restore()
    fill(x, rad(cx, cy, 27, [(0, (1, 1, 0.85)), (0.4, (0.85, 1, 0.25)), (1, (0.2, 0.7, 0.05))], cx - 7, cy - 9), (0.06, 0.35, 0.02), 3)
    return s


def burst(p):
    s, x = canvas()
    cx, cy = 80, 118
    n = 11
    pts = []
    for i in range(2 * n):
        r = (44 if i % 4 == 0 else 34) if i % 2 == 0 else 17
        r *= 1.25 if p else 1
        t = i * math.pi / n + 0.2
        pts.append((cx + r * math.cos(t), cy + r * 1.25 * math.sin(t)))
    poly(x, pts)
    fill(x, rad(cx, cy, 46, [(0, (1, 1, 0.8)), (0.35, (0.75, 1, 0.2)), (1, (0.15, 0.6, 0.05))]), (0.06, 0.35, 0.02), 3)
    if p:
        x.set_operator(c.OPERATOR_CLEAR)
        ell(x, cx, cy, 19, 25)
        x.fill()
        x.set_operator(c.OPERATOR_OVER)
        for t in (0.4, 1.5, 2.7, 3.9, 5.2):
            ell(x, cx + 62 * math.cos(t), cy + 76 * math.sin(t), 6, 8)
            fill(x, (0.45, 0.95, 0.1), (0.08, 0.35, 0.02), 2)
    return s


def nails():
    s, x = canvas()
    poly(x, [(40, 192), (120, 192), (126, 231), (34, 231)])
    fill(x, grad(34, 0, 126, 0, [(0, (0.75, 0.5, 0.05)), (0.4, (1, 0.88, 0.25)), (1, (0.6, 0.36, 0.02))]), (0.2, 0.1, 0), 3)
    for i, px in enumerate((50, 64, 78, 92, 106)):
        x.set_source_rgb(0.8, 0.85, 1) if i % 2 else x.set_source_rgb(0.55, 0.6, 0.8)
        x.set_line_width(6)
        x.move_to(px, 194)
        x.line_to(px + (i - 2) * 2, 168 + (i % 2) * 6)
        x.stroke()
    poly(x, [(52, 204), (108, 204), (110, 220), (50, 220)])
    fill(x, (0.55, 0.05, 0.05), None)
    return s


def medkit():
    s, x = canvas()
    x.set_source_rgb(0.55, 0.55, 0.65)
    x.set_line_width(7)
    x.move_to(64, 190)
    x.curve_to(64, 176, 96, 176, 96, 190)
    x.stroke()
    poly(x, [(36, 190), (124, 190), (128, 231), (32, 231)])
    fill(x, grad(0, 190, 0, 231, [(0, (1, 1, 1)), (1, (0.72, 0.72, 0.85))]), (0.2, 0.2, 0.3), 3)
    for r in ((73, 196, 14, 30), (60, 205, 40, 12)):
        x.rectangle(*r)
        x.set_source_rgb(0.95, 0.05, 0.08)
        x.fill()
    return s


def things():
    return [sample(s) for s in (blob(0), blob(1), burst(0), burst(1), nails(), medkit())]


# --- the gun, seen from behind: 32 x 22 pixels, 0 = transparent ----------------------------
import art


def guns():
    o = []
    for f in (False, True):
        a = art.sample(art.gun(32, 22, f), 32, 22)
        o.append(a)
    return o


if __name__ == "__main__":
    P = dict(biter=[B.sample(s) for s in (B.front(), B.back(), B.side(0), B.side(1), B.front(True), B.dead())], spitter=spitter(), things=things())
    G = guns()
    json.dump({**{k: [p.tolist() for p in v] for k, v in P.items()}, "gun": [g.tolist() for g in G]}, open("first.json", "w"))
