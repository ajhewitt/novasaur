# original sprites for the trial: drawn with cairo in screen dots (a pixel of mode 8 is 4 x 6 dots), then sampled to the 3-3-2 palette
import cairocffi as c, math, json, numpy as np
from PIL import Image

S = 4  # supersampling inside a dot


def surf(w, h):
    s = c.ImageSurface(c.FORMAT_ARGB32, w * 4 * S, h * 6 * S)
    x = c.Context(s)
    x.scale(S, S)
    return s, x


def grad(x0, y0, x1, y1, stops):
    g = c.LinearGradient(x0, y0, x1, y1)
    for o, (r, gg, b) in stops:
        g.add_color_stop_rgb(o, r, gg, b)
    return g


def rad(cx, cy, r, stops, fx=None, fy=None):
    g = c.RadialGradient(fx or cx, fy or cy, 0, cx, cy, r)
    for o, (a, b, d) in stops:
        g.add_color_stop_rgb(o, a, b, d)
    return g


def ell(x, cx, cy, rx, ry, rot=0):
    x.save()
    x.translate(cx, cy)
    x.rotate(rot)
    x.scale(rx, ry)
    x.arc(0, 0, 1, 0, 2 * math.pi)
    x.restore()


def fill(x, p, line=(0.1, 0.03, 0.0), lw=2.2):
    x.set_source(p) if not isinstance(p, tuple) else x.set_source_rgb(*p)
    if line:
        x.fill_preserve()
        x.set_source_rgb(*line)
        x.set_line_width(lw)
        x.stroke()
    else:
        x.fill()


def poly(x, pts):
    x.move_to(*pts[0])
    [x.line_to(*p) for p in pts[1:]]
    x.close_path()


def limb(x, pts, w, col, hi):
    x.set_line_cap(c.LINE_CAP_ROUND)
    x.set_line_join(c.LINE_JOIN_ROUND)
    for ww, cc in ((w + 4, (0.1, 0.03, 0)), (w, col), (w * 0.35, hi)):
        x.move_to(*pts[0])
        [x.line_to(*p) for p in pts[1:]]
        x.set_line_width(ww)
        x.set_source_rgb(*cc)
        x.stroke()


def beetle(W, H, pose=0):  # upright beetle guard, front view. design size 140 x 210 dots
    s, x = surf(W, H)
    x.scale(W * 4 / 140, H * 6 / 210)
    leg, legh = (0.45, 0.17, 0.05), (0.85, 0.42, 0.15)
    limb(x, [(54, 150), (34, 172), (38, 200)], 11, leg, legh)
    limb(x, [(86, 150), (106, 172), (102, 200)], 11, leg, legh)  # legs
    for sx in (28, 92):
        poly(x, [(sx - 2, 199), (sx + 10, 194), (sx + 22, 199), (sx + 18, 208), (sx + 2, 208)])
        fill(x, (0.35, 0.12, 0.04))
    for a in (-1, 1):  # wing cases
        x.save()
        x.translate(70, 0)
        x.scale(a, 1)
        poly(x, [(8, 62), (40, 72), (48, 108), (38, 150), (12, 164)])
        fill(x, grad(8, 0, 48, 0, [(0, (0.05, 0.35, 0.25)), (0.6, (0.10, 0.70, 0.42)), (1, (0.03, 0.22, 0.2))]))
        x.restore()
    ell(x, 70, 116, 31, 46)
    fill(x, rad(70, 116, 48, [(0, (1, 0.85, 0.45)), (0.6, (0.85, 0.55, 0.2)), (1, (0.4, 0.18, 0.05))], 60, 96))  # belly
    x.set_source_rgb(0.38, 0.17, 0.05)
    x.set_line_width(3.4)
    for y in (96, 112, 128, 143):
        x.move_to(42, y)
        x.curve_to(56, y + 8, 84, y + 8, 98, y)
        x.stroke()
    lift = -14 if pose else 0
    limb(x, [(38, 86), (16, 104), (14, 78 + lift)], 10, leg, legh)
    limb(x, [(102, 86), (124, 104), (126, 78 + lift)], 10, leg, legh)  # arms
    for a, cx in ((-1, 14), (1, 126)):  # pincers
        x.save()
        x.translate(cx, 74 + lift)
        x.scale(a, 1)
        poly(x, [(-7, 6), (-14, -12), (-6, -30), (-3, -14), (1, -8), (7, -14), (10, -28), (14, -8), (8, 6)])
        fill(x, grad(-14, 0, 14, 0, [(0, (0.95, 0.35, 0.12)), (1, (0.55, 0.10, 0.05))]))
        x.restore()
    for a in (-1, 1):
        x.move_to(70 + a * 12, 30)
        x.curve_to(70 + a * 20, 10, 70 + a * 34, 12, 70 + a * 38, 2)
        x.set_line_width(4)
        x.set_source_rgb(0.3, 0.12, 0.04)
        x.stroke()  # feelers
    ell(x, 70, 50, 33, 25)
    fill(x, rad(70, 50, 34, [(0, (0.15, 0.75, 0.5)), (0.7, (0.06, 0.42, 0.32)), (1, (0.02, 0.2, 0.18))], 60, 38))  # head
    for a in (-1, 1):
        ell(x, 70 + a * 17, 46, 11, 11.5)
        fill(x, rad(70 + a * 17, 46, 12, [(0, (1, 1, 0.55)), (0.55, (1, 0.75, 0.1)), (1, (0.9, 0.3, 0.05))]), (0.25, 0.02, 0), 2)
        ell(x, 70 + a * 15, 48, 3.6, 5)
        fill(x, (0.35, 0, 0), None)
        poly(x, [(70 + a * 4, 66), (70 + a * 16, 64), (70 + a * 18, 76), (70 + a * 6, 84), (70 + a * 9, 74)])
        fill(x, (0.95, 0.9, 0.75))  # mandibles
    return s


def gun(W, H, fire=False):  # nail gun from behind, 128 x 132 dots
    s, x = surf(W, H)
    x.scale(W * 4 / 128, H * 6 / 132)
    if fire:
        pts = []
        for i in range(16):
            r = 34 if i % 2 == 0 else 15
            a = i * math.pi / 8
            pts.append((64 + r * math.cos(a), 30 + r * math.sin(a) * 0.9))
        poly(x, pts)
        fill(x, rad(64, 30, 34, [(0, (1, 1, 0.9)), (0.45, (1, 0.95, 0.3)), (1, (1, 0.45, 0.05))]), None)
    poly(x, [(50, 36), (78, 36), (86, 132), (42, 132)])
    fill(x, grad(42, 0, 86, 0, [(0, (0.18, 0.2, 0.3)), (0.35, (0.75, 0.78, 0.9)), (0.55, (0.5, 0.52, 0.65)), (1, (0.12, 0.12, 0.2))]))  # barrel block
    ell(x, 64, 36, 14, 8)
    fill(x, (0.08, 0.08, 0.12))
    ell(x, 64, 36, 8, 4.5)
    fill(x, (1, 0.6, 0.1) if fire else (0.25, 0.25, 0.35), None)
    for y in (58, 72, 86):
        poly(x, [(51, y), (77, y), (78, y + 5), (50, y + 5)])
        fill(x, (0.12, 0.12, 0.2), None)
    poly(x, [(26, 78), (46, 70), (46, 132), (20, 132)])
    fill(x, grad(20, 0, 46, 0, [(0, (0.5, 0.25, 0.02)), (0.4, (1, 0.8, 0.2)), (1, (0.55, 0.3, 0.05))]))  # brass tank
    poly(x, [(84, 92), (100, 86), (112, 100), (120, 132), (84, 132)])
    fill(x, grad(84, 0, 120, 0, [(0, (0.75, 0.42, 0.25)), (0.5, (0.95, 0.62, 0.42)), (1, (0.45, 0.2, 0.12))]))  # hand
    x.set_source_rgb(0.4, 0.17, 0.1)
    x.set_line_width(2.5)
    for y in (100, 111, 122):
        x.move_to(85, y)
        x.line_to(100, y - 3)
        x.stroke()
    return s


def sample(s, W, H):  # -> bytes BBGGGRRR, 0 = transparent
    a = np.frombuffer(s.get_data(), np.uint8).reshape(H * 6 * S, W * 4 * S, 4).astype(float)
    a = a.reshape(H, 6 * S, W, 4 * S, 4).mean((1, 3))
    al = a[..., 3:] / 255
    rgb = np.where(al > 0, a[..., 2::-1] / np.maximum(al, 1e-6), 0) / 255
    o = np.zeros((H, W), np.uint8)
    q = lambda v, n: np.clip(np.round(v * n), 0, n).astype(int)
    o = q(rgb[..., 2], 3) << 6 | q(rgb[..., 1], 7) << 3 | q(rgb[..., 0], 7)
    o[o == 0] = 1
    o[al[..., 0] < 0.5] = 0
    return o.astype(np.uint8)


def pal(o, k=1, bg=(60, 50, 60)):
    o = o.astype(int)
    r = (o & 7) * 255 // 7
    g = (o >> 3 & 7) * 255 // 7
    b = (o >> 6) * 255 // 3
    im = np.dstack([r, g, b]).astype(np.uint8)
    im[o == 0] = bg
    return Image.fromarray(im).resize((o.shape[1] * 4 * k, o.shape[0] * 6 * k), Image.NEAREST)
