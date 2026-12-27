"""The sky over the island, cut from a photograph of a real one into the faces of a box.

    python day_sky.py <picture> <folder to write to>

The picture is `kloofendal_48d_partly_cloudy_puresky`, tone-mapped, from Poly Haven (CC0,
by Greg Zaal). Turned until the sun behind its clouds is where Roblox puts its own in the
late afternoon. Under the horizon it is plain haze, because the sea is drawn there.
"""
import sys, os
import numpy as np
from PIL import Image

Image.MAX_IMAGE_PIXELS = None
SRC, OUT = sys.argv[1], sys.argv[2]
N = 1024
# Where the sun is: in the photograph, and over the island at about twenty to five.
SUN_IN_PICTURE = 0.594
SUN_OVER_ISLAND = np.radians(float(sys.argv[3]) if len(sys.argv) > 3 else 265.0)

picture = Image.open(SRC).convert("RGB").resize((4096, 2048), Image.LANCZOS)
sky = np.asarray(picture, dtype=np.float32) / 255
H, W, _ = sky.shape
s = (np.arange(N) + 0.5) / N * 2 - 1
u, v = np.meshgrid(s, s)
one = np.ones_like(u)
# Which way each point of each face looks. Found by trying in Studio: Rt is towards -X.
FACES = {
    "Ft": (u, -v, -one),
    "Bk": (-u, -v, one),
    "Rt": (-one, -v, -u),
    "Lf": (one, -v, u),
    "Up": (-v, one, -u),
}


def look(x, y, z):
    length = np.sqrt(x * x + y * y + z * z)
    azimuth = np.arctan2(x, -z) - SUN_OVER_ISLAND + SUN_IN_PICTURE * 2 * np.pi
    height = np.arcsin(y / length)
    px = (azimuth / (2 * np.pi)) % 1 * W - 0.5
    # The last degree above the horizon is a mirror line in the photograph.
    py = (0.5 - np.maximum(height, np.radians(1.2)) / np.pi) * H - 0.5
    x0, y0 = np.floor(px).astype(int), np.floor(py).astype(int)
    fx, fy = (px - x0)[..., None], (py - y0)[..., None]
    y1 = np.clip(y0 + 1, 0, H - 1)
    y0 = np.clip(y0, 0, H - 1)
    top = sky[y0, x0 % W] * (1 - fx) + sky[y0, (x0 + 1) % W] * fx
    low = sky[y1, x0 % W] * (1 - fx) + sky[y1, (x0 + 1) % W] * fx
    return top * (1 - fy) + low * fy, height


def grade(c, height):
    # The camera saw violet where the eye sees blue. The clouds are white already.
    blue = np.clip((c[..., 2] - c[..., 0]) * 2.6, 0, 1)[..., None]
    c = c * (1 + blue * np.array([-0.16, 0.07, 0.03], dtype=np.float32))
    c = c * np.array([1.02, 0.985, 0.995], dtype=np.float32)
    grey = (c @ np.array([0.3, 0.59, 0.11], dtype=np.float32))[..., None]
    c = grey + (c - grey) * 1.08
    c = np.clip(c, 0, 1) ** 0.86
    # Paler towards the horizon, as air is, and plain below it.
    haze = np.array([0.74, 0.82, 0.9], dtype=np.float32)
    up = np.clip(np.degrees(height) / 16, 0, 1)[..., None]
    pale = 0.62 * (1 - up) ** 1.6
    c = c * (1 - pale) + haze * pale
    under = np.clip(-np.degrees(height) / 1.5, 0, 1)[..., None]
    return c * (1 - under) + haze * under


os.makedirs(OUT, exist_ok=True)
for name, (x, y, z) in FACES.items():
    colour, height = look(x, y, z)
    colour = grade(colour, height)
    Image.fromarray((np.clip(colour, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"{OUT}/DaySky{name}.png", optimize=True)
