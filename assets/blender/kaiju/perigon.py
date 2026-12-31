"""Perigon: a grey thing far too tall and thin, with long hands. It slept in a crater until the moon grew over it."""
import numpy as np
from sculpt import Limb, rot, curve
from surface import SKIN, STONE, BONE, MOUTH, STORM, DARK, GLOSS, CRACK

THEME = {
    SKIN: ((158, 162, 168), (92, 94, 108), (212, 216, 218)),
    STONE: ((112, 112, 122), (58, 58, 70), (176, 176, 184)),
    BONE: ((206, 206, 200), (120, 116, 122), (240, 240, 234)),
    MOUTH: ((48, 26, 44), (22, 12, 24), (84, 48, 74)),
    DARK: ((40, 38, 52), (18, 17, 26), (72, 70, 90)),
    GLOSS: ((8, 8, 14), (3, 3, 7), (46, 50, 74)),
    STORM: ((150, 214, 255), (150, 214, 255), (150, 214, 255)),
    CRACK: ((150, 214, 255), (150, 214, 255), (150, 214, 255)),
    "moss": None, "shade": 0.46,
    "veins": {
        "on": (SKIN,), "scale": 0.42, "width": 0.045, "color": (150, 214, 255), "from": 0.66,
        # Under the thin skin of its temples, round the hole in its chest, and down its arms.
        "near": lambda p: 0.30 * np.exp(-(((np.abs(p[:, 0]) - 4.2) ** 2 + (p[:, 1] - 15) ** 2 + (p[:, 2] - 2.6) ** 2) / 14))
        + 0.26 * np.exp(-((p[:, 0] ** 2 + (p[:, 1] - 2.2) ** 2) / 14)) + 0.16 * (np.abs(p[:, 0]) > 3.9) * (p[:, 1] < 2),
    },
}


def limbs():
    out = []
    t = Limb("UpperTorso", 7000, 0.17)
    # A narrow cage with nothing under it.
    t.ell((0, 1.8, 0.6), (7.0, 8.4, 5.8), SKIN, 0)
    t.ell((0, 3.2, 1.6), (7.2, 5.4, 5.6), SKIN, 1.4)
    t.tube([(0, -1.4, 0.4), (0, -3.6, 0.6), (0, -6.0, 0.4)], 1.9, 1.35, SKIN, 1.6, 6)
    t.tube([(0, 3.6, 0.9), (0, 5.6, 0.2), (0, 7.4, -0.7)], 1.6, 1.05, SKIN, 1.2, 6)
    # The hole in its chest, and a heart behind the ribs.
    t.ell((0, 1.1, -3.2), (4.4, 5.4, 4.0), DARK, 0.3, cut=True)
    for s in (-1, 1):
        # Collar bones and shoulders like coat hangers.
        t.tube([(s * 0.7, 4.3, -2.0), (s * 3.0, 4.7, -2.0), (s * 4.9, 3.6, -0.4)], 0.5, 0.55, SKIN, 0.5, 8)
        t.tube([(s * 2.0, 3.6, 0.9), (s * 4.9, 3.1, 0.2)], 1.6, 1.1, SKIN, 0.9, 0)
        t.ell((s * 4.9, 2.5, 0), (2.7, 3.0, 2.7), SKIN, 0.5)
        # Ribs run round from the spine and stop short of the middle.
        for i, (y, reach, r) in enumerate(((3.5, 0.75, 0.40), (2.2, 0.95, 0.42), (0.9, 1.0, 0.42), (-0.4, 1.15, 0.40), (-1.6, 1.7, 0.36))):
            w = 3.95 - 0.14 * i * i * 0.7
            t.tube([(s * 1.2, y + 1.5, 3.7), (s * (w * 0.86), y + 1.1, 2.6), (s * w, y + 0.5, 0.2), (s * (w * 0.82), y - 0.2, -2.3), (s * reach, y - 0.7, -3.35)], r, r * 0.72, SKIN, 0.28, 12)
        # Shoulder blades push up like folded wings.
        t.tube([(s * 1.9, 0.0, 3.6), (s * 2.9, 2.6, 4.2), (s * 4.2, 4.8, 3.2)], 0.7, 0.95, SKIN, 0.7, 7, flat=1.5)
        # Moon rock that has grown over one shoulder more than the other.
        big = 1.0 if s > 0 else 0.62
        for x, y, z, w, turn in ((4.9, 4.4, 0.4, 3.0, 12), (3.5, 5.0, 1.6, 2.4, 40), (5.9, 3.6, 1.1, 2.0, -20), (4.4, 4.5, -0.9, 1.6, 65), (5.6, 5.6, 0.6, 1.3, 50)):
            t.box((s * x, y, z), (w * big, w * 0.8 * big, w * big), STONE, 0.12, rot(turn, turn * 2, s * (14 + turn)), 0.3)
    # Backbone: a knob for every joint, longest between the shoulders.
    for i in range(9):
        y = 6.2 - i * 1.4
        z = 1.7 + 2.6 * np.exp(-((y - 2.4) ** 2) / 9)
        if 0.9 < y < 4.6: continue
        t.tube([(0, y, z - 0.6), (0, y + 0.35, z + 1.0), (0, y + 0.1, z + 1.9 - 0.12 * i)], 0.62, 0.16, BONE, 0.3, 5)
    # The cup the back light sits in.
    t.ell((0, 2.8, 4.6), (5.6, 6.0, 2.6), STONE, 0.5)
    t.ell((0, 2.8, 6.0), (4.5, 4.9, 2.6), DARK, 0.1, cut=True)
    out.append(t)

    h = Limb("Head", 6400, 0.15)
    h.tube([(0, -2.0, 0.4), (0, 0.8, -0.3), (0, 3.8, -0.2)], 1.05, 1.4, SKIN, 0, 6)
    for s in (-1, 1):
        h.tube([(s * 1.1, -2.2, -0.5), (s * 1.2, 0.4, -1.2), (s * 2.2, 2.0, -1.0)], 0.38, 0.45, SKIN, 0.3, 6)
    up = lambda q: (q[0], q[1] + 1.6, q[2])
    # A skull that goes on and on behind it.
    h.ell(up((0, 6.3, 0.2)), (9.8, 8.6, 10.2), SKIN, 1.4)
    h.ell(up((0, 7.4, 4.4)), (8.4, 7.2, 9.4), SKIN, 2.0)
    h.ell(up((0, 7.6, 8.4)), (5.8, 4.8, 6.0), SKIN, 2.2)
    h.ell(up((0, 3.6, -2.2)), (7.0, 6.0, 5.6), SKIN, 1.4)
    h.ell(up((0, 1.4, -3.5)), (3.7, 3.4, 3.4), SKIN, 1.3)
    # The furrow down the middle, and ridges either side of it.
    h.tube([up(q) for q in [(0, 7.4, -4.9), (0, 10.4, -2.6), (0, 11.3, 1.6), (0, 11.2, 5.4), (0, 9.8, 9.2)]], 0.34, 0.5, SKIN, 0.9, 14, cut=True)
    for s in (-1, 1):
        # Eyes too big for the face, tilted, black right across.
        R = rot(6, s * -31, s * 27)
        h.ell(up((s * 2.75, 4.35, -4.05)), (5.9, 4.3, 2.7), SKIN, 0.5, R)
        h.ell(up((s * 2.85, 4.35, -4.65)), (4.9, 3.25, 2.7), GLOSS, 0.06, R)
        # Cheekbones, and a brow that never moves.
        h.tube([up(q) for q in [(s * 1.1, 2.4, -4.6), (s * 2.7, 2.5, -4.1), (s * 4.0, 3.9, -2.2)]], 0.36, 0.5, SKIN, 0.5, 7)
        h.tube([up(q) for q in [(s * 0.6, 5.4, -5.0), (s * 2.9, 7.1, -4.4), (s * 5.0, 7.3, -2.0)]], 0.4, 0.3, SKIN, 0.6, 8)
        h.ell(up((s * 0.34, 2.75, -5.15)), (0.3, 0.75, 0.9), MOUTH, 0.06, rot(0, 0, s * 14), cut=True)
        # Where ears might be: a slit.
        h.tube([up(q) for q in [(s * 5.0, 5.4, 0.8), (s * 4.7, 3.6, 0.2)]], 0.3, 0.2, MOUTH, 0.2, 0, cut=True)
        # Its mouth runs far back along the jaw.
        h.tube([up(q) for q in [(0, 0.95, -5.35), (s * 1.0, 1.05, -5.0), (s * 1.8, 1.65, -4.0), (s * 2.5, 2.5, -2.7), (s * 3.0, 3.1, -1.4)]], 0.26, 0.12, MOUTH, 0.07, 9, cut=True)
        line = curve([up(q) for q in [(s * 0.1, 0.95, -5.12), (s * 1.0, 1.05, -4.78), (s * 1.75, 1.65, -3.8), (s * 2.4, 2.5, -2.6), (s * 2.85, 3.05, -1.4)]], 40)
        for i in range(12):
            x, y, z = line[1 + i * 3]
            h.tube([(x, y + 0.32, z), (x, y - 0.24, z - 0.05)], 0.13, 0.03, BONE, 0.03, 0)
            x, y, z = line[2 + i * 3]
            h.tube([(x, y - 0.32, z + 0.02), (x, y + 0.22, z)], 0.11, 0.03, BONE, 0.03, 0)
    # Rock grown over the back of its skull.
    for x, y, z, w, turn in ((2.3, 9.9, 6.6, 2.5, 20), (3.3, 8.6, 7.4, 2.2, 50), (0.9, 9.7, 8.8, 2.1, 75), (2.1, 8.2, 10.0, 1.9, 10), (3.3, 9.6, 4.9, 1.4, 35), (-1.0, 9.0, 9.9, 1.4, 44)):
        h.box(up((x, y, z)), (w, w * 0.75, w), STONE, 0.12, rot(turn, turn * 1.7, turn * 0.6), 0.28)
    out.append(h)

    b = Limb("LowerTorso", 1900, 0.18)
    b.tube([(0, 3.0, 0.4), (0, 0.8, 0.4)], 1.4, 1.8, SKIN, 0, 3)
    b.ell((0, -0.4, 0.3), (5.4, 3.8, 4.0), SKIN, 1.2)
    for s in (-1, 1):
        b.tube([(s * 0.7, -1.6, -2.0), (s * 2.3, 0.6, -1.9), (s * 3.3, 1.7, 0.2), (s * 1.8, 1.7, 2.3)], 0.62, 0.6, SKIN, 0.45, 9)
        b.ell((s * 2.1, -1.6, 0), (2.3, 3.4, 2.5), SKIN, 0.7)
        b.box((s * 3.0, 0.9, 1.0), (1.5, 1.4, 1.7), STONE, 0.12, rot(20, 30, s * 24), 0.28)
    for i in range(3):
        b.tube([(0, 2.4 - i * 1.5, 2.1), (0, 2.5 - i * 1.5, 3.7 - 0.3 * i)], 0.55, 0.14, BONE, 0.3, 0)
    b.box((0, -1.9, -1.5), (1.9, 2.2, 1.2), STONE, 0.12, rot(8, 0, 45), 0.28)
    out.append(b)

    a = Limb("RightUpperArm", 800, 0.14)
    a.tube([(-0.9, 2.1, 0), (-0.75, 0.2, 0.15), (-0.7, -2.0, 0)], 1.05, 0.62, SKIN, 0, 6)
    a.ell((-0.75, 0.7, -0.4), (1.7, 3.0, 1.6), SKIN, 0.5)
    a.ell((-0.7, -1.9, 0.1), (1.7, 1.7, 1.9), SKIN, 0.35)
    a.tube([(-0.7, -1.7, 0.6), (-0.7, -1.8, 2.0)], 0.45, 0.08, BONE, 0.3, 0)
    out.append(a)

    f = Limb("RightLowerArm", 1500, 0.14)
    f.tube([(-0.7, 1.5, 0), (-0.6, -0.6, -0.1), (-0.5, -3.4, -0.2), (-0.4, -5.8, -0.2)], 0.72, 0.48, SKIN, 0, 9)
    f.ell((-0.55, 0.1, 0.1), (1.7, 3.6, 1.7), SKIN, 0.6)
    # Two bones show through.
    for x, z in ((-0.1, 0.25), (-1.05, -0.25)):
        f.tube([(x, 0.4, z), (x * 0.95, -2.8, z), (x * 0.7 - 0.1, -5.6, z)], 0.3, 0.29, SKIN, 0.22, 6)
    for y, w, turn in ((-0.2, 1.7, 20), (-1.5, 1.8, 55), (-2.8, 1.4, 10)):
        f.box((0.2, y, 0.45), (w * 0.8, w, w), STONE, 0.12, rot(turn, turn * 1.6, -12), 0.26)
    out.append(f)

    m = Limb("RightHand", 2900, 0.105)
    hang = lambda q: (q[0] * 0.95 - 0.6, q[1], q[2])
    m.ell((-0.4, -3.4, -0.2), (2.2, 3.0, 1.6), SKIN, 0)
    m.tube([(-0.4, -1.8, -0.2), (-0.4, -3.0, -0.2)], 0.6, 0.8, SKIN, 0.5, 0)
    # Three fingers as long as its shins, and a thumb to match.
    for x, z, long in ((-0.8, -0.35, 0.95), (0.1, -0.5, 1.04), (1.0, -0.3, 0.97)):
        a1, a2, a3 = [hang(q) for q in ((x * 1.5, -5.6 * long, z - 1.0), (x * 1.75, -7.5 * long, z - 0.9), (x * 1.35, -9.3 * long, z + 0.4))]
        m.tube([hang((x, -4.0, z)), a1], 0.4, 0.31, SKIN, 0.3, 0); m.ell(a1, (0.95, 1.0, 0.95), SKIN, 0.13)
        m.tube([a1, a2], 0.31, 0.26, SKIN, 0.12, 0); m.ell(a2, (0.78, 0.82, 0.78), SKIN, 0.1)
        m.tube([a2, a3], 0.28, 0.04, BONE, 0.1, 0)
    b1, b2 = hang((-1.9, -4.7, -1.3)), hang((-2.1, -6.4, -1.7))
    m.tube([hang((-0.8, -2.8, -0.3)), b1], 0.42, 0.32, SKIN, 0.3, 0); m.ell(b1, (0.88, 0.92, 0.88), SKIN, 0.13)
    m.tube([b1, b2], 0.29, 0.25, SKIN, 0.12, 0); m.tube([b2, hang((-1.6, -7.9, -1.2))], 0.26, 0.04, BONE, 0.1, 0)
    out.append(m)

    l = Limb("RightUpperLeg", 900, 0.15)
    l.tube([(-0.1, 2.6, 0), (0.2, 0.4, -0.5), (0.2, -2.6, -0.4)], 1.35, 0.8, SKIN, 0, 7)
    l.ell((0.2, 0.9, -0.7), (2.1, 4.2, 2.1), SKIN, 0.6)
    l.ell((0.2, -2.4, -0.6), (2.2, 2.1, 2.3), SKIN, 0.4)
    out.append(l)

    k = Limb("RightLowerLeg", 1100, 0.14)
    k.tube([(0.2, 1.9, -0.4), (0.2, -0.4, 0.5), (0.2, -2.8, 0.2)], 0.92, 0.6, SKIN, 0, 7)
    k.ell((0.2, 0.7, 0.9), (1.6, 3.4, 1.5), SKIN, 0.5)
    k.tube([(0.2, 1.4, -0.9), (0.2, -2.4, -0.4)], 0.36, 0.3, SKIN, 0.3, 0)
    for y, w, turn in ((1.5, 1.7, 30), (0.4, 1.3, 60)):
        k.box((0.3, y, -0.95), (w, w, w * 0.7), STONE, 0.12, rot(turn * 0.4, turn, 45), 0.24)
    out.append(k)

    o = Limb("RightFoot", 1500, 0.125)
    o.tube([(0.2, 1.6, 0.3), (0.2, 0.1, 0.1)], 0.7, 0.9, SKIN, 0, 0)
    o.ell((0.3, -0.35, -0.6), (2.3, 1.6, 3.4), SKIN, 0.6)
    for x, turn in ((-0.55, -0.35), (0.3, 0), (1.15, 0.45)):
        j = (x + turn, 0.15, -3.0)
        o.tube([(x, -0.2, -1.5), j], 0.5, 0.4, SKIN, 0.35, 0); o.ell(j, (1.0, 1.0, 1.0), SKIN, 0.13)
        o.tube([j, (x + turn * 1.9, -0.75, -4.7)], 0.4, 0.32, SKIN, 0.12, 0)
        o.tube([(x + turn * 1.9, -0.7, -4.6), (x + turn * 2.4, -1.25, -6.4)], 0.33, 0.05, BONE, 0.1, 0)
    o.tube([(0.2, -0.3, 0.7), (0.2, -0.6, 2.4), (0.2, -1.2, 3.6)], 0.55, 0.06, SKIN, 0.4, 5)
    out.append(o)
    return out


def glows():
    heart = Limb("VoidHeart", 260, 0.12)
    heart.ell((0, 1.1, -1.9), (2.9, 3.4, 2.9), STORM, 0)
    # The moon it carries on its back: a crescent.
    moon = Limb("MoonMark", 420, 0.12)
    moon.ell((0, 2.8, 5.75), (4.0, 4.4, 1.7), STORM, 0)
    moon.ell((1.05, 3.4, 6.2), (2.9, 3.2, 3.0), STORM, 0.1, cut=True)
    eye = Limb("Eye", 160, 0.06)
    for s in (-1, 1):
        # Far down in the black, a point of light.
        at = np.array([s * 2.85, 5.95, -4.65]) + rot(6, s * -31, s * 27) @ np.array([s * -0.45, 0.1, -1.32])
        eye.ell(at, (0.36, 0.36, 0.26), STORM, 0, rot(6, s * -31, s * 27))
    return [("UpperTorso", heart, (150, 214, 255)), ("UpperTorso", moon, (150, 214, 255)), ("Head", eye, (220, 244, 255))]
