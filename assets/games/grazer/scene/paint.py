"""Turns the rendered chase into the cover: the maze disappears into the night, and there is the grain of an airbrush.

    python3 paint.py        reads chase.exr, writes cover.jpg
"""

import cv2
import numpy as np
import OpenEXR
from kit import OUT

NIGHT = (0.030, 0.012, 0.115)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def read(name):
    """the colors, and how far away everything is"""
    d = {}
    for part in OpenEXR.File(str(OUT / name), separate_channels=True).parts:
        d.update({n: c.pixels.astype(np.float32) for n, c in part.channels.items()})
    one = lambda end: next(v for k, v in d.items() if k.endswith(end))
    return np.dstack([one("Combined." + c) for c in "RGB"]), one("Depth.Z")


def main():
    im, far = read("chase.exr")
    h, w = far.shape
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    dark = np.maximum(smooth(21, 43, far) * 0.90, (1 - smooth(0.05, 0.30, y / h)) * 0.97)[..., None]  # in the distance, and behind the lettering
    v = np.maximum(im * (1 - dark) + np.array(NIGHT, np.float32) * dark, 0) * 1.12
    film = np.clip(v * (2.51 * v + 0.03) / (v * (2.43 * v + 0.59) + 0.14), 0, 1)  # soft highlights
    im = np.clip(film * 0.55 + np.clip(v, 0, 1) * 0.45, 0, 1) ** (1 / 2.2)
    corner = np.hypot((x / w - 0.5) * 1.05, (y / h - 0.55) * 0.95) * 1.25
    im *= (1 - 0.22 * smooth(0.50, 0.95, corner))[..., None]
    gray = (im @ np.array((0.3, 0.59, 0.11), np.float32))[..., None]
    im = np.clip(gray + (im - gray) * 1.10, 0, 1)
    grain = cv2.GaussianBlur(np.random.default_rng(8).standard_normal((h, w)).astype(np.float32), (0, 0), max(0.5, 0.75 * w / 1650))
    im = np.clip(im + grain[..., None] / grain.std() * 0.011, 0, 1)
    cv2.imwrite(str(OUT / "cover.jpg"), (im[..., ::-1] * 255 + 0.5).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 92])


if __name__ == "__main__":
    main()
