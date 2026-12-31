# one baddie in six 32x32 pictures. Drawn on a canvas of 160 x 240 units (a picture column is 5, a row 7.5 units), feet at 232
import cairocffi as c, math, json, numpy as np
from PIL import Image
from art import grad, rad, ell, fill, poly, limb

LEG, LEGH = (0.45, 0.17, 0.05), (0.88, 0.45, 0.16)
SHELL = [(0, (0.05, 0.35, 0.25)), (0.55, (0.12, 0.75, 0.45)), (1, (0.03, 0.22, 0.2))]


def canvas():
    k = 12
    s = c.ImageSurface(c.FORMAT_ARGB32, 32 * 5 * k // 4 * 4 // 5 * 1, 10)  # placeholder
    s = c.ImageSurface(c.FORMAT_ARGB32, 160 * 4, 240 * 4)
    x = c.Context(s)
    x.scale(4, 4)
    return s, x


def foot(x, cx, y, w=22):
    poly(x, [(cx - w / 2, y), (cx - w / 3, y - 7), (cx + w / 3, y - 7), (cx + w / 2, y), (cx + w / 2 - 3, y + 6), (cx - w / 2 + 3, y + 6)])
    fill(x, (0.35, 0.12, 0.04))


def pincer(x, cx, cy, a, open_=1, r=0):
    x.save()
    x.translate(cx, cy)
    x.rotate(r)
    x.scale(a, 1)
    o = 4 * open_
    poly(x, [(-8, 8), (-15 - o, -12), (-8 - o, -31), (-4, -14), (1, -8), (7, -14), (11 + o, -29), (16 + o, -9), (9, 8)])
    fill(x, grad(-14, 0, 14, 0, [(0, (1, 0.4, 0.14)), (1, (0.6, 0.12, 0.05))]))
    x.restore()


def eye(x, cx, cy, look=0, r=11.5):
    ell(x, cx, cy, r, r * 1.05)
    fill(x, rad(cx, cy, r + 1, [(0, (1, 1, 0.6)), (0.55, (1, 0.78, 0.12)), (1, (0.95, 0.35, 0.05))]), (0.2, 0.02, 0), 2.4)
    ell(x, cx + look, cy + 2, 3.8, 5.4)
    fill(x, (0.3, 0, 0), None)


def feelers(x, cy, cx=80, sp=1):
    for a in (-1, 1):
        x.move_to(cx + a * 12 * sp, cy)
        x.curve_to(cx + a * 20 * sp, cy - 18, cx + a * 32 * sp, cy - 16, cx + a * 36 * sp, cy - 26)
        x.set_line_width(5)
        x.set_source_rgb(0.42, 0.18, 0.05)
        x.stroke()


def front(attack=False):
    s, x = canvas()
    d = 0 if attack else 7
    limb(x, [(63, 170), (44, 192), (48, 224)], 13, LEG, LEGH)
    foot(x, 46, 226)
    limb(x, [(97, 170), (116, 188 - d), (110, 224 - 2 * d)], 13, LEG, LEGH)
    foot(x, 112, 226 - 2 * d)
    for a in (-1, 1):
        x.save()
        x.translate(80, 0)
        x.scale(a, 1)
        poly(x, [(8, 78), (42, 88), (51, 126), (41, 170), (12, 184)])
        fill(x, grad(8, 0, 50, 0, SHELL))
        x.restore()
    ell(x, 80, 134, 33, 48)
    fill(x, rad(80, 134, 50, [(0, (1, 0.88, 0.5)), (0.6, (0.88, 0.58, 0.22)), (1, (0.42, 0.2, 0.05))], 69, 112))
    x.set_source_rgb(0.42, 0.19, 0.05)
    x.set_line_width(4)
    for y in (112, 130, 148, 163):
        x.move_to(51, y)
        x.curve_to(66, y + 9, 94, y + 9, 109, y)
        x.stroke()
    if attack:
        limb(x, [(46, 104), (22, 96), (26, 60)], 12, LEG, LEGH)
        limb(x, [(114, 104), (138, 96), (134, 60)], 12, LEG, LEGH)
        pincer(x, 26, 54, -1, 2)
        pincer(x, 134, 54, 1, 2)
    else:
        limb(x, [(46, 104), (22, 118), (20, 84)], 12, LEG, LEGH)
        limb(x, [(114, 104), (138, 126), (138, 104)], 12, LEG, LEGH)
        pincer(x, 20, 78, -1)
        pincer(x, 138, 100, 1)
    feelers(x, 46)
    ell(x, 80, 66, 36, 27)
    fill(x, rad(80, 66, 37, [(0, (0.2, 0.85, 0.55)), (0.7, (0.07, 0.48, 0.34)), (1, (0.02, 0.22, 0.18))], 70, 52))
    for a in (-1, 1):
        eye(x, 80 + a * 18, 61, -a * 2)
    if attack:
        ell(x, 80, 84, 13, 10)
        fill(x, (0.5, 0.03, 0.03), (0.1, 0, 0), 2.5)
    for a in (-1, 1):
        poly(x, [(80 + a * 5, 80), (80 + a * 18, 77), (80 + a * 20, 92), (80 + a * (7 if not attack else 14), 101), (80 + a * 10, 89)])
        fill(x, (0.97, 0.93, 0.78))
    return s


def back():
    s, x = canvas()
    d = 7
    limb(x, [(63, 170), (44, 192), (48, 224)], 13, LEG, LEGH)
    foot(x, 46, 226)
    limb(x, [(97, 170), (116, 188 - d), (110, 224 - 2 * d)], 13, LEG, LEGH)
    foot(x, 112, 226 - 2 * d)
    limb(x, [(46, 104), (24, 120), (20, 92)], 12, LEG, LEGH)
    limb(x, [(114, 104), (138, 128), (138, 108)], 12, LEG, LEGH)
    pincer(x, 20, 86, -1)
    pincer(x, 138, 104, 1)
    feelers(x, 46)
    ell(x, 80, 68, 33, 24)
    fill(x, rad(80, 68, 34, [(0, (0.13, 0.62, 0.42)), (1, (0.02, 0.22, 0.18))], 72, 56))
    ell(x, 80, 134, 49, 56)
    fill(x, rad(80, 134, 60, [(0, (0.3, 1, 0.62)), (0.45, (0.1, 0.7, 0.42)), (1, (0.02, 0.25, 0.2))], 62, 106), (0.02, 0.12, 0.1), 3)
    x.set_source_rgb(0.02, 0.16, 0.13)
    x.set_line_width(4.5)
    x.move_to(80, 80)
    x.line_to(80, 189)
    x.stroke()
    x.move_to(38, 104)
    x.curve_to(60, 116, 100, 116, 122, 104)
    x.stroke()
    for px, py in ((58, 136), (102, 136), (62, 162), (98, 162)):
        ell(x, px, py, 8, 9)
        fill(x, (0.95, 0.55, 0.1), (0.3, 0.1, 0), 2)
    return s


def side(b):  # walks to the left
    s, x = canvas()
    if b:
        L = [[(84, 172), (70, 196), (66, 224)], [(94, 172), (104, 196), (94, 224)]]
    else:
        L = [[(80, 172), (58, 190), (44, 222)], [(96, 172), (116, 192), (122, 218)]]
    limb(x, L[1], 13, (0.33, 0.12, 0.04), (0.6, 0.28, 0.1))
    foot(x, L[1][2][0] - 4, 226 if b else 222, 24)
    ell(x, 98, 132, 33, 54, 0.10)
    fill(x, grad(66, 0, 134, 0, [(0, (0.08, 0.5, 0.32)), (0.5, (0.2, 0.9, 0.55)), (1, (0.03, 0.25, 0.2))]), (0.02, 0.12, 0.1), 3)  # shell on the back
    ell(x, 72, 136, 20, 44, 0.06)
    fill(x, grad(52, 0, 92, 0, [(0, (1, 0.85, 0.45)), (1, (0.7, 0.4, 0.12))]))  # belly
    x.set_source_rgb(0.42, 0.19, 0.05)
    x.set_line_width(4)
    for y in (116, 132, 148, 162):
        x.move_to(54, y)
        x.line_to(82, y + 4)
        x.stroke()
    limb(x, L[0], 13, LEG, LEGH)
    foot(x, L[0][2][0] - 4, 226, 24)
    ay = 0 if b else 8
    limb(x, [(80, 108), (52, 124 - ay), (30, 106 - ay)], 12, LEG, LEGH)
    pincer(x, 26, 98 - ay, -1, 1, -0.5)
    x.move_to(66, 46)
    x.curve_to(56, 26, 44, 30, 36, 18)
    x.set_line_width(5)
    x.set_source_rgb(0.42, 0.18, 0.05)
    x.stroke()
    x.move_to(80, 42)
    x.curve_to(74, 24, 64, 22, 60, 12)
    x.stroke()
    ell(x, 74, 66, 31, 26)
    fill(x, rad(74, 66, 33, [(0, (0.2, 0.85, 0.55)), (0.7, (0.07, 0.48, 0.34)), (1, (0.02, 0.22, 0.18))], 62, 54))
    eye(x, 58, 61, -3)
    poly(x, [(46, 76), (60, 78), (56, 92), (42, 100), (48, 88)])
    fill(x, (0.97, 0.93, 0.78))
    return s


def dead():
    s, x = canvas()
    ell(x, 80, 214, 62, 17)
    fill(x, grad(0, 200, 0, 232, [(0, (0.95, 0.72, 0.35)), (0.5, (0.7, 0.4, 0.12)), (1, (0.05, 0.35, 0.25))]))
    for px, r in ((52, -0.5), (76, 0.1), (98, 0.5)):
        limb(x, [(px, 206), (px + 22 * r, 186), (px + 22 * r + 9, 172)], 10, LEG, LEGH)
    ell(x, 136, 208, 20, 16)
    fill(x, rad(136, 208, 20, [(0, (0.15, 0.7, 0.45)), (1, (0.02, 0.22, 0.18))], 130, 200))
    x.set_source_rgb(0.2, 0.02, 0)
    x.set_line_width(4)
    for a, b in ((130, 200), (142, 212)):
        pass
    x.move_to(129, 200)
    x.line_to(141, 212)
    x.move_to(141, 200)
    x.line_to(129, 212)
    x.stroke()
    ell(x, 64, 228, 46, 6)
    fill(x, (0.35, 0.55, 0.05), None)
    return s


def sample(s):  # -1 transparent, else BBGGGRR0
    a = np.frombuffer(s.get_data(), np.uint8).reshape(960, 640, 4).astype(float).reshape(32, 30, 32, 20, 4).mean((1, 3))
    al = a[..., 3] / 255
    rgb = np.where(al[..., None] > 0, a[..., 2::-1] / np.maximum(al[..., None], 1e-6), 0) / 255
    q = lambda v, n: np.clip(np.round(v * n), 0, n).astype(int)
    o = np.where(al < 0.5, -1, q(rgb[..., 2], 3) << 6 | q(rgb[..., 1], 7) << 3 | np.clip(np.round(rgb[..., 0] * 7 / 2), 0, 3).astype(int) << 1)
    o[0] = -1
    o[31] = -1
    return o


NAMES = ["front", "back", "side1", "side2", "attack", "dead"]


def pics():
    return [sample(s) for s in (front(), back(), side(0), side(1), front(True), dead())]
