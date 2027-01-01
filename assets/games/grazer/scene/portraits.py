"""Everybody alone on a transparent background, with a soft shadow, for the back and the spine.

    python3 portraits.py [name ...]        all of them without a name
"""

import math
import sys
import bpy
import cv2
import numpy as np
from figures import beetle, chili, rex, seed, spotted_egg
from kit import M, OUT, Material, camera, group, light, mesh, place, render, reset, transparent

# who, how it is turned, how wide the picture is in the scene and in pixels, its height in pixels, how high its middle is, and how
# steep we look down
LIST = dict(
    grazer=(rex, 1.02, 3.9, 1400, 1000, 1.02, 20),
    hunter=(lambda: beetle("hunter", 0.1), 0.72, 2.95, 900, 620, 0.34, 33),
    sneak=(lambda: beetle("sneak", 0.3), 0.72, 2.95, 900, 620, 0.34, 33),
    patrol=(lambda: beetle("patrol", 0.6), 0.72, 2.95, 900, 620, 0.34, 33),
    rover=(lambda: beetle("rover", 0.8), 2.42, 2.95, 900, 620, 0.34, 33),  # he walks away
    chili=(lambda: leaning(chili()), 0.5, 1.50, 600, 600, 0.52, 12),
    egg=(spotted_egg, 0.35, 1.15, 600, 600, 0.37, 12),
    seed=(lambda: seed(0.006), 0.0, 0.52, 420, 420, 0.13, 12),
)


def leaning(made):
    parts, e = made
    e.rotation_euler, e.location = (0, 0.30, 0), (-0.16, 0, 0.03)
    return parts, group("leaning", [e])


def soften(path):
    """the shadow gets weaker to the sides, so that it does not end at the edge of the picture"""
    im = cv2.imread(str(path), -1).astype(np.float32)
    h, w = im.shape[:2]
    y, x = np.mgrid[0:h, 0:w]
    far = np.clip((np.hypot((x / w - 0.5) * 2, (y / h - 0.5) * 2) - 0.30) / 0.66, 0, 1)
    shadow = (im[..., :3].max(2) < 10) & (im[..., 3] < 250)
    im[..., 3] *= np.where(shadow, 1 - far * far * (3 - 2 * far), 1)
    cv2.imwrite(str(path), (im + 0.5).astype(np.uint8))


def main(names):
    for name in names or LIST:
        make, turn, wide, width, height, middle, steep = LIST[name]
        reset((0.62, 0.64, 0.90), 0.48)
        _, e = make()
        e.matrix_world = place((0, 0, 0), 1, turn)
        Material("paper").surface(Base_Color=(0.9, 0.8, 0.62), Roughness=1.0)
        f = mesh("paper", [(-30, -30, 0), (30, -30, 0), (30, 30, 0), (-30, 30, 0)], [(0, 1, 2, 3)], M["paper"], False)
        f.is_shadow_catcher = True
        k = wide / 3.1
        light("AREA", (-3.2 * k, -3.4 * k, 6 * k), 400 * k * k, (1, 0.95, 0.88), 2.6 * k, (0, 0, middle))
        light("AREA", (4.5 * k, 1 * k, 4 * k), 170 * k * k, (0.60, 0.70, 1), 3 * k, (0, 0, middle))
        light("AREA", (-1 * k, 6 * k, 4 * k), 200 * k * k, (1, 0.62, 0.55), 4 * k, (0, 0, middle))
        d, tilt = 14 * k, math.radians(steep)
        camera((0, -d * math.cos(tilt), middle + d * math.sin(tilt)), (0, 0, middle), math.degrees(2 * math.atan(wide / 2 / d)), across=True)
        transparent(bpy.context.scene)
        render(OUT / f"{name}.png", width, height, 40)
        soften(OUT / f"{name}.png")


if __name__ == "__main__":
    main(sys.argv[1:])
