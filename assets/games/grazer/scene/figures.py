"""Everybody and everything in the maze: the dinosaur, the beetles, seed, chili and egg.

Smooth shapes with few colors, like toys. They stand on the floor at (0, 0) and look to -y. Every function gives the parts and
the empty object that holds them.
"""

import math
import numpy as np
from scipy.spatial import cKDTree
from clay import Clay, egg
from kit import M, Material, group, spline

GREEN, CYAN, BLACK = (0.055, 0.47, 0.03), (0.02, 0.50, 0.62), (0.004, 0.004, 0.006)
RED, YELLOW = (0.80, 0.012, 0.010), (1.0, 0.68, 0.020)
SHELLS = dict(hunter=(0.80, 0.012, 0.010), sneak=(0.74, 0.022, 0.40), patrol=(1.0, 0.56, 0.008), rover=(0.018, 0.09, 0.72))


# ---- materials
def plain(name, color, rough=0.32, coat=0.25):
    m = Material(name)
    m.surface(Base_Color=color, Roughness=rough, Coat_Weight=coat, Coat_Roughness=0.12, Specular_IOR_Level=0.45)
    return M[name]


def two_tone(name, a, b, attribute, rough=0.32, coat=0.25, matte=False):
    """color a, and color b where the attribute is above 0. The border is sharp at every size. matte: b does not shine"""
    m = Material(name)
    f = m.math("GREATER_THAN", m.node("Attribute", attribute_name=attribute).outputs["Fac"], 0.0)
    if matte:
        rough, coat = m.math("MAXIMUM", rough, m.math("MULTIPLY", f, 0.8)), m.math("MULTIPLY", coat, m.math("SUBTRACT", 1, f))
    m.surface(Base_Color=m.mix(f, a, b), Roughness=rough, Coat_Weight=coat, Coat_Roughness=0.12, Specular_IOR_Level=0.45)
    return M[name]


def points(o):
    v = np.zeros(len(o.data.vertices) * 3)
    o.data.vertices.foreach_get("co", v)
    return v.reshape(-1, 3)


def mark(o, name, values):
    """an attribute for two_tone, one value for each point of the skin"""
    o.data.attributes.new(name, "FLOAT", "POINT").data.foreach_set("value", np.asarray(values, np.float32))


# ---- figures
def follow(line, n=400):
    """points along the line of a body, how thick it is there, which way is down, and the number of the point in line"""
    s = spline(line, n)
    ahead = np.gradient(s[:, :3], axis=0)
    down = np.cross((1, 0, 0), ahead)
    return s[:, :3], s[:, 3], down / np.linalg.norm(down, axis=1)[:, None], np.linspace(0, len(line) - 1, n)


def rex():
    """The dinosaur: one line from the tip of the tail to the neck, a smooth wedge for a head, two legs, hardly any arms. Red spikes
    and a yellow belly, as in the game. About 2 high and 3.7 long"""
    line = [
        (0.30, 2.10, 1.36, 0.012),
        (0.16, 1.68, 1.12, 0.052),
        (0.03, 1.20, 0.98, 0.115),
        (0, 0.70, 0.97, 0.205),
        (0, 0.25, 1.03, 0.330),
        (0, -0.15, 1.06, 0.370),
        (0, -0.50, 1.16, 0.310),
        (0, -0.76, 1.38, 0.235),
        (0, -0.92, 1.62, 0.215),
    ]
    c = Clay().tube(line, n=70)
    c.egg((0, -1.14, 1.72), (0.235, 0.46, 0.225), (0.10, 0, 0), melt=0.16)
    # his left leg in front, his right leg behind: hip, knee, ankle and toes, y and z
    for k, hip, knee, ankle, toe in ((1, (0.06, 0.95), (-0.44, 0.74), (-0.40, 0.34), (-0.80, 0.30)), (-1, (0.10, 0.95), (-0.04, 0.54), (0.46, 0.48), (0.66, 0.06))):
        at = lambda yz, x: (k * x, *yz)
        c.bone(at(hip, 0.17), at(knee, 0.24), 0.25, 0.135, melt=0.12)
        c.bone(at(knee, 0.24), at(ankle, 0.23), 0.13, 0.075, melt=0.04)
        c.bone(at(ankle, 0.23), at(toe, 0.23), 0.075, 0.080, melt=0.04)
        c.tube([(k * 0.20, -0.62, 1.16, 0.075), (k * 0.25, -0.80, 1.02, 0.056), (k * 0.22, -0.95, 1.06, 0.042)], n=10, melt=0.05)
    body = c.mesh("rex", two_tone("rex", GREEN, YELLOW, "belly", 0.18, 0.6), 0.012, ((-1.3, -2.9, -0.05), (1.3, 3.3, 2.6)))

    # the belly: how far down a point of the skin looks, seen from the line. The legs are too far away from it
    v = points(body)
    middle, thick, down, along = follow(line)
    _, i = cKDTree(middle).query(v)
    q = v - middle[i]
    far = np.linalg.norm(q, axis=1)
    wide = np.interp(along[i], (2.2, 3.2, 4.5, 6.0, 7.0, 7.9), (0, 46, 72, 80, 73, 44))  # degrees to both sides
    mark(body, "belly", np.minimum((q * down[i]).sum(1) / np.maximum(far, 1e-6) - np.cos(np.radians(wide)), 1.17 - far / thick[i]))

    # spikes, from the back of the head to the tail, each one alone
    out = [body]
    middle, thick, down, _ = follow(line[:-1] + [(0, -0.90, 1.60, 0.215), (0, -1.04, 1.69, 0.215), (0, -1.30, 1.72, 0.215)])
    rays = middle[:, None] - down[:, None] * np.linspace(0, 0.6, 300)[:, None]
    back = np.array([r[np.argmax(c(r) > 0)] for r in rays])  # where they leave the skin
    way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(back, axis=0), axis=1))])
    for t in np.arange(way[np.argmax(back[:, 1] < -0.80)], 0.2, -0.37):
        k = np.searchsorted(way, t)
        r, up = 0.040 + 0.16 * thick[k], -down[k]
        tip = back[k] + up * 1.25 * r
        room = (np.minimum(back[k], tip) - 2 * r, np.maximum(back[k], tip) + 2 * r)
        out.append(Clay().bone(back[k] - up * 0.35 * r, tip, r, 0.45 * r).mesh("spike", plain("spike", RED, 0.16, 0.6), 0.005, room))

    for k in (-1, 1):
        p = np.array((k * 0.205, -1.27, 1.80))
        out.append(Clay().ball(p, 0.040).mesh("eye", plain("eye", BLACK, 0.06, 1.0), 0.005, (p - 0.08, p + 0.08)))
    return out, group("rex", out)


def beetle(kind, step=0.0):
    """A polished shell with a line down the middle, a plain cap for a head, feelers and six legs. No face. About 1.9 long without the
    feelers, 2.3 wide with the legs and 0.85 high. step: where it is in its walk, 0 to 1"""
    out = []
    low = 0.17
    shape = lambda p: egg((0, 0.10, low), (0.72, 0.86, 0.66))(p)
    floor = lambda p: low - p[:, 2]
    slot = lambda p: np.maximum(np.abs(p[:, 0]) - 0.022, -(shape(p) + 0.055))  # a groove between both halves
    room = ((-0.9, -0.95, 0.0), (0.9, 1.15, 1.0))
    body = Clay().add(shape).mesh(
        kind, two_tone("shell of " + kind, SHELLS[kind], BLACK, "line", 0.16, 0.6, matte=True), 0.012, room, only=lambda p: np.maximum(floor(p), -slot(p)), soft=0.028
    )
    mark(body, "line", 0.030 - np.abs(points(body)[:, 0]))
    out.append(body)
    out.append(Clay().egg((0, 0.10, low + 0.01), (0.66, 0.80, 0.11)).mesh("underside", plain("underside", (0.006, 0.05, 0.07), 0.4), 0.012, room))

    cyan = plain("cyan", CYAN, 0.2, 0.5)
    out.append(Clay().egg((0, -0.70, low + 0.13), (0.36, 0.30, 0.25)).mesh("head", cyan, 0.010, ((-0.5, -1.15, 0), (0.5, -0.3, 0.7))))
    for k in (-1, 1):
        f = Clay().tube([(k * 0.15, -0.88, low + 0.27, 0.030), (k * 0.25, -1.08, low + 0.45, 0.026), (k * 0.40, -1.26, low + 0.50, 0.026)])
        f.ball((k * 0.40, -1.26, low + 0.50), 0.052, 0.01)
        out.append(f.mesh("feeler", cyan, 0.008, ((min(0, k * 0.6), -1.45, 0.1), (max(0, k * 0.6), -0.7, 0.9))))
        for i, (y, spread, ahead) in enumerate(((-0.42, 0.98, -0.34), (0.10, 1.10, 0.02), (0.58, 0.98, 0.36))):
            turn = 2 * math.pi * (step + (i % 2) * 0.5 + (0.5 if k > 0 else 0))
            lift = max(0, math.cos(turn)) * 0.10
            hip = np.array((k * 0.45, y, low))
            foot = np.array((k * spread, 0.10 + ahead * 1.5 - math.sin(turn) * 0.16, 0.045 + lift))
            knee = np.array((k * (spread * 0.86), (y + foot[1]) / 2, 0.34 + lift * 0.6))
            leg = Clay().tube([(*hip, 0.055), (*((hip + knee) / 2 + (0, 0, 0.07)), 0.055), (*knee, 0.052), (*foot, 0.040)])
            out.append(leg.mesh("leg", cyan, 0.009, ((min(0, k * 1.3), y - 0.9, -0.03), (max(0, k * 1.3), y + 0.9, 0.7))))
    return out, group(kind, out)


# ---- what one can eat
def seed(size=0.012):
    c = Clay().bone((0, 0, 0.11), (0, 0, 0.20), 0.088, 0.060)
    out = [c.mesh("seed", plain("seed", (1.0, 0.55, 0.02), 0.14, 0.8), size, ((-0.2, -0.2, -0.05), (0.2, 0.2, 0.4)))]
    return out, group("seed", out)


def chili():
    """it stands on its tip and is 1 high"""
    room = ((-0.35, -0.35, -0.05), (0.4, 0.35, 1.15))
    c = Clay().tube([(0.10, 0, 0.03, 0.022), (0.02, 0, 0.20, 0.10), (-0.02, 0, 0.45, 0.175), (0.02, 0, 0.66, 0.185), (0.04, 0, 0.74, 0.15)])
    cap = Clay().egg((0.045, 0, 0.80), (0.15, 0.15, 0.075)).tube([(0.045, 0, 0.84, 0.05), (0.05, 0, 0.95, 0.042), (0.12, 0, 1.03, 0.046)], melt=0.04)
    for i in range(5):
        x, y = math.cos(2 * math.pi * i / 5), math.sin(2 * math.pi * i / 5)
        cap.bone((0.045 + 0.07 * x, 0.07 * y, 0.80), (0.045 + 0.165 * x, 0.165 * y, 0.72), 0.045, 0.022, melt=0.03)
    out = [c.mesh("chili", plain("chili", (0.80, 0.008, 0.006), 0.10, 1.0), 0.01, room), cap.mesh("stalk", plain("stalk", (0.04, 0.30, 0.02), 0.3), 0.008, room)]
    return out, group("chili", out)


def spotted_egg():
    """white with violet spots, as in the game"""
    spots = ((0.17, -0.20, 0.50, 0.095), (-0.13, -0.27, 0.36, 0.085), (0.06, -0.25, 0.17, 0.075), (-0.22, -0.05, 0.58, 0.09), (0.27, -0.02, 0.28, 0.08), (-0.02, -0.12, 0.70, 0.065))
    narrow = lambda p: np.column_stack([p[:, :2] * (1 + 0.28 * (p[:, 2:3] - 0.3)), p[:, 2]])  # to the top
    c = Clay().add(lambda p: egg((0, 0, 0.36), (0.285, 0.285, 0.38))(narrow(p)))
    o = c.mesh("egg", two_tone("egg shell", (0.94, 0.91, 0.84), (0.80, 0.06, 0.48), "spot", 0.2), 0.006, ((-0.4, -0.4, -0.06), (0.4, 0.4, 0.85)))
    v = points(o)
    mark(o, "spot", np.max([r - np.linalg.norm(v - (x, y, z), axis=1) for x, y, z, r in spots], axis=0))
    return [o], group("egg", [o])
