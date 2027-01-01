"""Turns the render into the painting on the front of the box.

    python3 paint.py [width height]         2475 2730 without them

reads cover.exr and cover.json, which cover.py has made, and writes cover.jpg: haze between the pillars, fire and plasma,
a film curve, brush strokes, sparks. The brush is a C program (brush.c), so there has to be a C compiler (cc).
"""

import ctypes
import json
import subprocess
import sys
import cv2
import numpy as np
import OpenEXR
from effects import PLASMA, Effects, smooth, sparks
from kit import HERE, OUT

blur = lambda a, s: cv2.GaussianBlur(a, (0, 0), s)
color = lambda *c: np.array(c, np.float32)
gray = lambda im: (im @ color(0.3, 0.59, 0.11))[..., None]


def load(width, height):
    """the render in this size: linear colors, haze (0 near, 1 far), distance in meters"""
    d = {}
    for part in OpenEXR.File(str(OUT / "cover.exr"), separate_channels=True).parts:
        d.update({name: c.pixels.astype(np.float32) for name, c in part.channels.items()})
    one = lambda end: next(v for k, v in d.items() if k.endswith(end))
    size = lambda a, how: cv2.resize(a, (width, height), interpolation=how)
    rgb = np.dstack([one("Combined." + c) for c in "RGB"])
    return np.maximum(size(rgb, cv2.INTER_CUBIC), 0), size(one("Mist.Z"), cv2.INTER_LINEAR), size(one("Depth.Z"), cv2.INTER_LINEAR)


def haze(im, mist, x, y):
    """a furnace behind the queen, violet at the sides, and rays between the shapes"""
    h, w = mist.shape
    cx, cy = 0.505, 0.36
    d = np.sqrt((x - cx) ** 2 + ((y - cy) * h / w) ** 2)
    t = smooth(0, 0.62, d)[..., None]
    a, b, c = color(2.1, 0.86, 0.24), color(1.25, 0.26, 0.075), color(0.2, 0.035, 0.17)
    fog = np.where(t < 0.45, a + (b - a) * t / 0.45, b + (c - b) * (t - 0.45) / 0.55)
    fog *= (1 - 0.55 * smooth(0.55, 0.95, y))[..., None]
    a = (0.93 * smooth(0.47, 0.86, mist) + 0.1 * smooth(0.2, 0.47, mist))[..., None]
    im = im * (1 - a) + fog * a
    # the rays: what is bright and far away, smeared away from the light
    far = (smooth(0.47, 0.8, mist) * np.exp(-((d / 0.3) ** 2))).astype(np.float32)
    rays, n = np.zeros_like(far), 48
    for i in range(n):
        s = 1 - 0.62 * i / n
        rays += cv2.warpAffine(
            far, np.float32([[1 / s, 0, cx * w * (1 - 1 / s)], [0, 1 / s, cy * h * (1 - 1 / s)]]), (w, h), flags=cv2.INTER_LINEAR
        ) * (1 - i / n)
    return im + (rays / n * 2)[..., None] * color(1, 0.36, 0.08) * 0.55 * (0.22 + 0.78 * smooth(0.45, 0.6, mist))[..., None]


def fight(im, distance, places, x, y):
    """two balls of fire, and the plasma gun: flash, lightning, hit"""
    e = Effects(im, distance)
    h, w = distance.shape
    k = e.k
    at = lambda p: np.array((p[0] * w, p[1] * h))
    # the second fire passes behind the raised arm at the right, or its claw would look cut off
    arm = (distance < 6.95) & (x > 0.60) & (x < 0.735) & (y > 0.30) & (y < 0.50)
    behind = np.where(arm, 0, distance)
    for i, f in enumerate(places["fire"]):
        head, tail, d = at(f["head"]), at(f["tail"]), f["head"][2]
        r = f["r"] / (d * 0.9326) * h  # the camera sees 0.9326 m from top to bottom at a distance of 1 m
        e.glow(head, r * 4.5, (0.75, 0.2, 0.03), d, 2.6)
        e.distance = behind if i == 1 else distance
        e.flame(head, tail, r, d, 1 + i * 3, 0.94)
        e.distance = distance
    gun, hit, d0, d1 = at(places["gun"]), at(places["hit"]), places["gun"][2], places["hit"][2]
    length = np.linalg.norm(hit - gun)
    u = (hit - gun) / length
    e.glow(hit, 240 * k, (0.03, 0.12, 0.4), d1 - 0.6, 2.2)
    e.glow(gun, 230 * k, (0.08, 0.3, 0.9), d0 - 0.6, 2.2)
    for i in range(3):
        e.arc(gun + u * 18 * k, hit, 34 * k, min(d0, d1) - 0.4, 11 + i, 1.4 if i else 2.2, (0.9, 2.6, 5.4))
    for q, r in ((0.3, 20), (0.62, 24)):
        c = gun + u * length * q
        e.flame(c, c - u * r * 7 * k, r * k * 1.15, min(d0, d1) - 0.4, 20 + int(q * 10), 1.05, PLASMA, 0.55, False)
    e.burst(gun + u * 14 * k, 74 * k, d0 - 0.5, 5, 10, heat=1.1, aim=np.arctan2(u[1], u[0]))
    e.burst(hit, 118 * k, d1 - 0.75, 9, 13, heat=0.72)
    rng = np.random.default_rng(3)
    for i in range(6):
        a = rng.uniform(-np.pi, np.pi)
        e.arc(
            hit,
            hit + np.array([np.cos(a), np.sin(a)]) * rng.uniform(90, 170) * k,
            26 * k,
            d1 - 0.75,
            40 + i,
            1.3,
            (0.6, 1.9, 4.2),
            5,
            False,
        )
    e.glow(at(places["mouth"]), 120 * k, (1.5, 0.5, 0.09), places["mouth"][2] - 0.6)


def film(im, exposure=0.72):
    """glow around everything bright, then a curve that keeps color in the lights, cool shadows, dark corners"""
    h, w = im.shape[:2]
    k = w / 1650
    top = im.max(2)
    bright = np.minimum(im * np.clip((top - 1.4) / np.maximum(top, 1e-6), 0, 1)[..., None], 14).astype(np.float32)
    for size, weight in ((6, 0.352), (18, 0.242), (55, 0.154), (140, 0.088)):
        im = im + blur(bright, size * k) * weight
    v = im * exposure
    im = np.clip(v * (2.51 * v + 0.03) / (v * (2.43 * v + 0.59) + 0.14), 0, 1)
    g = gray(im)
    im = g + (im - g) * 1.1 + (1 - smooth(0, 0.4, g)) * color(0.0072, 0, 0.0264)
    im = np.clip(im, 0, 1) ** (1 / 2.2)
    return np.clip(im + 0.033 * np.sin((im - 0.5) * 2 * np.pi), 0, 1)


def brush(im, radius):
    """strokes that follow the shapes: a Kuwahara filter along the direction of the edges"""
    library = OUT / "brush.so"
    source = HERE / "brush.c"
    if not library.exists() or library.stat().st_mtime < source.stat().st_mtime:
        cc = ["cc", "-O3", "-ffast-math", "-shared", "-fPIC", "-o", library, source, "-lm"]
        if subprocess.run([*cc, "-fopenmp"], stderr=subprocess.DEVNULL).returncode:  # all cores, if the compiler can do that
            subprocess.run(cc, check=True)
    f = ctypes.CDLL(str(library)).brush
    field = np.ctypeslib.ndpointer(np.float32, flags="C")
    f.argtypes = [field] * 4 + [ctypes.c_int, ctypes.c_int, ctypes.c_float, ctypes.c_float, field]
    h, w = im.shape[:2]
    g = gray(im)[..., 0]
    gx, gy = cv2.Sobel(g, cv2.CV_32F, 1, 0), cv2.Sobel(g, cv2.CV_32F, 0, 1)
    size = 2 * max(0.6, w / 1650)
    a, b, c = blur(gx * gx, size), blur(gx * gy, size), blur(gy * gy, size)
    d = np.sqrt((a - c) ** 2 + 4 * b * b)
    l1, l2 = 0.5 * (a + c + d), 0.5 * (a + c - d)
    tx, ty = l1 - a, -b
    n = np.sqrt(tx * tx + ty * ty)
    tx, ty = np.where(n > 1e-9, tx / (n + 1e-12), 0), np.where(n > 1e-9, ty / (n + 1e-12), 1)
    thin = np.where(l1 + l2 > 1e-9, (l1 - l2) / (l1 + l2 + 1e-12), 0)
    out = np.zeros_like(im)
    f(*(np.ascontiguousarray(v, np.float32) for v in (im, tx, ty, thin)), w, h, radius, 8.0, out)
    return out


def last_sparks(shape, places):
    """in front of the paint, sharp ones and some that are so near that they are out of focus"""
    h, w = shape
    k = w / 1650
    at = lambda p: (p[0] * w, p[1] * h)
    orange, blue = (1, 0.5, 0.12), (0.5, 0.8, 1)
    items = []
    for f in places["fire"]:
        (ax, ay), (bx, by) = at(f["head"]), at(f["tail"])
        items.append((ax * 0.55 + bx * 0.45, ay * 0.55 + by * 0.45, 46, (80 * k, 46 * k), (np.sign(bx - ax) * 0.6, -0.5), 26, orange, 1.7))
        items.append((ax, ay, 16, (54 * k, 54 * k), (0, -0.6), 22, (1, 0.7, 0.3), 1.6))
    items.append((*at(places["hit"]), 60, (80 * k, 72 * k), (0.3, -0.2), 32, blue, 1.6))
    items.append((*at(places["gun"]), 26, (38 * k, 34 * k), (0.9, -0.2), 30, blue, 1.5))
    items.append((w * 0.5, h * 0.55, 150, (w * 0.33, h * 0.26), (0.15, -0.8), 14, (0.95, 0.42, 0.1), 1.5))
    items.append((w * 0.5, h * 0.8, 60, (w * 0.36, h * 0.12), (0.1, -0.9), 12, orange, 1.5))
    s = sparks(shape, k, items, 5)
    rng = np.random.default_rng(12)
    for _ in range(15):
        x, y, r = rng.uniform(0.03, 0.97) * w, rng.uniform(0.3, 0.97) * h, rng.uniform(5, 17) * k
        b = np.zeros((h, w), np.float32)
        cv2.circle(b, (int(x * 8), int(y * 8)), int(r * 8), 1.0, -1, cv2.LINE_AA, 3)
        s += blur(b, max(0.8, 1.6 * k))[..., None] * color(0.95, 0.42, 0.1) * rng.uniform(0.07, 0.22)
    return s


def main(width=2475, height=2730):
    places = json.loads((OUT / "cover.json").read_text())
    im, mist, distance = load(width, height)
    k = width / 1650
    y, x = np.mgrid[0:height, 0:width].astype(np.float32)
    x, y = x / width, y / height
    im = haze(im, mist, x, y).astype(np.float32)
    fight(im, distance, places, x, y)
    im = film(im)
    corner = np.sqrt(((x - 0.5) * 1.05) ** 2 + ((y - 0.52) * 0.95) ** 2) * 1.25
    im = np.clip(im * (1 - 0.32 * smooth(0.55, 0.95, corner))[..., None], 0, 1).astype(np.float32)
    detail = im - blur(im, 1.6 * max(0.6, k))
    im = np.clip(brush(im, max(1.5, 4.5 * k)) * 0.82 + im * 0.18 + detail * 0.35, 0, 1)
    im = 1 - (1 - im) * (1 - np.clip(last_sparks((height, width), places), 0, 1))
    grain = blur(np.random.default_rng(1).standard_normal((height, width)).astype(np.float32), max(0.5, 0.8 * k))
    im = np.clip(im + (grain / grain.std() * 0.011)[..., None], 0, 1)
    cv2.imwrite(str(OUT / "cover.jpg"), (im * 255 + 0.5).astype(np.uint8)[..., ::-1], [cv2.IMWRITE_JPEG_QUALITY, 92])


if __name__ == "__main__":
    main(*map(int, sys.argv[1:]))
