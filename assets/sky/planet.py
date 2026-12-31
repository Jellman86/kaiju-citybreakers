"""The blue planet over the moon, as one picture with nothing round it.

    python planet.py <photograph> <picture to write>

The photograph is NASA's own of the whole Earth, taken by the EPIC camera of DSCOVR from a
million miles away ("'EPIC' View of Africa and Europe from a Million Miles Away"). NASA's
pictures are free for anyone to use; it is not used to suggest that NASA has anything to
do with the game. The camera only ever sees the full disc, so the night side is put in here.
"""
import sys
import numpy as np
from PIL import Image

N = 1024
# The planet fills this much of the picture; its glow has the rest.
RADIUS = 0.9
# Lit from the left and a little behind whoever is looking, as the ground is.
SUN = np.array([-0.74, 0.3, 0.6])
SUN = SUN / np.linalg.norm(SUN)

photo = Image.open(sys.argv[1]).convert("RGB")
grey = np.asarray(photo.convert("L"), dtype=float)
rows, cols = np.where(grey > 26)
top, bottom = np.percentile(rows, (0.02, 99.98))
left, right = np.percentile(cols, (0.02, 99.98))
middle, half = ((left + right) / 2, (top + bottom) / 2), max(right - left, bottom - top) / 2 * 0.992
size = int(N * RADIUS)
box = (middle[0] - half, middle[1] - half, middle[0] + half, middle[1] + half)
disc = np.asarray(photo.resize((size, size), Image.LANCZOS, box=box), dtype=float) / 255
pad = (N - size) // 2
colour = np.zeros((N, N, 3))
colour[pad:pad + size, pad:pad + size] = disc

s = ((np.arange(N) + 0.5) / N * 2 - 1) / RADIUS
x, y = np.meshgrid(s, -s)
out = np.hypot(x, y)
z = np.sqrt(np.clip(1 - out**2, 0, 1))
# As the eye saw it from Apollo: deeper blue and whiter cloud than the camera makes it.
level = (colour @ np.array([0.3, 0.59, 0.11]))[..., None]
colour = np.clip(level + (colour - level) * 1.5, 0, 1) ** 0.8
colour = colour * np.array([0.98, 1.02, 1.12])
facing = x * SUN[0] + y * SUN[1] + z * SUN[2]
light = np.clip(facing * 1.5 + 0.18, 0, 1.12) ** 0.85
air = np.array([0.42, 0.7, 1.0])
rim = (1 - z)[..., None] ** 3
colour = (colour * (1 - rim * 0.75) + air * rim * 0.75) * (light[..., None] * 0.985 + 0.015)
solid = np.clip((1 - out) * N * RADIUS / 2 + 0.5, 0, 1)
edge = np.clip((out - 1) / (1 / RADIUS - 1), 0, 1)
side = (x * SUN[0] + y * SUN[1]) / np.maximum(out, 1e-6) / np.hypot(SUN[0], SUN[1])
glow = (1 - edge) ** 3 * 0.5 * np.clip(side * 0.62 + 0.4, 0.0, 1)
full = np.zeros((N, N, 4))
full[..., :3] = np.where(solid[..., None] > 0, colour, air)
full[..., 3] = solid + (1 - solid) * glow
Image.fromarray((np.clip(full, 0, 1) * 255 + 0.5).astype("uint8"), "RGBA").save(sys.argv[2], optimize=True)
