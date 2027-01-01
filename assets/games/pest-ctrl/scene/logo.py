"""The lettering. PEST is cut from metal, CTRL is a key that something has bitten.

python3 logo.py            logo-wide.png: with the one who did it, for the front
python3 logo.py tall       logo-tall.png: without him and turned to the side, for the spine

With a 2 at the end they get twice as large, for a print that people look at from near.
"""

import math
import sys
import bpy
import cv2
import numpy as np
from mathutils import Vector
import materials
from beetles import biter
from kit import FONTS, M, OUT, Material, ball, camera, light, link, mesh, render, reset, transparent

# the letters as polygons on a grid of 12 units: how wide, the outline, the hole
LETTERS = dict(
    P=(
        9.2,
        [
            [(0, 12), (6.5, 12), (9.2, 9.7), (9.2, 6.3), (6.7, 4.0), (3.6, 4.0), (3.6, 1.5), (1.2, -1.9), (0, 0.6)],
            [(3.6, 9.4), (5.2, 9.4), (5.8, 8.8), (5.8, 7.2), (5.2, 6.6), (3.6, 6.6)],
        ],
    ),
    E=(
        9.0,
        [
            [
                (0, 12),
                (8.3, 12),
                (9.6, 8.7),
                (6.6, 9.3),
                (3.6, 9.3),
                (3.6, 7.5),
                (6.4, 7.5),
                (7.6, 4.7),
                (5.6, 5.0),
                (3.6, 5.0),
                (3.6, 2.7),
                (7.9, 2.7),
                (9.9, -1.1),
                (6.9, 0),
                (0, 0),
            ]
        ],
    ),
    S=(
        9.2,
        [
            [
                (9.4, 12),
                (2.3, 12),
                (0, 9.8),
                (0, 6.8),
                (2.1, 4.9),
                (5.7, 4.9),
                (5.7, 2.7),
                (3.0, 2.7),
                (-0.9, 4.0),
                (0.4, 0),
                (7.0, 0),
                (9.3, 2.1),
                (9.3, 5.6),
                (7.3, 7.5),
                (3.5, 7.5),
                (3.5, 9.3),
                (5.9, 9.3),
                (10.0, 8.4),
            ]
        ],
    ),
    T=(
        9.4,
        [
            [
                (0.6, 12),
                (10.6, 12),
                (11.9, 7.3),
                (8.8, 9.2),
                (6.7, 9.2),
                (6.7, 2.0),
                (4.9, -2.4),
                (3.1, 1.4),
                (3.1, 9.2),
                (1.7, 9.2),
                (-0.2, 7.5),
            ]
        ],
    ),
)


def metal_and_plastic():
    """materials of the lettering"""
    m = Material("letter")  # red at the bottom, yellow at the top, scratched
    at = m.node("SeparateXYZ")
    m.link(m.node("NewGeometry").outputs["Position"], at.inputs[0])
    v = m.coord()
    w = m.noise(v, 2.2, 7, 0.65)
    height = m.math("ADD", m.math("DIVIDE", at.outputs[2], 1.2), m.math("MULTIPLY", m.math("SUBTRACT", w, 0.5), 0.16))
    col = m.ramp(
        height, [(0, (0.5, 0.02, 0.004)), (0.25, (0.95, 0.13, 0.008)), (0.55, (1, 0.46, 0.02)), (0.8, (1, 0.8, 0.12)), (1, (1, 0.97, 0.6))]
    )
    scratches = m.noise(m.coord(scale=(1, 1, 0.2)), 9, 8, 0.75)
    m.surface(
        Base_Color=m.mix(m.ramp(scratches, [(0.6, (0, 0, 0)), (0.7, (0.6, 0.6, 0.6))]), col, (0.12, 0.03, 0.01)),
        Metallic=0.72,
        Roughness=0.24,
        Coat_Weight=0.8,
        Coat_Roughness=0.06,
        Normal=m.bump(m.noise(v, 7, 7, 0.65), 0.16, 0.03),
    )
    m = Material("back of a letter")
    m.surface(Base_Color=(0.05, 0.004, 0.006), Roughness=0.4, Metallic=0.5, Coat_Weight=0.5)
    for name, a, b, rough in (
        ("top of a key", (0.78, 0.74, 0.62), (0.93, 0.9, 0.8), 0.36),
        ("side of a key", (0.42, 0.38, 0.3), (0.6, 0.56, 0.46), 0.5),
    ):
        m = Material(name)
        v = m.coord()
        w = m.noise(v, 2.5, 7, 0.65)
        m.surface(
            Base_Color=m.ramp(w, [(0.35, a), (0.65, b)]),
            Roughness=rough,
            Coat_Weight=0.25,
            Coat_Roughness=0.2,
            Subsurface_Weight=0.08,
            Subsurface_Radius=(0.05, 0.04, 0.02),
            Normal=m.bump(m.noise(v, 90, 3, 0.5), 0.05, 0.003),
        )
    Material("ink").surface(Base_Color=(0.012, 0.01, 0.012), Roughness=0.45)


def letter(polygons, x, size, y, mat, depth, bevel, wider):
    """a slab in the shape of a letter with its left edge at x"""
    c = bpy.data.curves.new("letter", "CURVE")
    c.dimensions, c.fill_mode = "2D", "BOTH"
    c.extrude, c.bevel_depth, c.bevel_resolution, c.offset = depth, bevel, 2, wider
    for p in polygons:
        line = c.splines.new("POLY")
        line.points.add(len(p) - 1)
        line.use_cyclic_u = True
        for q, (a, b) in zip(line.points, p):
            q.co = (x + a * size, b * size, 0, 1)
    c.materials.append(mat)
    o = link(bpy.data.objects.new("letter", c))
    o.rotation_euler, o.location = (math.pi / 2, 0, 0), (0, y, 0)
    return o


def word(t, x, z, w, h, mat, y, depth):
    """a word as large as w by h, its middle at x, z"""
    c = bpy.data.curves.new("word", "FONT")
    c.body, c.align_x, c.extrude = t, "CENTER", depth
    c.font = bpy.data.fonts.load(str(FONTS / "saira-condensed-900.woff2"))
    c.materials.append(mat)
    o = link(bpy.data.objects.new("word", c))
    bpy.context.view_layer.update()
    o.rotation_euler, o.scale = (math.pi / 2, 0, 0), (w / o.dimensions.x, h / o.dimensions.y, 1)
    bpy.context.view_layer.update()
    corners = [o.matrix_world @ Vector(q) for q in o.bound_box]
    middle = lambda v: (min(v) + max(v)) / 2
    o.location = (x - middle([q.x for q in corners]), y, z - middle([q.z for q in corners]))
    return o


def key(x, z, w, h, depth=0.62, top=True):
    """A keycap with a wide foot and a hollow top. Somebody has bitten off a corner at the right: at the top, or at the bottom"""
    n = 64
    profile = [
        (1.0, 0, 0),
        (1.0, 0.06, 0),
        (0.975, 0.32, 0.01),
        (0.93, 0.52, 0.04),
        (0.905, 0.62, 0.065),
        (0.87, 0.655, 0.075),
        (0.78, 0.635, 0.08),
        (0.5, 0.60, 0.08),
        (0, 0.59, 0.08),
    ]
    V, F, sides = [], [], []
    for size, height, up in profile:
        a, b = (max(v / 2 - (1 - size) * min(w, h) * 0.9, 0.001) if size else 0.001 for v in (w, h))
        for i in range(n):
            t = 2 * math.pi * (i + 0.5) / n
            c, s = math.cos(t), math.sin(t)
            V.append(
                (x + a * math.copysign(abs(c) ** 0.3, c), -height * depth / 0.62, z + b * math.copysign(abs(s) ** 0.3, s) + up * h * 0.35)
            )
    for j in range(len(profile) - 1):
        for i in range(n):
            F.append((j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i))
            sides.append(1 if j < 3 else 0)
    F += [tuple(range(n))[::-1], tuple((len(profile) - 1) * n + i for i in range(n))]
    o = mesh("key", V, F, M["top of a key"])
    o.data.materials.append(M["side of a key"])
    o.data.polygons.foreach_set("material_index", sides + [1, 0])
    for a, b, r in ((0.5, 0.52, 0.17), (0.445, 0.60, 0.13), (0.55, 0.36, 0.12), (0.38, 0.63, 0.09)):  # a bite is four balls
        bite = ball("bite", (x + a * w, -0.35, z + b * h * (1 if top else -1)), (r * h * 1.25, 1.5, r * h * 1.25), M["side of a key"], 40)
        bite.hide_render = True
        bite.parent = o
        m = o.modifiers.new("bite", "BOOLEAN")
        m.operation, m.object, m.solver = "DIFFERENCE", bite, "EXACT"
    m = o.modifiers.new("edges", "EDGE_SPLIT")
    m.split_angle = math.radians(40)
    return o


def build(beetle):
    reset((0.10, 0.06, 0.08))
    materials.build()
    metal_and_plastic()
    x = 0
    for c, gap in (("P", 0.6), ("E", 0.95), ("S", 1.15), ("T", 0)):
        width, polygons = LETTERS[c]
        letter(polygons, x, 0.1, 0, M["letter"], 0.10, 0.045, -0.02)
        letter(polygons, x, 0.1, 0.24, M["back of a letter"], 0.16, 0.02, 0.03)
        x += (width + gap) * 0.1
    x += 0.33
    key(x + 0.99, 0.54, 1.98, 1.4)
    word("CTRL", x + 0.95, 0.60, 1.42, 0.70, M["ink"], -0.625, 0.03)
    if beetle:
        claws = {
            -1: ((x + 1.41, 0.35, 1.1), (x + 1.35, 0.02, 1.3), (0.05, -0.95, -0.32)),
            1: ((x + 2.34, 0.1, 0.75), (x + 2.15, -0.25, 0.42), (-0.9, -0.4, -0.05)),
        }
        biter((x + 1.86, 0.42, -0.52), 0.98, -0.12, 0.3, 0.4, 5, tilt=0.12, roll=0.1, arms=claws)
    light("AREA", (1, -5, 6), 560, (1, 0.95, 0.88), 4, (2, 0, 0.5))
    light("AREA", (2, -7, 1.5), 160, (1, 0.95, 0.9), 3, (3, 0, 0.5))
    light("AREA", (-4, -3, -1.5), 160, (1, 0.35, 0.1), 3, (1.5, 0, 0.5))
    light("AREA", (7, -3, 1), 190, (0.35, 0.6, 1), 3, (3, 0, 0.5))
    light("AREA", (2, 3, 4), 260, (1, 0.5, 0.2), 4, (2, 0, 0.6))
    d = 3.6 / math.tan(math.radians(8))
    camera((3.32, -d * math.cos(0.1), 0.62 + d * math.sin(0.1)), (3.32, 0, 0.62), 16, across=True)


def outlined(im, width, spread):
    """a dark line around it, and behind that a glow. Everything else is cut off"""
    edge = 5 * spread
    im = cv2.copyMakeBorder(im, edge, edge, edge, edge, cv2.BORDER_CONSTANT).astype(np.float32) / 255
    shape = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * width + 1, 2 * width + 1))
    line = cv2.GaussianBlur(cv2.dilate(im[..., 3], shape), (0, 0), 1.2)
    glow = cv2.GaussianBlur(line, (0, 0), spread) * 0.78
    color, alpha = np.zeros_like(im[..., :3]), np.zeros_like(line)
    for c, a in (((10, 70, 255), glow), ((8, 3, 10), line), (im[..., :3] * 255, im[..., 3])):  # blue, green, red
        a = a[..., None]
        color = np.array(c, np.float32) * a + color * (1 - a)
        alpha = a[..., 0] + alpha * (1 - a[..., 0])
    out = np.dstack([color / np.maximum(alpha, 1e-6)[..., None], alpha * 255]).round().clip(0, 255).astype(np.uint8)
    y, x = np.where(alpha > 3 / 255)  # nobody sees less than that
    return out[y.min() : y.max() + 1, x.min() : x.max() + 1]


def main(tall, size):
    OUT.mkdir(parents=True, exist_ok=True)
    build(not tall)
    transparent(bpy.context.scene)
    w, h, line, glow = (size * v for v in ((1800, 690, 9, 30) if tall else (2400, 920, 11, 46)))
    render(OUT / "logo.png", w, h, 24)
    im = outlined(cv2.imread(str(OUT / "logo.png"), cv2.IMREAD_UNCHANGED), line, glow)
    if tall:
        cv2.imwrite(str(OUT / "logo-tall.png"), cv2.rotate(im, cv2.ROTATE_90_CLOCKWISE))
    else:
        im = cv2.resize(im, (2100 * size, im.shape[0] * 2100 * size // im.shape[1]), interpolation=cv2.INTER_AREA)
        cv2.imwrite(str(OUT / "logo-wide.png"), im)


if __name__ == "__main__":
    main("tall" in sys.argv, 2 if sys.argv[-1] == "2" else 1)
