"""Builds the hero props (jetpack, rock mob, factory stand, gun wreck and the lobby's pads,
boards and button) on one shared texture sheet.

    blender -b --python props.py -- OUT_DIR JOB

JOB is `build` (meshes, layout, manifest), then `C`, `N` and `R` to bake one map each, then
`pack` for the GLB and `shots` for the preview. The maps do not depend on each other.
SET=weapons in the environment makes what commanders carry instead, and SET=arsenal the buggy,
the parts that upgraded guns and evolved kaiju grow, and the bomber, and SET=site the machines and
broken stone of the quarry, each on a sheet of its own.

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
    "yellow": ("dc9a22", "8a929a", 0.5, 0.65, 0.65, "paint"),
    "sandstone": ("a98a62", "d8c3a0", 0.9, 0.7, 0.7, "cut"),
    "basalt": ("5a5450", "9c9186", 0.86, 0.75, 0.75, "rock"),
}


class Prop:
    def __init__(self, name):
        self.name, self.parts = name, []

    def add(self, bm, mat, bevel=0.0, smooth=False):
        if bevel:
            bm.normal_update()  # A turned box still has its old normals, and the bevel would go outwards.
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


def ring_wall(p, mat, r0, r1, h0, h1, a0, a1, lean=0.0, bevel=0.1, steps=6):
    """A curved slab standing on a circle, from angle a0 to a1."""
    bm = bmesh.new()
    cols = []
    for i in range(steps + 1):
        a = a0 + (a1 - a0) * i / steps
        c, s = math.cos(a), math.sin(a)
        cols.append([bm.verts.new((r * c, r * s, z)) for r, z in ((r0, h0), (r1, h0), (r1 - lean, h1), (r0 - lean, h1))])
    for x, y in zip(cols, cols[1:]):
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((x[i], y[i], y[j], x[j]))
    bm.faces.new(cols[0]); bm.faces.new(cols[-1][::-1])
    return p.add(bm, mat, bevel)


def buggy():
    """Stands on its wheels at z = 0. The wheels are props of their own, so they can turn."""
    p, g = Prop("Buggy"), Prop("Buggy_Glow")
    # Tub and floor, narrow at the nose.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((2.5, 4.6, 1.5), (2.7, -4.9, 1.5), (2.9, 3.4, 2.5), (3.05, -4.6, 2.6), (1.9, 6.3, 1.8), (1.8, 6.4, 2.4))], "blue", 0.16)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((2.35, 2.2, 2.4), (2.2, 5.9, 2.3), (2.1, 2.3, 3.5), (1.75, 5.7, 2.75))], "blue", 0.14)
    p.box((1.1, 3.0, 0.1), (0, 4.1, 3.2), "white", rot=(-11.5, 0, 0), bevel=0.02)
    p.box((1.5, 0.9, 0.3), (0, 3.4, 3.5), "dark", rot=(-11, 0, 0), bevel=0.06)
    # Cockpit well, seats and wheel.
    p.box((4.4, 4.0, 0.3), (0, -0.4, 2.7), "dark", bevel=0.05)
    for s in (-1, 1):
        p.box((1.6, 1.6, 0.5), (s * 1.1, -0.6, 3.0), "rubber", bevel=0.15)
        p.box((1.6, 0.5, 2.0), (s * 1.1, -1.55, 4.0), "rubber", rot=(-12, 0, 0), bevel=0.16, taper=(0.8, 0.9))
        p.box((1.3, 0.12, 0.3), (s * 1.1, -1.22, 4.6), "red", rot=(-12, 0, 0), bevel=0.02)
        # Sills, door bars.
        p.box((0.5, 4.6, 0.7), (s * 2.75, -0.4, 2.75), "gun", bevel=0.1)
        p.pipe([(s * 2.75, 2.1, 3.0), (s * 2.8, 0.6, 3.75), (s * 2.75, -1.9, 3.9)], 0.13, "steel", 8)
    p.lathe([(0.52, 0), (0.6, 0.06), (0.52, 0.12), (0.44, 0.06)], (-1.1, 1.15, 3.95), "rubber", 14, rot=(62, 0, 0))
    p.pipe([(-1.1, 1.15, 3.95), (-1.1, 1.9, 3.5)], 0.08, "steel", 6)
    # Roll cage.
    for s in (-1, 1):
        p.pipe([(s * 2.35, 2.3, 3.3), (s * 2.05, 0.9, 6.0), (s * 2.05, -2.0, 6.25), (s * 2.5, -4.4, 2.8)], 0.17, "steel", 8)
        p.pipe([(s * 2.05, -1.9, 6.25), (s * 2.45, -2.1, 2.8)], 0.15, "steel", 8)
        p.pipe([(s * 2.05, -1.9, 6.1), (-s * 2.35, -2.05, 3.2)], 0.1, "steel", 6)
    for y, z in ((0.9, 6.0), (-0.5, 6.18), (-2.0, 6.25)):
        p.pipe([(-2.05, y, z), (2.05, y, z)], 0.15, "steel", 8)
    p.box((3.6, 2.5, 0.12), (0, -0.55, 6.32), "blue", rot=(-3, 0, 0), bevel=0.05)
    # Lamps on the roof bar and the nose.
    p.box((3.3, 0.35, 0.5), (0, 1.0, 6.4), "dark", bevel=0.06)
    for x in (-1.15, -0.4, 0.4, 1.15):
        g.lathe([(0.21, 0), (0, 0.05)], (x, 1.18, 6.4), "white", 10, rot=(-90, 0, 0))
    for s in (-1, 1):
        p.lathe([(0.5, -0.3), (0.56, 0), (0.48, 0.12)], (s * 1.45, 5.75, 3.0), "dark", 12, rot=(-90, 0, 0))
        g.lathe([(0.42, 0.06), (0, 0.16)], (s * 1.45, 5.75, 3.0), "white", 12, rot=(-90, 0, 0))
        g.box((0.7, 0.08, 0.26), (s * 1.9, -5.03, 2.35), "white", bevel=0)
    # Engine out the back, with pipes and a spare wheel.
    p.box((2.6, 2.0, 1.5), (0, -3.6, 3.5), "gun", bevel=0.18)
    for s in (-1, 1):
        for y in (-3.1, -3.6, -4.1):
            p.box((0.7, 0.32, 0.8), (s * 0.85, y, 4.4), "steel", rot=(0, s * 18, 0), bevel=0.05)
        p.pipe([(s * 1.4, -3.4, 3.7), (s * 1.9, -4.4, 3.8), (s * 1.75, -5.6, 4.4)], 0.23, "brass", 8)
        # Mudguards over all four wheels, and the arms that hold them.
        for y in (3.75, -3.6):
            bm = bmesh.new()
            cols = []
            for i in range(8):
                a = math.radians(18 + i / 7 * 144)
                cols.append([bm.verts.new((s * x, y + r * math.cos(a), 1.75 + r * math.sin(a))) for x, r in ((2.75, 2.3), (4.5, 2.3), (4.5, 2.12), (2.75, 2.12))])
            for u, v in zip(cols, cols[1:]):
                for k in range(4):
                    m = (k + 1) % 4
                    bm.faces.new((u[k], v[k], v[m], u[m]))
            bm.faces.new(cols[0]); bm.faces.new(cols[-1][::-1])
            p.add(bm, "white", 0)
            for dy in (-0.7, 0.7):
                p.pipe([(s * 2.3, y + dy, 2.0), (s * 3.3, y, 1.75)], 0.13, "steel", 6)
            p.lathe([(0.26, 0), (0.26, 1.5)], (s * 2.7, y, 2.0), "brass", 8, rot=(0, s * -14, 0))
    p.pipe([(-2.2, 6.2, 1.6), (-1.2, 7.0, 1.7), (1.2, 7.0, 1.7), (2.2, 6.2, 1.6)], 0.2, "steel", 8)
    p.box((2.4, 0.4, 0.2), (0, 6.75, 1.35), "hazard", bevel=0.04)
    p.pipe([(1.9, -4.3, 3.0), (1.95, -4.5, 6.6), (1.95, -4.9, 8.6)], 0.05, "rubber", 5)
    p.hull([(1.95, -4.9, 8.6), (1.95, -4.85, 7.8), (1.95, -6.2, 8.1), (2.0, -4.9, 8.6), (2.0, -4.85, 7.8), (2.0, -6.2, 8.1)], "hazard", 0)
    # The wheel turns about X.
    w = Prop("BuggyWheel")
    w.lathe([(1.0, -0.72), (1.45, -0.78), (1.66, -0.6), (1.7, 0), (1.66, 0.6), (1.45, 0.78), (1.0, 0.72)], (0, 0, 0), "rubber", 22, rot=(0, 90, 0))
    for i in range(16):
        a = i / 16 * 2 * math.pi
        for side in (-1, 1):
            b = a + side * 0.1
            w.box((0.72, 0.34, 0.2), (side * 0.4, 1.68 * math.cos(b), 1.68 * math.sin(b)), "rubber", rot=(math.degrees(b) - 90, 0, side * 22), bevel=0.03)
    for side in (-1, 1):
        w.lathe([(1.12, 0.7), (1.12, 0.84), (1.0, 0.86), (0.94, 0.76), (0, 0.76)], (0, 0, 0), "steel", 20, rot=(0, side * 90, 0))
        w.lathe([(0.36, 0.7), (0.36, 0.98), (0.2, 1.08), (0, 1.08)], (0, 0, 0), "brass", 8, rot=(0, side * 90, 0))
        for i in range(5):
            a = i / 5 * 2 * math.pi
            w.box((0.2, 0.36, 0.72), (side * 0.84, 0.62 * -math.sin(a), 0.62 * math.cos(a)), "white", rot=(math.degrees(a), 0, 0), bevel=0.04)
    return [p, g, w]


def gun_armour():
    """Round a gun once it has been upgraded: a wall of plates, and later a pair of coils."""
    p, g = Prop("GunArmour"), Prop("GunArmour_Glow")
    ring_wall(p, "dark", 9.9, 12.0, 0, 1.0, 0, 2 * math.pi, bevel=0, steps=36)
    for i in range(6):
        a = math.radians(i * 60 + 30)
        half = math.radians(24)
        front = i == 1
        top = 4.2 if front else 7.0 if i in (0, 2) else 8.2
        ring_wall(p, "gun", 10.6, 11.7, 0.9, top, a - half, a + half, lean=-0.8, bevel=0.14)
        ring_wall(p, "white", 11.75, 12.05, 2.0, top - 1.0, a - half * 0.72, a + half * 0.72, lean=-0.75, bevel=0.06)
        ring_wall(p, "hazard", 11.4, 12.4, 1.0, 1.7, a - half * 0.9, a + half * 0.9, lean=0, bevel=0.05)
        ring_wall(g, "white", 12.0, 12.35, top * 0.52, top * 0.52 + 0.5, a - half * 0.5, a + half * 0.5, lean=-0.4, bevel=0, steps=4)
        # Struts behind, and a bolt at each corner.
        c, s = math.cos(a), math.sin(a)
        p.pipe([(9.6 * c, 9.6 * s, 0.8), (10.9 * c, 10.9 * s, top * 0.7)], 0.35, "steel", 6)
        for d in (-0.8, 0.8):
            for h in (2.6, top - 1.5):
                b = a + half * d * 0.75
                r = 12.0 + 0.8 * (h / top)
                p.lathe([(0.26, 0), (0.26, 0.16), (0, 0.24)], (r * math.cos(b), r * math.sin(b), h), "brass", 6, rot=(0, 90, math.degrees(b)))
    c, k = Prop("GunCoils"), Prop("GunCoils_Glow")
    for s in (-1, 1):
        x, y = s * 9.4, -8.2
        c.lathe([(2.5, 0), (2.5, 1.2), (1.7, 2.0), (1.2, 2.4), (1.2, 13.0), (1.6, 13.3), (1.6, 14.0), (0.9, 14.6), (0, 14.6)], (x, y, 0), "gun", 12)
        for j in range(5):
            z = 3.6 + j * 2.0
            c.lathe([(1.3, z - 0.35), (2.3 - j * 0.12, z - 0.2), (2.3 - j * 0.12, z + 0.2), (1.3, z + 0.35)], (x, y, 0), "brass", 14)
            k.lathe([(1.32, z + 0.55), (1.75, z + 0.75), (1.75, z + 1.25), (1.32, z + 1.45)], (x, y, 0), "white", 14)
        k.lathe([(0, 14.6), (0.9, 15.0), (1.3, 16.0), (0.9, 17.0), (0, 17.4)], (x, y, 0), "white", 12)
        for a in (0.6, 2.7, 4.8):
            c.pipe([(x + 1.3 * math.cos(a), y + 1.3 * math.sin(a), 13.8), (x + 2.1 * math.cos(a), y + 2.1 * math.sin(a), 15.6), (x + 1.2 * math.cos(a), y + 1.2 * math.sin(a), 17.9)], 0.26, "steel", 6, tip=0.3)
        c.pipe([(x, y, 2.2), (x * 0.8, y * 0.5, 4.2), (x * 0.45, y * 0.2, 5.2)], 0.45, "rubber", 8)
        c.box((3.4, 3.4, 0.9), (x, y, 0.45), "hazard", bevel=0.12)
    return [p, g, c, k]


def shard(p, at, tip, wide, mat, rng, sides=5):
    """A crystal or a broken spike, from a base to a point."""
    at, tip = Vector(at), Vector(tip)
    d = (tip - at)
    u = d.cross(Vector((0.21, 0.37, 0.9))).normalized()
    w = d.normalized().cross(u)
    points = [tip + u * wide * 0.06, tip - u * wide * 0.06, tip + w * wide * 0.07]
    for k in range(sides):
        a = 2 * math.pi * k / sides + rng.uniform(-0.2, 0.2)
        points.append(at + (u * math.cos(a) + w * math.sin(a)) * wide * 0.36)
        points.append(at + d * rng.uniform(0.5, 0.68) + (u * math.cos(a) + w * math.sin(a)) * wide * rng.uniform(0.42, 0.52))
    p.hull(points, mat, 0.04)


def growths():
    """What an evolved kaiju grows, one kind for each upgrade. Units are the 4x avatar's."""
    rng = random.Random(8)
    # Seismic Smash: a mace of stone over the fist.
    a, ag = Prop("GrowthFist"), Prop("GrowthFist_Glow")
    for x, y, z, tx, ty, tz, w in ((-2.0, 1.6, 0.2, -3.0, 5.6, -0.6, 2.4), (0.1, 2.2, 0.3, 0.1, 7.0, -0.5, 2.9), (2.1, 1.6, 0.2, 3.2, 5.5, -0.7, 2.4), (-2.7, 0.0, 0.5, -5.6, 1.6, 0.6, 2.2), (2.7, 0.0, 0.5, 5.6, 1.6, 0.6, 2.2)):
        shard(a, (x, y, z), (tx, ty, tz), w, "bone", rng)
    a.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((3.0, 2.0, 0.6), (3.3, -1.6, 0.7), (2.2, 2.4, 2.2), (2.6, -1.8, 2.5), (1.0, 3.0, 1.2), (2.9, 0.0, -0.6))], "stone", 0.12)
    for x in (-1.3, 0, 1.3):
        ag.box((0.42, 3.4, 0.4), (x, 0.4, 2.32), "white", rot=(-2, 0, x * 6), bevel=0)
    # Focused Power: tall crystals down the back.
    b, bg = Prop("GrowthCrystal"), Prop("GrowthCrystal_Glow")
    b.hull([(3.0 * math.cos(t), 2.3 * math.sin(t), h) for t in (0, 1, 2, 3.1, 4.1, 5.2) for h in (-1.2, 0.5)] + [(0, 0, 1.4)], "basalt", 0.12)
    for x, y, tx, ty, tz, w in ((0, 0, 0.4, -2.6, 11.5, 3.1), (-1.6, 0.6, -3.6, -0.8, 7.6, 2.3), (1.7, 0.4, 3.9, -1.2, 8.4, 2.4), (0.4, 1.4, 0.9, 2.2, 5.6, 1.9), (-0.6, -1.4, -1.4, -4.6, 6.2, 2.0)):
        shard(bg, (x, y, 0), (tx, ty, tz), w, "white", rng, 6)
    # Mineral Hide: three slabs of rock, one lapping over the next. Outside is +X.
    c = Prop("GrowthPlate")
    for i, (z, wide, tall, out_) in enumerate(((-3.1, 5.4, 4.2, 0.2), (0.0, 6.6, 4.6, 0.9), (3.3, 7.6, 5.0, 1.6))):
        points = []
        for y, zz, x in ((-0.5, -0.5, 0.0), (0.5, -0.5, 0.0), (-0.42, 0.5, 0.2), (0.42, 0.5, 0.2), (-0.24, -0.62, 0.9), (0.26, -0.6, 0.9), (0.0, 0.1, 1.7), (-0.2, 0.55, 1.2), (0.22, 0.52, 1.2)):
            for t in (0, 0.9):
                points.append((out_ + x * 1.1 + t, y * wide + rng.uniform(-0.2, 0.2), z + zz * tall + rng.uniform(-0.2, 0.2)))
        c.hull(points, ("basalt", "stone", "basalt")[i], 0.14)
    shard(c, (3.0, 1.1, 4.4), (5.0, 1.9, 8.4), 2.2, "stone", rng)
    shard(c, (3.0, -1.3, 4.2), (4.8, -2.4, 7.2), 1.9, "basalt", rng)
    # Core Feast: a stolen reactor, held in ribs. Out of the body is +Y.
    d, dg = Prop("GrowthCore"), Prop("GrowthCore_Glow")
    d.lathe([(3.6, -0.6), (3.7, 0.5), (3.0, 1.1), (2.6, 0.7), (2.6, -0.6)], (0, 0, 0), "gun", 18, rot=(-90, 0, 0))
    dg.lathe([(2.6, 0.2), (2.2, 1.3), (1.2, 2.0), (0, 2.2)], (0, 0, 0), "white", 16, rot=(-90, 0, 0))
    for i in range(6):
        t = math.radians(i * 60 + 30)
        co, si = math.cos(t), math.sin(t)
        d.pipe([(4.4 * co, -0.4, 4.4 * si), (3.9 * co, 1.5, 3.9 * si), (2.5 * co, 2.7, 2.5 * si), (1.2 * co, 2.9, 1.2 * si)], 0.62, "bone", 7, tip=0.2)
    # Titanic Stride: blades swept back off the calf. Back is -Y.
    e, eg = Prop("GrowthSpur"), Prop("GrowthSpur_Glow")
    for z, reach, rise, w in ((2.0, 7.2, 4.8, 2.5), (-0.4, 6.0, 2.6, 2.2), (-2.6, 4.4, 1.0, 1.8)):
        e.hull([(x, y, h) for x in (-0.42, 0.42) for y, h in ((0.6, z - w * 0.5), (0.6, z + w * 0.55), (-reach * 0.55, z + rise * 0.55 + w * 0.42))] + [(0, -reach, z + rise)], "bone", 0.08)
        for s in (-1, 1):
            eg.hull([(s * (0.44 + t), y, h) for t in (0, 0.1) for y, h in ((-0.2, z - 0.25), (-0.2, z + 0.25), (-reach * 0.68, z + rise * 0.66 + 0.1), (-reach * 0.62, z + rise * 0.62 + 0.35))], "white", 0)
    e.box((2.3, 1.5, 7.4), (0, 0.7, -0.2), "basalt", bevel=0.3, taper=(0.8, 0.9))
    # Skybreaker Pulse: forked rods that stand up off the shoulders.
    f, fg = Prop("GrowthRod"), Prop("GrowthRod_Glow")
    f.lathe([(2.1, -0.8), (2.2, 0.6), (1.3, 1.6), (0.9, 2.2), (0.7, 8.0), (1.0, 8.4), (1.0, 9.0), (0, 9.3)], (0, 0, 0), "basalt", 9)
    for i in range(3):
        t = i * 2.0944 + 0.5
        co, si = math.cos(t), math.sin(t)
        f.pipe([(0.6 * co, 0.6 * si, 8.6), (2.2 * co, 2.2 * si, 10.2), (2.3 * co, 2.3 * si, 12.0), (1.1 * co, 1.1 * si, 14.0)], 0.42, "bone", 6, tip=0.15)
    for z in (3.2, 4.8, 6.4):
        fg.lathe([(0.8, z - 0.2), (1.45, z - 0.1), (1.45, z + 0.1), (0.8, z + 0.2)], (0, 0, 0), "white", 12)
    fg.lathe([(0, 10.0), (0.9, 10.5), (1.15, 11.3), (0.9, 12.1), (0, 12.6)], (0, 0, 0), "white", 10)
    return [a, ag, b, bg, c, d, dg, e, eg, f, fg]


def bomber():
    """Comes in from off the map: a fat body, long wings and four engines."""
    p, g = Prop("Bomber"), Prop("Bomber_Glow")
    along = (-90, 0, 0)
    p.lathe([(0, -21), (0.7, -20.6), (1.5, -15), (2.7, -7), (3.1, 0), (3.1, 9), (2.8, 13), (1.9, 16), (0.9, 17.6), (0, 18)], (0, 0, 0), "white", 20, rot=along)
    p.lathe([(3.13, -1.5), (3.2, -1.2), (3.2, 1.2), (3.13, 1.5)], (0, 0, 0), "red", 20, rot=along)
    # Cockpit glass, bomb doors, a stripe.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.5, 11.0, 2.4), (1.0, 15.4, 1.9), (1.0, 11.5, 3.6), (0.8, 13.6, 3.3), (1.7, 9.0, 2.6), (0.7, 8.8, 3.3))], "dark", 0.1)
    p.box((2.6, 10, 0.5), (0, 0, -2.9), "gun", bevel=0.12)
    p.box((0.12, 10.1, 0.56), (0, 0, -2.92), "dark", bevel=0)
    for s in (-1, 1):
        p.hull([(s * x, y, z) for x, y, z in ((2.4, 5.5, 0.6), (2.4, -4.0, 0.6), (2.4, 5.0, 1.7), (2.4, -3.8, 1.5), (30, -1.6, 2.6), (30, -5.0, 2.6), (30, -1.9, 2.95), (30, -4.9, 2.85))], "white", 0.08)
        p.hull([(s * x, y, z) for x, y, z in ((25, -0.6, 2.2), (25, -4.9, 2.2), (25, -0.9, 3.05), (25, -4.8, 3.0), (30.4, -1.5, 2.5), (30.4, -5.0, 2.5), (30.4, -1.8, 3.1), (30.4, -4.9, 3.0))], "hazard", 0.05)
        p.hull([(s * x, y, z) for x, y, z in ((0, -15.6, 0.3), (0, -19.6, 0.3), (0, -15.9, 1.5), (0, -19.5, 1.2), (10.5, -18.4, 1.6), (10.5, -20.6, 1.6), (10.5, -18.6, 1.9), (10.5, -20.5, 1.85))], "white", 0.06)
        p.hull([(s * x, y, z) for x in (10.1, 10.7) for y, z in ((-17.6, 0.4), (-20.9, 0.4), (-19.2, 6.4), (-21.4, 6.2))], "red", 0.06)
        for x, y in ((9.5, 3.6), (18.5, 1.6)):
            z = 0.55 + (x - 2.4) / 27.6 * 1.7
            p.lathe([(0, -7), (0.8, -6.4), (1.25, -4.6), (1.5, -1), (1.55, 1.6), (1.35, 2.3), (1.0, 2.4), (1.0, 1.4), (0, 1.4)], (s * x, y, z), "gun", 14, rot=along)
            p.lathe([(1.56, 0.6), (1.62, 0.7), (1.62, 1.3), (1.56, 1.4)], (s * x, y, z), "red", 14, rot=along)
            g.lathe([(0.75, -6.45), (0.6, -7.3), (0, -8.6)], (s * x, y, z), "white", 10, rot=along)
            g.lathe([(0.95, 1.5), (0, 1.55)], (s * x, y, z), "white", 12, rot=along)
        g.lathe([(0, -0.3), (0.35, 0), (0, 0.3)], (s * 30.5, -3.2, 2.8), "white", 8)
    bomb = Prop("Bomb")
    bomb.lathe([(0, 3.4), (0.7, 3.0), (1.15, 2.0), (1.25, 0.6), (1.0, -1.2), (0.6, -2.4), (0.4, -2.6), (0, -2.6)], (0, 0, 0), "gun", 14, rot=along)
    bomb.lathe([(1.27, 0.9), (1.31, 1.0), (1.24, 1.5), (1.2, 1.55)], (0, 0, 0), "hazard", 14, rot=along)
    for i in range(4):
        t = i * 90 + 45
        bomb.box((0.12, 1.5, 1.2), (0.95 * math.sin(math.radians(t)), -2.7, 0.95 * math.cos(math.radians(t))), "red", rot=(0, t, 0), bevel=0.02)
    return [p, g, bomb]


def tyre(p, x, y, z, r, w):
    """A big off-road tyre on an axle that runs along X."""
    p.lathe([(r * 0.6, -w / 2), (r * 0.88, -w / 2), (r, -w * 0.36), (r, w * 0.36), (r * 0.88, w / 2), (r * 0.6, w / 2)], (x, y, z), "rubber", 16, rot=(0, 90, 0))
    for i in range(12):
        a = i / 12 * 2 * math.pi
        p.box((w * 0.8, r * 0.2, r * 0.16), (x, y - r * math.sin(a), z + r * math.cos(a)), "rubber", rot=(math.degrees(a), 0, 0), bevel=0.04)
    for side in (-1, 1):
        p.lathe([(r * 0.62, w * 0.3), (r * 0.62, w * 0.44), (r * 0.3, w * 0.52), (0, w * 0.52)], (x, y, z), "steel", 12, rot=(0, side * 90, 0))


def boulder(p, at, size, mat, rng, flat=0.75):
    pts = []
    for _ in range(16):
        v = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized() * rng.uniform(0.82, 1.0) * size
        pts.append((at[0] + v.x, at[1] + v.y, at[2] + v.z * flat))
    p.hull(pts, mat, size * 0.05)


def haul_truck():
    """A quarry truck as big as a house, with its load on."""
    p, g, rng = Prop("HaulTruck"), Prop("HaulTruck_Glow"), random.Random(4)
    for s in (-1, 1):
        tyre(p, s * 6.6, 8.6, 4.2, 4.2, 3.4)
        tyre(p, s * 6.4, -7.6, 4.2, 4.2, 4.8)
        p.box((3.6, 7.0, 0.7), (s * 6.4, 9.0, 9.4), "yellow", bevel=0.18)
        p.box((0.9, 24, 1.8), (s * 2.6, 0, 5.2), "dark", bevel=0.15)
        p.lathe([(0.75, 0), (0.75, 5.4), (0.55, 5.6)], (s * 4.0, 3.2, 5.4), "steel", 10, rot=(20, 0, 0))
        p.pipe([(s * 7.8, 12.4, 10.0), (s * 7.8, 12.4, 13.2), (s * 7.8, 6.2, 13.2), (s * 7.8, 6.2, 10.0)], 0.16, "yellow", 6)
        p.box((0.25, 0.3, 7.4), (s * 3.3, 13.9, 5.8), "steel", bevel=0.04)
        g.box((1.7, 0.2, 0.9), (s * 5.2, 13.75, 9.0), "white", bevel=0)
        g.box((0.9, 0.2, 0.6), (s * 5.6, -14.2, 7.4), "white", bevel=0)
    p.box((7.6, 6.4, 6.0), (0, 10.2, 6.8), "yellow", bevel=0.35)
    p.box((6.2, 0.4, 4.4), (0, 13.5, 6.6), "dark", bevel=0.1)
    for i in range(6):
        p.box((6.0, 0.35, 0.22), (0, 13.8, 5.0 + i * 0.66), "steel", bevel=0.03)
    p.box((16.6, 7.4, 0.6), (0, 9.4, 10.1), "dark", bevel=0.1)
    p.box((5.2, 5.4, 4.8), (-4.6, 9.2, 12.8), "yellow", bevel=0.3)
    p.box((4.5, 0.3, 2.3), (-4.6, 11.95, 13.5), "dark", bevel=0.06)
    for s in (-1, 1):
        p.box((0.3, 3.8, 2.2), (-4.6 + s * 2.6, 9.4, 13.5), "dark", bevel=0.06)
    p.lathe([(0.45, 0), (0.45, 0.4)], (-4.6, 9.2, 15.2), "dark", 10)
    g.lathe([(0.4, 0), (0.4, 0.8), (0, 1.0)], (-4.6, 9.2, 15.6), "white", 10)
    # The body: open at the back, with a roof over the cab.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((6.6, 5.6, 8.0), (6.8, -14.6, 10.8), (6.6, 5.2, 7.0), (6.8, -14.4, 9.9))], "yellow", 0.12)
    for s in (-1, 1):
        p.hull([(s * x, y, z) for x in (7.4, 8.1) for y, z in ((6.0, 7.6), (6.4, 16.4), (-15.4, 14.4), (-14.8, 10.2))], "yellow", 0.12)
        for i in range(6):
            p.box((0.7, 0.8, 6.4 - i * 0.4), (s * 8.35, 4.2 - i * 3.5, 11.8 + i * 0.12), "yellow", bevel=0.1)
        p.box((1.0, 21.4, 0.7), (s * 7.85, -4.4, 15.4), "hazard", rot=(5, 0, 0), bevel=0.08)
    p.box((16, 0.8, 9.4), (0, 6.3, 12.2), "yellow", bevel=0.12)
    p.box((16.4, 8.4, 0.8), (0, 10.0, 16.8), "yellow", rot=(4, 0, 0), bevel=0.14)
    for i in range(18):
        t = i / 17
        boulder(p, (rng.uniform(-5, 5), 4.4 - t * 17, rng.uniform(12.6, 14.4) - t * 0.4), rng.uniform(2.3, 3.7), "sandstone", rng)
    return [p, g]


def excavator():
    """Tracks, a cab and an arm that has just let go of a rock."""
    p, g, rng = Prop("Excavator"), Prop("Excavator_Glow"), random.Random(9)
    for s in (-1, 1):
        p.hull([(s * x, y, z) for x in (4.2, 7.0) for y, z in ((-8.6, 1.0), (-9.6, 2.4), (-8.6, 3.9), (8.6, 3.9), (9.6, 2.4), (8.6, 1.0), (7.6, 0.2), (-7.6, 0.2))], "rubber", 0.12)
        for i in range(15):
            for z in (0.15, 3.95):
                p.box((3.1, 0.7, 0.4), (s * 5.6, -8.0 + i * 1.14, z), "gun", bevel=0.06)
        for i in range(5):
            p.lathe([(1.15, 0), (1.15, 0.3), (0.5, 0.5), (0, 0.5)], (s * 6.95, -7 + i * 3.5, 2.05), "steel", 10, rot=(0, s * 90, 0))
    p.lathe([(3.4, 0), (3.4, 1.4)], (0, 0, 3.6), "dark", 18)
    p.box((11.4, 13.4, 1.0), (0, -1.4, 5.4), "dark", bevel=0.14)
    p.box((11.2, 6.4, 5.2), (0, -5.2, 8.4), "yellow", bevel=0.5)
    p.box((11.6, 1.6, 3.4), (0, -8.4, 7.4), "hazard", bevel=0.4)
    p.box((4.2, 6.2, 6.4), (-3.4, 1.4, 9.0), "yellow", bevel=0.4)
    p.box((3.4, 0.3, 4.2), (-3.4, 4.45, 9.8), "dark", bevel=0.08)
    for s in (-1, 1):
        p.box((0.3, 4.4, 3.4), (-3.4 + s * 2.05, 1.6, 10.2), "dark", bevel=0.08)
    p.lathe([(0.55, 0), (0.55, 3.0), (0.7, 3.1), (0.7, 3.6)], (3.4, -6.4, 10.9), "gun", 10)
    for x in (-4.6, -2.2):
        g.box((1.2, 0.3, 0.8), (x, 4.6, 12.5), "white", bevel=0)
    # Boom, stick and bucket.
    for s in (-1, 1):
        p.lathe([(0.5, 0), (0.5, 7.5)], (1.6 + s * 1.7, 4.6, 6.6), "dark", 10, rot=(-32, 0, 0))
        p.lathe([(0.3, 7.5), (0.3, 11.5)], (1.6 + s * 1.7, 4.6, 6.6), "steel", 10, rot=(-32, 0, 0))
    for bend in (((1.6, 6.6), (4.2, 5.6), (14.6, 19.6), (11.8, 21.8)), ((14.4, 19.2), (11.6, 21.8), (25.4, 19.0), (25.6, 21.0))):
        p.hull([(1.6 + s * 1.0, y, z) for s in (-1, 1) for y, z in bend], "yellow", 0.14)
    p.hull([(1.6 + s * 0.8, y, z) for s in (-1, 1) for y, z in ((22.6, 21.6), (26.2, 20.6), (27.4, 6.6), (26.0, 6.4))], "yellow", 0.12)
    p.lathe([(0.42, 0), (0.42, 6.2)], (1.6, 15.5, 22.0), "dark", 10, rot=(-94, 0, 0))
    p.lathe([(0.26, 6.2), (0.26, 8.6)], (1.6, 15.5, 22.0), "steel", 10, rot=(-94, 0, 0))
    p.hull([(1.6 + s * x, y, z) for s in (-1, 1) for x, y, z in ((2.6, 27.6, 7.0), (2.6, 24.6, 7.4), (2.8, 22.6, 3.4), (2.8, 24.2, 1.6), (2.8, 28.0, 3.6))], "gun", 0.16)
    for i in range(5):
        p.hull([(1.6 - 2.3 + i * 1.15 + dx, y, z) for dx in (-0.32, 0.32) for y, z in ((22.9, 3.6), (22.5, 2.6), (20.6, 3.9))], "steel", 0)
    for x, y, r in ((3.0, 24.0, 1.7), (-1.5, 26.5, 1.2), (4.6, 28.5, 1.0)):
        boulder(p, (x, y, r * 0.4), r, "sandstone", rng)
    return [p, g]


def rock_crusher():
    """A hopper on legs, and a belt that carries gravel up to a heap."""
    p, g, rng = Prop("RockCrusher"), Prop("RockCrusher_Glow"), random.Random(21)
    for x in (-5, 5):
        for y in (-14, -5):
            p.box((1.0, 1.0, 15), (x, y, 7.5), "gun", bevel=0.1)
            p.box((2.2, 2.2, 0.8), (x, y, 0.4), "stone", bevel=0.1)
        p.pipe([(x, -14, 1), (x, -5, 13)], 0.3, "gun", 6)
        p.pipe([(x, -5, 1), (x, -14, 13)], 0.3, "gun", 6)
    p.box((12, 11, 0.8), (0, -9.5, 14.6), "dark", bevel=0.1)
    p.box((8, 7.6, 6.4), (0, -9.5, 11.0), "yellow", bevel=0.4)
    p.lathe([(2.9, 0), (2.9, 1.1), (2.3, 1.3), (0.8, 1.3), (0.8, 1.8), (0, 1.8)], (4.2, -9.5, 11.0), "gun", 16, rot=(0, 90, 0))
    bm = bmesh.new()  # The hopper: four leaning plates.
    for a in range(4):
        q = Matrix.Rotation(math.radians(90 * a), 4, "Z")
        lo, hi, z0, z1 = 3.0, 7.2, 15.0, 21.5
        ring = [Vector(v) for v in ((-lo, lo, z0), (lo, lo, z0), (hi, hi, z1), (-hi, hi, z1), (-lo, lo - 0.7, z0), (lo, lo - 0.7, z0), (hi, hi - 0.8, z1), (-hi, hi - 0.8, z1))]
        vs = [bm.verts.new(q @ v + Vector((0, -9.5, 0))) for v in ring]
        for f in ((0, 1, 2, 3), (5, 4, 7, 6), (0, 4, 5, 1), (3, 2, 6, 7), (1, 5, 6, 2), (0, 3, 7, 4)):
            bm.faces.new([vs[i] for i in f])
    p.add(bm, "yellow", 0)
    for a in range(4):
        q = Matrix.Rotation(math.radians(90 * a), 4, "Z") @ Vector((0, 7.3, 0))
        p.box((15.2, 0.7, 1.0), (q.x, q.y - 9.5, 21.6), "hazard", rot=(0, 0, 90 * a), bevel=0.08)
    for i in range(9):
        boulder(p, (rng.uniform(-4, 4), -9.5 + rng.uniform(-4, 4), rng.uniform(19.5, 21.4)), rng.uniform(1.6, 2.7), "sandstone", rng)
    # The belt runs up and away from under the crusher.
    a, b = Vector((0, -6, 5.4)), Vector((0, 26, 17.4))
    lean = math.degrees(math.atan2(b.z - a.z, b.y - a.y))
    mid, far = (a + b) / 2, (b - a).length
    p.box((4.2, far, 0.4), tuple(mid), "rubber", rot=(lean, 0, 0), bevel=0)
    for s in (-1, 1):
        p.box((0.5, far + 1, 1.3), (s * 2.4, mid.y, mid.z), "yellow", rot=(lean, 0, 0), bevel=0.08)
        for y, z in ((8, 10.0), (20, 14.6)):
            p.pipe([(s * 2.4, y, z), (s * 4.4, y, 0)], 0.34, "gun", 6)
    for y, z in ((8, 5), (20, 7)):
        p.pipe([(-3.4, y, z), (3.4, y, z)], 0.26, "gun", 6)
    for i in range(16):
        q = a.lerp(b, (i + 0.5) / 16)
        boulder(p, (rng.uniform(-0.9, 0.9), q.y, q.z + 0.6), rng.uniform(0.7, 1.15), "sandstone", rng)
    for y in (-14.4, -4.6):
        g.box((2.4, 0.2, 0.8), (0, y, 16.0), "white", bevel=0)
    p.lathe([(9.5, 0), (8.6, 1.2), (5.6, 5.0), (2.4, 9.0), (0.9, 10.6), (0, 11)], (0, 28.5, 0), "sandstone", 13, smooth=False)
    for i in range(14):
        t = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(7, 10.4)
        boulder(p, (r * math.cos(t), 28.5 + r * math.sin(t), 0.5), rng.uniform(0.7, 1.5), "sandstone", rng)
    return [p, g]


def rock_piles():
    """Broken stone, cut blocks, and the slabs Tecton shoulders aside."""
    rng = random.Random(33)
    pile = Prop("RockPile")
    for i in range(22):
        t, r = rng.uniform(0, 2 * math.pi), 11 * math.sqrt(rng.random())
        size = rng.uniform(2.0, 4.6) * (1.15 - r / 20)
        boulder(pile, (r * math.cos(t), r * math.sin(t) * 0.8, (11 - r) * 0.42), size, "sandstone" if i % 4 else "stone", rng)
    blocks = Prop("CutStone")
    for x, y, z, turn in ((-5, 0, 2.4, 3), (4.4, 0.4, 2.4, -4), (-0.6, 0.2, 7.2, 6), (13, -2, 2.4, 24)):
        blocks.box((8.6, 6.2, 4.8), (x, y, z), "sandstone", rot=(0, 0, turn), bevel=0.35)
    slab = Prop("BrokenSlab")
    slab.hull([(rng.uniform(-9, 9) * (1 - z / 42), rng.uniform(-3, 3) * (1 - z / 60), z) for z in (-4, 0, 5, 10, 15, 20, 24) for _ in range(6)], "sandstone", 0.5)
    for i in range(6):
        boulder(slab, (rng.uniform(-10, 10), rng.uniform(-5, 5), 0.6), rng.uniform(1.6, 3.2), "sandstone", rng)
    return [pile, blocks, slab]


MAKERS = {"props": (jetpack, rumbler, stormwing, stand, wreck, pad, board, button), "weapons": (blaster, longshot, launcher), "arsenal": (buggy, gun_armour, growths, bomber), "site": (haul_truck, excavator, rock_crusher, rock_piles)}

# How much of the sheet each stud of a prop gets.
DENSITY = {"Buggy": 1.0, "BuggyWheel": 1.0, "GunArmour": 0.5, "GunCoils": 0.5, "GrowthFist": 0.8, "GrowthCrystal": 0.8, "GrowthPlate": 0.8, "GrowthCore": 0.8, "GrowthSpur": 0.8, "GrowthRod": 0.7, "HaulTruck": 0.5, "Excavator": 0.5, "RockCrusher": 0.4, "RockPile": 0.4, "CutStone": 0.4, "BrokenSlab": 0.4, "Bomber": 0.4, "Bomb": 0.7, "Blaster": 1.6, "Longshot": 1.6, "Launcher": 1.3, "Jetpack": 2.5, "Rumbler": 0.95, "Stand": 0.8, "GunWreck": 0.4, "RolePad": 0.5, "InfoBoard": 0.42, "ButtonStand": 0.9, "Stormwing": 0.95, "StormwingWingLeft": 0.7, "StormwingWingRight": 0.7}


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
    link(math_("MULTIPLY", inverse, 0.11 if kind in ("rock", "cut") else 0.075), bevel.inputs["Radius"])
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

    height = math_("MULTIPLY", fine, 1.0 if kind in ("rock", "burnt", "cut") else 0.12)
    if kind in ("rock", "cut"):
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
                  "Stormwing": (-2, 0, 11, 1, 24), "StormwingWingLeft": (-2, 0, 11, 1, 24), "StormwingWingRight": (-2, 0, 11, 1, 24),
                  "Buggy": (17, 26, 0, 1, 35), "BuggyWheel": (8, 30, 6, 1, 30), "GunArmour": (-14, 14, 0, 0.8, 200), "GunCoils": (-14, 14, 0, 0.8, 200),
                  "GrowthFist": (28, 6, 3, 1, 150), "GrowthCrystal": (18, 4, 2, 1, 0), "GrowthPlate": (8, 8, 5, 1, 90), "GrowthCore": (30, -8, 5, 1, 0), "GrowthSpur": (4, -4, 6, 1, 80), "GrowthRod": (18, -10, 1, 1, 0),
                  "Bomber": (-16, -30, 26, 0.9, -30), "Bomb": (-2, 26, 2, 1, 60),
                  "HaulTruck": (20, -4, 0, 1, 35), "Excavator": (-16, 0, 0, 1, -20), "RockCrusher": (4, -50, 0, 1, 90), "RockPile": (-44, -30, 0, 1, 0), "CutStone": (-2, 16, 0, 1, 20), "BrokenSlab": (44, -40, 0, 1, 0)}
        for ob in everything:
            x, y, z, k, turn = places[ob.name.split("_")[0]]
            ob.location, ob.scale, ob.rotation_euler = (x, y, z), (k, k, k), (0, 0, math.radians(turn))
        ground = bpy.data.meshes.new("g"); ground.from_pydata([(-300, -300, 0), (300, -300, 0), (300, 300, 0), (-300, 300, 0)], [], [(0, 1, 2, 3)])
        scene.collection.objects.link(bpy.data.objects.new("g", ground))
        cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); cam.data.lens = 40; scene.collection.objects.link(cam); scene.camera = cam
        eye, mark = Vector((0, 54, 22)), Vector((0, -2, 6))
        if os.environ.get("VIEW"):  # x,y,z,x,y,z: from where, at what
            view = [float(v) for v in os.environ["VIEW"].split(",")]
            eye, mark = Vector(view[:3]), Vector(view[3:])
        cam.location = eye; cam.rotation_euler = (mark - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(out, f"{TITLE}_shot.png")
        bpy.ops.render.render(write_still=True)
        say("rendered")
