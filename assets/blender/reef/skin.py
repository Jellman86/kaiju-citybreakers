"""One picture, and one of its bumps, for everything that grows on the sea floor.

    python skin.py <ground pictures> <folder to write to>

Nothing here is a photograph, but each is made the way the animal makes itself: a sea fan is
veins that divide until they meet, and the maze on a brain coral is two chemicals chasing
each other. In 1024ths: fan 0,0 512x512; kelp 512,0 256x1024; table 768,0; brain 768,256;
bark 768,512; sponge 768,768 (256x256 each); tuft 0,512 512x256; rock 0,768 512x256.
"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.spatial import Voronoi, cKDTree

GROUND, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
random = np.random.default_rng(23)


def smooth_noise(h, w, size, octaves=4):
    """Wraps round at every edge. From about -1 to 1."""
    total, weight = np.zeros((h, w)), 1.0
    for octave in range(octaves):
        s = max(size / 2 ** octave, 0.6)
        n = ndimage.gaussian_filter(random.normal(0, 1, (h, w)), s, mode="wrap")
        total += weight * n / (n.std() + 1e-9)
        weight *= 0.5
    return total / total.std() / 2


def mix(a, b, t):
    return np.asarray(a, float) * (1 - t[..., None]) + np.asarray(b, float) * t[..., None]


def fan(size=512, over=3):
    s = size * over
    foot = np.array([s * 0.5, s * 0.985])

    def inside(p):
        d = (p - foot) / s
        angle = np.arctan2(d[..., 0], -d[..., 1])
        reach = 0.9 - 0.2 * np.abs(angle) ** 1.6 + 0.05 * np.sin(angle * 7 + 1) + 0.03 * np.sin(angle * 17)
        reach = np.minimum(reach, (0.47 + 0.02 * np.sin(angle * 9)) / np.maximum(np.abs(np.sin(angle)), 0.01))
        return (np.hypot(d[..., 0], d[..., 1]) < reach) & (np.abs(angle) < 1.28)
    # Veins grow towards wherever nothing has grown yet.
    want = random.uniform(0, s, (5200, 2))
    want = want[inside(want)]
    nodes, parents = [foot], [-1]
    step = s * 0.012
    for _ in range(170):
        tree = cKDTree(np.array(nodes))
        gap, near = tree.query(want)
        keep = gap > step * 1.5
        want, near = want[keep], near[keep]
        if len(want) == 0:
            break
        pull = {}
        for w, n in zip(want, near):
            d = w - nodes[n]
            pull.setdefault(n, []).append(d / np.linalg.norm(d))
        for n, ds in pull.items():
            d = np.mean(ds, axis=0) + random.normal(0, 0.1, 2)
            nodes.append(nodes[n] + d / (np.linalg.norm(d) + 1e-9) * step)
            parents.append(n)
    load = np.ones(len(nodes))
    for i in range(len(nodes) - 1, 0, -1):
        load[parents[i]] += load[i]
    height = Image.new("F", (s, s))
    draw = ImageDraw.Draw(height)
    # The net between the veins.
    points = random.uniform(0, s, (5200, 2))
    points = points[inside(points)]
    v = Voronoi(points)
    for a, b in v.ridge_vertices:
        if a >= 0 and b >= 0:
            p, q = v.vertices[a], v.vertices[b]
            if inside(p) and inside(q):
                draw.line([tuple(p), tuple(q)], fill=0.35, width=round(over * 1.5))
    for i in np.argsort(load):
        if parents[i] >= 0:
            wide = over * (1.3 + 0.62 * load[i] ** 0.46)
            draw.line([tuple(nodes[parents[i]]), tuple(nodes[i])], fill=min(1, 0.45 + 0.09 * load[i] ** 0.42), width=round(wide))
    h = np.asarray(height.resize((size, size), Image.BOX))
    alpha = np.clip(h * 3.4, 0, 1)
    grain = smooth_noise(size, size, 6)
    colour = mix((214, 196, 200), (150, 126, 136), np.clip(h * 1.1 - 0.25, 0, 1)) * (1 + 0.1 * grain[..., None])
    return colour, alpha, h * 3


def kelp(w=256, h=1024, over=3):
    W, H = w * over, h * over
    sheet = np.zeros((H, W, 3))
    alpha, height = np.zeros((H, W)), np.zeros((H, W))
    yy, xx = np.mgrid[0:H, 0:W]
    stem = lambda y: W / 2 + np.sin(y / H * 2 * np.pi) * W * 0.04 + np.sin(y / H * 4 * np.pi + 1) * W * 0.02

    def put(mask, colour, bump, y0):
        # Wraps over the top and bottom, so that lengths of it can be joined.
        rows = (np.arange(mask.shape[0]) + y0) % H
        sheet[rows] = np.where(mask[..., None], colour, sheet[rows])
        alpha[rows] = np.maximum(alpha[rows], mask)
        height[rows] = np.where(mask, bump, height[rows])
    blades = 17
    for back in (True, False):
        for i in range(blades):
            y = (i + (0.5 if back else 0) + random.uniform(-0.2, 0.2)) / blades * H
            side = 1 if (i % 2 == 0) != back else -1
            angle = np.radians(random.uniform(48, 74))
            long = min(W * random.uniform(0.85, 1.1), W * 0.47 / np.cos(angle) / 1.02)
            wide = W * random.uniform(0.062, 0.088)
            box = int(long * 1.2)
            y0 = int(y - box)
            gy, gx = np.mgrid[0:2 * box, 0:W]
            px, py = (gx - stem(y)) * side, box - gy
            # Along the blade and across it, with a droop towards the tip.
            along = (px * np.cos(angle) + py * np.sin(angle)) / long
            across = (-px * np.sin(angle) + py * np.cos(angle)) + 0.12 * long * np.clip(along, 0, 1) ** 2.4 + 0.02 * long * np.sin(along * 7 + i)
            shape = np.clip(np.sin(np.pi * np.clip(along, 0, 1) ** 0.62), 0, 1) ** 0.8
            ripple = 1 + 0.07 * np.sin(along * 23 + i) + 0.03 * np.sin(along * 51)
            edge = np.abs(across) / (wide * shape * ripple + 1e-6)
            mask = (along > 0.03) & (along < 1) & (edge < 1)
            streak = np.sin(across / wide * 8 + np.sin(along * 7 + i) * 1.8) * 0.5 + 0.5
            wrinkle = np.sin(along * 15 + across / wide * 1.5 + i) * 0.5 + 0.5
            light = (0.55 if back else 1.0) * (0.7 + 0.16 * streak + 0.16 * wrinkle + 0.24 * np.clip(along, 0, 1))
            base = np.array((132, 112, 50)) * random.uniform(0.86, 1.12)
            colour = np.clip(base * light[..., None] + (edge[..., None] > 0.86) * 22, 0, 255)
            put(mask, colour, 0.4 + 0.3 * streak + 0.3 * wrinkle, y0)
            # The float that holds it up.
            bx, by = px - W * 0.035, py - W * 0.02
            ball = (bx / (W * 0.04)) ** 2 + (by / (W * 0.026)) ** 2 < 1
            put(ball, np.broadcast_to(np.array((158, 138, 62)) * (0.6 if back else 1), colour.shape), 1.0, y0)
        line = np.abs(xx - stem(yy)) < W * 0.014
        sheet[line] = (112, 88, 36)
        alpha[line] = 1
        height[line] = 1
    shrink = lambda a: np.asarray(Image.fromarray(a.astype(np.float32)).resize((w, h), Image.BOX))
    a = shrink(alpha)
    colour = np.dstack([shrink(sheet[..., i] * alpha) for i in range(3)]) / np.maximum(a, 0.02)[..., None]
    return colour, a, shrink(height) * 1.6


def tuft(w=512, h=256, over=3):
    W, H = w * over, h * over
    sheet, mask = Image.new("RGB", (W, H)), Image.new("L", (W, H))
    draw, cut = ImageDraw.Draw(sheet), ImageDraw.Draw(mask)
    for i in range(210):
        x = W * (0.5 + random.normal(0, 0.15))
        tall = H * random.uniform(0.45, 0.98) * (1 - 1.1 * abs(x / W - 0.5))
        lean = (x / W - 0.5) * random.uniform(0.5, 1.7) * H + random.normal(0, H * 0.1)
        t = np.linspace(0, 1, 16)
        cx, cy = x + lean * t ** 1.8, H - tall * (t - 0.12 * t ** 3 * abs(lean) / H)
        half = over * random.uniform(2.2, 4.2) * np.sin(np.pi * (0.16 + 0.84 * t)) ** 0.6
        light = 0.45 + 0.6 * i / 210
        base = np.array((96, 108, 48)) * random.uniform(0.8, 1.2) if random.random() < 0.75 else np.array((140, 108, 48))
        for k in range(15):
            quad = [(cx[k] - half[k], cy[k]), (cx[k] + half[k], cy[k]), (cx[k + 1] + half[k + 1], cy[k + 1]), (cx[k + 1] - half[k + 1], cy[k + 1])]
            shade = light * (0.6 + 0.6 * t[k])
            draw.polygon(quad, fill=tuple(int(min(255, c * shade)) for c in base))
            cut.polygon(quad, fill=255)
    a = np.asarray(mask.resize((w, h), Image.BOX)) / 255
    s = np.asarray(sheet, float) * (np.asarray(mask)[..., None] > 0)
    c = np.dstack([np.asarray(Image.fromarray(s[..., i].astype(np.float32)).resize((w, h), Image.BOX)) for i in range(3)])
    return c / np.maximum(a, 0.02)[..., None], a, c.mean(axis=-1) / 90


def table(size=256, over=4):
    s = size * over
    height = Image.new("F", (s, s))
    draw = ImageDraw.Draw(height)
    middle = np.array([s / 2, s / 2])
    edge = lambda a: s * (0.43 + 0.03 * np.sin(a * 3 + 1) + 0.025 * np.sin(a * 5) + 0.015 * np.sin(a * 11))

    def grow(p, a, wide, left):
        out = np.hypot(*(p - middle))
        if left == 0 or out > edge(np.arctan2(*(p - middle)[::-1])):
            return
        q = p + np.array([np.cos(a), np.sin(a)]) * s * random.uniform(0.028, 0.045)
        draw.line([tuple(p), tuple(q)], fill=0.45 + 0.4 * out / s, width=max(3, int(wide)))
        turn = np.arctan2(*(q - middle)[::-1])
        grow(q, a * 0.6 + (a + (turn - a + np.pi) % (2 * np.pi) - np.pi) * 0.4 + random.normal(0, 0.16), wide * 0.93, left - 1)
        if random.random() < 0.3 + 0.5 * out / s:
            grow(q, a + random.choice([-1, 1]) * random.uniform(0.35, 0.7), wide * 0.88, left - 1)
    for a in np.linspace(0, 2 * np.pi, 30)[:-1]:
        grow(middle + random.normal(0, s * 0.02, 2), a, over * 4.6, 15)
    for _ in range(2600):
        a, d = random.uniform(0, 2 * np.pi), np.sqrt(random.uniform(0, 1))
        r = d * edge(a) * 0.985
        x, y = middle + np.array([np.cos(a), np.sin(a)]) * r
        b = over * random.uniform(0.9, 1.9)
        draw.ellipse([x - b, y - b, x + b, y + b], fill=0.75 + 0.25 * d)
    h = ndimage.gaussian_filter(np.asarray(height.resize((size, size), Image.BOX)), 0.3)
    yy, xx = np.mgrid[0:size, 0:size] - size / 2
    away = np.hypot(xx, yy) / size
    solid = np.clip((0.4 - away) * 40, 0, 1)
    alpha = np.maximum(np.clip(h * 3, 0, 1), solid)
    colour = mix((84, 72, 56), (188, 168, 126), np.clip(h, 0, 1)) + 34 * np.clip((away - 0.34) * 9, 0, 1)[..., None] * (h > 0.3)[..., None]
    return colour, alpha, h * 2.2


def brain(size=256):
    s = size
    a, b = np.ones((s, s)), np.zeros((s, s))
    b[random.random((s, s)) < 0.12] = 0.6
    b = ndimage.gaussian_filter(b, 1, mode="wrap")
    around = np.array([[0.05, 0.2, 0.05], [0.2, -1, 0.2], [0.05, 0.2, 0.05]])
    for _ in range(5200):
        r = a * b * b
        a += 1.0 * ndimage.convolve(a, around, mode="wrap") - r + 0.029 * (1 - a)
        b += 0.5 * ndimage.convolve(b, around, mode="wrap") + r - (0.029 + 0.057) * b
    h = np.clip((b - b.min()) / (np.percentile(b, 97) - b.min()), 0, 1)
    h = ndimage.gaussian_filter(h, 0.6, mode="wrap")
    tone = smooth_noise(s, s, 30, 2)
    colour = mix((58, 56, 44), (158, 146, 108), h ** 0.9) * (1 + 0.1 * tone[..., None])
    return colour, np.ones((s, s)), h * 5


def polyps(size, count, wide):
    p = random.uniform(0, size, (count, 2))
    tree = cKDTree(p, boxsize=size)
    yy, xx = np.mgrid[0:size, 0:size]
    d, _ = tree.query(np.dstack([xx, yy]).reshape(-1, 2))
    d = d.reshape(size, size) / wide
    return np.clip(1 - d, 0, 1) ** 0.6 - 0.8 * (d < 0.28)


def bark(size=256):
    h = polyps(size, 620, 5.2)
    up = 1 - np.mgrid[0:size, 0:size][0] / size  # 1 at the tip of a branch
    colour = mix((112, 84, 74), (196, 160, 136), np.clip(h * 0.7 + 0.2, 0, 1))
    colour = mix(np.ones(3), np.ones(3), up) * colour
    pale = np.clip((up - 0.62) / 0.38, 0, 1) ** 1.3
    colour = colour * (1 - pale[..., None]) + np.array((226, 214, 206)) * (0.86 + 0.14 * h[..., None]) * pale[..., None]
    return colour, np.ones((size, size)), h * 2


def sponge(size=256):
    yy, xx = np.mgrid[0:size, 0:size]
    ribs = np.sin(xx / size * 2 * np.pi * 11 + smooth_noise(size, size, 18) * 1.4) * 0.5 + 0.5
    pits = polyps(size, 900, 3.4)
    h = 0.6 * ribs + 0.4 * pits
    colour = mix((104, 70, 40), (190, 148, 84), np.clip(h, 0, 1)) * (1 + 0.08 * smooth_noise(size, size, 24)[..., None])
    inside = yy < size * 0.12
    colour[inside] = (24, 17, 14)
    lip = (yy >= size * 0.12) & (yy < size * 0.17)
    colour[lip] = colour[lip] * 0.4 + np.array((214, 180, 120)) * 0.6
    return colour, np.ones((size, size)), np.where(inside, 0, h) * 2.4


def rock(w=512, h=256):
    p = Image.open(f"{GROUND}/Reef_C.png").convert("RGB").resize((512, 512), Image.LANCZOS).crop((0, 0, w, h))
    c = np.asarray(p, float)
    grey = c.mean(axis=-1)
    c = grey[..., None] * 0.6 + c * 0.4
    c = ndimage.gaussian_filter(c, (0.7, 0.7, 0)) * 0.62 + 34
    grey = c.mean(axis=-1)
    crust = np.clip(smooth_noise(h, w, 22) * 1.6 - 0.3, 0, 1)
    c = c * (1 - 0.55 * crust[..., None]) + np.array((134, 88, 92)) * (grey[..., None] / 110) * 0.55 * crust[..., None]
    moss = np.clip(smooth_noise(h, w, 16) * 1.6 - 0.5, 0, 1)
    c = c * (1 - 0.5 * moss[..., None]) + np.array((112, 104, 52)) * (grey[..., None] / 110) * 0.5 * moss[..., None]
    return c, np.ones((h, w)), ndimage.gaussian_filter(grey, 1) / 40


colour = np.zeros((1024, 1024, 3))
alpha = np.zeros((1024, 1024))
normal = np.zeros((1024, 1024, 3))
normal[..., 2] = 1
for make, x, y in ((fan, 0, 0), (kelp, 512, 0), (table, 768, 0), (brain, 768, 256), (bark, 768, 512),
                   (sponge, 768, 768), (tuft, 0, 512), (rock, 0, 768)):
    c, a, bumps = make()
    h, w = a.shape
    colour[y:y + h, x:x + w] = c
    alpha[y:y + h, x:x + w] = a
    dy, dx = np.gradient(ndimage.gaussian_filter(np.asarray(bumps, float), 0.7))
    n = np.dstack([-dx, dy, np.ones((h, w))])
    normal[y:y + h, x:x + w] = n / np.linalg.norm(n, axis=-1, keepdims=True)
# Spread the colour into the gaps, or the edges would be drawn black.
gap = alpha < 0.5
for x, y, w, h in ((0, 0, 512, 512), (512, 0, 256, 1024), (768, 0, 256, 256), (0, 512, 512, 256)):
    part = np.s_[y:y + h, x:x + w]
    _, (r, c) = ndimage.distance_transform_edt(gap[part], return_indices=True)
    colour[part] = colour[part][r, c]
alpha = np.clip((alpha - 0.3) * 2.4, 0, 1)
Image.fromarray(np.dstack([np.clip(colour, 0, 255), alpha * 255]).astype(np.uint8), "RGBA").save(f"{OUT}/Reef.png", optimize=True)
Image.fromarray(((normal * 0.5 + 0.5) * 255).astype(np.uint8)).save(f"{OUT}/Reef_N.png", optimize=True)
