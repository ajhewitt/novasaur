"""The fight on the front of the box, in front of the elevator on floor 5.

    python3 cover.py [width samples]        1980 pixels and 22 samples without them, 17 minutes on two cores

writes cover.exr with colors, distance and haze, and cover.json with the places of fire and plasma. paint.py turns both
into the painting. All places are in meters: x to the right, y away from us, z up. The camera stands in the elevator.
"""

import json
import math
import sys
import bpy
import numpy as np
from mathutils import Vector
import materials
from beetles import biter, floater, spitter
from debris import chips, shards, splash
from exterminator import CROOK, HAND, bones, exterminator, hand_axes, shoulder
from hall import clutch, elevator, nest
from kit import M, OUT, ball, camera, light, loft, place, render, reset, spline
from queen import queen

WIDTH, HEIGHT = 1980, 2184
CAMERA = ((0, -8.5, 0.92), (0, 1.5, 2.955), 50)  # where it is, where it looks, its angle from top to bottom


# ---- between the scene and the picture
def axes():
    """of the camera: to the right, up, ahead, and how much it sees from top to bottom at a distance of 1"""
    at, look, angle = CAMERA
    ahead = (Vector(look) - Vector(at)).normalized()
    right = ahead.cross(Vector((0, 0, 1))).normalized()
    return right, right.cross(ahead), ahead, 2 * math.tan(math.radians(angle) / 2)


def seen(p):
    """where a point is in the picture, 0 to 1 from the left and from the top, and how far away"""
    right, up, ahead, k = axes()
    v = Vector(p) - Vector(CAMERA[0])
    d = v.dot(ahead)
    return 0.5 + v.dot(right) / d / k * HEIGHT / WIDTH, 0.5 - v.dot(up) / d / k, d


def there(x, y, d):
    """the point behind pixel x, y at distance d. That is how arms were bent until they looked right from here"""
    right, up, ahead, k = axes()
    return Vector(CAMERA[0]) + d * (ahead + right * (x - WIDTH / 2) * k / HEIGHT + up * (HEIGHT / 2 - y) * k / HEIGHT)


# ---- his left hand and the tusk in it
HE = Vector((-0.5, -4.3, 0))  # where he stands
BITTEN = dict(at=(-1.455, -3.8, 0.46), s=0.86, rz=0.66, tilt=0.2, roll=0.05)  # the beetle that he fights with that hand


def tusk():
    """He has broken it off. His wrist is straight, and the piece lies in the crook between thumb and first finger.
    Gives what exterminator() holds, what biter() has lost, and the place of the break"""
    unit = lambda v: v / np.linalg.norm(v)
    wrist = np.array((-0.675, -0.24, 1.42))
    # the elbow: 22 degrees from "towards us" to "down"
    arm = unit(wrist - shoulder())
    near = np.array((0, -1.0, 0))
    near = unit(near - arm * np.dot(near, arm))
    down = np.cross(near, arm)
    down = down if down[2] < 0 else -down
    pole = near * math.cos(math.radians(22)) + down * math.sin(math.radians(22))
    F = unit(wrist - bones(shoulder(), wrist, pole))
    N = np.cross(F, unit(np.array((-0.06, 0.28, 0.955))))
    F, N, T = hand_axes(F, N if N[1] > 0 else -N)
    # the piece crosses the forearm at 68 degrees
    c, s = math.cos(math.radians(68)), math.sin(math.radians(68))
    along, across = F * c + T * s, T * c - F * s
    grip = wrist + (F * CROOK[0] + T * CROOK[1]) * HAND + N * (0.0195 * HAND + 0.0445) - along * CROOK[2] * HAND
    piece = [  # from the break to the tip: how far up from the grip, how far to the left, radius
        (0.165, 0.02, 0.0478),
        (0.08, 0.005, 0.0468),
        (0, 0, 0.0445),
        (-0.09, 0.006, 0.0405),
        (-0.19, 0.031, 0.030),
        (-0.285, 0.078, 0.0155),
        (-0.335, 0.112, 0.0025),
    ]
    piece = [(*(grip + along * a + across * b), r) for a, b, r in piece]
    bar = spline(piece, 60)
    g = int(np.argmin(np.linalg.norm(bar[:, :3] - grip, axis=1)))
    # the stump at the jaw: first to the left and towards us, then a bit more down
    left, us, down = np.array((-0.96, -0.28, 0)), np.array((0.277, -0.948, -0.157)), np.array((0, 0, -1.0))
    beetle = place(**BITTEN)
    root = np.array(beetle @ Vector((-0.17, -0.3, 1.63)) - HE)
    d1 = unit(left * 0.35 + down * 0.2 + us * 0.9)
    d2 = unit(left * 0.62 + down * 0.42 + us * 0.66)
    bend = root + d1 * 0.07
    end = bend + d2 * 0.075
    stump = [(*(root - d1 * 0.03), 0.043), (*root, 0.046), (*bend, 0.0495), (*end, 0.0488)]
    size = BITTEN["s"]
    own = lambda q: [(*(beetle.inverted() @ (Vector(p[:3]) + HE)), p[3] / size) for p in q]  # in the space of the beetle
    holds = dict(W=wrist, F=F, N=N, pole=pole, bar=[tuple(q) for q in bar], g=g)
    lost = dict(
        side=-1,
        piece=own(piece),
        grip=g / 2,
        out=us * 0.9 - left * 0.45,
        slope=0.07 / size,
        stump=own(stump),
        stump_out=us + left * 0.4,
        stump_slope=0.018 / size,
        seed=4,
    )
    return holds, lost, (end + np.array(piece[0][:3])) / 2 + np.array(HE)


# ---- everything together
def build():
    """gives the places that paint.py needs"""
    reset((0.02, 0.008, 0.024))
    materials.build()
    nest()
    elevator()
    for egg in ((-3.0, -1.0, 20, 0.75, 3), (3.2, -1.2, 24, 0.8, 4), (-1.4, 7, 18, 1.0, 5), (2.6, 5.6, 20, 1.0, 6)):
        clutch(*egg)

    # the queen leans over him, and one of her scythes is on its way
    Q = place((0.3, 4.1, 0), 0.96, 0, math.radians(7), math.radians(-5))
    scythe = [
        (-2.72, 0.1, 3.6, 1.0),
        (-2.8, -0.3, 4.15, 1.6),
        (-2.5, -0.65, 4.62, 1.7),
        (-1.9, -0.95, 4.62, 1.35),
        (-1.3, -1.2, 4.15, 0.9),
        (-0.86, -1.4, 3.3, 0.04),
    ]
    queen(Q, arms={-1: ((-2.5, 1.9, 3.2), (-2.75, 0.0, 3.95), scythe)})

    # he shoots to the right, and has the one on the left by its tusk
    holds, lost, crack = tusk()
    cable = [there(*p) for p in ((812, 1553, 3.86), (885, 1537, 3.93), (975, 1498, 4.08), (1060, 1462, 4.3), (1118, 1430, 4.47))]
    _, gun = exterminator(HE, holds=holds, cable=cable)
    claws = {
        1: (there(565, 1327, 4.8), there(678, 1352, 4.75), (0.03, 0, -1)),
        -1: (there(227, 1445, 4.15), there(302, 1545, 4.08), (1, 0.02, 0)),
    }
    biter(
        **BITTEN,
        step=0.5,
        seed=1,
        bare=(-1,),
        arms=claws,
        legs={1: ((0.45, -0.5, 0.62), (0.5, -0.75, 0.3)), -1: ((-0.45, -0.35, 0.4), (-0.36, -0.1, 0.05))},
        snap=lost
    )

    # one climbs up his leg
    claws = {
        -1: ((0.5, -4.3, 0.66), (0.2, -4.38, 0.46), (-1, -0.1, -0.35)),
        1: ((0.42, -4.9, 0.56), (0.14, -4.72, 0.34), (-0.9, 0.45, 0.1)),
    }
    biter((0.84, -4.6, 0), 0.66, -1.78, 0.4, 0.6, 2, tilt=0.62, shell=True, arms=claws)

    # one is hit and thrown back
    thrown = dict(at=(1.6, -1.95, 0.92), s=0.9, rz=-0.42, tilt=-0.5, roll=0.12)
    leg = tuple(tuple(place(**thrown).inverted() @ there(*p)) for p in ((1748, 1444, 6.0), (1727, 1555, 5.9)))
    claws = {-1: ((0.98, -2.0, 2.32), (0.95, -2.35, 2.78), (-0.3, -0.2, 1)), 1: ((2.12, -2.0, 2.3), (2.2, -2.4, 2.7), (0.3, -0.2, 1))}
    biter(**thrown, step=0.9, seed=3, arms=claws, legs={-1: ((-0.5, -0.45, 0.55), (-0.62, -0.8, 0.2)), 1: leg})
    hit = Vector((1.5, -2.45, 1.8))
    splash(hit, (0.2, -0.9, 0.35), 20, 0.62, 3)
    shards(hit, (0.1, -0.7, 0.6), 10, 0.85, 5)
    chips(crack, (-0.62, -0.62, 0.34), 24, 0.24, 3, 0.038)

    # the others
    biter((1.62, -0.5, 0), 1.0, -0.3, 0.8, 1.0, 5)
    biter((-1.8, -0.2, 0), 1.05, 0.3, -0.7, 1.0, 6)
    biter((2.6, 1.0, 0), 1.05, -0.35, 0.6, 0.9, 7, bare=(1,))
    biter((-0.62, 1.2, 0), 1.05, 0.05, -0.6, 1.0, 8)
    floater((-1.62, -2.1, 2.62), 0.7, 0.75, -0.3, 1.0, 1, 0.12)
    floater((1.62, -1.2, 3.2), 0.84, -0.42, -0.35, 0.7, 2, -0.15)
    spitter((0.62, -0.75, 0), 0.95, 0.3, 4)
    a, b = place((0.62, -0.75, 0), 0.95, 0.3) @ Vector((0, -0.78, 1.37)), Vector((-0.12, -3.9, 1.12))
    way = (b - a).normalized()
    for t, r in ((0.12, 0.05), (0.3, 0.075), (0.42, 0.035), (0.55, 0.09), (0.68, 0.04), (0.8, 0.07)):  # its venom flies in a curve
        p = a.lerp(b, t) + Vector((0, 0, 0.55 * t * (1 - t) * 2))
        loft(
            "venom",
            [(*(p + way * r * k), r * w) for k, w in ((-1.9, 0.1), (-0.8, 0.62), (0, 1), (0.75, 0.72), (1.05, 0.1))],
            M["slime"],
            20,
            18,
        )

    # light: the nest burns behind the queen, the elevator shines on his back
    light("AREA", (0, 15, 6.5), 2100, (1, 0.33, 0.06), 7, (0, 3, 5.2))
    light("AREA", (0.2, -1.6, 8.3), 460, (1, 0.86, 0.62), 1.6, (0.1, 2.8, 5.4))
    light("AREA", (-9, -1, 7), 520, (0.8, 0.3, 0.75), 4, (0, 3, 4.5))
    light("AREA", (8, -1, 5.5), 700, (0.5, 0.28, 1), 4, (0, 3, 4))
    light("AREA", (-1.6, -4.6, 5.2), 70, (0.95, 0.93, 1), 0.8, (-2.0, -0.8, 4.4))
    light("SPOT", (0, -7.4, 1.5), 420, (0.95, 0.93, 1), 0.3, (0, 3, 4.7), spot_size=0.5, spot_blend=0.95)
    light("SPOT", (-0.2, -7.7, 2.1), 285, (0.86, 0.95, 1), 0.18, HE + Vector((-0.05, 0, 1.15)), spot_size=0.62, spot_blend=0.8)
    light("POINT", (0, -7.1, 1.0), 32, (1, 0.88, 0.68), 0.25)
    light("AREA", (0.3, -7.5, 1.5), 30, (0.7, 0.8, 1), 0.8, (0, -5.7, 3.1))

    # two lamps that only shine on the glove with the tusk
    glove = bpy.data.collections.new("glove")
    for o in bpy.data.objects:
        if o.type == "MESH" and o.data.materials[:1] == [M["glove"]]:
            glove.objects.link(o)
    for at, energy, color, size in (((-1.5, -5.0, 2.75), 16, (1, 0.72, 0.42), 0.45), ((-2.1, -5.3, 1.5), 5, (0.7, 0.8, 1), 0.4)):
        light("AREA", at, energy, color, size, HE + Vector(holds["W"])).light_linking.receiver_collection = glove

    # fire and plasma light up what is near them. Their flames are painted later: only reflections see these balls
    muzzle = gun.matrix_world @ Vector((0, 0.72, 0))
    ahead = (gun.matrix_world.to_3x3() @ Vector((0, 1, 0))).normalized()
    fires = [
        dict(head=(-0.86, -3.45, 2.12), tail=(-1.62, -1.6, 3.0), r=0.17, energy=105),
        dict(head=(0.03, -4.6, 1.76), tail=(1.5, -1.9, 3.2), r=0.15, energy=80),
    ]
    for f in fires:
        ball("fire", f["head"], f["r"] * 0.55, M["fire"], 24).visible_camera = False
        light("POINT", f["head"], f["energy"], (1, 0.36, 0.07), 0.12)
    ball("flash", muzzle + ahead * 0.1, 0.075, M["plasma"], 20).visible_camera = False
    light("POINT", muzzle + ahead * 0.12, 75, (0.2, 0.5, 1), 0.07)
    light("POINT", hit + Vector((0, -0.45, 0.1)), 48, (0.3, 0.6, 1), 0.1)

    camera(*CAMERA)
    return dict(
        gun=seen(muzzle),
        hit=seen(hit),
        mouth=seen(Q @ Vector((0, -1.4, 4.25))),
        fire=[dict(head=seen(f["head"]), tail=seen(f["tail"]), r=f["r"]) for f in fires],
    )


def main(width=WIDTH, samples=22):
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "cover.json").write_text(json.dumps(build(), indent=1))
    s, layer = bpy.context.scene, bpy.context.view_layer
    layer.use_pass_mist = layer.use_pass_z = True
    s.world.mist_settings.start, s.world.mist_settings.depth, s.world.mist_settings.falloff = 4.5, 17, "LINEAR"
    i = s.render.image_settings
    i.media_type, i.file_format, i.color_depth = "MULTI_LAYER_IMAGE", "OPEN_EXR_MULTILAYER", "16"
    render(OUT / "cover.exr", width, round(width * HEIGHT / WIDTH), samples)


if __name__ == "__main__":
    main(*map(int, sys.argv[1:]))
