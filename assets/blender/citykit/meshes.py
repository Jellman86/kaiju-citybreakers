"""Builds the city kit's meshes and writes citykit.glb plus a size manifest.

    blender -b --python meshes.py -- OUT_DIR meshes

Panels: <Sheet>_<bays>x<floors>, a wall with real recessed windows, for close up.
Boxes:  Box_<baysX>x<baysZ>x<floors>, four textured walls in one mesh, for distance.
Front faces -Y here, which is +Z in the game. UVs match tiles.py.
"""

import json
import math
import os
import sys

import bpy

BAY, FLOOR, N, ROW = 8.0, 10.0, 4, 13.0
BAYS, FLOORS = (2, 3, 4, 6), (1, 2, 4)

# Per sheet, per cell: opening (x0, x1, z0, z1), how deep it is set back, boxes
# that stand proud (x0, x1, z0, z1, out), upright fins (half width, out) on the
# bay lines and ledges (z0, z1, out) along each floor.
RELIEF = {
    "Brick": dict(hole=(2, 6, 2.4, 8.2), back=0.7, boxes=[(1.55, 6.45, 1.85, 2.4, 0.45), (1.65, 6.35, 8.2, 9.1, 0.25)]),
    "Office": dict(hole=(0.45, 7.55, 3.6, 9.0), back=0.9, ledges=[(9.0, 9.45, 0.7), (3.2, 3.6, 0.4)]),
    "Glass": dict(fins=(0.34, 0.6), ledges=[(2.3, 2.65, 0.25)], back=0.05),
    "Deco": dict(hole=(1.35, 6.65, 0, 10), back=1.1, fins=(0.55, 0.55)),
    "Stucco": dict(hole=(2.2, 5.8, 0.9, 8.2), back=0.6, boxes=[(1.6, 6.4, 8.7, 9.15, 0.45)]),
    "Balcony": dict(sheet="Stucco", hole=(2.2, 5.8, 0.9, 8.2), back=0.6, balcony=3.4),
    "Brutal": dict(hole=(1.3, 6.7, 2.6, 8.0), back=1.6, fins=(0.45, 0.9)),
    "Factory": dict(hole=(1.3, 6.7, 1.9, 8.5), back=0.6, fins=(0.8, 0.5), boxes=[(1.0, 7.0, 1.4, 1.9, 0.35)]),
    "Siding": dict(hole=(2.5, 5.5, 2.6, 7.4), back=0.35, boxes=[(1.85, 6.15, 2.0, 2.3, 0.4)]),
}
STREET = {
    # Row: opening per bay, set back, extra boxes (awnings, canopies, steps).
    0: dict(hole=(0.6, 7.4, 0, 8.9), back=1.0, awning=(0.4, 7.6, 7.4, 8.9, 3.2), boxes=[(0.5, 7.5, 9.0, 11.6, 0.4)]),
    1: dict(hole=(0.9, 7.1, 0, 10.4), back=1.2, ledges=[(10.4, 10.9, 0.5)]),
    2: dict(hole=(0.9, 7.1, 0, 9.6), back=0.8, boxes=[(0.3, 7.7, 9.6, 10.4, 0.6)]),
    3: dict(back=0.05, ledges=[(12.0, 12.6, 0.4)], boxes=[(1.2, 6.8, 9.0, 9.7, 0.7)]),
}
SWATCH = {  # one small texture colours every rooftop prop
    "steel": "aab1b6", "dark": "3b4045", "wood": "8a6040", "roof": "57493f", "white": "e8e6e0", "brick": "8c5442",
    "stone": "a39d92", "solar": "1f3354", "red": "c8463c", "amber": "e0a23a", "green": "4f7a5c", "blue": "3f6f94",
    "glass": "3d5f6e", "rust": "8b5a3c", "mid": "7d858b", "cream": "d9cdb4",
}
NAMES = list(SWATCH)


class Mesh:
    def __init__(self, name):
        self.name, self.v, self.f, self.uv = name, [], [], []

    def quad(self, points, uvs):
        n = len(self.v)
        self.v += points
        self.f.append(tuple(range(n, n + len(points))))
        self.uv += uvs

    def done(self):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(self.v, [], self.f)
        layer = me.uv_layers.new(name="UVMap")
        for i, uv in enumerate(self.uv):
            layer.data[i].uv = uv
        me.validate()
        me.update()
        obj = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(obj)
        return obj


class Wall(Mesh):
    """A panel seen from -Y, with UVs projected straight on and sides borrowed from the face."""

    def __init__(self, name, height, shift=(0, 0), row=0):
        super().__init__(name)
        self.vscale, self.shift, self.row = height, shift, row

    def at(self, x, z):
        return ((x / BAY + self.shift[0]) / N, (z + self.shift[1] * FLOOR + self.row * ROW) / self.vscale)

    def face(self, x0, x1, z0, z1, y, uv=None):
        a0, a1, c0, c1 = uv or (x0, x1, z0, z1)
        self.quad([(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)],
                  [self.at(a0, c0), self.at(a1, c0), self.at(a1, c1), self.at(a0, c1)])

    def side(self, x, z0, z1, y0, y1, facing, uvx):
        """An upright strip from depth y0 (near) to y1, looking along +x or -x."""
        u0, u1 = uvx
        pts = [(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)]
        uvs = [self.at(u0, z0), self.at(u1, z0), self.at(u1, z1), self.at(u0, z1)]
        if facing < 0:
            pts.reverse(), uvs.reverse()
        self.quad(pts, uvs)

    def shelf(self, x0, x1, z, y0, y1, up, uvz):
        v0, v1 = uvz
        pts = [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)]
        uvs = [self.at(x0, v0), self.at(x1, v0), self.at(x1, v1), self.at(x0, v1)]
        if not up:
            pts.reverse(), uvs.reverse()
        self.quad(pts, uvs)

    def block(self, x0, x1, z0, z1, out, uv=None, ends=(True, True), caps=(True, True), base=0.0, mitre=(False, False)):
        """A box standing proud. Mitred ends run on to meet the next wall round the corner."""
        a0, a1, c0, c1 = uv or (x0, x1, z0, z1)
        l, k = (out if mitre[0] else 0), (out if mitre[1] else 0)
        if l or k:
            self.quad([(x0 - l, -out, z0), (x1 + k, -out, z0), (x1 + k, -out, z1), (x0 - l, -out, z1)],
                      [self.at(x0, z0), self.at(x1, z0), self.at(x1, z1), self.at(x0, z1)])
        else:
            self.face(x0, x1, z0, z1, -out, uv)
        e = min(0.3, (a1 - a0) * 0.4)
        if uv:
            def strip(x, facing, u):
                p = [(x, -out, z0), (x, -base, z0), (x, -base, z1), (x, -out, z1)]
                q = [self.at(u[0], c0), self.at(u[1], c0), self.at(u[1], c1), self.at(u[0], c1)]
                if facing < 0:
                    p.reverse(), q.reverse()
                self.quad(p, q)
            if ends[0]:
                strip(x0, -1, (a0 + e, a0))
            if ends[1]:
                strip(x1, 1, (a1 - e, a1))
            for z, up, on in ((z0, False, caps[0]), (z1, True, caps[1])):
                if on:
                    p = [(x0, -out, z), (x1, -out, z), (x1, -base, z), (x0, -base, z)]
                    q = [self.at(a0, c0), self.at(a1, c0), self.at(a1, c0 + e), self.at(a0, c0 + e)]
                    if not up:
                        p.reverse(), q.reverse()
                    self.quad(p, q)
            return
        if ends[0]:
            self.side(x0, z0, z1, -out, -base, -1, (x0 + e, x0))
        if ends[1]:
            self.side(x1, z0, z1, -out, -base, 1, (x1 - e, x1))
        g = min(0.3, (z1 - z0) * 0.5)
        for z, up, on, v in ((z0, False, caps[0], (z0 + g, z0)), (z1, True, caps[1], (z1 - g, z1))):
            if on:
                p = [(x0 - l, -out, z), (x1 + k, -out, z), (x1, -base, z), (x0, -base, z)]
                q = [self.at(x0, v[0]), self.at(x1, v[0]), self.at(x1, v[1]), self.at(x0, v[1])]
                if not up:
                    p.reverse(), q.reverse()
                self.quad(p, q)


def wall(name, spec, bays, floors, storey, vscale, row=0):
    shift = {2: (1, 2), 3: (0, 0), 4: (0, 0), 6: (3, 0), 1: (0, 0)}[bays]
    m = Wall(name, vscale, (shift[0], shift[1] if row == 0 and vscale == N * FLOOR else 0), row)
    width = bays * BAY
    back = spec["back"]
    hole = spec.get("hole")
    fins, ledges = spec.get("fins"), spec.get("ledges", [])
    if not hole:
        m.face(0, width, 0, floors * storey, 0)
    for f in range(floors):
        z = f * storey
        for b in range(bays):
            x = b * BAY
            if hole:
                x0, x1, z0, z1 = x + hole[0], x + hole[1], z + hole[2], z + hole[3]
                m.face(x, x0, z, z + storey, 0)
                m.face(x1, x + BAY, z, z + storey, 0)
                if hole[2] > 0:
                    m.face(x0, x1, z, z0, 0)
                    m.shelf(x0, x1, z0, 0, back, True, (z0 - 0.3, z0))
                if hole[3] < storey:
                    m.face(x0, x1, z1, z + storey, 0)
                    m.shelf(x0, x1, z1, 0, back, False, (z1 + 0.3, z1))
                m.face(x0, x1, z0, z1, back)
                m.side(x0, z0, z1, 0, back, 1, (x0 - 0.35, x0))
                m.side(x1, z0, z1, 0, back, -1, (x1 + 0.35, x1))
            for a, c, d, e, out in spec.get("boxes", []):
                m.block(x + a, x + c, z + d, z + e, out)
            if "awning" in spec:
                a, c, d, e, out = spec["awning"]
                a, c, d, e = x + a, x + c, z + d, z + e
                uv = [m.at(a, d), m.at(c, d), m.at(c, e), m.at(a, e)]
                m.quad([(a, -out, d), (c, -out, d), (c, 0, e + 0.6), (a, 0, e + 0.6)], uv)
                m.quad([(a, 0, e + 0.4), (c, 0, e + 0.4), (c, -out, d - 0.05), (a, -out, d - 0.05)], [uv[3], uv[2], uv[1], uv[0]])
                m.quad([(a, -out, d - 0.7), (c, -out, d - 0.7), (c, -out, d), (a, -out, d)],
                       [m.at(a, d), m.at(c, d), m.at(c, d + 0.6), m.at(a, d + 0.6)])
        if "balcony" in spec:
            out, trim = spec["balcony"], (1.86, 2.14)
            for b in range(bays):
                x = b * BAY
                t = (x + trim[0], x + trim[1], 1.2 + z, 7.8 + z)
                m.block(x + 0.35, x + BAY - 0.35, z - 0.05 if f else z + 0.05, z + 0.55, out, uv=(t[0], t[1], z + 3, z + 3.6))
                m.block(x + 0.35, x + BAY - 0.35, z + 2.5, z + 2.85, out, uv=(t[0], t[1], z + 3, z + 3.35), base=out - 0.35)
                for i in range(9):  # balusters
                    p = x + 0.35 + i * (BAY - 0.7 - 0.3) / 8
                    m.face(p, p + 0.3, z + 0.55, z + 2.5, -out + 0.15, (t[0], t[1], z + 3, z + 5))
                for a in (x + 0.35, x + BAY - 0.6):  # solid ends
                    m.block(a, a + 0.25, z + 0.55, z + 2.85, out - 0.35, uv=(t[0], t[1], z + 3, z + 5.3), caps=(False, True))
        for z0, z1, out in ledges:
            m.block(0, width, z + z0, z + z1, out, ends=(False, False), mitre=(True, True))
    if fins:
        r, out = fins
        for b in range(bays + 1):
            x = b * BAY
            m.block(max(0, x - r), min(width, x + r), 0, floors * storey, out, ends=(b > 0, b < bays), mitre=(b == 0, b == bays))
    return m


def box(bx, bz, floors, name=None, storey=FLOOR, vscale=N * FLOOR, row=0):
    m = Wall(name or f"Box_{bx}x{bz}x{floors}", vscale, (0, 0), row)
    w, d, h = bx * BAY, bz * BAY, floors * storey
    corners = [(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)]
    for i in range(4):
        (ax, ay), (cx, cy) = corners[i], corners[(i + 1) % 4]
        n = (bx, bz, bx, bz)[i]
        m.shift = (i, 0)
        m.quad([(ax, ay, 0), (cx, cy, 0), (cx, cy, h), (ax, ay, h)],
               [m.at(0, 0), m.at(n * BAY, 0), m.at(n * BAY, h), m.at(0, h)])
    m.quad([(-w / 2, -d / 2, h), (w / 2, -d / 2, h), (w / 2, d / 2, h), (-w / 2, d / 2, h)], [m.at(0.02, 0.05), m.at(0.1, 0.05), m.at(0.1, 0.1), m.at(0.02, 0.1)])
    return m


class Prop(Mesh):
    """Coloured from the swatch: each face takes one cell, darker towards the ground."""

    def color(self, name, z0=0.0, z1=1.0):
        i = NAMES.index(name)
        cx, cy = (i % 4 + 0.5) / 4, 1 - (i // 4 + 0.5) / 4
        return lambda t: (cx, cy + (t - 0.5) * 0.17)

    def box(self, x0, x1, y0, y1, z0, z1, color, bottom=False):
        c = self.color(color)
        lo, hi = c(0.12), c(0.9)
        v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
        for q in ((0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
            self.quad([v[i] for i in q], [lo, lo, hi, hi])
        self.quad([v[i] for i in (4, 5, 6, 7)], [c(0.98)] * 4)
        if bottom:
            self.quad([v[i] for i in (3, 2, 1, 0)], [c(0.02)] * 4)

    def tube(self, x, y, z0, z1, r0, r1, color, sides=12, cap=True, axis="z"):
        c = self.color(color)

        def p(a, r, z):
            u, v = math.cos(a) * r, math.sin(a) * r
            return {"z": (x + u, y + v, z), "x": (z, x + u, y + v), "y": (x + v, z, y + u)}[axis]

        for i in range(sides):
            a, b = 2 * math.pi * i / sides, 2 * math.pi * (i + 1) / sides
            ta, tb = (0.55 + 0.3 * math.cos(a - 0.9)), (0.55 + 0.3 * math.cos(b - 0.9))
            if r1 > 0.001:
                self.quad([p(a, r0, z0), p(b, r0, z0), p(b, r1, z1), p(a, r1, z1)], [c(ta), c(tb), c(tb), c(ta)])
            else:
                self.quad([p(a, r0, z0), p(b, r0, z0), p(a, 0, z1)], [c(ta), c(tb), c(0.95)])
        if cap and r1 > 0.001:
            self.quad([p(2 * math.pi * i / sides, r1, z1) for i in range(sides)], [c(0.95)] * sides)


def ring(name, profile, dentils=0):
    """A 40 x 40 frame swept round the top of a wall: (out, z) pairs, outside first."""
    m, half = Mesh(name), 20.0
    for i in range(4):
        a = math.pi / 2 * i
        cos, sin = round(math.cos(a)), round(math.sin(a))

        def put(x, y, z):
            return (x * cos - y * sin, x * sin + y * cos, z)

        run = 0.0
        for (o0, z0), (o1, z1) in zip(profile, profile[1:]):
            step = math.hypot(o1 - o0, z1 - z0)
            h0, h1 = half + o0, half + o1
            m.quad([put(-h0, -h0, z0), put(h0, -h0, z0), put(h1, -h1, z1), put(-h1, -h1, z1)],
                   [(-h0 / 16, run / 16), (h0 / 16, run / 16), (h1 / 16, (run + step) / 16), (-h1 / 16, (run + step) / 16)])
            run += step
        for k in range(dentils):
            x = -half + (k + 0.5) * 2 * half / dentils
            w, y0, y1, z0, z1 = 0.6, -(half + 1.15), -half, 0.5, 2.2
            for q, n in ((((x - w, y0, z0), (x + w, y0, z0), (x + w, y0, z1), (x - w, y0, z1)), 0),
                         (((x - w, y1, z0), (x - w, y0, z0), (x - w, y0, z1), (x - w, y1, z1)), 1),
                         (((x + w, y0, z0), (x + w, y1, z0), (x + w, y1, z1), (x + w, y0, z1)), 1),
                         (((x - w, y1, z0), (x + w, y1, z0), (x + w, y0, z0), (x - w, y0, z0)), 1)):
                m.quad([put(*c) for c in q], [(0, 0), (0.08, 0), (0.08, 0.1), (0, 0.1)])
    return m


def deck():
    m = Mesh("Deck")
    m.quad([(-20, -20, 0), (20, -20, 0), (20, 20, 0), (-20, 20, 0)], [(0, 0), (1.25, 0), (1.25, 1.25), (0, 1.25)])
    for a, b in (((-20, -20), (20, -20)), ((20, -20), (20, 20)), ((20, 20), (-20, 20)), ((-20, 20), (-20, -20))):
        m.quad([(*a, -0.4), (*b, -0.4), (*b, 0), (*a, 0)], [(0, 0), (1, 0), (1, 0.02), (0, 0.02)])
    return m


def house(gabled):
    """Walls, 24 wide by 16 deep by 10, with clapboard gables if the roof needs them."""
    m = Wall("HouseGable" if gabled else "HouseHip", N * FLOOR)
    w, d, h = 24.0, 16.0, 10.0
    spots = [((-w / 2, -d / 2), (w / 2, -d / 2), 3), ((w / 2, -d / 2), (w / 2, d / 2), 2),
             ((w / 2, d / 2), (-w / 2, d / 2), 3), ((-w / 2, d / 2), (-w / 2, -d / 2), 2)]
    for i, (a, c, n) in enumerate(spots):
        m.shift = (i, i % 2)
        m.quad([(*a, 0), (*c, 0), (*c, h), (*a, h)], [m.at(0, 0), m.at(n * BAY, 0), m.at(n * BAY, h), m.at(0, h)])
        if gabled and n == 2:
            # Boards run level, so a narrow strip of plain wall covers a whole gable.
            m.quad([(*a, h), (*c, h), (a[0], 0, h + 7)], [m.at(0.02, 0), m.at(0.5, 0), m.at(0.26, 7)])
    return m


def house_roof(gabled):
    m = Mesh("RoofGable" if gabled else "RoofHip")
    w, d, rise, eave = 13.2, 9.4, 8.0, 0.8
    ridge = w if gabled else w - d
    slope = math.hypot(d, rise)

    def tile(points):
        m.quad(points, [(p[0] / 16, abs(abs(p[1]) - d) / d * slope / 16) for p in points])

    for s in (1, -1):
        tile([(-w * s, -d * s, 0), (w * s, -d * s, 0), (ridge * s, 0, rise), (-ridge * s, 0, rise)])
        m.quad([(-w * s, -d * s, -eave), (w * s, -d * s, -eave), (w * s, -d * s, 0), (-w * s, -d * s, 0)], [(0, 0), (1.6, 0), (1.6, 0.05), (0, 0.05)])
        if gabled:
            x = w * s
            m.quad([(x, -d * s, -eave), (x, 0, rise - eave), (x, 0, rise), (x, -d * s, 0)], [(0, 0), (0.7, 0), (0.7, 0.05), (0, 0.05)])
            m.quad([(x, 0, rise - eave), (x, d * s, -eave), (x, d * s, 0), (x, 0, rise)], [(0, 0), (0.7, 0), (0.7, 0.05), (0, 0.05)])
            m.quad([(-w * s, d * s * 1, -eave)[:0] or (-w * s, 0, rise - eave), (w * s, 0, rise - eave), (w * s, -d * s, -eave), (-w * s, -d * s, -eave)],
                   [(0, 0), (1.6, 0), (1.6, 0.7), (0, 0.7)])
        else:
            x = w * s
            m.quad([(x, -d * s, 0), (x, d * s, 0), (ridge * s, 0, rise)], [(-d / 16, 0), (d / 16, 0), (0, slope / 16)])
            m.quad([(x, -d * s, -eave), (x, d * s, -eave), (x, d * s, 0), (x, -d * s, 0)], [(0, 0), (1, 0), (1, 0.05), (0, 0.05)])
    if not gabled:
        m.quad([(-w, d, -eave), (w, d, -eave), (w, -d, -eave), (-w, -d, -eave)], [(0, 0), (1.6, 0), (1.6, 1), (0, 1)])
    return m


def props():
    out = []

    def start(name):
        p = Prop(name)
        out.append(p)
        return p

    p = start("Hvac")
    p.box(-3, 3, -2, 2, 0.4, 3.4, "steel")
    p.box(-3.1, 3.1, -2.1, 2.1, 0, 0.5, "dark")
    for x in (-1.5, 1.5):
        p.tube(x, 0, 3.4, 3.9, 1.25, 1.25, "mid", 12)
        p.tube(x, 0, 3.9, 3.95, 1.0, 1.0, "dark", 12)
    for i in range(5):
        p.box(-2.6, 2.6, -2.12, -2.0, 0.9 + i * 0.45, 1.15 + i * 0.45, "dark")
    p = start("HvacRow")
    for k in range(3):
        x = -7 + k * 7
        p.box(x - 2.4, x + 2.4, -2.6, 2.6, 0.6, 4.2, "steel")
        p.tube(x, 0, 4.2, 4.9, 1.9, 1.9, "mid", 14)
        p.tube(x, 0, 4.9, 4.95, 1.6, 1.6, "dark", 14)
        p.box(x - 1.9, x + 1.9, -2.72, -2.6, 1.0, 3.6, "dark")
    p.box(-10, 10, 2.8, 4.6, 0.8, 2.6, "mid")
    p.box(-10.2, -8.4, -4.5, 4.6, 0.8, 2.6, "mid")
    for x in (-8, 0, 8):
        p.box(x - 0.2, x + 0.2, 3.0, 4.4, 0, 0.8, "dark")
    p = start("WaterTower")
    for x in (-2.6, 2.6):
        for y in (-2.6, 2.6):
            p.box(x - 0.3, x + 0.3, y - 0.3, y + 0.3, 0, 6.5, "rust")
    p.box(-3.4, 3.4, -3.4, 3.4, 6.2, 6.8, "dark", True)
    p.tube(0, 0, 6.8, 13.4, 3.7, 3.6, "wood", 16, False)
    for z in (7.6, 9.6, 11.6, 12.9):
        p.tube(0, 0, z, z + 0.25, 3.82, 3.82, "dark", 16)
    p.tube(0, 0, 13.4, 16.4, 4.1, 0.0, "roof", 16)
    p.box(3.7, 3.9, -0.6, 0.6, 0, 13.0, "steel")
    p = start("StairHead")
    p.box(-4, 4, -3.2, 3.2, 0, 7, "cream")
    p.box(-4.4, 4.4, -3.6, 3.6, 7, 7.6, "stone")
    p.box(-1.4, 1.4, -3.4, -3.2, 0, 5.4, "blue")
    p.box(-0.5, 0.5, -3.7, -3.2, 5.9, 6.4, "amber")
    p.box(1.6, 3.4, -1.4, 1.4, 7.6, 9.4, "steel")
    p = start("Skylight")
    p.box(-5, 5, -2.5, 2.5, 0, 1, "white")
    for s in (-1, 1):
        for i in range(5):
            x = -4.8 + i * 1.95
            c = p.color("glass")
            q = [(x, s * 2.4, 1), (x + 1.7, s * 2.4, 1), (x + 1.7, 0, 3), (x, 0, 3)]
            p.quad(q if s < 0 else q[::-1], [c(0.3), c(0.3), c(0.95), c(0.95)])
    for x in (-5, 4.8):
        c = p.color("white")
        for flip in (1, -1):
            p.quad([(x, -2.4, 1), (x, 2.4, 1), (x, 0, 3)][::flip], [c(0.6)] * 3)
    p = start("Solar")
    for r in range(3):
        y = -4.4 + r * 4.4
        c = p.color("solar")
        for i in range(4):
            x = -7 + i * 3.55
            p.quad([(x, y - 1.4, 0.6), (x + 3.3, y - 1.4, 0.6), (x + 3.3, y + 1.2, 2.5), (x, y + 1.2, 2.5)], [c(0.35), c(0.45), c(0.98), c(0.8)])
        c = p.color("dark")
        p.quad([(7.1, y + 1.2, 2.5), (7.1, y - 1.4, 0.6), (-7, y - 1.4, 0.6), (-7, y + 1.2, 2.5)][::1], [c(0.2)] * 4)
        p.box(-7, 7.1, y + 1.0, y + 1.2, 0, 2.4, "steel")
    p = start("Vents")
    for x, y, r, h in ((-2.5, 0, 0.7, 3.2), (0, 1.2, 0.5, 2.4), (2.2, -0.6, 0.9, 2.8)):
        p.tube(x, y, 0, h, r, r, "steel", 10)
        p.tube(x, y, h, h + 0.7, r * 1.7, r * 0.4, "mid", 10)
    p.box(-3.6, 3.6, -1.9, 2.2, 0, 0.35, "dark")
    p = start("Mast")
    p.tube(0, 0, 0, 9, 1.0, 0.7, "steel", 8)
    p.tube(0, 0, 9, 22, 0.5, 0.3, "white", 8)
    p.tube(0, 0, 22, 32, 0.25, 0.1, "red", 6)
    for z, s in ((6, 2.4), (10, 1.9), (14, 1.4)):
        p.box(-s, s, -0.12, 0.12, z, z + 0.25, "mid", True)
        p.box(-0.12, 0.12, -s, s, z + 0.5, z + 0.75, "mid", True)
    p.tube(0, 0, 21.4, 22.2, 0.8, 0.8, "red", 8)
    p = start("Dish")
    p.tube(0, 0, 0, 2.4, 0.5, 0.4, "mid", 8)
    c = p.color("white")
    rings = [(0.0, 0.0), (1.6, 0.35), (2.8, 1.1), (3.4, 1.8)]
    tilt = math.radians(50)

    def bowl(a, r, h):
        x, y, z = math.cos(a) * r, math.sin(a) * r, h
        return (x, y * math.cos(tilt) - z * math.sin(tilt), 3.2 + y * math.sin(tilt) + z * math.cos(tilt))

    for (r0, h0), (r1, h1) in zip(rings, rings[1:]):
        for i in range(14):
            a, b = 2 * math.pi * i / 14, 2 * math.pi * (i + 1) / 14
            q = [bowl(a, r0, h0), bowl(b, r0, h0), bowl(b, r1, h1), bowl(a, r1, h1)]
            if r0 == 0:
                q = q[1:]
            shade = [c(0.5 + 0.4 * math.sin(a))] * len(q)
            p.quad(q, shade)
            p.quad(q[::-1], [c(0.3)] * len(q))
    p = start("Billboard")
    p.box(-14, 14, -0.5, 0.5, 5, 17, "dark", True)
    for x in (-10, 0, 10):
        p.box(x - 0.3, x + 0.3, 0.5, 1.1, 0, 14, "steel")
        p.box(x - 0.2, x + 0.2, 1.1, 5.5, 0, 0.4, "steel")
        p.box(x - 0.15, x + 0.15, -3.0, -0.4, 4.4, 4.7, "steel", True)
        p.box(x - 0.8, x + 0.8, -3.4, -2.8, 4.2, 4.7, "mid", True)
    p.box(-14, 14, -2.2, -0.5, 4.2, 4.4, "mid", True)
    p = start("Porch")
    p.box(-5, 5, -5, 0, 0, 1, "stone")
    p.box(-2.4, 2.4, -6.4, -5, 0, 0.5, "stone")
    for x in (-4.4, 4.4):
        p.box(x - 0.35, x + 0.35, -4.7, -4.0, 1, 8.2, "white")
        p.box(x - 0.55, x + 0.55, -4.9, -3.8, 1, 1.5, "white")
    p.box(-5, 5, -5, 0, 8.2, 9.0, "white", True)
    c = p.color("roof")
    p.quad([(-5.6, -5.7, 8.9), (5.6, -5.7, 8.9), (5.6, 0, 11.4), (-5.6, 0, 11.4)], [c(0.3), c(0.3), c(0.95), c(0.95)])
    p.box(-1.9, 1.9, -0.4, 0, 1, 8.0, "white")
    p.box(-1.45, 1.45, -0.55, -0.4, 1, 7.5, "red")
    p.box(-1.0, 1.0, -0.62, -0.55, 4.8, 6.9, "glass")
    p.box(0.85, 1.1, -0.8, -0.55, 3.7, 4.0, "amber")
    for x0, x1 in ((-4.2, -2.6), (2.6, 4.2)):
        p.box(x0, x1, -4.6, -4.3, 3.6, 3.9, "white", True)
        for i in range(4):
            a = x0 + 0.1 + i * 0.42
            p.box(a, a + 0.16, -4.52, -4.38, 1, 3.6, "white")
    p = start("Chimney")
    p.box(-1.4, 1.4, -1.4, 1.4, 0, 8, "brick")
    p.box(-1.75, 1.75, -1.75, 1.75, 7.2, 8, "stone")
    for x in (-0.65, 0.65):
        p.tube(x, 0, 8, 9.4, 0.45, 0.4, "rust", 8)
    p = start("FireEscape")
    # Four storeys of landings and stairs, hung on the wall plane at y = 0.
    for f in range(4):
        z = f * 10 + 1.4
        p.box(-5, 5, -3.4, 0, z, z + 0.25, "dark", True)
        for x in (-5, 5):
            p.box(x - 0.1, x + 0.1, -3.4, 0, z + 2.6, z + 2.8, "dark", True)
        p.box(-5, 5, -3.45, -3.3, z + 2.6, z + 2.8, "dark", True)
        for i in range(11):
            p.box(-5 + i - 0.06, -5 + i + 0.06, -3.42, -3.32, z, z + 2.7, "dark")
        if f < 3:
            s = 1 if f % 2 else -1
            c = p.color("dark")
            for y0, y1 in ((-2.8, -2.6), (-1.5, -1.3)):
                q = [(-4 * s, y0, z + 0.2), (3.6 * s, y0, z + 10), (3.6 * s, y0, z + 10.5), (-4 * s, y0, z + 0.8)]
                p.quad(q, [c(0.5)] * 4)
                p.quad(q[::-1], [c(0.5)] * 4)
            for i in range(10):
                x = (-4 + i * 0.8) * s
                p.box(x - 0.4, x + 0.4, -2.7, -1.4, z + 0.6 + i, z + 0.72 + i, "mid", True)
    return out


def swatch(path):
    import numpy as np
    size = 128
    data = np.ones((size, size, 4), np.float32)
    for i, name in enumerate(NAMES):
        rgb = [int(SWATCH[name][k : k + 2], 16) / 255 for k in (0, 2, 4)]
        x, y = (i % 4) * size // 4, size - (i // 4 + 1) * size // 4
        for r in range(size // 4):
            f = 0.72 + 0.4 * r / (size / 4)
            data[y + r, x : x + size // 4, :3] = np.clip(np.array(rgb) * f, 0, 1)
    image = bpy.data.images.new("swatch", size, size)
    image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(data.ravel())
    image.filepath_raw, image.file_format = path, "PNG"
    image.save()


def build():
    meshes = []
    for name, spec in RELIEF.items():
        for b in BAYS:
            for f in FLOORS:
                meshes.append(wall(f"{name}_{b}x{f}", spec, b, f, FLOOR, N * FLOOR))
    for row, spec in STREET.items():
        for b in BAYS:
            meshes.append(wall(f"Street{row}_{b}", spec, b, 1, ROW, N * ROW, row))
        meshes.append(box(4, 4, 1, f"StreetBox{row}", ROW, N * ROW, row))
    for i, bx in enumerate(BAYS):
        for bz in BAYS[i:]:
            for f in (*FLOORS, 8):
                meshes.append(box(bx, bz, f))
    meshes.append(ring("RingPlain", [(0, 0), (0.7, 0.3), (0.7, 1.0), (0.45, 1.3), (0.45, 4.0), (0.75, 4.1), (0.75, 4.8), (-1.2, 4.8), (-1.2, 1.6)]))
    meshes.append(ring("RingCornice", [(0, 0), (0.4, 0), (0.4, 2.2), (1.5, 2.4), (1.5, 3.0), (2.1, 3.6), (2.1, 4.3), (0.5, 4.8), (0.5, 6.2), (-0.9, 6.2), (-0.9, 1.6)], 12))
    meshes.append(ring("RingFin", [(0, 0), (0.5, 0), (0.5, 0.8), (0.05, 0.8), (0.05, 6.5), (-0.5, 6.5), (-0.5, 1.6)]))
    meshes.append(deck())
    meshes += [house(True), house(False), house_roof(True), house_roof(False)]
    return meshes + props()


if __name__ == "__main__":
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.read_homefile(use_empty=True)
    manifest = {}
    for mesh in build():
        obj = mesh.done()
        xs, ys, zs = zip(*mesh.v)
        manifest[mesh.name] = dict(
            size=[max(xs) - min(xs), max(zs) - min(zs), max(ys) - min(ys)],
            # Centre of the bounding box in game axes: x, up, towards the viewer.
            center=[(max(xs) + min(xs)) / 2, (max(zs) + min(zs)) / 2, -(max(ys) + min(ys)) / 2],
            tris=sum(len(f) - 2 for f in mesh.f))
    swatch(os.path.join(out, "Swatch_C.png"))
    json.dump(manifest, open(os.path.join(out, "manifest.json"), "w"), indent=0)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, "citykit.glb"), export_format="GLB", export_materials="NONE")
    # Uploads go in groups: the converter fails now and then, and a small file is cheap to resend.
    m = bpy.data.materials.new("Swatch")
    m.use_nodes = True
    m.use_backface_culling = True
    tree = m.node_tree
    tex = tree.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(os.path.join(out, "Swatch_C.png"))
    tree.links.new(tex.outputs[0], next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])
    names = sorted(manifest)
    groups = {"PanelsA": [], "PanelsB": [], "Boxes": [], "Street": [], "Parts": []}
    for name in names:
        family = name.split("_")[0]
        key = ("Boxes" if family == "Box" else "Street" if family.startswith("Street")
               else "Parts" if family not in RELIEF else "PanelsA" if family < "F" else "PanelsB")
        groups[key].append(name)
    for key, members in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for name in members:
            obj = bpy.data.objects[name]
            obj.data.materials.clear()
            obj.data.materials.append(m)
            obj.select_set(True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(out, f"group_{key}.glb"), export_format="GLB", use_selection=True)
        print(key, len(members))
    print("MESHES", len(manifest), "TRIS", sum(m["tris"] for m in manifest.values()))
