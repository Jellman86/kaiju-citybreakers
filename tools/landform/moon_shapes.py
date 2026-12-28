"""What stands in the moon's cities, too far off to be drawn (far_glb.py): drums, barrels and
domes as they have near by (BuildingKit), so that nobody takes them for a town on earth.

    python moon_shapes.py <Far_base.png>    paints the picture for them
"""
import math

WIDE, TALL, CELL = 256, 128, 64
NAMES = ("Spire", "White", "Home", "Garden", "Shed", "Rocket", "Tank", "Steel")


def cell(index):
    left, top = index % 4 * CELL, index // 4 * CELL
    u0, u1, v0, v1 = (left + 1) / WIDE, (left + CELL - 1) / WIDE, 1 - (top + CELL - 1) / TALL, 1 - (top + 1) / TALL
    return [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]


CELLS = {name: cell(index) for index, name in enumerate(NAMES)}


def shape(quad, kind, seed, foot, side, front, w, h, d):
    """`w` and `d` are half of how wide and how deep it is."""
    from mathutils import Vector
    up = Vector((0, 1, 0))

    def drum(at, r0, y0, r1, y1, picture, sides=8, turn=0.0, flat=0.0):
        """From one ring to a smaller or a bigger one. `flat` turns the light on it upwards."""
        ways = [side * math.cos(turn + n / sides * math.tau) + front * math.sin(turn + n / sides * math.tau) for n in range(sides + 1)]
        for a, b in zip(ways, ways[1:]):
            slope = up * ((r0 - r1) / max(y1 - y0, 0.1) + flat)
            quad([at + a * r0 + up * y0, at + b * r0 + up * y0, at + b * r1 + up * y1, at + a * r1 + up * y1],
                 [(a + slope).normalized(), (b + slope).normalized(), (b + slope).normalized(), (a + slope).normalized()], CELLS[picture])

    def dome(at, r, y, high, picture="White", sides=8):
        drum(at, r, y, r * 0.72, y + high * 0.7, picture, sides)
        drum(at, r * 0.72, y + high * 0.7, 0.05, y + high, "White", sides, 0, 0.6)

    long, short, along, across = (w, d, side, front) if w > d else (d, w, front, side)
    if kind == "Starship":
        kind = "Rocket"
    elif kind == "GreatDish":
        kind = "MoonHome"
    elif kind != "Rocket" and h > short * 2.6:
        kind = "Spire" # Whatever there is only one of, and is tall.
    if kind == "Spire":
        r = short
        ends = min(1, h * 0.4 / 26 / max(r / 12, 0.1)) * r / 12
        low, high = 13 * ends, h - 13 * ends
        drum(foot, r * 1.18, 0, r * 0.92, low, "White", 8, 0.4)
        drums = max(1, round((high - low) / (40 * r / 12)))
        top = r
        for n in range(drums):
            slim = r * (1 - 0.13 * n)
            y0, y1 = low + (high - low) * n / drums, low + (high - low) * (n + 1) / drums
            drum(foot, slim * 0.94, y0, slim * 0.94, y1, "Spire", 8, 0.4 * n)
            top = slim * 0.94
        dome(foot, top, high, h - high)
    elif kind == "Rocket":
        r = short * 0.42
        drum(foot, r * 1.05, h * 0.06, r, h * 0.7, "Rocket")
        drum(foot, r, h * 0.7, r * 0.62, h * 0.87, "White")
        drum(foot, r * 0.62, h * 0.87, 0.1, h, "Steel")
        for n in range(4):
            way = side * math.cos(n * math.pi / 2) + front * math.sin(n * math.pi / 2)
            out = up.cross(way)
            corners = [foot + way * r * 0.9, foot + way * short, foot + way * short * 0.9 + up * h * 0.1, foot + way * r * 0.9 + up * h * 0.3]
            quad(corners, out, CELLS["Steel"])
            quad(corners, -out, CELLS["Steel"])
    elif kind in ("MoonHome", "Habitat"):
        many = max(1, min(3, round(long * 2 / 33)))
        for n in range(many):
            dome(foot + along * (long * 2 * ((n + 0.5) / many - 0.5)), min(long / many, short) * 0.96, 0, h * 0.94, "Home", 7)
    elif kind == "FuelTanks":
        many = max(1, min(3, round(long / short)))
        for n in range(many):
            at = foot + along * (long * 2 * ((n + 0.5) / many - 0.5))
            r = min(long / many, short) * 0.82
            drum(at, r, 0, r, h * 0.72, "Tank", 8)
            dome(at, r, h * 0.72, h * 0.24, "White")
    else:
        # A barrel lying down: a greenhouse, a shed, and whatever else is low.
        picture = "Garden" if kind == "Greenhouse" else "Shed"
        steps = 6
        ring = [across * (short * math.cos(math.pi * n / steps)) + up * (h * math.sin(math.pi * n / steps) ** 0.8) for n in range(steps + 1)]
        ways = [(across * math.cos(math.pi * n / steps) / short + up * math.sin(math.pi * n / steps) / h).normalized() for n in range(steps + 1)]
        for n in range(steps):
            a, b = ring[n], ring[n + 1]
            quad([foot + a - along * long, foot + a + along * long, foot + b + along * long, foot + b - along * long],
                 [ways[n], ways[n], ways[n + 1], ways[n + 1]], CELLS[picture])
        for end in (-1, 1):
            for n in range(0, steps // 2):
                a, b, c, e = ring[n], ring[steps - n], ring[steps - n - 1], ring[n + 1]
                quad([foot + p + along * long * end for p in (a, b, c, e)], along * end, CELLS["Shed" if picture == "Shed" else "White"])


def paint(path):
    import numpy as np
    from PIL import Image
    picture = np.zeros((TALL, WIDE, 3))
    chance = np.random.default_rng(4)
    white, seam, dark, warm, orange = (np.array(c, float) for c in ((222, 222, 218), (168, 170, 174), (42, 50, 64), (255, 214, 140), (232, 132, 44)))

    def panel(colour, columns=2, rows=4):
        out = np.ones((CELL, CELL, 3)) * colour
        for n in range(rows):
            out[n * CELL // rows] = seam
        for n in range(columns):
            out[:, n * CELL // columns] = seam
        return out

    def windows(out, top, high, every=8, lit=0.45):
        out[top:top + high] = dark
        for x in range(0, CELL, every):
            out[top:top + high, x:x + 1] = white
            if chance.random() < lit:
                out[top:top + high, x + 1:x + every] = warm
        return out
    # A drum of rooms: three rings of windows, and a band to tell the drums apart.
    spire = panel(white)
    for top in (10, 26, 42):
        windows(spire, top, 5)
    spire[58:63] = orange
    home = windows(panel(white, 3, 3), 34, 8, 16, 0.6)
    home[56:] = orange * 0.9
    garden = panel(white, 1, 1)
    for x in range(0, CELL, 16):
        garden[:, x + 2:x + 15] = np.array((236, 156, 214.0))
        garden[20:44, x + 2:x + 15] = np.array((150, 196, 122.0))
    shed = np.ones((CELL, CELL, 3)) * np.array((176, 178, 182.0))
    shed[:, ::4] *= 0.86
    shed[24:32] = orange
    rocket = panel(white, 1, 3)
    rocket[4:14, :32], rocket[14:24, 32:], rocket[40:48] = dark, dark, orange
    windows(rocket, 30, 4, 32, 0)
    tank = panel(np.array((226, 206, 150.0)), 2, 4)
    tank[28:38] = dark
    for index, tile in enumerate((spire, panel(white), home, garden, shed, rocket, tank, np.ones((CELL, CELL, 3)) * 190.0)):
        top, left = index // 4 * CELL, index % 4 * CELL
        picture[top:top + CELL, left:left + CELL] = tile
    Image.fromarray(picture.clip(0, 255).astype(np.uint8)).save(path, optimize=True)


if __name__ == "__main__":
    import sys
    paint(sys.argv[1])
