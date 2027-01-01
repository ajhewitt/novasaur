"""A small modelling kit on top of Blender.

Everything in the pictures is code. Shapes are tubes and ellipsoids along points, materials are nodes, and there is no .blend file.
requirements.txt says what has to be installed.
"""

import math
import time
from pathlib import Path
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector, noise

HERE = Path(__file__).resolve().parent
IMAGES = HERE.parent / "images"
FONTS = HERE.parent / "fonts"
OUT = HERE.parents[3] / "build/output/pest-ctrl"  # everything that is made goes there. Git does not look at it

# Blender seeds this kind of noise with the clock. This is the second in which the cover of the box was made, so the pillars,
# the ceiling and the legs of the insects get exactly the same bumps again.
noise.seed_set(1798650955)
M = {}  # all materials by name


# ---- a scene, its lamps and its camera
def reset(color, strength=1.0):
    """an empty scene in which the light from everywhere has this color"""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    b = w.node_tree.nodes["Background"]
    b.inputs[0].default_value = (*color, 1)
    b.inputs[1].default_value = strength
    return s


def link(o):
    bpy.context.scene.collection.objects.link(o)
    return o


def light(kind, loc, energy, color, size=1, look=None, **kw):
    """a lamp. look: where it shines"""
    d = bpy.data.lights.new("l", kind)
    d.energy = energy
    d.color = color
    if kind == "AREA":
        d.size = size
    elif kind in ("POINT", "SPOT"):
        d.shadow_soft_size = size
    for k, v in kw.items():
        setattr(d, k, v)
    o = bpy.data.objects.new("l", d)
    link(o)
    o.location = loc
    if look:
        o.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return o


def camera(loc, look, angle, across=False):
    """angle: in degrees, from top to bottom, or from left to right (across)"""
    c = bpy.data.cameras.new("camera")
    c.sensor_fit = "HORIZONTAL" if across else "VERTICAL"
    c.angle = math.radians(angle)
    o = bpy.data.objects.new("camera", c)
    link(o)
    o.location = loc
    o.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = o
    return o


def render(path, w, h, samples):
    """Cycles on the processor: few samples per pixel, and a filter against the noise"""
    s = bpy.context.scene
    s.render.resolution_x = w
    s.render.resolution_y = h
    s.cycles.samples = samples
    s.cycles.use_denoising = True
    s.cycles.denoiser = "OPENIMAGEDENOISE"
    s.cycles.max_bounces = 5
    s.cycles.diffuse_bounces = 2
    s.cycles.glossy_bounces = 3
    s.cycles.transparent_max_bounces = 10
    s.cycles.transmission_bounces = 4
    s.cycles.sample_clamp_indirect = 6
    s.render.filepath = str(path)
    t = time.time()
    bpy.ops.render.render(write_still=True)
    print("rendered", path, round(time.time() - t, 1), "s")


def transparent(s):
    """a picture with a transparent background"""
    s.render.film_transparent = True
    s.view_settings.view_transform = "Standard"
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"


# ---- shapes
def mesh(name, verts, faces, mat=None, smooth=True):
    m = bpy.data.meshes.new(name)
    m.from_pydata([tuple(map(float, v)) for v in verts], [], [tuple(int(i) for i in f) for f in faces])
    m.update()
    if smooth:
        m.polygons.foreach_set("use_smooth", [True] * len(m.polygons))
    o = bpy.data.objects.new(name, m)
    link(o)
    if mat:
        m.materials.append(mat)
    return o


def spline(pts, n):
    """a smooth curve through all points (Catmull-Rom), n samples. A point can have more than a place: radii come along"""
    p = np.array(pts, float)
    k = len(p)
    if k == 2:
        t = np.linspace(0, 1, n)[:, None]
        return p[0] * (1 - t) + p[1] * t
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for u in np.linspace(0, k - 1, n):
        i = min(int(u), k - 2)
        t = u - i
        a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]
        out.append(0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t**3))
    return np.array(out)


def loft(name, pts, mat, n=48, seg=24, up=(0, 0, 1), power=2.0, wob=0, seed=0, cap=True):
    """A tube along pts, [(x, y, z, r1, r2)], smooth between them. r2 is its radius in the direction of up, r1 across.
    power: 2 is round, more is boxier, less has sharp edges. wob: bumps"""
    s = spline([(p if len(p) == 5 else (*p, p[3])) for p in pts], n)
    P = s[:, :3]
    R = np.maximum(s[:, 3:], 1e-4)
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
    side = np.cross(T[0], np.array(up, float))
    side = side / np.linalg.norm(side) if np.linalg.norm(side) > 1e-3 else np.array([1, 0, 0.0])
    V = []
    for i in range(n):
        side = side - T[i] * np.dot(side, T[i])
        side /= np.linalg.norm(side)
        nor = np.cross(side, T[i])
        for j in range(seg):
            a = 2 * math.pi * j / seg
            c, sn = math.cos(a), math.sin(a)
            e = 2 / power
            u = math.copysign(abs(c) ** e, c) * R[i, 0]
            v = math.copysign(abs(sn) ** e, sn) * R[i, 1]
            w = P[i] + side * u + nor * v
            if wob:
                w = w + np.array(noise.noise_vector(Vector(w * 3.1 + seed))) * wob * min(1, R[i].min() * 8)
            V.append(w)
    F = [(i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j) for i in range(n - 1) for j in range(seg)]
    if cap:
        V += [P[0], P[-1]]
        a, b = len(V) - 2, len(V) - 1
        F += [(a, (j + 1) % seg, j) for j in range(seg)] + [(b, (n - 1) * seg + j, (n - 1) * seg + (j + 1) % seg) for j in range(seg)]
    return mesh(name, V, F, mat)


def ball(name, c, r, mat, seg=48, rot=(0, 0, 0), fn=None):
    """An ellipsoid. fn gets a direction and gives a factor for the radius there: ribs, dents"""
    r = (r,) * 3 if np.isscalar(r) else r
    V = []
    F = []
    n, m = seg // 2, seg
    M = Euler(rot).to_matrix()
    for i in range(n + 1):
        th = math.pi * i / n
        for j in range(m):
            ph = 2 * math.pi * j / m
            u = Vector((math.sin(th) * math.cos(ph), math.sin(th) * math.sin(ph), math.cos(th)))
            k = fn(u) if fn else 1
            V.append(M @ Vector((u.x * r[0] * k, u.y * r[1] * k, u.z * r[2] * k)) + Vector(c))
    for i in range(n):
        for j in range(m):
            F.append((i * m + j, (i + 1) * m + j, (i + 1) * m + (j + 1) % m, i * m + (j + 1) % m))
    return mesh(name, V, F, mat)


def box(name, c, s, mat, rot=(0, 0, 0), bevel=0):
    """c: its middle, s: its three sides"""
    x, y, z = [k / 2 for k in s]
    V = [(a * x, b * y, d * z) for a in (-1, 1) for b in (-1, 1) for d in (-1, 1)]
    F = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    o = mesh(name, V, F, mat, False)
    o.location = c
    o.rotation_euler = rot
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width = bevel
        b.segments = 3
    return o


def cyl(name, a, b, r, mat, seg=32):
    """cylinder from a to b"""
    return loft(name, [(*a, r, r), (*b, r, r)], mat, 2, seg)


def join(ob, name):
    ctx = bpy.context
    for o in bpy.data.objects:
        o.select_set(False)
    for o in ob:
        o.select_set(True)
    ctx.view_layer.objects.active = ob[0]
    bpy.ops.object.join()
    ob[0].name = name
    return ob[0]


def fuse(objs, name, mat, voxel=0.04, smooth=6):
    """melts parts into one skin. voxel: how fine"""
    o = join(objs, name)
    o.data.materials.clear()
    o.data.materials.append(mat)
    r = o.modifiers.new("r", "REMESH")
    r.mode = "VOXEL"
    r.voxel_size = voxel
    r.use_smooth_shade = True
    if smooth:
        s = o.modifiers.new("s", "SMOOTH")
        s.iterations = smooth
        s.factor = 0.5
    return o


def place(at, s, rz, tilt=0, roll=0):
    """size, then roll (Y), tilt (X) and turn (Z), then the way to its place"""
    return (
        Matrix.Translation(Vector(at))
        @ Matrix.Rotation(rz, 4, "Z")
        @ Matrix.Rotation(tilt, 4, "X")
        @ Matrix.Rotation(roll, 4, "Y")
        @ Matrix.Scale(s, 4)
    )


def group(name, parts, at=(0, 0, 0), s=1, rz=0, tilt=0, roll=0):
    """parts that belong together, put in their place as one"""
    e = bpy.data.objects.new(name, None)
    link(e)
    e.matrix_world = place(at, s, rz, tilt, roll)
    for p in parts:
        p.parent = e
    return e


# ---- materials
class Material:
    """Builds a material out of nodes, afterwards it is M[name]. A method gives the output of its node, the next one takes it as input"""

    def __init__(s, name):
        s.m = M[name] = bpy.data.materials.new(name)
        s.m.use_nodes = True
        s.t = s.m.node_tree
        s.t.nodes.clear()
        s.out = s.t.nodes.new("ShaderNodeOutputMaterial")

    def node(s, kind, **kw):
        """kw: inputs of the node, or its settings"""
        x = s.t.nodes.new("ShaderNode" + kind)
        for k, v in kw.items():
            if k in x.inputs:
                s.set(x, k, v)
            else:
                setattr(x, k, v)
        return x

    def set(s, x, k, v):
        i = x.inputs[k]
        if hasattr(v, "node"):
            s.t.links.new(v, i)
        else:
            if i.type == "RGBA" and len(v) == 3:
                v = (*v, 1)
            i.default_value = v

    def link(s, a, b):
        s.t.links.new(a, b)

    def ramp(s, f, stops, ease="LINEAR"):
        """colors for values: [(value, color)]"""
        r = s.node("ValToRGB")
        r.color_ramp.interpolation = ease
        e = r.color_ramp.elements
        while len(e) < len(stops):
            e.new(0.5)
        for x, (p, c) in zip(e, stops):
            x.position = p
            x.color = (*c, 1) if len(c) == 3 else c
        s.link(f, r.inputs[0])
        return r.outputs[0]

    def coord(s, kind="Object", scale=(1, 1, 1)):
        c = s.node("TexCoord")
        m = s.node("Mapping")
        s.link(c.outputs[kind], m.inputs[0])
        m.inputs["Scale"].default_value = scale
        return m.outputs[0]

    def noise(s, v, scale, detail=6, rough=0.55, out=0):
        x = s.node("TexNoise")
        x.inputs["Scale"].default_value = scale
        x.inputs["Detail"].default_value = detail
        x.inputs["Roughness"].default_value = rough
        s.link(v, x.inputs["Vector"])
        return x.outputs[out]

    def cells(s, v, scale, feature="F1", out=0, rand=1):
        x = s.node("TexVoronoi")
        x.feature = feature
        x.inputs["Scale"].default_value = scale
        x.inputs["Randomness"].default_value = rand
        s.link(v, x.inputs["Vector"])
        return x.outputs[out]

    def math(s, op, a, b=0, c=None):
        x = s.node("Math")
        x.operation = op
        for i, v in enumerate((a, b, c)):
            if v is None:
                continue
            if hasattr(v, "node"):
                s.link(v, x.inputs[i])
            else:
                x.inputs[i].default_value = v
        return x.outputs[0]

    def mix(s, f, a, b, mode="MIX"):
        x = s.node("MixRGB")
        x.blend_type = mode
        for i, v in zip((0, 1, 2), (f, a, b)):
            if hasattr(v, "node"):
                s.link(v, x.inputs[i])
            else:
                x.inputs[i].default_value = v if i == 0 else (*v, 1)
        return x.outputs[0]

    def bump(s, h, strength=0.3, dist=0.05, normal=None):
        x = s.node("Bump")
        x.inputs["Strength"].default_value = strength
        x.inputs["Distance"].default_value = dist
        s.link(h, x.inputs["Height"])
        if normal:
            s.link(normal, x.inputs["Normal"])
        return x.outputs[0]

    def surface(s, **kw):
        """the usual shader: Base_Color, Roughness, Metallic, Coat_Weight, Normal ..."""
        b = s.node("BsdfPrincipled")
        for k, v in kw.items():
            s.set(b, k.replace("_", " "), v)
        s.link(b.outputs[0], s.out.inputs[0])
        return b
