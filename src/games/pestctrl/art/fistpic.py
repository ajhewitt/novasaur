# his fist from a photo (photo/fist.png) -> 30 rows of 25 dots BBGGGRRR, 0 = transparent. A dot is 4 x 6.
# outline and light come from the photo. What is thinner than a dot there, the gaps between the fingers, is drawn on top of it, as wide as a dot
import os, numpy as np
from PIL import Image
from scipy import ndimage as nd

RAMP = [(2, 1, 0), (3, 1, 0), (4, 2, 0), (5, 3, 1), (6, 4, 1), (7, 5, 1), (7, 6, 2)]  # skin, dark to light: red, green, blue as the board has them
LUM = np.array([0.3 * r * 255 / 7 + 0.59 * g * 255 / 7 + 0.11 * b * 85 for r, g, b in RAMP])
code = lambda c: c[2] << 6 | c[1] << 3 | c[0]
PHOTO = os.path.dirname(os.path.abspath(__file__)) + "/photo/fist.png"
W, H, SX, SY = 25, 30, 11.2, 16.8
X0, Y0 = 72, 78  # a dot is 11.2 x 16.8 points of the photo
KNUCK = [(180, 120, 20, 22), (229, 122, 20, 22), (279, 146, 17, 20), (319, 170, 15, 20)]  # the four knuckles: middle, radii
GAPS = [
    [(200.8, 92), (200.8, 136)],
    [(256.8, 108), (256.8, 152)],
    [(301.6, 134), (301.6, 172)],
    [(163, 96), (140, 128), (128, 168), (121, 210), (114, 246)],
]  # between the fingers, and the thumb
BACK = [[(212, 150), (205, 235)], [(262, 170), (250, 250)], [(306, 190), (296, 262)]]  # faint: the sinews of the back of the hand


def fist(
    p=PHOTO, dark=122, light=232, bump=0.38, gap=0.6, back=0.12, edgef=0.5, thumb=0.62, sleeve=10
):  # at rest the first 12 rows are to be seen, at the end of a blow 24
    a = np.asarray(Image.open(p).convert("RGB")).astype(float)
    d = a.max(2) - a.min(2)
    m = nd.binary_closing((d > 26) & (a[..., 0] > a[..., 2] + 18), iterations=3)
    l, n = nd.label(m)
    m = nd.binary_fill_holes(l == 1 + np.argmax(nd.sum(m, l, range(1, n + 1))))
    y = 0.3 * a[..., 0] + 0.59 * a[..., 1] + 0.11 * a[..., 2]
    f = m.astype(float)
    y = nd.gaussian_filter(y * f, 11) / np.maximum(nd.gaussian_filter(f, 11), 1e-3)
    lo, hi = np.percentile(y[m], (3, 97))
    y = np.clip((y - lo) / (hi - lo), 0, 1) * 0.72 + 0.1
    yy, xx = np.mgrid[: a.shape[0], : a.shape[1]]
    K = np.zeros_like(y)
    for cx, cy, rx, ry in KNUCK:
        y += bump * np.exp(-(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2))

    def line(pts, s, w):
        nonlocal K
        k = np.zeros_like(y)
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            L = np.hypot(x1 - x0, y1 - y0)
            t = np.clip(((xx - x0) * (x1 - x0) + (yy - y0) * (y1 - y0)) / L / L, 0, 1)
            k = np.maximum(k, np.clip(1.25 - np.hypot((xx - x0 - t * (x1 - x0)), (yy - y0 - t * (y1 - y0)) * 0.8) / w * 0.5, 0, 1))
        K = np.maximum(K, s * k)

    for g in BACK:
        line(g, back, 9)
    for i, g in enumerate(GAPS):
        line(g, gap if i < 3 else thumb, 5.8)
    s = (
        lambda v: np.asarray(
            Image.fromarray(v.astype(np.float32)).transform((W * 8, H * 12), Image.EXTENT, (X0, Y0, X0 + W * SX, Y0 + H * SY), Image.BILINEAR)
        )
        .reshape(H, 12, W, 8)
        .mean((1, 3))
    )
    c = s(f)
    v = s(np.where(m, y, 0)) / np.maximum(c, 0.2)
    on = c > 0.5
    n = np.pad(on, 1)
    on &= n[1:-1, :-2] | n[1:-1, 2:]
    n = np.pad(on, 1)
    edge = on & ~(n[1:-1, :-2] & n[1:-1, 2:] & n[:-2, 1:-1])
    t = (dark + np.clip(v, 0, 1) * (light - dark)) * np.where(edge, edgef + 0.1 * np.linspace(0, 1, W)[None], 1 - s(K))
    o = np.zeros((H, W), int)
    for r in range(H):
        for x in range(W):
            if on[r, x]:
                o[r, x] = code(RAMP[int(np.argmin(abs(LUM - t[r, x])))])
    q = np.where(on[H - sleeve])[0]
    a0, b0 = q.min() - 1, min(W - 1, q.max() + 1)  # the sleeve of his overall
    o[H - sleeve :] = 0
    for r in range(H - sleeve, H):
        for x in range(max(0, a0), b0 + 1):
            u = (x - a0) / (b0 - a0)
            e = x in (a0, b0)
            k = r - H + sleeve
            o[r, x] = code(
                ((4, 3, 0) if e else (7, 7, 2) if 0.15 < u < 0.55 else (6, 5, 0))
                if k == 0
                else (
                    ((3, 2, 0) if e or u > 0.8 else (5, 4, 0))
                    if k == 1
                    else (3, 2, 0) if e else (7, 7, 1) if 0.2 < u < 0.4 else (7, 6, 0) if u < 0.62 else (5, 4, 0) if u < 0.84 else (4, 3, 0)
                )
            )
    return o
