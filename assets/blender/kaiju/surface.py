"""What the kaiju are made of: relief finer than the mesh, and paint.

`relief` moves the surface in or out and only reaches the normal map. `paint` returns colour,
roughness and glow for points on the finished surface.
"""
import numpy as np
from sculpt import F, noise, fbm, worley

HIDE, PLATE, UNDER, BONE, CLOUD, MOUTH, STONE, SLAB, BASALT, CRACK, STORM, DARK, SKIN, GLOSS = range(14)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def chisel(p, scale, seed):
    """Rock broken into flat faces, each tilted its own way, with a nick between them."""
    f1, f2, cell, off = worley(p * F(scale), seed)
    tilt = off[:, 0] * (cell - 0.5) + off[:, 1] * (np.modf(cell * 7.3)[0] - 0.5) + off[:, 2] * (np.modf(cell * 13.7)[0] - 0.5)
    return tilt / F(scale), smooth(0.0, 0.09, f2 - f1), cell


def relief(p, mat, pid):
    out = np.zeros(len(p), F)
    def on(m):
        i = np.flatnonzero(mat == m)
        return i, p[i]
    i, q = on(HIDE)
    if len(i):
        f1, f2, _, _ = worley(q * F(1.5), 5)
        out[i] = 0.075 * smooth(0, 0.22, f2 - f1) + 0.05 * fbm(q * F(3.2), 2, 9)
    i, q = on(SKIN)
    if len(i):
        # Drawn tight: long creases that run round the limb, and pores.
        w = q[:, 1] * 2.6 + 2.4 * noise(q * F(0.55), 31) + 0.8 * noise(q * F(1.7), 33)
        out[i] = 0.018 * np.abs(np.sin(w)) ** 0.6 + 0.06 * fbm(q * F(1.3), 2, 35) + 0.022 * noise(q * F(6), 37)
    i, q = on(PLATE)
    if len(i):
        t, nick, _ = chisel(q, 0.8, 21)
        out[i] = 0.16 * t + 0.04 * nick + 0.04 * fbm(q * F(3), 2, 3)
    i, q = on(UNDER)
    if len(i):
        out[i] = 0.05 * np.sin(q[:, 1] * 9 + 2 * noise(q, 3)) + 0.04 * fbm(q * F(3), 2, 8)
    i, q = on(BONE)
    if len(i):
        out[i] = 0.06 * fbm(q * F(2.4), 3, 12) + 0.03 * noise(q * F(7), 2)
    i, q = on(CLOUD)
    if len(i):
        a = 1 - worley(q * F(0.62), 40)[0]
        b = 1 - worley(q * F(1.5), 44)[0]
        out[i] = 0.55 * a + 0.2 * b
    i, q = on(STONE)
    if len(i):
        t, nick, _ = chisel(q, 0.42, 61)
        t2, nick2, _ = chisel(q, 1.1, 64)
        out[i] = 0.75 * t + 0.1 * nick + 0.35 * t2 + 0.04 * nick2 + 0.06 * fbm(q * F(4), 2, 6)
    i, q = on(SLAB)
    if len(i):
        y = q[:, 1] * 1.25 + 0.8 * noise(q * F(0.5), 71)
        layer = np.modf(y + 50)[0]
        t, nick, _ = chisel(q, 0.7, 73)
        out[i] = 0.09 * smooth(0, 0.12, layer) * smooth(1, 0.85, layer) + 0.3 * t + 0.04 * nick + 0.05 * fbm(q * F(5), 2, 7)
    i, q = on(BASALT)
    if len(i):
        s = np.modf(q[:, 1] * 0.55 + pid[i] * 0.37 + 50)[0]
        t, nick, _ = chisel(q, 1.0, 81)
        out[i] = 0.09 * smooth(0, 0.05, s) + 0.22 * t + 0.05 * fbm(q * F(5), 2, 7)
    return out


def mix(a, b, t):
    return a + (b - a) * t[:, None]


def srgb(*c):
    return np.array(c, F) / 255


def paint(p, n, lie, mat, pid, edge, ao, theme):
    """`lie` is how level the surface is under its relief; `edge` is above zero on corners that stick out; `ao` is 1 in the open."""
    c = np.zeros((len(p), 3), F); rough = np.full(len(p), 0.85, F); glow = np.zeros((len(p), 3), F)
    big, fine = fbm(p * F(0.28), 3, 101), fbm(p * F(1.9), 3, 107)
    up = n[:, 1]
    tint = np.modf(pid * 0.618)[0].astype(F)
    for m in np.unique(mat):
        i = np.flatnonzero(mat == m)
        base, dark, light = (srgb(*x) for x in theme[int(m)])
        v = np.clip(0.55 * big[i] + 0.45 * fine[i] + (tint[i] - 0.5) * 0.25, 0, 1)
        col = mix(np.broadcast_to(dark, (len(i), 3)), base, smooth(0.28, 0.6, v))
        col = mix(col, light, 0.45 * smooth(0.55, 0.85, v))
        # Light from above, painted in, as the rest of the game's props have it.
        col = mix(col, light, 0.22 * smooth(0.2, 1, up[i]))
        col = mix(col, dark * F(0.8), 0.35 * smooth(0.1, -0.9, up[i]))
        if m in (PLATE, SLAB, STONE, BASALT):
            col = mix(col, light * F(1.06), 0.75 * smooth(0.16, 0.5, edge[i]))
            rough[i] = 0.78 - 0.15 * smooth(0.16, 0.5, edge[i])
        if m == HIDE:
            f1, f2, _, _ = worley(p[i] * F(1.5), 5)
            col = mix(col, dark * F(0.72), 0.55 * (1 - smooth(0, 0.16, f2 - f1)))
            rough[i] = 0.7
        if m == SKIN:
            # Blotched, darker in the creases and where the bones press from inside.
            spots = smooth(0.62, 0.74, fbm(p[i] * F(1.05), 3, 113))
            w = p[i][:, 1] * 2.6 + 2.4 * noise(p[i] * F(0.55), 31) + 0.8 * noise(p[i] * F(1.7), 33)
            col = mix(col, dark, 0.5 * spots); col = mix(col, dark * F(0.8), 0.13 * (1 - smooth(0.0, 0.3, np.abs(np.sin(w)))))
            col = mix(col, light, 0.6 * smooth(0.12, 0.4, edge[i]))
            rough[i] = 0.42
        if m == GLOSS:
            col = mix(np.broadcast_to(dark, (len(i), 3)), light, 0.5 * smooth(0.1, 0.9, up[i]))
            rough[i] = 0.08
        if m == CLOUD:
            col = mix(dark[None] * np.ones((len(i), 1), F), light, smooth(-0.75, 0.75, up[i] + 0.9 * (ao[i] - 0.6)))
            col = mix(col, base, 0.35 * smooth(0.4, 0.8, fine[i]))
            rough[i] = 1.0
        if m == BONE:
            root = smooth(0.35, 0.75, fbm(p[i] * F(0.8), 2, 55))
            col = mix(col, dark, 0.35 * root)
            rough[i] = 0.5
        if m == MOUTH:
            rough[i] = 0.4
        c[i] = col
    if theme.get("moss") is not None:
        rock = np.isin(mat, (STONE, SLAB, BASALT))
        grow = smooth(0.5, 0.8, 0.8 * lie + 0.2 * up + 0.25 * (fine - 0.5)) * smooth(0.44, 0.56, fbm(p * F(0.3), 2, 131) + 0.05 * (p[:, 1] - 4)) * rock
        moss = mix(np.broadcast_to(srgb(*theme["moss"][0]), c.shape), srgb(*theme["moss"][1]), smooth(0.35, 0.7, fbm(p * F(3.5), 2, 137)))
        c = mix(c, moss, grow); rough = rough + (1 - rough) * grow
    if theme.get("veins"):
        # Thin lines of light, only on the materials named, thickest where the noise says so.
        v = theme["veins"]
        q = p * F(v["scale"]) + 0.7 * np.stack([noise(p * F(0.9), s) for s in (3, 5, 7)], 1)
        f1, f2, _, _ = worley(q, 151)
        where = np.isin(mat, v["on"]) * smooth(v["from"], v["from"] + 0.12, fbm(p * F(0.3), 2, 157) + v["near"](p))
        line = (1 - smooth(0.0, v["width"], f2 - f1)) * where
        halo = (1 - smooth(0.0, v["width"] * 5, f2 - f1)) * where
        color = srgb(*v["color"])
        c = mix(c, color * F(0.9), np.clip(line, 0, 1)); c = mix(c, color * F(0.55), 0.3 * halo)
        glow += color * (line + 0.07 * halo)[:, None]
    hot = mat == CRACK
    if hot.any():
        color = srgb(*theme[CRACK][0])
        glow[hot] = color * (0.45 + 0.55 * fine[hot])[:, None]
    lit = mat == STORM
    if lit.any():
        glow[lit] = srgb(*theme[STORM][0])
    floor = theme.get("shade", 0.42)
    shade = floor + (1 - floor) * smooth(0.0, 0.95, ao)
    return c * shade[:, None], rough, np.clip(glow, 0, 1)
