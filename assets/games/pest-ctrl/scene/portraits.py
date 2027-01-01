"""The portraits for the field guide on the back, with a transparent background.

python3 portraits.py [names]        biter spitter floater queen, all four without a name
"""

import sys
import bpy
from mathutils import Matrix, Vector
from PIL import Image
import materials
from beetles import biter, floater, spitter
from kit import M, OUT, ball, camera, light, render, reset, transparent
from queen import queen


def build(who):
    reset((0.09, 0.06, 0.10))
    materials.build()
    at, away, angle, size = (0, 0, 1.2), 7, 24, 1  # where the camera looks, from how far, its angle, how big the scene is
    if who == "biter":
        biter((0, 0, 0), 1, 0.32, 0.75, 1.05, 1)
        at = (0.02, 0, 1.2)
    elif who == "spitter":
        spitter((0, 0, 0), 1, 0.5)
        for x, z, r in ((0.45, 1.28, 0.035), (0.6, 1.16, 0.05), (0.72, 1.0, 0.03)):
            ball("venom", (x, -0.95, z), (r * 1.3, r, r), M["slime"], 16)
        at, angle = (-0.03, 0, 1.08), 22
    elif who == "floater":
        floater((0, 0, 1.2), 1, -0.32, -0.12, 0.75, 2)
        at = (0, 0, 1.32)
    else:
        queen(Matrix.Translation((0, 2.6, 0)))
        at, away, angle, size = (0, 1.2, 4.15), 13.2, 30, 3.4
    at = Vector(at)
    big = size > 1
    camera(at + (Vector((0, -away, -1.2)) if big else Vector((0.5, -away, 0))), at, angle)
    for place, energy, color, soft in (
        ((-3, -3.4, 3), 260, (1, 0.93, 0.85), 1.6),
        ((3, 2.5, 1.5), 420, (1, 0.36, 0.12), 1.6),
        ((-3, 2.5, 1), 260, (0.35, 0.45, 1), 1.6),
        ((2.4, -3, -0.6), 60, (1, 0.6, 0.4), 1.5),
    ):
        light("AREA", at + Vector(place) * size, energy * (9 if big else 1), color, (5 if soft == 1.6 else 4) if big else soft, at)


def main(names):
    OUT.mkdir(parents=True, exist_ok=True)
    for who in names or ("biter", "spitter", "floater", "queen"):
        build(who)
        transparent(bpy.context.scene)
        file = OUT / (who + ".png")
        render(file, 760, 760, 48)
        im = Image.open(file)
        im.crop(im.getchannel("A").getbbox()).save(file, optimize=True)


if __name__ == "__main__":
    main(sys.argv[1:])
