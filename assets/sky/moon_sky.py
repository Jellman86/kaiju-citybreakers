"""The sky over the moon, as the faces of a box: a real valley all the way round, and real stars.

    python moon_sky.py <band.img> <stars.npy> <folder to write to>

The mountains are those round Taurus-Littrow, where Apollo 17 landed, from the heights that
NASA's Lunar Orbiter measured (LOLA gridded data, LDEM_256_00N_90N_000_180: the rows from 29
to 16.5 degrees north). The stars are NASA's Deep Star Maps 2020. Both are free for anybody.
Small craters are made up: the heights are a hundred metres apart.

It is lit from where the game puts its sun late in the afternoon (SkyController), and the sun
itself is in it, because Roblox's own has a yellow haze round it.
"""
import os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

BAND, STARS, OUT = sys.argv[1:4]
N = int(os.environ.get("FACE", 1024))
R = 1737400.0
LAT, LON = 20.19, 30.77
EYE = 330.0
# The mountains are a third higher than they are, as they look to whoever stands under them.
TALLER = 1.35
SUN_AZ, SUN_UP = np.radians(265.0), np.radians(15.0)
SUN = np.array([np.sin(SUN_AZ) * np.cos(SUN_UP), np.cos(SUN_AZ) * np.cos(SUN_UP), np.sin(SUN_UP)])  # east, north, up
random = np.random.default_rng(17)

raw = np.memmap(BAND, dtype="<i2", mode="r").reshape(-1, 46080)


def measured(east, north):
    """The height that was measured, so many metres east and north of the middle."""
    row = (29 - (LAT + np.degrees(north / R))) * 256
    col = (LON + np.degrees(east / R / np.cos(np.radians(LAT)))) * 256
    low_r, high_r = int(row.min()) - 4, int(row.max()) + 5
    low_c, high_c = int(col.min()) - 4, int(col.max()) + 5
    part = np.asarray(raw[max(0, low_r):high_r, low_c:high_c], dtype=np.float32) * 0.5
    return ndimage.map_coordinates(part, [row - max(0, low_r), col - low_c], order=3, mode="nearest") * TALLER


def grid(half, step):
    line = np.arange(-half, half + step / 2, step, dtype=np.float32)
    east, north = np.meshgrid(line, line)
    return east, north


def pit(land, step, half, count, smallest, largest, power=2.1):
    """Craters of all sizes, far more small ones than big ones."""
    size = land.shape[0]
    u = random.random(count)
    a, b = smallest ** (1 - power), largest ** (1 - power)
    for radius, x, y in zip((a + (b - a) * u) ** (1 / (1 - power)), random.uniform(0, size, count), random.uniform(0, size, count)):
        r = radius / step
        reach = int(r * 2.2) + 2
        x0, y0 = int(x), int(y)
        left, right, low, high = max(0, x0 - reach), min(size, x0 + reach + 1), max(0, y0 - reach), min(size, y0 + reach + 1)
        if left >= right or low >= high:
            continue
        yy, xx = np.mgrid[low:high, left:right]
        d = np.hypot(xx - x, yy - y) / r
        depth = radius * 0.34 * random.uniform(0.35, 1) # Old ones are half full.
        bowl = np.where(d < 1, (d ** 2 - 1) * depth, 0) + np.where(d < 2.2, 0.2 * depth * np.exp(-((d - 1) / 0.32) ** 2), 0)
        land[low:high, left:right] += bowl
    return land


def rough(shape, step, waves):
    """A little unevenness, the same at every size."""
    out = np.zeros(shape, np.float32)
    for wave, height in waves:
        cells = [max(4, int(n * step / wave) + 4) for n in shape]
        coarse = random.normal(0, 1, cells).astype(np.float32)
        yy, xx = np.mgrid[0:shape[0], 0:shape[1]].astype(np.float32) * (step / wave)
        out += height * ndimage.map_coordinates(coarse, [yy + 1, xx + 1], order=3, mode="wrap")
    return out


class Ground:
    def __init__(self, half, step, craters, waves, under=None):
        self.half, self.step = half, step
        east, north = grid(half, step)
        land = measured(east, north).astype(np.float32)
        slope = np.hypot(*np.gradient(ndimage.gaussian_filter(land, 120 / step), step))
        # The floor of the valley is flat and full of craters, its walls are smooth.
        flat = np.clip(1 - slope / 0.22, 0.12, 1)
        marks = pit(np.zeros_like(land), step, half, *craters)
        land += marks * flat + rough(land.shape, step, waves) * (0.35 + 0.65 * (1 - flat))
        land -= (east ** 2 + north ** 2) / (2 * R)
        self.land = land
        gy, gx = np.gradient(land, step)
        normal = np.dstack([-gx, -gy, np.ones_like(gx)])
        self.normal = normal / np.linalg.norm(normal, axis=-1, keepdims=True)
        self.shade = self.shadow()

    def at(self, field, east, north):
        return ndimage.map_coordinates(field, [(north + self.half) / self.step, (east + self.half) / self.step], order=1, mode="nearest")

    def shadow(self):
        """How much of the sun gets to each place."""
        way = SUN[:2] / np.hypot(*SUN[:2])
        rise = np.tan(SUN_UP)
        clear = np.full(self.land.shape, 99.0, np.float32)
        rows, cols = np.mgrid[0:self.land.shape[0], 0:self.land.shape[1]].astype(np.float32)
        for away in np.geomspace(self.step * 1.5, min(self.half, 12000), 46):
            there = ndimage.map_coordinates(self.land, [rows + way[1] * away / self.step, cols + way[0] * away / self.step], order=1, mode="nearest")
            clear = np.minimum(clear, (self.land + rise * away - there) / away * 90)
        return np.clip(clear + 0.5, 0, 1)


near = Ground(13000, 13, (26000, 14, 420), ((900, 14), (260, 5), (90, 1.6)))
far = Ground(74000, 74, (30000, 110, 2300), ((2600, 26), (900, 10)))
floor = float(near.at(near.land, np.array([0.0]), np.array([0.0]))[0])
eye = floor + EYE

WIDE = N * 6
LOWEST, HIGHEST = np.radians(-89), np.radians(16)
TALL = int(WIDE * (HIGHEST - LOWEST) / (2 * np.pi))
azimuths = (np.arange(WIDE) + 0.5) / WIDE * 2 * np.pi
ups = HIGHEST - (np.arange(TALL) + 0.5) / TALL * (HIGHEST - LOWEST)
steps = np.geomspace(8, 74000, 2600)
seen = np.full((TALL, WIDE), np.nan, np.float32)  # how far off what is seen there is
for index, azimuth in enumerate(azimuths):
    east, north = np.sin(azimuth) * steps, np.cos(azimuth) * steps
    close = steps < 12800
    land = np.concatenate([near.at(near.land, east[close], north[close]), far.at(far.land, east[~close], north[~close])])
    up = np.maximum.accumulate(np.arctan2(land - eye, steps))
    # The first place that reaches as high as each line of the picture.
    found = np.searchsorted(up, ups)
    inside = found < len(steps)
    before = np.clip(found - 1, 0, len(steps) - 1)
    after = np.clip(found, 0, len(steps) - 1)
    span = np.maximum(up[after] - up[before], 1e-9)
    along = np.clip((ups - up[before]) / span, 0, 1)
    seen[inside, index] = (steps[before] * (1 - along) + steps[after] * along)[inside]
print("land", np.isfinite(seen).mean())

# What the light makes of it. Dust from the moon throws light back the way it came, so it is as
# bright at the edge as in the middle, and flat: that is what makes the moon look like the moon.
east, north = np.sin(azimuths)[None] * seen, np.cos(azimuths)[None] * seen
hit = np.isfinite(seen)
light, tone, where = np.zeros(seen.shape, np.float32), np.zeros(seen.shape, np.float32), np.where(hit)
e, n, d = east[hit], north[hit], seen[hit]
blend = np.clip((d - 9500) / 3000, 0, 1)


def both(name):
    a, b = getattr(near, name), getattr(far, name)
    return near.at(a, np.clip(e, -12900, 12900), np.clip(n, -12900, 12900)) * (1 - blend) + far.at(b, e, n) * blend


def normals():
    parts = []
    for axis in range(3):
        a = near.at(near.normal[..., axis], np.clip(e, -12900, 12900), np.clip(n, -12900, 12900))
        parts.append(a * (1 - blend) + far.at(far.normal[..., axis], e, n) * blend)
    out = np.stack(parts, -1)
    return out / np.linalg.norm(out, axis=-1, keepdims=True)


normal = normals()
up = np.broadcast_to(ups[:, None], seen.shape)[hit]
azimuth = np.broadcast_to(azimuths[None], seen.shape)[hit]
towards = -np.stack([np.sin(azimuth) * np.cos(up), np.cos(azimuth) * np.cos(up), np.sin(up)], -1)
to_sun, to_eye = np.clip(normal @ SUN, 0, 1), np.clip((normal * towards).sum(-1), 0.02, 1)
phase = np.clip((towards @ SUN) * 0.5 + 0.5, 0, 1)
lit = 2 * to_sun / (to_sun + to_eye) * 0.55 + to_sun * 0.75
value = lit * both("shade") * (0.62 + 0.5 * phase)
# Bright high ground, dark lava on the floor between, and freckles in both.
height = both("land") + (e ** 2 + n ** 2) / (2 * R) - floor
high = np.clip(height / 900, 0, 1)
speck = rough((512, 512), 1, ((160, 0.05), (40, 0.05), (9, 0.035)))
# Mirrored where it ends, or there is a line across the land.
dust = ndimage.map_coordinates(speck, [n / 60, e / 60], order=1, mode="mirror")
value = (value * (0.3 + 0.2 * high) + 0.021) * (1 + dust)
picture = np.zeros((TALL, WIDE, 3), np.float32)
picture[where] = value[:, None] * np.array([1.0, 0.985, 0.955], np.float32)
# Straight down there is nothing to see that the real ground does not cover.
plain = np.clip((np.degrees(-ups) - 30) / 25, 0, 1)[:, None, None]
picture = picture * (1 - plain) + np.array([0.115, 0.113, 0.11], np.float32) * plain
cover = ndimage.uniform_filter(hit.astype(np.float32), 3)

stars = np.load(STARS)  # celestial, right ascension to the left from the middle


def turn(x, y, z):
    """From a way in the game (X east, Y up, Z south) to one among the stars."""
    v = np.stack([x, -z, y], -1).astype(np.float64)  # east, north, up
    v /= np.linalg.norm(v, axis=-1, keepdims=True)
    # The heart of the Milky Way goes over the mountains across from the sun, its band aslant.
    heart_az, heart_up = np.radians(62), np.radians(27)
    a = np.array([np.sin(heart_az) * np.cos(heart_up), np.cos(heart_az) * np.cos(heart_up), np.sin(heart_up)])
    side = np.cross(a, [0, 0, 1])
    side /= np.linalg.norm(side)
    over = np.cross(side, a)
    tilt = np.radians(38)
    b = side * np.cos(tilt) + over * np.sin(tilt)
    c = np.cross(a, b)

    def sky(ra, dec):
        ra, dec = np.radians(ra), np.radians(dec)
        return np.array([np.cos(dec) * np.cos(ra), np.cos(dec) * np.sin(ra), np.sin(dec)])
    heart, pole = sky(266.4, -28.94), sky(192.86, 27.13)
    along = np.cross(pole, heart)
    return (v @ a)[..., None] * heart + (v @ b)[..., None] * along + (v @ c)[..., None] * pole


def starlight(x, y, z):
    v = turn(x, y, z)
    ra, dec = np.arctan2(v[..., 1], v[..., 0]), np.arcsin(np.clip(v[..., 2], -1, 1))
    H, W, _ = stars.shape
    px, py = (0.5 - ra / (2 * np.pi)) % 1 * W - 0.5, (0.5 - dec / np.pi) * H - 0.5
    return np.stack([ndimage.map_coordinates(stars[..., k], [py, px], order=1, mode="grid-wrap") for k in range(3)], -1)


s = (np.arange(N) + 0.5) / N * 2 - 1
u, v = np.meshgrid(s, s)
one = np.ones_like(u)
# Which way each point of each face looks (day_sky.py). Dn was tried in Studio too.
FACES = {"Ft": (u, -v, -one), "Bk": (-u, -v, one), "Rt": (-one, -v, -u), "Lf": (one, -v, u), "Up": (-v, one, -u), "Dn": (v, -one, -u)}
os.makedirs(OUT, exist_ok=True)
sun_way = np.array([SUN[0], SUN[2], -SUN[1]])
for name, (x, y, z) in FACES.items():
    length = np.sqrt(x * x + y * y + z * z)
    up, azimuth = np.arcsin(y / length), np.arctan2(x, -z) % (2 * np.pi)
    row, col = (HIGHEST - up) / (HIGHEST - LOWEST) * TALL - 0.5, azimuth / (2 * np.pi) * WIDE - 0.5
    clip = np.clip(row, 0, TALL - 1)
    # Two samples each way: the picture is finer than the face.
    ground = np.stack([ndimage.map_coordinates(picture[..., k], [clip, col], order=1, mode="grid-wrap") for k in range(3)], -1)
    solid = np.where(row < 0, 0, ndimage.map_coordinates(cover, [clip, col], order=1, mode="grid-wrap"))[..., None]
    sky = starlight(x, y, z)
    # The faint band shows, the bright stars do not burn out.
    level = sky.max(-1, keepdims=True)
    # As faint as it is, the band is blown up a good deal, and what is dim is kept dim.
    curve = 1 - np.exp(-level * 5.5)
    sky = sky / np.maximum(level, 1e-6) * curve ** 1.25 * 0.62
    away = np.degrees(np.arccos(np.clip((x * sun_way[0] + y * sun_way[1] + z * sun_way[2]) / length, -1, 1)))
    sky = sky * np.clip((away - 14) / 46, 0, 1)[..., None]
    colour = sky * (1 - solid) + ground * solid
    # No air, so no haze: a hard white disc, and the glare is in the eye that looks at it.
    glare = 0.55 * np.exp(-(away / 2.6) ** 1.1) + 0.16 * np.exp(-away / 9)
    across, over = np.degrees(azimuth - SUN_AZ) * np.cos(up), np.degrees(up - SUN_UP)
    for ray in (0, 60, 120):
        t = np.radians(ray + 15)
        along, aside = across * np.cos(t) + over * np.sin(t), -across * np.sin(t) + over * np.cos(t)
        glare = glare + 0.5 * np.exp(-np.abs(aside) / 0.12) * np.exp(-np.abs(along) / 3.2)
    disc = np.clip((1.15 - away) / 0.12, 0, 1)
    colour = colour + (glare + disc * 2)[..., None] * np.array([1.0, 0.985, 0.95])
    colour = np.clip(colour, 0, 1)
    shown = np.where(colour <= 0.0031308, colour * 12.92, 1.055 * colour ** (1 / 2.4) - 0.055)
    # A little unevenness, or the black shows steps.
    shown = shown + random.uniform(-0.5, 0.5, shown.shape) / 255
    Image.fromarray((np.clip(shown, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"{OUT}/MoonSky{name}.png", optimize=True)
    print(name, colour.mean())
