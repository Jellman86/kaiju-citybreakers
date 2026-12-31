"""Store icon, step 2 of 2: paints the layers from icon_scene.py as a poster.

Flat bands of light, a thick ink line, a hard rim light, glowing eyes, and a backdrop drawn
here in code. No picture comes from anywhere but our own models and this file.

    ~/kaiju-ci/py/bin/python icon/icon_style.py <look> <folder with the .npz> [more looks...]

Writes <folder>/<look>.png (1024 x 1024, no alpha). The looks are in icon_looks.py.
"""
import os, sys
import numpy as np
from scipy import ndimage as nd
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

OUT = 1024
ID_KAIJU, ID_TOWER, ID_HELD, ID_PROP = 1, 2, 3, 4


def rgb(*c):
    return np.array(c, np.float32) / 255


INK = rgb(21, 16, 14)


def srgb(x):
    return np.clip(x, 0, 1) ** (1 / 2.2)


def lum(x):
    return x @ np.array([0.2126, 0.7152, 0.0722], np.float32)


def saturate(x, by):
    g = lum(x)[..., None]
    return np.clip(g + (x - g) * by, 0, 1)


def mix(a, b, t):
    t = np.asarray(t, np.float32)
    if t.ndim == 2: t = t[..., None]
    return a * (1 - t) + b * t


def step(x, edge, soft=0.0):
    if np.ndim(soft) == 0 and soft <= 0: return (x > edge).astype(np.float32)
    return np.clip((x - edge) / soft + 0.5, 0, 1)


def grid(n):
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    return (x + 0.5) / n, (y + 0.5) / n


# ---- backdrops ------------------------------------------------------------------------------
def backdrop(n, look):
    """Sky top to bottom, a disc of light, rays from it, and dots that thin out."""
    x, y = grid(n)
    b = look["backdrop"]
    stops = b["sky"]
    out = np.zeros((n, n, 3), np.float32)
    for (y0, c0), (y1, c1) in zip(stops, stops[1:]):
        t = np.clip((y - y0) / (y1 - y0), 0, 1)
        out = np.where(((y >= y0) & (y <= y1))[..., None], mix(c0, c1, t), out)
    out = np.where((y < stops[0][0])[..., None], stops[0][1], out)
    out = np.where((y > stops[-1][0])[..., None], stops[-1][1], out)
    cx, cy = b.get("center", (0.5, 0.4))
    r = np.hypot(x - cx, y - cy)
    a = np.arctan2(y - cy, x - cx)
    if "rays" in b:
        count, color, strength, spin = b["rays"]
        # Rays of uneven width, so it reads as drawn and not as a pattern.
        wave = np.sin(a * count + spin) + 0.45 * np.sin(a * (count * 0.5 + 1) + 1.3 + spin)
        ray = step(wave, 0.25, 0.02 / np.maximum(r, 0.05)) * np.clip(r / 0.25, 0, 1)
        out = mix(out, color, ray * strength)
    if "disc" in b:
        radius, color, edge = b["disc"]
        # A torn edge: the radius wobbles.
        # `edge` is how far its points stand out: 0 is a plain disc, more is a burst.
        tri = np.abs(((a / (2 * np.pi) * b.get("points", 18) + 0.25) % 1) - 0.5) * 2
        d = step(radius * (1 + edge * (tri - 0.5)) - r, 0, 0.003)
        out = mix(out, color, d)
        if "halo" in b:
            hr, hc, hs = b["halo"]
            out = mix(out, hc, np.clip(1 - (r - radius) / hr, 0, 1) ** 2 * hs * (1 - d))
    if "dots" in b:
        pitch, color, y_from, y_to, turn = b["dots"]
        c, s = np.cos(turn), np.sin(turn)
        u, v = (x * c + y * s) / pitch, (-x * s + y * c) / pitch
        cell = np.hypot(u - np.round(u), v - np.round(v))
        size = np.clip((y - y_from) / (y_to - y_from), 0, 1) * 0.62
        out = mix(out, color, step(size - cell, 0, 0.06))
    return out


def plumes(out, look, px):
    """Smoke going up behind the kaiju: a string of puffs, flat, with an ink line."""
    n = out.shape[0]
    x, y = grid(n)
    for (x0, y0, size, lean, seed), color in look["plumes"]:
        rng = np.random.default_rng(seed)
        puff = np.zeros((n, n), bool); shine = np.zeros((n, n), bool)
        cx, cy, r = x0, y0, size * 0.45
        for i in range(9):
            puff |= np.hypot(x - cx, y - cy) < r
            shine |= np.hypot(x - cx + r * 0.25, y - cy + r * 0.3) < r * 0.62
            cy -= r * rng.uniform(0.75, 1.05); cx += lean * r + rng.uniform(-0.5, 0.5) * r; r *= rng.uniform(1.05, 1.22)
        out = mix(out, INK, thick(puff, 5 * px))
        out = mix(out, color, puff)
        out = mix(out, np.clip(color * 1.35 + 0.04, 0, 1), shine & puff)
    return out


def jets(out, look, px):
    """The commanders' side, small against the sky: yellow darts with a white trail each.
    A jet is (x, y, length, heading in degrees, bend of its trail, length of its trail)."""
    n = out.shape[0]
    trail = Image.new("L", (n, n), 0); body = Image.new("L", (n, n), 0); edge = Image.new("L", (n, n), 0)
    dt, db, de = ImageDraw.Draw(trail), ImageDraw.Draw(body), ImageDraw.Draw(edge)
    for x0, y0, size, heading, bend, tail in look["jets"]:
        a = np.radians(heading)
        fwd, side = np.array([np.cos(a), -np.sin(a)]), np.array([np.sin(a), np.cos(a)])
        at = np.array([x0, y0]) * n
        L = size * n
        # The trail first: a curve behind it that thins to nothing.
        for t in np.linspace(0, 1, 90):
            p = at - fwd * (L * 0.45 + tail * n * t) + side * bend * n * t * t
            r = L * 0.11 * (1 - t) ** 0.7 + 0.5
            dt.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=255)
        shape = [(0.6, 0), (0.2, 0.09), (-0.3, 0.44), (-0.44, 0.44), (-0.36, 0.1), (-0.5, 0.2), (-0.58, 0.2), (-0.5, 0),
                 (-0.58, -0.2), (-0.5, -0.2), (-0.36, -0.1), (-0.44, -0.44), (-0.3, -0.44), (0.2, -0.09)]
        pts = [tuple(at + fwd * u * L + side * v * L) for u, v in shape]
        de.polygon(pts, fill=255); de.line(pts + pts[:1], fill=255, width=max(2, int(5 * px)), joint="curve")
        db.polygon(pts, fill=255)
    f = lambda im: np.asarray(im, np.float32) / 255
    out = mix(out, look.get("trail", rgb(255, 250, 236)), f(trail) * 0.92)
    out = mix(out, INK, f(edge))
    return mix(out, look.get("jet", rgb(255, 200, 10)), f(body))


# ---- the painter ----------------------------------------------------------------------------
def edges(mask_or_value, limit):
    v = mask_or_value.astype(np.float32)
    gx = np.abs(np.diff(v, axis=1, prepend=v[:, :1]))
    gy = np.abs(np.diff(v, axis=0, prepend=v[:1]))
    return np.maximum(gx, gy) > limit


def thick(mask, width):
    """Grows a line to a width in pixels, with a soft pixel at the rim."""
    return np.clip(width - nd.distance_transform_edt(~mask) + 0.5, 0, 1)


def flats(color, where, count, px):
    """Snaps the skin to a handful of its own colours, as a painter with few pots would."""
    pts = color[where]
    rng = np.random.default_rng(7)
    sample = pts[rng.choice(len(pts), min(len(pts), 40000), replace=False)]
    # Start from colours far apart, so a small bright area (teeth, mouth) keeps a pot of its own.
    mids = [sample[0]]
    for _ in range(count - 1):
        far = np.min([((sample - m) ** 2).sum(1) for m in mids], 0)
        mids.append(sample[far.argmax()])
    mids = np.array(mids)
    for _ in range(12):
        near = ((sample[:, None] - mids[None]) ** 2).sum(-1).argmin(1)
        mids = np.array([sample[near == i].mean(0) if (near == i).any() else mids[i] for i in range(count)])
    # Vote in a small neighbourhood so areas have clean edges and no speckle.
    votes = np.stack([nd.gaussian_filter(-((color - m) ** 2).sum(-1), 2.6 * px) for m in mids], -1)
    return mids[votes.argmax(-1)].astype(np.float32)


def paint(d, look):
    n = d["rgba"].shape[0]
    px = n / 1024
    alpha = d["rgba"][..., 3]
    index = np.rint(d["index"]).astype(int)
    solid = alpha > 0.5
    kaiju, tower, held = (index == ID_KAIJU) & solid, (index == ID_TOWER) & solid, (index == ID_HELD) & solid
    normal = d["normal"] @ d["camera"].T
    depth = np.where(solid, d["depth"], 1e4)
    light = nd.gaussian_filter(lum(d["light"]) / 4.0, look["kaiju"].get("soft", 2.2) * px)
    ao = nd.gaussian_filter(d["ao"], 1.0 * px)
    glow_l = lum(d["glow"])
    k = look["kaiju"]

    # Colour of the skin, flattened a little so it reads as paint.
    base = srgb(d["color"])
    base = nd.gaussian_filter(base, (k.get("smooth", 1.5) * px, k.get("smooth", 1.5) * px, 0))
    base = base ** k.get("gamma", 1.0)
    if k.get("flats"):
        base = flats(base, kaiju & (glow_l < 0.08), k["flats"], px)
    base = saturate(base, k.get("saturation", 1.3))
    if "tint" in k:
        base = base * k["tint"]
    if "recolor" in k:
        # Poster look: skin goes to one dark colour, keeping only a hint of its own.
        dark, keep, bone = k["recolor"]
        pale = step(nd.gaussian_filter(lum(base), 2 * px), k.get("pale_at", 0.5), 0.03)
        base = mix(mix(np.broadcast_to(dark, base.shape), base, keep), bone, pale)
    raw = nd.gaussian_filter(srgb(d["color"]), (2 * px, 2 * px, 0))
    # Told apart by the colour the game gave them: bone and belly are pale and nearly grey,
    # fins and frills are red, the inside of the mouth is red and dark.
    pale_skin = step(lum(raw), k.get("teeth_at", 0.55), 0.04) * step(0.30, (raw.max(-1) - raw.min(-1)) / np.maximum(raw.max(-1), 1e-3), 0.05)
    teeth = pale_skin * step(lum(raw), 0.70, 0.04)
    fin = step(raw[..., 0] - raw[..., 1], 0.20, 0.06) * step(lum(raw), 0.36, 0.04) * (1 - pale_skin)
    if "fin" in k:
        # Fins and frills in one pot of paint, keeping a little of their own marking.
        base = mix(base, np.broadcast_to(k["fin"], base.shape), fin * k.get("fin_flat", 0.7))
    lit_at, mid_at = k.get("bands", (0.30, 0.06))
    # Warm skin (fins, mouth) is thin and rippled: it takes light more easily, and its shadow
    # goes to deep red, where a blue shadow would turn it to mud.
    warm_skin = fin
    light = light + warm_skin * k.get("warm_light", 0.0)
    lit = step(light, lit_at, 0.02) * step(ao, k.get("crease", 0.35), 0.05)
    mid = step(light, mid_at, 0.02)
    shade_c, mid_c, lit_c = k["shade"], k["mid"], k["lit"]
    if "warm_shade" in k:
        shade_c = mix(np.broadcast_to(shade_c, base.shape), k["warm_shade"], warm_skin)
        mid_c = mix(np.broadcast_to(mid_c, base.shape), k.get("warm_mid", k["mid"]), warm_skin)
    body = base * shade_c
    body = mix(body, base * mid_c, mid)
    body = mix(body, np.clip(base * lit_c + k.get("lift", 0.0), 0, 1), lit)
    if "teeth" in k:
        # Teeth, claws and brow plates: bone in the light, a pale violet in the shade, never dark.
        body = mix(body, mix(k["teeth"] * k.get("teeth_shade", rgb(214, 204, 238)), k["teeth"], lit), pale_skin)
    inside = step(raw[..., 0] - np.maximum(raw[..., 1], raw[..., 2]), 0.06, 0.03) * (1 - step(lum(raw), k.get("mouth_below", 0.33), 0.04)) * kaiju
    if "mouth" in k:
        # The inside of the mouth is one hot colour whatever the light, so the teeth stand out.
        body = mix(body, mix(k["mouth"] * 0.72, k["mouth"], mid), inside)
    if "lit_ink" in k:
        # Poster look: where light falls on ink it turns to the second pot, not to grey.
        body = mix(body, k["lit_ink"], lit * (1 - pale))

    # Rim light: a hard band where the skin turns away, on the side the light is on.
    rx, ry = k.get("rim_from", (0.7, 0.6))
    facing = np.clip(normal[..., 0] * rx + normal[..., 1] * ry, 0, 1)
    rim = step((1 - np.clip(normal[..., 2], 0, 1)) ** 1.5 * facing, k.get("rim_at", 0.42), 0.03)
    body = mix(body, k["rim"], rim * k.get("rim_strength", 0.9))
    if "rim2" in k:
        rx2, ry2, c2, at2 = k["rim2"]
        smooth_n = nd.gaussian_filter(normal, (2.5 * px, 2.5 * px, 0))
        f2 = np.clip(smooth_n[..., 0] * rx2 + smooth_n[..., 1] * ry2, 0, 1)
        body = mix(body, c2, step((1 - np.clip(smooth_n[..., 2], 0, 1)) ** 1.5 * f2, at2, 0.03) * 0.9 * (1 - teeth) * (1 - fin * k.get("rim2_off_fins", 0.0)))

    # Lights on the body: eyes, veins, lure. Flat, bright, with a white heart.
    is_glow = glow_l > 0.08
    hue = d["glow"] / np.maximum(d["glow"].max(-1, keepdims=True), 1e-4)
    hue = saturate(srgb(hue), 1.2)
    hot = step(nd.gaussian_filter(is_glow.astype(np.float32), 2.5 * px), 0.93, 0.05)
    # Only the warm lamps (the eyes) get a white heart; the rest stay coloured so the eyes win.
    warm = step(d["glow"][..., 0] - d["glow"][..., 2], 0.0, 0.05)
    lamp = mix(hue, np.ones(3, np.float32), hot * k.get("glow_core", 0.75) * warm)
    lamp = mix(lamp, lamp * k.get("cool_glow", rgb(255, 255, 255)), 1 - warm)
    if "glow_fade" in k:
        # Lamps low on the body (the pearl on its chest) are turned down, so the face keeps the eye.
        y0, y1, least = k["glow_fade"]
        fade = 1 - (1 - least) * np.clip((grid(n)[1] - y0) / (y1 - y0), 0, 1)
        lamp, hue = lamp * fade[..., None], hue * fade[..., None]
    body = mix(body, lamp, is_glow & kaiju)

    # Towers: two tones of one dark colour and lit windows.
    t = look["tower"]
    wall = mix(np.broadcast_to(t["shade"], body.shape), t["lit"], step(light, 0.12, 0.02))
    # A lighter band up each tower, so the row of them reads as depth and not as one black bar.
    wall = mix(wall, t.get("far", t["lit"]), np.clip((depth - t.get("near", 30)) / t.get("fade", 60), 0, 1) * t.get("haze", 0.0))
    window = np.where((glow_l > 0.08)[..., None], t["window"], t["dark"])
    is_window = (lum(d["color"]) < 0.06) | (glow_l > 0.08)
    walls = mix(wall, window, is_window)
    out = backdrop(n, look)
    if "plumes" in look:
        out = plumes(out, look, px)
    if "jets" in look and not look.get("jets_in_front"):
        out = jets(out, look, px)
    things = tower | held
    out = mix(out, body, kaiju)
    out = mix(out, walls, things)
    # Props (the bus): their own bright colours, in two bands of light.
    prop = (index == ID_PROP) & solid
    if prop.any():
        own = saturate(srgb(d["color"]), 1.15)
        toy = mix(own * look.get("prop_shade", rgb(196, 150, 190)), np.clip(own * look.get("prop_light", 1.06), 0, 1), step(light, 0.10, 0.02))
        if "prop_glow" in look:
            toy = mix(toy, look["prop_glow"], is_glow)
        out = mix(out, toy, prop)

    # Ink. One heavy line round everything, a lighter one where a thing passes in front of
    # another or the skin folds.
    line = look.get("line", {})
    fold = edges(np.log(depth), line.get("depth", 0.035)) & solid
    turn = np.zeros_like(solid)
    smooth = nd.gaussian_filter(normal, (1.5 * px, 1.5 * px, 0))
    smooth /= np.linalg.norm(smooth, axis=-1, keepdims=True) + 1e-6
    for ax in (0, 1):
        dot = (smooth * np.roll(smooth, int(2 * px), ax)).sum(-1)
        turn |= (dot < line.get("turn", 0.25)) & solid & np.roll(solid, 1, ax)
    turn &= (kaiju & (teeth < 0.5)) | held | prop
    # Where one colour of a prop meets another (window on body, tyre on body) there is a line.
    seam = edges(lum(srgb(d["color"])) * prop, 0.12) & prop
    part = edges(index.astype(np.float32) * solid, 0.5)
    # Short scraps of line are noise from the render; a drawn line is long.
    inner = fold | turn
    label, count = nd.label(inner, np.ones((3, 3)))
    inner &= (np.bincount(label.ravel())[label] >= line.get("scrap", 60) * px * px)
    # No line at all in and around the mouth: white teeth on red read better bare, and a line
    # round every tooth turns to scribble at this size.
    mouth_zone = nd.gaussian_filter(inside, 14 * px) > line.get("mouth_zone", 0.10)
    ink = np.maximum(thick(inner & (~mouth_zone | prop), line.get("inner", 2.2) * px), thick(part, line.get("part", 3.5) * px))
    ink = np.maximum(ink, thick(seam, line.get("seam", 1.5) * px))
    ink = step(nd.gaussian_filter(ink, 0.8 * px), 0.42, 0.35)
    ink *= solid
    win_edge = thick(edges(is_window.astype(np.float32), 0.5) & things, line.get("window", 1.2) * px) * things
    ink = np.maximum(ink, win_edge * 0.8)
    outer = thick(edges(solid.astype(np.float32), 0.5), line.get("outer", 7.0) * px)
    ink = np.maximum(ink, outer)
    out = mix(out, line.get("color", INK), ink)

    # Bloom from every lamp, over the ink.
    lamps = np.where(is_glow[..., None] & solid[..., None], np.where(kaiju[..., None], hue, np.where(prop[..., None], look.get("prop_glow", t["window"]), t["window"])), 0).astype(np.float32)
    for sigma, gain in look.get("bloom", ((6, 0.5), (26, 0.55))):
        out = out + nd.gaussian_filter(lamps, (sigma * px, sigma * px, 0)) * gain
    if "jets" in look and look.get("jets_in_front"):
        out = jets(out, look, px)
    # Ground the picture: darker at the foot, a touch at the corners.
    x, y = grid(n)
    foot = look.get("foot", (0.86, 0.75, INK))
    out = mix(out, foot[2], np.clip((y - foot[0]) / (1 - foot[0]), 0, 1) ** 1.3 * foot[1])
    corner = np.clip((np.hypot(x - 0.5, y - 0.5) - 0.55) / 0.3, 0, 1)
    out = out * (1 - look.get("corners", 0.35) * corner[..., None])
    return np.clip(out, 0, 1)


def finish(img):
    im = Image.fromarray((img * 255 + 0.5).astype(np.uint8), "RGB")
    return im.resize((OUT, OUT), Image.LANCZOS)


def strip(im):
    """The icon at 512, 150 and 64 on the grey of the Roblox home page."""
    sheet = Image.new("RGB", (512 + 150 + 64 + 40, 512), (35, 37, 39))
    sheet.paste(im.resize((512, 512), Image.LANCZOS), (0, 0))
    sheet.paste(im.resize((150, 150), Image.LANCZOS), (522, 0))
    sheet.paste(im.resize((64, 64), Image.LANCZOS), (692, 0))
    return sheet


if __name__ == "__main__":
    from icon_looks import LOOKS
    folder = sys.argv[2]
    for name in sys.argv[1].split(","):
        look = LOOKS[name]
        d = dict(np.load(os.path.join(folder, look["shot"] + ".npz")))
        im = finish(paint(d, look))
        im.save(os.path.join(folder, name + ".png"))
        strip(im).save(os.path.join(folder, name + "_strip.png"))
        print("PAINTED", name)
