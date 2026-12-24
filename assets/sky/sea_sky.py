# The surface of the sea seen from the bottom, as the faces of a sky box.
#   uv run --with numpy --with pillow sea_sky.py OUT
import sys
import numpy as np
from PIL import Image

N = 1024
rng = np.random.default_rng(7)
s = (np.arange(N) + 0.5) / N * 2 - 1
u, v = np.meshgrid(s, -s)


def ramp(y):
    stops = [(-1.0, (6, 26, 44)), (-0.25, (12, 52, 76)), (0.0, (24, 92, 116)), (0.2, (28, 112, 138)),
             (0.5, (38, 140, 164)), (0.75, (66, 178, 194)), (0.93, (130, 222, 222)), (1.0, (206, 250, 240))]
    ys = [a for a, _ in stops]
    return np.stack([np.interp(y, ys, [c[i] for _, c in stops]) for i in range(3)], -1)


def noise(x, z, cells, seed):
    g = np.random.default_rng(seed).random((64, 64))
    x, z = x * cells, z * cells
    xi, zi = np.floor(x).astype(int), np.floor(z).astype(int)
    fx, fz = x - xi, z - zi
    fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
    a, b = g[zi % 64, xi % 64], g[zi % 64, (xi + 1) % 64]
    c, d = g[(zi + 1) % 64, xi % 64], g[(zi + 1) % 64, (xi + 1) % 64]
    return (a * (1 - fx) + b * fx) * (1 - fz) + (c * (1 - fx) + d * fx) * fz


def caustic(x, z, cells, seed):
    # Bright threads between cells: the edges of a warped Voronoi pattern.
    x = x + (noise(x, z, 3, seed) - 0.5) * 0.35
    z = z + (noise(x + 5, z, 3, seed + 1) - 0.5) * 0.35
    pts = np.random.default_rng(seed + 2).random((64, 64, 2))
    X, Z = x * cells, z * cells
    xi, zi = np.floor(X).astype(int), np.floor(Z).astype(int)
    best, second = np.full(x.shape, 9.0), np.full(x.shape, 9.0)
    for dx in (-1, 0, 1):
        for dz in (-1, 0, 1):
            p = pts[(zi + dz) % 64, (xi + dx) % 64]
            d = np.hypot(xi + dx + p[..., 0] - X, zi + dz + p[..., 1] - Z)
            nearer = d < best
            second = np.where(nearer, best, np.minimum(second, d))
            best = np.where(nearer, d, best)
    return np.clip(1 - (second - best) * 3.2, 0, 1) ** 2


def save(name, picture):
    picture = picture + rng.normal(0, 1.1, picture.shape[:2])[..., None]
    Image.fromarray(np.clip(picture, 0, 255).astype("uint8")).save(f"{sys.argv[1]}/{name}.png")




def turned(pattern, x, z):
    # The same after every quarter turn, so one picture does for all four sides.
    return np.maximum.reduce([pattern(x, z), pattern(-z, x), pattern(-x, -z), pattern(z, -x)])


def surface(y, x, z):
    strength = np.clip((y - 0.1) / 0.45, 0, 1) ** 1.5
    threads = turned(lambda a, b: caustic(a + 9.3, b + 9.7, 1.9, 11), x, z)
    fine = turned(lambda a, b: caustic(a + 9.1, b + 9.2, 4.1, 31), x, z) * np.clip((y - 0.4) / 0.4, 0, 1)
    swell = turned(lambda a, b: noise(a + 9, b + 9, 1.3, 77), x, z) - 0.62
    sea = ramp(np.clip(y + swell * 0.16 * strength, -1, 1))
    light = (threads * 0.6 + fine * 0.3) * 66 * strength * (0.3 + y * 0.7)
    return sea + light[..., None] * np.array([0.8, 1.0, 0.96])


length = np.sqrt(1 + u * u + v * v)
high = np.maximum(v, 1e-3)
side = surface(v / length, np.clip(u / high, -12, 12), np.clip(1 / high, -12, 12))
save("DeepSkySide", np.where((v / length > 0.1)[..., None], side, ramp(v / length)))
save("DeepSkyDown", ramp(-1 / length))
save("DeepSkyUp", surface(1 / length, u, -v))


def light(name, alpha):
    # White, with the shape in the alpha channel.
    pixels = np.full((*alpha.shape, 4), 255, "uint8")
    pixels[..., 3] = np.clip(alpha * 255, 0, 255).astype("uint8")
    Image.fromarray(pixels).save(f"{sys.argv[1]}/{name}.png")


# One shaft of light: a bundle of soft streaks that spread a little on the way down.
across, down = np.meshgrid(np.linspace(-1, 1, 256), np.linspace(0, 1, 256))
spread = across / (0.62 + 0.38 * down)
shaft = np.zeros_like(across)
for centre, width, weight in ((-0.52, 0.10, 0.5), (-0.2, 0.17, 0.9), (0.08, 0.07, 0.55), (0.3, 0.14, 0.8), (0.6, 0.08, 0.4)):
    shaft += weight * np.exp(-(((spread - centre) / width) ** 2))
edge = np.clip(1 - np.abs(across), 0, 1)
light("LightShaft", np.clip(shaft, 0, 1) * edge * edge * (3 - 2 * edge))

# A speck drifting in the water: a round soft dot.
across, down = np.meshgrid(np.linspace(-1, 1, 64), np.linspace(-1, 1, 64))
light("Speck", np.clip(1 - np.hypot(across, down), 0, 1) ** 1.6)

# An air bubble: a thin bright ring with a glint in it.
r = np.hypot(across, down)
ring = np.exp(-(((r - 0.76) / 0.1) ** 2)) * 0.95 + np.clip(0.8 - r, 0, 1) * 0.2
glint = np.exp(-(((across + 0.32) / 0.16) ** 2) - (((down + 0.36) / 0.13) ** 2))
light("Bubble", np.clip(ring + glint, 0, 1) * (r < 0.97))
