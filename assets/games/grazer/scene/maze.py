"""The maze on the cover. It is a small one, made of the same pieces as the one in the game, with the nest of the beetles in the
middle and one row of seeds in every corridor.

A cell is a place where corridors meet, (0, 0) is at the upper left of the drawing. In the scene the left of the drawing is +y and
its top is +x, so that somebody who walks to the right looks to -y.
"""

import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
from skimage.measure import marching_cubes
from clay import melted
from kit import M, Material, mesh

DRAWING = """
+---+---+---+---+---+---+---+---+
|           |                   |
+   +---+   +   +---+---+   +   +
|   |               |       |   |
+   +   +---+   +---+   +---+   +
|       |           |           |
+---+   +---+---+---+   +---+   +
|                       |       |
+   +---+---+   +---+---+   +---+
|                               |
+   +   +---+---+---+   +   +---+
|   |               |           |
+---+---+---+---+---+---+---+---+
"""
ROWS = DRAWING.strip().split("\n")
WIDE, DEEP = len(ROWS[0]) // 4, len(ROWS) // 2  # cells
NEST = [(2, 2), (3, 2), (4, 2)]

CELL = 4.0  # from one corridor to the next. A third of it is wall, as in the game, and a beetle fits through the rest
WALL, HIGH = 1.30, 0.66
SQUARE = CELL / 15  # three of them fit between both rims of a wall, and the one in the middle sits on its middle line
YELLOW, ORANGE, RED = (1.0, 0.50, 0.012), (0.92, 0.16, 0.006), (0.60, 0.022, 0.010)


def spot(i, j):
    """where a cell is in the scene"""
    return -j * CELL, -i * CELL


def is_open(a, b):
    """is there a corridor from this cell to the next one, to the right of it or below it?"""
    (i, j), (k, l) = a, b
    return (ROWS[2 * j + 1][4 * i + 4] if k > i else ROWS[2 * j + 2][4 * i + 2]) == " "


def neighbors():
    return [((i, j), (i + a, j + b)) for i in range(WIDE) for j in range(DEEP) for a, b in ((1, 0), (0, 1)) if i + a < WIDE and j + b < DEEP]


def ways():
    """pairs of cells with a corridor between them"""
    return [p for p in neighbors() if is_open(*p)]


def lines():
    """the middle lines of all walls, [(i, j, i, j)]. Their corners are half way between the cells"""
    out = []
    for (i, j), (k, l) in neighbors():
        if not is_open((i, j), (k, l)):
            out.append((i + 0.5, j - 0.5, i + 0.5, j + 0.5) if k > i else (i - 0.5, j + 0.5, i + 0.5, j + 0.5))
    a, b = WIDE - 0.5, DEEP - 0.5
    return out + [(-0.5, -0.5, a, -0.5), (-0.5, b, a, b), (-0.5, -0.5, -0.5, b), (a, -0.5, a, b)]


def outline(size, r=0.32):
    """how far it is to the edge of the next wall, negative inside of it, for a grid of points. r: round corners"""
    W = np.array([(*spot(a, b), *spot(c, d)) for a, b, c, d in lines()])
    p = W.reshape(-1, 2)
    step = size / 4  # finer than the skin, or the corners get wavy
    x, y = (np.arange(p[:, i].min() - 1.2, p[:, i].max() + 1.2, step) for i in (0, 1))
    inside = np.zeros((len(x), len(y)), bool)
    for x0, y0, x1, y1 in W:
        a = slice(*np.searchsorted(x, (min(x0, x1) - WALL / 2, max(x0, x1) + WALL / 2)))
        b = slice(*np.searchsorted(y, (min(y0, y1) - WALL / 2, max(y0, y1) + WALL / 2)))
        inside[a, b] = True
    far = lambda m: (distance_transform_edt(~m) - distance_transform_edt(m) + np.where(m, 0.5, -0.5)) * step
    d = far(far(inside) < r) + r  # first the corners between two walls, then the ends
    d = far(d < -r) - r
    return gaussian_filter(d, 5)[::4, ::4], x[::4], y[::4]


def rounded(a, b, r):
    """both distances must be negative inside. Their common edge is round"""
    a, b = a + r, b + r
    return np.minimum(np.maximum(a, b), 0) + np.hypot(np.maximum(a, 0), np.maximum(b, 0)) - r


def walls(size=0.025):
    """Orange walls with a yellow rim and a red foot. On top they are checkered, like the pixels of the walls in the game. size: how
    fine the skin is"""
    d, x, y = outline(size)
    z = np.arange(-0.3, 0.85, size) + 0.37 * size  # off the round numbers, or some triangles have no area
    D = d[..., None].astype(np.float32) + 0.17 * size
    rim = WALL / 2 - 1.5 * SQUARE
    V = rounded(D, z - HIGH, 0.13)
    V = -melted(-V, rounded(D + rim, HIGH - 0.08 - z, 0.04), 0.06)  # between the rims it is a bit lower
    V = np.maximum(V, 0.035 - np.hypot(D, z - 0.16))  # a groove above the foot
    v, f, _, _ = marching_cubes(V.astype(np.float32), 0, spacing=(size,) * 3)
    deep = -map_coordinates(d, (v[:, 0] / size, v[:, 1] / size), order=1)

    m = Material("wall")
    at = lambda name: m.node("Attribute", attribute_name=name).outputs["Fac"]
    above = lambda a, b: m.math("GREATER_THAN", a, b)
    place = m.node("SeparateXYZ")
    m.link(m.node("TexCoord").outputs["Object"], place.inputs[0])
    even = lambda q: m.math("FLOORED_MODULO", m.math("FLOOR", m.math("DIVIDE", q, SQUARE)), 2)
    odd = m.math("COMPARE", even(place.outputs[0]), even(place.outputs[1]), 0.5)
    height, depth = at("height"), at("depth")
    c = m.mix(above(height, 0.47), m.mix(above(height, 0.16), RED, ORANGE), YELLOW)
    top = m.math("MULTIPLY", above(depth, rim), above(height, 0.50))
    c = m.mix(top, c, m.mix(odd, ORANGE, YELLOW))
    shine = lambda a, b: m.math("ADD", a, m.math("MULTIPLY", top, b - a))  # less on top, so that the squares stay strong
    m.surface(Base_Color=c, Roughness=shine(0.22, 0.45), Coat_Weight=shine(0.4, 0.0), Coat_Roughness=0.1, Specular_IOR_Level=shine(0.5, 0.2))
    o = mesh("walls", v + (x[0], y[0], z[0]), f[:, ::-1], M["wall"])
    for name, values in (("height", v[:, 2] + z[0]), ("depth", deep)):
        o.data.attributes.new(name, "FLOAT", "POINT").data.foreach_set("value", values.astype(np.float32))
    return o


def ground():
    Material("floor").surface(Base_Color=(0.055, 0.020, 0.235), Roughness=0.32, Specular_IOR_Level=0.35)
    return mesh("floor", [(-90, -90, 0), (90, -90, 0), (90, 90, 0), (-90, 90, 0)], [(0, 1, 2, 3)], M["floor"], False)
