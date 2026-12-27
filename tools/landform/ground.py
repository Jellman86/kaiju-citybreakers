"""Makes the pictures the ground is painted with, from photographs of real ground.

    python ground.py <folder of Poly Haven 2k pictures> <folder to write to>

Every photograph is CC0 from Poly Haven (docs in assets/ASSET_REGISTER.md). Shadows in
the cracks are painted in, because Roblox terrain has no picture of its own for them,
and colours are pulled towards one palette so that ten places look like one country.
The moon's is not a photograph: nobody has taken one of ground this size.
"""
import sys, os
import numpy as np
from PIL import Image

SRC, OUT = sys.argv[1], sys.argv[2]
ONLY = sys.argv[3:]
SIZE = 1024
os.makedirs(OUT, exist_ok=True)


def load(name, size=SIZE):
    path = next(p for p in (f"{SRC}/{name}.jpg", f"{SRC}/{name}.png") if os.path.exists(p))
    picture = Image.open(path).convert("RGB").resize((size, size), Image.LANCZOS)
    return np.asarray(picture, dtype=np.float32) / 255


def save(name, array):
    array = np.clip(array, 0, 1)
    Image.fromarray((array * 255 + 0.5).astype(np.uint8)).save(f"{OUT}/{name}.png", optimize=True)


def luma(c):
    return c @ np.array([0.299, 0.587, 0.114], dtype=np.float32)


def flatten(c, cells, amount):
    """Takes out light and dark patches bigger than a cell, which show up as a grid from the air."""
    from scipy.ndimage import gaussian_filter
    level = luma(c)
    wide = gaussian_filter(level, SIZE / cells, mode="wrap")
    return c * ((level.mean() / np.maximum(wide, 0.02)) ** amount)[..., None]


def ground(name, source, *, ao=1.0, saturation=1.0, contrast=1.0, mean=None, relief=1.0,
           turn=False, patch=(3, 0.6), warm=None):
    colour, normal = load(source + "_diff"), load(source + "_nor")
    shade = load(source + "_ao")[..., :1]
    colour = colour * (1 - ao + ao * shade)
    colour = flatten(colour, *patch)
    grey = luma(colour)[..., None]
    colour = grey + (colour - grey) * saturation
    if warm is not None:
        colour = colour * np.array(warm, dtype=np.float32)
    middle = colour.mean(axis=(0, 1))
    colour = middle + (colour - middle) * contrast
    if mean is not None:
        colour = np.clip(colour, 0, None)
        colour *= mean / luma(colour).mean()
    way = normal * 2 - 1
    way[..., :2] *= relief
    if turn:
        colour = np.rot90(colour)
        way = np.rot90(way).copy()
        way[..., 0], way[..., 1] = -way[..., 1].copy(), way[..., 0].copy()
    way /= np.linalg.norm(way, axis=-1, keepdims=True)
    save(name + "_C", colour)
    save(name + "_N", way * 0.5 + 0.5)
    print(name, "mean", np.round(colour.mean(axis=(0, 1)), 3))


def grass():
    """Turf for close to, on the slow green and straw patches of a meadow seen from the air."""
    from scipy.ndimage import gaussian_filter
    near = SIZE // 2
    turf = load("forrest_ground_01_diff", near) * (0.25 + 0.75 * load("forrest_ground_01_ao", near)[..., :1])
    turf = np.tile(turf, (2, 2, 1))
    grey = luma(turf)[..., None]
    turf = grey + (turf - grey) * 0.75
    air = load("aerial_grass_rock_diff")
    green = air[..., 1] - 0.55 * air[..., 0] - 0.45 * air[..., 2]
    green = gaussian_filter(green, 9, mode="wrap")
    low, high = np.percentile(green, (12, 88))
    green = np.clip((green - low) / (high - low), 0, 1)[..., None]
    straw = np.array([1.02, 1.02, 0.74], dtype=np.float32)
    leaf = np.array([0.86, 1.02, 0.7], dtype=np.float32)
    colour = turf * (straw * (1 - green) * 1.08 + leaf * green)
    colour *= 0.4 / luma(colour).mean()
    way = np.tile(load("forrest_ground_01_nor", near), (2, 2, 1)) * 2 - 1
    way /= np.linalg.norm(way, axis=-1, keepdims=True)
    save("Grass_C", colour)
    save("Grass_N", way * 0.5 + 0.5)
    print("Grass mean", np.round(colour.mean(axis=(0, 1)), 3))


def moon():
    """Small craters on top of one another, as many as there is room for, oldest softest."""
    random = np.random.default_rng(1969)
    studs = 220.0
    pixel = studs / SIZE
    axis = (np.arange(SIZE) + 0.5) * pixel
    height = np.zeros((SIZE, SIZE), dtype=np.float32)
    # Gently rolling, and the same on both edges.
    for wave in range(1, 9):
        for other in range(-8, 9):
            strength = random.normal() * 0.9 / (wave * wave + other * other) ** 0.85
            height += strength * np.sin(
                2 * np.pi * (wave * axis[None, :] + other * axis[:, None]) / studs + random.uniform(0, 6.28))
    count = 6500
    sizes = 0.55 * (1 - random.uniform(0, 1, count)) ** (-1 / 1.75)
    sizes = np.minimum(sizes, 11)
    age = random.uniform(0, 1, count)
    bright = np.zeros((SIZE, SIZE), dtype=np.float32)
    # Big ones first, so that small ones are dug into them.
    order = np.argsort(-sizes + random.uniform(0, 3, count))
    for index in order:
        r = sizes[index]
        fresh = 1 - age[index]
        cx, cz = random.uniform(0, studs, 2)
        reach = int(np.ceil(r * 2.6 / pixel))
        ix, iz = int(cx / pixel), int(cz / pixel)
        rows = np.arange(iz - reach, iz + reach + 1)
        cols = np.arange(ix - reach, ix + reach + 1)
        dz = (rows + 0.5) * pixel - cz
        dx = (cols + 0.5) * pixel - cx
        d = np.sqrt(dx[None, :] ** 2 + dz[:, None] ** 2) / r
        soft = 0.35 + 0.65 * age[index]
        depth = r * 0.3 * (0.28 + 0.72 * fresh)
        bowl = np.where(d < 1, (d * d - 1) * depth, 0)
        lip = np.exp(-((d - 1) / (0.16 + 0.3 * soft)) ** 2) * depth * 0.28
        shape = bowl * (1 - np.exp(-((1 - np.minimum(d, 1)) / (0.12 + 0.2 * soft)) ** 1.4)) + lip
        grid = np.ix_(rows % SIZE, cols % SIZE)
        height[grid] += shape
        if fresh > 0.8:
            bright[grid] += np.clip(1.9 - d, 0, 1) * (fresh - 0.8) * 1.1
    # Dust, down to the grain.
    dust = load("moon_01_nor") * 2 - 1
    dzdx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * pixel)
    dzdz = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * pixel)
    way = np.stack([-dzdx * 1.25 + dust[..., 0] * 0.35, dzdz * 1.25 + dust[..., 1] * 0.35,
                    np.ones_like(height)], axis=-1)
    way /= np.linalg.norm(way, axis=-1, keepdims=True)
    grain = luma(load("moon_01_diff") * load("moon_01_ao"))
    grain = grain / grain.mean()
    # Only the light that finds its way into a hollow: the sun does the rest.
    from scipy.ndimage import gaussian_filter
    hollow = np.clip((gaussian_filter(height, 14, mode="wrap") - height) * 0.07, -0.03, 0.22)
    level = 0.62 * (0.45 + 0.55 * grain) * (1 - hollow) + bright * 0.06
    level *= 0.62 / level.mean()
    # Terrain softens the relief picture until small craters are hardly there, so half of
    # their light and shade is painted in. The sun over the moon always stands in the west,
    # which is on the right here: Roblox lays a picture on level ground turned half round.
    sun = np.array([0.93, 0.08, 0.36], dtype=np.float32)
    sun /= np.linalg.norm(sun)
    lit = np.clip(way @ sun, 0, None) / sun[2]
    level = level * (0.55 + 0.45 * np.clip(lit, 0, 1.75))
    level *= 0.6 / level.mean()
    save("Moon_C", np.stack([level * 1.0, level * 0.992, level * 0.98], axis=-1))
    save("Moon_N", way * 0.5 + 0.5)
    print("Moon", level.mean())


JOBS = {
    "Cliff": lambda: ground("Cliff", "marble_cliff_06", ao=0.85, saturation=0.42, contrast=1.05, mean=0.5, relief=1.3),
    "Strata": lambda: ground("Strata", "marble_cliff_04", saturation=0.62, contrast=1.1, mean=0.56, relief=1.2, turn=True),
    "MossRock": lambda: ground("MossRock", "aerial_rocks_02", saturation=0.72, mean=0.4, relief=1.2, warm=(1.0, 1.02, 0.98)),
    "Heath": lambda: ground("Heath", "aerial_rocks_04", saturation=0.7, mean=0.36, relief=1.1, warm=(0.98, 1.03, 0.95)),
    "Grass": grass,
    "Scree": lambda: ground("Scree", "aerial_ground_rock", saturation=0.6, contrast=1.2, mean=0.45, relief=1.3, warm=(1, 1, 0.94)),
    "Sand": lambda: ground("Sand", "aerial_beach_01", saturation=1.1, contrast=1.5, mean=0.62, relief=1.7, warm=(1.05, 1, 0.9)),
    "Coral": lambda: ground("Coral", "coral_ground_02", ao=0.7, saturation=0.45, contrast=0.72, mean=0.58, relief=1.4),
    "Reef": lambda: ground("Reef", "lichen_rock", ao=0.8, saturation=0.4, contrast=0.95, mean=0.44, relief=1.4),
    "Basalt": lambda: ground("Basalt", "dark_rock_02", saturation=0.7, contrast=1.3, mean=0.3, relief=1.5),
    "Moon": moon,
}
for name, job in JOBS.items():
    if not ONLY or name in ONLY:
        job()
