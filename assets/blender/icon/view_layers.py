"""Shows the raw layers of one shot side by side, to check a pose before it is painted.

    ~/kaiju-ci/py/bin/python icon/view_layers.py <out folder>/<shot>.npz
"""
import sys
import numpy as np
from PIL import Image

path = sys.argv[1]
d = np.load(path)
srgb = lambda x: (np.clip(x, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)
a = d["rgba"][..., 3:]
tiles = [
    srgb(d["rgba"][..., :3] + (1 - a) * 0.18),
    srgb(d["color"]),
    srgb(d["light"] / 4),
    srgb(d["normal"] * 0.5 + 0.5),
]
Image.fromarray(np.concatenate(tiles, 1)).save(path.replace(".npz", "_layers.png"))
