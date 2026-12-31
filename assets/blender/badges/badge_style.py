"""Badges, step 2 of 2: paints the layers of badge_shots.py like the store icon, puts each on its
own ground and cuts it round. Roblox shows a badge as a circle, often no bigger than a thumb.

    ~/kaiju-ci/py/bin/python badges/badge_style.py <folder with the .npz> [name,name...]

Writes <folder>/badge_<name>.png (512 x 512) and sheet.png, all of them at 150 and 56 pixels.
"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "icon"))
from icon_style import INK, backdrop, grid, mix, paint, rgb, step, thick
from icon_looks import LOOKS as ICON

YELLOW, BONE, RED = rgb(255, 200, 10), rgb(255, 246, 222), rgb(244, 58, 44)
SKIN = ICON["a_loom"]["kaiju"]
TOWER = dict(shade=rgb(30, 20, 54), lit=rgb(62, 44, 104), window=rgb(255, 226, 110), dark=rgb(18, 12, 36))
ROCK = dict(saturation=1.35, smooth=2.5, soft=3.0, gamma=0.8, bands=(0.26, 0.05), shade=rgb(110, 84, 150), mid=rgb(206, 186, 214),
            lit=rgb(255, 255, 255) * 1.12, rim=rgb(255, 236, 170), rim_from=(0.75, 0.55), rim_at=0.42)
LINE = dict(outer=11.0, inner=3.2, part=6.0, seam=2.4)


def ground(low, high, ray, center=(0.5, 0.45), count=9, strength=0.5, **more):
    return dict(sky=[(0.0, high), (1.0, low)], center=center, rays=(count, ray, strength, 0.6), **more)


def look(shot, back, ring, **more):
    out = dict(shot=shot, backdrop=back, ring=ring, kaiju=ROCK, tower=TOWER, line=LINE, corners=0.0, foot=(0.98, 0.0, INK),
               prop_shade=rgb(150, 130, 190), bloom=((8, 0.4), (30, 0.35)))
    out.update(more)
    return out


# Commanders: yellow and white. Kaiju: hot and dark. The rest: the place it is about.
LOOKS = {
    "saved": look("badge_saved", ground(rgb(255, 176, 0), rgb(255, 214, 40), rgb(255, 240, 150), center=(0.5, 0.62), disc=(0.36, BONE, 0.0)), BONE),
    "smashed": look("badge_smashed", ground(rgb(160, 14, 50), rgb(240, 52, 40), rgb(255, 128, 40), disc=(0.40, rgb(255, 190, 40), 0.22), points=14), RED,
                    tower=dict(TOWER, shade=rgb(44, 14, 44), lit=rgb(86, 28, 70))),
    "grown": look("badge_grown", ground(rgb(60, 16, 96), rgb(120, 22, 120), rgb(200, 40, 140), disc=(0.38, rgb(255, 110, 60), 0.16), points=20), RED,
                  kaiju=SKIN, line=dict(LINE, inner=2.6)),
    "pilot": look("badge_pilot", ground(rgb(255, 150, 60), rgb(70, 150, 230), rgb(255, 255, 255), strength=0.18, center=(0.2, 0.9)), YELLOW,
                  prop_glow=rgb(255, 226, 110), prop_light=1.35),
    "climber": look("badge_climber", ground(rgb(255, 176, 0), rgb(255, 214, 40), rgb(255, 240, 150)), YELLOW, prop_glow=RED),
    "nest": look("badge_nest", ground(rgb(255, 120, 50), rgb(214, 40, 90), rgb(255, 170, 60), strength=0.45, disc=(0.34, rgb(255, 206, 70), 0.0)), RED,
                 prop_glow=rgb(110, 255, 230), prop_shade=rgb(150, 120, 190), prop_light=1.35),
    "treasure": look("badge_treasure", ground(rgb(12, 96, 84), rgb(20, 150, 120), rgb(120, 230, 180), count=13, strength=0.6), YELLOW,
                     prop_glow=rgb(255, 214, 40)),
    "deep": look("badge_deep", ground(rgb(6, 40, 78), rgb(14, 140, 160), rgb(110, 230, 220), center=(0.5, -0.15), count=17, strength=0.4), BONE,
                 prop_glow=rgb(255, 240, 150), bubbles=11),
    "moon": look("badge_moon", ground(rgb(24, 22, 40), rgb(10, 9, 20), rgb(24, 22, 40), strength=0.0, disc=(0.34, rgb(196, 192, 206), 0.0)), BONE,
                 prop_glow=rgb(255, 200, 60), prop_light=1.25, stars=5),
}
ORDER = ("first", "saved", "smashed", "grown", "pilot", "climber", "nest", "treasure", "deep", "moon")


def dots(img, look_):
    """Bubbles or stars behind whatever is in front."""
    n = img.shape[0]
    x, y = grid(n)
    if "bubbles" in look_:
        rng = np.random.default_rng(look_["bubbles"])
        for _ in range(11):
            cx, cy, r = rng.uniform(0.08, 0.92), rng.uniform(0.06, 0.9), rng.uniform(0.012, 0.04)
            d = np.hypot(x - cx, y - cy)
            img = mix(img, rgb(190, 250, 245), step(r - d, 0, 0.004) * 0.9)
            img = mix(img, rgb(20, 130, 150), step(r * 0.68 - np.hypot(x - cx - r * 0.12, y - cy - r * 0.12), 0, 0.004) * 0.9)
    if "stars" in look_:
        rng = np.random.default_rng(look_["stars"])
        for _ in range(46):
            cx, cy, r = rng.uniform(0, 1), rng.uniform(0, 0.95), rng.choice([0.004, 0.006, 0.010], p=[0.5, 0.35, 0.15])
            img = mix(img, BONE, step(r - (np.abs(x - cx) + np.abs(y - cy)), 0, 0.003))
    return img


def footprint(n):
    """The first badge: a kaiju was here. Three claws and a heel, stamped across a road."""
    x, y = grid(n)
    a = np.radians(24)
    u, v = (x - 0.5) * np.cos(a) + (y - 0.5) * np.sin(a), -(x - 0.5) * np.sin(a) + (y - 0.5) * np.cos(a)
    out = np.broadcast_to(rgb(255, 200, 10), (n, n, 3)).copy()
    out = mix(out, rgb(255, 224, 90), step(np.sin(np.arctan2(y - 0.5, x - 0.5) * 9 + 0.6), 0.2, 0.03) * 0.75)
    im = Image.new("L", (n, n), 0); d = ImageDraw.Draw(im)

    def blob(cx, cy, w, h, turn, count=80):
        t = np.linspace(0, 2 * np.pi, count)
        c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn))
        px, py = w * np.cos(t), h * np.sin(t)
        d.polygon([(float((cx + p * c - q * s) * n), float((cy + p * s + q * c) * n)) for p, q in zip(px, py)], fill=255)

    def claw(cx, cy, length, wide, turn):
        c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn))
        pts = [(-wide, 0), (-wide * 0.55, -length * 0.55), (0, -length), (wide * 0.55, -length * 0.55), (wide, 0)]
        d.polygon([(float((cx + p * c - q * s) * n), float((cy + p * s + q * c) * n)) for p, q in pts], fill=255)

    # The pad, wide in front and narrow at the heel, and four toes well clear of it.
    blob(0.5, 0.635, 0.170, 0.105, 0)
    blob(0.5, 0.715, 0.112, 0.105, 0)
    for turn, reach, big in ((-50, 0.235, 0.88), (-17, 0.265, 1.0), (17, 0.265, 1.0), (50, 0.235, 0.88)):
        c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn))
        at = lambda r: (0.5 + s * r, 0.64 - c * r)
        blob(*at(reach), 0.058 * big, 0.078 * big, turn)
        claw(*at(reach + 0.092 * big), 0.105 * big, 0.030 * big, turn)
    foot = np.asarray(im.rotate(-14, resample=Image.BICUBIC, translate=(0, int(-0.03 * n))), np.float32) / 255
    # Cracks run out from it.
    cr = Image.new("L", (n, n), 0); d = ImageDraw.Draw(cr)
    rng = np.random.default_rng(4)
    for k in range(9):
        ang = k / 9 * 2 * np.pi + rng.uniform(-0.2, 0.2)
        r, px, py, w = 0.20, 0.5, 0.53, 13.0
        pts = [(px + np.cos(ang) * r, py + np.sin(ang) * r)]
        for _ in range(4):
            r += rng.uniform(0.045, 0.075); ang += rng.uniform(-0.16, 0.16)
            pts.append((px + np.cos(ang) * r, py + np.sin(ang) * r))
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            d.line([(x0 * n, y0 * n), (x1 * n, y1 * n)], fill=255, width=max(2, int(w * n / 1024))); w *= 0.72
    out = mix(out, INK, np.asarray(cr, np.float32) / 255)
    out = mix(out, rgb(255, 246, 222), thick(foot > 0.5, 13 * n / 1024))
    return mix(out, INK, foot)


def ring(img, color):
    """Ink to the edge, a painted band, and ink again. The band wobbles a little, as if by hand."""
    n = img.shape[0]
    x, y = grid(n)
    r, a = np.hypot(x - 0.5, y - 0.5), np.arctan2(y - 0.5, x - 0.5)
    wob = 0.0022 * np.sin(a * 7 + 1) + 0.0016 * np.sin(a * 13 + 2)
    img = mix(img, INK, step(r - (0.424 + wob), 0, 0.003))
    img = mix(img, color, step(r - (0.440 + wob), 0, 0.003) * step(0.474 + wob * 0.6 - r, 0, 0.003))
    return img


def badge(name, folder):
    if name == "first":
        return ring(footprint(1536), YELLOW)
    own = LOOKS[name]
    d = dict(np.load(os.path.join(folder, own["shot"] + ".npz")))
    import icon_style
    plain = icon_style.backdrop
    icon_style.backdrop = lambda n, l: dots(backdrop(n, l), l)
    img = paint(d, own)
    icon_style.backdrop = plain
    return ring(img, own["ring"])


if __name__ == "__main__":
    folder = sys.argv[1]
    names = sys.argv[2].split(",") if len(sys.argv) > 2 else ORDER
    for name in names:
        if name != "first" and not os.path.exists(os.path.join(folder, LOOKS[name]["shot"] + ".npz")):
            continue
        im = Image.fromarray((badge(name, folder) * 255 + 0.5).astype(np.uint8), "RGB").resize((512, 512), Image.LANCZOS)
        im.save(os.path.join(folder, f"badge_{name}.png"))
        print("PAINTED", name)
    made = [k for k in ORDER if os.path.exists(os.path.join(folder, f"badge_{k}.png"))]
    big, small = 300, 56
    sheet = Image.new("RGB", (5 * (big + 12), 2 * (big + small + 24)), (35, 37, 39))
    for i, k in enumerate(made):
        im = Image.open(os.path.join(folder, f"badge_{k}.png"))
        for size, dy in ((big, 0), (small, big + 6)):
            hole = Image.new("L", (size * 4, size * 4), 0); ImageDraw.Draw(hole).ellipse([0, 0, size * 4 - 1, size * 4 - 1], fill=255)
            sheet.paste(im.resize((size, size), Image.LANCZOS), ((i % 5) * (big + 12) + 6, (i // 5) * (big + small + 24) + 6 + dy), hole.resize((size, size), Image.LANCZOS))
    sheet.save(os.path.join(folder, "sheet.png"))
