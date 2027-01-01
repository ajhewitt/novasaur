"""Fire, plasma and sparks, painted into the picture.

Colors are linear and can be brighter than white: the glow around bright places comes later. Everything has a distance
and disappears behind what is nearer.
"""

import cv2
import numpy as np


def clouds(n=1024, octaves=7, rough=0.55, seed=0):
    """a square of noise, its edges fit together"""
    r = np.random.default_rng(seed)
    a = np.zeros((n, n), np.float32)
    weight, total = 1, 0
    for k in range(octaves):
        m = 8 << k
        if m > n:
            break
        g = np.pad(r.standard_normal((m, m)).astype(np.float32), 2, mode="wrap")
        b = cv2.resize(g, None, fx=n / m, fy=n / m, interpolation=cv2.INTER_CUBIC)
        c = int(2 * n / m)
        a += b[c : c + n, c : c + n] * weight
        total += weight * weight
        weight *= rough
    return a / np.sqrt(total)


NOISE = clouds(seed=1), clouds(seed=2), clouds(seed=3, rough=0.7)


def noise(i, x, y):
    place = lambda v: ((v * 128) % 1024).astype(np.float32)
    return cv2.remap(NOISE[i], place(x), place(y), cv2.INTER_LINEAR, borderMode=cv2.BORDER_WRAP)


def smooth(a, b, x):
    """0 below a, 1 above b, and a smooth way between them"""
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ramp(t, stops):
    t = np.clip(t, 0, 1)
    return np.dstack([np.interp(t, [s[0] for s in stops], [s[1][k] for s in stops]) for k in range(3)]).astype(np.float32)


FIRE = [
    (0, (0, 0, 0)),
    (0.12, (0.10, 0.004, 0)),
    (0.32, (0.95, 0.07, 0.004)),
    (0.55, (3.2, 0.62, 0.035)),
    (0.78, (7, 2.7, 0.32)),
    (1, (13, 9, 3.6)),
]
PLASMA = [(0, (0, 0, 0)), (0.15, (0, 0.02, 0.12)), (0.4, (0.04, 0.35, 1.7)), (0.7, (0.7, 2.8, 6.5)), (1, (9, 12, 15))]


class Effects:
    """image: height × width × 3, changed in place. distance: height × width, in meters. Places are in pixels"""

    def __init__(self, image, distance):
        self.image, self.distance = image, distance
        self.h, self.w = distance.shape
        self.k = self.w / 1650  # sizes are given for a picture of this width

    def area(self, x0, y0, x1, y1):
        x0, y0, x1, y1 = max(0, int(x0)), max(0, int(y0)), min(self.w, int(x1) + 1), min(self.h, int(y1) + 1)
        return np.s_[y0 : max(y0, y1), x0 : max(x0, x1)]

    def grid(self, area):
        y, x = np.mgrid[area].astype(np.float32)
        return x, y

    def visible(self, area, d, soft=0.25):
        m = (self.distance[area] > d - soft).astype(np.float32)
        return cv2.GaussianBlur(m, (0, 0), max(0.6, 1.1 * self.k))[..., None]

    def add(self, area, color, d):
        self.image[area] += color * self.visible(area, d)

    def cover(self, area, alpha, d, color):
        a = np.clip(alpha[..., None] * self.visible(area, d), 0, 1)
        self.image[area] = self.image[area] * (1 - a) + np.array(color, np.float32) * a

    def flame(self, head, tail, r, d, seed=0, heat=1.0, colors=FIRE, wild=1.0, smoke=True):
        """a ball of fire with radius r that trails away to tail"""
        (hx, hy), (tx, ty) = head, tail
        length = np.hypot(tx - hx, ty - hy)
        ux, uy = (tx - hx) / length, (ty - hy) / length
        m = r * 2.6
        area = self.area(min(hx, tx) - m, min(hy, ty) - m, max(hx, tx) + m, max(hy, ty) + m)
        x, y = self.grid(area)
        if not x.size:
            return
        x, y = x - hx, y - hy
        a, v = (x * ux + y * uy) / r, (-x * uy + y * ux) / r  # along the trail and across it
        t = np.clip(a * r / length, 0, 1)
        n1 = noise(0, a * 0.42 - seed * 3.1, v * 0.55 + seed)
        n2 = noise(1, a * 0.95 - seed * 5.3, v * 1.2 + seed * 2)
        n3 = noise(2, a * 0.9 + seed * 7, v * 2.6)
        v2 = v + (n1 * 0.42 + n2 * 0.2) * wild * (0.12 + 1.5 * t)
        a2 = a + (n2 * 0.3 + n1 * 0.25) * wild * (0.15 + 0.8 * t)
        width = 1.12 * (1 - t) ** 0.75 * (1 + 0.16 * n1) + 0.05
        front = np.where(a2 < 0, np.hypot(a2, v2), np.abs(v2) / np.maximum(width, 0.05))
        licks = 0.62 + 0.38 * np.clip(0.5 + n3 * 0.62 - t * 0.5, 0, 1.3)
        glow = np.clip(1 - front, 0, 1) ** 0.72 * (1 - t) ** 0.55 * licks * 1.18 * heat
        core = np.exp(-((a * 1.02) ** 2 + v**2) * 1.9) * 1.05 * heat
        glow = np.maximum(glow, core * (1 + 0.06 * n2))
        if smoke:
            around = np.where(a2 < 0, np.hypot(a2, v2) / 1.5, np.abs(v2) / np.maximum(width * 1.7 + 0.25, 0.05))
            around = np.clip(1 - around, 0, 1) * (1 - t) ** 0.5
            self.cover(area, smooth(0.05, 0.6, around * (1.1 + n1 * 0.4)) * 0.62, d, (0.045, 0.006, 0.02))
            self.cover(area, smooth(0.03, 0.3, glow) * 0.95, d, (0.1, 0.006, 0))
        self.add(area, ramp(glow, colors), d)

    def glow(self, p, r, color, d, power=2.0):
        """light around a place"""
        area = self.area(p[0] - r, p[1] - r, p[0] + r, p[1] + r)
        x, y = self.grid(area)
        if x.size:
            self.add(area, (np.clip(1 - np.hypot(x - p[0], y - p[1]) / r, 0, 1) ** power)[..., None] * np.array(color, np.float32), d)

    def burst(self, p, r, d, seed=0, rays=9, colors=PLASMA, heat=1.0, aim=None, spread=1.0):
        """a flash with rays, all around or towards the angle aim"""
        area = self.area(p[0] - r * 1.6, p[1] - r * 1.6, p[0] + r * 1.6, p[1] + r * 1.6)
        x, y = self.grid(area)
        x, y = (x - p[0]) / r, (y - p[1]) / r
        a, q = np.arctan2(y, x), np.hypot(x, y)
        rng = np.random.default_rng(seed)
        star = np.zeros_like(q)
        for _ in range(rays):
            t = rng.uniform(-np.pi, np.pi) if aim is None else aim + rng.normal(0, spread)
            length, width = rng.uniform(0.45, 1.45), rng.uniform(0.05, 0.13)
            off = np.abs((a - t + np.pi) % (2 * np.pi) - np.pi)
            ray = np.exp(-((off * (q + 0.12) / (width * np.clip(1 - q / length, 0.02, 1))) ** 2)) * np.clip(1 - q / length, 0, 1) ** 0.7
            star = np.maximum(star, ray)
        n1 = noise(0, x * 1.4 + seed, y * 1.4)
        core = np.exp(-((q / (0.36 * (1 + 0.22 * n1))) ** 2)) * 1.25
        glow = np.maximum(star * 0.85 * (1 + 0.2 * n1), core) * heat + np.exp(-((q / 0.75) ** 2)) * 0.2
        self.add(area, ramp(glow, colors), d)

    def arc(self, p, q, wild, d, seed=0, width=2.0, color=(1.2, 3.4, 7.0), steps=6, fork=True):
        """lightning from p to q: every step breaks each piece in two and moves its middle"""
        rng = np.random.default_rng(seed)
        line, amount = [np.array(p, float), np.array(q, float)], wild
        for _ in range(steps):
            finer = [line[0]]
            for a, b in zip(line, line[1:]):
                e = b - a
                finer += [(a + b) / 2 + np.array([-e[1], e[0]]) / (np.linalg.norm(e) + 1e-9) * rng.normal(0, amount), b]
            line = finer
            amount *= 0.55
        P = np.array(line)
        layer = np.zeros((self.h, self.w), np.float32)
        cv2.polylines(layer, [np.round(P * 8).astype(np.int32)], False, 1.0, max(1, int(round(width * self.k))), cv2.LINE_AA, 3)
        m = (36 * width + 30) * self.k
        area = self.area(P[:, 0].min() - m, P[:, 1].min() - m, P[:, 0].max() + m, P[:, 1].max() + m)
        u = layer[area]
        g = u * 3.5
        for size, weight in ((max(0.8, 2.2 * width * self.k), 1.2), (max(1.0, 8 * width * self.k), 0.7)):
            g = g + cv2.GaussianBlur(u, (0, 0), size) * weight
        self.add(area, g[..., None] * np.array(color, np.float32) * 0.8, d)
        if fork and steps > 3:
            for i in range(3):
                k = int(rng.integers(len(P) // 5, len(P) * 4 // 5))
                e = P[-1] - P[0]
                v = np.array([-e[1], e[0]]) * rng.choice([-1, 1]) * rng.uniform(0.12, 0.3) + e * 0.15
                self.arc(P[k], P[k] + v, wild * 0.4, d, seed * 10 + i, width * 0.6, color, 4, False)


def sparks(shape, k, items, seed=0):
    """Crisp streaks for a finished picture. items: [(x, y, how many, (spread x, y), (direction x, y), length, color, width)]"""
    h, w = shape
    out = np.zeros((h, w, 3), np.float32)
    rng = np.random.default_rng(seed)
    at = lambda p: tuple(int(z * 8) for z in p)
    for x, y, n, spread, way, length, color, size in items:
        layer = np.zeros((h, w), np.float32)
        for _ in range(n):
            a = np.array([x, y]) + rng.normal(0, 1, 2) * np.array(spread)
            d = np.array(way) + rng.normal(0, 0.55, 2)
            l = length * rng.uniform(0.15, 1) * k
            bright = rng.uniform(0.35, 1.0) ** 2
            cv2.line(layer, at(a), at(a + d * l), float(bright), max(1, int(round(size * k * rng.uniform(0.5, 1.35)))), cv2.LINE_AA, 3)
        glow = layer + cv2.GaussianBlur(layer, (0, 0), 2.2 * k) * 0.9 + cv2.GaussianBlur(layer, (0, 0), 7 * k) * 0.8
        out += glow[..., None] * np.array(color, np.float32)
    return out
