"""The chase on the front of the box.

    python3 cover.py [width samples]        2040 pixels and 16 samples without them

writes chase.exr, and paint.py makes cover.jpg out of it.
"""

import math
import sys
import bpy
import numpy as np
import maze
from figures import beetle, chili, rex, seed, spotted_egg
from kit import OUT, camera, light, link, place, render, reset
from maze import spot

SHAPE = 1.06  # the height of the picture, if its width is 1
EAST, NORTH = 0, math.radians(90)  # where somebody walks to, in the drawing of the maze

HERO = (4.2, 4)
BEETLES = (  # kind, cell, direction, and where it is in its walk
    ("hunter", 3.2, 4, EAST, 0.1),
    ("sneak", 4.55, 3, EAST, 0.3),
    ("patrol", 2.62, 2, EAST, 0.6),
    ("rover", 5, 2.1, NORTH, 0.8),
)
CHILI, EGG = (5.05, 4), (3, 3)

VIEW = math.radians(68)  # the corridors run at this angle to our view
RIGHT, AHEAD = np.array((math.cos(VIEW), -math.sin(VIEW))), np.array((math.sin(VIEW), math.cos(VIEW)))
BACK, UP, SIDE, LOOK, ANGLE = 9.1, 9.2, 0.15, 4.75, 45  # the camera is behind him, above him, to the right of him. Where it looks, its angle


def at(a, b, z):
    """a place seen from him: to the right, away from us, up"""
    return (*(spot(*HERO) + RIGHT * a + AHEAD * b), z)


def seeds():
    """one row in every corridor, three from cell to cell, as in the game"""
    there = {tuple(np.round(np.array(a) + (np.array(b) - a) * t / 3, 3)) for a, b in maze.ways() for t in range(4)}
    eaten = lambda i, j: j == HERO[1] and i < HERO[0] + 0.45
    under = lambda i, j: any(abs(i - a) < 0.34 and abs(j - b) < 0.3 for _, a, b, *_ in BEETLES) or any(math.hypot(i - a, j - b) < 0.2 for a, b in (CHILI, EGG))
    cut = lambda i, j: j == 5 and i < 4.5  # in front of the wall at the lower left, where the picture ends
    return [c for c in sorted(there) if c not in maze.NEST and not (c[1] == 2 and 2 < c[0] < 4) and not eaten(*c) and not under(*c) and not cut(*c)]


def build(fine=0.025):
    reset((0.34, 0.34, 0.72), 0.55)
    maze.walls(fine)
    maze.ground()

    def put(e, c, z=0.0, s=1.0, rz=0.0, roll=0.0):
        e.matrix_world = place((*spot(*c), z), s, rz, 0, roll)

    parts, e = rex()
    parts[-1].hide_render = True  # the eye on the other side would be a speck on the edge of his head
    put(e, HERO, s=1.22)
    for kind, i, j, to, step in BEETLES:
        put(beetle(kind, step)[1], (i, j), s=1.16, rz=to)
    put(chili()[1], CHILI, 0.05, 1.45, 1.0, 0.3)
    put(spotted_egg()[1], EGG, 0.05, 1.25, -1.35)
    (one,), _ = seed()
    one.hide_render = True
    for c in seeds():
        put(link(bpy.data.objects.new("seed", one.data)), c, s=1.4)

    light("AREA", at(-6, -4, 12), 2100, (1, 0.94, 0.84), 5.0, at(0, 2, 0.6))
    light("AREA", at(9, 3, 9), 900, (0.45, 0.62, 1), 5.0, at(0, 2, 0.6))
    light("AREA", at(-4, 16, 11), 1900, (1, 0.45, 0.50), 8.0, at(0, 4, 0.8))
    light("AREA", at(3, 24, 12), 4200, (1, 0.55, 0.28), 12.0, at(1, 11, 0))
    camera(at(SIDE, -BACK, UP), at(SIDE, LOOK, 0), ANGLE)


def main(width=2040, samples=16):
    build(0.025 if width > 1000 else 0.05)
    s = bpy.context.scene
    s.render.film_transparent = True
    bpy.context.view_layer.use_pass_z = True  # paint.py needs to know how far everything is
    i = s.render.image_settings
    i.media_type, i.file_format, i.color_depth = "MULTI_LAYER_IMAGE", "OPEN_EXR_MULTILAYER", "16"
    render(OUT / "chase.exr", width, round(width * SHAPE), samples)


if __name__ == "__main__":
    main(*map(int, sys.argv[1:]))
