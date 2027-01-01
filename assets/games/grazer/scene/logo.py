"""The lettering. Every letter is a piece of the maze: walls, and a corridor with seeds.

    python3 logo.py [width samples]          logo-wide.png for the front, 2000 pixels without the soft edge
    python3 logo.py tall [width samples]     logo-tall.png for the spine, one letter below the other, 400 pixels
"""

import math
import sys
import bpy
import cv2
import numpy as np
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes
from clay import Clay
from figures import plain
from kit import M, OUT, Material, camera, light, link, mesh, render, reset, transparent

THICK, GAP, DEEP = 0.345, 0.125, 0.30  # of a letter that is 1 high: its strokes, the corridor in them, how far it stands out
# the middle of each stroke, as points with a radius for the corners
LETTERS = dict(
    G=(0.90, [[(0.735, 0.80), (0.70, 0.83), (0.17, 0.83), (0.17, 0.17), (0.735, 0.17), (0.735, 0.425), (0.52, 0.425)]], 0.24),
    R=(0.90, [[(0.17, 0.17), (0.17, 0.83), (0.725, 0.83), (0.725, 0.46), (0.17, 0.46)], [(0.44, 0.46), (0.735, 0.17)]], 0.19),
    A=(0.90, [[(0.17, 0.17), (0.17, 0.83), (0.735, 0.83), (0.735, 0.17)], [(0.17, 0.43), (0.735, 0.43)]], 0.27),
    Z=(0.90, [[(0.17, 0.83), (0.735, 0.83), (0.17, 0.17), (0.735, 0.17)]], 0.07),
    E=(0.86, [[(0.70, 0.83), (0.17, 0.83), (0.17, 0.17), (0.70, 0.17)], [(0.17, 0.50), (0.60, 0.50)]], 0.20),
)


def rounded(pts, r, step=0.012):
    """points along a line with round corners"""
    p = [np.array(q, float) for q in pts]
    out = [p[0]]
    for a, b, c in zip(p, p[1:], p[2:]):
        u, v = (a - b) / np.linalg.norm(a - b), (c - b) / np.linalg.norm(c - b)
        half = math.acos(np.clip(u @ v, -1, 1)) / 2
        d = min(r / math.tan(half), np.linalg.norm(a - b) * 0.5, np.linalg.norm(c - b) * 0.5)
        s, e = b + u * d, b + v * d
        for t in np.linspace(0, 1, 14):  # close to an arc
            out.append((1 - t) ** 2 * s + 2 * t * (1 - t) * (b * 0.94 + (s + e) / 2 * 0.06) + t * t * e)
    out.append(p[-1])
    out = np.array(out)
    l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(out, axis=0), axis=1))]
    u = np.linspace(0, l[-1], max(2, int(l[-1] / step)))
    return np.column_stack([np.interp(u, l, out[:, i]) for i in (0, 1)])


def materials():
    m = Material("letter")
    at = m.node("SeparateXYZ")
    m.link(m.node("TexCoord").outputs["Object"], at.inputs[0])
    x, y, z = at.outputs
    face = m.ramp(y, [(0.0, (1.0, 0.52, 0.008)), (0.34, (1.0, 0.74, 0.03)), (0.52, (0.48, 0.74, 0.02)), (0.72, (0.10, 0.50, 0.018)), (1.0, (0.02, 0.30, 0.02))])
    c = m.mix(m.math("LESS_THAN", z, DEEP - 0.05), face, (0.80, 0.085, 0.008))
    corridor = m.node("Attribute", attribute_name="corridor").outputs["Fac"]
    c = m.mix(m.math("GREATER_THAN", corridor, 0.5), c, (0.030, 0.008, 0.12))
    m.surface(Base_Color=c, Roughness=0.20, Coat_Weight=0.5, Coat_Roughness=0.08)


def letter(name, x, y, size, turn):
    """the walls, and the seeds in the corridor"""
    width, strokes, r = LETTERS[name]
    lines = [rounded(s, r) for s in strokes]
    pts = np.concatenate(lines)
    h = 0.011
    gx, gy, gz = np.arange(-0.1, width + 0.1, h), np.arange(-0.1, 1.1, h), np.arange(-0.06, DEEP + 0.06, h)
    X, Y = np.meshgrid(gx, gy, indexing="ij")
    d = cKDTree(pts).query(np.column_stack([X.ravel(), Y.ravel()]))[0].reshape(X.shape)[..., None]
    edge = 0.035
    slab = lambda w, lo, hi: (lambda a, b: np.minimum(np.maximum(a, b), 0) + np.hypot(np.maximum(a, 0), np.maximum(b, 0)) - edge)(
        d - w + edge, np.maximum(gz[None, None] - hi + edge, lo - gz[None, None] + edge)
    )
    body, hole = slab(THICK / 2, 0.0, DEEP), d - GAP / 2
    cut = np.maximum(hole, DEEP - 0.13 - gz[None, None])
    V = np.maximum(body, -cut)
    v, f, _, _ = marching_cubes(V.astype(np.float32), 0, spacing=(h,) * 3)
    v = v + (gx[0], gy[0], gz[0])
    o = mesh("letter", v, f[:, ::-1], M["letter"])
    dv = cKDTree(pts).query(v[:, :2])[0]
    o.data.attributes.new("corridor", "FLOAT", "POINT").data.foreach_set("value", ((dv < GAP / 2 + 0.006) & (v[:, 2] < DEEP - 0.02)).astype(np.float32))
    used = []
    for line in lines:
        l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
        n = max(1, round(l[-1] / 0.135))
        for u in np.linspace(0, l[-1], n + 1):
            p = np.array([np.interp(u, l, line[:, i]) for i in (0, 1)])
            if all(np.linalg.norm(p - q) > 0.10 for q in used):
                used.append(p)
                s = bpy.data.objects.new("seed", bpy.data.meshes["seed of a letter"])
                link(s)
                s.location = (*p, DEEP - 0.10)
                s.parent = o
    o.rotation_euler, o.scale, o.location = (math.pi / 2, turn, 0), (size,) * 3, (x, 0, y)


def wide():
    """the letters next to each other on a slight curve. Gives the height of the picture, if its width is 1"""
    x = 0.0
    for i, c in enumerate("GRAZER"):
        t = (i - 2.5) / 2.5
        size = 1.0 + 0.16 * t * t
        letter(c, x, 0.17 * (1 - t * t) - 0.10 * t * t, size, math.radians(-3.2 * t + (1.6 if i % 2 else -1.6)))
        x += LETTERS[c][0] * size + 0.035
    light("AREA", (x / 2 - 5, -6, 7), 900, (1, 0.96, 0.9), 3.0, (x / 2, 0, 0.5))
    light("AREA", (x / 2 + 6, -5, 2), 260, (0.55, 0.7, 1), 3.0, (x / 2, 0, 0.5))
    light("AREA", (x / 2, -5, -4), 260, (1, 0.45, 0.35), 3.0, (x / 2, 0, 0.5))
    camera((x / 2, -11, -1.7), (x / 2, 0, 0.47), 31, across=True)
    return 0.30


def tall():
    """one letter below the other, they lean to the left and to the right in turn"""
    step = 1.005
    for i, c in enumerate("GRAZER"):
        a, w = math.radians(3.6 if i % 2 else -3.6), LETTERS[c][0]
        letter(c, -w / 2 * math.cos(a) - 0.5 * math.sin(a) + (0.03 if i % 2 else -0.03), -step * i, 1.0, a)
    middle = -2.5 * step + 0.5
    for (x, y, z), energy, color in (((-5, -6, 6.5), 900, (1, 0.96, 0.9)), ((6, -5, 1.5), 260, (0.55, 0.7, 1)), ((0, -5, -4.5), 260, (1, 0.45, 0.35))):
        light("AREA", (5 * x, 5 * y, 5 * z + middle), 25 * energy, color, 15.0, (0, 0, middle))  # far away, so that all letters get the same light
    camera((0, -40, middle - 7.6), (0, 0, middle), 1.62, across=True)
    return 5.43


def outlined(im, dot):
    """a dark line around the letters, and a soft shadow. dot: how many pixels are one in a small version"""
    edge = round(70 * dot)
    im = cv2.copyMakeBorder(im, edge, edge, edge, edge, cv2.BORDER_CONSTANT).astype(np.float32) / 255
    grown = lambda r: cv2.GaussianBlur(cv2.dilate(im[..., 3], cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))), (0, 0), 1.0)
    line = grown(round(11 * dot))
    shadow = np.roll(cv2.GaussianBlur(grown(round(13 * dot)), (0, 0), 16 * dot), round(12 * dot), 0) * 0.55
    out, alpha = np.zeros_like(im[..., :3]), np.zeros_like(line)
    for color, a in (((0.05, 0.0, 0.03), shadow), ((0.17, 0.02, 0.09), line), (im[..., :3], im[..., 3])):
        out = np.array(color, np.float32) * a[..., None] + out * (1 - a[..., None])
        alpha = a + alpha * (1 - a)
    return np.dstack([out / np.maximum(alpha, 1e-4)[..., None], alpha])


def main(shape="wide", width=None, samples=16):
    layout, size, small = {"wide": (wide, 2000, 2100), "tall": (tall, 400, 390)}[shape]
    width = int(width or size)
    reset((0.5, 0.55, 0.9), 0.5)
    materials()
    bead = Clay().ball((0, 0, 0), 0.047).mesh("seed of a letter", plain("seed of a letter", (1.0, 0.62, 0.03), 0.12, 0.8), 0.006, ((-0.08,) * 3, (0.08,) * 3))
    bead.hide_render = True
    height = round(width * layout())
    transparent(bpy.context.scene)
    path = OUT / f"logo-{shape}.png"
    render(path, width, height, int(samples))
    cv2.imwrite(str(path), (outlined(cv2.imread(str(path), -1), width / small).clip(0, 1) * 255 + 0.5).astype(np.uint8))


if __name__ == "__main__":
    a = sys.argv[1:]
    main(*(a if a[:1] == ["tall"] else ["wide", *a]))
