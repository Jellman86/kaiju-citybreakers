"""Brontide: distant thunder on two legs. A hunched storm bull with a thundercloud for a mane."""
import numpy as np
from sculpt import Limb, rot, curve
from surface import HIDE, PLATE, UNDER, BONE, CLOUD, MOUTH, STORM, DARK

THEME = {
    HIDE: ((104, 84, 142), (58, 46, 92), (150, 126, 186)),
    PLATE: ((128, 124, 148), (74, 70, 96), (196, 192, 212)),
    UNDER: ((202, 180, 160), (142, 116, 108), (236, 220, 200)),
    BONE: ((232, 218, 188), (140, 112, 92), (252, 246, 228)),
    CLOUD: ((206, 202, 228), (104, 96, 146), (250, 249, 255)),
    MOUTH: ((92, 34, 46), (48, 16, 28), (140, 58, 68)),
    DARK: ((44, 38, 60), (24, 20, 38), (74, 66, 96)),
    STORM: ((186, 140, 255), (186, 140, 255), (186, 140, 255)),
    "moss": None, "shade": 0.52,
    "veins": {
        "on": (CLOUD, HIDE), "not": ("Head",), "scale": 0.34, "width": 0.05, "color": (190, 146, 255), "from": 0.62,
        # Gathered on the back of the mane and round the heart in its chest.
        "near": lambda p: 0.30 * np.exp(-((p[:, 0] ** 2 + (p[:, 1] - 2.2) ** 2) / 22)) * (p[:, 2] < 0)
        + 0.24 * np.clip((p[:, 2] - 2) / 6, 0, 1) * (p[:, 1] > 0),
    },
}


def puffs(limb, items, k=0.35):
    for x, y, z, s in items:
        limb.ell((x, y, z), (s, s * 0.88, s), CLOUD, k)


def limbs():
    out = []
    t = Limb("UpperTorso", 7200, 0.2)
    t.ell((0, 0.6, 0.2), (12.4, 10.4, 9.2), HIDE, 0)
    t.ell((0, -3.2, 0.1), (9.2, 5.4, 7.4), HIDE, 1.6)
    t.ell((0, 3.4, 2.2), (12, 9, 8.6), HIDE, 2.0)
    t.tube([(0, 2.4, -0.4), (0, 4.6, -1.8), (0, 6.4, -2.6)], 4.0, 3.0, HIDE, 1.6, 5)
    for s in (-1, 1):
        t.ell((s * 2.9, 1.7, -2.9), (6.2, 5.2, 4.2), HIDE, 0.7, rot(0, s * -18, s * 10))
        t.ell((s * 4.9, -1.2, 1.2), (4.4, 8.4, 6.4), HIDE, 1.0, rot(0, 0, s * -12))
        t.ell((s * 6.0, 2.3, 0), (7.2, 7.0, 7.2), HIDE, 1.1)
        t.tube([(s * 1.4, 5.4, -1.6), (s * 3.8, 4.8, -1.2), (s * 6.2, 4.0, -0.6)], 1.7, 1.6, HIDE, 1.0, 5)
        # Flesh right up behind the plates: a gap there folds the mesh when it is thinned out.
        t.ell((s * 2.7, -1.4, -2.7), (4.6, 4.0, 3.0), HIDE, 0.6)
        t.ell((s * 2.3, -3.4, -2.2), (3.8, 2.8, 2.4), HIDE, 0.6)
        # Breastplate, ribs, and three lames over each shoulder.
        t.scute((s * 2.95, 2.0, -4.85), (s * 0.34, 0.1, -1), (4.6, 4.2), PLATE, bend=6, spin=s * 8, thick=0.7)
        t.scute((s * 2.9, -1.5, -4.2), (s * 0.42, -0.18, -1), (4.2, 2.5), PLATE, bend=5, spin=s * 14, thick=0.6)
        t.scute((s * 2.5, -3.6, -3.35), (s * 0.45, -0.25, -1), (3.4, 1.9), PLATE, bend=5, spin=s * 16, thick=0.55)
        for i, (x, y, w, h, tilt) in enumerate(((9.7, 1.6, 6.0, 4.2, 0.05), (9.0, 3.6, 6.6, 4.2, 0.62), (7.0, 5.3, 6.8, 4.2, 1.7))):
            t.scute((s * x, y, -0.1), (s, tilt, 0), (w, h), PLATE, bend=4.4, thick=0.75, ridge=0.45, point=0.35)
    # Setting for the storm heart.
    for spin in range(0, 360, 60):
        a = np.radians(spin)
        t.box((2.0 * np.sin(a), 1.1 + 2.0 * np.cos(a), -5.5), (2.0, 0.9, 1.3), PLATE, 0.15, rot(0, 0, -spin), 0.22)
    t.ell((0, 1.1, -5.2), (4.2, 4.2, 2.2), DARK, 0.1)
    # The mane: a thunderhead over the neck, shoulders and upper back.
    for s in (-1, 1):
        puffs(t, [(s * x, y, z, w) for x, y, z, w in (
            (2.9, 8.2, 1.4, 7.2), (6.2, 7.3, 1.8, 6.0), (8.7, 6.2, 2.2, 4.4), (2.4, 6.6, 5.4, 6.6),
            (5.9, 5.0, 5.0, 5.6), (8.4, 4.2, 3.9, 3.8), (2.3, 3.0, 6.9, 5.6), (5.0, 1.8, 5.8, 4.4),
            (4.2, 6.6, -1.9, 4.6), (2.0, 0.1, 6.4, 3.8), (6.7, 8.9, 3.4, 3.0), (3.9, 9.6, 3.9, 3.8),
            (1.4, 5.3, 8.3, 3.2), (4.2, 3.9, 7.3, 3.4), (7.2, 5.9, -0.9, 3.0), (3.6, 10.6, 1.2, 3.0))])
    puffs(t, [(0, 9.6, 3.0, 7.4), (0, 11.6, 2.0, 4.4), (0, 8.0, 6.4, 4.6), (0, -1.3, 5.8, 2.6)])
    out.append(t)

    h = Limb("Head", 6000, 0.14)
    h.ell((0, 0.5, -1.4), (6.6, 5.6, 7.4), HIDE, 0)
    h.tube([(0, 0.5, -2.6), (0, 0.35, -5.2), (0, 0.2, -7.4)], 2.7, 1.9, HIDE, 0.8, 5, flat=0.78)
    h.ell((0, 0.5, -8.35), (4.8, 3.1, 2.6), DARK, 0.4)
    h.tube([(0, -1.6, -1.2), (0, -2.35, -4.6), (0, -1.95, -8.0)], 2.5, 1.65, HIDE, 0.5, 6, flat=0.5)
    # Open mouth: a wedge of dark between muzzle and jaw.
    h.box((0, -1.05, -7.0), (5.4, 0.7, 6.4), MOUTH, 0.15, rot(5), 0.2, cut=True)
    h.box((0, -1.15, -5.2), (3.4, 0.7, 4.4), MOUTH, 0.2, None, 0.2)
    h.scute((0, 2.35, -5.2), (0, 1, -0.28), (3.6, 5.2), PLATE, bend=3.2, thick=0.8, up=(0, 0, 1), point=0.8, ridge=0.5)
    h.scute((0, 3.2, -2.4), (0, 1, -0.5), (5.0, 3.4), PLATE, bend=3.4, thick=0.8, up=(0, 0, 1), point=0.4, ridge=0.4)
    for s in (-1, 1):
        # Heavy brow over a sunk eye.
        h.ell((s * 2.55, 1.2, -4.25), (1.9, 1.5, 2.2), DARK, 0.15, cut=True)
        h.box((s * 2.35, 2.25, -4.5), (2.5, 0.9, 3.0), PLATE, 0.2, rot(14, s * -20, s * -17), 0.3)
        h.scute((s * 3.15, -0.5, -1.9), (s, -0.05, -0.25), (4.0, 3.4), PLATE, bend=4, thick=0.7, point=0.5)
        h.scute((s * 2.6, -2.2, -4.7), (s, -0.35, -0.2), (3.8, 1.7), PLATE, bend=4, thick=0.6, point=0.4)
        h.ell((s * 1.25, 0.75, -9.45), (0.95, 0.85, 0.9), MOUTH, 0.12, cut=True)
        # Horns sweep out, up and back, with a collar where they leave the skull.
        h.tube([(s * 2.0, 2.3, -1.2), (s * 3.9, 2.5, -1.4)], 1.8, 1.75, PLATE, 0.35, 0)
        h.tube([(s * 3.2, 2.4, -1.3), (s * 7.2, 2.5, -1.9), (s * 9.9, 5.0, -2.9), (s * 9.5, 9.9, -4.3)], 1.5, 0.12, BONE, 0.1, 14, power=1.25)
        for at in (0.16, 0.26, 0.36):
            q = curve([(s * 3.2, 2.4, -1.3), (s * 7.2, 2.5, -1.9), (s * 9.9, 5.0, -2.9), (s * 9.5, 9.9, -4.3)], 50)
            c, d = q[int(at * 50)], q[int(at * 50) + 1] - q[int(at * 50)]
            h.tube([c, c + d * 1.4], 1.56 - at * 1.05, 1.5 - at * 1.05, BONE, 0.12, 0)
        # Drooping bull ears.
        h.tube([(s * 2.9, 1.0, -0.6), (s * 5.2, 0.7, -0.5), (s * 7.0, -0.7, -0.4)], 0.9, 0.2, HIDE, 0.3, 6, flat=1.7)
        h.tube([(s * 1.9, -2.0, -7.7), (s * 2.35, -0.5, -8.5), (s * 2.2, 1.1, -8.7)], 0.55, 0.07, BONE, 0.08, 6)
        for i in range(3):
            h.tube([(s * (0.55 + i * 0.62), -0.62, -8.5 + i * 0.75), (s * (0.55 + i * 0.64), -1.55, -8.6 + i * 0.75)], 0.27, 0.06, BONE, 0.05, 0)
            h.tube([(s * 1.95, -1.7, -6.6 + i * 1.0), (s * 2.0, -0.85, -6.7 + i * 1.0)], 0.27, 0.07, BONE, 0.05, 0)
        puffs(h, [(s * 1.3, 4.0, -0.8, 3.4), (s * 2.4, 3.8, 1.4, 3.2), (s * 1.2, 3.2, 2.4, 4.2), (s * 0.8, 4.0, -2.4, 2.1), (s * 2.6, 1.6, 2.8, 3.2)])
    puffs(h, [(0, 4.9, 0.4, 3.6)])
    out.append(h)

    b = Limb("LowerTorso", 2600, 0.2)
    b.ell((0, 0.7, 0), (10, 8.4, 8.4), HIDE, 0)
    b.ell((0, -1.5, 0.6), (11, 6, 8.6), HIDE, 1.4)
    for i, (y, w) in enumerate(((2.3, 6.4), (0.5, 6.0), (-1.3, 5.2), (-2.9, 3.8))):
        b.scute((0, y, -4.15 + abs(i - 1) * 0.32), (0, (1 - i) * 0.24, -1), (w, 2.5), UNDER, bend=5.5, thick=0.7, point=0.22, ridge=0.1)
    for s in (-1, 1):
        b.scute((s * 5.0, -1.0, 0.2), (s, 0.1, -0.1), (5.4, 4.6), PLATE, bend=4.6, thick=0.75, point=0.45, ridge=0.4)
    b.tube([(0, 0.4, 3.0), (0, -0.4, 6.2), (0, -2.6, 9.2), (0, -5.4, 11.4)], 1.9, 0.75, HIDE, 1.0, 10)
    puffs(b, [(0, -6.2, 11.6, 3.4), (0.9, -7.6, 12.0, 2.6), (-0.9, -7.4, 11.3, 2.5), (0.1, -8.7, 12.0, 1.9), (0.2, -5.6, 12.6, 2.2)])
    out.append(b)

    a = Limb("RightUpperArm", 1000, 0.18)
    a.ell((0.4, 0.4, 0), (5.8, 8.6, 6.2), HIDE, 0)
    a.ell((0.1, -0.6, -1.5), (4.0, 5.4, 3.6), HIDE, 0.6)
    a.ell((0.3, -0.3, 1.6), (4.0, 6.0, 3.6), HIDE, 0.6)
    a.scute((3.35, -0.9, 0), (1, -0.08, 0), (4.6, 3.8), PLATE, bend=3.6, thick=0.7, point=0.5, ridge=0.35)
    out.append(a)

    f = Limb("RightLowerArm", 1700, 0.17)
    f.ell((0.5, 0.3, 0), (6.4, 7.2, 6.8), HIDE, 0)
    f.tube([(0.5, 0, 0), (0.4, -3.4, -0.1)], 2.7, 2.1, HIDE, 1.0, 3)
    for y, w, h_ in ((1.2, 4.8, 3.4), (-0.7, 4.4, 3.2), (-2.5, 3.8, 2.9)):
        f.scute((3.75 - max(0, 0.6 - y) * 0.2, y, 0), (1, -0.1, 0), (w, h_), PLATE, bend=3.4, thick=0.75, point=0.5, ridge=0.35)
    f.tube([(0.6, 1.4, 3.0), (0.7, 2.4, 4.8), (0.8, 4.2, 6.2)], 1.1, 0.1, BONE, 0.2, 6)
    for i in range(7):
        w = np.radians(i * 360 / 7 + 20)
        puffs(f, [(0.5 + 2.9 * np.sin(w), 3.3 + 0.35 * (i % 2), 2.9 * np.cos(w), 2.7 + 0.5 * (i % 3))])
    out.append(f)

    m = Limb("RightHand", 1900, 0.13)
    m.ell((0.3, -0.3, -0.2), (5.0, 3.8, 5.0), HIDE, 0)
    m.scute((1.6, -0.1, -0.5), (1, 0.35, -0.5), (3.8, 2.8), PLATE, bend=3, thick=0.6, point=0.4)
    for i in (-1, 0, 1):
        x = 0.3 + i * 1.65
        m.tube([(x, -0.8, -1.2), (x + i * 0.12, -1.6, -2.9), (x + i * 0.1, -3.2, -3.4)], 1.05, 0.72, HIDE, 0.35, 6)
        m.box((x + i * 0.08, -1.0, -2.75), (1.5, 1.0, 1.0), PLATE, 0.15, rot(-38), 0.25)
        m.tube([(x + i * 0.1, -2.9, -3.4), (x + i * 0.12, -4.2, -3.5), (x + i * 0.05, -5.2, -2.7)], 0.66, 0.06, BONE, 0.08, 6)
    m.tube([(-1.2, -0.6, -0.6), (-2.7, -1.7, -1.4), (-2.6, -2.9, -2.0)], 0.95, 0.65, HIDE, 0.35, 5)
    m.tube([(-2.6, -2.7, -1.9), (-2.4, -3.8, -2.3), (-1.8, -4.6, -2.2)], 0.58, 0.06, BONE, 0.08, 5)
    out.append(m)

    l = Limb("RightUpperLeg", 1000, 0.18)
    l.ell((0.5, 0.3, 0), (6.6, 9.6, 7.8), HIDE, 0)
    l.ell((0.4, -0.6, -1.9), (4.8, 7.4, 4.4), HIDE, 0.7)
    l.scute((3.6, 0.3, -0.4), (1, -0.05, -0.15), (4.8, 4.4), PLATE, bend=4, thick=0.7, point=0.5, ridge=0.35)
    out.append(l)

    k = Limb("RightLowerLeg", 1200, 0.17)
    k.ell((0.4, 0.4, 0.2), (5.8, 7.4, 6.4), HIDE, 0)
    k.tube([(0.4, 0, 0), (0.4, -3.4, 0.1)], 2.5, 2.2, HIDE, 1.0, 3)
    k.ell((0.4, 1.0, 1.6), (4.0, 4.8, 3.8), HIDE, 0.7)
    k.scute((0.4, 1.9, -3.05), (0, 0.12, -1), (4.0, 3.4), PLATE, bend=3, thick=0.85, point=0.6, ridge=0.5)
    k.scute((0.4, -1.0, -2.75), (0, -0.08, -1), (3.4, 3.2), PLATE, bend=3, thick=0.7, point=0.5, ridge=0.4)
    out.append(k)

    o = Limb("RightFoot", 1500, 0.15)
    o.ell((0.5, 0.3, -0.5), (6.0, 3.8, 7.4), HIDE, 0)
    o.ell((0.5, -0.3, 1.8), (4.4, 2.8, 3.4), HIDE, 0.8)
    o.scute((0.5, 1.75, -2.0), (0, 1, -0.55), (4.0, 3.2), PLATE, bend=3, thick=0.6, up=(0, 0, 1), point=0.5)
    for i in (-1, 0, 1):
        x = 0.5 + i * 1.95
        o.tube([(x, -0.1, -2.2), (x + i * 0.25, -0.3, -4.2)], 1.25, 1.1, HIDE, 0.4, 0)
        o.tube([(x + i * 0.25, -0.2, -4.4), (x + i * 0.35, -0.3, -5.9), (x + i * 0.4, -1.15, -7.1)], 1.0, 0.12, BONE, 0.1, 6, power=1.4)
    out.append(o)
    return out


def glows():
    """Plain neon shapes, separate so the game can put them out."""
    heart = Limb("StormHeart", 160, 0.12)
    heart.box((0, 1.1, -6.0), (2.5, 2.5, 1.5), STORM, 0, rot(0, 0, 45) @ rot(0, 0, 0), 0.35)
    heart.box((0, 1.1, -6.4), (1.5, 1.5, 1.3), STORM, 0.4, rot(0, 0, 45), 0.35)
    knot = Limb("StormKnot", 500, 0.16)
    for i, tilt in enumerate((8, 62, 121, 190, 247, 302)):
        d = np.array([np.sin(np.radians(tilt)), np.cos(np.radians(tilt)), 0]); w = np.array([d[1], -d[0], 0]) * (1 if i % 2 else -1)
        c = np.array([0, 4.6, 10.0]); reach = 3.5 if i % 2 else 2.8
        knot.tube([c, c + d * reach * 0.42 + w * 0.5, c + d * reach * 0.62 - w * 0.25, c + d * reach + [0, 0, -0.8]], 0.72, 0.1, STORM, 0.2, 0)
    arc = Limb("HornArc", 700, 0.11)
    pts = [(-9.4, 9.4, -4.2), (-7.2, 8.3, -3.7), (-6.4, 10.1, -3.5), (-4.2, 8.6, -4.0), (-2.9, 10.3, -3.7), (-0.8, 8.9, -4.0),
           (0.6, 10.6, -3.6), (2.6, 8.8, -4.0), (3.9, 10.2, -3.6), (5.9, 8.5, -3.8), (7.0, 9.9, -3.6), (9.4, 9.4, -4.2)]
    arc.tube(pts, 0.27, 0.27, STORM, 0.1, 0)
    arc.tube([(-4.2, 8.6, -4.0), (-3.4, 7.3, -4.1), (-3.6, 6.4, -3.7)], 0.2, 0.06, STORM, 0.1, 0)
    arc.tube([(2.6, 8.8, -4.0), (3.2, 7.4, -4.0), (2.8, 6.7, -3.8)], 0.2, 0.06, STORM, 0.1, 0)
    eye = Limb("Eye", 240, 0.09)
    for s in (-1, 1):
        eye.ell((s * 2.6, 1.25, -4.5), (1.15, 0.85, 1.7), STORM, 0, rot(0, s * -14, s * -14))
    return [("UpperTorso", heart, (160, 108, 255)), ("UpperTorso", knot, (160, 108, 255)),
            ("Head", arc, (176, 128, 255)), ("Head", eye, (255, 206, 72))]
