"""One picture with every leaf in the game on it, put together from photographs of twigs.

    python leaves.py <folder of Poly Haven twig pictures> <folder to write to>
    python leaves.py <same> <same> far      (after trees.py: the picture for woods far away)

    top left      a fir bough from above, stem at the bottom
    top right     a clump of green leaves
    bottom left   a clump of autumn ones
    bottom right  a palm frond, then the bark of a fir and of a broad-leaved tree
"""
import sys, os
import numpy as np
from PIL import Image
from scipy import ndimage

SRC, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
random = np.random.default_rng(11)


def pieces(name, colour, alpha, smallest, zone=None):
    """Every separate leaf or twig of a picture, the right way up."""
    c = Image.open(f"{SRC}/{name}_{colour}.jpg").convert("RGB")
    a = Image.open(f"{SRC}/{name}_{alpha}.png").convert("L").resize(c.size)
    if zone:
        w, h = c.size
        box = tuple(int(v * s) for v, s in zip(zone, (w, h, w, h)))
        c, a = c.crop(box), a.crop(box)
    mask = np.asarray(a) > 110
    labels, count = ndimage.label(mask)
    found = []
    for index, where in enumerate(ndimage.find_objects(labels)):
        area = (labels[where] == index + 1).sum()
        rows, cols = where
        edge = rows.start == 0 or cols.start == 0 or rows.stop == mask.shape[0] or cols.stop == mask.shape[1]
        if area < smallest or edge:
            continue
        only = ndimage.binary_dilation(labels[where] == index + 1, iterations=2)
        rgba = np.dstack([np.asarray(c)[where], np.asarray(a)[where] * only])
        found.append(Image.fromarray(rgba.astype(np.uint8), "RGBA"))
    return found


def tone(picture, light, tint=(1, 1, 1), saturation=1.0):
    p = np.asarray(picture, dtype=np.float32).copy()
    grey = p[..., :3].mean(axis=-1, keepdims=True)
    p[..., :3] = np.clip((grey + (p[..., :3] - grey) * saturation) * light * np.array(tint), 0, 255)
    return Image.fromarray(p.astype(np.uint8), "RGBA")


def stamp(sheet, piece, base, angle, length, width=None):
    """Puts a piece down with the middle of its bottom edge at `base`, pointing along `angle`
    (0 is up, clockwise)."""
    scale = length / piece.height
    w = max(2, int((width or piece.width * scale)))
    p = piece.resize((w, max(2, int(length))), Image.LANCZOS)
    big = Image.new("RGBA", (int(length * 2 + w) + 4,) * 2)
    middle = big.width // 2
    big.alpha_composite(p, (middle - w // 2, middle - p.height))
    big = big.rotate(-np.degrees(angle), Image.BICUBIC)
    x, y = int(base[0] - middle), int(base[1] - middle)
    layer = Image.new("RGBA", sheet.size)
    layer.paste(big, (x, y))
    sheet.alpha_composite(layer)


def bough(twigs, size):
    """A main stem with side shoots, longest near the trunk."""
    sheet = Image.new("RGBA", (size, size))
    from PIL import ImageDraw
    for layer, light in ((0, 0.5), (1, 0.8), (2, 1.05)):
        for step in np.linspace(0.02, 0.98, 15 if layer else 11):
            for side in (-1, 1):
                along = step + random.uniform(-0.03, 0.03)
                reach = size * (0.52 * (1 - along) ** 0.7 + 0.08) * random.uniform(0.86, 1.08)
                if layer == 0:
                    reach *= 1.06
                angle = side * np.radians(random.uniform(38, 58) * (1 - 0.35 * along))
                base = (size / 2, size * (0.985 - 0.86 * along))
                twig = twigs[random.integers(len(twigs))]
                stamp(sheet, tone(twig, light * random.uniform(0.88, 1.12)), base, angle, reach)
    draw = ImageDraw.Draw(sheet)
    draw.line([(size / 2, size), (size / 2, size * 0.16)], fill=(74, 58, 42, 255), width=5)
    stamp(sheet, tone(twigs[0], 1.1), (size / 2, size * 0.3), 0, size * 0.29)
    return sheet


def clump(leaves, size, tint, saturation, lights):
    """A round spray of leaves: dark ones behind, sunlit ones in front."""
    sheet = Image.new("RGBA", (size, size))
    lobes = [(size * (0.5 + 0.23 * np.cos(a)), size * (0.5 + 0.23 * np.sin(a)), size * random.uniform(0.17, 0.23))
             for a in np.linspace(0, 2 * np.pi, 7)[:-1] + random.uniform(-0.3, 0.3, 6)]
    lobes.append((size / 2, size / 2, size * 0.25))
    for layer, (light, count) in enumerate(lights):
        for _ in range(count):
            x, y, r = lobes[random.integers(len(lobes))]
            a, d = random.uniform(0, 2 * np.pi), r * np.sqrt(random.uniform(0, 1))
            px, py = x + d * np.cos(a), y + d * np.sin(a)
            # They point away from the middle, and hang a little.
            out = np.arctan2(px - size / 2, size / 2 - py + size * 0.05) + random.normal(0, 0.8)
            leaf = leaves[random.integers(len(leaves))]
            # Lit from above.
            sun = light * (1.12 - 0.34 * py / size) * random.uniform(0.82, 1.18)
            stamp(sheet, tone(leaf, sun, tint, saturation), (px, py), out, size * random.uniform(0.075, 0.115))
    return sheet


def frond(leaves, wide, tall):
    from PIL import ImageDraw
    sheet = Image.new("RGBA", (wide, tall))
    for layer, light in ((0, 0.62), (1, 1.0)):
        for step in np.linspace(0.1, 0.99, 44):
            for side in (-1, 1):
                reach = wide * 0.56 * np.sin(np.pi * (0.12 + 0.8 * step)) ** 0.6 * random.uniform(0.9, 1.08)
                angle = side * np.radians(62 - 34 * step + random.uniform(-6, 6))
                leaf = leaves[random.integers(len(leaves))]
                stamp(sheet, tone(leaf, light * random.uniform(0.85, 1.15), (0.92, 1.0, 0.8)),
                      (wide / 2, tall * (1 - 0.95 * step)), angle, reach, width=15)
    ImageDraw.Draw(sheet).line([(wide / 2, tall), (wide / 2, tall * 0.06)], fill=(136, 128, 74, 255), width=6)
    return sheet


def bark(name, wide, tall, light):
    p = Image.open(f"{SRC}/{name}_bark_diff.jpg").convert("RGBA").resize((wide * 2, tall), Image.LANCZOS)
    return tone(p.crop((0, 0, wide, tall)), light, saturation=0.8)


def bleed(sheet, seen=60):
    """Spreads the colour of the leaves into the gaps, or the edges would be drawn black."""
    p = np.asarray(sheet).copy()
    gap = p[..., 3] < seen
    _, (rows, cols) = ndimage.distance_transform_edt(gap, return_indices=True)
    p[..., :3] = p[rows, cols, :3]
    # A leaf is there or it is not: the game cuts them out rather than fading them.
    p[..., 3] = np.clip((p[..., 3].astype(float) - 90) * 2.6, 0, 255)
    return Image.fromarray(p, "RGBA")


if len(sys.argv) > 3 and sys.argv[3] == "far":
    # What trees.py drew of whole trees, made ready in the same way.
    drawn = Image.open(f"{OUT}/far_raw.png").convert("RGBA")
    # Every sixth tree of a wood is a maple. Far off they would all be on fire, so here they
    # have only just begun to turn.
    p = np.asarray(drawn).astype(float)
    high, wide = p.shape[0] // 2, p.shape[1] // 4
    p[int(high * 1.04):int(high * 1.63), wide * 2:wide * 3, :3] *= (0.66, 1.0, 0.8)
    drawn = Image.fromarray(np.clip(p, 0, 255).astype(np.uint8), "RGBA")
    bleed(drawn, 150).resize((512, 256), Image.LANCZOS).save(f"{OUT}/FarTrees.png", optimize=True)
    sys.exit()

twigs = pieces("fir_tree_01", "twig_diff", "twig_alpha", 6000, (0.16, 0, 1, 0.86))
broad = pieces("island_tree_01", "leaves_diff", "leaves_alpha", 9000)
print(len(twigs), "twigs", len(broad), "leaves")
sheet = Image.new("RGBA", (1024, 1024))
sheet.paste(bough(twigs, 512), (0, 0))
SUNLIT = ((0.42, 260), (0.72, 230), (1.0, 230), (1.28, 90))
sheet.paste(clump(broad, 512, (0.86, 1.0, 0.72), 0.86, SUNLIT), (512, 0))
sheet.paste(clump(broad, 512, (1.55, 0.86, 0.34), 1.15, SUNLIT), (0, 512))
sheet.paste(frond(broad, 256, 512), (512, 512))
sheet.paste(bark("fir_tree_01", 128, 512, 0.8), (768, 512))
sheet.paste(bark("pine_tree_01", 128, 512, 0.9), (896, 512))
bleed(sheet).save(f"{OUT}/Leaves.png", optimize=True)
