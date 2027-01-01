"""The finished box on a table, and the whole chase around it.

    python3 table.py [width samples]        1840 pixels and 48 samples without them

needs front.png and spine.png from build.js and writes table.jpg. One unit is four inches.
"""

import math
import sys
import bpy
from mathutils import Vector
from figures import beetle, chili, rex, seed
from kit import M, OUT, Material, camera, light, link, mesh, place, render, reset
from carton import HEIGHT, carton


def wood():
    m = Material("table")
    grain = m.noise(m.coord(scale=(1, 11, 1)), 1.3, 8, 0.62)
    m.surface(
        Base_Color=m.ramp(grain, [(0.28, (0.30, 0.125, 0.040)), (0.72, (0.52, 0.255, 0.095))]),
        Roughness=m.ramp(grain, [(0.3, (0.26,) * 3), (0.7, (0.40,) * 3)]),
        Coat_Weight=0.5,
        Coat_Roughness=0.15,
        Normal=m.bump(grain, 0.06, 0.01),
    )


def build():
    s = reset((1.0, 0.82, 0.60), 0.16)
    wood()
    mesh("table", [(-30, -12, 0), (30, -12, 0), (30, 5, 0), (-30, 5, 0)], [(0, 1, 2, 3)], M["table"])
    Material("wall").surface(Base_Color=(0.80, 0.42, 0.075), Roughness=0.9)
    mesh("wall", [(-30, 5, -3), (30, 5, -3), (30, 5, 20), (-30, 5, 20)], [(0, 1, 2, 3)], M["wall"], False)

    o = carton(OUT, (0.19, 0.16, 0.025))
    o.rotation_euler, o.location = (0, 0, math.radians(24)), (-0.98, -0.12, 0)
    bpy.context.view_layer.update()
    top = o.matrix_world @ Vector((1.28, 0.19, HEIGHT))

    def toy(made, x, y, size, turn, z=0.0):
        made[1].matrix_world = place((x, y, z), size, math.radians(turn))

    toy(beetle("rover", 0.3), top.x, top.y, 0.235, 24 + 62, top.z)
    toy(beetle("hunter", 0.1), -1.40, -1.02, 0.33, 78)
    toy(rex(), -0.24, -1.26, 0.32, 78)
    (one,), _ = seed(0.006)
    one.hide_render = True
    for i in range(5):
        e = link(bpy.data.objects.new("seed", one.data))
        e.matrix_world = place((0.52 + 0.25 * i, -1.13 + 0.053 * i, 0), 0.50, 0)
    _, e = chili()
    e.matrix_world = place((1.46, -0.62, 0.137), 0.50, math.radians(35), math.radians(-97), 0)  # it lies on its belly

    light("AREA", (-3.4, -4.4, 5.6), 480, (1, 0.95, 0.88), 1.1, (0, 0, 0.9))
    light("AREA", (2.6, -5.6, 4.0), 110, (1, 0.93, 0.84), 2.6, (0, 0, 1.0))
    light("AREA", (4.8, 1.5, 3.2), 120, (1, 0.72, 0.45), 2.0, (0.6, 0, 0.8))
    light("AREA", (0, 2.2, 5.6), 190, (1, 0.82, 0.55), 3.0, (0, 5, 1.6))
    lens = camera((-0.35, -7.0, 2.25), (0.10, 0, 1.11), 27.2).data.dof
    lens.use_dof, lens.focus_distance, lens.aperture_fstop = True, 6.8, 5.6
    s.view_settings.view_transform, s.view_settings.exposure = "Standard", 0.0


def main(width=1840, samples=48):
    build()
    i = bpy.context.scene.render.image_settings
    i.file_format, i.quality = "JPEG", 90
    render(OUT / "table.jpg", width, round(width * 1240 / 1840), samples)


if __name__ == "__main__":
    main(*map(int, sys.argv[1:]))
