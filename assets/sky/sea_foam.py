# Foam on moving water, as a picture that repeats: white threads and patches, clear between.
#   uv run --with numpy --with pillow sea_foam.py OUT
import sys
import numpy as np
from PIL import Image

N = 512
s = (np.arange(N) + 0.5) / N
u, v = np.meshgrid(s, s)


def wave(seed, count=5, top=4):
    r = np.random.default_rng(seed)
    total = np.zeros_like(u)
    for _ in range(count):
        a, b = r.integers(-top, top + 1, 2)
        total += np.sin(2 * np.pi * (a * u + b * v) + r.random() * 6.28) / count
    return total


def threads(cells, seed, warp):
    # The gaps between cells of a pattern that wraps round at the edges.
    x = (u + wave(seed) * warp) % 1 * cells
    z = (v + wave(seed + 1) * warp) % 1 * cells
    points = np.random.default_rng(seed + 2).random((cells, cells, 2))
    xi, zi = np.floor(x).astype(int), np.floor(z).astype(int)
    best, second = np.full(u.shape, 9.0), np.full(u.shape, 9.0)
    for dx in (-1, 0, 1):
        for dz in (-1, 0, 1):
            p = points[(zi + dz) % cells, (xi + dx) % cells]
            d = np.hypot(xi + dx + p[..., 0] - x, zi + dz + p[..., 1] - z)
            nearer = d < best
            second = np.where(nearer, best, np.minimum(second, d))
            best = np.where(nearer, d, best)
    return second - best


patches = np.clip(wave(40, 7, 3) * 1.6 + 0.5, 0, 1)
wide = np.clip(1 - threads(5, 3, 0.05) * (7 - 4.5 * patches), 0, 1)
fine = np.clip(1 - threads(13, 9, 0.03) * 5.5, 0, 1) * patches
alpha = np.clip(np.maximum(wide ** 0.8, fine * 0.75) * (0.35 + 0.65 * patches), 0, 1)
picture = np.zeros((N, N, 4), np.uint8)
picture[..., :3] = 255
picture[..., 3] = (alpha * 255).astype(np.uint8)
Image.fromarray(picture).save(f"{sys.argv[1]}/sea_foam.png")
