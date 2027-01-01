"""A finished box to put into a scene, made of the panels that build.js writes. One unit is four inches."""

import bpy
from modelkit import M, Material, link, mesh

WIDTH, DEPTH, HEIGHT = 8 / 4, 1.5 / 4, 9.5 / 4


def printed(name, folder):
    """cardboard with a bit of varnish, and the picture of a panel on it"""
    m = Material(name)
    t = m.node("TexImage")
    t.image = bpy.data.images.load(str(folder / (name + ".png")))
    m.link(m.node("TexCoord").outputs["UV"], t.inputs[0])
    m.surface(
        Base_Color=t.outputs[0],
        Roughness=0.42,
        Coat_Weight=0.28,
        Coat_Roughness=0.16,
        Normal=m.bump(m.noise(m.coord(), 2.2, 4, 0.5), 0.05, 0.02),
    )


def carton(folder, color):
    """front and spine are printed, the rest has this color. (0, 0, 0) is the corner at the bottom between both"""
    w, d, h = WIDTH, DEPTH, HEIGHT
    printed("front", folder)
    printed("spine", folder)
    Material("card").surface(Base_Color=color, Roughness=0.4)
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
