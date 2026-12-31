"""The island and the moon as they are drawn where the real ground has not been loaded:
light tiles with one painted picture, made from the same heights and the same ground,
with the streets and roofs of the towns on it.

    python far.py <data folder> <ground pictures> <folder with FarTrees.png> <folder to write to>

First paint.luau writes <region>.heights, <region>.surface and slots.json. The tiles are
written as one OBJ for each region, which far_glb.py turns into a GLB.
"""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

from moon_shapes import paint
from styles import MOON_ROOFS, ROOFS, WALLS

DATA, GROUND, TREES, OUT = sys.argv[1:5]
os.makedirs(OUT, exist_ok=True)
STEP = 8
# Studs between two points of a tile, and points along the side of one.
GRID, TILE = 64, 17
REGIONS = {"island": dict(half=4352, tile=17), "moon": dict(half=2560, tile=16)}
OWN = {10: (226, 234, 240), 15: (150, 60, 24), 16: (70, 73, 78), 22: (142, 142, 138)}


def linear(c):
    c = np.asarray(c, dtype=np.float64) / 255
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def screen(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055) * 255


colours = np.zeros((256, 3))
for slot, c in OWN.items():
    colours[slot] = linear(c)
for slot in json.load(open(f"{DATA}/slots.json")):
    picture = Image.open(f"{GROUND}/{slot['variant'][4:]}_C.png").convert("RGB")
    colours[int(slot["slot"])] = linear(np.asarray(picture)).mean(axis=(0, 1)) * linear(slot["tint"])
# A wood from far off is the colour of its leaves, dark between the crowns.
trees = np.asarray(Image.open(f"{TREES}/FarTrees.png").convert("RGBA")).astype(float)
cover = trees[..., 3:] / 255
FIRS = (linear(trees[:, :256, :3]) * cover[:, :256]).sum(axis=(0, 1)) / cover[:, :256].sum()
WOOD_FLOOR = 36


def walls(wide=32, high=16):
    """Three across and four down, each a wall with rows of windows in it."""
    sheet = np.zeros((high * 4, wide * 3, 3))
    for index, colour in enumerate(WALLS):
        y, x = index // 3 * high, index % 3 * wide
        cell = np.ones((high, wide, 3)) * colour
        cell[2:-1:3, 1::3] *= 0.52
        cell[2:-1:3, 2::3] *= 0.66
        sheet[y:y + high, x:x + wide] = cell
    return Image.fromarray(sheet.astype(np.uint8))


def night_walls(day, wide=32, high=16):
    """The same walls after dark, with somebody in at rather less than half of the windows."""
    sheet = np.asarray(day).astype(float) * (0.13, 0.15, 0.24)
    random = np.random.default_rng(11)
    lamps = np.array([(255, 206, 122), (255, 226, 164), (255, 186, 96), (190, 220, 255)])
    for y in (y for y in range(sheet.shape[0]) if y % high % 3 == 2):
        for x in range(sheet.shape[1]):
            if x % wide % 3 == 1 and x % wide < wide - 1 and random.random() < 0.46:
                sheet[y, x:x + 2] = lamps[random.choice(4, p=(0.4, 0.3, 0.2, 0.1))]
    return Image.fromarray(sheet.astype(np.uint8))


def lay_towns(name, half, originX, over=4):
    side = 1024 * over
    layer = Image.new("RGBA", (side, side), (74, 77, 82, 0))
    draw = ImageDraw.Draw(layer)
    at = lambda x, z: ((x - originX + half) / (half * 2) * side, (z + half) / (half * 2) * side)
    unit = side / (half * 2)
    grey = 1 if name == "island" else 0.8

    def road(ax, az, bx, bz, wide):
        a, b, r = at(ax, az), at(bx, bz), wide * unit
        draw.line([a, b], fill=(74, 77, 82, 255), width=max(1, round(r * 2)))
        for x, y in (a, b):
            draw.ellipse([x - r, y - r, x + r, y + r], fill=(74, 77, 82, 255))
    for line in open(f"{DATA}/roads.txt"):
        where, ax, _, az, bx, _, bz = line.split()
        if where == name:
            road(float(ax), float(az), float(bx), float(bz), 17)
    lines = [line.split() for line in open(f"{DATA}/towns.txt")]
    for kind, where, *rest in lines:
        if where == name and kind == "street":
            ax, az, bx, bz, wide = map(float, rest)
            road(ax, az, bx, bz, wide)
    glass = [rest for kind, _, *rest in lines if kind == "dome" and rest[0] == "MoonGardens"]
    for kind, where, *rest in lines:
        if where == name and kind == "block":
            c = [float(n) for n in rest[1:]]
            # One city on the moon grows its own grass (RoadKit).
            airless = name == "moon" and all(np.hypot(c[0] - float(d[1]), c[1] - float(d[3])) > float(d[4]) for d in glass)
            colour = (92, 116, 62) if rest[0] == "Park" and not airless else (110, 118, 84) if rest[0] == "Suburb" and name == "island" else (138, 137, 132)
            draw.polygon([at(c[i], c[i + 1]) for i in range(0, 8, 2)], fill=(*(int(v * grey) for v in colour), 255))
    for kind, where, *rest in lines:
        if where == name and kind == "building":
            x, _, z, ux, uz, w, h, d = map(float, rest[2:10])
            roof = (ROOFS if name == "island" else MOON_ROOFS)[int(rest[10]) % 3]
            points = [(x + ux * w * a - uz * d * b, z + uz * w * a + ux * d * b) for a, b in ((-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5))]
            draw.polygon([at(*p) for p in points], fill=(*(int(v * grey) for v in roof), 255))
    # In front of the resize, or the edges would go dark.
    small = np.asarray(layer.resize((1024, 1024), Image.BOX)).astype(float)
    return Image.fromarray(np.clip(small, 0, 255).astype(np.uint8), "RGBA")


def shade(heights, step, sun):
    dz, dx = np.gradient(heights, step)
    n = np.dstack([-dx, np.ones_like(dx), -dz])
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return np.clip(n @ sun, 0, 1)


def outcrops(heights, paint):
    """Two islands for the horizon: mountains of ours with a shore of their own."""
    reach = 90  # how many land cells from the middle to the edge
    points_wide = 17
    smooth = ndimage.gaussian_filter(np.clip(heights, 0, None), 45)
    picture = Image.new("RGB", (512, 256))
    with open(f"{OUT}/Far_isles.obj", "w") as f:
        base = 1
        for index in range(2):
            smooth[:reach], smooth[-reach:], smooth[:, :reach], smooth[:, -reach:] = 0, 0, 0, 0
            row, column = np.unravel_index(smooth.argmax(), smooth.shape)
            smooth[max(0, row - 260):row + 260, max(0, column - 260):column + 260] = 0
            where = np.s_[row - reach:row + reach, column - reach:column + reach]
            land, ground = heights[where].copy(), paint[where].copy()
            y, x = np.mgrid[-1:1:2 * reach * 1j, -1:1:2 * reach * 1j]
            angle = np.arctan2(y, x)
            coast = 0.74 + 0.1 * np.sin(angle * 2 + index) + 0.07 * np.sin(angle * 3 + 2) + 0.04 * np.sin(angle * 7)
            inside = np.clip((coast - np.hypot(x, y)) / 0.42, -1, 1)
            land = land * np.clip(inside, 0, 1) ** 0.8 + inside * 40 - 6
            ground[land < 9] = colours[39]
            ground[land < 1] = linear((58, 104, 112))
            ground = ground * np.clip((shade(land, STEP, SUN) + 0.55) / 0.95, 0.4, 1.6)[..., None]
            cell = Image.fromarray(screen(ground).astype(np.uint8)).resize((256, 256), Image.LANCZOS)
            picture.paste(cell, (256 * index, 0))
            f.write(f"o Far_isles_{index}_0\n")
            at = np.linspace(0, 2 * reach - 1, points_wide)
            peaks = ndimage.maximum_filter(land, 5) * 0.5 + ndimage.uniform_filter(land, 5) * 0.5
            for r in range(points_wide):
                for c in range(points_wide):
                    h = max(-20, peaks[int(at[r]), int(at[c])])
                    f.write(f"v {(at[c] - reach) * STEP:.1f} {h:.2f} {(at[r] - reach) * STEP:.1f}\n")
            for r in range(points_wide):
                for c in range(points_wide):
                    u, v = c / (points_wide - 1) * 0.98 + 0.01, r / (points_wide - 1) * 0.98 + 0.01
                    f.write(f"vt {(u + index) / 2:.5f} {1 - v:.5f}\n")
            for r in range(points_wide - 1):
                for c in range(points_wide - 1):
                    a = base + r * points_wide + c
                    b, d = a + 1, a + points_wide
                    f.write(f"f {a}/{a} {d}/{d} {b}/{b}\nf {b}/{b} {d}/{d} {d + 1}/{d + 1}\n")
            base += points_wide ** 2
    picture.save(f"{OUT}/Far_isles.png", optimize=True)


SUN = np.array((-0.82, 0.55, -0.12))
SUN /= np.linalg.norm(SUN)
for name, region in REGIONS.items():
    side = region["half"] * 2 // STEP
    heights = np.fromfile(f"{DATA}/{name}.heights", dtype="<f4").reshape(side, side)
    surface = np.fromfile(f"{DATA}/{name}.surface", dtype=np.uint8).reshape(side, side)
    paint = colours[surface]
    random = np.random.default_rng(5)
    if name == "island":
        wood = surface == WOOD_FLOOR
        crowns = ndimage.gaussian_filter(random.normal(0, 1, (side, side)), 0.7)
        crowns = 1 + 0.34 * crowns / crowns.std()
        paint = np.where(wood[..., None], FIRS * np.clip(crowns, 0.35, 1.7)[..., None], paint)
        sea = heights < -1
        paint[sea] = linear((58, 104, 112))
        outcrops(heights, paint)
    originX = {"island": 0, "moon": -20480}[name]

    # What the ground really is, roads and all.
    real = heights.copy()
    rows_z, columns_x = np.mgrid[0:side, 0:side] * STEP - region["half"] + STEP / 2
    for line in open(f"{DATA}/roads.txt"):
        where, *numbers = line.split()
        if where != name:
            continue
        ax, ay, az, bx, by, bz = (float(n) for n in numbers)
        ax, bx = ax - originX, bx - originX
        low_c, high_c = (int((v + region["half"]) / STEP) for v in (min(ax, bx) - 100, max(ax, bx) + 100))
        low_r, high_r = (int((v + region["half"]) / STEP) for v in (min(az, bz) - 100, max(az, bz) + 100))
        part = np.s_[max(0, low_r):high_r + 2, max(0, low_c):high_c + 2]
        x, z = columns_x[part], rows_z[part]
        dx, dz = bx - ax, bz - az
        t = np.clip(((x - ax) * dx + (z - az) * dz) / max(dx * dx + dz * dz, 0.01), 0, 1)
        away = np.hypot(x - ax - dx * t, z - az - dz * t)
        cut = ay + (by - ay) * t + np.clip(away - 34, 0, None) * 1.2
        real[part] = np.where(away < 92, np.minimum(real[part], cut), real[part])

    # The points of the tiles. Peaks and ridges would be cut off by an average alone.
    every = GRID // STEP
    count = side // every + 1
    wide = np.pad(heights, every, mode="edge")
    rows = np.arange(count) * every + every
    average = ndimage.uniform_filter(wide, every)[np.ix_(rows, rows)]
    highest = ndimage.maximum_filter(wide, every)[np.ix_(rows, rows)]
    points = average * 0.45 + highest * 0.55
    if name == "island":
        points = np.where(average < -1, np.minimum(points, -6), points)

    # Then down until none of it shows above the real ground, which is drawn over it wherever
    # it is near. Four cells of land lie between two points each way, eight across.
    at_points = (np.arange(side) + 0.5) / every
    left = np.minimum(at_points.astype(int), count - 2)
    along = at_points - left

    def between(p):
        rows_ = p[left] * (1 - along)[:, None] + p[left + 1] * along[:, None]
        return rows_[:, left] * (1 - along) + rows_[:, left + 1] * along
    ceiling = ndimage.minimum_filter(real, 3) - 3
    start = points.copy()
    # Dry fields stay above the sea, or there would be ponds in them: hills give way instead.
    lowest = ndimage.minimum_filter(np.pad(real, every, mode="edge"), every * 2 + 1)[np.ix_(rows, rows)]
    dry = np.where(lowest > 4.5, 1.0, -1000) if name == "island" else np.full(points.shape, -1000.0)
    for _ in range(400):
        over = np.clip(between(points) - ceiling, 0, None)
        if over.max() < 0.5:
            break
        worst = np.pad(over.reshape(count - 1, every, count - 1, every).max(axis=(1, 3)), 1)
        points = np.maximum(points - 0.55 * np.maximum.reduce([worst[:-1, :-1], worst[1:, :-1], worst[:-1, 1:], worst[1:, 1:]]),
                            np.minimum(dry, points))
    print(name, "above the ground by", round(float(over.max()), 2), "lowered by", round(float((start - points).mean()), 1),
          "highest", points.max())

    # The light on everything too small for the tiles is painted into the picture.
    sun = {"island": (-0.82, 0.55, -0.12), "moon": (-0.94, 0.32, 0.08)}[name]
    sun = np.array(sun) / np.linalg.norm(sun)
    coarse = ndimage.zoom(points, side / (count - 1) * (count - 1) / count, order=1)[:side, :side]
    coarse = ndimage.gaussian_filter(coarse, every / 2)
    if coarse.shape != heights.shape:
        coarse = np.asarray(Image.fromarray(points.astype(np.float32)).resize((side, side), Image.BILINEAR))
    ambient = {"island": 0.55, "moon": 0.2}[name]
    fine_light = shade(heights, STEP, sun) + ambient
    coarse_light = shade(coarse, STEP, sun) + ambient
    ratio = np.clip(fine_light / coarse_light, 0.35, 1.7)[..., None]
    paint = paint * ratio
    picture = Image.fromarray(screen(paint).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS)
    towns = lay_towns(name, region["half"], originX)
    picture.paste(towns, (0, 0), towns)
    if name == "island":
        # A corner of the open sea has the walls of the houses on it.
        # The cities have a second picture for the night: dark roofs, and lights in the windows.
        dark = Image.fromarray((np.asarray(picture) * (0.17, 0.2, 0.3)).astype(np.uint8))
        dark.paste(night_walls(walls()), (0, 0))
        dark.save(f"{OUT}/Far_night.png", optimize=True)
        picture.paste(walls(), (0, 0))
    picture.save(f"{OUT}/Far_{name}.png", optimize=True)

    tile = region["tile"]
    tiles = (count - 1) // tile
    with open(f"{OUT}/Far_{name}.obj", "w") as f:
        base = 1
        for tr in range(tiles):
            for tc in range(tiles):
                part = points[tr * tile:(tr + 1) * tile + 1, tc * tile:(tc + 1) * tile + 1]
                if name == "island" and part.max() < 0:
                    continue
                f.write(f"o Far_{name}_{tc}_{tr}\n")
                for r in range(tile + 1):
                    for c in range(tile + 1):
                        x = (c + tc * tile) * GRID - region["half"]
                        z = (r + tr * tile) * GRID - region["half"]
                        f.write(f"v {x} {part[r, c]:.2f} {z}\n")
                for r in range(tile + 1):
                    for c in range(tile + 1):
                        f.write(f"vt {(c + tc * tile) / (count - 1):.5f} {1 - (r + tr * tile) / (count - 1):.5f}\n")
                for r in range(tile):
                    for c in range(tile):
                        a = base + r * (tile + 1) + c
                        b, d = a + 1, a + tile + 1
                        e = d + 1
                        # Whichever way across the square is the lower one.
                        if part[r, c] + part[r + 1, c + 1] < part[r, c + 1] + part[r + 1, c]:
                            f.write(f"f {a}/{a} {d}/{d} {e}/{e}\nf {a}/{a} {e}/{e} {b}/{b}\n")
                        else:
                            f.write(f"f {a}/{a} {d}/{d} {b}/{b}\nf {b}/{b} {d}/{d} {e}/{e}\n")
                base += (tile + 1) ** 2
    print(name, count, "points", tiles, "tiles a side, highest", points.max())
paint(f"{OUT}/Far_base.png")  # what the cities of the moon wear
