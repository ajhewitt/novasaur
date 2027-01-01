"""The modelling kit of all boxes, and the folders of this one."""

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
IMAGES = HERE.parent / "images"
FONTS = HERE.parent / "fonts"
OUT = HERE.parents[3] / "build/output/pest-ctrl"  # everything that is made goes there. Git does not look at it
sys.path.append(str(HERE.parents[2] / "common"))
from modelkit import *

# Blender seeds this kind of noise with the clock. This is the second in which the cover of the box was made, so the pillars,
# the ceiling and the legs of the insects get exactly the same bumps again.
noise.seed_set(1798650955)
