"""The finished box on a table, a bitten key in front of it and somebody on top.

    python3 table.py [width samples]        1840 pixels and 96 samples without them, 5 minutes on two cores

needs front.png and spine.png from build.js and writes table.jpg. One unit is four inches.
"""

import math
import sys
import bpy
from mathutils import Vector
import materials
from beetles import biter
from kit import M, OUT, Material, camera, light, link, mesh, render, reset
from logo import key, metal_and_plastic, word

WIDTH, DEPTH, HEIGHT = 8 / 4, 1.5 / 4, 9.5 / 4


def printed(name):
    """cardboard with a bit of varnish, and the picture of a panel on it"""
    m = Material(name)
    t = m.node("TexImage")
    t.image = bpy.data.images.load(str(OUT / (name + ".png")))
    m.link(m.node("TexCoord").outputs["UV"], t.inputs[0])
    m.surface(
        Base_Color=t.outputs[0],
        Roughness=0.42,
        Coat_Weight=0.28,
        Coat_Roughness=0.16,
        Normal=m.bump(m.noise(m.coord(), 2.2, 4, 0.5), 0.05, 0.02),
    )


def wood():
    m = Material("table")
    grain = m.noise(m.coord(scale=(1, 9, 1)), 1.6, 8, 0.65)
    m.surface(
        Base_Color=m.ramp(grain, [(0.3, (0.018, 0.009, 0.006)), (0.7, (0.075, 0.036, 0.018))]),
        Roughness=m.ramp(grain, [(0.3, (0.22,) * 3), (0.7, (0.42,) * 3)]),
        Coat_Weight=0.6,
        Coat_Roughness=0.12,
        Normal=m.bump(grain, 0.08, 0.01),
    )


def carton():
    """front and spine are printed, the rest is dark"""
    w, d, h = WIDTH, DEPTH, HEIGHT
    Material("card").surface(Base_Color=(0.03, 0.012, 0.02), Roughness=0.4)
    o = link(bpy.data.objects.new("box", None))
    for corners, mat in (
        (((0, 0, 0), (w, 0, 0), (w, 0, h), (0, 0, h)), "front"),
        (((0, d, 0), (0, 0, 0), (0, 0, h), (0, d, h)), "spine"),
        (((0, 0, h), (w, 0, h), (w, d, h), (0, d, h)), "card"),
        (((w, 0, 0), (w, d, 0), (w, d, h), (w, 0, h)), "card"),
        (((w, d, 0), (0, d, 0), (0, d, h), (w, d, h)), "card"),
    ):
        side = mesh(mat, corners, [(0, 1, 2, 3)], M[mat], False)
        uv = side.data.uv_layers.new(name="UVMap")
        for i, c in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))):
            uv.data[i].uv = c
        side.parent = o
    return o


def build():
    s = reset((0.02, 0.014, 0.028))
    materials.build()
    metal_and_plastic()
    printed("front")
    printed("spine")
    wood()
    mesh("table", [(-30, -12, 0), (30, -12, 0), (30, 30, 0), (-30, 30, 0)], [(0, 1, 2, 3)], M["table"])

    o = carton()
    o.rotation_euler, o.location = (0, 0, math.radians(24)), (-0.98, -0.12, 0)
    bpy.context.view_layer.update()
    edge = o.matrix_world @ Vector((0.60, 0.17, HEIGHT))
    biter(edge + Vector((0, 0.02, -0.03)), 0.30, math.radians(16), 0.4, 0.8, 3, tilt=0.18)

    o = key(0, 0, 1.0, 0.72, 0.36, top=False)
    word("CTRL", -0.01, 0.03, 0.70, 0.35, M["ink"], -0.358, 0.012).parent = o
    o.rotation_euler, o.location, o.scale = (math.radians(-78), 0, math.radians(-20)), (0.98, -0.92, 0.06), (0.72,) * 3

    light("AREA", (-3.2, -4.2, 4.6), 330, (1, 0.95, 0.88), 2.2, (0, 0, 1.1))
    light("AREA", (1.2, -5.2, 4.4), 190, (1, 0.94, 0.86), 2.4, (0, 0, 1.1))
    light("AREA", (5.2, 0.6, 2.2), 150, (1, 0.45, 0.15), 1.4, (0.6, 0, 0.8))
    light("AREA", (-3.5, 3.5, 3.2), 260, (0.3, 0.45, 1), 2, (0, 0, 1.4))
    light("AREA", (3, 4, 3.4), 240, (1, 0.3, 0.1), 2, (0, 0.2, 1.4))
    lens = camera((-0.35, -6.9, 2.35), (0.12, 0, 1.335), 28.6).data.dof
    lens.use_dof, lens.focus_distance, lens.aperture_fstop = True, 6.9, 5.6
    s.view_settings.view_transform, s.view_settings.exposure = "Standard", 0.25


def main(width=1840, samples=96):
    build()
    i = bpy.context.scene.render.image_settings
    i.file_format, i.quality = "JPEG", 90
    render(OUT / "table.jpg", width, round(width * 1240 / 1840), samples)


if __name__ == "__main__":
    main(*map(int, sys.argv[1:]))
