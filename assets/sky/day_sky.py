"""The sky over the island, cut from a photograph of a real one into the faces of a box.

    python day_sky.py <picture> <folder to write to> [day | evening | night]

The pictures are `kloofendal_48d_partly_cloudy_puresky` for the day and
`kloppenheim_06_puresky` for the evening and the night, tone-mapped, from Poly Haven (CC0, by Greg Zaal).
Turned until the sun in them is where Roblox puts its own late in the afternoon. Under the
horizon it is plain haze, because the sea is drawn there.
"""
import sys, os
import numpy as np
from PIL import Image

Image.MAX_IMAGE_PIXELS = None
SRC, OUT = sys.argv[1], sys.argv[2]
TIME = (sys.argv[3:] or ["day"])[0]
N = 1024
# Where the sun is: in the photograph, and over the island from twenty to five onwards.
SUN_IN_PICTURE = 0.594 if TIME == "day" else 0.606
SUN_OVER_ISLAND = np.radians(265.0)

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


def evening(c, height, x, y, z):
    """Gold round the sun and along the horizon, rose on the far side, blue overhead."""
    length = np.sqrt(x * x + y * y + z * z)
    sun = np.array([np.sin(SUN_OVER_ISLAND), 0.1, -np.cos(SUN_OVER_ISLAND)])
    towards = (x * sun[0] + y * sun[1] + z * sun[2]) / length / np.linalg.norm(sun)
    near = np.clip(towards * 0.5 + 0.5, 0, 1)[..., None].astype(np.float32)
    up = np.clip(np.degrees(height) / 50, 0, 1)[..., None]
    c = np.clip(c, 0, 1) ** 0.84
    # What is bright is cloud, and the low sun colours it.
    light = c.max(axis=-1, keepdims=True)
    gold, rose = np.array([1.0, 0.66, 0.3], np.float32), np.array([1.0, 0.62, 0.54], np.float32)
    lamp = rose + (gold - rose) * near ** 1.5
    warmth = np.clip((c[..., :1] / np.maximum(c[..., 2:], 0.01) - 0.55) * 1.7, 0, 1) * (0.92 - 0.35 * up)
    c = c * (1 - warmth) + light * lamp * 1.14 * warmth
    low = np.array([0.9, 0.56, 0.47], np.float32) * (1 - near) + np.array([1.0, 0.7, 0.32], np.float32) * near
    haze = 0.86 * np.clip(1 - np.degrees(height) / 24, 0, 1)[..., None] ** 1.9
    c = c * (1 - haze) + low * haze
    # The sun itself, with a glow round it.
    away = np.degrees(np.arccos(np.clip(towards, -1, 1)))[..., None].astype(np.float32)
    glow = np.clip(1 - away / 34, 0, 1) ** 2.6 * 0.85
    c = c * (1 - glow) + np.array([1.0, 0.88, 0.58], np.float32) * glow
    disc = np.clip((3.2 - away) / 1.1, 0, 1)
    c = c * (1 - disc) + np.array([1.0, 0.985, 0.9], np.float32) * disc
    under = np.clip(-np.degrees(height) / 1.5, 0, 1)[..., None]
    return c * (1 - under) + low * under


# The big moon of a night round (NightSky.luau), and stars where there is no cloud.
MOON = np.array([np.sin(np.radians(-20)) * np.cos(np.radians(20)), np.sin(np.radians(20)), -np.cos(np.radians(-20)) * np.cos(np.radians(20))])
random = np.random.default_rng(3)


def night(c, height, x, y, z):
    length = np.sqrt(x * x + y * y + z * z)
    away = np.degrees(np.arccos(np.clip((x * MOON[0] + y * MOON[1] + z * MOON[2]) / length, -1, 1)))[..., None].astype(np.float32)
    lit = np.clip(1 - away / 110, 0, 1) ** 1.6
    up = np.clip(np.degrees(height) / 70, 0, 1)[..., None]
    light = c.max(axis=-1, keepdims=True)
    cloud = np.clip((c[..., :1] / np.maximum(c[..., 2:], 0.01) - 0.62) * 2.2, 0, 1)
    sky = np.array([0.15, 0.19, 0.42], np.float32) * (1 - up) ** 1.5 + np.array([0.035, 0.05, 0.15], np.float32) * up ** 0.6
    sky = sky + np.array([0.13, 0.17, 0.3], np.float32) * lit ** 2
    stars = np.zeros(light.shape, np.float32)
    for wide, count in ((1, 900), (2, 170)):
        for a, b in random.integers(0, N - 2, (count, 2)):
            stars[a:a + wide, b:b + wide] = random.uniform(0.25, 1) ** 1.6
    sky = sky + stars * np.clip(np.degrees(height) / 14 - 0.3, 0, 1)[..., None] * np.array([0.9, 0.95, 1.0], np.float32) * (1 - cloud) ** 3
    grey = np.array([0.17, 0.2, 0.36], np.float32) + np.array([0.36, 0.42, 0.56], np.float32) * lit
    c = sky * (1 - cloud * 0.85) + grey * light ** 1.7 * cloud * 0.85
    low = np.array([0.17, 0.21, 0.44], np.float32)
    haze = 0.8 * np.clip(1 - np.degrees(height) / 16, 0, 1)[..., None] ** 1.8
    c = c * (1 - haze) + low * haze
    under = np.clip(-np.degrees(height) / 1.5, 0, 1)[..., None]
    return c * (1 - under) + low * under


os.makedirs(OUT, exist_ok=True)
for name, (x, y, z) in FACES.items():
    colour, height = look(x, y, z)
    if TIME == "day":
        colour = grade(colour, height)
    else:
        colour = (evening if TIME == "evening" else night)(colour, height, x, y, z)
    face = f"{OUT}/{TIME.title()}Sky{name}.png"
    Image.fromarray((np.clip(colour, 0, 1) * 255 + 0.5).astype(np.uint8)).save(face, optimize=True)
