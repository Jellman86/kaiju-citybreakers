"""Builds the hero props (jetpack, rock mob, factory stand, gun wreck and the lobby's pads,
boards and button) on one shared texture sheet.

    blender -b --python props.py -- OUT_DIR JOB

JOB is `build` (meshes, layout, manifest), then `C`, `N` and `R` to bake one map each, then
`pack` for the GLB and `shots` for the preview. The maps do not depend on each other.
SET=weapons in the environment makes what commanders carry instead, on a sheet of its own.

One unit is one stud. Front is +Y here, which is -Z (LookVector) in the game.
"""
import json, math, os, random, sys, time
import bpy, bmesh
from mathutils import Matrix, Vector, Euler

out, job = sys.argv[sys.argv.index("--") + 1:][:2]
SET = os.environ.get("SET", "props")
TITLE = SET.capitalize()
SIZE = 1024 if os.environ.get("QUICK") == "1" or SET == "weapons" else 2048
BLEND = os.path.join(out, f"{SET}.blend")
t0 = time.time()
def say(*a): print(f"[{time.time() - t0:5.1f}s]", *a, flush=True)
rgb = lambda h: tuple(((int(h[i:i + 2], 16) / 255 + 0.055) / 1.055) ** 2.4 if int(h[i:i + 2], 16) > 10 else int(h[i:i + 2], 16) / 255 / 12.92 for i in (0, 2, 4)) + (1,)

# name: colour, colour under the paint, roughness, wear on corners, dirt in corners, kind
MATS = {
    "blue": ("2f66b4", "c3ccd4", 0.42, 0.75, 0.5, "paint"),
    "white": ("e4e6e2", "9aa3aa", 0.45, 0.5, 0.55, "paint"),
    "gun": ("4a5563", "aeb8c2", 0.5, 0.8, 0.5, "paint"),
    "dark": ("272d38", "7d8894", 0.55, 0.7, 0.4, "paint"),
    "steel": ("98a3ad", "e2e8ec", 0.32, 0.6, 0.6, "paint"),
    "brass": ("c98d35", "ffe0a0", 0.34, 0.6, 0.6, "paint"),
    "hazard": ("f0b024", "7d8894", 0.5, 0.6, 0.5, "hazard"),
    "rubber": ("1b1d22", "34383f", 0.85, 0.3, 0.3, "paint"),
    "red": ("c6392f", "e9c3b4", 0.42, 0.7, 0.5, "paint"),
    "char": ("2c2a2b", "6b4a38", 0.9, 0.7, 0.5, "burnt"),
    "burnt": ("574a44", "b06a3c", 0.85, 0.8, 0.6, "burnt"),
    "stone": ("8d8078", "cfc3b2", 0.86, 0.75, 0.75, "rock"),
    "hide": ("4d3f94", "8f7fd0", 0.7, 0.35, 0.7, "hide"),
    "skin": ("7a63c4", "b9a6ee", 0.62, 0.3, 0.5, "hide"),
    "cloud": ("e6e4f4", "ffffff", 0.95, 0.2, 0.75, "cloud"),
    "bone": ("e2d6b8", "fff6e0", 0.5, 0.4, 0.6, "hide"),
    "basalt": ("5a5450", "9c9186", 0.86, 0.75, 0.75, "rock"),
}


class Prop:
    def __init__(self, name):
        self.name, self.parts = name, []

    def add(self, bm, mat, bevel=0.0, smooth=False):
        if bevel:
            edges = [e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > 0.6]
            bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me); bm.free()
        if smooth:
            me.shade_smooth()
        me.materials.append(bpy.data.materials[mat])
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        self.parts.append(ob)
        return ob

    def box(self, size, at, mat, rot=(0, 0, 0), bevel=0.06, taper=None):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            k = taper if taper and v.co.z > 0 else (1, 1)
            v.co = Vector((v.co.x * size[0] * k[0], v.co.y * size[1] * k[1], v.co.z * size[2]))
        bm.transform(Matrix.Translation(at) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4())
        return self.add(bm, mat, bevel)

    def lathe(self, profile, at, mat, sides=16, rot=(0, 0, 0), smooth=True, turn=0.0):
        """Spins (radius, height) pairs round the upright axis."""
        bm = bmesh.new()
        rings = []
        for r, z in profile:
            if r < 1e-4:
                rings.append([bm.verts.new((0, 0, z))])
            else:
                rings.append([bm.verts.new((r * math.cos(turn + 2 * math.pi * i / sides), r * math.sin(turn + 2 * math.pi * i / sides), z)) for i in range(sides)])
        for a, b in zip(rings, rings[1:]):
            for i in range(sides):
                j = (i + 1) % sides
                ring = [a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]
                face = list(dict.fromkeys(ring))
                if len(face) > 2:
                    bm.faces.new(face)
        for ring in (rings[0], rings[-1]):
            if len(ring) > 1:
                bm.faces.new(ring)
        bm.transform(Matrix.Translation(at) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4())
        ob = self.add(bm, mat, 0, False)
        if smooth:
            ob.data.shade_smooth()
            ob.data.set_sharp_from_angle(angle=math.radians(38))
        return ob

    def hull(self, points, mat, bevel=0.0):
        bm = bmesh.new()
        for p in points:
            bm.verts.new(p)
        got = bmesh.ops.convex_hull(bm, input=bm.verts[:])
        bmesh.ops.delete(bm, geom=list({*got["geom_interior"], *got["geom_unused"]}), context="VERTS")
        bmesh.ops.dissolve_limit(bm, angle_limit=0.2, verts=bm.verts[:], edges=bm.edges[:])
        return self.add(bm, mat, bevel)

    def pipe(self, points, radius, mat, sides=6, tip=1.0):
        """A bent tube through the points, drawn out to `tip` of its width at the end."""
        bm = bmesh.new()
        pts = [Vector(p) for p in points]
        rings = []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            u = d.cross(Vector((0.3, 0.2, 1) if abs(d.z) < 0.9 else (1, 0, 0))).normalized()
            w = d.cross(u)
            rings.append([bm.verts.new(p + radius * (1 + (tip - 1) * i / (len(pts) - 1)) * (u * math.cos(2 * math.pi * k / sides) + w * math.sin(2 * math.pi * k / sides))) for k in range(sides)])
        for a, b in zip(rings, rings[1:]):
            for i in range(sides):
                bm.faces.new((a[i], a[(i + 1) % sides], b[(i + 1) % sides], b[i]))
        bm.faces.new(rings[0]); bm.faces.new(rings[-1])
        return self.add(bm, mat, 0, True)

    def done(self):
        for x in bpy.context.scene.objects:
            x.select_set(x in self.parts)
        bpy.context.view_layer.objects.active = self.parts[0]
        if len(self.parts) > 1:
            bpy.ops.object.join()
        ob = bpy.context.view_layer.objects.active
        ob.name = ob.data.name = self.name
        return ob


def jetpack():
    p, g = Prop("Jetpack"), Prop("Jetpack_Glow")
    # Worn against the back, which is at y = 0; the pack stands out along -y.
    p.box((1.0, 0.34, 1.5), (0, -0.2, 0.08), "gun", bevel=0.08, taper=(0.82, 1))
    p.box((0.62, 0.3, 0.62), (0, -0.46, 0.36), "dark", bevel=0.07)
    p.box((0.5, 0.2, 0.42), (0, -0.44, -0.3), "steel", bevel=0.05)
    for z in (-0.2, -0.3, -0.4):
        p.box((0.4, 0.06, 0.045), (0, -0.55, z), "rubber", bevel=0)
    g.box((0.4, 0.05, 0.12), (0, -0.62, 0.46), "white", bevel=0)
    g.box((0.4, 0.05, 0.06), (0, -0.62, 0.28), "white", bevel=0)
    p.pipe([(-0.42, -0.42, 0.62), (-0.2, -0.56, 0.8), (0.2, -0.56, 0.8), (0.42, -0.42, 0.62)], 0.065, "brass")
    for s in (-1, 1):
        x = s * 0.62
        p.lathe([(0, 1.12), (0.09, 1.1), (0.1, 1.0), (0.2, 0.94), (0.31, 0.8), (0.34, 0.62), (0.34, -0.5), (0.29, -0.66), (0.2, -0.72)],
                (x, -0.42, 0), "blue", 14)
        for z in (0.5, -0.36):
            p.lathe([(0.345, z - 0.07), (0.375, z - 0.05), (0.375, z + 0.05), (0.345, z + 0.07)], (x, -0.42, 0), "white", 14)
        p.lathe([(0.17, -0.66), (0.2, -0.78), (0.15, -0.86), (0.27, -1.14), (0.24, -1.14), (0.12, -0.9)], (x, -0.42, 0), "steel", 12)
        g.lathe([(0.17, -1.04), (0.0, -0.95)], (x, -0.42, 0), "white", 8)
        # A stub of a fin outside, and the strap that goes over the shoulder.
        p.hull([(s * 0.93, y, z) for y, z in ((-0.36, 0.4), (-0.48, 0.4), (-0.36, -0.45), (-0.48, -0.45))]
               + [(s * 1.32, y, z) for y, z in ((-0.4, -0.3), (-0.44, -0.3), (-0.4, -0.72), (-0.44, -0.72))], "red", 0.015)
        p.box((0.2, 0.36, 0.09), (s * 0.4, -0.08, 0.84), "rubber", rot=(14, 0, 0), bevel=0.02)
    return [p, g]


def rumbler():
    p = Prop("Rumbler")
    rng = random.Random(11)
    # Plates of rock: each is the patch of the ball nearer to its own point than to any other.
    n, seeds = 15, []
    for i in range(n):
        z = 1 - 2 * (i + 0.5) / n
        a = i * 2.39996 + rng.uniform(-0.25, 0.25)
        r = math.sqrt(1 - z * z)
        seeds.append(Vector((r * math.cos(a), r * math.sin(a), z + rng.uniform(-0.08, 0.08))).normalized())
    dirs = []
    m = 900
    for i in range(m):
        z = 1 - 2 * (i + 0.5) / m
        a = i * 2.39996
        r = math.sqrt(max(0, 1 - z * z))
        dirs.append(Vector((r * math.cos(a), r * math.sin(a), z)))
    for k, s in enumerate(seeds):
        mine = []
        for d in dirs:
            order = sorted(((d - q).length, j) for j, q in enumerate(seeds))
            if order[0][1] == k:
                mine.append((d, order[1][0] - order[0][0]))
        lift = 2.95 + rng.uniform(-0.12, 0.22)
        inner = [(s + (d - s) * 0.93).normalized() for d, _ in mine]
        points = [d * 2.4 for d in inner]
        points += [(s + (d - s) * 0.97).normalized() * (lift - 0.3) for d in inner]
        # A few flat facets on top, so it reads as broken rock and not a football.
        t = s.cross(Vector((0.31, 0.7, 0.2))).normalized()
        b = s.cross(t)
        for j in range(5):
            a = j * 1.2566 + rng.random()
            w = rng.uniform(0.25, 0.42)
            points.append((s + t * math.cos(a) * w + b * math.sin(a) * w).normalized() * (lift + rng.uniform(-0.02, 0.2)))
        p.hull(points, "stone" if k % 3 else "basalt", 0.05)
        if k % 4 == 1:
            side = s.cross(Vector((0, 0.3, 1))).normalized()
            up = side.cross(s)
            base = [s * (lift - 0.1) + side * 0.42 * math.cos(a) + up * 0.42 * math.sin(a) for a in (0, 1.25, 2.5, 3.8, 5.0)]
            p.hull(base + [s * (lift + 0.85) + side * 0.12, s * (lift + 0.78) - side * 0.1 + up * 0.08], "basalt", 0.03)
    return [p]


def stormwing():
    """A storm with a temper: cloud ruff, horns, broad ribbed wings and a forked tail."""
    rng = random.Random(4)
    p, g = Prop("Stormwing"), Prop("Stormwing_Glow")
    along = (-90, 0, 0)
    p.lathe([(0, -4.4), (0.16, -4.2), (0.3, -3.2), (0.55, -2.0), (1.05, -0.6), (1.35, 0.7), (1.25, 1.7), (0.8, 2.4), (0, 2.6)], (0, 0, 0), "hide", 14, rot=along)
    # Head: a blunt muzzle with a heavy brow, jaw a little open.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.85, 2.0, 1.25), (0.95, 2.1, 0.2), (0.8, 3.2, 1.35), (0.72, 3.3, 0.35), (0.38, 4.5, 0.75), (0.36, 4.5, 0.3))], "hide", 0.12)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.66, 2.2, 0.1), (0.6, 2.3, -0.35), (0.34, 4.1, -0.15), (0.3, 4.05, -0.42))], "skin", 0.08)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.98, 2.5, 1.35), (0.96, 3.1, 1.3), (0.2, 3.5, 1.35), (0.25, 2.5, 1.65), (0.95, 3.0, 1.1))], "skin", 0.06)
    for s in (-1, 1):
        p.pipe([(s * 0.75, 2.2, 1.4), (s * 1.35, 2.1, 2.0), (s * 1.6, 2.4, 2.8), (s * 1.42, 3.0, 3.5)], 0.34, "bone", 8, tip=0.08)
        for y, h in ((4.25, 0.42), (3.85, 0.3), (3.45, 0.3)):
            p.lathe([(0.1, 0), (0, -h)], (s * (0.33 + (4.3 - y) * 0.24), y, 0.42), "bone", 5)
        g.box((0.12, 0.5, 0.2), (s * 0.86, 3.12, 1.02), "white", rot=(0, 0, s * 16), bevel=0)
        # Little gripping claws, tucked up.
        p.pipe([(s * 0.6, 0.6, -0.9), (s * 0.85, 0.9, -1.7), (s * 0.8, 1.6, -1.9)], 0.24, "hide", 6)
        for k in (-1, 0, 1):
            p.lathe([(0.1, 0), (0, 0.5)], (s * 0.8 + k * 0.17, 1.6, -1.9), "bone", 5, rot=(-120, 0, k * -14))
    def puff(at, r):
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r)
        bm.transform(Matrix.Translation(at) @ Matrix.Diagonal((1, 1, 0.86, 1)))
        p.add(bm, "cloud", 0, True)
    for i in range(11):
        a = -0.75 + i / 10 * (math.pi + 1.5)
        puff((1.35 * math.cos(a), 1.35 + rng.uniform(-0.25, 0.3), 0.35 + 1.25 * math.sin(a)), rng.uniform(0.62, 0.88))
    for y, z, r in ((0.3, 1.25, 0.9), (-0.9, 1.05, 0.72), (-1.9, 0.75, 0.5), (0.5, -1.0, 0.6)):
        puff((rng.uniform(-0.2, 0.2), y, z), r)
    # A bolt for a tail and a charge in the chest.
    bolt = [(0, -4.0, 0), (0.5, -4.9, 0.25), (-0.3, -5.3, 0.1), (0.35, -6.4, 0.4)]
    g.pipe(bolt, 0.17, "white", 4, tip=0.2)
    g.pipe([(0.35, -5.1, 0.2), (1.1, -5.7, 0.1), (0.9, -6.3, 0.2)], 0.09, "white", 4)
    g.hull([(0, 2.0, -0.95), (0.42, 1.5, -1.1), (-0.42, 1.5, -1.1), (0, 0.9, -1.15), (0, 1.5, -1.6), (0, 1.5, -0.6)], "white")
    made = [p, g]
    for s, side in ((-1, "Left"), (1, "Right")):
        w, h = Prop("StormwingWing" + side), Prop(f"StormwingWing{side}_Glow")
        wrist = Vector((3.6, 1.5, 1.5))
        tips = [Vector(t) for t in ((9.4, -0.2, 0.7), (8.0, -3.3, 0.0), (5.6, -4.6, -0.3), (2.9, -4.4, -0.2))]
        root = [Vector((0.6, 1.2, 0.4)), Vector((0.5, -2.0, 0.2))]
        turn = lambda v: Vector((v.x * s, v.y, v.z))
        def rib(a, b, bow=0.45):
            return [a.lerp(b, k / 4) + Vector((0, 0, bow * math.sin(math.pi * k / 4))) for k in range(5)]
        ribs = [rib(wrist, t) for t in tips] + [rib(wrist, root[1], 0.1)]
        # Skin between each pair of ribs, scalloped at the back.
        for a, b in zip(ribs, ribs[1:]):
            bm = bmesh.new()
            grid = []
            for layer in (0, -0.07):
                for k in range(5):
                    for j in range(4):
                        u = j / 3
                        q = a[k].lerp(b[k], u)
                        dip = math.sin(math.pi * u) * (k / 4)
                        q = q + (wrist - q) * 0.17 * dip + Vector((0, 0, -0.3 * dip + layer))
                        grid.append(bm.verts.new(turn(q)))
            at = lambda l, k, j: grid[l * 20 + k * 4 + j]
            for k in range(4):
                for j in range(3):
                    for l, flip in ((0, False), (1, True)):
                        quad = [at(l, k, j), at(l, k + 1, j), at(l, k + 1, j + 1), at(l, k, j + 1)]
                        bm.faces.new(quad[::-1] if flip else quad)
            for j in range(3):
                bm.faces.new((at(0, 4, j), at(0, 4, j + 1), at(1, 4, j + 1), at(1, 4, j)))
            bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.001)
            w.add(bm, "skin", 0, True)
        # The patch between shoulder, wrist and flank.
        w.pipe([turn(v) for v in (root[0], Vector((2.0, 1.9, 1.2)), wrist)], 0.34, "hide", 7)
        for i, line in enumerate(ribs[:-1]):
            w.pipe([turn(v) for v in line], 0.2 - i * 0.02, "hide", 5, tip=0.35)
        w.hull([turn(v) for v in (root[0], wrist, root[1], root[0] - Vector((0, 0, 0.12)), wrist - Vector((0, 0, 0.12)), root[1] - Vector((0, 0, 0.12)))], "skin")
        w.lathe([(0.14, 0), (0, 0.9)], turn(wrist), "bone", 5, rot=(-60, 0, 0))
        # Lightning running along the fingers.
        for line in ribs[:3]:
            jag = [turn(line[1].lerp(line[4], k / 6) + Vector((0.16 * (-1) ** k, 0.12 * (-1) ** k, 0.36 + 0.28 * math.sin(math.pi * (0.25 + k / 8))))) for k in range(7)]
            h.pipe(jag, 0.07, "white", 4)
        made += [w, h]
    return made


def stand():
    p, g = Prop("Stand"), Prop("Stand_Glow")
    # A terminal: foot, two legs, and a screen housing leaning back. The game lays the lit
    # screens on both faces, 7.4 x 4 studs, centred 5.3 up and tilted 16 degrees.
    p.box((7.4, 4.6, 0.5), (0, 0, 0.25), "dark", bevel=0.16, taper=(0.94, 0.9))
    p.box((5.4, 3.0, 0.5), (0, -0.1, 0.72), "gun", bevel=0.14, taper=(0.9, 0.86))
    p.box((5.6, 0.18, 0.22), (0, 2.12, 0.5), "hazard", rot=(-10, 0, 0), bevel=0.03)
    p.box((1.5, 1.2, 3.2), (0, -0.35, 2.3), "gun", bevel=0.12, taper=(0.78, 0.8))
    for s in (-1, 1):
        p.box((0.34, 0.9, 3.6), (s * 1.55, -0.3, 2.5), "steel", rot=(0, s * -10, 0), bevel=0.08)
        p.pipe([(s * 0.5, -1.0, 0.9), (s * 0.62, -1.35, 1.8), (s * 0.5, -1.15, 3.0), (s * 0.4, -0.9, 3.6)], 0.12, "rubber")
    p.box((0.8, 0.12, 0.9), (0, 0.32, 2.2), "dark", bevel=0.03)
    g.box((0.5, 0.06, 0.14), (0, 0.39, 2.4), "white", bevel=0)
    g.box((0.5, 0.06, 0.14), (0, 0.39, 2.05), "white", bevel=0)
    tilt = Matrix.Translation((0, 0, 5.3)) @ Matrix.Rotation(math.radians(16), 4, "X")
    q, h = Prop("q"), Prop("h")
    for z in (-2.2, 2.2):
        q.box((8.5, 0.95, 0.44), (0, 0, z), "gun", bevel=0.1)
    for x in (-4.05, 4.05):
        q.box((0.5, 0.95, 4.4), (x, 0, 0), "gun", bevel=0.1)
        q.box((0.36, 1.12, 1.5), (x * 1.05, 0, 0), "dark", bevel=0.08)
        h.box((0.1, 0.5, 3.6), (x * 1.075, 0, 0), "white", bevel=0)
    q.box((8.0, 0.5, 4.3), (0, 0, 0), "dark", bevel=0)
    q.box((3.0, 1.2, 0.5), (0, 0, 2.55), "hazard", bevel=0.1, taper=(0.86, 0.8))
    for x in (-3.4, 3.4):
        q.lathe([(0.2, 2.4), (0.2, 2.6), (0.07, 2.66), (0.05, 3.7), (0, 3.72)], (x, 0, 0), "steel", 8)
    for a, b in ((q, p), (h, g)):
        for ob in a.parts:
            ob.data.transform(tilt)
        b.parts += a.parts
    return [p, g]


def wreck():
    p = Prop("GunWreck")
    rng = random.Random(5)
    # What is left of a gun: cracked mount, split shell, bent barrels.
    p.lathe([(8.2, 0), (8.2, 0.5), (7.5, 0.9), (5.6, 1.0), (5.3, 1.9), (4.4, 2.1), (3.6, 1.3), (0, 1.1)], (0, 0, 0), "char", 20)
    for i in range(10):
        a = i / 10 * 2 * math.pi
        if i not in (3, 7):
            p.lathe([(0.34, 0.9), (0.34, 1.25), (0, 1.35)], (6.5 * math.cos(a), 6.5 * math.sin(a), 0), "burnt", 6)
    # Shell plates peeled outwards, each a curved piece with a torn top edge.
    for i, (a, tall, lean) in enumerate(((0.3, 5.4, 24), (1.45, 3.4, 40), (2.6, 6.2, 14), (3.9, 2.8, 52), (5.1, 4.6, 30))):
        bm = bmesh.new()
        cols, rows, grid = 6, 3, []
        for layer in (0, 0.42):
            for c in range(cols + 1):
                u = c / cols - 0.5
                for r in range(rows + 1):
                    v = r / rows
                    torn = rng.uniform(-0.9, 0.5) if r == rows else 0
                    radius = 4.3 + layer + 1.6 * v * v
                    b = u * 1.05
                    grid.append(bm.verts.new((radius * math.cos(b), radius * math.sin(b), 1.6 + tall * v + torn if layer == 0 or r < rows else grid[c * (rows + 1) + r].co.z)))
        at = lambda l, c, r: grid[l * (cols + 1) * (rows + 1) + c * (rows + 1) + r]
        for c in range(cols):
            for r in range(rows):
                bm.faces.new((at(1, c, r), at(1, c + 1, r), at(1, c + 1, r + 1), at(1, c, r + 1)))
                bm.faces.new((at(0, c, r), at(0, c, r + 1), at(0, c + 1, r + 1), at(0, c + 1, r)))
            bm.faces.new((at(0, c, rows), at(1, c, rows), at(1, c + 1, rows), at(0, c + 1, rows)))
            bm.faces.new((at(0, c, 0), at(0, c + 1, 0), at(1, c + 1, 0), at(1, c, 0)))
        for r in range(rows):
            bm.faces.new((at(0, 0, r), at(1, 0, r), at(1, 0, r + 1), at(0, 0, r + 1)))
            bm.faces.new((at(0, cols, r), at(0, cols, r + 1), at(1, cols, r + 1), at(1, cols, r)))
        pivot = Vector((4.3, 0, 1.6))
        bm.transform(Matrix.Rotation(a, 4, "Z") @ Matrix.Translation(pivot) @ Matrix.Rotation(math.radians(lean), 4, "Y") @ Matrix.Translation(-pivot))
        p.add(bm, "burnt" if i % 2 else "gun")
    # The breech block, thrown over, with its barrels.
    p.box((3.8, 3.2, 2.6), (0.4, -0.3, 2.9), "burnt", rot=(18, -14, 32), bevel=0.25, taper=(0.8, 0.86))
    p.box((1.6, 2.2, 1.4), (-1.5, 1.4, 2.4), "char", rot=(-24, 30, 10), bevel=0.15)
    p.pipe([(1.0, 0.6, 3.0), (3.6, 3.0, 4.4), (6.0, 5.2, 5.0), (7.6, 6.9, 3.9), (8.3, 7.8, 2.2)], 0.62, "gun", 10)
    p.pipe([(-0.6, -0.6, 3.2), (-2.4, -3.2, 5.6), (-3.8, -5.0, 8.0), (-4.2, -5.6, 9.3)], 0.62, "burnt", 10)
    p.lathe([(0.62, 0), (0.86, 0.1), (0.86, 1.2), (0.62, 1.3), (0.4, 1.3), (0.4, 0.6), (0, 0.6)], (-4.12, -5.5, 9.1), "char", 10, rot=(20, -16, 0))
    for i in range(11):
        a, r = rng.uniform(0, 6.28), rng.uniform(5.4, 9.6)
        p.box((rng.uniform(0.8, 2.6), rng.uniform(0.6, 1.8), rng.uniform(0.2, 0.7)), (r * math.cos(a), r * math.sin(a), 0.9 if r < 7.6 else 0.35),
              ("char", "burnt", "gun")[i % 3], rot=(rng.uniform(-40, 40), rng.uniform(-30, 30), rng.uniform(0, 180)), bevel=0.06)
    p.pipe([(-3.0, 2.6, 1.9), (-3.6, 3.6, 3.6), (-5.2, 4.6, 3.8), (-6.4, 5.6, 1.4)], 0.16, "rubber")
    p.pipe([(2.4, -3.0, 1.9), (3.0, -4.0, 4.0), (4.4, -5.0, 4.4)], 0.13, "rubber")
    return [p]


def pad():
    p, g = Prop("RolePad"), Prop("RolePad_Glow")
    # An eight-sided stage to step up on: a lit ring in the floor and a lit skirt.
    t = math.pi / 8
    p.lathe([(8.0, 0), (8.0, 0.34), (7.7, 0.5), (7.2, 0.5), (7.2, 0.86), (6.9, 1.0), (6.05, 1.0), (6.05, 0.9), (5.55, 0.9), (5.55, 1.0), (0, 1.0)], (0, 0, 0), "gun", 8, turn=t, smooth=False)
    g.lathe([(6.0, 0.86), (6.0, 0.97), (5.6, 0.97), (5.6, 0.86)], (0, 0, 0), "white", 8, turn=t, smooth=False)
    g.lathe([(7.23, 0.56), (7.23, 0.76)], (0, 0, 0), "white", 8, turn=t, smooth=False)
    p.lathe([(5.2, 1.0), (5.2, 1.08), (5.0, 1.1), (0, 1.1)], (0, 0, 0), "dark", 8, turn=t, smooth=False)
    for i in range(8):
        a = 2 * math.pi * i / 8
        c, s = math.cos(a), math.sin(a)
        if i % 2 == 0:
            p.box((0.5, 3.0, 0.1), (6.95 * c, 6.95 * s, 0.53), "hazard", rot=(0, 0, math.degrees(a)), bevel=0.02)
        b = a + t
        p.lathe([(0.62, 0.3), (0.62, 1.1), (0.44, 1.35), (0, 1.4)], (7.15 * math.cos(b), 7.15 * math.sin(b), 0), "steel", 8)
        p.box((2.4, 0.14, 0.05), (3.6 * c, 3.6 * s, 1.11), "steel", rot=(0, 0, math.degrees(a)), bevel=0)
    return [p, g]


def board():
    p, g = Prop("InfoBoard"), Prop("InfoBoard_Glow")
    # A notice board; the picture is 16 x 9 studs, its middle 7.6 up, on the +y face.
    for z in (2.72, 12.48):
        p.box((17.6, 0.9, 0.76), (0, 0, z), "gun", bevel=0.14)
    for x in (-8.4, 8.4):
        p.box((0.8, 0.9, 9.4), (x, 0, 7.6), "gun", bevel=0.14)
        p.box((1.15, 1.3, 14.2), (x * 0.86, -0.75, 7.1), "steel", bevel=0.16)
        p.box((2.8, 4.0, 0.6), (x * 0.86, -0.4, 0.3), "dark", bevel=0.16, taper=(0.8, 0.84))
        p.box((0.5, 0.5, 5.2), (x * 0.86, -1.6, 2.4), "steel", rot=(-22, 0, 0), bevel=0.08)
        for z in (3.4, 11.8):
            p.lathe([(0.3, 0), (0.3, 0.12), (0, 0.16)], (x, 0.45, z), "steel", 6, rot=(-90, 0, 0))
        p.box((0.24, 0.24, 1.6), (x * 0.62, 0.5, 13.5), "steel", rot=(-34, 0, 0), bevel=0.04)
        p.box((1.9, 0.7, 0.5), (x * 0.62, 1.05, 14.2), "dark", rot=(-28, 0, 0), bevel=0.1)
        g.box((1.5, 0.5, 0.08), (x * 0.62, 1.16, 13.95), "white", rot=(-28, 0, 0), bevel=0)
    p.box((16.4, 0.4, 9.2), (0, -0.12, 7.6), "dark", bevel=0)
    p.box((6.4, 1.1, 1.3), (0, 0, 13.3), "hazard", bevel=0.16, taper=(0.86, 0.8))
    for z in (4.6, 7.6, 10.6):
        p.box((13.4, 0.5, 0.5), (0, -0.5, z), "steel", bevel=0.07)
    g.box((15.0, 0.12, 0.16), (0, 0.46, 2.72), "white", bevel=0)
    return [p, g]


def button():
    p, g = Prop("ButtonStand"), Prop("ButtonStand_Cap")
    t = math.pi / 8
    p.lathe([(2.6, 0), (2.6, 0.4), (2.3, 0.6), (1.7, 0.7), (1.35, 1.2), (1.35, 2.5), (1.9, 2.95), (2.2, 3.05), (2.2, 3.55), (2.0, 3.7), (1.62, 3.7), (1.62, 3.4), (0, 3.4)],
            (0, 0, 0), "gun", 16, turn=t)
    p.lathe([(2.22, 3.12), (2.3, 3.16), (2.3, 3.42), (2.22, 3.46)], (0, 0, 0), "hazard", 16, turn=t)
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        p.box((0.5, 0.34, 1.9), (1.42 * math.cos(a), 1.42 * math.sin(a), 1.7), "steel", rot=(0, 0, math.degrees(a)), bevel=0.07)
        p.lathe([(0.2, 0.4), (0.2, 0.62), (0, 0.66)], (2.15 * math.cos(a), 2.15 * math.sin(a), 0), "steel", 6)
    g.lathe([(1.52, 3.4), (1.52, 3.95), (1.36, 4.16), (0.8, 4.3), (0, 4.34)], (0, 0, 0), "red", 18)
    return [p, g]


# What a commander carries. The origin is the middle of the fist round the grip.


def grip(p, tilt=-14):
    p.box((0.26, 0.42, 1.0), (0, -0.04, -0.12), "rubber", rot=(tilt, 0, 0), bevel=0.05)
    p.pipe([(0, 0.2, 0.22), (0, 0.55, 0.16), (0, 0.62, 0.36)], 0.045, "steel", 6)


def blaster():
    p, g = Prop("Blaster"), Prop("Blaster_Glow")
    grip(p)
    p.box((0.52, 1.75, 0.56), (0, 0.42, 0.66), "white", bevel=0.1, taper=(0.72, 0.9))
    p.box((0.58, 0.62, 0.5), (0, -0.34, 0.66), "blue", bevel=0.1, taper=(0.8, 0.86))
    p.box((0.3, 0.9, 0.16), (0, 0.5, 0.99), "gun", bevel=0.04)
    p.box((0.12, 0.2, 0.2), (0, -0.4, 1.02), "dark", bevel=0.03)
    p.box((0.4, 0.5, 0.24), (0, 0.85, 0.34), "gun", bevel=0.05)
    p.lathe([(0.2, 0), (0.24, 0.05), (0.24, 0.3), (0.17, 0.34), (0.17, 0.5), (0.25, 0.56), (0.25, 0.78), (0.17, 0.82), (0.12, 0.74), (0, 0.6)], (0, 1.22, 0.66), "gun", 12, rot=(-90, 0, 0))
    for y in (0.1, 0.42, 0.74):
        for s in (-1, 1):
            g.box((0.05, 0.16, 0.26), (s * 0.255, y, 0.66), "white", bevel=0)
    g.lathe([(0.185, 0.38), (0.185, 0.47)], (0, 1.22, 0.66), "white", 12, rot=(-90, 0, 0))
    return [p, g]


def longshot():
    p, g = Prop("Longshot"), Prop("Longshot_Glow")
    grip(p)
    p.box((0.42, 1.9, 0.5), (0, 0.35, 0.6), "gun", bevel=0.09, taper=(0.75, 0.94))
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.17, -0.55, 0.78), (0.17, -0.55, 0.42), (0.2, -1.75, 0.74), (0.2, -1.75, 0.02), (0.18, -1.0, 0.24))], "dark", 0.05)
    p.box((0.44, 0.12, 0.84), (0, -1.8, 0.38), "rubber", bevel=0.03)
    p.box((0.34, 1.35, 0.3), (0, 1.75, 0.55), "dark", bevel=0.06)
    p.box((0.3, 0.36, 0.5), (0, 0.62, 0.22), "steel", rot=(8, 0, 0), bevel=0.05)
    p.lathe([(0.11, 0), (0.11, 1.9), (0.18, 1.94), (0.18, 2.34), (0.12, 2.38), (0.07, 2.3), (0, 2.2)], (0, 1.5, 0.66), "steel", 10, rot=(-90, 0, 0))
    # The sight: a fat tube on two mounts.
    p.lathe([(0.2, 0), (0.22, 0.04), (0.22, 0.34), (0.14, 0.44), (0.14, 0.86), (0.24, 0.98), (0.24, 1.3), (0.2, 1.34), (0.18, 1.26), (0, 1.26)], (0, -0.35, 1.12), "blue", 12, rot=(-90, 0, 0))
    for y in (0.05, 0.62):
        p.box((0.16, 0.16, 0.24), (0, y, 0.92), "steel", bevel=0.03)
    for s in (-1, 1):
        g.box((0.05, 1.05, 0.07), (s * 0.18, 1.75, 0.6), "white", bevel=0)
        g.box((0.05, 0.3, 0.12), (s * 0.2, 0.1, 0.66), "white", bevel=0)
    g.lathe([(0.17, 1.28), (0, 1.29)], (0, -0.35, 1.12), "white", 10, rot=(-90, 0, 0))
    return [p, g]


def launcher():
    p, g = Prop("Launcher"), Prop("Launcher_Glow")
    # Rides on the shoulder: the tube runs well back past the fist.
    grip(p)
    p.box((0.4, 0.9, 0.3), (0, 0.1, 0.42), "gun", bevel=0.06)
    p.lathe([(0.3, 0), (0.56, 0.0), (0.62, 0.1), (0.5, 0.5), (0.42, 0.62), (0.42, 3.5), (0.5, 3.56), (0.5, 4.1), (0.44, 4.14), (0.36, 4.1), (0.36, 3.7), (0, 3.7)], (0, -2.0, 0.92), "blue", 14, rot=(-90, 0, 0))
    for y in (-0.95, 0.35, 1.25):
        p.lathe([(0.42, -0.1), (0.47, -0.07), (0.47, 0.07), (0.42, 0.1)], (0, y, 0.92), "white" if y != 0.35 else "hazard", 14, rot=(-90, 0, 0))
    p.box((0.24, 0.3, 0.8), (0, 1.0, 0.24), "rubber", bevel=0.05)
    p.box((0.3, 0.7, 0.34), (-0.5, 0.5, 1.16), "gun", bevel=0.06)
    p.box((0.34, 0.86, 0.2), (0, -0.55, 0.44), "rubber", bevel=0.06)
    # The nose of the rocket that is loaded.
    p.lathe([(0.3, 3.6), (0.3, 4.05), (0.22, 4.32), (0.1, 4.5), (0, 4.54)], (0, -2.0, 0.92), "red", 12, rot=(-90, 0, 0))
    g.box((0.2, 0.05, 0.2), (-0.5, 0.13, 1.18), "white", bevel=0)
    for s in (-1, 1):
        g.box((0.05, 0.7, 0.08), (s * 0.41, -0.3, 0.92), "white", bevel=0)
    return [p, g]


MAKERS = {"props": (jetpack, rumbler, stormwing, stand, wreck, pad, board, button), "weapons": (blaster, longshot, launcher)}

# How much of the sheet each stud of a prop gets.
DENSITY = {"Blaster": 1.6, "Longshot": 1.6, "Launcher": 1.3, "Jetpack": 2.5, "Rumbler": 0.95, "Stand": 0.8, "GunWreck": 0.4, "RolePad": 0.5, "InfoBoard": 0.42, "ButtonStand": 0.9, "Stormwing": 0.95, "StormwingWingLeft": 0.7, "StormwingWingRight": 0.7}


def material(name):
    color, under, rough, wear, dirt, kind = MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    new, link = t.nodes.new, t.links.new

    def rgba(sock, i=0):
        return [s for s in sock if s.type == "RGBA"][i]

    def mix(a, b, f, how="MIX"):
        n = new("ShaderNodeMix"); n.data_type, n.blend_type = "RGBA", how
        for v, s in ((a, rgba(n.inputs, 0)), (b, rgba(n.inputs, 1)), (f, n.inputs[0])):
            if isinstance(v, bpy.types.NodeSocket): link(v, s)
            else: s.default_value = v
        return rgba(n.outputs)

    def math_(op, a, b=0.0, c=0.0):
        n = new("ShaderNodeMath"); n.operation = op
        for s, v in zip(n.inputs, (a, b, c)):
            if isinstance(v, bpy.types.NodeSocket): link(v, s)
            else: s.default_value = v
        return n.outputs[0]

    def step(v, lo, hi):
        n = new("ShaderNodeMapRange"); n.interpolation_type = "SMOOTHSTEP"; n.clamp = True
        link(v, n.inputs[0]); n.inputs[1].default_value, n.inputs[2].default_value = lo, hi
        return n.outputs[0]

    where = new("ShaderNodeTexCoord").outputs["Object"]
    # Patterns are sized to the prop, so small ones get fine detail.
    size = new("ShaderNodeAttribute"); size.attribute_type, size.attribute_name = "OBJECT", "density"
    scaled = new("ShaderNodeVectorMath"); scaled.operation = "SCALE"
    link(where, scaled.inputs[0]); link(size.outputs["Fac"], scaled.inputs[3])
    where = scaled.outputs[0]

    def noise(scale, detail=4, rough_=0.55):
        n = new("ShaderNodeTexNoise"); link(where, n.inputs["Vector"])
        n.inputs["Scale"].default_value, n.inputs["Detail"].default_value, n.inputs["Roughness"].default_value = scale, detail, rough_
        return n.outputs[0]

    inverse = math_("DIVIDE", 1.0, size.outputs["Fac"])
    geo = new("ShaderNodeNewGeometry")
    bevel = new("ShaderNodeBevel"); bevel.samples = 6
    link(math_("MULTIPLY", inverse, 0.11 if kind == "rock" else 0.075), bevel.inputs["Radius"])
    dot = new("ShaderNodeVectorMath"); dot.operation = "DOT_PRODUCT"
    link(bevel.outputs[0], dot.inputs[0]); link(geo.outputs["True Normal"], dot.inputs[1])
    corner = math_("SUBTRACT", 1.0, dot.outputs["Value"])
    ao = new("ShaderNodeAmbientOcclusion"); ao.samples = 12
    link(math_("MULTIPLY", inverse, 1.5), ao.inputs["Distance"])
    shut = math_("SUBTRACT", 1.0, ao.outputs["AO"])
    big, fine = noise(0.55), noise(3.6, 5, 0.65)

    base = rgb(color)
    tone = lambda k: tuple(min(1, c * k) for c in base[:3]) + (1,)
    c = mix(tone(0.78), tone(1.18), step(big, 0.32, 0.68))
    if kind == "hazard":
        s = new("ShaderNodeSeparateXYZ"); link(where, s.inputs[0])
        slant = math_("ADD", math_("ADD", s.outputs[0], s.outputs[1]), s.outputs[2])
        stripe = math_("GREATER_THAN", math_("PINGPONG", math_("MULTIPLY", slant, 1.0), 0.5), 0.25)
        c = mix(c, rgb("23262c"), stripe)
    if kind == "burnt":
        c = mix(c, rgb(under), math_("MULTIPLY", step(noise(1.3, 5, 0.6), 0.52, 0.66), 0.6))
        c = mix(c, rgb("141314"), step(noise(0.8, 4), 0.5, 0.7))
    if kind == "rock":
        c = mix(c, rgb("6f7a3c"), math_("MULTIPLY", step(noise(0.9, 4), 0.56, 0.66), 0.7))
    # Paint rubs off where corners stick out, more in some places than others.
    rub = math_("MULTIPLY", step(math_("ADD", corner, math_("MULTIPLY", math_("SUBTRACT", fine, 0.5), 0.16)), 0.05, 0.13), wear)
    c = mix(c, rgb(under), rub)
    if kind == "paint":
        c = mix(c, rgb(under), math_("MULTIPLY", step(noise(5.5, 3, 0.7), 0.7, 0.74), 0.5))
    if kind == "hide":
        v = new("ShaderNodeTexVoronoi"); v.feature = "DISTANCE_TO_EDGE"; link(where, v.inputs["Vector"]); v.inputs["Scale"].default_value = 2.1
        c = mix(c, tone(0.45), math_("MULTIPLY", math_("SUBTRACT", 1.0, step(v.outputs["Distance"], 0.0, 0.09)), 0.55))
    up = new("ShaderNodeSeparateXYZ"); link(geo.outputs["Normal"], up.inputs[0])
    c = mix(c, (1, 1, 1, 1), math_("MULTIPLY", step(up.outputs[2], 0.2, 1.0), 0.09))
    grime = math_("MULTIPLY", step(math_("ADD", shut, math_("MULTIPLY", math_("SUBTRACT", fine, 0.5), 0.25)), 0.12, 0.8), dirt)
    c = mix(c, tuple(x * 0.12 for x in base[:3]) + (1,), grime)
    c = mix(c, tuple(x * 0.4 for x in base[:3]) + (1,), math_("MULTIPLY", step(up.outputs[2], -0.1, -0.9), 0.4))

    height = math_("MULTIPLY", fine, 1.0 if kind in ("rock", "burnt") else 0.12)
    if kind == "rock":
        v = new("ShaderNodeTexVoronoi"); v.feature = "F1"; link(where, v.inputs["Vector"]); v.inputs["Scale"].default_value = 1.6
        height = math_("ADD", height, math_("MULTIPLY", v.outputs["Distance"], 1.1))
    if kind == "hide":
        height = math_("ADD", height, math_("MULTIPLY", step(v.outputs["Distance"], 0.0, 0.12), 0.45))
    if kind == "cloud":
        height = math_("MULTIPLY", big, 1.4)
    if kind == "paint":
        height = math_("SUBTRACT", height, math_("MULTIPLY", rub, 0.18))
    bump = new("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.55
    link(math_("MULTIPLY", inverse, 0.09), bump.inputs["Distance"]); link(height, bump.inputs["Height"]); link(bevel.outputs[0], bump.inputs["Normal"])
    r = math_("ADD", math_("ADD", rough, math_("MULTIPLY", grime, 0.35)), math_("MULTIPLY", math_("SUBTRACT", fine, 0.5), 0.3))
    if kind == "paint":
        r = math_("SUBTRACT", r, math_("MULTIPLY", rub, 0.12))

    final = new("ShaderNodeOutputMaterial")
    if job == "C":
        e = new("ShaderNodeEmission"); link(c, e.inputs[0]); link(e.outputs[0], final.inputs[0])
    elif job == "R":
        e = new("ShaderNodeEmission"); link(r, e.inputs[0]); link(e.outputs[0], final.inputs[0])
    else:
        b = new("ShaderNodeBsdfDiffuse"); link(bump.outputs[0], b.inputs["Normal"]); link(b.outputs[0], final.inputs[0])
    return m


def settings():
    scene = bpy.context.scene
    scene.render.engine, scene.cycles.device = "CYCLES", "CPU"
    scene.render.threads_mode, scene.render.threads = "FIXED", 5
    return scene


def finished(kind="_Body"):
    return [o for o in bpy.data.objects if o.type == "MESH" and o.get("sheet") == (kind == "_Body")]


if job == "build":
    bpy.ops.wm.read_homefile(use_empty=True)
    for name in MATS:
        bpy.data.materials.new(name)
    bodies, manifest = [], {}
    for make in MAKERS[SET]:
        for prop in make():
            ob = prop.done()
            plain = "_" in prop.name
            me = ob.data
            lo = [min(v.co[i] for v in me.vertices) for i in range(3)]
            hi = [max(v.co[i] for v in me.vertices) for i in range(3)]
            ob["sheet"] = not plain
            ob["density"] = float(DENSITY[prop.name.split("_")[0]])
            manifest[prop.name] = dict(
                size=[hi[0] - lo[0], hi[2] - lo[2], hi[1] - lo[1]],
                center=[(hi[0] + lo[0]) / 2, (hi[2] + lo[2]) / 2, -(hi[1] + lo[1]) / 2],
                sheet=not plain, tris=sum(len(f.vertices) - 2 for f in me.polygons))
            if not plain:
                bodies.append(ob)
            say(prop.name, manifest[prop.name]["tris"])
    for x in bpy.context.scene.objects:
        x.select_set(x in bodies)
    bpy.context.view_layer.objects.active = bodies[0]
    for ob in bodies:
        ob.data.transform(Matrix.Scale(ob["density"], 4))
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(50), island_margin=0.002, area_weight=0.0, correct_aspect=False, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=0.0022, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    for ob in bodies:
        ob.data.transform(Matrix.Scale(1 / ob["density"], 4))
    json.dump(manifest, open(os.path.join(out, f"{SET}.json"), "w"), indent=1)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    say("total", sum(m["tris"] for m in manifest.values()))

elif job in ("C", "N", "R"):
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    scene = settings()
    scene.cycles.samples = 8 if job == "C" else 6
    old = {m.name: m for m in bpy.data.materials}
    fresh = {}
    for name, m in old.items():
        if name in MATS:
            m.name = name + "_old"
            fresh[name + "_old"] = material(name)
    bodies = finished()
    image = bpy.data.images.new("bake", SIZE, SIZE, alpha=True, float_buffer=False)
    image.generated_color = (0, 0, 0, 0)
    if job != "C":
        image.colorspace_settings.name = "Non-Color"
    for m in fresh.values():
        n = m.node_tree.nodes.new("ShaderNodeTexImage"); n.image = image; m.node_tree.nodes.active = n
    for ob in bodies:
        for s in ob.material_slots:
            s.material = fresh[s.material.name]
    for ob in bpy.data.objects:
        ob.hide_render = ob not in bodies
    # Each on its own spot, so they do not shade each other.
    for i, ob in enumerate(bodies):
        ob.location = (i * 60, 0, 0)
    scene.render.bake.margin = 0
    for i, ob in enumerate(bodies):
        for x in bpy.data.objects:
            x.select_set(x == ob)
        bpy.context.view_layer.objects.active = ob
        scene.render.bake.use_clear = i == 0
        bpy.ops.object.bake(type="NORMAL" if job == "N" else "EMIT")
        say(job, ob.name)
    # Colour is spread past the edges here: Blender does it one prop at a time, over its neighbours.
    import numpy as np
    data = np.empty(SIZE * SIZE * 4, np.float32); image.pixels.foreach_get(data); data = data.reshape(SIZE, SIZE, 4)
    have = data[..., 3] > 0.5
    say("covered", f"{have.mean():.0%}")
    flat = data[have].mean(0)
    for _ in range(10):
        for step in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            near = np.roll(have, step, (0, 1)) & ~have
            data[near] = np.roll(data, step, (0, 1))[near]
            have = have | near
    data[~have] = flat
    data[..., 3] = 1
    final = bpy.data.images.new("final", SIZE, SIZE, alpha=False)
    final.colorspace_settings.name = image.colorspace_settings.name
    final.pixels.foreach_set(data.ravel())
    final.filepath_raw, final.file_format = os.path.join(out, f"{TITLE}_{job}.png"), "PNG"
    final.save()

else:
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    m = bpy.data.materials.new("Props")
    m.use_nodes = True
    t = m.node_tree
    bsdf = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")

    def tex(kind, data=True):
        n = t.nodes.new("ShaderNodeTexImage")
        n.image = bpy.data.images.load(os.path.join(out, f"{TITLE}_{kind}.png"))
        if data:
            n.image.colorspace_settings.name = "Non-Color"
        return n.outputs[0]

    t.links.new(tex("C", False), bsdf.inputs["Base Color"])
    nm = t.nodes.new("ShaderNodeNormalMap"); t.links.new(tex("N"), nm.inputs["Color"]); t.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    sep = t.nodes.new("ShaderNodeSeparateColor"); t.links.new(tex("R"), sep.inputs[0]); t.links.new(sep.outputs[1], bsdf.inputs["Roughness"])
    glow = bpy.data.materials.new("Glow")
    glow.use_nodes = True
    g = next(n for n in glow.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    g.inputs["Base Color"].default_value = g.inputs["Emission Color"].default_value = rgb("35e1d3")
    g.inputs["Emission Strength"].default_value = 1.5
    everything = [o for o in bpy.data.objects if o.type == "MESH"]
    for ob in everything:
        ob.data.materials.clear()
        ob.data.materials.append(m if ob["sheet"] else glow)
        ob.data.polygons.foreach_set("material_index", [0] * len(ob.data.polygons))
    if job == "pack":
        # Each mesh centred on its own box, as Roblox will have it; the manifest says where that is.
        for ob in everything:
            lo = Vector([min(v.co[i] for v in ob.data.vertices) for i in range(3)])
            hi = Vector([max(v.co[i] for v in ob.data.vertices) for i in range(3)])
            ob.data.transform(Matrix.Translation(-(lo + hi) / 2))
            ob.select_set(True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(out, f"{TITLE}.glb"), export_format="GLB", use_selection=True)
        say("packed")
    else:
        scene = settings()
        scene.cycles.samples, scene.cycles.use_denoising = 16, True
        scene.render.resolution_x, scene.render.resolution_y = 1500, 900
        scene.view_settings.view_transform = "Standard"
        w = bpy.data.worlds.new("w"); scene.world = w; w.use_nodes = True
        bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
        bg.inputs[0].default_value, bg.inputs[1].default_value = (0.5, 0.66, 0.9, 1), 0.8
        sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy, sun.data.angle = 3.2, 0.03
        sun.rotation_euler = (math.radians(-48), 0, math.radians(-30)); scene.collection.objects.link(sun)
        # The small ones are shown larger than life.
        places = {"Blaster": (13, 20, 7, 7, 60), "Longshot": (0, 12, 17, 5, 60), "Launcher": (-14, 18, 6, 5, 60), "Jetpack": (-14, 10, 4.2, 3.2, 200), "Rumbler": (-5.5, 10, 3.2, 1, 20), "Stand": (6, 7, 0, 1, 0), "ButtonStand": (15, 10, 0, 1, 0),
                  "GunWreck": (-20, -10, 0, 1, 0), "RolePad": (1, -9, 0, 1, 0), "InfoBoard": (21, -10, 0, 1, -8),
                  "Stormwing": (-2, 0, 11, 1, 24), "StormwingWingLeft": (-2, 0, 11, 1, 24), "StormwingWingRight": (-2, 0, 11, 1, 24)}
        for ob in everything:
            x, y, z, k, turn = places[ob.name.split("_")[0]]
            ob.location, ob.scale, ob.rotation_euler = (x, y, z), (k, k, k), (0, 0, math.radians(turn))
        ground = bpy.data.meshes.new("g"); ground.from_pydata([(-300, -300, 0), (300, -300, 0), (300, 300, 0), (-300, 300, 0)], [], [(0, 1, 2, 3)])
        scene.collection.objects.link(bpy.data.objects.new("g", ground))
        cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); cam.data.lens = 40; scene.collection.objects.link(cam); scene.camera = cam
        cam.location = (0, 54, 22); cam.rotation_euler = (Vector((0, -2, 6)) - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(out, f"{TITLE}_shot.png")
        bpy.ops.render.render(write_still=True)
        say("rendered")
