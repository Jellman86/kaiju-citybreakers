"""The maps on the screen (TacticalMapController): what each place looks like from straight
above, drawn from the heights and the ground of the game like a relief map in an atlas.

    python map.py <data folder> <folder to write to>

First paint.luau writes <region>.heights, <region>.surface, roads.txt and towns.txt. How far
each reaches from its middle is REACH in TacticalMapController. The houses are not in the
picture: the game draws those itself, because they turn dark as they fall.
"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

DATA, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
STEP, SIDE, OVER = 8, 1024, 3
REGIONS = {
    "island": dict(half=4352, reach=4110, origin=0),
    "deep": dict(half=3072, reach=3040, origin=20480),
    "moon": dict(half=2560, reach=2400, origin=-20480),
}
rgb = lambda *c: np.array(c, dtype=np.float32) / 255
INK, ROAD, LINE = (38, 33, 30), (70, 66, 66), (232, 222, 196)


def ramp(value, stops):
    at = [s[0] for s in stops]
    return np.dstack([np.interp(value, at, [s[1][i] for s in stops]) for i in range(3)])


def shade(heights, step, tall):
    """Lit from the top left, as maps are."""
    dz, dx = np.gradient(heights * tall, step)
    n = np.dstack([-dx, np.ones_like(dx), -dz])
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n @ (np.array([-0.55, 0.62, -0.56]) / np.linalg.norm([-0.55, 0.62, -0.56]))


def island(h, surface, blur):
    c = ramp(h, [(0, rgb(222, 201, 150)), (9, rgb(222, 201, 150)), (16, rgb(126, 166, 92)), (70, rgb(110, 152, 84)),
                 (130, rgb(142, 150, 100)), (210, rgb(158, 140, 112)), (330, rgb(172, 158, 140)), (480, rgb(196, 188, 178))])
    wood = blur(surface == 36, 1.2)[..., None]
    c = c * (1 - wood) + rgb(64, 112, 62) * wood
    for slots, colour in (((10,), (246, 249, 252)), ((40, 41, 42), (206, 172, 118)), ((15, 33, 43, 59), (84, 70, 74)), ((15,), (255, 120, 40))):
        some = np.clip(blur(np.isin(surface, slots), 0.9) * 1.3, 0, 1)[..., None]
        c = c * (1 - some) + rgb(*colour) * some
    return c


def sea(c, h, blur, scale):
    """Shallow water by the shore, a surf line, and rings going out from it like an old chart."""
    wet = h < 0
    away = ndimage.distance_transform_edt(wet) * scale
    water = ramp(away, [(0, rgb(120, 196, 196)), (60, rgb(76, 160, 176)), (240, rgb(44, 118, 150)), (700, rgb(32, 92, 128))])
    for ring, strength in ((46, 0.3), (104, 0.18), (176, 0.1)):
        water += (strength * np.exp(-((away - ring) / 5.5) ** 2))[..., None]
    edge = np.clip(ndimage.gaussian_filter(wet.astype(np.float32), 0.8), 0, 1)[..., None]
    return c * (1 - edge) + water * edge


def draw(name, half, reach, origin):
    cells = half * 2 // STEP
    heights = np.fromfile(f"{DATA}/{name}.heights", dtype="<f4").reshape(cells, cells)
    surface = np.fromfile(f"{DATA}/{name}.surface", dtype=np.uint8).reshape(cells, cells)
    # From cells of the land to points of the picture.
    at = ((np.arange(SIDE) + 0.5) / SIDE * 2 * reach - reach + half) / STEP - 0.5
    rows, columns = np.meshgrid(at, at, indexing="ij")
    h = ndimage.map_coordinates(heights, [rows, columns], order=1, mode="nearest")
    s = surface[np.clip(np.rint(rows).astype(int), 0, cells - 1), np.clip(np.rint(columns).astype(int), 0, cells - 1)]
    scale = 2 * reach / SIDE
    blur = lambda mask, wide: ndimage.gaussian_filter(mask.astype(np.float32), wide)
    if name == "island":
        c, tall, flat = island(h, s, blur), 1.0, 0.62
    elif name == "deep":
        low = np.percentile(h, 30)
        c = ramp(h - low, [(-60, rgb(24, 52, 78)), (-14, rgb(60, 128, 142)), (0, rgb(116, 178, 176)), (22, rgb(150, 190, 172)),
                           (50, rgb(214, 150, 118)), (90, rgb(150, 112, 110)), (190, rgb(44, 74, 98)), (420, rgb(24, 46, 70))])
        tall, flat = 1.1, 0.62
    else:
        low = np.percentile(h, 40)
        c = ramp(ndimage.gaussian_filter(h, 2) - low, [(-130, rgb(78, 82, 98)), (-30, rgb(112, 115, 128)), (0, rgb(136, 138, 148)), (60, rgb(160, 162, 170)),
                           (160, rgb(190, 191, 198))])
        tall, flat = 1.5, 0.62
    light = shade(ndimage.gaussian_filter(h, 0.7), scale, tall) - flat
    wide = shade(ndimage.gaussian_filter(h, 7), scale, tall * 1.6) - flat
    # Shadow stops well short of black: the pins have to be seen on it.
    c = c * np.clip(1 + 0.8 * light + 0.4 * wide, 0.5 + 0.12 * light, 1.32)[..., None]
    if name == "island":
        c = sea(c, h, blur, scale)
        # Ink round the shore.
        shore = np.clip(1.4 - np.abs(ndimage.gaussian_filter(np.where(h < 0, -1.0, 1.0), 1.1)) * 2.6, 0, 1)
        c = c * (1 - shore[..., None] * 0.62) + rgb(*INK) * shore[..., None] * 0.62
    if name == "deep":
        # Past the cliffs there is nothing to see.
        flat, _ = ndimage.label(np.hypot(*np.gradient(h, scale)) < 0.05)
        out = blur(np.isin(flat, [flat[2, 2], flat[2, -3], flat[-3, 2], flat[-3, -3]]), 2.5)[..., None]
        c = c * (1 - out) + rgb(20, 40, 60) * out
    picture = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).convert("RGBA")

    big = SIDE * OVER
    layer = Image.new("RGBA", (big, big), (*ROAD, 0))
    pen = ImageDraw.Draw(layer)
    put = lambda x, z: ((x - origin + reach) / (reach * 2) * big, (z + reach) / (reach * 2) * big)
    def line(points, wide, colour):
        pen.line(points, fill=(*colour, 255), width=round(wide), joint="curve")
        for x, y in (points[0], points[-1]):
            r = wide / 2
            pen.ellipse([x - r, y - r, x + r, y + r], fill=(*colour, 255))
    roads = [line_.split() for line_ in open(f"{DATA}/roads.txt")]
    roads = [[put(float(r[1]), float(r[3])), put(float(r[4]), float(r[6]))] for r in roads if r[0] == name]
    # Dark edges first, so that they join up under the pale middles.
    for wide, colour in ((4.6 * OVER, INK), (2.6 * OVER, LINE)):
        for a, b in roads:
            line([a, b], wide, colour)
    towns = [line_.split() for line_ in open(f"{DATA}/towns.txt")]
    for kind, where, *rest in towns:
        if where == name and kind == "street":
            ax, az, bx, bz, wide = map(float, rest)
            line([put(ax, az), put(bx, bz)], max(1.5 * OVER, wide * 2 / (reach * 2) * big), ROAD)
    for kind, where, *rest in towns:
        if where == name and kind == "block":
            n = [float(v) for v in rest[1:]]
            colour = (120, 160, 92) if rest[0] == "Park" and name != "moon" else (178, 174, 160) if name != "moon" else (150, 152, 160)
            pen.polygon([put(n[i], n[i + 1]) for i in range(0, 8, 2)], fill=(*colour, 255))
    if name != "island":
        for kind, where, *rest in towns:
            if where == name and kind == "dome":
                x, _, z, wide, _ = map(float, rest[1:])
                (a, b), (c_, d) = put(x - wide, z - wide), put(x + wide, z + wide)
                pen.ellipse([a, b, c_, d], outline=(214, 244, 255, 235), width=round(2.4 * OVER))
    layer = np.asarray(layer).astype(np.float32)
    layer[..., :3] *= layer[..., 3:] / 255
    layer = layer.reshape(SIDE, OVER, SIDE, OVER, 4).mean(axis=(1, 3))
    base = np.asarray(picture)[..., :3].astype(np.float32)
    done = base * (1 - layer[..., 3:] / 255) + layer[..., :3]
    Image.fromarray(np.clip(done, 0, 255).astype(np.uint8)).save(f"{OUT}/Map_{name}.png", optimize=True)


for name, region in REGIONS.items():
    draw(name, **region)
