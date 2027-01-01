"""The modelling kit of all boxes, and the folders of this one."""

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
OUT = ROOT / "build/output/grazer"  # everything that is made goes there. Git does not look at it
sys.path.append(str(ROOT / "assets/common"))
from modelkit import *
