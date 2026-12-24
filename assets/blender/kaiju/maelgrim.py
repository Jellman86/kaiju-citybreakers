"""Maelgrim: what comes up out of the rift. An old angler as broad as a harbour wall, with a
reef growing on its back, a fan of spined fins round its neck and one light on a long stalk."""
import math
import numpy as np
from sculpt import F, Limb, rot, curve
from surface import HIDE, PLATE, UNDER, BONE, CLOUD, MOUTH, STONE, SLAB, BASALT, CRACK, STORM, DARK

THEME = {
    HIDE: ((34, 92, 112), (16, 46, 68), (78, 150, 160)),
    PLATE: ((232, 116, 92), (156, 54, 62), (255, 186, 140)),
    UNDER: ((226, 206, 176), (164, 138, 122), (250, 238, 214)),
    BONE: ((238, 230, 206), (154, 136, 116), (255, 252, 240)),
    CLOUD: ((244, 138, 120), (176, 66, 86), (255, 206, 176)),
    MOUTH: ((112, 34, 62), (56, 14, 36), (176, 70, 98)),
    STONE: ((150, 158, 150), (88, 96, 98), (206, 210, 196)),
    SLAB: ((186, 142, 104), (92, 66, 70), (238, 208, 162)),
    BASALT: ((92, 116, 118), (44, 62, 70), (150, 176, 172)),
    CRACK: ((92, 255, 226), (92, 255, 226), (200, 255, 244)),
    STORM: ((96, 255, 230), (96, 255, 230), (96, 255, 230)),
    DARK: ((20, 38, 52), (10, 20, 30), (44, 74, 88)),
    "moss": ((58, 112, 74), (112, 158, 88)), "shade": 0.5,
    "veins": {
        # Lines of light, as deep fish have, along its sides.
        "on": (HIDE,), "not": (), "scale": 0.3, "width": 0.045, "color": (92, 255, 226), "from": 0.66,
        "near": lambda p: 0.26 * np.exp(-(np.abs(p[:, 0]) - 5.4) ** 2 / 5) + 0.12 * np.clip((p[:, 2] - 2) / 6, 0, 1),
    },
}


def fan(limb, center, R, radius, low, high, ribs, mat=PLATE, k=0.25, inner=0.0, spine=BONE, thick=0.34, past=1.14):
    """A fin: skin between ribs, scalloped where it is stretched, in the x-y plane of R.
    Angles are in degrees, from +x towards +y."""
    a0, a1 = math.radians(low), math.radians(high)
    step = (a1 - a0) / (ribs - 1)

    def fn(q):
        r = np.sqrt(q[:, 0] ** 2 + q[:, 1] ** 2) + F(1e-4)
        a = np.arctan2(q[:, 1], q[:, 0])
        a = np.where(a < a0 - 1.2, a + F(2 * math.pi), a)
        t = np.clip((a - a0) / step, 0, ribs - 1)
        sag = np.sin(np.modf(t)[0] * math.pi)
        edge = r - F(radius) * (1 - 0.2 * sag)
        side = np.maximum(F(a0) - a, a - F(a1)) * r
        ripple = F(0.16) * np.sin(np.modf(t)[0] * 2 * math.pi) * np.minimum(r / F(radius), 1)
        skin = np.abs(q[:, 2] - ripple) - F(thick)
        return np.maximum(np.maximum(edge, side), np.maximum(skin, F(inner) - r)) * F(0.8)
    limb._add(fn, center, R, radius * 1.02, mat, k)
    c = np.array(center, float)
    for i in range(ribs):
        a = a0 + step * i
        d = R @ np.array([math.cos(a), math.sin(a), 0]); n = R @ np.array([0, 0, 1.0])
        limb.tube([c + d * inner, c + d * radius * 0.6 + n * 0.25, c + d * radius * past], radius * 0.062, 0.1, spine, 0.12, 5)


def barnacle(limb, at, out, size):
    n = np.array(out, float); n /= np.linalg.norm(n)
    at = np.array(at, float)
    limb.tube([at - n * size * 0.3, at + n * size * 0.8], size * 0.62, size * 0.36, STONE, 0.1, 0)
    limb.tube([at + n * size * 0.5, at + n * size * 1.4], size * 0.2, size * 0.2, DARK, 0.05, 0, cut=True)


def coral(limb, at, out, size, rng, mat=CLOUD):
    """A stubby branching head."""
    at, n = np.array(at, float), np.array(out, float); n /= np.linalg.norm(n)
    limb.ell(at, (size * 0.9,) * 3, mat, 0.25)
    for _ in range(5):
        d = n + rng.normal(0, 0.55, 3); d /= np.linalg.norm(d)
        tip = at + d * size * rng.uniform(1.0, 1.7)
        limb.tube([at, (at + tip) / 2 + rng.normal(0, 0.12, 3) * size, tip], size * 0.26, size * 0.2, mat, 0.15, 4)
        limb.ell(tip, (size * 0.52,) * 3, mat, 0.12)


def limbs():
    out = []
    rng = np.random.default_rng(23)
    t = Limb("UpperTorso", 7600, 0.2)
    t.ell((0, 0.4, 0.2), (13.6, 10.8, 9.6), HIDE, 0)
    t.ell((0, -3.2, 0.1), (10.4, 5.6, 7.8), HIDE, 1.6)
    t.ell((0, 3.8, 3.0), (14, 9.6, 10.4), HIDE, 2.0)
    t.tube([(0, 2.4, -0.4), (0, 4.0, -2.2), (0, 5.4, -3.4)], 4.8, 4.2, HIDE, 1.6, 5)
    for s in (-1, 1):
        t.ell((s * 5.2, -1.0, 1.0), (4.8, 8.8, 7.0), HIDE, 1.0, rot(0, 0, s * -12))
        t.ell((s * 6.4, 2.6, 0.2), (7.8, 7.6, 7.8), HIDE, 1.1)
        t.ell((s * 3.0, 0.2, -2.8), (5.8, 6.6, 4.0), HIDE, 0.8)
        # Shells over the shoulders, laid like roof tiles.
        for x, y, z, w, h, tilt, back in ((10.0, 2.2, -0.2, 6.4, 4.6, 0.1, 0), (9.0, 4.6, 0.1, 6.8, 4.6, 0.75, 0.05), (6.6, 6.6, 0.9, 6.6, 4.6, 1.9, 0.2)):
            t.scute((s * x, y, z), (s, tilt, back), (w, h), SLAB, bend=4.2, thick=0.9, ridge=0.3, point=0.18)
        # The collar of spines, standing out behind the neck.
        fan(t, (s * 2.8, 4.6, 3.4), rot(-14, s * 22, 0) @ np.diag([s, 1, s]), 12.6, 6, 92, 6, inner=2.0)
    # Ribbed belly, up to the setting of the pearl.
    for i, (y, w) in enumerate(((1.2, 6.6), (-0.6, 6.2), (-5.4, 5.0))):
        t.scute((0, y, -4.7 + i * 0.45), (0, -0.1 * i, -1), (w, 2.6), UNDER, bend=6, thick=0.8, point=0.16, ridge=0.1)
    for spin in range(0, 360, 45):
        a = np.radians(spin)
        t.scute((2.5 * np.sin(a), -3.0 + 2.35 * np.cos(a), -4.9), (0.3 * np.sin(a), 0.3 * np.cos(a), -1), (2.0, 2.4), SLAB, bend=3, thick=0.7, point=0.3, spin=-spin + 180)
    t.ell((0, -3.0, -3.6), (6.4, 6.0, 3.6), HIDE, 0.8)
    t.ell((0, -3.0, -4.9), (4.4, 4.4, 2.2), DARK, 0.1)
    # The reef it has carried up from the bottom.
    t.ell((0, 5.6, 6.4), (11.0, 7.0, 6.4), STONE, 1.0)
    t.ell((0, 1.6, 6.4), (8.6, 7.0, 4.8), STONE, 1.0)
    for x, y, z, s in ((-3.9, 8.4, 6.0, 1.9), (4.2, 8.0, 6.4, 2.1), (-1.0, 9.4, 5.6, 1.7), (1.9, 9.6, 7.0, 1.5), (-5.6, 5.2, 7.4, 1.6), (5.8, 4.8, 7.6, 1.7), (-3.2, 0.2, 8.4, 1.4), (3.4, -0.4, 8.2, 1.5)):
        coral(t, (x, y, z), (x * 0.12, 0.8, 0.55), s, rng, CLOUD if rng.random() < 0.7 else PLATE)
    for x, y, z in ((-2.4, 7.6, 9.0), (2.8, 6.9, 9.3), (-4.8, 2.9, 8.3), (4.9, 2.4, 8.2), (0.2, 8.4, 8.9), (-1.2, -0.4, 8.6), (6.9, 6.7, 5.4), (-7.2, 6.4, 5.2)):
        barnacle(t, (x, y, z), (x * 0.1, 0.35, 1), rng.uniform(1.1, 1.7))
    # A hollow for the lights that live in it.
    t.ell((0, 4.3, 9.6), (6.2, 5.2, 2.6), DARK, 0.2, cut=True)
    out.append(t)

    h = Limb("Head", 6400, 0.15)
    # Mostly mouth.
    h.ell((0, 0.4, -2.6), (10.2, 6.2, 9.4), HIDE, 0)
    h.ell((0, 0.9, -5.8), (9.2, 4.4, 6.4), HIDE, 0.9)
    h.tube([(0, -0.6, 1.4), (0, 0, -1.2)], 3.8, 3.4, HIDE, 1.0, 0)
    h.ell((0, -3.4, -4.8), (11.4, 4.0, 11.0), HIDE, 0.7)
    h.ell((0, -4.2, -4.8), (8.4, 3.2, 8.8), UNDER, 0.4)
    h.box((0, -1.25, -7.6), (9.0, 1.7, 8.0), MOUTH, 0.3, rot(9), 0.6, cut=True)
    h.box((0, -1.6, -5.0), (7.0, 1.6, 5.0), MOUTH, 0.2, rot(6), 0.5)
    h.tube([(0, -2.4, -4.6), (0, -2.2, -7.2), (0, -1.7, -8.7)], 1.5, 0.8, MOUTH, 0.3, 5, flat=0.6)
    for i in range(9):
        a = math.radians(-76 + i * 19)
        x, z = 4.9 * math.sin(a), -5.2 - 4.8 * math.cos(a)
        tall = (2.7 if i % 2 else 1.9) * (1 - 0.12 * abs(i - 4) / 4)
        h.tube([(x, -2.7, z), (x * 1.05, -2.7 + tall * 0.55, z - 0.35), (x * 1.0, -2.7 + tall, z + 0.1)], 0.42, 0.05, BONE, 0.08, 4)
        if i not in (0, 8):
            x, z = 4.0 * math.sin(a + 0.16), -4.9 - 4.2 * math.cos(a + 0.16)
            h.tube([(x, -0.3, z), (x * 1.02, -1.3 - 0.5 * (i % 2), z - 0.2)], 0.36, 0.05, BONE, 0.08, 0)
    for s in (-1, 1):
        h.ell((s * 3.3, 1.9, -7.1), (2.9, 2.5, 2.6), HIDE, 0.5)
        h.ell((s * 3.6, 2.0, -7.9), (2.2, 1.8, 1.8), DARK, 0.15, cut=True)
        h.scute((s * 3.3, 3.5, -6.1), (s * 0.3, 1, -0.1), (3.6, 3.8), SLAB, bend=3, thick=0.8, up=(0, 0, 1), point=0.4, ridge=0.4, spin=s * 16)
        h.scute((s * 5.0, -0.4, -1.8), (s, 0.05, -0.1), (4.6, 4.4), SLAB, bend=4.6, thick=0.8, point=0.3)
        # Gills behind the jaw.
        for i in range(3):
            h.tube([(s * 5.3, 0.9 - i * 0.3, 0.2 + i * 1.0), (s * 5.7, -1.4, 0.0 + i * 1.0), (s * 4.7, -3.4, -0.4 + i * 1.0)], 0.3, 0.2, DARK, 0.1, 5, cut=True)
        fan(h, (s * 4.0, 0.8, -0.2), rot(0, s * 40, 0) @ np.diag([s, 1, s]), 6.2, -12, 58, 4, inner=1.0, thick=0.28)
        h.tube([(s * 2.6, -5.0, -7.4), (s * 3.4, -7.0, -8.4), (s * 3.0, -8.8, -7.8), (s * 3.9, -10.2, -8.4)], 0.42, 0.12, PLATE, 0.2, 8)
        h.ell((s * 0.9, 1.9, -8.7), (0.7, 0.6, 0.8), DARK, 0.1, cut=True)
        barnacle(h, (s * 4.4, 2.9, -2.4), (s * 0.8, 1, 0), 1.1)
    barnacle(h, (1.4, 3.6, -2.2), (0.2, 1, 0), 1.2)
    barnacle(h, (-0.6, 3.7, -0.7), (0, 1, 0.3), 0.9)
    # The stalk its light hangs from.
    h.tube([(0, 3.0, -4.6), (0, 6.8, -5.0), (0, 9.7, -7.6), (0, 9.9, -11.2), (0, 8.2, -13.2)], 0.62, 0.24, HIDE, 0.4, 14)
    for a in range(3):
        w = math.radians(a * 120)
        h.tube([(0.2 * math.sin(w), 8.5, -13.0), (1.35 * math.sin(w), 7.6, -13.4 + 1.2 * math.cos(w)), (1.1 * math.sin(w), 5.8, -13.5 + 1.0 * math.cos(w))], 0.26, 0.1, PLATE, 0.12, 5)
    out.append(h)

    b = Limb("LowerTorso", 3000, 0.2)
    b.ell((0, 0.7, 0), (11, 8.8, 9.0), HIDE, 0)
    b.ell((0, -1.5, 0.6), (12, 6.4, 9.2), HIDE, 1.4)
    for i, (y, w) in enumerate(((2.3, 6.8), (0.5, 6.4), (-1.3, 5.4), (-2.9, 4.0))):
        b.scute((0, y, -4.45 + abs(i - 1) * 0.32), (0, (1 - i) * 0.24, -1), (w, 2.6), UNDER, bend=5.5, thick=0.75, point=0.16, ridge=0.1)
    for s in (-1, 1):
        b.scute((s * 5.5, -0.6, 0.2), (s, 0.1, -0.1), (5.6, 5.0), SLAB, bend=4.6, thick=0.8, point=0.2, ridge=0.3)
    # A heavy tail with flukes like a whale's, but upright, as a fish has them.
    b.tube([(0, 0.4, 3.0), (0, -1.0, 7.0), (0, -3.4, 10.6), (0, -5.2, 14.0)], 3.0, 1.0, HIDE, 1.0, 10)
    side = rot(0, -90, 0)
    fan(b, (0, -4.9, 13.0), side, 7.6, 14, 72, 4, inner=0.6)
    fan(b, (0, -4.9, 13.0), side, 5.6, -58, -4, 4, inner=0.6)
    fan(b, (0, -0.6, 6.0), side, 4.8, 24, 84, 4, inner=1.0)
    for i, (y, z) in enumerate(((1.6, 5.4), (0.0, 8.0), (-1.8, 10.6))):
        barnacle(b, (1.7 - i * 0.3, y, z), (1, 0.6, 0), 1.0 - i * 0.15)
    out.append(b)

    a = Limb("RightUpperArm", 1000, 0.18)
    a.ell((0.6, 0.4, 0), (6.4, 9.0, 6.8), HIDE, 0)
    a.ell((0.3, -0.4, -1.5), (4.4, 6.0, 4.2), HIDE, 0.6)
    a.scute((3.9, -0.4, 0), (1, -0.08, 0), (5.0, 4.6), SLAB, bend=3.8, thick=0.8, point=0.2, ridge=0.3)
    out.append(a)

    f = Limb("RightLowerArm", 1900, 0.17)
    f.ell((0.9, 0, 0), (7.4, 8.2, 7.6), HIDE, 0)
    f.tube([(0.9, 0, 0), (0.8, -3.6, -0.1)], 3.1, 2.5, HIDE, 1.0, 3)
    for y, w in ((1.6, 5.0), (-0.9, 4.6), (-3.2, 3.8)):
        f.scute((4.4 - max(0, 0.6 - y) * 0.16, y, -0.9), (1, -0.05, -0.3), (w, 3.6), SLAB, bend=3.6, thick=0.8, point=0.15, ridge=0.3)
    # The fin on the back of the arm.
    fan(f, (1.2, 0.6, 1.6), rot(0, -76, 0), 7.2, 4, 88, 5, inner=1.0)
    barnacle(f, (3.9, 3.3, 1.2), (1, 0.6, 0.3), 1.0)
    out.append(f)

    m = Limb("RightHand", 1900, 0.14)
    m.ell((0.6, -0.4, -0.2), (6.0, 4.4, 5.8), HIDE, 0)
    m.scute((2.2, 0.1, -0.7), (1, 0.4, -0.5), (4.2, 3.4), SLAB, bend=3, thick=0.7, point=0.2)
    for i in (-1, 0, 1):
        x = 0.6 + i * 2.0
        m.tube([(x, -0.9, -1.4), (x + i * 0.3, -1.9, -3.4), (x + i * 0.4, -3.8, -4.0)], 1.15, 0.8, HIDE, 0.35, 6)
        m.tube([(x + i * 0.4, -3.4, -4.0), (x + i * 0.5, -5.0, -4.3), (x + i * 0.4, -6.4, -3.4)], 0.8, 0.07, BONE, 0.08, 6)
    # Webbing between the fingers.
    for i in (-1, 1):
        m.box((0.6 + i * 1.1, -2.2, -3.0), (2.0, 2.6, 0.7), PLATE, 0.2, rot(-28, 0, 0), 0.25)
    m.tube([(-1.4, -0.7, -0.6), (-3.1, -1.9, -1.5), (-3.0, -3.2, -2.2)], 1.05, 0.7, HIDE, 0.35, 5)
    m.tube([(-3.0, -3.0, -2.1), (-2.8, -4.3, -2.6), (-2.1, -5.2, -2.5)], 0.66, 0.07, BONE, 0.08, 5)
    out.append(m)

    l = Limb("RightUpperLeg", 1000, 0.18)
    l.ell((0.7, 0.3, 0), (7.2, 9.8, 8.4), HIDE, 0)
    l.ell((0.5, -0.6, -1.9), (5.2, 7.4, 4.8), HIDE, 0.7)
    l.scute((4.1, 0.5, -0.4), (1, -0.05, -0.15), (5.4, 5.0), SLAB, bend=4.2, thick=0.8, point=0.2, ridge=0.3)
    out.append(l)

    k = Limb("RightLowerLeg", 1300, 0.17)
    k.ell((0.6, 0.4, 0.2), (6.6, 7.8, 7.0), HIDE, 0)
    k.tube([(0.6, 0, 0), (0.6, -3.4, 0.1)], 2.9, 2.6, HIDE, 1.0, 3)
    k.scute((0.6, 1.9, -3.35), (0, 0.12, -1), (4.6, 4.2), SLAB, bend=3.2, thick=0.9, point=0.25, ridge=0.4)
    fan(k, (0.9, 0.6, 1.8), rot(0, -84, 0), 4.6, 0, 74, 4, inner=0.8)
    out.append(k)

    o = Limb("RightFoot", 1500, 0.16)
    o.ell((0.7, 0.3, -0.6), (6.8, 4.0, 8.0), HIDE, 0)
    o.ell((0.7, -0.3, 1.8), (5.0, 3.0, 3.6), HIDE, 0.8)
    for i in (-1, 0, 1):
        x = 0.7 + i * 2.2
        o.tube([(x, -0.1, -2.2), (x + i * 0.45, -0.4, -5.0)], 1.3, 1.05, HIDE, 0.4, 0)
        o.tube([(x + i * 0.45, -0.3, -5.0), (x + i * 0.6, -0.5, -6.6), (x + i * 0.7, -1.25, -7.6)], 0.95, 0.12, BONE, 0.1, 6, power=1.4)
    for i in (-1, 1):
        o.box((0.7 + i * 1.35, -0.75, -4.4), (2.4, 0.9, 3.4), PLATE, 0.2, rot(-6, i * -8, 0), 0.3)
    out.append(o)
    return out


def glows():
    pearl = Limb("Pearl", 420, 0.14)
    pearl.ell((0, -3.0, -5.7), (3.7, 3.7, 2.8), STORM, 0)
    reef = Limb("ReefLight", 620, 0.16)
    for x, y, z, s in ((0, 4.4, 8.9, 2.5), (-1.9, 5.3, 8.8, 1.5), (1.9, 5.0, 8.8, 1.7), (-1.3, 2.9, 8.7, 1.5), (1.4, 3.0, 8.7, 1.3), (0.2, 6.2, 8.7, 1.2)):
        reef.ell((x, y, z), (s, s, s), STORM, 0.1)
    lure = Limb("Lure", 420, 0.12)
    lure.ell((0, 7.3, -13.4), (2.5, 2.9, 2.5), STORM, 0)
    eye = Limb("Eye", 240, 0.1)
    for s in (-1, 1):
        eye.ell((s * 3.55, 1.95, -7.75), (1.8, 1.5, 1.6), STORM, 0, rot(0, s * -22, s * -14))
    return [("UpperTorso", pearl, (120, 255, 234)), ("UpperTorso", reef, (84, 246, 220)),
            ("Head", lure, (150, 255, 236)), ("Head", eye, (255, 226, 120))]
