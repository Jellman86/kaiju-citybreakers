"""Tecton: a walking quarry. It goes on its knuckles, carries a low armoured ram of a head and
wears a stand of basalt columns on its back, with the heat of the rock showing between them."""
import numpy as np
from sculpt import Limb, rot, curve
from surface import BONE, STONE, SLAB, BASALT, CRACK, STORM, DARK, MOUTH, HIDE, PLATE, UNDER, CLOUD

GREY = ((124, 112, 108), (74, 66, 68), (172, 160, 150))
THEME = {
    STONE: GREY,
    SLAB: ((208, 162, 104), (138, 96, 64), (242, 208, 156)),
    BASALT: ((84, 80, 86), (46, 44, 52), (138, 134, 138)),
    BONE: ((226, 208, 172), (146, 116, 84), (250, 240, 214)),
    DARK: ((62, 50, 46), (34, 26, 26), (96, 80, 72)),
    MOUTH: ((120, 44, 22), (60, 20, 14), (190, 80, 30)),
    CRACK: ((255, 128, 36), (255, 90, 20), (255, 190, 80)),
    STORM: ((255, 140, 40), (255, 140, 40), (255, 140, 40)),
    HIDE: GREY, PLATE: GREY, UNDER: GREY, CLOUD: GREY,
    "moss": ((92, 122, 56), (144, 170, 84)),
    "veins": {
        "on": (STONE,), "not": ("Head", "RightHand", "RightFoot"), "scale": 0.27, "width": 0.03, "color": (255, 124, 34), "from": 0.7,
        "near": lambda p: 0.30 * np.exp(-((p[:, 0] ** 2 + (p[:, 1] - 0.4) ** 2 * 0.5) / 26)) * (p[:, 2] < 0)
        + 0.12 * np.exp(-(np.abs(p[:, 0]) - 9.5) ** 2 / 14) * (p[:, 2] < 1),
    },
}


def limbs():
    out = []
    rng = np.random.default_rng(11)
    t = Limb("UpperTorso", 7200, 0.24)
    t.ell((0, 0, -0.6), (15, 11.6, 11), STONE, 0)
    t.ell((0, 4, 2.6), (18, 12.4, 14), STONE, 1.5)
    t.ell((0, -3.6, 0), (11.4, 6.4, 8.8), STONE, 1.4)
    t.tube([(0, 2.6, -2), (0, 2.0, -5.0), (0, 1.0, -7.6)], 4.6, 3.6, STONE, 1.4, 5)
    for s in (-1, 1):
        t.ell((s * 7.4, 2.6, -0.4), (10.2, 9.4, 10.2), STONE, 1.2)
        t.ell((s * 3.6, 0.2, -4.0), (6.6, 6.2, 5.0), STONE, 0.8, rot(0, s * -16, s * 8))
        # Layered shoulder shelves, each a broken slab of sandstone.
        t.box((s * 7.8, 7.1, 0.2), (8.8, 2.6, 9.8), SLAB, 0.12, rot(6, s * 9, s * -17), 0.35)
        t.box((s * 11.3, 4.3, 0), (6.6, 2.2, 8.0), SLAB, 0.12, rot(4, s * 4, s * -50), 0.35)
        t.ell((s * 6.6, 3.6, -4.2), (5.4, 4.8, 4.6), STONE, 0.5)
        # Breast slabs either side of the furnace crack.
        t.box((s * 4.7, 1.1, -5.9), (4.8, 4.8, 1.7), SLAB, 0.12, rot(-8, s * -22, s * 10), 0.35)
        t.box((s * 4.5, -2.9, -5.0), (4.2, 3.0, 2.0), STONE, 0.12, rot(-16, s * -24, s * -7), 0.35)
    # The crack: a jagged trench with fire at the bottom.
    trench = [(0.5, 3.4, -6.6), (-0.5, 1.5, -6.8), (0.6, -0.4, -6.7), (-0.4, -2.4, -6.2), (0.3, -4.4, -5.4), (0.0, -5.8, -4.6)]
    t.tube(trench, 1.9, 1.1, CRACK, 0.2, 0, cut=True)
    # Heat under the columns, then the columns packed together like the real thing.
    t.ell((0, 8.2, 3.2), (13.4, 5.4, 12.2), CRACK, 0.2)
    step = 2.75
    for i in range(-3, 4):
        for j in range(-3, 4):
            x, z = (i + 0.5 * (j % 2)) * step, j * step * 0.866
            far = (x / 8.2) ** 2 + (z / 7.6) ** 2
            if far > 1.02:
                continue
            tall = 6.6 * max(0, 1 - far) ** 0.7 + 2.0 + rng.uniform(-1.1, 1.5)
            foot = np.array([x, 8.6 - 0.055 * x * x - 0.03 * z * z, 3.0 + z])
            lean = rot(z * 3.4, rng.uniform(-14, 14), -x * 3.4)
            t.column(foot - lean @ np.array([0, 1.4, 0]), tall + 1.4, step * rng.uniform(0.86, 1.0), BASALT, 0.05, lean, 0.13)
    # Broken slabs round the foot of the stand, and three vents low on the back.
    for a in np.linspace(-1.9, 1.9, 8):
        x, z = 8.4 * np.sin(a), 3.2 + 7.0 * np.cos(a)
        t.box((x, 6.0 - abs(x) * 0.1, z), (3.6, 1.6, 2.8), STONE if rng.random() < 0.4 else SLAB, 0.15, rot(np.cos(a) * 38, 0, -np.sin(a) * 34) @ rot(0, rng.uniform(-30, 30), 0), 0.3)
    for x in (-2.9, 0, 2.9):
        t.tube([(x * 0.9, 7.6, 8.6), (x, 5.4, 10.0), (x * 1.1, 3.0, 10.1)], 1.15, 0.9, CRACK, 0.2, 0, cut=True)
        t.box((x * 1.03, 7.9, 9.0), (2.7, 1.1, 2.0), BASALT, 0.1, rot(-30), 0.25)
    out.append(t)

    h = Limb("Head", 5200, 0.16)
    h.ell((0, -2.2, -6.2), (9.0, 6.4, 9.6), STONE, 0)
    h.tube([(0, -1.4, -1.4), (0, -1.8, -4.6)], 3.6, 3.3, STONE, 1.0, 0)
    # A stack of slabs for a forehead: the ram.
    h.box((0, 0.1, -9.6), (8.6, 3.2, 3.4), SLAB, 0.12, rot(-28), 0.4)
    h.box((0, 1.15, -7.2), (7.4, 2.4, 4.4), SLAB, 0.12, rot(-12), 0.4)
    h.box((0, 1.7, -4.2), (5.8, 2.0, 4.0), SLAB, 0.12, rot(6, 8), 0.4)
    h.box((0, -2.5, -10.7), (5.4, 2.2, 3.4), STONE, 0.4, rot(-6), 0.6)
    h.box((0, -1.5, -11.8), (3.2, 1.1, 1.7), BASALT, 0.12, rot(-20), 0.25)
    h.box((0, -5.7, -8.6), (7.6, 2.2, 7.6), STONE, 0.3, rot(5), 0.7)
    h.box((0, -5.6, -12.0), (6.0, 2.1, 1.8), STONE, 0.12, rot(-10), 0.4)
    # The furnace behind its teeth.
    h.box((0, -4.15, -9.8), (8.6, 1.15, 7.0), CRACK, 0.15, rot(2), 0.3, cut=True)
    h.box((0, -4.2, -7.6), (6.2, 1.5, 5.0), CRACK, 0.1, None, 0.3)
    for s in (-1, 1):
        h.ell((s * 3.75, -1.75, -9.9), (2.3, 1.7, 2.6), DARK, 0.15, cut=True)
        h.box((s * 3.5, -0.35, -10.2), (3.4, 1.2, 3.2), SLAB, 0.12, rot(-16, s * -22, s * -20), 0.3)
        h.box((s * 4.55, -3.3, -6.6), (1.9, 4.6, 5.2), SLAB, 0.12, rot(0, s * -9, s * 7), 0.4)
        h.box((s * 3.9, -6.4, -6.6), (2.2, 1.9, 5.0), BASALT, 0.12, rot(4, s * -8, s * 14), 0.3)
        h.ell((s * 0.95, -2.35, -12.5), (0.85, 0.8, 1.1), DARK, 0.1, cut=True)
        path = [(s * 3.7, -5.4, -8.6), (s * 6.9, -5.7, -10.8), (s * 7.2, -4.3, -14.2), (s * 4.9, -2.3, -16.6)]
        h.tube([(s * 3.2, -5.4, -8.2), (s * 4.7, -5.6, -9.2)], 1.5, 1.4, BASALT, 0.2, 0)
        h.tube(path, 1.25, 0.12, BONE, 0.1, 14, power=1.2)
        for i in range(3):
            h.tube([(s * (0.7 + i * 1.05), -4.7, -12.1 + i * 0.35), (s * (0.75 + i * 1.05), -3.6 - 0.2 * (i % 2), -12.2 + i * 0.35)], 0.5, 0.2, BONE, 0.06, 0)
            h.tube([(s * (1.2 + i * 1.0), -3.4, -11.7 + i * 0.4), (s * (1.2 + i * 1.0), -4.35, -11.8 + i * 0.4)], 0.42, 0.16, BONE, 0.06, 0)
    out.append(h)

    b = Limb("LowerTorso", 2200, 0.22)
    b.ell((0, 0.8, 0), (13, 8.6, 10), STONE, 0)
    b.ell((0, -1.2, 0.8), (14, 7.2, 10.6), STONE, 1.4)
    for y, w, tilt in ((1.0, 7.4, -4), (-1.9, 5.6, -18)):
        b.box((0, y, -4.8 + abs(y) * 0.12), (w, 2.7, 2.0), STONE, 0.12, rot(tilt, 0, 3 * y), 0.35)
    b.tube([(0, 0.4, 3.8), (0, -1.0, 7.6), (0, -3.6, 10.8)], 2.9, 0.9, STONE, 1.0, 6)
    for i, (y, z, w) in enumerate(((1.6, 6.2, 3.8), (0.2, 8.4, 3.0), (-1.9, 10.2, 2.2))):
        b.box((0, y, z), (w, 1.2, 2.5), SLAB, 0.12, rot(38 + i * 9), 0.25)
    out.append(b)

    a = Limb("RightUpperArm", 1200, 0.19)
    a.ell((2.4, -0.4, -0.4), (8.0, 10.6, 8.4), STONE, 0)
    a.box((6.0, 0.6, -0.4), (1.9, 3.6, 6.4), SLAB, 0.12, rot(0, 0, 8), 0.4)
    out.append(a)

    f = Limb("RightLowerArm", 2200, 0.2)
    f.ell((3.2, -1.9, -1), (9.6, 12.4, 10.2), STONE, 0)
    f.ell((3.2, -5.6, -1.2), (9.6, 7.0, 10.0), STONE, 1.0)
    for i, (y, x, tilt, d) in enumerate(((2.0, 7.4, -14, 8.2), (-1.4, 8.1, 0, 8.0), (-4.8, 7.7, 12, 7.2))):
        f.box((x, y, -1), (2.1, 3.7, d), SLAB, 0.12, rot(3 * i - 3, 0, tilt), 0.4)
    f.tube([(2.0, -1.6, -6.4), (3.4, -3.4, -6.6), (2.4, -5.4, -6.4), (3.2, -7.2, -5.9)], 0.5, 0.25, CRACK, 0.2, 0, cut=True)
    for x, z, tall, tilt in ((3.0, 3.4, 6.4, 34), (5.2, 2.8, 4.8, 30), (1.2, 2.9, 4.6, 28), (3.8, 4.4, 4.0, 44)):
        f.column((x, -1.4, z), tall, 2.3, BASALT, 0.05, rot(tilt, 20, (3 - x) * 5), 0.12)
    out.append(f)

    m = Limb("RightHand", 1900, 0.18)
    m.ell((3.2, -3.9, -0.8), (9.8, 6.8, 9.8), STONE, 0)
    for i in (-1, 0, 1):
        x = 3.2 + i * 3.1
        m.box((x, -3.4, -4.9), (2.9, 3.4, 3.4), STONE, 0.15, rot(-20, i * -10, i * 3), 0.55)
        m.box((x + i * 0.15, -6.0, -5.4), (2.7, 3.0, 3.2), BASALT, 0.15, rot(12, i * -12, 0), 0.6)
        m.box((x + i * 0.1, -7.1, -3.4), (2.4, 1.8, 3.0), BASALT, 0.15, rot(4, i * -8, 0), 0.4)
    m.box((-1.5, -4.8, -2.6), (2.6, 3.0, 3.8), STONE, 0.3, rot(10, 28, -14), 0.6)
    out.append(m)

    l = Limb("RightUpperLeg", 1000, 0.2)
    l.ell((1.2, 0.2, 0), (8.6, 10, 9.4), STONE, 0)
    l.box((5.2, 0.8, -0.2), (1.8, 4.6, 5.8), SLAB, 0.12, rot(0, 0, 6), 0.4)
    out.append(l)

    k = Limb("RightLowerLeg", 1200, 0.19)
    k.ell((1.2, 0.2, 0), (8.2, 8.8, 8.6), STONE, 0)
    k.box((1.2, 1.9, -4.0), (5.4, 3.8, 1.9), SLAB, 0.12, rot(-12, 0, 4), 0.45)
    out.append(k)

    o = Limb("RightFoot", 1300, 0.17)
    o.ell((1.2, 0.2, -0.6), (9.2, 4.6, 10.2), STONE, 0)
    for i in (-1, 0, 1):
        o.box((1.2 + i * 2.8, -0.3, -5.0), (2.6, 2.4, 3.4), BASALT, 0.15, rot(-10, i * -12, 0), 0.5)
    o.box((1.2, 1.8, -2.4), (4.6, 1.3, 3.4), STONE, 0.12, rot(-20, 6), 0.3)
    out.append(o)
    return out


def glows():
    chest = Limb("ChestHeat", 420, 0.13)
    chest.tube([(0.5, 3.2, -6.5), (-0.5, 1.5, -6.8), (0.6, -0.4, -6.7), (-0.4, -2.4, -6.2), (0.3, -4.4, -5.4), (0.0, -5.6, -4.6)], 1.05, 0.5, STORM, 0.1, 0)
    vent = Limb("VentHeat", 420, 0.15)
    for x in (-2.9, 0, 2.9):
        vent.tube([(x * 0.9, 7.0, 8.7), (x, 5.3, 9.5), (x * 1.08, 3.4, 9.5)], 0.75, 0.6, STORM, 0, 0)
    eye = Limb("Eye", 240, 0.1)
    for s in (-1, 1):
        eye.ell((s * 3.55, -1.8, -10.15), (1.8, 1.15, 1.7), STORM, 0, rot(0, s * -22, s * -16))
    return [("UpperTorso", chest, (255, 132, 34)), ("UpperTorso", vent, (255, 120, 30)), ("Head", eye, (255, 232, 142))]
