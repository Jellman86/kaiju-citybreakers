"""Renders the city kit's tiling facade sheets.

    blender -b --python tiles.py -- OUT_DIR [sheet ...]

Each sheet is modelled as real geometry (frames, sills, curtains, brick), then
photographed square-on four times: colour with ambient occlusion, normals, and
masks. The wall is left near white where the game tints it; the colour map's
alpha is that tint mask. Everything here is original and generated.
"""

import math
import os
import random
import sys

import bpy
import numpy as np

BAY, FLOOR, N = 8.0, 10.0, 4  # studs per bay and floor; bays and floors per sheet
SIZE = 1024


def srgb(h):
    c = [int(h[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in c)


# ---------------------------------------------------------------- materials
MATS = {}


class Mat:
    def __init__(self, name, color, rough=0.8, tint=0.0, emit=0.0, wear=0.12, grain=0.1,
                 pattern=None, streak=0.0, gradient=None):
        self.__dict__.update(locals())
        MATS[name] = self


def node(tree, kind, **inputs):
    n = tree.nodes.new(kind)
    for key, value in inputs.items():
        n.inputs[int(key[1:]) if key[0] == "i" and key[1:].isdigit() else key].default_value = value
    return n


def math_node(tree, op, a, b):
    n = tree.nodes.new("ShaderNodeMath")
    n.operation = op
    for i, v in enumerate((a, b)):
        if isinstance(v, (int, float)):
            n.inputs[i].default_value = v
        else:
            tree.links.new(v, n.inputs[i])
    return n.outputs[0]


def periodic_noise(tree, width, height, scale, detail=4.0, squash=1.0):
    """Noise that wraps at the edges of the sheet, by walking round a 4D torus."""
    link = tree.links.new
    geo = tree.nodes.new("ShaderNodeNewGeometry")
    sep = tree.nodes.new("ShaderNodeSeparateXYZ")
    link(geo.outputs["Position"], sep.inputs[0])
    u = math_node(tree, "MULTIPLY", sep.outputs["X"], 2 * math.pi / width)
    v = math_node(tree, "MULTIPLY", sep.outputs["Z"], 2 * math.pi / height)
    ru, rv = width / (2 * math.pi), height / (2 * math.pi) * squash
    comb = tree.nodes.new("ShaderNodeCombineXYZ")
    link(math_node(tree, "MULTIPLY", math_node(tree, "COSINE", u, 0), ru), comb.inputs[0])
    link(math_node(tree, "MULTIPLY", math_node(tree, "SINE", u, 0), ru), comb.inputs[1])
    link(math_node(tree, "MULTIPLY", math_node(tree, "COSINE", v, 0), rv), comb.inputs[2])
    n = tree.nodes.new("ShaderNodeTexNoise")
    n.noise_dimensions = "4D"
    link(comb.outputs[0], n.inputs["Vector"])
    link(math_node(tree, "MULTIPLY", math_node(tree, "SINE", v, 0), rv), n.inputs["W"])
    n.inputs["Scale"].default_value = scale
    n.inputs["Detail"].default_value = detail
    return n.outputs["Fac"] if "Fac" in n.outputs else n.outputs[0]


def pattern_nodes(tree, spec):
    """Returns (value multiplier socket, height socket, depth) for a wall pattern."""
    link = tree.links.new
    geo = tree.nodes.new("ShaderNodeNewGeometry")
    sep = tree.nodes.new("ShaderNodeSeparateXYZ")
    link(geo.outputs["Position"], sep.inputs[0])
    if spec in ("brick", "block", "stone"):
        comb = tree.nodes.new("ShaderNodeCombineXYZ")
        link(sep.outputs["X"], comb.inputs[0])
        link(sep.outputs["Z"], comb.inputs[1])
        b = tree.nodes.new("ShaderNodeTexBrick")
        link(comb.outputs[0], b.inputs["Vector"])
        w, h, mortar = {"brick": (1.0, 0.4, 0.045), "block": (2.0, 1.0, 0.05),
                        "stone": (4.0, 2.0, 0.07)}[spec]
        lo = {"brick": 0.62, "block": 0.86, "stone": 0.88}[spec]
        b.inputs["Scale"].default_value = 1.0
        b.inputs["Brick Width"].default_value = w
        b.inputs["Row Height"].default_value = h
        b.inputs["Mortar Size"].default_value = mortar
        b.inputs["Mortar Smooth"].default_value = 0.3
        b.inputs["Color1"].default_value = (lo, lo, lo, 1)
        b.inputs["Color2"].default_value = (1, 1, 1, 1)
        g = {"brick": 0.78, "block": 0.62, "stone": 0.55}[spec]
        b.inputs["Mortar"].default_value = (g, g, g, 1)
        height = math_node(tree, "SUBTRACT", 1.0, b.outputs["Fac"])
        return b.outputs["Color"], height, 0.12
    if spec in ("clap", "corrugated", "board", "roll"):
        axis, period, depth, dark = {
            "clap": ("Z", 1.0, 0.25, 0.72), "corrugated": ("X", 0.8, 0.3, 0.75),
            "board": ("Z", 1.25, 0.06, 0.88), "roll": ("Z", 0.625, 0.2, 0.7)}[spec]
        saw = math_node(tree, "FRACT", math_node(tree, "DIVIDE", sep.outputs[axis], period), 0)
        if spec == "corrugated":
            height = math_node(tree, "SINE", math_node(tree, "MULTIPLY", saw, 2 * math.pi), 0)
            height = math_node(tree, "ADD", math_node(tree, "MULTIPLY", height, 0.5), 0.5)
        else:
            height = math_node(tree, "SUBTRACT", 1.0, math_node(tree, "POWER", saw, 6.0 if spec != "clap" else 1.0))
        value = math_node(tree, "ADD", math_node(tree, "MULTIPLY",
                          math_node(tree, "MINIMUM", math_node(tree, "MULTIPLY", height, 3.0), 1.0), 1 - dark), dark)
        return value, height, depth
    raise ValueError(spec)


def build(spec, mode, width, height):
    m = bpy.data.materials.new(f"{spec.name}:{mode}")
    m.use_nodes = True
    tree = m.node_tree
    tree.nodes.clear()
    link = tree.links.new
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    emission = tree.nodes.new("ShaderNodeEmission")
    link(emission.outputs[0], out.inputs[0])
    if mode == "mask":
        emission.inputs[0].default_value = (spec.tint, spec.emit, spec.rough, 1)
        return m
    pattern = pattern_nodes(tree, spec.pattern) if spec.pattern else None
    fine = periodic_noise(tree, width, height, 1.6, 6.0)
    if mode == "normal":
        level = math_node(tree, "MULTIPLY", fine, spec.grain)
        if pattern:
            level = math_node(tree, "ADD", level, math_node(tree, "MULTIPLY", pattern[1], pattern[2]))
        # Rounded edges, so frames and ledges catch the light.
        bevel = tree.nodes.new("ShaderNodeBevel")
        bevel.samples = 3
        bevel.inputs["Radius"].default_value = 0.11
        bump = tree.nodes.new("ShaderNodeBump")
        link(bevel.outputs[0], bump.inputs["Normal"])
        bump.inputs["Strength"].default_value = 1.0
        bump.inputs["Distance"].default_value = 1.0
        link(level, bump.inputs["Height"])
        surface = bump.outputs[0]
        if spec.gradient:
            # No two panes of glass sit quite flat, which is what breaks up a reflection.
            island = tree.nodes.new("ShaderNodeNewGeometry").outputs["Random Per Island"]
            lean = tree.nodes.new("ShaderNodeCombineXYZ")
            for axis, k in ((0, 7.31), (2, 13.7)):
                f = math_node(tree, "FRACT", math_node(tree, "MULTIPLY", island, k), 0)
                link(math_node(tree, "MULTIPLY", math_node(tree, "SUBTRACT", f, 0.5), 0.11), lean.inputs[axis])
            add = tree.nodes.new("ShaderNodeVectorMath")
            link(surface, add.inputs[0])
            link(lean.outputs[0], add.inputs[1])
            unit = tree.nodes.new("ShaderNodeVectorMath")
            unit.operation = "NORMALIZE"
            link(add.outputs[0], unit.inputs[0])
            surface = unit.outputs[0]
        sep = tree.nodes.new("ShaderNodeSeparateXYZ")
        link(surface, sep.inputs[0])
        comb = tree.nodes.new("ShaderNodeCombineXYZ")
        for i, (axis, sign) in enumerate((("X", 0.5), ("Z", 0.5), ("Y", -0.5))):
            link(math_node(tree, "ADD", math_node(tree, "MULTIPLY", sep.outputs[axis], sign), 0.5), comb.inputs[i])
        link(comb.outputs[0], emission.inputs[0])
        return m
    # Colour: base x pattern x wear x streaks x occlusion.
    broad = periodic_noise(tree, width, height, 0.16, 5.0)
    wear = math_node(tree, "ADD", math_node(tree, "MULTIPLY", math_node(tree, "SUBTRACT", broad, 0.5), spec.wear * 4), 1.0)
    speck = math_node(tree, "ADD", math_node(tree, "MULTIPLY", math_node(tree, "SUBTRACT", fine, 0.5), spec.wear * 1.6), 1.0)
    value = math_node(tree, "MULTIPLY", wear, speck)
    if spec.streak:
        run = periodic_noise(tree, width, height, 0.9, 3.0, squash=0.06)
        run = math_node(tree, "SUBTRACT", 1.0, math_node(tree, "MULTIPLY", math_node(tree, "MAXIMUM",
                        math_node(tree, "SUBTRACT", run, 0.5), 0.0), spec.streak * 4))
        value = math_node(tree, "MULTIPLY", value, run)
    if spec.gradient:
        # Glass: brighter towards the top of each pane, like sky in a reflection.
        z = tree.nodes.new("ShaderNodeNewGeometry")
        s = tree.nodes.new("ShaderNodeSeparateXYZ")
        link(z.outputs["Position"], s.inputs[0])
        f = math_node(tree, "FRACT", math_node(tree, "DIVIDE", s.outputs["Z"], spec.gradient[2]), 0)
        value = math_node(tree, "MULTIPLY", value, math_node(tree, "ADD",
                          math_node(tree, "MULTIPLY", f, spec.gradient[1] - spec.gradient[0]), spec.gradient[0]))
    ao = tree.nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 4
    ao.inputs["Distance"].default_value = 2.6
    shade = math_node(tree, "ADD", math_node(tree, "MULTIPLY", ao.outputs["AO"], 0.8), 0.2)
    value = math_node(tree, "MULTIPLY", value, shade)
    base = tree.nodes.new("ShaderNodeVectorMath")
    base.operation = "SCALE"
    base.inputs[0].default_value = srgb(spec.color)
    if pattern:
        mult = tree.nodes.new("ShaderNodeVectorMath")
        mult.operation = "MULTIPLY"
        mult.inputs[0].default_value = srgb(spec.color)
        link(pattern[0], mult.inputs[1])
        link(mult.outputs[0], base.inputs[0])
    link(value, base.inputs["Scale"])
    link(base.outputs[0], emission.inputs[0])
    return m


# ---------------------------------------------------------------- geometry
class Tile:
    """Boxes grouped by material. y is depth: the wall face is 0, outwards is negative."""

    def __init__(self, width, height):
        self.width, self.height, self.faces, self.extra = width, height, {}, []

    def box(self, x0, x1, z0, z1, y0, y1, mat, wrap=True):
        """From depth y0 (nearest the camera) back to y1, repeated so edges wrap."""
        for ox in (-1, 0, 1):
            for oz in (-1, 0, 1) if wrap else (0,):
                a, b = x0 + ox * self.width, x1 + ox * self.width
                c, d = z0 + oz * self.height, z1 + oz * self.height
                if b < -4 or a > self.width + 4 or d < -4 or c > self.height + 4:
                    continue
                v = [(a, y0, c), (b, y0, c), (b, y0, d), (a, y0, d), (a, y1, c), (b, y1, c), (b, y1, d), (a, y1, d)]
                quads = [(0, 1, 2, 3), (0, 4, 5, 1), (3, 2, 6, 7), (0, 3, 7, 4), (1, 5, 6, 2)]
                self.faces.setdefault(mat, []).append((v, quads))

    def frame(self, x0, x1, z0, z1, y0, y1, t, mat):
        self.box(x0, x0 + t, z0, z1, y0, y1, mat)
        self.box(x1 - t, x1, z0, z1, y0, y1, mat)
        self.box(x0 + t, x1 - t, z0, z0 + t, y0, y1, mat)
        self.box(x0 + t, x1 - t, z1 - t, z1, y0, y1, mat)

    def wall_with_holes(self, holes, mat, thickness=2.0):
        """The wall itself, cut into boxes round a list of (x0, x1, z0, z1) openings."""
        zs = sorted({0.0, self.height} | {z for h in holes for z in h[2:4]})
        for z0, z1 in zip(zs, zs[1:]):
            mid = (z0 + z1) / 2
            row = sorted((h[0], h[1]) for h in holes if h[2] < mid < h[3])
            x = 0.0
            for a, b in row:
                if a > x:
                    self.box(x, a, z0, z1, 0, thickness, mat)
                x = b
            if x < self.width:
                self.box(x, self.width, z0, z1, 0, thickness, mat)

    def objects(self):
        # Nothing should ever be seen through a gap.
        self.box(0, self.width, 0, self.height, 2.6, 3, "dark")
        for mat, items in self.faces.items():
            verts, faces = [], []
            for v, quads in items:
                n = len(verts)
                verts += v
                faces += [tuple(n + i for i in q) for q in quads]
            mesh = bpy.data.meshes.new(mat)
            mesh.from_pydata(verts, [], faces)
            obj = bpy.data.objects.new(mat, mesh)
            bpy.context.scene.collection.objects.link(obj)
            yield mat, obj
        yield from self.extra


WALL = dict(tint=1.0, rough=0.86)


def window(t, rng, x0, x1, z0, z1, depth=0.9, lit=0.15, panes=(2, 2), frame="frame", bar=0.16,
           dressing=0.6, frame_width=0.28):
    """Frame, glazing bars, glass, and whatever the tenant has hung behind it."""
    lights = rng.random() < lit
    glass = "lit" if lights else rng.choice(["glass", "glass", "glass2"])
    t.box(x0, x1, z0, z1, depth, depth + 0.4, glass)
    if lights:
        # Someone is in: a lamp, and the tops of the furniture.
        a = x0 + (x1 - x0) * rng.uniform(0.2, 0.7)
        t.box(a, a + 0.55, z1 - (z1 - z0) * 0.34, z1 - (z1 - z0) * 0.22, depth - 0.02, depth, "lamp")
        h = z0
        for i in range(3):
            c, d = sorted(rng.uniform(x0, x1) for _ in range(2))
            t.box(c, d, h, z0 + (z1 - z0) * rng.uniform(0.12, 0.42), depth - 0.01, depth, "room")
    y0 = depth - 0.3
    t.frame(x0, x1, z0, z1, y0, depth + 0.1, frame_width, frame)
    for i in range(1, panes[0]):
        x = x0 + (x1 - x0) * i / panes[0]
        t.box(x - bar / 2, x + bar / 2, z0, z1, y0 + 0.08, depth + 0.1, frame)
    for i in range(1, panes[1]):
        z = z0 + (z1 - z0) * i / panes[1]
        t.box(x0, x1, z - bar / 2, z + bar / 2, y0 + 0.08, depth + 0.1, frame)
    if rng.random() < dressing:
        y = depth - 0.03
        cloth = "blind_lit" if lights else rng.choice(["blind", "blind2"])
        if rng.random() < 0.55:
            t.box(x0, x1, z1 - (z1 - z0) * rng.uniform(0.2, 0.7), z1, y, depth, cloth)
        else:
            w = (x1 - x0) * rng.uniform(0.14, 0.27)
            t.box(x0, x0 + w, z0, z1, y, depth, cloth)
            t.box(x1 - w, x1, z0, z1, y, depth, cloth)


def common(glass="2c4656", glass2="3a5866", frame="e9e6de"):
    Mat("glass", glass, rough=0.12, wear=0.05, grain=0.0, gradient=(0.55, 1.75, FLOOR))
    Mat("glass2", glass2, rough=0.12, wear=0.05, grain=0.0, gradient=(0.6, 1.6, FLOOR))
    Mat("lit", "94764f", rough=0.2, emit=1.0, wear=0.2, grain=0.0, gradient=(0.55, 1.35, FLOOR))
    Mat("lamp", "e8c48c", rough=0.4, emit=1.0, wear=0.05, grain=0.0)
    Mat("room", "3a2f26", rough=0.5, emit=0.35, wear=0.1, grain=0.0)
    Mat("blind", "b9b6aa", rough=0.45, wear=0.05, grain=0.02)
    Mat("blind2", "8f9aa0", rough=0.45, wear=0.05, grain=0.02)
    Mat("blind_lit", "a8926c", rough=0.45, emit=0.7, wear=0.05, grain=0.02)
    Mat("frame", frame, rough=0.55, wear=0.05, grain=0.02)
    Mat("dark", "1b1d20", rough=0.8, wear=0.05, grain=0.02)


def brick(t, rng):
    common(frame="ece8de")
    Mat("wall", "f4f0ea", pattern="brick", wear=0.13, grain=0.06, streak=0.25, **WALL)
    Mat("stone", "ddd5c4", rough=0.8, wear=0.1, streak=0.3)
    Mat("ac", "c9ccca", rough=0.5, wear=0.08)
    holes, w, h = [], 4.0, 5.8
    for f in range(N):
        for b in range(N):
            x, z = b * BAY + (BAY - w) / 2, f * FLOOR + 2.4
            holes.append((x, x + w, z, z + h))
            window(t, rng, x, x + w, z, z + h, depth=0.9, panes=(1, 2))
            t.box(x - 0.45, x + w + 0.45, z - 0.55, z, -0.45, 0.9, "stone")
            t.box(x - 0.35, x + w + 0.35, z + h, z + h + 0.9, -0.16, 0.9, "stone")
            t.box(x + w / 2 - 0.35, x + w / 2 + 0.35, z + h - 0.05, z + h + 1.15, -0.3, 0.9, "stone")
            if rng.random() < 0.2:
                t.box(x + 0.7, x + w - 0.7, z, z + 1.5, -0.9, 0.9, "ac")
                for i in range(4):
                    t.box(x + 0.9, x + w - 0.9, z + 0.25 + i * 0.3, z + 0.38 + i * 0.3, -0.96, -0.9, "dark")
        t.box(0, N * BAY, f * FLOOR + 0.15, f * FLOOR + 0.75, -0.2, 0.5, "wall")
    t.wall_with_holes(holes, "wall")


def office(t, rng):
    common(glass="2f4c58", glass2="3b5d68", frame="4c545b")
    Mat("wall", "f1efea", wear=0.12, grain=0.05, streak=0.45, pattern="block", **WALL)
    Mat("sill", "d8d6d0", tint=0.6, wear=0.1, streak=0.3)
    holes = []
    for f in range(N):
        z0, z1 = f * FLOOR + 3.6, f * FLOOR + 9.0
        holes.append((0.0, N * BAY, z0, z1))
        for b in range(N):
            for half in range(2):
                x = b * BAY + half * BAY / 2
                window(t, rng, x + 0.12, x + BAY / 2 - 0.12, z0, z1, depth=1.1, panes=(1, 1), dressing=0.5, lit=0.16)
                t.box(x + 0.3, x + BAY / 2 - 0.3, z0 + 1.55, z0 + 1.75, 0.85, 1.2, "frame")
            t.box(b * BAY - 0.45, b * BAY + 0.45, z0, z1, 0.0, 1.4, "wall")
        t.box(0, N * BAY, z0 - 0.4, z0, -0.4, 1.1, "sill")
        t.box(0, N * BAY, z1, z1 + 0.45, -0.7, 1.1, "sill")
    t.wall_with_holes(holes, "wall")


def glass_tower(t, rng):
    common(glass="35617a", glass2="417489", frame="d4dade")
    Mat("mullion", "eceff0", tint=1.0, rough=0.35, wear=0.05, grain=0.0)
    Mat("spandrel", "4d7486", rough=0.2, wear=0.06, grain=0.0)
    for f in range(N):
        z = f * FLOOR
        t.box(0, N * BAY, z, z + 2.5, 0.3, 0.7, "spandrel")
        for b in range(N * 2):
            x = b * BAY / 2
            lights = rng.random() < 0.15
            g = "lit" if lights else rng.choice(["glass", "glass", "glass2"])
            t.box(x, x + BAY / 2, z + 2.5, z + FLOOR, 0.35, 0.8, g)
            if rng.random() < 0.3:
                t.box(x, x + BAY / 2, z + FLOOR - rng.uniform(1, 4.5), z + FLOOR, 0.32, 0.36,
                      "blind_lit" if lights else "blind2")
            big = b % 2 == 0
            r = 0.34 if big else 0.16
            t.box(x - r, x + r, z, z + FLOOR, -0.55 if big else -0.1, 0.7, "mullion")
        t.box(0, N * BAY, z + 2.3, z + 2.65, -0.2, 0.7, "mullion")
        t.box(0, N * BAY, z - 0.17, z + 0.17, -0.2, 0.7, "mullion")


def deco(t, rng):
    common(glass="29404a", glass2="34505a", frame="54483a")
    Mat("wall", "f3efe6", wear=0.12, grain=0.05, streak=0.4, pattern="stone", **WALL)
    Mat("bronze", "6f5b3e", rough=0.45, wear=0.16, grain=0.04)
    Mat("bronze2", "9a7f52", rough=0.4, wear=0.12, grain=0.03)
    for f in range(N):
        z = f * FLOOR
        for b in range(N):
            x = b * BAY
            t.box(x - 1.35, x + 1.35, z, z + FLOOR, 0.0, 2.0, "wall")
            t.box(x - 0.55, x + 0.55, z, z + FLOOR, -0.55, 0.2, "wall")
            for side in (0, 1):
                a = x + 1.35 + side * 2.9
                window(t, rng, a, a + 2.4, z + 3.4, z + FLOOR, depth=1.3, panes=(1, 3), frame_width=0.2, bar=0.12, lit=0.16)
                t.box(a, a + 2.4, z, z + 3.4, 1.0, 1.6, "bronze")
                for i in range(4):  # stepped chevrons
                    t.box(a + 0.2 + i * 0.27, a + 2.2 - i * 0.27, z + 0.45 + i * 0.62, z + 0.75 + i * 0.62, 0.82, 1.0, "bronze2")
            t.box(x + 3.75, x + 4.25, z, z + FLOOR, 0.4, 1.7, "wall")


def stucco(t, rng):
    common(glass="2f5d6b", glass2="3d707c", frame="fbf8f0")
    Mat("wall", "f7f4ee", wear=0.08, grain=0.09, streak=0.35, **WALL)
    Mat("trim", "fffcf4", rough=0.75, wear=0.06, streak=0.2)
    Mat("shutter", "4f8a93", rough=0.6, wear=0.1)
    Mat("rail", "fdfbf5", rough=0.5, wear=0.05)
    holes = []
    for f in range(N):
        for b in range(N):
            w, z0, z1 = 3.6, f * FLOOR + 0.9, f * FLOOR + 8.2
            x = b * BAY + (BAY - w) / 2
            holes.append((x, x + w, z0, z1))
            window(t, rng, x, x + w, z0, z1, depth=0.9, panes=(2, 3), bar=0.14, lit=0.16)
            t.frame(x - 0.4, x + w + 0.4, z0 - 0.4, z1 + 0.4, -0.18, 0.5, 0.4, "trim")
            for side in (-1, 1):
                s0 = x - 1.75 if side < 0 else x + w + 0.45
                t.box(s0, s0 + 1.3, z0 + 0.1, z1, -0.22, 0.2, "shutter")
                for i in range(11):
                    t.box(s0 + 0.18, s0 + 1.12, z0 + 0.45 + i * 0.6, z0 + 0.75 + i * 0.6, -0.32, -0.2, "shutter")
            t.box(x - 0.6, x + w + 0.6, z1 + 0.5, z1 + 0.95, -0.45, 0.5, "trim")
    t.wall_with_holes(holes, "wall")


def brutal(t, rng):
    common(glass="2b3b3d", glass2="37494a", frame="4a4f4e")
    Mat("wall", "efeeea", wear=0.16, grain=0.08, streak=0.7, pattern="board", **WALL)
    Mat("deep", "c9c8c2", tint=0.8, wear=0.14, streak=0.6)
    holes = []
    for f in range(N):
        for b in range(N):
            x, z = b * BAY + 1.3, f * FLOOR + 2.6
            w, h = BAY - 2.6, 5.4
            holes.append((x, x + w, z, z + h))
            window(t, rng, x + 0.5, x + w - 0.5, z + 0.5, z + h - 0.3, depth=1.9, panes=(3, 1), lit=0.18, dressing=0.35)
            t.box(x, x + 0.5, z, z + h, 0.5, 2.0, "deep")
            t.box(x + w - 0.5, x + w, z, z + h, 0.5, 2.0, "deep")
            t.box(x, x + w, z, z + 0.5, 0.2, 2.0, "deep")
            t.box(x, x + w, z + h - 0.3, z + h, 0.3, 2.0, "deep")
            for i in (0.9, BAY - 0.9):  # tie holes left by the shuttering
                t.box(b * BAY + i - 0.12, b * BAY + i + 0.12, f * FLOOR + 1.2, f * FLOOR + 1.44, -0.02, 0.2, "dark")
        t.box(0, N * BAY, f * FLOOR + 0.0, f * FLOOR + 0.3, 0.02, 0.3, "deep")
    t.wall_with_holes(holes, "wall")


def factory(t, rng):
    common(glass="51676a", glass2="6b8080", frame="3d4a4c")
    Mat("wall", "f1ebe2", wear=0.17, grain=0.06, streak=0.55, pattern="brick", **WALL)
    Mat("sill", "b9b0a0", wear=0.14, streak=0.5)
    Mat("steel", "6b5140", rough=0.6, wear=0.2, streak=0.5)
    Mat("boarded", "8d765a", rough=0.85, wear=0.18)
    holes = []
    for f in range(N):
        for b in range(N):
            x, z, w, h = b * BAY + 1.3, f * FLOOR + 1.9, BAY - 2.6, 6.6
            holes.append((x, x + w, z, z + h))
            window(t, rng, x, x + w, z, z + h, depth=0.8, panes=(4, 5), bar=0.13, frame_width=0.2, dressing=0.0, lit=0.12)
            for _ in range(3):  # painted-over and replaced panes
                if rng.random() < 0.6:
                    i, j = rng.randrange(4), rng.randrange(5)
                    t.box(x + w * i / 4, x + w * (i + 1) / 4, z + h * j / 5, z + h * (j + 1) / 5, 0.72, 0.8,
                          rng.choice(["boarded", "blind", "glass2"]))
            t.box(x - 0.3, x + w + 0.3, z - 0.5, z, -0.35, 0.8, "sill")
            t.box(x - 0.3, x + w + 0.3, z + h, z + h + 0.7, -0.1, 0.8, "steel")
            t.box(b * BAY - 0.8, b * BAY + 0.8, f * FLOOR, (f + 1) * FLOOR, -0.5, 0.5, "wall")
    t.wall_with_holes(holes, "wall")


def siding(t, rng):
    common(glass="3a5560", glass2="4a6670", frame="fbf9f3")
    Mat("wall", "f8f6f1", wear=0.07, grain=0.03, streak=0.2, pattern="clap", **WALL)
    Mat("trim", "fbf9f3", rough=0.7, wear=0.05)
    Mat("shutter", "46585a", rough=0.6, wear=0.08)
    holes = []
    for f in range(N):
        for b in range(N):
            w, h = 3.0, 4.8
            x, z = b * BAY + (BAY - w) / 2, f * FLOOR + 2.6
            holes.append((x, x + w, z, z + h))
            window(t, rng, x, x + w, z, z + h, depth=0.5, panes=(2, 2), lit=0.2, bar=0.14)
            t.frame(x - 0.4, x + w + 0.4, z - 0.4, z + h + 0.4, -0.2, 0.4, 0.4, "trim")
            t.box(x - 0.65, x + w + 0.65, z - 0.6, z - 0.3, -0.4, 0.4, "trim")
            for s0 in (x - 1.75, x + w + 0.45):
                t.box(s0, s0 + 1.3, z - 0.1, z + h + 0.1, -0.2, 0.2, "shutter")
                for i in range(8):
                    t.box(s0 + 0.18, s0 + 1.12, z + 0.2 + i * 0.56, z + 0.48 + i * 0.56, -0.3, -0.18, "shutter")
    t.wall_with_holes(holes, "wall")


STREET_ROW = 13.0  # studs; each row of the street sheet is one kind of ground floor


def text(t, words, x, z, size, y, mat):
    curve = bpy.data.curves.new(words, "FONT")
    curve.body, curve.size, curve.align_x, curve.align_y, curve.extrude = words, size, "CENTER", "CENTER", 0.06
    obj = bpy.data.objects.new(words, curve)
    obj.location, obj.rotation_euler = (x, y, z), (math.pi / 2, 0, 0)
    bpy.context.scene.collection.objects.link(obj)
    t.extra.append((mat, obj))


def street(t, rng):
    common(glass="3a5660", glass2="46636c", frame="2e3438")
    Mat("wall", "f1ede6", wear=0.12, grain=0.05, streak=0.35, pattern="block", **WALL)
    Mat("bricks", "f1ede6", wear=0.13, grain=0.05, streak=0.3, pattern="brick", **WALL)
    Mat("plinth", "6d6a66", rough=0.75, wear=0.14, streak=0.3)
    Mat("steel", "9aa3a8", rough=0.35, wear=0.08)
    Mat("roller", "a9adab", rough=0.5, wear=0.16, streak=0.5, pattern="roll")
    Mat("hazard", "d9a62e", rough=0.6, wear=0.14)
    Mat("goods", "a4703f", rough=0.7, wear=0.2, emit=0.25)
    Mat("goods2", "6f8f5a", rough=0.7, wear=0.2, emit=0.25)
    Mat("shopglow", "a88a62", rough=0.2, wear=0.18, emit=0.9, gradient=(0.6, 1.2, STREET_ROW))
    Mat("letters", "fff4dc", rough=0.4, emit=1.0, wear=0.02)
    colours = {"red": "a23c34", "green": "2f6b52", "blue": "2f5478", "mustard": "c08a2e", "plum": "6b3c58"}
    for k, v in colours.items():
        Mat(k, v, rough=0.55, wear=0.08)
        Mat("door_" + k, v, rough=0.4, wear=0.08)
    Mat("stripe", "efe8da", rough=0.7, wear=0.06)
    # Row 0: shops.
    holes, z = [], 0.0
    shops = [("CAFE", "green"), ("BOOKS", "red"), ("MARKET", "blue"), ("FLOWERS", "plum")]
    for b, (words, colour) in enumerate(shops):
        x = b * BAY
        t.box(x + 0.5, x + 7.5, z + 9.0, z + 11.6, -0.35, 1.0, colour)
        t.frame(x + 0.5, x + 7.5, z + 9.0, z + 11.6, -0.5, 0.2, 0.2, "stripe")
        text(t, words, x + 4, z + 10.3, 1.75 if len(words) < 6 else 1.4, -0.42, "letters")
        t.box(x + 0.6, x + 7.4, z + 0.3, z + 9.0, 1.3, 1.8, "shopglow")
        t.box(x + 0.6, x + 5.0, z, z + 1.6, 0.4, 1.4, colour)
        t.frame(x + 0.6, x + 5.0, z + 1.6, z + 8.9, 0.5, 1.0, 0.25, "frame")
        for _ in range(9):  # window display
            a, h = x + rng.uniform(0.9, 4.0), rng.uniform(0.5, 1.6)
            t.box(a, a + rng.uniform(0.35, 0.8), z + 1.8, z + 1.8 + h, 1.12, 1.3, rng.choice(["goods", "goods2", "blind", "mustard", "red"]))
        t.box(x + 0.9, x + 4.8, z + 5.0, z + 5.12, 1.12, 1.3, "frame")
        for _ in range(5):
            a = x + rng.uniform(0.9, 4.0)
            t.box(a, a + rng.uniform(0.3, 0.7), z + 5.1, z + 5.1 + rng.uniform(0.4, 1.0), 1.12, 1.3, rng.choice(["goods", "goods2", "blue", "stripe"]))
        t.box(x + 5.2, x + 7.4, z, z + 8.0, 1.0, 1.4, "door_" + colour)
        t.box(x + 5.6, x + 7.0, z + 2.4, z + 7.3, 0.92, 1.1, "glass")
        t.box(x + 5.42, x + 5.55, z + 3.4, z + 4.7, 0.7, 1.0, "steel")
        for i in range(9):  # striped awning, seen from the front
            a = x + 0.4 + i * 0.8
            t.box(a, a + 0.8, z + 7.4, z + 8.9, -0.9, 0.2, colour if i % 2 else "stripe")
        t.box(x - 0.5, x + 0.5, z, z + 13, -0.2, 1.5, "wall")
        t.box(x, x + BAY, z + 11.6, z + 13, 0, 1.5, "wall")
        t.box(x - 0.6, x + 0.6, z, z + 1.4, -0.35, 1.5, "plinth")
    # Row 1: an office lobby.
    z = STREET_ROW
    for b in range(N):
        x = b * BAY
        t.box(x, x + BAY, z, z + 10.6, 1.4, 1.9, "shopglow" if b % 2 else "glass")
        for i in range(1, 4):
            t.box(x + i * 2 - 0.1, x + i * 2 + 0.1, z, z + 10.6, 0.9, 1.5, "steel")
        t.box(x, x + BAY, z + 7.6, z + 7.9, 0.85, 1.5, "steel")
        t.box(x, x + BAY, z, z + 0.5, 0.6, 1.5, "plinth")
        if b % 2:
            for i in (3.7, 4.2):
                t.box(x + i, x + i + 0.12, z + 2.6, z + 5.2, 0.6, 0.9, "steel")
            t.box(x + 1.2, x + 6.8, z + 8.0, z + 8.7, -1.2, 1.2, "steel")
        t.box(x - 0.9, x + 0.9, z, z + 13, -0.3, 1.9, "wall")
        t.box(x, x + BAY, z + 10.6, z + 13, 0, 1.9, "wall")
        t.box(x, x + BAY, z + 10.4, z + 10.9, -0.35, 1.9, "wall")
    # Row 2: loading bays.
    z = STREET_ROW * 2
    for b in range(N):
        x = b * BAY
        if b % 4 == 3:
            t.box(x + 2.4, x + 5.6, z, z + 7.6, 0.6, 1.0, "door_blue")
            t.box(x + 3.0, x + 5.0, z + 4.8, z + 6.8, 0.5, 0.8, "glass")
            t.frame(x + 2.0, x + 6.0, z, z + 8.0, -0.1, 1.0, 0.4, "steel")
            t.box(x, x + 2.4, z, z + 13, 0, 1.5, "bricks")
            t.box(x + 5.6, x + BAY, z, z + 13, 0, 1.5, "bricks")
            t.box(x + 2.4, x + 5.6, z + 7.6, z + 13, 0, 1.5, "bricks")
            t.box(x + 3.4, x + 4.6, z + 9.0, z + 9.7, -0.5, 0.2, "lamp")
        else:
            t.box(x + 0.9, x + 7.1, z, z + 9.6, 0.9, 1.3, "roller")
            t.box(x + 0.5, x + 0.9, z, z + 9.8, -0.1, 1.2, "steel")
            t.box(x + 7.1, x + 7.5, z, z + 9.8, -0.1, 1.2, "steel")
            for i in range(4):
                for a in (x + 0.45, x + 7.05):
                    t.box(a, a + 0.5, z + i * 1.0, z + i * 1.0 + 0.5, -0.16, 0.1, "hazard")
            t.box(x + 0.3, x + 7.7, z + 9.6, z + 10.4, -0.4, 1.2, "steel")
            t.box(x + 0.9, x + 7.1, z, z + 0.7, 0.7, 1.2, "hazard")
            t.box(x + 0.5, x + 7.5, z + 10.4, z + 13, 0, 1.5, "bricks")
            t.box(x, x + 0.5, z, z + 13, 0, 1.5, "bricks")
            t.box(x + 7.5, x + 8, z, z + 13, 0, 1.5, "bricks")
    # Row 3: flats, a front door between windows.
    z = STREET_ROW * 3
    doors = ["red", "green", "blue", "mustard"]
    for b in range(N):
        x = b * BAY
        if b % 2 == 0:
            t.box(x + 2.2, x + 5.8, z, z + 8.4, 0.9, 1.3, "door_" + doors[b])
            for i in range(2):
                for j in range(3):
                    t.box(x + 2.55 + i * 1.55, x + 3.9 + i * 1.55, z + 0.9 + j * 2.4, z + 2.8 + j * 2.4, 0.8, 1.0, "door_" + doors[b] if j < 2 else "glass")
            t.frame(x + 1.6, x + 6.4, z, z + 9.0, -0.35, 1.0, 0.6, "stripe")
            t.box(x + 1.2, x + 6.8, z + 9.0, z + 9.7, -0.7, 1.0, "stripe")
            t.box(x + 1.2, x + 6.8, z, z + 0.6, -0.8, 1.0, "plinth")
            t.box(x + 3.6, x + 4.4, z + 9.9, z + 10.6, -0.4, 0.3, "lamp")
            spans = ((0, 1.9), (6.1, BAY))
            top = 9.0
        else:
            window(t, rng, x + 1.7, x + 6.3, z + 3.2, z + 9.0, depth=0.9, panes=(3, 2), lit=0.5)
            t.box(x + 1.3, x + 6.7, z + 2.6, z + 3.2, -0.5, 0.9, "stripe")
            t.box(x + 1.4, x + 6.6, z + 9.0, z + 9.9, -0.2, 0.9, "stripe")
            t.box(x + 1.7, x + 6.3, z, z + 3.2, 0, 1.5, "bricks")
            spans = ((0, 1.7), (6.3, BAY))
            top = 9.0
        for a, c in spans:
            t.box(x + a, x + c, z, z + 13, 0, 1.5, "bricks")
        t.box(x + spans[0][1], x + spans[1][0], z + top, z + 13, 0, 1.5, "bricks")
        t.box(x, x + BAY, z + 12.0, z + 12.6, -0.4, 1.0, "stripe")


def roof(t, rng):
    """Bitumen sheet: laps, patches, ponding stains. Wraps both ways, tinted."""
    common()
    Mat("wall", "e4e2de", rough=0.92, wear=0.2, grain=0.1, tint=1.0)
    Mat("patch", "bdbab4", rough=0.9, wear=0.2, grain=0.1, tint=1.0)
    for i in range(8):
        t.box(i * 4, i * 4 + 4, 0, t.height, (i % 2) * 0.1, 1, "wall")
        for k in range(3):
            z = (i * 7.3 + k * 13.7) % t.height
            t.box(i * 4, i * 4 + 4, z, z + 0.25, -0.05, 0.3, "patch")
    for _ in range(9):
        x, z = rng.uniform(0, t.width), rng.uniform(0, t.height)
        t.box(x, x + rng.uniform(1.5, 4), z, z + rng.uniform(1.5, 4), -0.08, 0.3, "patch")


def tiles_sheet(t, rng):
    """Pitched roof: overlapping courses of clay or slate. Tinted."""
    common()
    for i, c in enumerate(("f2efea", "dcd6ce", "c6bfb6")):
        Mat(f"tile{i}", c, rough=0.8, wear=0.16, grain=0.08, tint=1.0)
    rows, across = 16, 16
    dz, dx = t.height / rows, t.width / across
    for r in range(rows):
        for c in range(across):
            x = (c + 0.5 * (r % 2)) * dx
            low = (r * 7 + c * 3) % 3 * 0.05
            t.box(x + 0.05, x + dx - 0.05, r * dz, r * dz + dz, -0.3 - low, 0.2, f"tile{rng.choice((0, 0, 1, 2))}")


def trim_sheet(t, rng):
    """Dressed stone for cornices, copings and copes. Tinted."""
    common()
    Mat("wall", "f0ece4", wear=0.11, grain=0.06, streak=0.35, tint=1.0, rough=0.82)
    for i in range(4):
        t.box(i * 4 + 0.04, i * 4 + 3.96, 0, t.height, 0, 1, "wall")
    t.box(0, t.width, 0, t.height, 0.12, 1, "wall")


SHEETS = {"Brick": brick, "Office": office, "Glass": glass_tower, "Deco": deco, "Stucco": stucco,
          "Brutal": brutal, "Factory": factory, "Siding": siding, "Street": street, "Roof": roof, "Tiles": tiles_sheet, "Trim": trim_sheet}
HEIGHTS = {"Street": STREET_ROW * 4, "Roof": 32.0, "Tiles": 32.0, "Trim": 16.0}
WIDTHS = {"Trim": 16.0}


# ---------------------------------------------------------------- rendering
def render(path, raw, samples):
    scene = bpy.context.scene
    scene.view_settings.view_transform = "Raw" if raw else "Standard"
    scene.cycles.samples = samples
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def shoot(name, out, width, height, author, resolution=(SIZE, SIZE)):
    bpy.ops.wm.read_homefile(use_empty=True)
    MATS.clear()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.use_denoising = False
    scene.render.threads_mode, scene.render.threads = "FIXED", int(os.environ.get("KIT_THREADS", "5"))
    scene.render.resolution_x, scene.render.resolution_y = resolution
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.pixel_aspect_x = 1.0
    scene.world = bpy.data.worlds.new("w")
    # An orthographic camera only frames squares, so squash the sheet to fit.
    t = Tile(width, height)
    author(t, random.Random(name))
    built = list(t.objects())
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    longest = max(width / resolution[0], height / resolution[1]) * max(resolution)
    cam.ortho_scale = longest
    # Non-square pixels let one square image hold a tile that is not square.
    sx, sy = width / resolution[0], height / resolution[1]
    if sx > sy:
        scene.render.pixel_aspect_x, scene.render.pixel_aspect_y = sx / sy, 1.0
        cam.sensor_fit, cam.ortho_scale = "HORIZONTAL", width
    else:
        scene.render.pixel_aspect_x, scene.render.pixel_aspect_y = 1.0, sy / sx
        cam.sensor_fit, cam.ortho_scale = "VERTICAL", height
    obj = bpy.data.objects.new("c", cam)
    obj.location = (width / 2, -40, height / 2)
    obj.rotation_euler = (math.pi / 2, 0, 0)
    scene.collection.objects.link(obj)
    scene.camera = obj
    for mode, raw, samples in (("color", False, 20), ("normal", True, 10), ("mask", True, 10)):
        for mat, mesh in built:
            mesh.data.materials.clear()
            mesh.data.materials.append(build(MATS[mat], mode, width, height))
        render(os.path.join(out, f"{name}_{mode}.png"), raw, samples)


def pixels(path):
    image = bpy.data.images.load(path)
    image.colorspace_settings.name = "Non-Color"
    w, h = image.size
    data = np.empty(w * h * 4, dtype=np.float32)
    image.pixels.foreach_get(data)
    bpy.data.images.remove(image)
    return data.reshape(h, w, 4)


def save(path, data):
    h, w = data.shape[:2]
    if data.shape[2] == 3:
        data = np.concatenate([data, np.ones((h, w, 1), np.float32)], axis=2)
    image = bpy.data.images.new("out", w, h, alpha=True)
    image.colorspace_settings.name = "Non-Color"
    image.alpha_mode = "CHANNEL_PACKED"
    image.pixels.foreach_set(data.astype(np.float32).ravel())
    image.filepath_raw = path
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)


def pack(name, out):
    color, mask = (pixels(os.path.join(out, f"{name}_{m}.png")) for m in ("color", "mask"))
    color[..., 3] = mask[..., 0]
    save(os.path.join(out, f"{name}_C.png"), color)
    orm = np.zeros_like(mask)
    orm[..., 0], orm[..., 1], orm[..., 3] = 1.0, mask[..., 2], 1.0
    save(os.path.join(out, f"{name}_R.png"), orm)
    # Greyscale: the engine multiplies it by the colour map and its own tint.
    glow = np.repeat(mask[..., 1:2], 3, axis=2)
    save(os.path.join(out, f"{name}_E.png"), glow)
    os.replace(os.path.join(out, f"{name}_normal.png"), os.path.join(out, f"{name}_N.png"))
    for m in ("color", "mask"):
        os.remove(os.path.join(out, f"{name}_{m}.png"))


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1 :]
    os.makedirs(args[0], exist_ok=True)
    for sheet in args[1:] or SHEETS:
        shoot(sheet, args[0], WIDTHS.get(sheet, N * BAY), HEIGHTS.get(sheet, N * FLOOR), SHEETS[sheet])
        pack(sheet, args[0])
        print("SHEET", sheet, flush=True)
