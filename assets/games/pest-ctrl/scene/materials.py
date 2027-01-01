"""All materials. build() makes them, afterwards they are in M by name."""

import bpy
from PIL import Image, ImageDraw, ImageFont
from kit import FONTS, OUT, Material


def build():
    shells()
    soft_parts()
    eyes()
    glowing()
    wings()
    cloth()
    metal()
    hall()
    small_things()


def shell(name, dark, mid, light, film=(260, 520), pit=26):
    """An insect's back: a lacquer over pits and grain, with a thin film on top that shimmers in other colors at the edges"""
    m = Material(name)
    v = m.coord()
    f = m.noise(v, 1.7, 7, 0.6)
    col = m.ramp(f, [(0.28, dark), (0.52, mid), (0.74, light)])
    fw = m.node("LayerWeight")
    fw.inputs[0].default_value = 0.35
    col = m.mix(fw.outputs["Facing"], col, tuple(c * 0.25 for c in dark))
    p = m.cells(v, pit, "DISTANCE_TO_EDGE")
    pp = m.ramp(p, [(0, (0, 0, 0)), (0.09, (1, 1, 1))])
    g = m.noise(v, 9, 5, 0.6)
    b = m.bump(pp, 0.22, 0.02, m.bump(g, 0.35, 0.05))
    fl = m.math("ADD", m.math("MULTIPLY", f, film[1] - film[0]), film[0])
    m.surface(
        Base_Color=col,
        Roughness=0.3,
        Coat_Weight=1.0,
        Coat_Roughness=0.07,
        Coat_IOR=1.6,
        Thin_Film_Thickness=fl,
        Thin_Film_IOR=1.45,
        Normal=b,
        Metallic=0.25,
    )


def shells():
    shell("wine", (0.05, 0.001, 0.008), (0.3, 0.008, 0.03), (0.62, 0.03, 0.05))
    shell("wine2", (0.07, 0.002, 0.01), (0.42, 0.02, 0.035), (0.8, 0.1, 0.05), pit=40)
    shell("teal", (0.0, 0.025, 0.025), (0.0, 0.17, 0.13), (0.05, 0.42, 0.25), (300, 620))
    shell("orange", (0.12, 0.015, 0.0), (0.55, 0.1, 0.01), (0.9, 0.3, 0.03), pit=34)
    shell("red", (0.16, 0.01, 0.0), (0.62, 0.055, 0.008), (0.95, 0.24, 0.02))
    shell("violet", (0.03, 0.0, 0.05), (0.24, 0.02, 0.36), (0.55, 0.1, 0.6))


def soft_parts():
    """bellies, eggs, teeth, the inside of a tusk"""
    m = Material("peach")
    v = m.coord()
    s = m.node("SeparateXYZ")
    m.link(v, s.inputs[0])
    k = m.math("FRACT", m.math("MULTIPLY", s.outputs[2], 7.5))
    m.surface(
        Base_Color=m.mix(
            0.6,
            m.ramp(k, [(0, (0.3, 0.05, 0.01)), (0.2, (0.95, 0.42, 0.12)), (0.6, (1, 0.62, 0.3)), (1, (0.55, 0.13, 0.02))]),
            m.ramp(m.noise(v, 6, 6, 0.6), [(0.3, (0.4, 0.3, 0.25)), (0.65, (1, 1, 1))]),
            "MULTIPLY",
        ),
        Roughness=0.28,
        Coat_Weight=0.9,
        Coat_Roughness=0.1,
        Normal=m.bump(k, 0.5, -0.02, m.bump(m.noise(v, 30, 5, 0.6), 0.2, 0.01)),
    )

    m = Material("egg")
    v = m.coord()
    lw = m.node("LayerWeight")
    lw.inputs[0].default_value = 0.42
    k = m.ramp(m.noise(v, 4.2, 2, 0.4), [(0.42, (1, 1, 1)), (0.56, (0.12, 0.05, 0.02))])
    col = m.ramp(
        lw.outputs["Facing"], [(0, (1, 0.5, 0.05)), (0.26, (1, 0.27, 0.012)), (0.58, (0.55, 0.04, 0.002)), (0.9, (0.07, 0.003, 0.0))]
    )
    m.surface(
        Base_Color=(0.3, 0.04, 0.004),
        Roughness=0.2,
        Coat_Weight=0.7,
        Coat_Roughness=0.06,
        Emission_Color=m.mix(0.8, col, k, "MULTIPLY"),
        Emission_Strength=1.5,
        Normal=m.bump(m.noise(v, 12, 4, 0.6), 0.2, 0.02),
    )

    for name, cols, strength in (
        ("sac", [(0, (0.75, 1, 0.12)), (0.35, (0.3, 0.85, 0.02)), (0.7, (0.05, 0.3, 0.0)), (1, (0.01, 0.05, 0.0))], 1.5),
        ("ember", [(0, (1, 0.62, 0.08)), (0.35, (1, 0.28, 0.01)), (0.7, (0.5, 0.04, 0.0)), (1, (0.08, 0.004, 0.0))], 1.6),
    ):
        m = Material(name)
        v = m.coord()
        lw = m.node("LayerWeight")
        lw.inputs[0].default_value = 0.42
        k = m.ramp(m.noise(v, 5, 4, 0.6), [(0.35, (0.35, 0.3, 0.3)), (0.6, (1, 1, 1))])
        m.surface(
            Base_Color=(0.3, 0.2, 0.02),
            Roughness=0.2,
            Coat_Weight=1.0,
            Coat_Roughness=0.06,
            Emission_Color=m.mix(0.8, m.ramp(lw.outputs["Facing"], cols), k, "MULTIPLY"),
            Emission_Strength=strength,
        )

    m = Material("bone")
    v = m.coord()
    g = m.noise(v, 2.4, 8, 0.65)
    m.surface(
        Base_Color=m.ramp(g, [(0.25, (0.33, 0.17, 0.07)), (0.5, (0.78, 0.62, 0.38)), (0.75, (0.97, 0.9, 0.7))]),
        Roughness=0.32,
        Coat_Weight=0.5,
        Coat_Roughness=0.15,
        Subsurface_Weight=0.15,
        Subsurface_Radius=(0.3, 0.15, 0.06),
        Normal=m.bump(m.noise(v, 22, 5, 0.7), 0.3, 0.02),
    )

    m = Material("marrow")
    v = m.coord()
    g = m.noise(v, 34, 6, 0.7)
    m.surface(
        Base_Color=m.ramp(g, [(0.3, (0.09, 0.012, 0.006)), (0.55, (0.42, 0.09, 0.03)), (0.8, (0.8, 0.38, 0.16))]),
        Roughness=0.5,
        Normal=m.bump(m.noise(v, 60, 5, 0.7), 0.6, 0.01),
    )

    m = Material("crack")
    m.surface(Base_Color=(0.035, 0.012, 0.006), Roughness=0.8)

    m = Material("slime")
    v = m.coord()
    lw = m.node("LayerWeight")
    lw.inputs[0].default_value = 0.4
    m.surface(
        Base_Color=(0.16, 0.42, 0.01),
        Roughness=0.08,
        Coat_Weight=1.0,
        Coat_Roughness=0.02,
        Emission_Color=m.ramp(lw.outputs["Facing"], [(0, (0.45, 1, 0.05)), (0.6, (0.1, 0.4, 0.0)), (1, (0.01, 0.06, 0.0))]),
        Emission_Strength=0.9,
    )


def eyes():
    """for a sphere of radius 1 that looks along -Y: a slit, and an iris with fibers"""
    for name, inner, outer, rim in (
        ("green eye", (0.75, 1.0, 0.2), (0.02, 0.55, 0.06), (0.0, 0.03, 0.0)),
        ("yellow eye", (1.0, 0.95, 0.25), (1.0, 0.4, 0.0), (0.12, 0.02, 0.0)),
        ("red eye", (1.0, 0.6, 0.2), (1.0, 0.03, 0.02), (0.15, 0.0, 0.0)),
    ):
        m = Material(name)
        c = m.node("TexCoord")
        s = m.node("SeparateXYZ")
        m.link(c.outputs["Object"], s.inputs[0])
        x, y, z = s.outputs
        r = m.math("SQRT", m.math("ADD", m.math("MULTIPLY", x, x), m.math("MULTIPLY", z, z)))
        fib = m.noise(m.coord(scale=(9, 9, 3)), 2.2, 6, 0.7)
        r2 = m.math("ADD", r, m.math("MULTIPLY", m.math("SUBTRACT", fib, 0.5), 0.28))
        col = m.ramp(r2, [(0.0, inner), (0.34, inner), (0.62, outer), (0.86, rim), (1, (0, 0, 0))])
        half = m.math(
            "MULTIPLY", m.math("SQRT", m.math("MAXIMUM", m.math("SUBTRACT", 1, m.math("POWER", m.math("DIVIDE", z, 0.74), 2)), 0)), 0.17
        )
        pup = m.math("GREATER_THAN", m.math("ABSOLUTE", x), half)
        pup = m.math("MAXIMUM", pup, m.math("GREATER_THAN", y, 0))
        m.surface(
            Base_Color=(0.01, 0.01, 0.01),
            Roughness=0.1,
            Coat_Weight=1.0,
            Coat_Roughness=0.03,
            Emission_Color=m.mix(pup, (0, 0, 0), col),
            Emission_Strength=3.2 if name == "green eye" else 2.4,
        )


def glowing():
    """fire, plasma and lamps. The flames themselves are painted later, see effects.py"""
    for name, color, strength in (
        ("fire", (1, 0.8, 0.35), 30),
        ("plasma", (0.75, 0.92, 1), 60),
        ("cyan", (0.08, 0.62, 1), 3.2),
        ("bright cyan", (0.05, 0.5, 1), 4.5),
        ("lamp", (1, 0.86, 0.62), 9),
        ("venom", (0.45, 1, 0.05), 6),
        ("mouth", (1, 0.13, 0.008), 1.5),
        ("throat", (1, 0.5, 0.1), 7),
    ):
        m = Material(name)
        e = m.node("Emission")
        e.inputs[0].default_value = (*color, 1)
        e.inputs[1].default_value = strength
        m.link(e.outputs[0], m.out.inputs[0])


def wings():
    """thin skin with veins: light comes through"""
    for name, a, b, vein in (
        ("orange wing", (1.0, 0.5, 0.13), (0.85, 0.2, 0.03), (0.18, 0.03, 0.01)),
        ("blue wing", (0.2, 0.55, 0.95), (0.1, 0.22, 0.6), (0.02, 0.04, 0.14)),
    ):
        m = Material(name)
        v = m.coord(scale=(1, 1, 0.55))
        w = m.noise(v, 1.3, 4, 0.5, 1)
        vv = m.node("MixRGB")
        vv.inputs[0].default_value = 0.12
        m.link(v, vv.inputs[1])
        m.link(w, vv.inputs[2])
        d = m.cells(vv.outputs[0], 2.1, "DISTANCE_TO_EDGE")
        d2 = m.cells(vv.outputs[0], 6.5, "DISTANCE_TO_EDGE")
        line = m.math("MULTIPLY", m.ramp(d, [(0, (0, 0, 0)), (0.045, (1, 1, 1))]), m.ramp(d2, [(0, (0.35, 0.35, 0.35)), (0.05, (1, 1, 1))]))
        col = m.mix(line, vein, m.ramp(m.noise(v, 1.1, 5, 0.6), [(0.35, b), (0.65, a)]))
        tr = m.node("BsdfTranslucent")
        m.link(col, tr.inputs[0])
        tp = m.node("BsdfTransparent")
        m.link(m.mix(0.5, col, (1, 1, 1)), tp.inputs[0])
        gl = m.node("BsdfGlossy")
        gl.inputs["Roughness"].default_value = 0.18
        gl.inputs[0].default_value = (1, 0.8, 0.6, 1)
        em = m.node("Emission")
        m.link(col, em.inputs[0])
        em.inputs[1].default_value = 0.16
        m1 = m.node("MixShader")
        m.link(m.math("MULTIPLY", line, 0.32), m1.inputs[0])
        m.link(tr.outputs[0], m1.inputs[1])
        m.link(tp.outputs[0], m1.inputs[2])
        m2 = m.node("MixShader")
        m2.inputs[0].default_value = 0.1
        m.link(m1.outputs[0], m2.inputs[1])
        m.link(gl.outputs[0], m2.inputs[2])
        ad = m.node("AddShader")
        m.link(m2.outputs[0], ad.inputs[0])
        m.link(em.outputs[0], ad.inputs[1])
        m.link(ad.outputs[0], m.out.inputs[0])


def cloth():
    """what he wears"""
    m = Material("rubber")
    v = m.coord()
    m.surface(
        Base_Color=(0.012, 0.012, 0.014),
        Roughness=0.42,
        Coat_Weight=0.3,
        Coat_Roughness=0.3,
        Normal=m.bump(m.noise(v, 30, 5, 0.6), 0.25, 0.01),
    )

    m = Material("glove")
    v = m.coord()
    m.surface(
        Base_Color=(0.026, 0.026, 0.03),
        Roughness=0.52,
        Coat_Weight=0.22,
        Coat_Roughness=0.35,
        Normal=m.bump(m.noise(v, 60, 5, 0.6), 0.18, 0.006),
    )

    m = Material("leather")
    v = m.coord()
    m.surface(Base_Color=(0.05, 0.02, 0.01), Roughness=0.45, Coat_Weight=0.3, Normal=m.bump(m.noise(v, 60, 6, 0.6), 0.3, 0.003))
    overall()


def back_print():
    """PEST CTRL as a stencil for the back"""
    im = Image.new("L", (1024, 768), 0)

    def line(t, y, w, h):
        f = ImageFont.truetype(str(FONTS / "saira-stencil-one-400.woff2"), 400)
        b = f.getbbox(t)
        u = Image.new("L", (b[2] - b[0], b[3] - b[1]), 0)
        ImageDraw.Draw(u).text((-b[0], -b[1]), t, font=f, fill=255)
        im.paste(u.resize((w, h), 3), ((1024 - w) // 2, y))

    line("PEST", 36, 960, 330)
    line("CTRL", 402, 960, 330)
    OUT.mkdir(parents=True, exist_ok=True)
    im.save(OUT / "stencil.png")


def overall():
    """yellow cloth, dirty, with a worn print on the back: middle, width and height of the print in meters"""
    x, width, height = 0.0125, 0.264, 0.221
    back_print()

    m = Material("overall")
    v = m.coord()
    f = m.noise(v, 2.6, 6, 0.6)
    d = m.noise(v, 5, 9, 0.72)
    wv = m.noise(v, 170, 2, 0.5)
    base = m.ramp(f, [(0.3, (0.72, 0.36, 0.012)), (0.7, (1.0, 0.6, 0.04))])
    dirt = m.ramp(d, [(0.5, (0, 0, 0)), (0.72, (1, 1, 1))])
    col = m.mix(m.math("MULTIPLY", dirt, 0.75), base, (0.12, 0.055, 0.015))
    c = m.node("TexCoord")
    s = m.node("SeparateXYZ")
    m.link(c.outputs["Object"], s.inputs[0])
    cb = m.node("CombineXYZ")
    m.link(m.math("ADD", m.math("DIVIDE", m.math("SUBTRACT", s.outputs[0], x), width), 0.5), cb.inputs[0])
    m.link(m.math("ADD", m.math("DIVIDE", m.math("SUBTRACT", s.outputs[2], 1.372), height), 0.5), cb.inputs[1])
    t = m.node("TexImage")
    t.image = bpy.data.images.load(str(OUT / "stencil.png"))
    t.extension = "CLIP"
    t.image.colorspace_settings.name = "Non-Color"
    m.link(cb.outputs[0], t.inputs[0])
    behind = m.math("LESS_THAN", s.outputs[1], 0.0)
    wear = m.ramp(m.noise(v, 28, 6, 0.75), [(0.36, (0.25,) * 3), (0.44, (1, 1, 1))])
    mask = m.math("MULTIPLY", m.math("MULTIPLY", t.outputs[0], behind), wear)
    m.surface(
        Base_Color=m.mix(mask, col, (0.012, 0.01, 0.01)),
        Roughness=0.6,
        Coat_Weight=0.12,
        Coat_Roughness=0.45,
        Sheen_Weight=0.12,
        Normal=m.bump(wv, 0.12, 0.003, m.bump(m.noise(v, 9, 5, 0.55), 0.35, 0.02)),
    )


def metal():
    m = Material("steel")
    v = m.coord()
    g = m.noise(v, 5, 8, 0.7)
    m.surface(
        Base_Color=m.ramp(g, [(0.3, (0.22, 0.24, 0.27)), (0.7, (0.62, 0.65, 0.7))]),
        Metallic=1.0,
        Roughness=m.ramp(g, [(0.3, (0.45,) * 3), (0.7, (0.2,) * 3)]),
        Normal=m.bump(m.noise(m.coord(scale=(60, 60, 2)), 3, 4, 0.6), 0.12, 0.004),
    )

    m = Material("gun")
    v = m.coord()
    g = m.noise(v, 3, 9, 0.72)
    sc = m.noise(m.coord(scale=(3, 1, 60)), 4, 5, 0.7)
    m.surface(
        Base_Color=m.mix(
            0.6,
            m.ramp(g, [(0.3, (0.035, 0.04, 0.05)), (0.7, (0.13, 0.145, 0.17))]),
            m.ramp(sc, [(0.45, (0.6, 0.6, 0.6)), (0.7, (1, 1, 1))]),
            "MULTIPLY",
        ),
        Metallic=0.9,
        Roughness=m.ramp(g, [(0.3, (0.5,) * 3), (0.7, (0.28,) * 3)]),
        Normal=m.bump(sc, 0.1, 0.004),
    )

    m = Material("silver")
    v = m.coord()
    m.surface(Base_Color=(0.8, 0.86, 0.92), Metallic=1.0, Roughness=0.16, Normal=m.bump(m.noise(v, 18, 4, 0.6), 0.06, 0.01))

    m = Material("gold")
    v = m.coord()
    g = m.noise(v, 14, 6, 0.6)
    m.surface(
        Base_Color=m.ramp(g, [(0.3, (0.75, 0.36, 0.05)), (0.7, (1, 0.74, 0.26))]), Metallic=1.0, Roughness=0.2, Normal=m.bump(g, 0.25, 0.02)
    )

    # the hard hat is painted
    m = Material("hat")
    v = m.coord()
    m.surface(
        Base_Color=m.ramp(m.noise(v, 8, 6, 0.7), [(0.42, (0.5, 0.03, 0.01)), (0.6, (0.85, 0.07, 0.02))]),
        Roughness=0.3,
        Coat_Weight=1.0,
        Coat_Roughness=0.12,
    )


def hall():
    """the nest is made of wax cells, and some of them glow"""
    m = Material("nest")
    v = m.coord()
    w = m.noise(v, 0.8, 3, 0.5, 1)
    vv = m.node("MixRGB")
    vv.inputs[0].default_value = 0.1
    m.link(v, vv.inputs[1])
    m.link(w, vv.inputs[2])
    V = vv.outputs[0]
    d = m.cells(V, 2.6, "DISTANCE_TO_EDGE", rand=0.62)
    c = m.cells(V, 2.6, "F1", 1, rand=0.62)
    sep = m.node("SeparateXYZ")
    m.link(c, sep.inputs[0])
    cell = m.ramp(d, [(0.02, (1, 1, 1)), (0.1, (0.55, 0.55, 0.55)), (0.2, (0, 0, 0))], "EASE")
    rim = m.ramp(d, [(0, (0.5, 0.24, 0.05)), (0.07, (0.34, 0.13, 0.02)), (0.13, (0.05, 0.014, 0.003))])
    glow = m.math("MULTIPLY", m.math("GREATER_THAN", sep.outputs[0], 0.86), m.ramp(d, [(0.07, (0, 0, 0)), (0.2, (1, 1, 1))]))
    m.surface(
        Base_Color=m.mix(0.75, rim, m.ramp(m.noise(v, 3, 8, 0.7), [(0.3, (0.1, 0.05, 0.03)), (0.7, (1, 0.8, 0.6))]), "MULTIPLY"),
        Roughness=0.34,
        Coat_Weight=0.8,
        Coat_Roughness=0.2,
        Emission_Color=(1, 0.36, 0.04),
        Emission_Strength=m.math("MULTIPLY", glow, 0.9),
        Normal=m.bump(cell, 1.0, 0.14, m.bump(m.noise(v, 11, 6, 0.65), 0.4, 0.03)),
    )

    # tiles, wet in places
    m = Material("floor")
    v = m.coord()
    b = m.node("TexBrick")
    b.offset = 0
    b.inputs["Scale"].default_value = 1
    b.inputs["Mortar Size"].default_value = 0.018
    b.inputs["Brick Width"].default_value = 1.0
    b.inputs["Row Height"].default_value = 1.0
    b.inputs["Color1"].default_value = (0.085, 0.035, 0.018, 1)
    b.inputs["Color2"].default_value = (0.15, 0.06, 0.025, 1)
    b.inputs["Mortar"].default_value = (0.008, 0.004, 0.003, 1)
    m.link(v, b.inputs["Vector"])
    g = m.noise(v, 0.9, 8, 0.65)
    wet = m.ramp(g, [(0.42, (0.06,) * 3), (0.6, (0.5,) * 3)])
    m.surface(
        Base_Color=m.mix(0.8, b.outputs[0], m.ramp(m.noise(v, 2.7, 8, 0.7), [(0.3, (0.25, 0.2, 0.2)), (0.7, (1, 1, 1))]), "MULTIPLY"),
        Roughness=wet,
        Coat_Weight=0.5,
        Coat_Roughness=0.05,
        Normal=m.bump(b.outputs[1], 0.5, -0.03, m.bump(m.noise(v, 6, 7, 0.6), 0.18, 0.03)),
    )

    # stripes of the elevator door
    m = Material("hazard")
    v = m.coord()
    s = m.node("SeparateXYZ")
    m.link(v, s.inputs[0])
    k = m.math("FRACT", m.math("MULTIPLY", m.math("ADD", s.outputs[0], m.math("ADD", s.outputs[2], s.outputs[1])), 3.2))
    st = m.math("GREATER_THAN", k, 0.5)
    dirt = m.ramp(m.noise(m.coord(), 7, 8, 0.75), [(0.45, (1, 1, 1)), (0.62, (0.12, 0.1, 0.08))])
    m.surface(
        Base_Color=m.mix(1.0, m.mix(st, (0.01, 0.01, 0.01), (0.95, 0.55, 0.02)), dirt, "MULTIPLY"),
        Roughness=0.38,
        Coat_Weight=0.4,
        Normal=m.bump(m.noise(m.coord(), 20, 6, 0.7), 0.25, 0.01),
    )


def small_things():
    m = Material("skin")
    v = m.coord()
    m.surface(
        Base_Color=m.ramp(m.noise(v, 7, 5, 0.6), [(0.35, (0.42, 0.2, 0.12)), (0.65, (0.62, 0.34, 0.22))]),
        Roughness=0.45,
        Subsurface_Weight=0.15,
        Subsurface_Radius=(0.02, 0.01, 0.005),
    )

    m = Material("hair")
    v = m.coord(scale=(1, 1, 0.15))
    m.surface(Base_Color=(0.035, 0.018, 0.01), Roughness=0.5, Normal=m.bump(m.noise(v, 120, 4, 0.6), 0.8, 0.006))

    m = Material("filter")
    m.surface(Base_Color=(0.75, 0.05, 0.3), Roughness=0.5)

    m = Material("lens")
    m.surface(
        Base_Color=(0.01, 0.02, 0.02),
        Roughness=0.03,
        Coat_Weight=1.0,
        Coat_Roughness=0.01,
        Emission_Color=(1, 0.45, 0.08),
        Emission_Strength=0.8,
        Metallic=0.6,
    )

    m = Material("black")
    m.surface(Base_Color=(0.01, 0.01, 0.01), Roughness=0.6)
