"""An example for a new picture out of the same parts: the queen and two biters, for the top of a page or a slide.

python3 banner.py        banner.png, with a transparent background
"""

import math
import materials
from beetles import biter
from kit import OUT, camera, light, place, render, reset, transparent
from queen import queen

s = reset((0.09, 0.06, 0.10))
materials.build()
queen(place((0, 0, 0), 1, math.radians(-30)))
biter((-3.9, -2.5, 0), 1.2, math.radians(20), step=0.8, seed=1)
biter((4.3, -2.0, 0), 1.2, math.radians(-25), step=-0.7, seed=2)
light("AREA", (-7, -10, 10), 2600, (1, 0.93, 0.85), 5, (0, 0, 4))
light("AREA", (7, 6, 7), 3800, (1, 0.36, 0.12), 5, (0, 0, 4))
camera((0, -17, 3), (0, 0, 3.55), 33)
transparent(s)
OUT.mkdir(parents=True, exist_ok=True)
render(OUT / "banner.png", 1600, 900, 48)
