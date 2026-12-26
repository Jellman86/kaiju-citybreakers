# The blue planet over the moon, as one picture with nothing round it.
#   uv run --with numpy --with pillow planet.py OUT.png
import sys
import numpy as np
from PIL import Image

N = 1024
# The planet fills this much of the picture; its glow has the rest.
RADIUS = 0.9
SUN = np.array([-0.55, 0.62, 0.56])
SUN = SUN / np.linalg.norm(SUN)

s = ((np.arange(N) + 0.5) / N * 2 - 1) / RADIUS
everywhere = np.meshgrid(s, -s)
PIXEL = 2 / N / RADIUS
beyond = np.hypot(*everywhere)
inside = beyond < 1 + PIXEL
x, y = everywhere[0][inside], everywhere[1][inside]
out = beyond[inside]
z = np.sqrt(np.clip(1 - out**2, 0, 1))
at = np.stack([x, y, z], -1)


def lattice(p, seed):
    g = np.random.default_rng(seed).random((32, 32, 32))
    i = np.floor(p).astype(int)
    f = p - i
    f = f * f * (3 - 2 * f)
    total = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (f[..., 0] if a else 1 - f[..., 0]) * (f[..., 1] if b else 1 - f[..., 1])
                w = w * (f[..., 2] if c else 1 - f[..., 2])
                total = total + w * g[(i[..., 0] + a) % 32, (i[..., 1] + b) % 32, (i[..., 2] + c) % 32]
    return total


def layered(p, cells, seed, layers):
    total, weight, sum_ = 0, 1, 0
    for n in range(layers):
        total = total + weight * lattice(p * cells * 2**n + 40, seed + n)
        sum_ += weight
        weight *= 0.5
    return total / sum_


def mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return a * (1 - t) + b * t


def rgb(r, g, b):
    return np.array([r, g, b], float)


# Tipped over a little, as planets are.
tip = np.radians(23)
turned = np.stack([x * np.cos(tip) + y * np.sin(tip), -x * np.sin(tip) + y * np.cos(tip), z], -1)
high = layered(turned, 1.55, 11, 6)
north = np.abs(turned[..., 1])
COAST = 0.515
land = (high - COAST) * 26
picture = mix(rgb(16, 62, 158), rgb(32, 120, 214), (high - 0.36) * 6)
# A pale shelf runs along every coast.
picture = mix(picture, rgb(74, 196, 224), 1 - np.abs(high - COAST + 0.012) / 0.03)
dry = layered(turned, 3.1, 60, 4)
ground = mix(rgb(70, 158, 76), rgb(206, 178, 104), (dry - 0.5) * 9)
ground = mix(ground, rgb(142, 122, 92), (high - 0.6) * 14)
ground = mix(ground, rgb(244, 250, 255), (north - 0.74 + (dry - 0.5) * 0.3) * 16)
picture = mix(picture, ground, land)
picture = mix(picture, rgb(240, 248, 255), (north - 0.9 + (dry - 0.5) * 0.2) * 24)

# Clouds go round it in bands, each with its shadow a little way off.
drawn = turned * np.array([1.0, 2.1, 1.0])


def cloud(shift):
    p = drawn + shift
    swirl = (layered(p, 1.3, 90, 3) - 0.5)[..., None] * 0.9
    return np.clip((layered(p + swirl, 2.2, 120, 5) - 0.555) * 13, 0, 1)


picture = picture * (1 - 0.34 * cloud(np.array([-0.05, 0.07, 0.0])))[..., None]
picture = mix(picture, rgb(255, 255, 255), cloud(np.zeros(3)) * 0.94)

facing = at @ SUN
light = np.clip(facing * 1.25 + 0.3, 0.05, 1.08)
picture = picture * light[..., None]
# Sun on the water, and blue air that thickens to the edge.
half = SUN + np.array([0, 0, 1.0])
half /= np.linalg.norm(half)
wet = np.clip(1 - land, 0, 1) * (1 - cloud(np.zeros(3)))
picture = picture + (np.clip(at @ half, 0, 1) ** 46 * 120 * wet)[..., None]
rim = (1 - z) ** 2.6
picture = mix(picture, rgb(120, 198, 255) * np.clip(light, 0.25, 1)[..., None], rim * 0.85)

# Outside of it, only the glow of its air, brighter on the side of the sun.
edge = np.clip((beyond - 1) / (1 / RADIUS - 1), 0, 1)
side = (everywhere[0] * SUN[0] + everywhere[1] * SUN[1]) / np.maximum(beyond, 1e-6)
glow = (1 - edge) ** 2.4 * 0.62 * np.clip(side * 0.5 + 0.62, 0.12, 1)
solid = np.clip((1 - beyond) / PIXEL + 0.5, 0, 1)
full = np.zeros((N, N, 4))
full[..., :3] = rgb(110, 188, 255)
full[inside, :3] = np.clip(picture, 0, 255)
full[..., 3] = (solid + (1 - solid) * glow) * 255
Image.fromarray(full.astype("uint8"), "RGBA").save(sys.argv[1], optimize=True)
