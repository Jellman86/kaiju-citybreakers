"""Builds the hero props (jetpack, rock mob, factory stand, gun wreck and the lobby's pads,
boards and button) on one shared texture sheet.

    blender -b --python props.py -- OUT_DIR JOB

JOB is `build` (meshes, layout, manifest), then `C`, `N` and `R` to bake one map each, then
`pack` for the GLB and `shots` for the preview. The maps do not depend on each other.
SET=weapons in the environment makes what commanders carry instead, and SET=arsenal the buggy,
the parts that upgraded guns and evolved kaiju grow, and the bomber, and SET=site the machines and
broken stone of the quarry, and SET=lobby what stands on the lobby deck, and SET=harbour the ships,
the dockside crane and the lighthouse, and SET=wildlife birds and sea creatures, SET=reef what stands
on the sea floor, SET=subs what moves about down there, and SET=landmarks the cores of the cities and the tall
things that mark a town, and SET=forms what each kaiju's body turns into as it evolves, SET=power
a city's power station, SET=moonbase, moonwild, moonfleet and moonkin all there is on the moon
(moon.py), SET=moonstreet its traffic, cargo and vehicle works, SET=strike the submarine and the warship that a
laser pointer calls (strike.py), SET=works, airbase, helmets and finds what is in works.py, SET=relics the prizes that wait there (relics.py), SET=mood what makes those places feel lived in (mood.py), SET=nest the sky nest and the
razorwings that hatch in it (nest.py), SET=brood the kaiju's young and what they grow into, and SET=wild the deer,
trees, stones, wrecks and anemones of the wild places, and SET=battery the guns of the cities, four
kinds with three tiers each, each on a sheet of its own.

A set with anything painted "livery" has that marked in the alpha of its colour map, which is
what a SurfaceAppearance in TintMask mode goes by when the game gives a car a colour.

One unit is one stud. Front is +Y here, which is -Z (LookVector) in the game.
"""
import json, math, os, random, sys, time
import bpy, bmesh
from mathutils import Matrix, Vector, Euler
from mathutils.bvhtree import BVHTree

out, job = sys.argv[sys.argv.index("--") + 1:][:2]
SET = os.environ.get("SET", "props")
TITLE = SET.capitalize()
SIZE = 1024 if os.environ.get("QUICK") == "1" or SET in ("weapons", "pointer", "yard") else 2048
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
    "obsidian": ("3a3844", "b4aecb", 0.3, 0.8, 0.4, "rock"),
    "fin": ("d9c6be", "fff4ea", 0.6, 0.3, 0.6, "hide"),
    "stalk": ("8f9aa2", "d6dee2", 0.55, 0.3, 0.6, "hide"),
    "leaf": ("4c8f3a", "a6d06a", 0.9, 0.6, 0.8, "cut"),
    "cushion": ("1c9c92", "8ce6da", 0.8, 0.25, 0.6, "paint"),
    "keel": ("8c3a30", "5c2f28", 0.7, 0.4, 0.7, "paint"),
    "navy": ("234a78", "9fb4c8", 0.45, 0.45, 0.6, "paint"),
    "orange": ("e2702a", "f6c79a", 0.5, 0.45, 0.5, "paint"),
    "glass": ("1c2c3b", "4a6478", 0.14, 0.1, 0.2, "paint"),
    "sail": ("f1ede2", "ffffff", 0.9, 0.05, 0.15, "cloth"),
    "enamel": ("c6392f", "8f4a3e", 0.42, 0.35, 0.5, "paint"),
    "plank": ("9a6b42", "d0a676", 0.75, 0.6, 0.7, "paint"),
    "roof": ("a8452f", "d98a62", 0.85, 0.5, 0.7, "ribs"),
    "feather": ("dfe3e6", "ffffff", 0.85, 0.1, 0.3, "cloth"),
    "quill": ("3c4450", "6a7482", 0.85, 0.1, 0.3, "cloth"),
    "beak": ("e79a2c", "ffd98a", 0.5, 0.2, 0.3, "cloth"),
    "scaleA": ("f0772a", "ffc58a", 0.4, 0.1, 0.25, "hide"),
    "scaleB": ("f4f2ea", "ffffff", 0.4, 0.1, 0.25, "hide"),
    "scaleC": ("2d86c9", "a8ddf5", 0.35, 0.1, 0.3, "hide"),
    "scaleD": ("f2c531", "fff0a6", 0.4, 0.1, 0.25, "hide"),
    "ink": ("20242c", "4a525e", 0.35, 0.05, 0.1, "cloth"),
    "slate": ("3f5468", "7e95a8", 0.6, 0.15, 0.4, "cloth"),
    "concrete": ("b9b5aa", "e4e0d6", 0.85, 0.35, 0.7, "paint"),
    "glazing": ("3f8fb0", "a8dcec", 0.16, 0.1, 0.25, "paint"),
    "glaze": ("7a4a34", "c9906a", 0.25, 0.3, 0.5, "paint"),
    "belly": ("d3dde0", "ffffff", 0.6, 0.1, 0.35, "cloth"),
    "shell": ("6b7a3a", "c2c47a", 0.6, 0.35, 0.7, "hide"),
    "flipper": ("5f8f6b", "b4d6a8", 0.65, 0.2, 0.5, "hide"),
    "lens": ("35e1d3", "c8fff8", 0.2, 0.2, 0.1, "cloth"),
    "bark": ("6a4a34", "9a7a58", 0.9, 0.5, 0.8, "cut"),
    "coralA": ("e8557a", "ffb3c4", 0.75, 0.5, 0.6, "hide"),
    "coralB": ("f5a23e", "ffe0a0", 0.75, 0.5, 0.6, "hide"),
    "coralC": ("9a5bd0", "d9b2f5", 0.75, 0.5, 0.6, "hide"),
    "coralD": ("7fb34a", "d8ec98", 0.8, 0.5, 0.75, "hide"),
    "coralE": ("f2d04c", "fff4b0", 0.75, 0.5, 0.6, "hide"),
    "coralF": ("3aa8b8", "a8ecec", 0.75, 0.5, 0.6, "hide"),
    "kelpA": ("4a6b28", "8fae4a", 0.7, 0.3, 0.5, "cloth"),
    "kelpB": ("7a8f2e", "c8d060", 0.65, 0.3, 0.4, "cloth"),
    "plankOld": ("6b5a44", "9c8a68", 0.9, 0.6, 0.8, "cut"),
    "plankDark": ("443a30", "7a6a52", 0.9, 0.6, 0.8, "cut"),
    "autumnA": ("cf4327", "f08a4a", 0.9, 0.5, 0.8, "cut"),
    "autumnB": ("e0662a", "f7a758", 0.9, 0.5, 0.8, "cut"),
    "autumnC": ("d85528", "f49a50", 0.9, 0.5, 0.8, "cut"),
    "boxred": ("b8432f", "e0a48c", 0.6, 0.5, 0.6, "ribs"),
    "boxblue": ("2c6c96", "a8c4d4", 0.6, 0.5, 0.6, "ribs"),
    "boxteal": ("2c8f84", "a6d8d0", 0.6, 0.5, 0.6, "ribs"),
    "boxgold": ("d99a30", "f2dba6", 0.6, 0.5, 0.6, "ribs"),
    "foam": ("eefaf8", "ffffff", 0.9, 0.05, 0.25, "cloud"),
    "boxwhite": ("d6d6cf", "9aa3aa", 0.6, 0.5, 0.6, "ribs"),
    "fawn": ("a8713e", "d9ad78", 0.8, 0.3, 0.5, "cloth"),
    "petal": ("f39ac0", "ffe1ee", 0.6, 0.15, 0.4, "cloth"),
    "lily": ("3f8f4a", "a5d680", 0.55, 0.3, 0.45, "cloth"),
    "wreckpale": ("7f8f92", "a5673f", 0.75, 0.8, 0.7, "paint"),
    "wreckhull": ("56666b", "9a5a38", 0.8, 0.85, 0.75, "paint"),
    "reefstone": ("8a7f86", "c8b8b4", 0.85, 0.5, 0.75, "rock"),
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

    def lathe(self, profile, at, mat, sides=16, rot=(0, 0, 0), smooth=True, turn=0.0, caps=True):
        """Spins (radius, height) pairs round the upright axis. A band round a hollow pipe has no caps."""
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
            if caps and len(ring) > 1:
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
        rings, u = [], None
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            # Carried on from the ring before, or the tube would wring itself where it turns upright.
            u = (u - d * u.dot(d)).normalized() if u else d.cross(Vector((0.3, 0.2, 1) if abs(d.z) < 0.9 else (1, 0, 0))).normalized()
            w = d.cross(u)
            rings.append([bm.verts.new(p + radius * (1 + (tip - 1) * i / (len(pts) - 1)) * (u * math.cos(2 * math.pi * k / sides) + w * math.sin(2 * math.pi * k / sides))) for k in range(sides)])
        for a, b in zip(rings, rings[1:]):
            for i in range(sides):
                bm.faces.new((a[i], a[(i + 1) % sides], b[(i + 1) % sides], b[i]))
        bm.faces.new(rings[0]); bm.faces.new(rings[-1])
        return self.add(bm, mat, 0, True)

    def loft(self, rings, mat, bevel=0.0, smooth=False, caps=(True, True)):
        """A skin over rings of points, each with as many points as the one before."""
        bm = bmesh.new()
        made = [[bm.verts.new(p) for p in ring] for ring in rings]
        n = len(made[0])
        for a, b in zip(made, made[1:]):
            for i in range(n):
                bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
        for ring, cap in zip((made[0], made[-1]), caps):
            if cap:
                bm.faces.new(ring)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        ob = self.add(bm, mat, bevel)
        if smooth:
            ob.data.shade_smooth()
            ob.data.set_sharp_from_angle(angle=math.radians(38))
        return ob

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


def designator():
    p, g = Prop("Designator"), Prop("Designator_Glow")
    # A fat camera on a pistol grip: one big eye, a dish of a sight, a stub aerial.
    grip(p)
    p.box((0.72, 1.5, 0.66), (0, 0.2, 0.74), "white", bevel=0.12, taper=(0.86, 0.9))
    p.box((0.78, 0.5, 0.72), (0, -0.38, 0.74), "gun", bevel=0.1, taper=(0.86, 0.86))
    p.box((0.8, 0.16, 0.74), (0, 0.18, 0.74), "red", bevel=0.05)
    p.lathe([(0.24, 0), (0.34, 0.04), (0.34, 0.4), (0.4, 0.46), (0.4, 0.68), (0.32, 0.72), (0.27, 0.62), (0, 0.56)], (0, 0.9, 0.78), "gun", 16, rot=(-90, 0, 0))
    # The finder on top, and a battery slung underneath.
    p.lathe([(0.13, 0), (0.16, 0.04), (0.16, 0.7), (0.2, 0.76), (0.2, 0.94), (0.15, 0.96), (0, 0.9)], (0.16, -0.36, 1.2), "dark", 10, rot=(-90, 0, 0))
    p.box((0.18, 0.4, 0.16), (0.16, 0.02, 1.06), "steel", bevel=0.03)
    p.box((0.46, 0.62, 0.22), (0, 0.6, 0.34), "blue", bevel=0.06)
    p.lathe([(0.05, 0), (0.05, 0.12), (0.022, 0.14), (0.022, 0.72), (0.05, 0.74), (0.05, 0.82), (0, 0.84)], (-0.24, -0.34, 1.06), "steel", 8)
    for s in (-1, 1):
        g.box((0.05, 0.62, 0.08), (s * 0.35, 0.52, 0.8), "white", bevel=0)
    g.lathe([(0.27, 0.62), (0, 0.66)], (0, 0.9, 0.78), "white", 16, rot=(-90, 0, 0))
    g.box((0.3, 0.05, 0.2), (0, -0.64, 0.8), "white", bevel=0)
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


def gate():
    """Stands behind the pad that starts a game. The sign on it is 17 x 5 studs, its middle 17 up, on the +y face."""
    p, g = Prop("PlayGate"), Prop("PlayGate_Glow")
    for s in (-1, 1):
        p.box((6.4, 7.6, 1.0), (s * 13, 0, 0.5), "dark", bevel=0.22, taper=(0.88, 0.88))
        p.box((3.4, 4.0, 13.4), (s * 13, 0, 7.4), "gun", bevel=0.3, taper=(0.8, 0.84))
        p.hull([(s * x, y, z) for y in (-1.5, 1.5) for x, z in ((14.4, 13.6), (11.6, 13.6), (13.2, 20.4), (10.4, 20.4), (8.6, 17.4))], "gun", 0.24)
        p.box((1.2, 5.2, 7.0), (s * 15.0, 0, 4.4), "steel", bevel=0.16, taper=(0.8, 0.5))
        p.box((3.7, 4.3, 0.9), (s * 13, 0, 3.0), "hazard", bevel=0.12)
        for z in (5.4, 8.6, 11.8):
            p.box((3.1, 4.14, 0.4), (s * 13, 0, z), "steel", bevel=0.08)
        g.box((0.5, 0.2, 9.4), (s * 13, 1.98, 8.4), "white", rot=(1.6, 0, 0), bevel=0)
        g.box((0.2, 1.5, 9.0), (s * 11.32, 0, 8.2), "white", rot=(0, s * -1.5, 0), bevel=0)
        p.lathe([(0.9, 0), (0.9, 0.5), (0.6, 0.8), (0, 0.8)], (s * 12.6, 0, 20.3), "steel", 10)
        g.lathe([(0.62, 0.8), (0.62, 1.7), (0.3, 2.1), (0, 2.1)], (s * 12.6, 0, 20.3), "white", 10)
    for z in (14.2, 19.9):
        p.box((19.4, 2.2, 0.8), (0, 0, z), "gun", bevel=0.18)
        g.box((18.2, 0.16, 0.2), (0, 1.12, z), "white", bevel=0)
    p.box((18.6, 1.1, 5.4), (0, -0.2, 17), "dark", bevel=0.1)
    for x in (-6, 0, 6):
        p.box((0.7, 1.0, 5.0), (x, -1.0, 17), "steel", bevel=0.1)
    p.hull([(x, y, z) for y in (-0.7, 0.7) for x, z in ((-4.4, 20.2), (4.4, 20.2), (-2.6, 21.9), (2.6, 21.9))], "hazard", 0.16)
    return [p, g]


def scope():
    """Big binoculars on a post, to watch the battle through. You stand at -y and look along +y."""
    p, g = Prop("ViewScope"), Prop("ViewScope_Glow")
    p.lathe([(2.3, 0), (2.3, 0.34), (2.0, 0.55), (1.0, 0.7), (0.62, 1.1), (0.55, 3.6), (0.8, 3.9), (0.8, 4.2), (0, 4.2)], (0, 0, 0), "gun", 16)
    p.lathe([(2.34, 0.08), (2.34, 0.26)], (0, 0, 0), "hazard", 16)
    p.box((2.5, 1.0, 0.5), (0, 0, 4.4), "steel", bevel=0.1)
    for s in (-1, 1):
        p.box((0.3, 0.9, 1.5), (s * 1.28, 0, 4.9), "steel", bevel=0.08)
        turn = (-90 + 6, 0, 0)
        p.lathe([(0.5, -1.7), (0.56, -1.3), (0.56, -0.7), (0.72, -0.4), (0.78, 0.8), (0.98, 1.3), (0.98, 2.1), (0.84, 2.1), (0.84, 1.8), (0, 1.8)], (s * 0.66, 0, 5.5), "blue", 16, rot=turn)
        p.lathe([(0.36, -2.0), (0.52, -2.0), (0.52, -1.6), (0.36, -1.6)], (s * 0.66, 0, 5.5), "rubber", 14, rot=turn)
        g.lathe([(0.82, 1.84), (0.5, 1.98), (0, 2.04)], (s * 0.66, 0, 5.5), "white", 14, rot=turn)
        p.pipe([(s * 1.3, -0.3, 5.0), (s * 1.9, -1.1, 4.8), (s * 1.9, -2.0, 4.7)], 0.17, "rubber", 8)
    p.box((0.7, 2.2, 0.5), (0, 0.1, 5.9), "steel", rot=(6, 0, 0), bevel=0.1)
    return [p, g]


def seats():
    sofa = Prop("DeckSofa")
    sofa.box((13.6, 4.8, 0.7), (0, 0, 0.75), "dark", bevel=0.14)
    for x in (-5.6, 5.6):
        for y in (-1.6, 1.6):
            sofa.box((0.7, 0.7, 0.6), (x, y, 0.3), "steel", bevel=0.08)
    for i in range(3):
        x = (i - 1) * 3.86
        sofa.box((3.7, 3.7, 1.0), (x, 0.42, 1.6), "cushion", bevel=0.3)
        sofa.box((3.7, 1.1, 2.7), (x, -1.75, 2.9), "cushion", rot=(12, 0, 0), bevel=0.3)
    for s in (-1, 1):
        sofa.box((1.1, 4.7, 2.3), (s * 6.4, 0, 1.9), "gun", bevel=0.26)
    sofa.box((13.4, 0.5, 2.6), (0, -2.5, 2.4), "gun", rot=(12, 0, 0), bevel=0.16)
    rng = random.Random(8)
    tub = Prop("Planter")
    tub.lathe([(2.2, 0), (2.5, 0.3), (2.9, 2.2), (3.05, 2.3), (3.05, 2.75), (2.7, 2.75), (2.6, 2.4), (0, 2.4)], (0, 0, 0), "white", 8, turn=math.pi / 8, smooth=False)
    tub.lathe([(2.62, 0.7), (2.74, 0.75), (2.84, 1.25), (2.74, 1.3)], (0, 0, 0), "cushion", 8, turn=math.pi / 8, smooth=False)
    for i in range(9):
        t = 2 * math.pi * i / 6
        r = 1.6 if i < 6 else 0.5
        boulder(tub, (r * math.cos(t), r * math.sin(t), (3.3 if i < 6 else 4.7) + rng.uniform(-0.2, 0.5)), rng.uniform(1.4, 1.8), "leaf", rng)
    lamp, light = Prop("DeckLamp"), Prop("DeckLamp_Glow")
    lamp.lathe([(1.3, 0), (1.3, 0.4), (0.7, 0.9), (0.34, 1.4), (0.26, 10.6), (0.5, 10.9), (0.5, 11.3), (0, 11.3)], (0, 0, 0), "gun", 10)
    lamp.pipe([(0, 0, 10.8), (0, 1.2, 12.0), (0, 3.0, 12.3)], 0.22, "steel", 8)
    lamp.box((1.7, 3.0, 0.55), (0, 4.0, 12.25), "gun", bevel=0.14)
    light.box((1.3, 2.4, 0.1), (0, 4.0, 11.95), "white", bevel=0)
    return [sofa, tub, lamp, light]


def screen():
    """Carries the big battle map: 60 x 30 studs, its middle 21 up, on the +y face."""
    p, g = Prop("BigScreen"), Prop("BigScreen_Glow")
    for z in (5.2, 36.8):
        p.box((63, 2.2, 1.6), (0, 0, z), "gun", bevel=0.24)
        g.box((58, 0.2, 0.3), (0, 1.14, z), "white", bevel=0)
    for s in (-1, 1):
        p.box((1.6, 2.2, 33.2), (s * 30.8, 0, 21), "gun", bevel=0.24)
        p.box((3.4, 2.8, 3.4), (s * 30.8, 0, 36.4), "hazard", bevel=0.3)
        p.box((3.4, 2.8, 3.4), (s * 30.8, 0, 5.6), "steel", bevel=0.3)
        p.box((3.0, 3.4, 36), (s * 19, -2.6, 18), "steel", bevel=0.3, taper=(0.7, 0.7))
        p.box((7.0, 9.0, 1.2), (s * 19, -2.2, 0.6), "dark", bevel=0.26, taper=(0.84, 0.84))
        p.box((1.2, 1.2, 17), (s * 19, -6.6, 7.6), "steel", rot=(-24, 0, 0), bevel=0.14)
        p.lathe([(1.7, 0), (1.7, 0.6), (0.9, 1.0), (0.9, 2.2), (0, 2.6)], (s * 24, 0, 37.5), "red", 12)
    p.box((61, 0.8, 30.4), (0, -0.5, 21), "dark", bevel=0)
    for z in (11, 21, 31):
        p.box((44, 1.3, 1.1), (0, -1.5, z), "steel", bevel=0.14)
    p.box((17, 2.6, 2.6), (0, 0, 38), "gun", bevel=0.3, taper=(0.84, 0.8))
    g.box((13, 0.2, 0.5), (0, 1.2, 38), "white", bevel=0)
    return [p, g]


def waterline(z, beam, stern, bow, sharp, tail):
    """The outline of a hull at one height: `sharp` is where the bow starts to close, `tail` how wide the stern is."""
    ts = [0, 0.06, 0.16, 0.3, 0.45, 0.58, 0.68, 0.76, 0.83, 0.89, 0.94, 0.975, 1]
    side = []
    for t in ts:
        w = tail + (1 - tail) * min(1, t / 0.2) ** 0.6
        if t > sharp:
            w *= 1 - ((t - sharp) / (1 - sharp)) ** 1.9
        side.append((max(w * beam / 2, 0.12), stern + (bow - stern) * t))
    return [(x, y, z) for x, y in side] + [(-x, y, z) for x, y in reversed(side)]


def rail(p, points, height=2.6, radius=0.14, mat="white", every=2):
    p.pipe([(x, y, z + height) for x, y, z in points], radius, mat, 4)
    for x, y, z in points[::every]:
        p.pipe([(x, y, z), (x, y, z + height)], radius, mat, 4)


def stacks(p, origin, columns, bays, top, rng):
    """Containers 8 x 20 x 8.4 packed on a deck; only the faces that can be seen are made."""
    w, l, h = 8, 20, 8.4
    full = {(i, j, k) for i in range(columns) for j in range(bays) for k in range(top(i, j))}
    faces = {}
    for i, j, k in sorted(full):
        x, y, z = origin[0] + (i - columns / 2) * w, origin[1] + j * l + (j // 2) * 2.6, origin[2] + k * h
        X, Y, Z = x + w - 0.16, y + l - 0.2, z + h - 0.12
        c = {n: v for n, v in enumerate([(x, y, z), (X, y, z), (X, Y, z), (x, Y, z), (x, y, Z), (X, y, Z), (X, Y, Z), (x, Y, Z)])}
        joined = lambda a, b: a // 2 == b // 2
        quads = []
        if (i - 1, j, k) not in full: quads.append((0, 4, 7, 3))
        if (i + 1, j, k) not in full: quads.append((1, 2, 6, 5))
        if (i, j - 1, k) not in full or not joined(j, j - 1): quads.append((0, 1, 5, 4))
        if (i, j + 1, k) not in full or not joined(j, j + 1): quads.append((3, 7, 6, 2))
        if (i, j, k + 1) not in full: quads.append((4, 5, 6, 7))
        mat = rng.choice(("boxred", "boxblue", "boxteal", "boxgold", "boxwhite", "boxred", "boxblue"))
        faces.setdefault(mat, []).extend([[c[n] for n in q] for q in quads])
    for mat, quads in faces.items():
        bm = bmesh.new()
        for q in quads:
            bm.faces.new([bm.verts.new(v) for v in q])
        me = bpy.data.meshes.new(p.name); bm.to_mesh(me); bm.free()
        me.materials.append(bpy.data.materials[mat])
        ob = bpy.data.objects.new(p.name, me); bpy.context.scene.collection.objects.link(ob); p.parts.append(ob)


def cargo_ship():
    """190 long and 36 wide, floating with the sea at z = 0."""
    p, g, rng = Prop("ContainerShip"), Prop("ContainerShip_Glow"), random.Random(5)
    line = lambda z, bow, sharp, tail, beam=36: waterline(z, beam, -95 + max(0, 4 - z) * 0.5, bow, sharp, tail)
    p.loft([line(-9, 84, 0.6, 0.3, 30), line(-5, 87, 0.66, 0.5), line(1.4, 88, 0.68, 0.76)], "keel", smooth=True, caps=(True, False))
    p.loft([line(1.4, 88, 0.68, 0.76), line(2.6, 88.4, 0.68, 0.78)], "white", smooth=True, caps=(False, False))
    p.loft([line(2.6, 88.4, 0.68, 0.78), line(8, 91, 0.7, 0.84), line(15, 95, 0.74, 0.88)], "navy", smooth=True, caps=(False, True))
    # The bow stands higher than the deck, and a rail runs round the rest.
    fore = lambda z, bow, inset: [(x - math.copysign(inset, x) if abs(x) > inset else x * 0.2, y, z) for x, y, _ in waterline(0, 36, -95, bow, 0.74, 0.88) if y > 56]
    p.loft([fore(15, 95, 0), fore(21, 98, 0)], "navy", smooth=True, caps=(False, True))
    p.loft([fore(21, 98, 0), fore(22.2, 98.6, 0)], "white", smooth=True, caps=(False, True))
    p.lathe([(1.5, 0), (1.5, 1.4), (1.0, 1.4), (1.0, 2.4), (1.5, 2.4), (1.5, 2.8), (0, 2.8)], (0, 78, 22.2), "steel", 10)
    p.pipe([(0, 84, 22), (0, 84, 36)], 0.5, "white", 6, 0.6)
    p.box((5, 0.5, 0.5), (0, 84, 32), "white", bevel=0)
    for s in (-1, 1):
        p.hull([(s * 8.4 + a, 86 + b, 13 + c) for a, b, c in ((0, -1, 2), (0, 1, 2), (s, 0, 2), (0, -1.8, -1.4), (0, 1.8, -1.4), (s, 0, -2.2))], "steel", 0.1)
        rail(p, [(s * 16.6, y, 15) for y in range(-88, 56, 12)], 2.8, 0.18, "white", 1)
        p.box((1.2, 134, 1.4), (s * 16.9, -18, 15.4), "gun", bevel=0)
    # Hatches with the cargo on top.
    for j in range(2):
        p.box((31, 41.4, 3), (0, -36 + 20 + j * 42.6, 16.4), "gun", bevel=0.3)
    p.box((17, 21, 3), (0, 59.4, 16.4), "gun", bevel=0.3)
    heights = [[3, 3, 2, 3], [3, 4, 3, 2], [2, 3, 3, 3], [2, 3, 2, 2], [0, 2, 1, 0]]
    stacks(p, (0, -35.8, 17.9), 4, 5, lambda i, j: heights[j][i], rng)
    # Where the crew live, the bridge on top with its wings, and the funnel behind.
    p.box((30, 17, 8), (0, -56, 19), "white", bevel=0.4)
    p.box((26, 15, 25), (0, -56, 35), "white", bevel=0.5)
    p.box((37, 8, 0.8), (0, -52.5, 47.6), "white", bevel=0.2)
    p.box((25, 11, 6), (0, -54, 50.8), "white", bevel=0.4)
    p.box((25.4, 9, 2.6), (0, -52.7, 51.4), "glass", bevel=0.1)
    p.box((26.4, 12.4, 0.8), (0, -54, 54.2), "navy", bevel=0.2)
    for s in (-1, 1):
        p.box((0.5, 7.6, 2.8), (s * 18.2, -52.5, 49), "white", bevel=0.1)
        p.box((5.6, 0.5, 2.8), (s * 15.6, -48.8, 49), "white", bevel=0.1)
        p.hull([(s * (13.2 + a), -56 + b, 26 + c) for a in (0, 3.6) for b, c in ((-6, 1), (-4.4, -1), (4.4, -1), (6, 1), (4.6, 2.6), (-4.6, 2.6))], "orange", 0.3)
        for y in (-60, -52):
            p.pipe([(s * 13, y, 24), (s * 13.4, y, 30), (s * 16.6, y, 30.6), (s * 16.6, y, 28)], 0.3, "steel", 5)
        p.box((0.3, 12, 1.3), (s * 13.05, -56, 41), "glass", bevel=0)
    for z in (22, 27.5, 32, 36.5, 41):
        for x in range(-10, 11, 4):
            p.box((2.0, 0.3, 1.6), (x, -48.42 if z > 24 else -47.42, z), "glass", bevel=0)
    p.box((11, 10, 22), (0, -73, 26), "navy", bevel=0.8, taper=(0.86, 0.8))
    p.box((11.0, 9.8, 3.4), (0, -73, 30), "white", bevel=0.3, taper=(0.98, 0.97))
    p.box((10, 8.6, 1.4), (0, -73, 37.4), "dark", bevel=0.3)
    for x in (-2.4, 0, 2.4):
        p.pipe([(x, -73, 37), (x, -73.4, 40.6), (x, -75, 41.8)], 0.8, "dark", 8)
    p.pipe([(0, -55, 54), (0, -55, 66)], 0.6, "white", 6, 0.6)
    p.box((9, 0.7, 0.9), (0, -54.4, 60), "white", bevel=0.1)
    p.box((6, 1.2, 0.8), (0, -54, 63.4), "steel", rot=(0, 0, 24), bevel=0.1)
    p.lathe([(0, 0), (1.5, 0.3), (1.9, 1.6), (1.4, 3), (0, 3.6)], (7, -56, 54.6), "white", 12)
    for s, z in ((-1, 48.6), (1, 48.6)):
        g.box((0.5, 1, 0.9), (s * 18.6, -52.5, z), "white", bevel=0)
    g.lathe([(0.6, 0), (0.6, 1), (0, 1.2)], (0, -55, 66), "white", 8)
    for x in (-8, 0, 8):
        g.box((2.6, 0.3, 0.5), (x, -48.3, 46.4), "white", bevel=0)
    return [p, g]


def dock_crane():
    """Lifts boxes off ships. Stands on the quay at z = 0 and reaches out over the water along +y."""
    p, g = Prop("DockCrane"), Prop("DockCrane_Glow")
    for x in (-13, 13):
        for y in (-13, 13):
            p.box((4.4, 9, 2.2), (x, y, 2.6), "dark", bevel=0.4)
            for d in (-2.6, 2.6):
                p.lathe([(1.4, -1.0), (1.4, 1.0)], (x, y + d, 1.4), "steel", 12, rot=(0, 90, 0))
            p.box((3.0, 3.6, 52), (x, y, 29), "enamel", bevel=0.4)
            p.box((3.2, 3.8, 1.6), (x, y, 5.6), "hazard", bevel=0.1)
        p.box((2.4, 27, 3), (x, 0, 16), "enamel", bevel=0.3)
        p.box((2.4, 29, 3.4), (x, 0, 54.6), "enamel", bevel=0.3)
        for a, b in ((-12, 12),):
            p.pipe([(x, a, 18), (x, b, 53)], 0.9, "white", 6)
    for y in (-13, 13):
        p.box((27, 2.6, 3.4), (0, y, 54.6), "enamel", bevel=0.3)
    p.box((27, 2.6, 3), (0, -13, 16), "enamel", bevel=0.3)
    # The long arm: two girders with a walkway, held up from a tall frame.
    for x in (-4.6, 4.6):
        p.box((1.8, 128, 4), (x, 29, 58.6), "enamel", bevel=0.3)
        for y in range(-30, 92, 12):
            p.box((0.5, 1.0, 3.2), (x * 1.23, y, 58.6), "white", bevel=0)
        p.pipe([(x, -13, 60), (x * 0.6, 4, 86)], 1.1, "enamel", 6)
        p.pipe([(x, 13, 60), (x * 0.6, 4, 86)], 1.1, "enamel", 6)
        p.pipe([(x * 0.6, 4, 86), (x, 50, 61)], 0.42, "steel", 6)
        p.pipe([(x * 0.6, 4, 86), (x, 88, 61)], 0.42, "steel", 6)
        p.pipe([(x * 0.6, 4, 86), (x, -33, 61)], 0.42, "steel", 6)
    for y in (-34, 0, 34, 64, 92):
        p.box((11, 1.8, 2.6), (0, y, 58.6), "enamel", bevel=0.2)
    p.box((8, 2.6, 2.6), (0, 4, 86), "enamel", bevel=0.3)
    p.pipe([(0, 4, 87), (0, 4, 92)], 0.3, "white", 5)
    p.box((14, 15, 9), (0, -23, 65.2), "white", bevel=0.4)
    p.box((14.8, 15.8, 0.8), (0, -23, 70), "enamel", bevel=0.2)
    for x in (-4, 0, 4):
        p.box((2.4, 0.3, 2.2), (x, -15.4, 66), "glass", bevel=0)
    # The trolley with the driver's cab, and a box on its way down.
    p.box((12, 9, 1.8), (0, 52, 55.8), "gun", bevel=0.2)
    p.box((5, 6, 5.4), (0, 43.5, 52), "white", bevel=0.4)
    p.box((5.2, 3.4, 2.6), (0, 45.2, 51.4), "glass", bevel=0.2)
    for x in (-3, 3):
        for y in (49, 55):
            p.pipe([(x, y, 55), (x, y, 40)], 0.14, "dark", 4)
    p.box((8, 8.6, 1.2), (0, 52, 39.6), "hazard", bevel=0.2)
    p.box((19.6, 7.8, 8), (0, 52, 34.8), "boxgold", bevel=0.14)
    for z in range(20, 54, 6):
        p.box((3.2, 4.6, 0.4), (-16, -13, z), "steel", bevel=0)
    rail(p, [(-17.4, -13, z) for z in (20, 53)], 0, 0.2, "steel", 9)
    rail(p, [(7.2, y, 58.4) for y in range(-34, 93, 14)], 3, 0.16, "white", 1)
    g.lathe([(0.7, 0), (0.7, 1.2), (0, 1.5)], (0, 4, 92), "white", 8)
    g.lathe([(0.6, 0), (0.6, 1.0), (0, 1.3)], (0, 92, 60), "white", 8)
    for x in (-3, 3):
        g.box((1.8, 1.8, 0.3), (x, 58, 54.8), "white", bevel=0)
    return [p, g]


def tug():
    p, g = Prop("Tug"), Prop("Tug_Glow")
    line = lambda z, beam, stern, bow, tail: waterline(z, beam, stern, bow, 0.52, tail)
    p.loft([line(-3.4, 9, -17, 17, 0.5), line(-0.4, 13, -19, 19, 0.7), line(0.5, 13.6, -19.2, 19.4, 0.74)], "keel", smooth=True, caps=(True, False))
    p.loft([line(0.5, 13.6, -19.2, 19.4, 0.74), line(3.2, 14.6, -19.8, 20.8, 0.8)], "dark", smooth=True, caps=(False, True))
    sheer = lambda z0, up, beam, bow, stern=-19.8: [(x, y, z0 + up * max(0, y / bow) ** 2) for x, y, _ in line(0, beam, stern, bow, 0.8)]
    p.loft([sheer(3.2, 0, 14.6, 20.8), sheer(4.6, 2.8, 14.9, 21.6)], "enamel", smooth=True, caps=(False, False))
    p.loft([sheer(4.6, 2.8, 14.9, 21.6), sheer(4.7, 2.8, 13.6, 20.6, -19), sheer(3.25, 0, 13.4, 19.6, -18.9)], "white", smooth=True, caps=(False, False))
    for x, y, _ in line(0, 15.6, -20.4, 22, 0.8)[1:-1:2]:
        n = Vector((x, y * 0.35, 0)).to_track_quat("Z", "Y").to_euler()
        p.lathe([(0.7, -0.4), (1.45, -0.4), (1.45, 0.4), (0.7, 0.4)], (x, y, 2.7 + 1.4 * max(0, y / 22) ** 2), "rubber", 10, rot=[math.degrees(a) for a in n])
    p.pipe([(-3.4, 20.0, 6.2), (0, 22.2, 6.6), (3.4, 20.0, 6.2)], 1.1, "rubber", 8)
    p.box((9.4, 14, 5), (0, 2, 5.7), "white", bevel=0.4)
    for s in (-1, 1):
        for y in (-2.6, 2, 6.6):
            p.lathe([(0.95, 0), (0.95, 0.2), (0.7, 0.2), (0.7, 0.1), (0, 0.1)], (s * 4.7, y, 6), "glass", 10, rot=(0, s * 90, 0))
        p.pipe([(s * 2.6, -4.2, 8), (s * 2.6, -4.2, 15)], 1.15, "enamel", 10)
        p.lathe([(1.2, 0), (1.2, 1.4), (0.8, 1.4), (0.8, 1.0), (0, 1.0)], (s * 2.6, -4.2, 14.8), "dark", 10)
        p.lathe([(1.3, 0), (1.3, 1.1)], (s * 2.6, -4.2, 12.4), "white", 10)
    p.box((10.6, 15, 0.5), (0, 2, 8.3), "enamel", bevel=0.14)
    p.box((8, 7.4, 5), (0, 4.2, 11), "white", bevel=0.4, taper=(0.94, 0.92))
    p.box((8.0, 7.3, 2.0), (0, 4.2, 11.9), "glass", bevel=0.1, taper=(0.97, 0.96))
    for x, y in ((3.7, 7.5), (-3.7, 7.5), (3.7, 0.9), (-3.7, 0.9), (1.2, 7.6), (-1.2, 7.6)):
        p.box((0.5, 0.5, 2.2), (x, y, 11.9), "white", bevel=0)
    p.box((9, 8.6, 0.6), (0, 4.2, 13.8), "enamel", bevel=0.2)
    p.pipe([(0, 2, 14), (0, 1.6, 21)], 0.3, "white", 6, 0.6)
    p.box((4.4, 0.4, 0.4), (0, 1.7, 18), "white", bevel=0)
    p.box((2.6, 0.6, 0.5), (0, 3, 15.6), "steel", bevel=0.1)
    p.pipe([(0, 3, 14), (0, 3, 15.4)], 0.24, "steel", 5)
    p.lathe([(1.5, -2.2), (1.5, -1.9), (0.8, -1.9), (0.8, 1.9), (1.5, 1.9), (1.5, 2.2)], (0, -9.5, 5.0), "steel", 12, rot=(0, 90, 0))
    p.pipe([(-3.6, -13, 3.2), (-3.6, -13, 7), (3.6, -13, 7), (3.6, -13, 3.2)], 0.4, "hazard", 6)
    rail(p, [(4.6, y, 8.5) for y in (-5, 0)], 2, 0.12, "white", 1); rail(p, [(-4.6, y, 8.5) for y in (-5, 0)], 2, 0.12, "white", 1)
    g.lathe([(0.35, 0), (0.35, 0.6), (0, 0.8)], (0, 1.6, 21), "white", 8)
    for s in (-1, 1):
        g.lathe([(0.45, 0), (0.45, 0.2), (0, 0.3)], (s * 3, 8.6, 13.4), "white", 8, rot=(-90, 0, 0))
    return [p, g]


def yacht():
    p = Prop("Yacht")
    line = lambda z, beam, stern, bow, tail: waterline(z, beam, stern, bow, 0.42, tail)
    p.loft([line(-1.6, 2.4, -7, 7, 0.4), line(-0.2, 6.2, -10, 10.6, 0.6), line(0.3, 6.6, -10.3, 11, 0.64)], "navy", smooth=True, caps=(True, False))
    p.loft([line(0.3, 6.6, -10.3, 11, 0.64), line(2.4, 7.4, -11, 12.6, 0.7)], "white", smooth=True, caps=(False, False))
    p.loft([line(2.4, 7.4, -11, 12.6, 0.7), line(2.7, 7.5, -11, 12.7, 0.7)], "plank", smooth=True, caps=(False, True))
    p.box((0.5, 3.4, 4), (0, -0.5, -3), "navy", bevel=0.1)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((2.2, -3, 2.6), (2.0, 3.4, 2.6), (1.1, 5.6, 2.6), (1.8, -2.8, 4.3), (1.6, 2.6, 4.1), (0.9, 4.0, 3.4))], "white", 0.2)
    for s in (-1, 1):
        p.box((0.2, 4.2, 0.7), (s * 2.02, -0.2, 3.5), "glass", rot=(0, s * -14, 0), bevel=0.04)
    p.box((3.6, 5.2, 0.3), (0, -6.6, 2.75), "dark", bevel=0.05)
    for s in (-1, 1):
        p.box((0.9, 5.2, 0.8), (s * 1.9, -6.6, 3.1), "plank", bevel=0.1)
    p.lathe([(1.0, -0.1), (1.0, 0.1), (0.75, 0.1), (0.75, -0.1), (1.0, -0.1)], (0, -7.8, 4.2), "steel", 12, rot=(90, 0, 0))
    p.pipe([(0, 1.6, 2.6), (0, 1.2, 31)], 0.28, "steel", 7, 0.6)
    p.pipe([(0, 1.4, 5.6), (0.9, -8.6, 5.9)], 0.24, "steel", 6)
    p.pipe([(0, 12.2, 2.8), (0, 1.3, 27.6)], 0.06, "steel", 4)
    p.pipe([(0, -10.8, 2.8), (0, 1.2, 31)], 0.06, "steel", 4)
    for s in (-1, 1):
        p.pipe([(s * 3.4, 0.6, 2.8), (s * 1.5, 1.3, 19), (0, 1.3, 27)], 0.06, "steel", 4)

    def sail(luff0, luff1, clew, belly, bands):
        """A three-cornered sheet that the wind has filled, sewn from strips."""
        luff0, luff1, clew = map(Vector, (luff0, luff1, clew))
        rows, cols = 12, 6
        def at(i, j, side):
            v, u = i / rows, j / cols
            edge = luff0.lerp(luff1, v); far = clew.lerp(luff1, v)
            far = far + Vector((0, -math.sin(v * math.pi) * 0.9, 0)) if bands == "boxred" else far
            q = edge.lerp(far, u)
            return q + Vector((belly * math.sin(u * math.pi * 0.9) * (1 - v) ** 0.6 + side, 0, 0))
        for lo, hi, mat in ((0, 2, bands), (2, 9, "sail"), (9, 12, bands)):
            bm = bmesh.new()
            for side in (-0.05, 0.05):
                vs = [[bm.verts.new(at(i, j, side)) for j in range(cols + 1)] for i in range(lo, hi + 1)]
                for i in range(hi - lo):
                    for j in range(cols):
                        f = (vs[i][j], vs[i][j + 1], vs[i + 1][j + 1], vs[i + 1][j])
                        bm.faces.new(f if side > 0 else f[::-1])
            me = bpy.data.meshes.new(p.name); bm.to_mesh(me); bm.free(); me.shade_smooth()
            me.materials.append(bpy.data.materials[mat])
            ob = bpy.data.objects.new(p.name, me); bpy.context.scene.collection.objects.link(ob); p.parts.append(ob)
    sail((0, 1.2, 6.2), (0, 1.0, 30), (0.9, -8.4, 6.5), 1.5, "enamel")
    sail((0, 11.6, 4.0), (0, 1.9, 26.4), (1.6, 0.4, 5.4), 1.7, "navy")
    return [p]


def lighthouse():
    p, g, rng = Prop("Lighthouse"), Prop("Lighthouse_Glow"), random.Random(12)
    for i in range(16):
        t = 2 * math.pi * i / 16
        r = rng.uniform(13, 17)
        boulder(p, (r * math.cos(t), r * math.sin(t), rng.uniform(-1.5, 1.4)), rng.uniform(4.2, 6.6), "stone", rng)
    p.lathe([(15, -5), (15, 2.6), (14.2, 3.4), (0, 3.4)], (0, 0, 0), "sandstone", 14, smooth=False)
    p.lathe([(8.4, 3.2), (8.2, 6.4), (7.6, 6.8)], (0, 0, 0), "sandstone", 20)
    radius = lambda z: 5.0 + 2.5 * ((58 - z) / 52) ** 1.5
    edges = [6.6, 17, 27.4, 37.8, 48.2, 58]
    for k, (a, b) in enumerate(zip(edges, edges[1:])):
        mid = (a + b) / 2
        p.lathe([(radius(a), a), (radius(mid), mid), (radius(b), b)], (0, 0, 0), "enamel" if k % 2 else "white", 24)
    p.lathe([(5, 57.4), (6.4, 59.6), (8.0, 60.2), (8.0, 61), (0, 61)], (0, 0, 0), "white", 24)
    ring = [(7.6 * math.cos(2 * math.pi * i / 16), 7.6 * math.sin(2 * math.pi * i / 16), 61) for i in range(17)]
    rail(p, ring, 2.8, 0.16, "dark", 1)
    p.pipe([(x, y, 62.4) for x, y, _ in ring], 0.12, "dark", 4)
    p.lathe([(4.6, 61), (4.6, 63.4), (4.2, 63.4)], (0, 0, 0), "enamel", 12, smooth=False)
    for i in range(12):
        t = 2 * math.pi * i / 12
        p.box((0.3, 0.3, 7.4), (4.3 * math.cos(t), 4.3 * math.sin(t), 67), "dark", rot=(0, 0, math.degrees(t)), bevel=0)
    p.lathe([(4.5, 66.9), (4.5, 67.3)], (0, 0, 0), "dark", 12, smooth=False)
    p.lathe([(5.4, 70.4), (5.4, 71.2), (4.4, 72.6), (1.2, 75.6), (1.0, 77), (1.4, 77.6), (1.0, 78.6), (0, 79)], (0, 0, 0), "enamel", 16)
    p.pipe([(0, 0, 78), (0, 0, 84)], 0.18, "dark", 5)
    p.box((4.4, 1.6, 7), (0, 7.4, 10), "white", bevel=0.2)
    p.box((3, 1.0, 5.4), (0, 8.0, 9.4), "navy", bevel=0.1)
    p.hull([(x, y, z) for y in (6, 8.9) for x, z in ((-2.8, 13.4), (2.8, 13.4), (0, 15.6))], "enamel", 0.1)
    for z, t in ((22, 90), (33, 60), (44, 120), (28, 250), (40, 290)):
        a = math.radians(t)
        p.box((2.0, 1.0, 3.2), (radius(z) * math.cos(a), radius(z) * math.sin(a), z), "glass", rot=(0, 0, t - 90), bevel=0.1)
        p.box((2.7, 0.9, 0.5), (radius(z) * math.cos(a), radius(z) * math.sin(a), z - 1.9), "sandstone", rot=(0, 0, t - 90), bevel=0.08)
    g.lathe([(0.9, 63.4), (2.2, 65), (2.7, 67), (2.2, 69), (0.9, 70.4)], (0, 0, 0), "white", 14)
    # The keeper's cottage.
    p.box((13, 9, 7), (-9.5, 0.5, 6.9), "white", bevel=0.2)
    p.hull([(-9.5 + x, y, z) for x in (-7.2, 7.2) for y, z in ((-5, 10.2), (6, 10.2), (0.5, 15.2))], "roof", 0.16)
    p.box((1.8, 1.8, 5), (-13, -1.4, 14.4), "sandstone", bevel=0.14)
    for x in (-13, -6.4):
        p.box((2.2, 0.4, 2.4), (x, 5.05, 7.6), "glass", bevel=0)
        p.box((2.9, 0.7, 0.4), (x, 5.1, 6.2), "navy", bevel=0.05)
    p.box((2.2, 0.4, 4.6), (-9.7, 5.05, 5.7), "enamel", bevel=0.05)
    return [p, g]


def buoy():
    p, g = Prop("Buoy"), Prop("Buoy_Glow")
    p.lathe([(0, -2.4), (1.6, -2.2), (3.2, -0.6), (3.4, 0.8), (3.0, 1.4), (1.8, 1.7), (0, 1.7)], (0, 0, 0), "enamel", 14)
    p.lathe([(3.5, 0.0), (3.7, 0.3), (3.5, 0.6)], (0, 0, 0), "rubber", 14)
    for i in range(4):
        t = math.pi / 4 + math.pi / 2 * i
        p.pipe([(2.2 * math.cos(t), 2.2 * math.sin(t), 1.5), (0.7 * math.cos(t), 0.7 * math.sin(t), 7.6)], 0.17, "white", 5)
    p.lathe([(1.5, 4.4), (1.5, 4.7)], (0, 0, 0), "white", 10)
    p.box((2.6, 0.2, 1.7), (0, 0, 5.8), "enamel", bevel=0); p.box((0.2, 2.6, 1.7), (0, 0, 5.8), "enamel", bevel=0)
    p.lathe([(1.0, 7.5), (1.0, 7.9), (0, 7.9)], (0, 0, 0), "dark", 10)
    g.lathe([(0.6, 7.9), (0.6, 8.9), (0, 9.3)], (0, 0, 0), "white", 10)
    return [p, g]


def body(p, rings, mat, sides=10, power=1.0):
    """A body along +y from (y, half width, half height, middle height) rings. `mat` may be a list, one for each stretch."""
    made = []
    for y, w, h, z in rings:
        made.append([(w * math.copysign(abs(math.cos(t)) ** power, math.cos(t)), y, z + h * math.copysign(abs(math.sin(t)) ** power, math.sin(t))) for t in (2 * math.pi * i / sides for i in range(sides))])
    if isinstance(mat, str):
        p.loft(made, mat, smooth=True)
    else:
        for i, m in enumerate(mat):
            p.loft(made[i:i + 2], m, smooth=True, caps=(i == 0, i == len(mat) - 1))


def fin(p, outline, mat, thick=0.1, axis=0):
    """A flat piece with a sharp edge; `axis` is the way it is thin."""
    c = Vector([sum(q[i] for q in outline) / len(outline) for i in range(3)])
    n = Vector([thick if i == axis else 0 for i in range(3)])
    bm = bmesh.new()
    ring = [bm.verts.new(q) for q in outline]
    for side in (1, -1):
        top = bm.verts.new(c + n * side)
        for i in range(len(ring)):
            bm.faces.new((ring[i], ring[(i + 1) % len(ring)], top)[::side])
    p.add(bm, mat)


def bird():
    """Wings are parts of their own, hinged at the origin, to be flapped by the game."""
    p = Prop("Bird")
    body(p, [(-1.5, 0.1, 0.06, 0.06), (-0.9, 0.3, 0.26, 0), (0, 0.44, 0.42, -0.04), (0.8, 0.36, 0.36, 0.02), (1.2, 0.27, 0.29, 0.14), (1.55, 0.22, 0.22, 0.18), (1.75, 0.08, 0.08, 0.14)], "feather", 8)
    fin(p, [(-0.14, -1.2, 0.06), (0.14, -1.2, 0.06), (0.62, -2.5, 0.02), (0, -2.3, 0.02), (-0.62, -2.5, 0.02)], "quill", 0.07, 2)
    p.lathe([(0.1, 0), (0.07, 0.24), (0, 0.44)], (0, 1.68, 0.14), "beak", 6, rot=(-96, 0, 0))
    for s in (-1, 1):
        p.box((0.05, 0.1, 0.1), (s * 0.2, 1.44, 0.24), "ink", bevel=0)
    wings = []
    for s, name in ((-1, "BirdWingLeft"), (1, "BirdWingRight")):
        w = Prop(name)
        fin(w, [(0, 0.7, 0.1), (s * 1.3, 0.86, 0.16), (s * 1.6, -0.5, 0.1), (0, -0.62, 0.08)], "feather", 0.1, 2)
        fin(w, [(s * 1.28, 0.86, 0.16), (s * 2.4, 0.5, 0.1), (s * 3.3, -0.5, 0.02), (s * 2.5, -0.56, 0.04), (s * 1.58, -0.5, 0.1)], "quill", 0.07, 2)
        wings.append(w)
    return [p, *wings]


def fishes():
    reef = Prop("ReefFish")
    body(reef, [(-1.5, 0.08, 0.3, 0), (-1.05, 0.2, 0.62, 0), (-0.55, 0.36, 1.05, 0), (-0.2, 0.42, 1.2, 0), (0.35, 0.44, 1.18, 0), (0.7, 0.4, 0.98, 0), (1.2, 0.27, 0.58, -0.04), (1.55, 0.1, 0.2, -0.08)], ["scaleA", "scaleB", "scaleA", "scaleA", "scaleB", "scaleA", "scaleA"], 10)
    fin(reef, [(0, -1.4, 0.24), (0, -2.4, 1.0), (0, -2.15, 0), (0, -2.4, -1.0), (0, -1.4, -0.24)], "scaleA", 0.09)
    fin(reef, [(0, 0.6, 0.95), (0, -0.1, 1.85), (0, -1.1, 1.25), (0, -1.0, 0.55)], "scaleA", 0.09)
    fin(reef, [(0, 0.1, -1.1), (0, -0.7, -1.6), (0, -1.0, -0.6)], "scaleA", 0.09)
    slim = Prop("DartFish")
    body(slim, [(-1.6, 0.06, 0.16, 0), (-0.9, 0.2, 0.36, 0), (0.1, 0.3, 0.5, 0), (0.9, 0.26, 0.42, 0), (1.5, 0.14, 0.22, 0), (1.8, 0.04, 0.06, -0.02)], ["scaleD", "scaleC", "scaleC", "scaleC", "scaleC"], 8)
    fin(slim, [(0, -1.5, 0.14), (0, -2.5, 0.72), (0, -2.05, 0), (0, -2.5, -0.72), (0, -1.5, -0.14)], "scaleD", 0.06)
    fin(slim, [(0, 0.5, 0.42), (0, -0.2, 0.95), (0, -0.6, 0.38)], "scaleD", 0.06)
    for f, y, z, x, k in ((reef, 1.02, 0.2, 0.34, 0.17), (slim, 1.32, 0.08, 0.17, 0.1)):
        for s in (-1, 1):
            f.lathe([(k * 1.5, 0), (k * 1.3, 0.05), (0, 0.06)], (s * x, y, z), "scaleB", 8, rot=(0, s * 90, 0))
            f.lathe([(k, 0.05), (k * 0.8, 0.1), (0, 0.11)], (s * x, y, z), "ink", 8, rot=(0, s * 90, 0))
        for s in (-1, 1):
            fin(f, [(s * x, y - 0.6, -0.1), (s * (x + 0.7), y - 1.25, -0.4), (s * x, y - 1.1, -0.3)], "scaleA" if f is reef else "scaleD", 0.05, 2)
    return [reef, slim]


def turtle():
    p = Prop("Turtle")
    p.hull([(r * 2.5 * math.cos(t), r * 3.2 * math.sin(t) - 0.2, z) for r, z in ((0.96, 0.1), (1, 0.35), (0.74, 1.2), (0.36, 1.65)) for t in (2 * math.pi * i / 10 + 0.3 for i in range(10))], "shell", 0.1)
    p.hull([(r * 2.3 * math.cos(t), r * 3.0 * math.sin(t) - 0.2, z) for r, z in ((1, 0.2), (0.8, -0.5)) for t in (2 * math.pi * i / 10 for i in range(10))], "belly", 0.08)
    body(p, [(2.5, 0.42, 0.4, 0.2), (3.2, 0.6, 0.56, 0.36), (3.9, 0.58, 0.54, 0.46), (4.5, 0.36, 0.3, 0.36), (4.75, 0.12, 0.12, 0.26)], "flipper", 8)
    for s in (-1, 1):
        fin(p, [(s * 1.9, 2.1, 0.1), (s * 4.0, 1.9, 0.3), (s * 5.2, 0.2, 0.1), (s * 3.6, 0.8, 0.1), (s * 2.2, 0.9, 0.0)], "flipper", 0.22, 2)
        fin(p, [(s * 1.5, -2.2, 0.0), (s * 2.7, -3.2, 0.0), (s * 2.0, -4.0, 0.0), (s * 1.0, -2.8, 0.0)], "flipper", 0.16, 2)
        p.lathe([(0.15, 0), (0.12, 0.08), (0, 0.1)], (s * 0.5, 4.0, 0.62), "ink", 8, rot=(0, s * 90, 0))
    return [p]


def ray():
    p = Prop("Ray")
    body(p, [(-3.2, 0.1, 0.1, 0), (-2.4, 0.9, 0.34, 0), (0, 1.7, 0.75, 0.06), (1.8, 1.5, 0.62, 0.05), (2.6, 1.0, 0.36, 0)], "slate", 10)
    p.pipe([(0, -3, 0), (0, -5.4, 0.12), (0.2, -8.4, 0)], 0.13, "slate", 5, 0.2)
    for s in (-1, 1):
        fin(p, [(s * 0.6, 2.4, 0), (s * 0.95, 3.6, -0.14), (s * 1.25, 3.5, -0.2), (s * 1.3, 2.2, 0)], "slate", 0.14, 2)
    wings = []
    for s, name in ((-1, "RayWingLeft"), (1, "RayWingRight")):
        w = Prop(name)
        fin(w, [(0, 2.3, 0), (s * 3.0, 1.9, 0.05), (s * 6.4, -0.8, 0), (s * 3.4, -1.0, 0), (0, -2.4, 0)], "slate", 0.42, 2)
        wings.append(w)
    return [p, *wings]


def jelly():
    """All light: a bell, and arms that hang below it."""
    p = Prop("Jelly_Glow")
    p.lathe([(0, 2.0), (1.0, 1.8), (1.8, 1.1), (2.1, 0.2), (1.9, -0.2), (1.7, 0.1), (0.6, 0.7), (0, 0.8)], (0, 0, 0), "white", 14)
    rng = random.Random(3)
    for i in range(8):
        t = 2 * math.pi * i / 8
        k = 1.5 if i % 2 else 0.7
        p.pipe([(k * math.cos(t), k * math.sin(t), 0.2), (k * 1.1 * math.cos(t + 0.3), k * 1.1 * math.sin(t + 0.3), -1.6), (k * 0.8 * math.cos(t), k * 0.8 * math.sin(t), -3.4), (k * math.cos(t - 0.4), k * math.sin(t - 0.4), -5.2 - rng.random())], 0.13, "white", 4, 0.3)
    return [p]


def whale():
    """60 long. The tail is hinged at its own origin, 19 behind the middle."""
    p = Prop("Whale")
    rings = [(-19, 1.9, 2.2, 0.6), (-12, 3.6, 4.0, 0.5), (-3, 5.6, 5.6, 0.2), (7, 6.6, 6.4, 0), (15, 6.4, 6.0, 0), (21, 5.0, 4.6, 0.1), (25.5, 2.9, 2.5, 0.2), (27.4, 1.0, 0.9, 0.2)]
    p.loft([[(w * math.cos(t), y, z + h * math.sin(t)) for t in (-0.35 + (math.pi + 0.7) * i / 11 for i in range(12))] for y, w, h, z in rings], "slate", smooth=True)
    p.loft([[(w * 0.985 * math.cos(t), y, z + h * 0.985 * math.sin(t)) for t in (math.pi + 0.3 + (math.pi - 0.6) * i / 7 for i in range(8))] for y, w, h, z in rings], "belly", smooth=True)
    for i in range(7):  # The pleats under the jaw.
        t = math.pi * 1.5 + (i - 3) * 0.27
        p.pipe([(w * 0.98 * math.cos(t), y, z + h * 0.98 * math.sin(t)) for y, w, h, z in rings[2:7]], 0.16, "slate", 4, 0.6)
    for s in (-1, 1):
        fin(p, [(s * 5.6, 12, -2.6), (s * 10.5, 9.4, -5.0), (s * 14.5, 3.6, -6.4), (s * 10, 5.6, -5.0), (s * 5.8, 7.4, -3.0)], "slate", 0.7, 2)
        p.lathe([(0.5, 0), (0.4, 0.2), (0, 0.3)], (s * 5.2, 19.6, 0.8), "ink", 8, rot=(0, s * 90, 0))
    fin(p, [(0, -7, 5.0), (0, -11, 7.6), (0, -12.4, 7.0), (0, -12, 4.2)], "slate", 0.5)
    t = Prop("WhaleTail")
    body(t, [(-9, 0.5, 0.5, 0.2), (-5, 1.0, 1.2, 0.3), (0.4, 1.95, 2.25, 0.6)], "slate", 12)
    for s in (-1, 1):
        fin(t, [(0, -6.6, 0.2), (s * 3.6, -7.6, 0.3), (s * 8.4, -11.6, 0.6), (s * 4.0, -11.0, 0.3), (0, -10, 0.2)], "slate", 0.5, 2)
    return [p, t]


def swivel(p):
    """The game aims these by the way the part itself faces, so they are built the other way round."""
    for ob in p.parts:
        ob.data.transform(Matrix.Rotation(math.pi, 4, "Z"))
    return p


def ring(p, r, at, radius, mat, sides=6, steps=18):
    p.pipe([(at[0] + r * math.cos(2 * math.pi * i / steps), at[1] + r * math.sin(2 * math.pi * i / steps), at[2]) for i in range(steps + 1)], radius, mat, sides)


def skylark():
    """The helicopter waiting at every city: round, bright, all window at the front."""
    p, g = Prop("Skylark"), Prop("Skylark_Glow")
    skin = [(9.3, 0.7, 0.6, 3.9), (8.5, 2.0, 1.5, 4.1), (6.4, 3.2, 2.5, 4.7), (3.2, 3.8, 3.2, 5.3), (-1.4, 3.8, 3.2, 5.4), (-4.6, 3.1, 2.6, 5.9), (-7.4, 1.8, 1.7, 6.8), (-9.6, 1.1, 1.15, 7.2), (-14.0, 0.85, 0.9, 7.5), (-18.6, 0.6, 0.65, 7.8)]
    body(p, skin, ["white", "white", "white", "white", "blue", "blue", "white", "hazard", "white"], 18, 0.78)
    # The bubble, its frame, and a wiper.
    body(p, [(9.1, 0.4, 0.4, 5.0), (8.3, 1.9, 1.5, 5.3), (6.3, 3.05, 2.5, 5.9), (3.6, 3.45, 2.95, 6.15), (3.2, 2.2, 1.6, 6.15)], "glass", 18, 0.85)
    p.pipe([(0, 9.15, 5.35), (0, 8.35, 6.9), (0, 6.3, 8.48), (0, 3.6, 9.18)], 0.17, "white", 6)
    for s in (-1, 1):
        p.pipe([(s * 3.62, 5.7, 4.6), (s * 3.2, 5.6, 7.0), (s * 1.9, 5.5, 8.45), (0, 5.45, 8.8)], 0.16, "white", 6)
        # Sliding door: window, rail and handle.
        p.box((0.24, 3.7, 4.5), (s * 3.8, 0.9, 5.3), "white", bevel=0.1)
        p.box((0.14, 2.7, 1.9), (s * 3.93, 0.9, 6.2), "glass", rot=(0, s * 4, 0), bevel=0.06)
        p.box((0.2, 0.7, 0.18), (s * 3.98, 2.3, 4.7), "gun", bevel=0.04)
        p.box((0.2, 6.0, 0.2), (s * 3.78, -1.0, 7.65), "gun", bevel=0.04)
        # Skids: a rail turned up at the front, two legs and a step.
        p.pipe([(s * 3.9, -5.4, 0.42), (s * 3.9, -4.4, 0.3), (s * 3.9, 4.4, 0.3), (s * 3.9, 6.0, 0.7), (s * 3.9, 7.0, 1.7)], 0.3, "gun", 8)
        for y in (3.2, -2.8):
            p.pipe([(s * 1.9, y, 2.8), (s * 3.2, y, 1.9), (s * 3.9, y, 0.35)], 0.26, "gun", 8)
        p.box((1.0, 3.4, 0.2), (s * 3.7, 0.4, 1.7), "gun", bevel=0.05)
        # Engines either side of the mast, breathing in at the front and out behind.
        body(p, [(2.9, 0.95, 0.85, 9.2), (2.2, 1.15, 1.05, 9.25), (-3.0, 1.15, 1.05, 9.15), (-5.4, 0.75, 0.75, 8.75)], "blue", 12, 0.8)
        for ob in p.parts[-1:]:
            ob.data.transform(Matrix.Translation((s * 1.35, 0, 0)))
        p.lathe([(0.72, 0), (0.72, 0.1), (0, 0.12)], (s * 1.35, 2.88, 9.2), "dark", 12, rot=(-90, 0, 0))
        p.pipe([(s * 1.4, -4.9, 8.8), (s * 1.7, -5.9, 9.0), (s * 2.3, -6.7, 9.3)], 0.5, "steel", 10)
        # Tailplane, with its own small fins.
        p.hull([(s * x, y, z) for x, y in ((0.4, -13.3), (0.4, -15.2), (4.3, -14.2), (4.3, -15.5)) for z in (7.4, 7.65)], "blue", 0.05)
        p.hull([(s * x, y, z) for x in (4.25, 4.5) for y, z in ((-13.7, 6.7), (-15.8, 6.7), (-14.6, 9.0), (-16.0, 9.0))], "red", 0.05)
        g.lathe([(0, -0.3), (0.3, 0), (0, 0.3)], (s * 4.4, -13.6, 7.6), "white", 8)
    # Fin and tail rotor housing.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.32, -15.8, 8.0), (0.32, -19.2, 7.6), (0.16, -18.6, 12.6), (0.16, -20.6, 12.6), (0.2, -20.0, 11.0))], "blue", 0.08)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.25, -18.05, 11.5), (0.25, -20.35, 11.5), (0.22, -18.55, 12.75), (0.22, -20.75, 12.75))], "hazard", 0.03)
    p.lathe([(0.55, 0), (0.55, 0.7), (0.3, 0.95)], (0.2, -18.6, 9.4), "gun", 10, rot=(0, 90, 0))
    p.pipe([(0, -17.6, 7.4), (0, -19.0, 6.2), (0, -20.0, 6.0)], 0.16, "gun", 6)
    # Mast.
    p.lathe([(1.5, 9.6), (1.2, 10.4), (0.55, 10.7), (0.5, 12.0), (0, 12.0)], (0, 0, 0), "gun", 12)
    # A lamp under the chin and a winch by the door.
    p.lathe([(0.75, 0.2), (0.85, -0.5), (0.7, -0.75)], (0, 6.4, 2.0), "dark", 12, rot=(28, 0, 0))
    g.lathe([(0.66, -0.72), (0, -0.9)], (0, 6.4, 2.0), "white", 12, rot=(28, 0, 0))
    p.box((1.5, 0.9, 0.7), (4.0, 0.9, 8.3), "yellow", bevel=0.12)
    p.lathe([(0.4, -0.5), (0.4, 0.5)], (4.7, 0.9, 8.0), "steel", 10, rot=(90, 0, 0))
    g.lathe([(0.3, 0), (0.3, 0.25), (0, 0.45)], (0, -19.6, 12.6), "white", 8)
    return [p, g]


def gunship():
    """What a factory builds: narrow, stepped cockpits, wings full of rockets."""
    p, g = Prop("Gunship"), Prop("Gunship_Glow")
    body(p, [(11.2, 0.7, 0.7, 4.3), (10.4, 1.2, 1.2, 4.5), (7.0, 1.9, 1.9, 5.0), (2.0, 2.4, 2.6, 5.7), (-3.6, 2.4, 2.6, 6.0), (-7.4, 1.5, 1.6, 6.8), (-9.4, 0.95, 1.1, 7.2), (-15.0, 0.75, 0.9, 7.5), (-20.0, 0.55, 0.7, 7.8)], ["dark", "gun", "gun", "gun", "gun", "blue", "gun", "hazard"], 12, 0.6)
    # Gunner low in front, pilot high behind.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.7, 9.6, 5.5), (1.45, 5.0, 6.4), (0.95, 7.6, 7.4), (1.1, 5.0, 7.9))], "glass", 0.14)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.15, 5.3, 7.2), (1.7, 0.6, 7.8), (1.0, 3.7, 9.2), (1.2, 0.6, 9.5))], "glass", 0.14)
    for y0, z0, y1, z1, y2, z2 in ((9.6, 5.6, 7.6, 7.5, 5.0, 8.0), (5.3, 7.35, 3.7, 9.3, 0.6, 9.6)):
        p.pipe([(0, y0, z0), (0, y1, z1), (0, y2, z2)], 0.14, "gun", 6)
    for s in (-1, 1):
        # Armour plate beside each seat.
        p.hull([(s * x, y, z) for x, y, z in ((2.0, 7.4, 4.2), (2.45, 0.2, 4.2), (1.7, 7.0, 6.1), (2.3, 0.2, 7.4), (2.4, 7.0, 4.3), (2.85, 0.2, 4.3), (2.1, 6.4, 5.9), (2.65, 0.2, 7.1))], "blue", 0.1)
        # Engines.
        p.lathe([(0.95, -6.2), (1.25, -5.4), (1.45, -3.0), (1.45, 1.4), (1.25, 2.2), (0.95, 2.3), (0.95, 1.5), (0, 1.5)], (s * 2.35, 0, 8.6), "gun", 14, rot=(-90, 0, 0))
        p.lathe([(1.47, 0.4), (1.54, 0.5), (1.54, 1.1), (1.47, 1.2)], (s * 2.35, 0, 8.6), "red", 14, rot=(-90, 0, 0))
        g.lathe([(0.85, -6.15), (0.55, -6.9), (0, -7.4)], (s * 2.35, 0, 8.6), "white", 12, rot=(-90, 0, 0))
        # Wings, a rocket pod and two missiles under each.
        p.hull([(s * x, y, z) for x, y, z in ((2.0, 1.4, 5.6), (2.0, -2.2, 5.6), (2.0, 1.2, 6.2), (2.0, -2.0, 6.2), (7.6, 0.4, 5.0), (7.6, -1.9, 5.0), (7.6, 0.2, 5.35), (7.6, -1.8, 5.35))], "gun", 0.07)
        p.hull([(s * x, y, z) for x, y, z in ((7.5, 1.0, 4.6), (7.5, -2.4, 4.6), (7.5, 0.4, 5.9), (7.5, -2.6, 5.9), (7.85, 1.0, 4.6), (7.85, -2.4, 4.6), (7.85, 0.4, 5.9), (7.85, -2.6, 5.9))], "hazard", 0.05)
        p.box((0.3, 1.8, 1.0), (s * 4.3, -0.5, 4.8), "dark", bevel=0.05)
        p.lathe([(0.8, -2.6), (1.1, -2.2), (1.1, 2.0), (0.95, 2.4), (0, 2.4)], (s * 4.3, -0.3, 3.7), "blue", 14, rot=(-90, 0, 0))
        for i in range(7):
            a, r = i * math.pi / 3, 0 if i == 6 else 0.62
            p.lathe([(0.23, 0), (0.23, 0.12), (0, 0.13)], (s * 4.3 + r * math.cos(a), 2.05, 3.7 + r * math.sin(a)), "rubber", 8, rot=(-90, 0, 0))
        for x in (6.1, 7.1):
            p.box((0.2, 1.4, 0.6), (s * x, -0.7, 4.6), "dark", bevel=0.03)
            p.lathe([(0, 2.9), (0.3, 2.3), (0.36, 1.6), (0.36, -2.4), (0.25, -2.6), (0, -2.6)], (s * x, -0.6, 4.1), "white", 10, rot=(-90, 0, 0))
            p.lathe([(0.38, 1.2), (0.38, 1.7)], (s * x, -0.6, 4.1), "red", 10, rot=(-90, 0, 0))
            for t in (45, 135):
                p.box((0.06, 0.8, 1.3), (s * x, -2.6, 4.1), "dark", rot=(0, t, 0), bevel=0)
        # Main wheels on short legs.
        p.pipe([(s * 1.7, 3.2, 3.8), (s * 2.7, 3.4, 2.6), (s * 2.9, 3.3, 1.2)], 0.3, "steel", 8)
        tyre(p, s * 3.3, 3.3, 1.2, 1.2, 0.8)
        # Tailplane.
        p.hull([(s * x, y, z) for x, y in ((0.4, -17.4), (0.4, -19.8), (5.0, -18.8), (5.0, -20.2)) for z in (7.7, 7.95)], "blue", 0.05)
        g.lathe([(0, -0.28), (0.28, 0), (0, 0.28)], (s * 5.0, -19.4, 7.85), "white", 8)
        g.box((0.1, 2.4, 0.22), (s * 2.86, 2.6, 6.6), "white", rot=(6, 0, s * -4), bevel=0)
    p.pipe([(0, -16.0, 7.0), (0, -16.6, 5.4), (0, -16.8, 4.4)], 0.2, "steel", 8)
    # Swept fin, tail rotor hub, mast.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.34, -15.6, 8.2), (0.34, -20.4, 7.6), (0.18, -20.0, 13.0), (0.18, -22.2, 13.0))], "gun", 0.08)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.27, -18.9, 11.6), (0.27, -21.75, 11.6), (0.24, -20.05, 13.15), (0.24, -22.35, 13.15))], "blue", 0.03)
    p.lathe([(0.55, 0), (0.55, 0.7), (0.3, 0.95)], (0.2, -20.0, 10.0), "steel", 10, rot=(0, 90, 0))
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.1, 1.4, 9.2), (1.3, -4.6, 8.8), (0.7, 0.8, 10.6), (0.8, -3.2, 10.4))], "gun", 0.14)
    p.lathe([(1.0, 10.2), (0.6, 10.8), (0.5, 12.0), (0, 12.0)], (0, 0, 0), "steel", 12)
    # Chin gun and the ball it sees with.
    p.lathe([(1.0, 0.6), (1.1, 0), (0.7, -0.7), (0, -0.9)], (0, 7.2, 3.0), "dark", 12)
    for x in (-0.28, 0.28):
        p.pipe([(x, 7.2, 2.7), (x, 11.4, 2.5)], 0.17, "steel", 8)
    p.box((1.0, 0.5, 0.5), (0, 9.9, 2.58), "gun", bevel=0.06)
    p.lathe([(0, 0.8), (0.55, 0.55), (0.78, 0), (0.55, -0.55), (0, -0.78)], (0, 11.3, 4.1), "dark", 12)
    g.lathe([(0.4, 0), (0, 0.12)], (0, 12.02, 4.1), "white", 10, rot=(-90, 0, 0))
    return [p, g]


def blades():
    """Every rotor turns about its own middle: big ones flat, the tail one on edge."""
    top = Prop("HeliBlades")
    top.lathe([(0, -0.5), (1.1, -0.45), (1.3, 0), (0.9, 0.45), (0, 0.75)], (0, 0, 0), "gun", 12)
    tail = Prop("TailBlades")
    tail.lathe([(0.45, -0.25), (0.45, 0.25), (0, 0.4)], (0, 0, 0), "gun", 10, rot=(0, 90, 0))
    small = Prop("DroneBlades")
    small.lathe([(0.42, -0.2), (0.42, 0.15), (0, 0.4)], (0, 0, 0), "steel", 10)
    for i in range(4):
        a = i * math.pi / 2
        at = lambda r, z=0.0: (r * math.cos(a), r * math.sin(a), z)
        top.box((2.4, 0.6, 0.4), at(1.9), "steel", rot=(0, 0, math.degrees(a)), bevel=0.05)
        top.box((9.2, 1.45, 0.2), at(7.5), "dark", rot=(7, 0, math.degrees(a)), bevel=0.04)
        top.box((1.8, 1.5, 0.22), at(13.0), "hazard", rot=(7, 0, math.degrees(a)), bevel=0.04)
        tail.box((0.14, 0.5, 2.2), (0, 1.5 * math.sin(a), 1.5 * math.cos(a)), "dark", rot=(-math.degrees(a), 0, 0), bevel=0.02)
        tail.box((0.15, 0.52, 0.5), (0, 2.75 * math.sin(a), 2.75 * math.cos(a)), "red", rot=(-math.degrees(a), 0, 0), bevel=0.02)
    for s in (-1, 1):
        small.box((2.0, 0.42, 0.1), (s * 1.3, 0, 0), "dark", rot=(s * 10, 0, 0), bevel=0.02)
        small.box((0.4, 0.44, 0.11), (s * 2.4, 0, 0), "hazard", rot=(s * 10, 0, 0), bevel=0.02)
    return [top, tail, small]


def drone():
    """The scout: four guarded rotors round one big eye."""
    p, g = Prop("Drone"), Prop("Drone_Glow")
    body(p, [(3.0, 0.9, 0.5, 0.0), (2.5, 1.5, 0.95, 0.0), (0.6, 1.9, 1.15, 0.1), (-1.6, 1.7, 1.05, 0.15), (-3.0, 0.9, 0.6, 0.3)], "white", 16, 0.75)
    body(p, [(1.6, 1.0, 0.4, 0.95), (0.8, 1.25, 0.55, 1.05), (-1.8, 1.1, 0.5, 1.05), (-2.8, 0.6, 0.25, 0.85)], "blue", 12, 0.8)
    p.lathe([(1.0, -0.4), (1.25, -0.1), (1.25, 0.4), (1.0, 0.6)], (0, 2.7, -0.35), "dark", 16, rot=(-90, 0, 0))
    g.lathe([(0.95, 0.45), (0.75, 0.75), (0, 0.98)], (0, 2.7, -0.35), "white", 16, rot=(-90, 0, 0))
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * 4.1, sy * 3.5
            p.pipe([(sx * 1.4, sy * 1.2, 0.3), (sx * 2.8, sy * 2.4, 0.35), (x, y, 0.15)], 0.32, "gun", 8)
            p.lathe([(0.4, -0.7), (0.66, -0.5), (0.66, 0.35), (0.42, 0.6), (0, 0.6)], (x, y, 0.3), "yellow", 12)
            ring(p, 2.85, (x, y, 0.75), 0.17, "white" if sy > 0 else "blue")
            for t in (0.25, 1.25, 1.75):
                a = math.atan2(sy, sx) + t * math.pi
                p.pipe([(x + 0.5 * math.cos(a), y + 0.5 * math.sin(a), 0.4), (x + 2.8 * math.cos(a), y + 2.8 * math.sin(a), 0.7)], 0.09, "gun", 5)
            g.lathe([(0, -0.16), (0.2, 0), (0, 0.16)], (x + sx * 2.1, y + sy * 2.1, 0.62), "white", 6)
        p.pipe([(sx * 1.1, 1.4, -0.8), (sx * 1.7, 1.6, -2.0), (sx * 1.7, -1.4, -2.0), (sx * 1.1, -1.2, -0.8)], 0.14, "gun", 6)
    p.pipe([(0, -2.2, 1.2), (0, -2.8, 2.9)], 0.07, "rubber", 5)
    g.lathe([(0, -0.18), (0.2, 0), (0, 0.2)], (0, -2.8, 2.95), "white", 8)
    return [p, g]


def tank():
    """The body both tanks share. Turrets and guns are props of their own, to be aimed."""
    p, g = Prop("TankBody"), Prop("TankBody_Glow")
    # Lower hull, deck and sloped front plate.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((4.6, 8.0, 1.3), (4.6, -8.6, 1.3), (4.6, 10.0, 3.4), (4.6, -9.6, 3.6), (4.6, 6.4, 5.4), (4.6, -9.4, 5.4))], "blue", 0.18)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((8.2, 8.6, 4.4), (8.2, -9.6, 4.4), (8.2, 6.2, 5.4), (8.2, -9.6, 5.6), (6.6, 4.4, 6.6), (6.6, -8.6, 6.6))], "blue", 0.18)
    loop = [(8.0 + 1.95 * math.cos(math.radians(a)), 3.0 + 1.95 * math.sin(math.radians(a))) for a in range(90, -61, -30)]
    loop += [(6.0 + 1.6 * math.cos(math.radians(a)), 1.6 + 1.6 * math.sin(math.radians(a))) for a in (-70, -90)]
    loop += [(-y, z) for y, z in reversed(loop)]
    for s in (-1, 1):
        p.loft([[(s * x, y, z) for y, z in loop] for x in (4.8, 8.0)], "rubber", bevel=0.1)
        # Links all the way round, but not under the skirt where nobody sees them.
        n = len(loop)
        for i in range(n):
            (y0, z0), (y1, z1) = loop[i], loop[(i + 1) % n]
            span = math.hypot(y1 - y0, z1 - z0)
            if (z0 + z1) / 2 > 4.6:
                continue
            count = max(1, round(span / 1.05))
            for k in range(count):
                t = (k + 0.5) / count
                p.box((3.5, 0.62, 0.3), (s * 6.4, y0 + (y1 - y0) * t, z0 + (z1 - z0) * t), "gun", rot=(math.degrees(math.atan2(z1 - z0, y1 - y0)), 0, 0), bevel=0)
        for y in (-5.7, -2.85, 0, 2.85, 5.7):
            p.lathe([(1.35, 0), (1.35, 0.25), (1.0, 0.35), (0.85, 0.2), (0.4, 0.2), (0.3, 0.5), (0, 0.5)], (s * 7.95, y, 1.65), "steel", 14, rot=(0, s * 90, 0))
        for y in (8.0, -8.0):
            p.lathe([(1.4, 0), (1.4, 0.25), (0.6, 0.35), (0.5, 0.6), (0, 0.6)], (s * 7.95, y, 3.0), "brass", 10, rot=(0, s * 90, 0))
        # Skirt plates.
        for i, y in enumerate((-6.9, -2.35, 2.2, 6.3)):
            p.box((0.35, 4.3 if i < 3 else 3.4, 1.9), (s * 8.45, y, 4.15), "white" if i == 3 else "blue", rot=(0, s * -5, 0), bevel=0.1)
        p.box((0.2, 14.4, 0.3), (s * 8.55, -1.6, 5.25), "white", bevel=0.05)
        # Mudguards, lamps, tow hooks.
        p.hull([(s * x, y, z) for x in (4.7, 8.2) for y, z in ((8.4, 4.5), (10.6, 3.9), (10.6, 4.15), (8.4, 5.0))], "gun", 0.06)
        p.lathe([(0.7, -0.3), (0.75, 0.3), (0.6, 0.45)], (s * 5.9, 8.3, 5.35), "dark", 12, rot=(-90, 0, 0))
        g.lathe([(0.6, 0.38), (0, 0.55)], (s * 5.9, 8.3, 5.35), "white", 12, rot=(-90, 0, 0))
        g.box((1.3, 0.1, 0.4), (s * 6.4, -9.68, 5.0), "white", bevel=0)
        p.pipe([(s * 3.2, 9.4, 2.7), (s * 3.2, 10.4, 2.6), (s * 3.2, 10.3, 3.3), (s * 3.2, 9.7, 3.5)], 0.22, "steel", 6)
        # Boxes along the sides and a fat exhaust.
        p.box((1.6, 3.4, 1.1), (s * 7.2, -1.4, 6.3), "gun", bevel=0.12)
        p.lathe([(0.6, -2.2), (0.62, 1.2), (0.45, 1.5)], (s * 5.6, -8.6, 7.0), "steel", 12, rot=(70, 0, 0))
        p.lathe([(0.5, -2.3), (0, -2.1)], (s * 5.6, -8.6, 7.0), "rubber", 12, rot=(70, 0, 0))
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((4.3, 9.6, 4.05), (4.3, 6.9, 5.35), (4.3, 9.75, 4.2), (4.3, 7.05, 5.5))], "hazard", 0.04)
    # Engine deck.
    p.box((7.4, 3.8, 0.4), (0, -6.6, 6.7), "gun", bevel=0.1)
    for i in range(6):
        p.box((6.6, 0.34, 0.24), (0, -8.0 + i * 0.56, 6.95), "dark", rot=(28, 0, 0), bevel=0.02)
    p.pipe([(-6.6, -8.8, 5.6), (-6.7, -9.2, 11.5)], 0.07, "rubber", 5)
    p.box((0.08, 1.7, 1.0), (-6.7, -10.05, 11.0), "hazard", bevel=0)
    p.lathe([(4.2, 6.5), (4.4, 6.85), (4.0, 6.95), (0, 6.95)], (0, 0, 0), "dark", 24)
    return [p, g]


def turrets():
    """Two turrets: a quick one with a long gun, and a slab-sided one with a gun like a drainpipe."""
    a = Prop("TankTop")
    a.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((3.0, 4.6, 0.2), (4.6, 1.4, 0.2), (4.4, -4.2, 0.4), (2.4, 5.0, 1.7), (5.0, 1.0, 1.8), (4.6, -5.0, 1.9), (1.9, 3.4, 3.7), (3.3, 0.6, 3.9), (3.2, -3.9, 3.9))], "blue", 0.2)
    a.box((3.0, 1.6, 2.4), (0, 4.9, 2.45), "gun", bevel=0.25, taper=(0.85, 0.9))
    a.box((7.6, 1.4, 1.8), (0, -5.0, 2.0), "gun", bevel=0.2)
    for x in (-2.4, 0, 2.4):
        a.box((0.16, 1.5, 1.9), (x, -5.02, 2.0), "steel", bevel=0.02)
    for s in (-1, 1):
        a.hull([(s * x, y, z) for x, y, z in ((3.35, 4.3, 0.8), (4.95, 1.4, 0.8), (3.0, 4.0, 2.6), (4.6, 1.2, 2.8), (3.75, 4.5, 0.9), (5.3, 1.5, 0.9), (3.35, 4.2, 2.5), (4.95, 1.35, 2.7))], "white", 0.08)
        for i in range(3):
            a.lathe([(0.3, 0), (0.3, 1.1), (0.2, 1.15), (0, 0.9)], (s * 4.7, -0.4 - i * 0.75, 2.9), "steel", 8, rot=(-35, s * 40, 0))
        a.box((0.14, 2.6, 0.24), (s * 4.86, -2.9, 1.6), "lens", rot=(0, 0, s * 3), bevel=0)
    a.lathe([(1.5, 0), (1.55, 0.5), (1.3, 0.7), (0, 0.8)], (1.4, -1.2, 3.8), "white", 14)
    a.lathe([(1.1, 0), (1.1, 0.3), (0, 0.4)], (-1.6, -1.6, 3.85), "gun", 12)
    a.box((1.3, 1.3, 1.0), (-1.7, 1.2, 4.2), "dark", bevel=0.12)
    a.box((0.95, 0.1, 0.55), (-1.7, 1.86, 4.25), "lens", bevel=0)

    b = Prop("SiegeTop")
    b.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((3.8, 4.4, 0.2), (5.2, 2.0, 0.2), (5.2, -4.6, 0.3), (3.8, 4.8, 3.6), (5.4, 2.0, 3.8), (5.4, -5.0, 3.8), (3.2, 3.6, 4.8), (4.4, 1.4, 5.0), (4.4, -4.4, 5.0))], "red", 0.24)
    b.box((4.8, 1.8, 4.0), (0, 4.75, 3.0), "gun", bevel=0.35, taper=(0.86, 0.86))
    for s in (-1, 1):
        b.box((0.6, 5.4, 3.0), (s * 5.75, -1.4, 2.0), "white", rot=(0, s * -4, 0), bevel=0.16)
        b.box((0.7, 0.9, 3.05), (s * 5.78, -1.4, 2.0), "hazard", rot=(0, s * -4, 0), bevel=0.05)
        b.hull([(s * x, y, z) for x, y, z in ((3.95, 4.7, 0.6), (5.5, 2.1, 0.6), (3.95, 5.0, 3.2), (5.7, 2.1, 3.4), (4.4, 4.95, 0.7), (5.95, 2.3, 0.7), (4.35, 5.25, 3.1), (6.1, 2.3, 3.3))], "white", 0.1)
        # Shells as big as dustbins, ready on the back.
        for i in range(2):
            b.lathe([(0.75, 0), (0.75, 2.2), (0.55, 2.9), (0.2, 3.5), (0, 3.6)], (s * (1.0 + i * 1.75), -5.5, 1.2), "brass", 12)
        b.box((0.14, 0.24, 2.2), (s * 6.1, 0.8, 2.0), "lens", rot=(0, s * -4, 0), bevel=0)
    b.box((7.8, 1.7, 1.0), (0, -5.5, 0.9), "gun", bevel=0.12)
    b.box((7.6, 0.2, 0.4), (0, -6.35, 3.2), "steel", bevel=0.04)
    b.lathe([(1.7, 0), (1.75, 0.7), (1.4, 0.95), (0, 1.05)], (1.9, -1.0, 4.9), "gun", 14)
    b.box((1.8, 1.6, 1.3), (-2.0, 1.2, 5.5), "dark", bevel=0.15)
    b.box((1.35, 0.1, 0.7), (-2.0, 2.02, 5.6), "lens", bevel=0)

    return [swivel(x) for x in (a, b)]


def guns():
    """What the turrets fire with."""
    # Guns run along their own middle.
    c = Prop("TankGun")
    c.lathe([(0.95, -6.2), (0.95, -3.6), (0.66, -3.3), (0.6, 0.4), (0.86, 0.5), (0.86, 1.8), (0.58, 1.9), (0.52, 4.6), (0.9, 4.7), (0.9, 6.1), (0.5, 6.2), (0.5, 5.2), (0, 5.2)], (0, 0, 0), "gun", 14, rot=(-90, 0, 0))
    c.lathe([(0.92, 5.0), (0.97, 5.1), (0.97, 5.7), (0.92, 5.8)], (0, 0, 0), "red", 14, rot=(-90, 0, 0), caps=False)
    d = Prop("SiegeGun")
    d.lathe([(1.9, -4.6), (1.9, -1.8), (1.5, -1.5), (1.45, 2.2), (1.95, 2.4), (1.95, 4.4), (1.35, 4.6), (1.3, 1.6), (0, 1.6)], (0, 0, 0), "gun", 18, rot=(-90, 0, 0))
    for y in (-3.8, -2.6):
        d.lathe([(1.92, y), (2.1, y + 0.1), (2.1, y + 0.6), (1.92, y + 0.7)], (0, 0, 0), "brass", 18, rot=(-90, 0, 0))
    d.lathe([(1.97, 2.8), (2.05, 2.9), (2.05, 3.8), (1.97, 3.9)], (0, 0, 0), "hazard", 18, rot=(-90, 0, 0), caps=False)
    return [swivel(x) for x in (c, d)]


def maple():
    """An autumn tree, for a splash of red among the green."""
    p, rng = Prop("Maple"), random.Random(11)
    p.pipe([(0, 0, -0.3), (0.15, 0.05, 3.0), (-0.1, 0.1, 5.4), (0.1, 0, 8.5)], 0.75, "bark", 7, tip=0.45)
    for a, z in ((0.4, 4.2), (2.6, 4.8), (4.5, 4.5)):
        p.pipe([(0, 0, z), (1.6 * math.cos(a), 1.6 * math.sin(a), z + 1.5), (2.8 * math.cos(a), 2.8 * math.sin(a), z + 2.4)], 0.32, "bark", 5, tip=0.6)
    crowns = [(0, 0, 11.6, 2.9, "autumnB"), (0.4, 0.2, 9.0, 3.3, "autumnA")]
    crowns += [(3.0 * math.cos(a), 3.0 * math.sin(a), 7.6 + 0.9 * (i % 2), 2.5 + 0.35 * (i % 3), ("autumnA", "autumnC", "autumnB")[i % 3]) for i, a in enumerate(t * math.pi / 3 + 0.3 for t in range(6))]
    for x, y, z, r, mat in crowns:
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=r)
        for v in bm.verts:
            v.co *= rng.uniform(0.95, 1.05)
            v.co.z *= 0.84
        bm.transform(Matrix.Translation((x, y, z)))
        p.add(bm, mat, smooth=True)
    return [p]


def dome_point(across, up, grow=0.0):
    """On the dome: 410 across, 300 high. Angles in degrees; 0 across is +Y."""
    a, t = math.radians(across), math.radians(up)
    r, h = (410 + grow) * math.cos(t), (300 + grow) * math.sin(t)
    return (r * math.sin(a), r * math.cos(a), h)


DOME_BANDS = ((0, 27), (27, 54), (54, 84))


def dome():
    """A twelfth of the glass over a city: the frame, a pane for each band, the sill and the crown."""
    f = Prop("DomeFrame")
    f.pipe([dome_point(-15, t, 1) for t in range(0, 85, 7)], 3.4, "steel", 8, 0.55)
    f.pipe([dome_point(-15, t, 5) for t in range(0, 85, 7)], 1.3, "hazard", 6, 0.6)
    for low, _ in DOME_BANDS[1:]:
        f.pipe([dome_point(a, low, 1) for a in range(-15, 16, 5)], 2.3, "steel", 8)
    for low, high in DOME_BANDS[:2]:
        f.pipe([dome_point(0, t, 0.5) for t in range(low, high + 1, 9)], 1.1, "white", 6)
    for up in (0, 27, 54):
        x, y, z = dome_point(-15, up, 1)
        out = Vector((x, y, 0)).normalized()
        f.lathe([(5.6, -4), (6.2, -2.6), (6.2, 2.6), (5.6, 4)], (x, y, z), "gun", 10, rot=(-90 + up, 0, 15))
    made = [f]
    for name, (low, high) in zip("ABC", DOME_BANDS):
        p = Prop(f"DomePane_{name}")
        bm = bmesh.new()
        n = 6
        for side, order in ((0, 1), (-0.9, -1)):  # Seen from inside and out.
            grid = [[bm.verts.new(dome_point(-15 + 30 * i / n, low + (high - low) * j / 4, side)) for i in range(n + 1)] for j in range(5)]
            for j in range(4):
                for i in range(n):
                    bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i])[::order])
        me = bpy.data.meshes.new(p.name); bm.to_mesh(me); bm.free(); me.shade_smooth()
        me.materials.append(bpy.data.materials["white"])
        ob = bpy.data.objects.new(p.name, me); bpy.context.scene.collection.objects.link(ob); p.parts.append(ob)
        made.append(p)
    # Five degrees of the wall the glass stands on, by its own middle, facing out.
    s, g = Prop("DomeSill"), Prop("DomeSill_Glow")
    s.hull([(x, y, z) for x in (-18, 18) for y, z in ((-7, -6), (8, -6), (-6, 5), (-4, 7.5), (4.5, 7.5), (7, 4.5))], "white", 0.4)
    for x in (-12, 0, 12):
        s.box((2.4, 1.6, 9), (x, 7.4, 0.5), "steel", bevel=0.2)
        s.box((2.4, 1.6, 9), (x, -6.8, 0.5), "steel", bevel=0.2)
    s.box((36, 1.2, 1.4), (0, 7.4, 2.4), "hazard", bevel=0.1)
    for x in (-6, 6):
        g.box((6, 0.5, 1.2), (x, 7.7, -0.2), "white", bevel=0)
        g.box((6, 0.5, 1.2), (x, -6.9, 1.0), "white", bevel=0)
    crown, cg = Prop("DomeCrown"), Prop("DomeCrown_Glow")
    crown.lathe([(47, -3.5), (49, -1.5), (48, 2), (30, 9), (14, 13), (13, 18), (0, 18)], (0, 0, 0), "steel", 24)
    crown.lathe([(47, -3.5), (40, -6), (12, -7), (0, -7)], (0, 0, 0), "white", 24, caps=False)
    for i in range(12):
        a = i * math.pi / 6
        crown.box((3, 26, 3), (32 * math.sin(a), 32 * math.cos(a), 8.4), "hazard", rot=(-20, 0, -math.degrees(a)), bevel=0.3)
        cg.box((7, 1.4, 1.2), (48.6 * math.sin(a + 0.26), 48.6 * math.cos(a + 0.26), 0.4), "white", rot=(0, 0, -math.degrees(a + 0.26)), bevel=0)
    cg.lathe([(11, -7.1), (9, -8), (0, -8.4)], (0, 0, 0), "white", 20)
    return [*made, s, g, crown, cg]


def sea_gate():
    """Where a road goes through the glass. The road runs along Y."""
    p, g = Prop("SeaGate"), Prop("SeaGate_Glow")
    span = [math.radians(a) for a in range(-8, 189, 14)]
    for y0, y1, r0, r1, mat in ((-13, 13, 27.5, 32, "white"), (-16, -12, 26.5, 34.5, "steel"), (12, 16, 26.5, 34.5, "steel"), (-3, 3, 31, 36, "hazard")):
        rings = [[(r * math.cos(a), y, r * math.sin(a) + 4) for r, y in ((r0, y0), (r1, y0), (r1, y1), (r0, y1))] for a in span]
        p.loft(rings, mat, bevel=0.35)
    for s in (-1, 1):
        for y in (-14, 14):
            p.box((9, 8, 13), (s * 31, y, 4), "gun", bevel=0.6, taper=(0.8, 0.8))
            p.box((9.4, 8.4, 1.4), (s * 31, y, 1.4), "hazard", bevel=0.15)
            g.lathe([(1.6, 0), (1.6, 2.2), (0, 3.4)], (s * 31, y, 10.6), "white", 10)
        p.pipe([(s * 35, -11, 1), (s * 36.5, -9, 14), (s * 34, -7, 24)], 1.1, "brass", 8)
        p.pipe([(s * 35, 11, 1), (s * 36.5, 9, 14), (s * 34, 7, 24)], 1.1, "brass", 8)
    for y in (-16.3, 16.3):
        for a in range(20, 161, 20):
            t = math.radians(a)
            g.box((5, 0.6, 1.1), (30.4 * math.cos(t), y, 30.4 * math.sin(t) + 4), "white", rot=(0, 90 - a, 0), bevel=0)
    # The big wheel over the way in.
    for s in (-1, 1):
        ring(p, 4.2, (0, 0, 0), 0.6, "red", 6, 14)
        for i in range(3):
            a = i * math.pi / 3
            p.pipe([(-4.2 * math.cos(a), -4.2 * math.sin(a), 0), (4.2 * math.cos(a), 4.2 * math.sin(a), 0)], 0.35, "red", 6)
        for ob in p.parts[-4:]:
            ob.data.transform(Matrix.Translation((0, s * 17.6, 36)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
    curtain = Prop("SeaGate_Curtain")
    curtain.hull([(27 * math.cos(a), y, 27 * math.sin(a) + 4) for a in span[1:-1] for y in (-0.4, 0.4)], "white")
    return [p, g, curtain]


def corals():
    rng = random.Random(5)
    branch = Prop("CoralBranch")
    def grow(at, way, r, depth):
        end = at + way * r * rng.uniform(4.2, 5.6)
        mid = (at + end) / 2 + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), 0)) * r * 0.5
        branch.pipe([at, mid, end], r, "coralA" if depth else "coralB", 6 if depth > 1 else 5, 0.72)
        if depth == 0:
            branch.lathe([(r * 0.86, -r * 0.4), (r * 0.8, r * 0.5), (0, r * 0.9)], end, "coralB", 6)
            return
        for i in range(3 if depth > 1 else 2):
            a = rng.uniform(0, 6.28)
            grow(end - way * r * rng.uniform(0, 1.5), (way + Vector((math.cos(a), math.sin(a), 0.25)) * rng.uniform(0.5, 0.95)).normalized(), r * 0.74, depth - 1)
    for i in range(4):
        a = i * math.pi / 2 + 0.4
        grow(Vector((math.cos(a) * 0.9, math.sin(a) * 0.9, -0.4)), Vector((math.cos(a) * 0.5, math.sin(a) * 0.5, 1)).normalized(), 1.05, 2)
    fan = Prop("CoralFan")
    fan.pipe([(0, 0, -0.5), (0.2, 0, 3.4)], 0.8, "coralC", 6, 0.8)
    for i in range(9):
        a = math.radians(18 + i * 18)
        fan.pipe([(0.2, 0, 3), (4.5 * math.cos(a), rng.uniform(-0.2, 0.2), 3 + 4.2 * math.sin(a)), (9.6 * math.cos(a), rng.uniform(-0.5, 0.5), 3 + 9.4 * math.sin(a) * rng.uniform(0.9, 1.06))], 0.42, "coralC", 5, 0.5)
    for r in (3, 5, 7, 8.8):
        fan.pipe([(r * math.cos(math.radians(a)), rng.uniform(-0.1, 0.1), 3 + r * 0.97 * math.sin(math.radians(a))) for a in range(14, 167, 12)], 0.26, "coralC", 4)
    brain = Prop("CoralBrain")
    for x, y, r in ((0, 0, 4.2), (4.4, 1.4, 2.6), (-2.8, 3.4, 2.1)):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=11, radius=r)
        for v in bm.verts:
            v.co *= rng.uniform(0.95, 1.05); v.co.z = max(v.co.z * 0.86, -r * 0.3)
        bm.transform(Matrix.Translation((x, y, r * 0.24)))
        brain.add(bm, "coralD", smooth=True)
    tubes = Prop("CoralTube")
    for i in range(9):
        a, d = i * 2.4, 0.9 * math.sqrt(i) * 1.15
        h, r = rng.uniform(4, 9.5) * (1.15 - d * 0.16), rng.uniform(0.7, 1.05)
        tubes.lathe([(r * 0.7, -0.6), (r * 0.8, h * 0.4), (r * 1.12, h * 0.95), (r * 1.05, h), (r * 0.72, h), (r * 0.6, h - 1.6), (0, h - 1.7)], (d * math.cos(a), d * math.sin(a), 0), "coralE" if i % 3 else "coralC", 9, rot=(rng.uniform(-9, 9), rng.uniform(-9, 9), 0))
    table = Prop("CoralTable")
    for x, y, z, r in ((0, 0, 6.2, 8.2), (3.8, -3.2, 3.6, 5.0), (-3.4, 3.4, 8.6, 5.4)):
        table.pipe([(x * 0.35, y * 0.35, -0.5), (x * 0.8, y * 0.8, z * 0.6), (x, y, z)], 1.0, "coralF", 7, 1.5)
        rim = [(r * (0.86 + 0.14 * math.sin(i * 2.7 + x)) * math.cos(i * math.pi / 9), r * (0.86 + 0.14 * math.sin(i * 2.7 + x)) * math.sin(i * math.pi / 9)) for i in range(18)]
        table.loft([[(x + u * 0.25, y + v * 0.25, z - 0.6) for u, v in rim], [(x + u, y + v, z + 0.5) for u, v in rim], [(x + u * 0.97, y + v * 0.97, z + 1.0) for u, v in rim], [(x + u * 0.2, y + v * 0.2, z + 0.7) for u, v in rim]], "coralF", smooth=True)
    return [branch, fan, brain, tubes, table]


def kelp():
    rng = random.Random(9)
    made = []
    for name, stems, high in (("KelpTall", 3, 44), ("KelpShort", 5, 13)):
        p = Prop(name)
        for s in range(stems):
            a = s * 2.3
            x, y = (1.6 if stems == 3 else 1.9) * math.cos(a), (1.6 if stems == 3 else 1.9) * math.sin(a)
            h = high * rng.uniform(0.72, 1)
            curve = [Vector((x + 1.6 * math.sin(k * 0.9 + s) * (k / 7), y + 1.6 * math.cos(k * 0.8 + s) * (k / 7), h * k / 7 - 0.5)) for k in range(8)]
            p.pipe(curve, 0.3 if stems == 3 else 0.2, "kelpA", 5, 0.4)
            leaves = 15 if stems == 3 else 6
            for i in range(leaves):
                k = 0.8 + i / leaves * 6.1
                base = curve[int(k)].lerp(curve[min(int(k) + 1, 7)], k % 1)
                t = i * 2.4 + s
                out, size = Vector((math.cos(t), math.sin(t), 0)), (5.6 if stems == 3 else 3.2) * rng.uniform(0.8, 1.15)
                side = Vector((-math.sin(t), math.cos(t), 0)) * size * 0.14
                fin(p, [tuple(base), tuple(base + out * size * 0.4 + side + Vector((0, 0, size * 0.34))), tuple(base + out * size + Vector((0, 0, size * 0.5))), tuple(base + out * size * 0.45 - side + Vector((0, 0, size * 0.1)))], "kelpB" if i % 3 else "kelpA", 0.07, 2)
                if stems == 3 and i % 3 == 0:
                    p.lathe([(0, -0.6), (0.45, 0), (0, 0.7)], tuple(base + out * 0.5), "coralE", 6)
        made.append(p)
    return made


def sea_rocks():
    rng = random.Random(21)
    vent, g = Prop("Vent"), Prop("Vent_Glow")
    for x, y, h, r in ((0, 0, 27, 6.6), (6.4, 3, 16, 4.4), (-4.6, 5, 11, 3.8), (-3, -5.6, 7, 3.2)):
        steps = 7
        prof = [(r * (1 - 0.62 * (i / steps) ** 0.8) * rng.uniform(0.86, 1.12), h * i / steps - 1) for i in range(steps + 1)]
        top = prof[-1][0]
        prof += [(top * 0.66, h - 1), (top * 0.58, h - 3), (0, h - 3.2)]
        vent.lathe(prof, (x, y, 0), "basalt", 9, rot=(rng.uniform(-5, 5), rng.uniform(-5, 5), 0), smooth=False)
        for i in range(4):
            a = rng.uniform(0, 6.28)
            boulder(vent, (x + r * 0.95 * math.cos(a), y + r * 0.95 * math.sin(a), 0.8), r * 0.32, "basalt", rng)
        g.lathe([(top * 0.62, h - 1.7), (0, h - 1.3)], (x, y, 0), "white", 9)
        for i in range(3):
            a = rng.uniform(0, 6.28); z = h * rng.uniform(0.15, 0.6); q = r * (1 - 0.62 * (z / h) ** 0.8) * 0.97
            g.box((0.5, 0.5, h * 0.2), (x + q * math.cos(a), y + q * math.sin(a), z), "white", rot=(rng.uniform(-12, 12), rng.uniform(-12, 12), 45), bevel=0)
    lamp, lg = Prop("SeaLamp"), Prop("SeaLamp_Glow")
    lamp.lathe([(1.9, -1), (1.9, 0.7), (1.0, 1.6), (0.55, 2.6), (0.45, 12)], (0, 0, 0), "gun", 10)
    lamp.lathe([(1.7, 11.8), (1.9, 12.4), (1.2, 12.9)], (0, 0, 0), "brass", 12)
    lamp.lathe([(1.5, 16.0), (1.1, 16.9), (0, 17.4)], (0, 0, 0), "brass", 12)
    for i in range(4):
        a = i * math.pi / 2
        lamp.pipe([(1.75 * math.cos(a), 1.75 * math.sin(a), 12.4), (2.1 * math.cos(a), 2.1 * math.sin(a), 14.3), (1.4 * math.cos(a), 1.4 * math.sin(a), 16.2)], 0.16, "brass", 5)
    lg.lathe([(0.9, 12.8), (1.6, 13.6), (1.7, 14.6), (1.3, 15.7), (0.6, 16.1)], (0, 0, 0), "white", 12)
    return [vent, g, lamp, lg]


def reef_stones():
    """What lies about on the sea floor: a rock with things living on it, and the bare spikes of the rift."""
    rng = random.Random(21)
    reef = Prop("ReefRock")
    stones = ((0, 0, 2.4, 7.2), (6.8, 1.6, 1.2, 4.6), (-5.8, 3.4, 1.0, 4.2), (1.2, -5.8, 0.8, 4.2), (-1.4, 1.2, 6.6, 4.6))
    for x, y, z, r in stones:
        boulder(reef, (x, y, z), r, "stone", rng, 0.72)
    solid = []
    for ob in reef.parts:
        n = sum(len(v) for v, _ in solid)
        solid.append(([v.co.copy() for v in ob.data.vertices], [[i + n for i in f.vertices] for f in ob.data.polygons]))
    tree = BVHTree.FromPolygons([v for vs, _ in solid for v in vs], [f for _, fs in solid for f in fs])
    def on(k, a, d):  # A spot on the upper side of one of them, and the way out of it.
        x, y, z, r = stones[k]
        out = Vector((math.cos(a) * d, math.sin(a) * d, math.sqrt(max(0.05, 1 - d * d)))).normalized()
        at, normal, _, _ = tree.ray_cast(Vector((x, y, z)) + out * 30, -out)
        return at, (out + normal * 1.5).normalized()
    for k, a, d, m in ((4, 0.4, 0.45, "coralA"), (1, 0.2, 0.5, "coralC"), (2, 2.6, 0.55, "coralB"), (3, 4.4, 0.5, "coralA"), (0, 5.6, 0.8, "coralC")):
        at, out = on(k, a, d)
        for i in range(7):  # A tuft of little fingers.
            t = i * 2.4
            way = (out + Vector((math.cos(t), math.sin(t), 0.2)) * (0.15 + i * 0.075)).normalized()
            size = rng.uniform(1.3, 2.3)
            reef.pipe([at - out * 0.4, at + way * size + Vector((0, 0, 0.3))], 0.32, m, 4, 0.7)
    for k, a, d, r in ((4, 3.3, 0.7, 2.1), (0, 2.2, 0.92, 2.9), (1, 5.4, 0.75, 1.9)):  # Shelves.
        at, out = on(k, a, d)
        flat = Vector((out.x, out.y, 0)).normalized()
        c = at + flat * r * 0.4
        rim = [(c.x + r * math.cos(i * math.pi / 5) * rng.uniform(0.84, 1), c.y + r * math.sin(i * math.pi / 5) * rng.uniform(0.84, 1)) for i in range(10)]
        reef.hull([(x, y, at.z + 0.1) for x, y in rim] + [tuple(at - out * 0.5 - Vector((0, 0, r * 0.4)))] + [(c.x + (x - c.x) * 0.8, c.y + (y - c.y) * 0.8, at.z + 0.34) for x, y in rim], "coralF" if k else "coralE", 0.06)
    for k, a, d in ((3, 3.5, 0.62), (0, 0.9, 0.88)):  # Starfish.
        at, out = on(k, a, d)
        side = out.cross(Vector((0, 0, 1))).normalized(); up = side.cross(out)
        for i in range(5):
            t = i * math.tau / 5
            way = side * math.cos(t) + up * math.sin(t)
            across = side * -math.sin(t) + up * math.cos(t)
            reef.hull([tuple(at + out * h + w) for h in (0, 0.42) for w in (across * 0.42, across * -0.42)] + [tuple(at + way * 1.75 + out * 0.1), tuple(at + way * 1.75 + out * 0.3)], "coralB", 0.05)
    rift = Prop("RiftRock")
    for x, y, h, r, lean in ((0, 0, 17, 4.4, 8), (4.6, 1.6, 10.5, 3.2, 20), (-3.8, 2.6, 8, 3.0, -22), (1.2, -4.4, 6.4, 2.8, 10)):
        top = Vector((x + math.sin(math.radians(lean)) * h * 0.6, y + rng.uniform(-1.5, 1.5), h))
        points = [(x + r * math.cos(i * 1.05) * rng.uniform(0.8, 1.1), y + r * math.sin(i * 1.05) * rng.uniform(0.8, 1.1), -1.2) for i in range(6)]
        points += [tuple(Vector((x, y, h * 0.5)).lerp(Vector((top.x, top.y, h * 0.5)), 0.5) + Vector((r * 0.62 * math.cos(i * 1.26 + 0.4), r * 0.62 * math.sin(i * 1.26 + 0.4), rng.uniform(-1, 1)))) for i in range(5)]
        points += [tuple(top), tuple(top + Vector((rng.uniform(-0.8, 0.8), rng.uniform(-0.8, 0.8), -1.4)))]
        rift.hull(points, "basalt", 0.12)
    for i in range(5):
        a = i * 1.3
        boulder(rift, (6.4 * math.cos(a), 6.2 * math.sin(a), 0.2), rng.uniform(1.0, 2.1), "basalt", rng)
    return [reef, rift]


def shipwreck():
    """An old sailing ship, broken in two and settled into the sand."""
    p, rng = Prop("Shipwreck"), random.Random(4)
    def hull(rings, roll, at, turn):
        first = len(p.parts)
        made = []
        for y, w, h, keel in rings:
            curve = [(w * math.sin(t) ** 0.7 if t < math.pi / 2 else w, keel + h * (1 - math.cos(t)) if t < math.pi / 2 else keel + h) for t in (math.pi / 2 * i / 5 for i in range(6))]
            curve = [(0 if i == 0 else x, z) for i, (x, z) in enumerate(curve)] + [(w * 1.03, keel + h * 1.45)]
            outer = [(-x, y, z) for x, z in curve[::-1]] + [(x, y, z) for x, z in curve[1:]]
            inner = [(x * 0.9, y, z + (0.9 if i in range(4, 9) else 0)) for i, (x, y, z) in enumerate(outer)]
            made.append(outer + inner[::-1])
        for i in range(len(made) - 1):  # Strake by strake, with a few gone.
            n = len(made[0])
            p.loft(made[i:i + 2], "plankOld", caps=(i == 0, i == len(made) - 2))
            p.pipe([(x * 1.01, made[i][0][1], z) for x, _, z in made[i][:13]], 0.5, "plankDark", 5)
        for ob in p.parts[first:]:
            ob.data.transform(Matrix.Translation(at) @ Euler((math.radians(turn[0]), math.radians(roll), math.radians(turn[1]))).to_matrix().to_4x4())
    hull([(4, 11, 9, 0), (14, 11, 9, 0), (24, 9.4, 9.4, 0.6), (33, 6.2, 10.4, 2.2), (40, 1.2, 11, 5)], 24, (3, 3, -3.5), (-9, 6))
    hull([(-38, 6.5, 12, 4.5), (-30, 8.6, 11.4, 2.4), (-20, 10.6, 10, 0.6), (-8, 11.4, 9, 0)], -16, (-3, -2, -2.5), (7, -8))
    for y, x, z, tip in ((20, 6, 10, (24, 26, 40)), (-18, -2, 9, (-20, -30, 47))):  # Masts.
        p.pipe([(x, y, z - 8), ((x + tip[0]) / 2, (y + tip[1]) / 2, (z + tip[2]) / 2 + 1), tip], 1.2, "plankDark", 8, 0.55)
        for k in (0.55, 0.8):
            c = Vector((x, y, z)).lerp(Vector(tip), k)
            p.pipe([tuple(c + Vector((-3, 11, -2.6))), tuple(c + Vector((0, 0, 0.8))), tuple(c + Vector((2, -11, 1.6)))], 0.5, "plankDark", 6)
    p.pipe([(5, 41, 11), (8, 56, 19)], 0.9, "plankDark", 7, 0.5)
    for i in range(9):  # Loose timber.
        a, d = rng.uniform(0, 6.28), rng.uniform(13, 24)
        p.box((1.4, rng.uniform(7, 14), 0.6), (d * math.cos(a), d * 1.3 * math.sin(a), 0.4), "plankOld", rot=(rng.uniform(-8, 8), rng.uniform(-10, 10), rng.uniform(0, 180)), bevel=0.08)
    for x, y, z, r, m in ((15, 24, 0.6, 2.6, "coralD"), (-15, -18, 0.6, 3.0, "coralE"), (13, -8, 0.6, 3.4, "coralA"), (-11, -32, 0.4, 2.2, "coralB"), (-12, 12, 0.6, 2.8, "coralC")):
        bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=9, v_segments=6, radius=r); bm.transform(Matrix.Translation((x, y, z))); p.add(bm, m, smooth=True)
    return [p]


def habitats():
    """Homes on the sea floor (32 x 22 x 24), and the drum a laboratory is stacked from (radius 10)."""
    p, g = Prop("HabPod"), Prop("HabPod_Glow")
    along = (0, 90, 0)
    p.lathe([(0, -16), (3.5, -15.4), (6.8, -13.6), (8.6, -10.6), (9, -8), (9, 8), (8.6, 10.6), (6.8, 13.6), (3.5, 15.4), (0, 16)], (0, 0, 12), "white", 20, rot=along)
    for x in (-8.4, 0, 8.4):
        p.lathe([(9.1, -0.8), (9.6, -0.6), (9.6, 0.6), (9.1, 0.8)], (x, 0, 12), "steel", 20, rot=along)
    p.lathe([(9.05, -7.4), (9.12, -7.3), (9.12, -5.9), (9.05, -5.8)], (0, 0, 12), "hazard", 20, rot=along)
    for x in (-10, 10):
        for s in (-1, 1):
            p.pipe([(x, s * 5.5, 6.4), (x, s * 7.6, 3), (x, s * 8.4, 0.4)], 0.9, "steel", 8)
            p.lathe([(2.2, -0.6), (2.2, 0.4), (1.2, 0.9)], (x, s * 8.4, 0), "gun", 10)
    for s in (-1, 1):
        for x in (-4.2, 4.2):
            c, n = 0.94, 0.34
            p.lathe([(2.9, -0.3), (2.9, 0.5), (2.3, 0.8), (2.2, 0.4)], (x, s * 9 * c, 12 + 9 * n), "steel", 14, rot=(-s * 70, 0, 0))
            g.lathe([(2.2, 0.42), (0, 0.6)], (x, s * 9 * c, 12 + 9 * n), "white", 14, rot=(-s * 70, 0, 0))
        p.lathe([(4.4, -0.2), (4.4, 0.7), (3.7, 1.0), (3.6, 0.4)], (s * 15.2, 0, 12.6), "steel", 16, rot=(0, s * 90, 0))
        g.lathe([(3.6, 0.45), (0, 1.1)], (s * 15.2, 0, 12.6), "white", 16, rot=(0, s * 90, 0))
    # The way in: a short tube with a round door.
    p.lathe([(4.2, 0), (4.2, 5.2), (4.8, 5.3), (4.8, 6.4), (3.6, 6.6), (3.6, 6.0), (0, 6.0)], (0, 5.4, 5.6), "white", 16, rot=(-90, 0, 0))
    p.lathe([(1.4, 5.9), (1.4, 6.5), (0.6, 6.6)], (0, 5.4, 5.6), "red", 10, rot=(-90, 0, 0))
    p.box((7, 5, 1.4), (0, 10.6, 0.5), "steel", bevel=0.15)
    # On top: a hatch, tanks and an aerial with a light.
    p.lathe([(3.4, 20.4), (3.4, 22.4), (2.6, 23.4), (0, 23.8)], (-4.5, 0, 0), "steel", 14)
    for y in (-2.6, 2.6):
        p.lathe([(0, -4.6), (1.6, -4), (1.8, -3), (1.8, 3), (1.6, 4), (0, 4.6)], (6.5, y, 21), "yellow", 10, rot=along)
    p.pipe([(1, 0, 20.6), (1, 0, 27.5)], 0.2, "gun", 5)
    g.lathe([(0, -0.6), (0.6, 0), (0, 0.6)], (1, 0, 27.6), "white", 8)

    foot, fg = Prop("LabFoot"), Prop("LabFoot_Glow")
    foot.lathe([(12, -1), (12, 1.2), (11, 1.8), (11, 9.6), (12, 10.4), (12, 12.4), (10, 13)], (0, 0, 0), "white", 24)
    storey, sg = Prop("LabDrum"), Prop("LabDrum_Glow")
    prof = []
    for k in range(4):  # Four floors, each with a waist of glass.
        z = k * 10
        prof += [(10, z), (10, z + 3.4), (9.3, z + 3.8), (9.3, z + 7.6), (10, z + 8), (10, z + 10)]
    storey.lathe(prof, (0, 0, 0), "white", 24)
    for k in range(4):
        z = k * 10 + 5.7
        storey.lathe([(9.34, z - 1.7), (9.4, z - 1.6), (9.4, z + 1.6), (9.34, z + 1.7)], (0, 0, 0), "glass", 24, caps=False)
        for i in range(12):
            a = i * math.pi / 6 + (k % 2) * 0.26
            at = (9.5 * math.cos(a), 9.5 * math.sin(a), z)
            storey.box((0.7, 0.5, 4), (9.75 * math.cos(a + 0.26), 9.75 * math.sin(a + 0.26), z), "steel", rot=(0, 0, math.degrees(a + 0.26)), bevel=0)
            if (i * 7 + k * 5) % 11 < 6:
                sg.box((0.2, 3.2, 2.7), at, "white", rot=(0, 0, math.degrees(a)), bevel=0)
    for a in (0.8, 2.9, 5.0):
        storey.pipe([(10.6 * math.cos(a), 10.6 * math.sin(a), 0), (10.6 * math.cos(a), 10.6 * math.sin(a), 40)], 0.7, "hazard", 6)
    for i in range(8):
        a = i * math.pi / 4
        foot.box((1.4, 5.6, 5.4), (11.1 * math.cos(a), 11.1 * math.sin(a), 5), "steel", rot=(0, 0, math.degrees(a)), bevel=0.15)
        fg.box((0.4, 4.4, 4.2), (11.75 * math.cos(a), 11.75 * math.sin(a), 5), "white", rot=(0, 0, math.degrees(a)), bevel=0)
    cap, cg = Prop("LabCap"), Prop("LabCap_Glow")
    cap.lathe([(10, 0), (11.6, 0.8), (11.6, 2.4), (10.4, 3)], (0, 0, 0), "steel", 24)
    cap.lathe([(9.6, 2.8), (9.2, 5.4), (7.4, 8.4), (4.4, 10.4), (1.6, 11), (1.4, 13), (0, 13)], (0, 0, 0), "glass", 24)
    for i in range(6):
        a = i * math.pi / 3
        cap.pipe([(9.7 * math.cos(a), 9.7 * math.sin(a), 2.8), (9.3 * math.cos(a), 9.3 * math.sin(a), 5.4), (7.5 * math.cos(a), 7.5 * math.sin(a), 8.5), (1.6 * math.cos(a), 1.6 * math.sin(a), 11.2)], 0.4, "white", 6)
    cg.lathe([(11.7, 1.1), (11.8, 1.6), (11.7, 2.1)], (0, 0, 0), "white", 24, caps=False)
    cg.lathe([(0, 12.9), (1, 13.6), (0, 14.8)], (0, 0, 0), "white", 10)
    return [p, g, foot, fg, storey, sg, cap, cg]


def deep_cores():
    """The two things a kaiju is after down here. Both stand 62 across and 168 high."""
    p, g = Prop("PearlCore"), Prop("PearlCore_Glow")
    p.lathe([(31, 0), (31, 3), (27, 5), (22, 9), (15, 16), (11, 30), (9.6, 52), (10.4, 74), (14, 90), (20, 99), (20, 102)], (0, 0, 0), "white", 28)
    for i in range(6):  # Roots of coral climbing the stem.
        a = i * math.pi / 3
        p.pipe([((29 - 19 * k ** 0.5) * math.cos(a + k * 1.6), (29 - 19 * k ** 0.5) * math.sin(a + k * 1.6), 3 + 88 * k) for k in (0, 0.12, 0.25, 0.45, 0.7, 1)], 2.4, "coralA" if i % 2 else "coralC", 7, 0.6)
    for z, r in ((34, 11.6), (52, 10.4), (70, 11.0)):
        g.lathe([(r - 0.6, z - 1), (r + 0.5, z), (r - 0.6, z + 1)], (0, 0, 0), "white", 24, caps=False)
    # A great open shell: two ribbed halves, one lying, one standing behind.
    def valve(tilt, at, mat):
        rows = []
        for j in range(7):
            v = j / 6
            row = []
            for i in range(25):
                u = math.radians(-78 + 156 * i / 24)
                r = 40 * v * (1 + 0.045 * math.cos(i * math.pi / 2)) + 3
                row.append((r * math.sin(u), r * math.cos(u) - 12, -13 * math.sin(min(v, 0.98) * math.pi * 0.62) + 1.1 * math.cos(i * math.pi / 2) * v))
            rows.append(row)
        for off, m, order in ((0, mat, 1), (2.0, "belly", -1)):
            bm = bmesh.new()
            made = [[bm.verts.new((x, y, z + off)) for x, y, z in row] for row in rows]
            for a, b in zip(made, made[1:]):
                for i in range(24):
                    bm.faces.new((a[i], a[i + 1], b[i + 1], b[i])[::order])
            bm.transform(Matrix.Translation(at) @ Matrix.Rotation(math.radians(tilt), 4, "X"))
            me = bpy.data.meshes.new(p.name); bm.normal_update(); bm.to_mesh(me); bm.free(); me.shade_smooth(); me.materials.append(bpy.data.materials[m])
            ob = bpy.data.objects.new(p.name, me); bpy.context.scene.collection.objects.link(ob); p.parts.append(ob)
    valve(12, (0, -2, 113), "coralC")
    valve(100, (0, -10, 118), "coralC")
    g.lathe([(17 * math.sin(t), -17 * math.cos(t)) for t in (math.pi * i / 14 for i in range(15))], (0, 5, 128), "white", 26)

    f, h = Prop("ForgeCore"), Prop("ForgeCore_Glow")
    f.lathe([(31, 0), (31, 6), (26, 9), (26, 16), (22, 19)], (0, 0, 0), "gun", 16, smooth=False)
    f.lathe([(27, 9.5), (27.4, 10), (27.4, 14), (27, 14.5)], (0, 0, 0), "hazard", 16, smooth=False, caps=False)
    h.lathe([(8, 16), (7, 40), (8.4, 70), (7, 100), (8, 128)], (0, 0, 0), "white", 18)
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        c, s = math.cos(a), math.sin(a)
        f.pipe([(27 * c, 27 * s, 6), (20 * c, 20 * s, 60), (14 * c, 14 * s, 120), (12 * c, 12 * s, 140)], 2.6, "steel", 8, 0.7)
        n = i * math.pi / 2 + 3 * math.pi / 4
        for z0, z1 in ((20, 50), (50, 80), (80, 108)):
            r0, r1 = 27 - 13 * z0 / 120, 27 - 13 * z1 / 120
            f.pipe([(r0 * c, r0 * s, z0), (r1 * math.cos(n), r1 * math.sin(n), z1)], 0.9, "red", 6)
            f.pipe([(r0 * math.cos(n), r0 * math.sin(n), z0), (r1 * c, r1 * s, z1)], 0.9, "red", 6)
        f.pipe([(24 * math.cos(a + 0.78), 24 * math.sin(a + 0.78), 4), (18 * math.cos(a + 0.78), 18 * math.sin(a + 0.78), 24), (17 * math.cos(a + 0.78), 17 * math.sin(a + 0.78), 44), (10 * math.cos(a + 0.78), 10 * math.sin(a + 0.78), 52)], 2.0, "brass", 8)
    for z in (50, 80, 108):
        r = 28 - 13 * z / 120
        f.lathe([(r, z - 1.4), (r + 1.6, z - 1), (r + 1.6, z + 1), (r, z + 1.4), (10.5, z + 1.4), (10.5, z - 1.4)], (0, 0, 0), "steel", 16, smooth=False)
        h.lathe([(r + 1.7, z - 0.5), (r + 1.9, z), (r + 1.7, z + 0.5)], (0, 0, 0), "white", 16, caps=False)
    f.lathe([(17, 126), (20, 130), (20, 140), (15, 148), (9, 151), (8, 160), (0, 162)], (0, 0, 0), "gun", 16, smooth=False)
    h.lathe([(20.1, 133), (20.6, 135), (20.1, 137)], (0, 0, 0), "white", 16, caps=False)
    h.lathe([(0, 161), (3, 163), (3, 166), (0, 168)], (0, 0, 0), "white", 12)
    return [p, g, f, h]


def slab(p, outline, z, thick, mat, bevel=0.0):
    """A flat plate with the given outline."""
    return p.loft([[(x, y, z) for x, y in outline], [(x, y, z + thick) for x, y in outline]], mat, bevel)


def sail_plan(w, d, back, n=11, tail=2.5):
    """The floor of a tower shaped like a sail: straight behind, bellied in front."""
    pts = [(w * math.cos(math.pi * i / (n - 1)), back + d * math.sin(math.pi * i / (n - 1)) ** 0.8) for i in range(n)]
    return pts + [(-w * 0.55, back - tail), (w * 0.55, back - tail)]


def island_cores():
    """What the kaiju is after in three of the island's cities. All stand 62 across and about 168 high."""
    # Titan Fortress: a shield tower. Four armoured legs, three rings and a claw round a ball of light.
    p, g = Prop("PylonCore"), Prop("PylonCore_Glow")
    eighth = math.pi / 8
    p.lathe([(31, 0), (31, 9), (28.5, 12), (28.5, 17), (23, 21), (23, 25), (12, 27)], (0, 0, 0), "stone", 8, smooth=False, turn=eighth)
    p.lathe([(31.05, 5), (31.4, 5.4), (31.4, 8), (31.05, 8.4)], (0, 0, 0), "hazard", 8, smooth=False, turn=eighth, caps=False)
    for i in range(4):
        turn = i * 90
        c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
        on = lambda x, y, z: (x * c - y * s, x * s + y * c, z)
        square = lambda y, w, d, z: [on(-w, y - d, z), on(w, y - d, z), on(w, y + d, z), on(-w, y + d, z)]
        p.loft([square(23, 6.5, 5, 9), square(18.5, 5.6, 4.2, 44), square(12.6, 4.4, 3.4, 92), square(9, 3.6, 2.8, 124)], "gun", 0.5)
        for z0, z1, y0, y1, w in ((22, 48, 26.4, 23.2, 5), (54, 78, 22.6, 18.6, 4.2), (86, 108, 17.6, 14.8, 3.4)):  # Armour, bolted on the outside.
            p.loft([square(y0, w, 0.9, z0), square(y1, w * 0.86, 0.9, z1)], "steel", 0.35)
        p.box((7.4, 1.4, 3), on(0, 28.4, 15), "orange", (0, 0, turn), 0.2)
        # A bunker door between the legs.
        d = turn + 45
        c2, s2 = math.cos(math.radians(d)), math.sin(math.radians(d))
        p.box((9, 2.4, 10), (-28.3 * s2, 28.3 * c2, 5), "dark", (0, 0, d), 0.3)
        g.box((5, 0.6, 1), (-29.7 * s2, 29.7 * c2, 11.2), "white", (0, 0, d), 0)
        # The claw.
        p.pipe([on(0, 8, 118), on(0, 14, 128), on(0, 17, 140), on(0, 14.5, 152), on(0, 8, 162), on(0, 4, 168)], 3.2, "steel", 6, 0.22)
        p.pipe([on(0, 9, 116), on(0, 16.4, 127), on(0, 19.6, 139)], 1.3, "orange", 5, 0.5)
    g.lathe([(7, 26), (5.4, 50), (4.6, 84), (5.6, 120)], (0, 0, 0), "white", 12)
    g.lathe([(10 * math.sin(t), 143 - 10 * math.cos(t)) for t in (math.pi * i / 12 for i in range(13))], (0, 0, 0), "white", 20)
    p.lathe([(4, 114), (11, 118), (11, 122), (7, 127), (5, 134)], (0, 0, 0), "dark", 8, smooth=False, turn=eighth)
    for z, r in ((50, 27), (81, 22), (110, 17)):
        p.lathe([(r - 2.6, z - 1.8), (r, z - 1.8), (r + 1, z), (r, z + 1.8), (r - 2.6, z + 1.8), (r - 2.6, z - 1.8)], (0, 0, 0), "steel", 24, smooth=False, caps=False)
        g.lathe([(r + 0.7, z - 0.8), (r + 1.4, z), (r + 0.7, z + 0.8)], (0, 0, 0), "white", 24, caps=False)
        for i in range(8):
            a = i * math.pi / 4 + eighth
            p.box((3.4, 3.4, 5.4), (r * math.cos(a), r * math.sin(a), z), "gun", (0, 0, math.degrees(a)), 0.3)

    # Azure Harbour: two sails back to back over a hangar.
    q, h = Prop("SailCore"), Prop("SailCore_Glow")
    q.box((62, 62, 3), (0, 0, 1.5), "white", bevel=0.3)
    q.box((54, 54, 14), (0, 0, 10), "glass", bevel=0)
    q.box((60, 60, 2.4), (0, 0, 17.6), "white", bevel=0.3)
    q.box((50, 50, 12), (0, 0, 24.5), "glass", bevel=0)
    q.box((57, 57, 2.6), (0, 0, 31.6), "white", bevel=0.3)
    q.box((57.6, 57.6, 0.9), (0, 0, 29.6), "boxteal", bevel=0)
    for i in range(4):
        for k in range(-3, 4):
            a = math.radians(i * 90)
            x, y = k * 8.6, 27.6
            q.box((1.3, 1.3, 14), (x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a), 10), "white", (0, 0, i * 90), 0)
    q.box((18, 6, 12), (0, 28.4, 6), "navy", bevel=0.3)  # The hangar's mouth.
    for i in range(5):
        q.box((17, 0.5, 1.6), (0, 31.5, 2 + i * 2.2), "steel", bevel=0)
    q.box((22, 8, 1.4), (0, 30, 13.4), "boxteal", (-8, 0, 0), 0.2)
    def sail_tower(x, y, face, top, wide, deep):
        def at(outline, z):
            return [(x + px, y + face * py, z) for px, py in outline][::face]
        shape = lambda t: (wide * (1 - 0.72 * t ** 1.7), deep * (1 - t ** 1.5) + 2.2)
        floors = int((top - 33) / 7.6)
        for i in range(floors):
            t0, t1 = i / floors, (i + 1) / floors
            z0, z1 = 33 + (top - 33) * t0, 33 + (top - 33) * t1
            (w0, d0), (w1, d1) = shape(t0), shape(t1)
            q.loft([at(sail_plan(w0 - 1, d0 - 1, 0), z0), at(sail_plan(w1 - 1, d1 - 1, 0), z1)], "glazing", caps=(i == 0, i == floors - 1))
            q.loft([at(sail_plan(w1 + 0.4, d1 + 0.6, 0, tail=3.2), z1 - 1.1), at(sail_plan(w1 + 0.4, d1 + 0.6, 0, tail=3.2), z1)], "white")
        for k in range(1, 10):  # Window bars.
            bar = []
            for i in range(7):
                t = i / 6 * 0.985
                w, d = shape(t)
                px, py = sail_plan(w - 0.9, d - 0.9, 0)[k]
                bar.append((x + px, y + face * py, 33 + (top - 33) * t))
            q.pipe(bar, 0.26, "white", 3)
        # The two edges of the sail, swept up to a point.
        for side in (-1, 1):
            rows = []
            for i in range(8):
                t = i / 7
                w, d = shape(t)
                z = 31 + (top + 9 - 31) * t
                rows.append([(x + side * (w + k), y + face * v, z) for k, v in ((0, -4.4), (1.5, -4.4), (1.5, d * 0.42 + 1.6), (0, d * 0.42 + 1.6))][::side * face])
            q.loft(rows, "white", 0)
            h.loft([[(x + side * (shape(i / 7)[0] + 1.6), y + face * (shape(i / 7)[1] * 0.42 + v), row[0][2]) for v in (0.2, 1.5)] + [(x + side * (shape(i / 7)[0] + 0.2), y + face * (shape(i / 7)[1] * 0.42 + 2.2), row[0][2])] for i, row in enumerate(rows)], "white")
        q.pipe([(x, y - face * 3.4, 32), (x, y - face * 3.4, top + 4), (x, y - face * 3.4, top + 16)], 1.3, "steel", 6, 0.3)
    sail_tower(-5, -1, 1, 146, 21, 25)
    sail_tower(7, -5, -1, 106, 17, 17)
    q.lathe([(9, 33), (9.6, 34), (9.6, 35), (0, 35)], (19, 18, 0), "dark", 20, smooth=False)
    q.lathe([(7.4, 35.02), (7.4, 35.2), (6.4, 35.2), (6.4, 35.02)], (19, 18, 0), "white", 20, smooth=False, caps=False)
    for k in (-1.6, 1.6):
        q.box((0.9, 6, 0.2), (19 + k, 18, 35.1), "white", bevel=0)
    q.box((2.6, 0.9, 0.2), (19, 18, 35.1), "white", bevel=0)
    h.lathe([(2.4 * math.sin(t), 163 - 2.4 * math.cos(t)) for t in (math.pi * i / 8 for i in range(9))], (-5, -4.4, 0), "white", 12)

    # Arc Power Plant: a round vessel with a lightning coil on top.
    f, e = Prop("ReactorCore"), Prop("ReactorCore_Glow")
    f.lathe([(31, 0), (31, 8), (28, 11), (28, 13)], (0, 0, 0), "stone", 24, smooth=False)
    f.lathe([(31.05, 4), (31.4, 4.4), (31.4, 7), (31.05, 7.4)], (0, 0, 0), "hazard", 24, smooth=False, caps=False)
    skin = [(23, 12), (25.4, 20), (26.4, 34), (26, 50), (23.6, 64), (19, 76), (12.6, 84), (9, 87)]
    f.lathe(skin, (0, 0, 0), "white", 32)
    for i in range(12):
        a = i * math.pi / 6
        f.pipe([((r + 0.35) * math.cos(a), (r + 0.35) * math.sin(a), z) for r, z in skin[:-1]], 0.75, "gun", 5)
    for z, r in ((20, 25.6), (42, 26.4), (64, 23.8)):
        f.lathe([(r, z - 1.6), (r + 1.3, z - 1.2), (r + 1.3, z + 1.2), (r - 0.4, z + 1.6)], (0, 0, 0), "gun", 32, smooth=False, caps=False)
        e.lathe([(r + 1.35, z - 0.6), (r + 1.9, z), (r + 1.35, z + 0.6)], (0, 0, 0), "white", 32, caps=False)
    for i in range(4):  # Stacks at the corners, piped into the vessel.
        a = i * math.pi / 2 + math.pi / 4
        x, y = 33 * math.cos(a), 33 * math.sin(a)
        f.lathe([(4.6, 0), (4.2, 40), (3.6, 88)], (x, y, 0), "keel", 12)
        f.lathe([(3.65, 88), (4.4, 89), (4.4, 95), (3.4, 95), (3.4, 90)], (x, y, 0), "hazard", 12, smooth=False)
        f.pipe([(x, y, 58), (x * 0.8, y * 0.8, 58), (x * 0.72, y * 0.72, 54), (x * 0.68, y * 0.68, 46)], 1.7, "brass", 7)
        f.pipe([(x, y, 14), (x * 0.82, y * 0.82, 14)], 2.2, "steel", 7)
        n = a + math.pi / 4
        f.box((9, 6, 11), (28 * math.cos(n), 28 * math.sin(n), 14), "gun", (0, 0, math.degrees(n) + 90), 0.4)
        e.box((5, 0.6, 2.4), (31.1 * math.cos(n), 31.1 * math.sin(n), 16), "white", (0, 0, math.degrees(n) + 90), 0)
    f.lathe([(10, 86), (12, 88), (12, 92), (7, 95)], (0, 0, 0), "gun", 20, smooth=False)
    f.lathe([(5.2, 94), (4.6, 140), (6, 146)], (0, 0, 0), "dark", 12)
    for i in range(6):  # Insulators, wide and glazed, with a lit coil between each two.
        z = 98 + i * 7.6
        f.lathe([(4.8, z - 1.6), (10.4 - i * 0.55, z - 0.6), (10.2 - i * 0.55, z + 0.4), (4.8, z + 1.8)], (0, 0, 0), "glaze", 20, caps=False)
        if i < 5:
            e.lathe([(5, z + 2.6), (6.6, z + 3.4), (6.6, z + 4.4), (5, z + 5.2)], (0, 0, 0), "white", 16, caps=False)
    ring(f, 11.5, (0, 0, 148), 4, "steel", 10, 28)
    for i in range(6):
        a = i * math.pi / 3
        f.pipe([(5 * math.cos(a), 5 * math.sin(a), 146), (9.4 * math.cos(a), 9.4 * math.sin(a), 148)], 0.9, "gun", 5)
    e.lathe([(8 * math.sin(t), 160 - 8 * math.cos(t)) for t in (math.pi * i / 12 for i in range(13))], (0, 0, 0), "white", 20)
    f.lathe([(3, 145), (4.4, 150), (3.4, 154)], (0, 0, 0), "gun", 12)
    return [p, g, q, h, f, e]


def power_station():
    """What holds up a city's shield. 84 long, 66 deep and 86 high: wide and low, where a core is a tower."""
    p, g = Prop("PowerStation"), Prop("PowerStation_Glow")
    p.loft([[(-42, -33, 0), (42, -33, 0), (42, 33, 0), (-42, 33, 0)], [(-42, -33, 4), (42, -33, 4), (42, 33, 4), (-42, 33, 4)], [(-39, -30, 6), (39, -30, 6), (39, 30, 6), (-39, 30, 6)]], "stone", 0.4)
    for y in (-33.1, 33.1):
        p.box((84, 0.6, 2), (0, y, 2.6), "hazard", bevel=0)
    for x in (-42.1, 42.1):
        p.box((0.6, 66, 2), (x, 0, 2.6), "hazard", bevel=0)
    # The hall in the middle, with its three prongs round a ball of light.
    skin = [(23, 6), (23, 26), (21.6, 31), (17, 36), (11, 39)]
    p.lathe(skin, (0, 0, 0), "white", 28)
    for i in range(14):
        a = i * math.pi / 7
        p.pipe([((r + 0.3) * math.cos(a), (r + 0.3) * math.sin(a), z) for r, z in skin], 0.7, "gun", 5)
    for z in (9, 25):
        p.lathe([(23, z - 1.5), (24.6, z - 1.2), (24.6, z + 1.2), (23, z + 1.5)], (0, 0, 0), "gun", 28, smooth=False, caps=False)
    g.lathe([(23.1, 11.4), (23.9, 12), (23.9, 13), (23.1, 13.6)], (0, 0, 0), "white", 28, caps=False)
    p.lathe([(13, 37), (14, 39), (14, 43), (9, 46), (5, 47)], (0, 0, 0), "dark", 18, smooth=False)
    g.lathe([(4.4, 46), (3, 52), (3, 56)], (0, 0, 0), "white", 12)
    g.lathe([(8.6 * math.sin(t), 64 - 8.6 * math.cos(t)) for t in (math.pi * i / 12 for i in range(13))], (0, 0, 0), "white", 20)
    for i in range(3):
        a = math.radians(90 + i * 120)
        at = lambda r, z: (r * math.cos(a), r * math.sin(a), z)
        p.pipe([at(11, 41), at(17, 48), at(19.5, 58), at(17.5, 70), at(11, 80), at(6, 86)], 2.7, "steel", 7, 0.2)
        p.pipe([at(12.6, 41), at(19.6, 48), at(22.2, 58)], 1.2, "orange", 5, 0.5)
    ring(p, 20.6, (0, 0, 58), 1.1, "gun", 7, 30)
    # A tower of glazed insulators at either end, wired to the hall.
    for side in (-1, 1):
        x = side * 31
        p.lathe([(8.6, 6), (8.6, 12), (6.4, 15)], (x, 0, 0), "gun", 8, smooth=False)
        p.lathe([(3, 14), (2.6, 56)], (x, 0, 0), "dark", 10)
        for k in range(5):
            z, r = 19 + k * 8, 8.4 - k * 0.7
            p.lathe([(2.8, z - 1.8), (r, z - 0.7), (r - 0.2, z + 0.5), (2.8, z + 2)], (x, 0, 0), "glaze", 18, caps=False)
            if k < 4:
                g.lathe([(3, z + 2.8), (4.6, z + 3.4), (4.6, z + 4.6), (3, z + 5.2)], (x, 0, 0), "white", 14, caps=False)
        ring(p, 6.6, (x, 0, 57), 2, "steel", 8, 22)
        p.lathe([(3, 55), (4.6, 57), (3.4, 60), (0, 61)], (x, 0, 0), "steel", 12)
        for y in (-3, 3):
            p.pipe([(x, y, 57), (x - side * 5, y, 53.5), (side * 20.5, y * 1.6, 57)], 0.55, "dark", 5)
        # Transformers in the four corners, with fins and a pipe to the hall.
        for y in (-21, 21):
            p.box((14, 11, 13), (x, y, 12.5), "navy", bevel=0.5)
            for k in range(6):
                p.box((0.9, 13.4, 9.6), (x - 5.4 + k * 2.16, y, 12.2), "steel", bevel=0)
            p.box((10, 7, 1.6), (x, y, 19.6), "gun", bevel=0.3)
            for k in (-3, 3):
                p.lathe([(1.5, 20), (1.5, 21.6), (0.9, 22), (1.3, 23.4), (0.7, 24), (1, 25.6), (0, 26.4)], (x + k, y, 0), "glaze", 9)
            p.pipe([(x - side * 7, y, 11), (side * 19.5, y, 11), (side * 15, y * 0.8, 11)], 1.7, "brass", 8)
    # A lit bolt over each door: what this is, without a word.
    bolt = [(1.6, 7.4), (-4.6, -0.9), (-0.9, -0.9), (-2.4, -7.4), (4.6, 1.5), (0.8, 1.5)]
    for face in (-1, 1):
        p.box((17, 5, 20), (0, face * 24, 16), "dark", bevel=0.6)
        p.box((20, 6.4, 1.8), (0, face * 24, 26.8), "orange", bevel=0.3)
        for k in (-1, 1):
            p.box((1.6, 6, 20), (k * 9, face * 24, 16), "steel", bevel=0.2)
        # Turned to be read from outside on both sides.
        flat = [(-face * u, v) for u, v in bolt]
        g.loft([[(u, face * 26.4, 16.8 + v) for u, v in flat], [(u, face * 27.6, 16.8 + v) for u, v in flat]], "white")
    return [p, g]


def town_landmarks():
    """A cooling tower, 48 across and 100 high, and a radar dome, 40 across and 62 high."""
    p = Prop("CoolingTower")
    wide = lambda z: 24 * math.sqrt(1 + ((z - 70) / 62) ** 2) * 0.665
    shell = lambda z0, z1, n: [(wide(z0 + (z1 - z0) * i / n), z0 + (z1 - z0) * i / n) for i in range(n + 1)]
    p.lathe([(wide(0) + 0.6, 0), (wide(0) + 0.6, 1.4), (wide(0) - 3, 1.4)], (0, 0, 0), "concrete", 32, smooth=False)
    for i in range(18):  # It stands on slanting legs, and the air goes in between them.
        a, b = 2 * math.pi * i / 18, 2 * math.pi * (i + 1) / 18
        lo, hi = wide(0) - 0.6, wide(9) - 0.4
        for u, v in ((a, b), (b, a)):
            p.pipe([(lo * math.cos(u), lo * math.sin(u), 1), (hi * math.cos(v), hi * math.sin(v), 9.4)], 0.62, "concrete", 4)
    p.lathe([(wide(12) - 3, 1.4), (wide(12) - 3, 12)], (0, 0, 0), "dark", 24, smooth=False)
    p.lathe([(wide(9) - 1.4, 9), (wide(9) + 0.5, 9), (wide(11) + 0.5, 11.4)], (0, 0, 0), "concrete", 32, smooth=False, caps=False)
    p.lathe(shell(10, 78, 9), (0, 0, 0), "concrete", 32, caps=False)
    p.lathe(shell(78, 84, 1), (0, 0, 0), "enamel", 32, caps=False)
    p.lathe(shell(84, 90, 1), (0, 0, 0), "white", 32, caps=False)
    p.lathe(shell(90, 96, 1), (0, 0, 0), "enamel", 32, caps=False)
    top = wide(96)
    p.lathe([(top, 96), (top + 1.2, 96.6), (top + 1.2, 100), (top - 1, 100), (top - 1.6, 88), (top - 2, 84)], (0, 0, 0), "concrete", 32, smooth=False, caps=False)
    p.lathe([(top - 1.8, 86), (0, 86.4)], (0, 0, 0), "dark", 24, smooth=False, caps=False)
    for i in range(16):  # Ribs up the outside.
        a = 2 * math.pi * i / 16
        p.pipe([((wide(z) + 0.1) * math.cos(a), (wide(z) + 0.1) * math.sin(a), z) for z in (11, 32, 54, 77)], 0.42, "concrete", 4)
    for z in (34, 58):
        r = wide(z)
        p.lathe([(r, z - 0.7), (r + 0.7, z - 0.4), (r + 0.7, z + 0.4), (r, z + 0.7)], (0, 0, 0), "concrete", 32, smooth=False, caps=False)
    p.box((7, 5, 9), (0, wide(5) + 1.6, 4.5), "gun", bevel=0.3)
    p.box((3.4, 0.5, 6), (0, wide(5) + 4.2, 3), "orange", bevel=0)

    q, g = Prop("Radome"), Prop("Radome_Glow")
    q.lathe([(13, 0), (13, 3), (10.5, 5), (9, 20), (11, 25), (15, 27)], (0, 0, 0), "concrete", 12, smooth=False)
    q.lathe([(15, 26), (17.4, 26), (17.4, 27.6), (10, 27.6)], (0, 0, 0), "gun", 24, smooth=False)
    for i in range(12):
        a = 2 * math.pi * i / 12
        q.pipe([(16.9 * math.cos(a), 16.9 * math.sin(a), 27.4), (16.9 * math.cos(a), 16.9 * math.sin(a), 31)], 0.22, "hazard", 4)
        if i % 3 == 0:
            q.pipe([(9.4 * math.cos(a), 9.4 * math.sin(a), 16), (16 * math.cos(a), 16 * math.sin(a), 26)], 0.8, "steel", 5)
    ring(q, 16.9, (0, 0, 31), 0.24, "hazard", 4, 24)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=20)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, -13.4), plane_no=(0, 0, -1), clear_outer=True)
    bmesh.ops.inset_individual(bm, faces=bm.faces[:], thickness=0.34, depth=0.32)
    bm.transform(Matrix.Translation((0, 0, 41.4)))
    q.add(bm, "white")
    q.lathe([(15, 27.4), (15.4, 28), (15.4, 29.6), (14.6, 30.2)], (0, 0, 0), "navy", 24, smooth=False, caps=False)
    q.box((5, 3, 7), (0, 11.6, 3.5), "gun", bevel=0.25)
    for i in range(9):
        q.box((2, 0.3, 0.3), (0, 11.6 - i * 0.18, 8 + i * 2.1), "steel", bevel=0)
    g.lathe([(0, 61), (1, 61.4), (1, 62.6), (0, 63.2)], (0, 0, 0), "white", 8)
    return [p, q, g]


def deep_cores_two():
    """Lantern Bay's and Fort Fathom's own, 62 across and about 168 high like the others."""
    # A lantern hung from a great hook, over a round dock.
    p, g = Prop("LanternCore"), Prop("LanternCore_Glow")
    p.lathe([(31, 0), (31, 5), (28, 8), (28, 12)], (0, 0, 0), "navy", 20, smooth=False)
    p.lathe([(28.05, 8.6), (28.5, 9), (28.5, 11), (28.05, 11.4)], (0, 0, 0), "hazard", 20, smooth=False, caps=False)
    hook = [(0, -22, 8), (0, -24, 40), (0, -24, 84), (0, -22, 122), (0, -14, 148), (0, 0, 160), (0, 13, 156), (0, 18, 146)]
    p.pipe(hook, 6.4, "slate", 10, 0.42)
    for i, (x, y, z) in enumerate(hook[1:5]):
        p.lathe([(7.2 - i * 0.7, -2), (8.2 - i * 0.7, -1.4), (8.2 - i * 0.7, 1.4), (7.2 - i * 0.7, 2)], (x, y, z), "brass", 12, (-4 - i * 7 if i > 1 else 0, 0, 0), smooth=False, caps=False)
    for sx in (-1, 1):
        p.pipe([(sx * 20, -12, 8), (sx * 12, -20, 34), (sx * 4, -23, 62)], 2.6, "slate", 8, 0.6)
        p.pipe([(sx * 24, 10, 8), (sx * 24, 10, 26), (sx * 20, 6, 30)], 1.5, "brass", 7)
        g.lathe([(0, 27), (2.4, 28.4), (2.4, 32), (0, 33.6)], (sx * 20, 6, 0), "white", 10)
    # The lantern: a cage of ribs, a cap, a foot, and the light inside.
    p.lathe([(2, 152), (4, 148), (7, 144), (17, 134), (18.4, 131), (18.4, 129), (14, 128)], (0, 6, 0), "brass", 12, smooth=False)
    p.lathe([(14, 78), (18.4, 77), (18.4, 74), (12, 68), (5, 63), (0, 56)], (0, 6, 0), "brass", 12, smooth=False)
    for i in range(12):
        a = 2 * math.pi * i / 12
        p.pipe([(16.4 * math.cos(a), 6 + 16.4 * math.sin(a), 76), (21 * math.cos(a), 6 + 21 * math.sin(a), 92), (21 * math.cos(a), 6 + 21 * math.sin(a), 114), (16.4 * math.cos(a), 6 + 16.4 * math.sin(a), 130)], 0.95, "brass", 5)
    for z in (92, 114):
        ring(p, 21.2, (0, 6, z), 1.0, "brass", 5, 24)
    g.lathe([(12.6, 77), (17.4, 90), (18.4, 103), (17.4, 116), (12.6, 129)], (0, 6, 0), "white", 24)
    p.pipe([(0, 6, 57), (0, 6, 44), (0, 6, 34)], 1.4, "steel", 6)
    g.lathe([(0, 24), (4.4, 28), (4.4, 32), (0, 36)], (0, 6, 0), "white", 12)
    p.box((14, 9, 13), (0, -23, 14), "gun", bevel=0.5)
    g.box((8, 0.6, 2), (0, -18.4, 16), "white", bevel=0)

    # A pressure bell held down by six great clamps, with a ring of shield plates round its head.
    q, h = Prop("BastionCore"), Prop("BastionCore_Glow")
    sixth = math.pi / 6
    q.lathe([(31, 0), (31, 10), (27, 14), (27, 18), (20, 22)], (0, 0, 0), "gun", 12, smooth=False)
    q.lathe([(31.05, 3), (31.4, 3.4), (31.4, 6.4), (31.05, 6.8)], (0, 0, 0), "hazard", 12, smooth=False, caps=False)
    q.lathe([(18, 20), (16, 34), (14.4, 60), (14.4, 92), (17, 104), (22, 112), (22, 118)], (0, 0, 0), "navy", 24)
    for z in (36, 56, 76, 96):
        r = 15.2 if z > 40 else 16.4
        q.lathe([(r - 1, z - 2), (r + 1.2, z - 1.4), (r + 1.2, z + 1.4), (r - 1, z + 2)], (0, 0, 0), "steel", 24, smooth=False, caps=False)
    for z in (46, 66, 86):
        for i in range(6):  # Portholes.
            a = i * 2 * sixth
            q.lathe([(3.4, 0), (3.4, 1.4), (2.6, 1.8)], (13.6 * math.cos(a), 13.6 * math.sin(a), z), "brass", 12, (0, 90, math.degrees(a)), smooth=False)
            h.lathe([(2.5, 1.5), (1.8, 2.2), (0, 2.4)], (13.6 * math.cos(a), 13.6 * math.sin(a), z), "white", 12, (0, 90, math.degrees(a)))
    for i in range(6):
        a = i * 2 * sixth + sixth
        c, s = math.cos(a), math.sin(a)
        at = lambda r, w, d, z: [(r * c - k * s + m * c, r * s + k * c + m * s, z) for k, m in ((-w, -d), (w, -d), (w, d), (-w, d))]
        q.loft([at(27, 3.4, 3.4, 8), at(25, 3, 3, 40), at(19.5, 2.6, 2.6, 78), at(17.4, 2.4, 2.4, 100)], "steel", 0.4)
        # Shield plates standing out from the head like petals.
        q.loft([at(23, 7.4, 1.2, 108), at(29, 10, 1.3, 124), at(28.4, 8.6, 1.2, 142), at(23, 3.4, 1, 154)], "slate", 0.4)
        h.loft([at(24.6, 1, 0.9, 110), at(30.6, 1, 0.9, 124), at(29.8, 0.9, 0.9, 141), at(24.4, 0.6, 0.8, 152)], "white")
        q.pipe([(20 * c, 20 * s, 114), (26 * c, 26 * s, 126)], 1.4, "brass", 6)
    h.lathe([(17 * math.sin(t), 132 - 17 * math.cos(t)) for t in (math.pi * i / 14 for i in range(15))], (0, 0, 0), "white", 24)
    q.lathe([(9, 147), (11, 148), (10, 152), (4, 158), (3, 164), (0, 165)], (0, 0, 0), "gun", 12, smooth=False)
    h.lathe([(0, 163.6), (2, 164.6), (2, 166.6), (0, 168)], (0, 0, 0), "white", 10)
    return [p, g, q, h]


def screw():
    """A ship's screw lying flat, to be turned about its own middle like the rotors are."""
    p = Prop("SeaScrew")
    p.lathe([(0, -1.5), (0.7, -1.1), (0.95, 0), (0.8, 0.8), (0, 1.4)], (0, 0, 0), "brass", 12)
    for i in range(5):
        a = i * 2 * math.pi / 5
        m = Matrix.Rotation(a, 4, "Z")
        first = len(p.parts)
        p.hull([(0.6, -0.5, -0.4), (0.6, 0.5, 0.4), (2.6, -1.25, -0.75), (2.8, 1.2, 0.65), (3.9, -0.5, -0.4), (3.9, 0.7, 0.35), (2.6, -1.2, -0.6), (2.8, 1.2, 0.8)], "brass", 0.05)
        for ob in p.parts[first:]:
            ob.data.transform(m)
    return [p]


def duct(p, x, y, z, r, mat="gun", long=5.0):
    p.lathe([(r * 0.92, -long / 2), (r * 1.05, -long * 0.4), (r * 1.14, long * 0.1), (r * 1.08, long / 2), (r * 0.96, long * 0.52), (r * 0.95, 0), (r * 0.9, -long / 2)], (x, y, z), mat, 18, rot=(-90, 0, 0), caps=False)
    for i in range(3):
        a = i * math.pi / 3
        p.pipe([(x - r * math.cos(a), y - long * 0.34, z - r * math.sin(a)), (x + r * math.cos(a), y - long * 0.34, z + r * math.sin(a))], 0.2, mat, 5)


def sea_bus():
    """Stands where the helicopter would: a round yellow submersible, all window at the front."""
    p, g = Prop("SeaBus"), Prop("SeaBus_Glow")
    body(p, [(6.5, 3.4, 3.2, 5.4), (4.5, 4.2, 4.0, 5.5), (0, 4.5, 4.3, 5.6), (-5, 4.2, 3.9, 5.7), (-9, 2.9, 2.7, 5.9), (-12.5, 1.5, 1.5, 6.1)], ["yellow", "yellow", "white", "yellow", "yellow"], 20, 0.85)
    body(p, [(6.3, 3.5, 3.3, 5.4), (8.2, 3.1, 2.9, 5.4), (9.6, 2.1, 2.0, 5.4), (10.3, 0.7, 0.6, 5.4)], "glass", 20, 0.9)
    p.lathe([(3.6, -0.5), (4.1, -0.3), (4.1, 0.4), (3.5, 0.6)], (0, 6.5, 5.4), "steel", 20, rot=(-90, 0, 0), caps=False)
    for a in (0, 60, 120):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        p.pipe([(k * r * c, y, 5.4 + k * r * s) for k, y, r in ((-1, 6.6, 3.55), (-1, 8.3, 3.15), (-1, 9.7, 2.1), (0, 10.4, 0), (1, 9.7, 2.1), (1, 8.3, 3.15), (1, 6.6, 3.55))], 0.14, "steel", 5)
    p.lathe([(2.3, 9.2), (2.1, 11.4), (1.5, 12), (0, 12.1)], (0, -1, 0), "yellow", 16)
    p.lathe([(2.35, 10.6), (2.45, 10.7), (2.35, 11.1)], (0, -1, 0), "steel", 16, caps=False)
    p.pipe([(0, -1.8, 11.8), (0, -1.8, 14.4), (0, -0.9, 14.8)], 0.22, "gun", 6)
    for s in (-1, 1):
        for y in (2.4, -1.4, -5):
            p.lathe([(1.25, -0.2), (1.25, 0.35), (0.95, 0.5)], (s * 4.25, y, 6.6), "steel", 14, rot=(0, s * 78, 0))
            g.lathe([(0.92, 0.51), (0, 0.66)], (s * 4.25, y, 6.6), "white", 14, rot=(0, s * 78, 0))
        p.pipe([(s * 3.6, 5.6, 1.4), (s * 3.6, 4.6, 0.5), (s * 3.6, -5.4, 0.5), (s * 3.6, -6.4, 1.2)], 0.45, "gun", 8)
        for y in (3, -4):
            p.pipe([(s * 2.6, y, 2.4), (s * 3.6, y, 0.6)], 0.35, "gun", 7)
        # Side thrusters and tail planes.
        p.pipe([(s * 3.6, -5.2, 5.6), (s * 6.2, -5.8, 5.6)], 0.5, "gun", 8)
        duct(p, s * 7.4, -5.8, 5.6, 1.7, "gun", 3.4)
        p.hull([(s * x, y, z) for x, y in ((1.4, -9.6), (1.2, -13.2), (6.2, -12.2), (6.2, -14.2)) for z in (6.0, 6.4)], "hazard", 0.06)
        # Lamps on a bar over the window.
        p.lathe([(0.7, -0.8), (0.9, 0.2), (0.9, 0.5)], (s * 2.6, 6.8, 9.0), "gun", 12, rot=(-96, 0, 0))
        g.lathe([(0.82, 0.45), (0, 0.6)], (s * 2.6, 6.8, 9.0), "white", 12, rot=(-96, 0, 0))
        p.pipe([(s * 2.0, 8.4, 2.2), (s * 2.6, 11.0, 1.4), (s * 1.6, 13.0, 2.0)], 0.28, "steel", 6)
        p.pipe([(s * 1.6, 13.0, 2.0), (s * 0.8, 14.0, 2.0)], 0.2, "steel", 5)
        p.pipe([(s * 1.6, 13.0, 2.0), (s * 1.9, 14.2, 2.0)], 0.2, "steel", 5)
    p.pipe([(-2.6, 6.8, 9.0), (0, 6.6, 9.7), (2.6, 6.8, 9.0)], 0.25, "gun", 6)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.25, -9.5, 7.8), (0.25, -13.4, 7.2), (0.15, -12.6, 12.4), (0.15, -14.6, 12.4))], "red", 0.06)
    duct(p, 0, -14.6, 6.1, 3.7, "white", 4.0)
    return [p, g]


def sea_hawk():
    """The gunship of the deep: a flat hunter with torpedoes under its wings."""
    p, g = Prop("SeaHawk"), Prop("SeaHawk_Glow")
    body(p, [(12.5, 0.6, 0.4, 5.2), (10, 2.0, 1.3, 5.3), (5, 3.2, 2.2, 5.6), (-2, 3.4, 2.5, 5.8), (-8, 2.7, 2.1, 6.0), (-13, 1.6, 1.4, 6.2), (-16, 1.0, 1.0, 6.3)], ["red", "gun", "gun", "gun", "gun", "hazard"], 14, 0.72)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.9, 9.2, 6.4), (1.7, 4.4, 7.4), (1.0, 6.4, 8.5), (1.2, 3.4, 9.0), (1.7, 0.6, 8.0))], "glass", 0.16)
    p.pipe([(0, 9.3, 6.6), (0, 6.4, 8.7), (0, 3.2, 9.15), (0, 0.4, 8.6)], 0.16, "gun", 6)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.4, 1.5, 7.8), (1.2, -7.5, 7.8), (0.7, 0.2, 11.4), (0.6, -5.2, 11.4))], "blue", 0.18)
    p.pipe([(0, -3.6, 11.2), (0, -3.6, 13.4)], 0.2, "steel", 6)
    g.box((0.9, 0.2, 0.7), (0, 0.15, 10.4), "white", rot=(-14, 0, 0), bevel=0)
    for s in (-1, 1):
        # Swept wings with a turned-up tip.
        p.hull([(s * x, y, z) for x, y, z in ((2.6, 4.2, 5.2), (2.6, -6.0, 5.2), (2.6, 3.6, 6.3), (2.6, -5.6, 6.3), (10.6, -3.2, 4.9), (10.6, -7.4, 4.9), (10.6, -3.4, 5.3), (10.6, -7.2, 5.3))], "gun", 0.1)
        p.hull([(s * x, y, z) for x, y, z in ((10.4, -2.9, 4.8), (10.4, -7.8, 4.8), (10.9, -2.9, 4.8), (10.9, -7.8, 4.8), (11.6, -5.6, 8.0), (11.6, -8.8, 8.0), (11.9, -5.6, 8.0), (11.9, -8.8, 8.0))], "red", 0.05)
        p.hull([(s * x, y, z) for x, y, z in ((3.0, 3.9, 6.32), (3.0, 1.2, 6.4), (9.6, -2.9, 5.42), (9.6, -4.2, 5.45), (3.0, 3.7, 6.1), (9.6, -3.0, 5.2))], "blue", 0.03)
        for x, y in ((5.0, 0.6), (8.0, -1.4)):
            p.box((0.3, 2.4, 1.0), (s * x, y - 1.6, 4.6), "dark", bevel=0.04)
            p.lathe([(0, 4.2), (0.5, 3.9), (0.72, 3.0), (0.72, -2.8), (0.4, -4.2), (0, -4.3)], (s * x, y - 0.6, 3.7), "white", 12, rot=(-90, 0, 0))
            p.lathe([(0.74, 2.2), (0.74, 2.9)], (s * x, y - 0.6, 3.7), "red", 12, rot=(-90, 0, 0))
        # Water intakes, side lamps and the tail.
        p.box((1.2, 5.0, 1.8), (s * 3.3, 1.0, 5.6), "dark", rot=(0, s * 8, s * 5), bevel=0.3)
        g.box((0.2, 4.4, 0.24), (s * 3.7, -4.6, 6.7), "white", rot=(0, 0, s * 4), bevel=0)
        p.hull([(s * x, y, z) for x, y in ((0.8, -11.6), (0.8, -15.6), (5.4, -14.4), (5.4, -16.4)) for z in (6.1, 6.45)], "blue", 0.06)
        g.lathe([(0, -0.35), (0.35, 0), (0, 0.35)], (s * 11.75, -6.4, 8.1), "white", 8)
        # Three-toed skids.
        p.pipe([(s * 1.8, 3.5, 3.8), (s * 2.6, 3.8, 1.6), (s * 2.6, 3.8, 0.4)], 0.32, "steel", 7)
        p.box((1.4, 3.4, 0.5), (s * 2.6, 3.8, 0.25), "steel", bevel=0.1)
    p.pipe([(0, -9.5, 4.4), (0, -10.2, 1.4), (0, -10.4, 0.4)], 0.3, "steel", 7)
    p.box((1.4, 3.0, 0.5), (0, -10.4, 0.25), "steel", bevel=0.1)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.28, -10.5, 7.4), (0.28, -15.8, 7.0), (0.16, -14.6, 12.2), (0.16, -17.2, 12.2))], "red", 0.06)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.25, -11.5, 5.2), (0.25, -15.4, 5.4), (0.16, -14.2, 2.0), (0.16, -16.0, 2.0))], "gun", 0.06)
    duct(p, 0, -18.4, 6.3, 3.5, "gun", 3.6)
    # Chin gun and its eye.
    p.lathe([(1.1, 0.7), (1.2, 0), (0.7, -0.8), (0, -1)], (0, 7.6, 3.6), "dark", 12)
    for x in (-0.3, 0.3):
        p.pipe([(x, 7.6, 3.3), (x, 12.4, 3.1)], 0.18, "steel", 8)
    p.lathe([(0.75, -0.3), (0.85, 0.3), (0.7, 0.6)], (0, 11.9, 5.0), "dark", 12, rot=(-90, 0, 0))
    g.lathe([(0.66, 0.5), (0, 0.8)], (0, 11.9, 5.0), "white", 12, rot=(-90, 0, 0))
    return [p, g]


def sea_scout():
    """The drone of the deep: one big eye, a shell and four small ducts."""
    p, g = Prop("SeaScout"), Prop("SeaScout_Glow")
    body(p, [(3.0, 1.2, 1.2, 0), (2.4, 1.9, 1.8, 0), (0, 2.3, 2.1, 0), (-2.4, 1.8, 1.6, 0), (-4.0, 0.7, 0.7, 0)], ["white", "white", "orange", "white"], 18)
    p.lathe([(1.4, -0.4), (1.7, 0), (1.7, 0.5), (1.4, 0.8)], (0, 2.6, 0), "dark", 18, rot=(-90, 0, 0))
    g.lathe([(1.32, 0.7), (1.0, 1.15), (0, 1.5)], (0, 2.6, 0), "white", 18, rot=(-90, 0, 0))
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * 4.1, sy * 3.5
            p.pipe([(sx * 1.5, sy * 1.1, 0.4), (x - sx * 2.2, y - sy * 0.8, 0.6)], 0.4, "gun", 7)
            p.lathe([(2.6, 0.1), (2.85, 0.3), (2.85, 1.4), (2.6, 1.6), (2.5, 0.8)], (x, y, 0), "orange" if sy > 0 else "white", 18, caps=False)
            p.box((5.0, 0.34, 0.34), (x, y, 0.3), "gun", rot=(0, 0, 45 * sx * sy), bevel=0)
            g.lathe([(0, -0.2), (0.24, 0), (0, 0.2)], (x + sx * 2.1, y + sy * 2.1, 0.9), "white", 6)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.2, -1.4, 1.6), (0.2, -4.4, 0.4), (0.1, -4.0, 3.4), (0.1, -5.2, 3.4))], "orange", 0.05)
    p.pipe([(0, 0.6, 2.0), (0, 0.4, 3.8)], 0.08, "rubber", 5)
    g.lathe([(0, -0.22), (0.25, 0), (0, 0.24)], (0, 0.4, 3.9), "white", 8)
    return [p, g]


def sea_manta():
    """What the airstrike flies in with, down here: a great steel ray."""
    p, g = Prop("SeaManta"), Prop("SeaManta_Glow")
    body(p, [(19, 1.4, 0.8, 0), (15, 3.4, 2.0, 0.1), (7, 4.6, 3.0, 0.2), (-4, 4.0, 2.7, 0.2), (-13, 2.2, 1.6, 0.4), (-20, 0.9, 0.9, 0.5)], ["white", "slate", "slate", "slate", "hazard"], 16, 0.8)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.0, 16.4, 1.8), (2.0, 11, 2.6), (1.0, 12.8, 3.7), (1.2, 8.4, 3.8))], "glass", 0.15)
    p.box((3.4, 11, 0.6), (0, 0, -2.6), "gun", bevel=0.15)
    for s in (-1, 1):
        p.hull([(s * x, y, z) for x, y, z in ((3.6, 13, -0.5), (3.6, -11, -0.2), (4.0, 11, 1.6), (4.0, -10, 1.5), (17, 4.5, 0.6), (17, -8.0, 0.8), (17, 3.6, 1.8), (17, -7.4, 1.7))], "slate", 0.14)
        p.hull([(s * x, y, z) for x, y, z in ((17, 4.5, 0.6), (17, -8.0, 0.8), (17, 3.6, 1.8), (17, -7.4, 1.7), (30, -7.5, 4.4), (30, -11, 4.5), (30, -7.8, 4.7), (30, -10.8, 4.8))], "slate", 0.1)
        p.hull([(s * x, y, z) for x, y, z in ((24.5, -2.4, 3.0), (24.5, -9.7, 3.1), (24.5, -2.8, 3.55), (24.5, -9.4, 3.5), (30.3, -7.4, 4.35), (30.3, -11.1, 4.45), (30.3, -7.7, 4.85), (30.3, -10.9, 4.9))], "hazard", 0.05)
        p.hull([(s * x, y, z) for x, y, z in ((1.0, 17.6, 0.4), (2.4, 17.2, 0.4), (1.2, 17.6, -0.4), (2.4, 17.0, -0.4), (2.6, 23.4, -0.4), (3.6, 22.8, -0.4), (2.8, 23.0, -0.9))], "slate", 0.08)
        duct(p, s * 9.5, -9.4, 1.0, 2.5, "gun", 6)
        g.lathe([(2.1, -3.0), (1.3, -4.6), (0, -6.4)], (s * 9.5, -9.4, 1.0), "white", 14, rot=(-90, 0, 0))
        g.lathe([(0, -0.4), (0.45, 0), (0, 0.4)], (s * 30.3, -9.2, 4.7), "white", 8)
        g.box((5, 0.3, 0.3), (s * 9, 8.5, 1.4), "white", rot=(0, s * -2, s * -30), bevel=0)
    p.pipe([(0, -19, 0.5), (0, -26, 0.9), (0, -33, 0.5)], 0.6, "gun", 8, 0.3)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.3, -11, 1.8), (0.3, -19, 1.2), (0.2, -16.5, 6.8), (0.2, -20.4, 6.8))], "red", 0.06)
    return [p, g]


def game(x, y, z):
    """A place written as the game has it: up is y, and the back is +z."""
    return (x, -z, y)


def webbed(p, g, pivot, ribs, thick, web="fin"):
    """A fin: skin between ribs that all start from one place, and light along each rib."""
    pivot = Vector(pivot)
    tips = [Vector(t) for t in ribs]
    for a, b in zip(tips, tips[1:]):
        across = (a - pivot).cross(b - pivot).normalized() * thick / 2
        dip = pivot + ((a + b) / 2 - pivot) * 0.72
        points = [pivot + (a - pivot) * 0.12, pivot + (b - pivot) * 0.12, pivot + (a - pivot) * 0.9, pivot + (b - pivot) * 0.9]
        # Two halves, so that the edge can be hollow.
        for q in ((points[0], points[1], points[2], dip), (points[0], points[1], points[3], dip)):
            p.hull([v + across * k for v in q for k in (-1, 1)], web, 0)
    for t in tips:
        way = t - pivot
        bow = Vector((0, 0, 1)) * way.length * 0.05
        p.pipe([pivot, pivot + way * 0.35 + bow, pivot + way * 0.7 + bow, t], way.length * 0.042, "bone", 6, tip=0.12)
        g.pipe([pivot + way * 0.3 + bow * 1.9, pivot + way * 0.55 + bow * 2.1, pivot + way * 0.8 + bow * 1.6, t + way * 0.08], way.length * 0.024, "white", 5, tip=0.3)


def forms():
    """What a kaiju turns into, one shape on top of the last at each evolution. They are written
    where they sit on the limb, both sides at once, and leave the weak spots in the open."""
    rng = random.Random(21)
    made = []

    def pair(name):
        made.extend((Prop(name), Prop(f"{name}_Glow")))
        return made[-2], made[-1]

    # Brontide, on its head: antlers that catch lightning.
    p, g = pair("BrontideFormA")
    for s in (-1, 1):
        beam = [(3.0, 2.6, 0.2), (6.0, 5.8, 2.8), (9.8, 9.0, 4.0), (12.0, 12.8, 3.2), (11.8, 16.8, 1.0)]
        p.pipe([game(s * x, y, z) for x, y, z in beam], 1.25, "bone", 8, tip=0.3)
        for at, tip in (((6.0, 5.8, 2.8), (5.0, 11.0, 3.4)), ((9.8, 9.0, 4.0), (15.2, 10.4, 5.8)), ((12.0, 12.8, 3.2), (16.4, 15.6, 2.8)), ((10.9, 10.9, 3.6), (8.0, 14.8, 3.0))):
            mid = [(a + b) / 2 for a, b in zip(at, tip)]
            mid[0] += 0.8
            p.pipe([game(s * x, y, z) for x, y, z in (at, mid, tip)], 0.72, "bone", 7, tip=0.35)
            up = Vector(tip) - Vector(at)
            end = Vector(tip) + up * 0.42
            shard(g, game(s * tip[0], tip[1] - 0.4, tip[2]), game(s * end.x, end.y, end.z), 1.6, "white", rng, 5)
        shard(g, game(s * 11.85, 16.0, 1.3), game(s * 11.0, 20.6, -1.0), 1.9, "white", rng, 5)
        for x, y, z in ((4.5, 4.2, 1.5), (7.9, 7.4, 3.4), (10.9, 10.9, 3.6)):
            g.lathe([(0.9, -0.3), (1.45, -0.2), (1.45, 0.2), (0.9, 0.3)], game(s * x, y, z), "white", 10, rot=(0, s * 42, 0))
    # On its back: a crown of bolts turned to crystal, standing out of the cloud.
    p, g = pair("BrontideFormB")
    for i, turn in enumerate((-86, -58, -30, 0, 30, 58, 86)):
        a = math.radians(turn)
        way = Vector((math.sin(a), math.cos(a) * 0.95 + 0.12, 0.42 + 0.1 * math.cos(a))).normalized()
        foot = Vector((math.sin(a) * 6.6, 7.4 + math.cos(a) * 3.4, 5.0))
        tall = 12.5 if i % 2 else 9.5
        tall += 3.0 * math.cos(a)
        shard(p, game(*(foot - way * 2)), game(*(foot + way * tall * 0.52)), 4.0, "basalt", rng, 6)
        side = Vector((way.y, -way.x, 0)).normalized()
        for d, k in ((0.9, 1.0), (-1.0, 0.72)):
            shard(g, game(*(foot + side * d)), game(*(foot + way * tall * k + side * d * 2.4)), 2.5 * k, "white", rng, 5)
    # And wings of lightning, on struts of horn.
    p, g = pair("BrontideFormC")
    for s in (-1, 1):
        root = Vector((s * 4.6, 5.6, 6.6))
        for reach, rise, back, size in ((19, 17, 6, 1.4), (24, 8, 8, 1.55), (20, -2, 9, 1.3), (14, -8, 8, 1.0)):
            end = root + Vector((s * reach, rise, back))
            way = end - root
            aside = Vector((-way.y, way.x, 0)).normalized() * s
            points = []
            for k in range(7):
                t = k / 6
                points.append(game(*(root + way * t + aside * (0 if k in (0, 6) else (2.3 if k % 2 else -2.0) * (1.15 - t * 0.7)))))
            g.pipe(points, size, "white", 4, tip=0.08)
            p.pipe([game(*(root + Vector((0, 0, -0.4)))), game(*(root + way * 0.2 + Vector((0, 1.4, -0.6)))), game(*(root + way * 0.46 + Vector((0, 0.8, -0.4))))], size * 1.05, "bone", 7, tip=0.15)
        p.lathe([(0, -2.2), (2.2, -1.6), (2.8, 0), (2.2, 1.6), (0, 2.2)], game(*root), "basalt", 9)

    # Tecton, on its shoulders: horns of rock with fire at the root.
    p, g = pair("TectonFormA")
    for s in (-1, 1):
        for at, tip, wide in (((8.8, 7.0, -1.6), (15.6, 19.0, -5.4), 6.0), ((11.6, 4.6, 1.2), (22.4, 12.4, 1.0), 5.4), ((8.4, 7.0, 3.4), (14.4, 16.4, 7.6), 4.8), ((12.0, 1.8, -2.6), (20.6, 4.6, -6.4), 4.0)):
            shard(p, game(s * at[0], at[1], at[2]), game(s * tip[0], tip[1], tip[2]), wide, "basalt", rng, 6)
            way = Vector(tip) - Vector(at)
            for t, k in ((0.3, 0.55), (0.48, 0.5), (0.64, 0.4)):
                c = Vector(at) + way * t
                spin = way.normalized()
                u = spin.cross(Vector((0, 0, 1))).normalized() * wide * k
                w = spin.cross(u).normalized() * wide * k
                ring = [c + (u * math.cos(a) + w * math.sin(a)) + spin * rng.uniform(-0.4, 0.4) for a in [j * math.pi / 3 for j in range(7)]]
                g.pipe([game(s * v.x, v.y, v.z) for v in ring], 0.3, "white", 4)
    # On its back: a volcano, alight.
    p, g = pair("TectonFormB")
    rings = []
    turns = [j * math.tau / 16 for j in range(16)]
    for r0, h in ((12.6, 5.0), (11.4, 8.6), (9.2, 11.6), (7.6, 14.6), (6.0, 17.6), (5.3, 19.6), (4.0, 19.2), (3.2, 17.0)):
        ring = []
        for j, a in enumerate(turns):
            # Folded like cooled lava, and lifted clear of the vent in its back.
            out_ = r0 * (1 + (0.09 if j % 2 else -0.09) * (1 if h < 19 else 0.4)) * rng.uniform(0.96, 1.05)
            foot = max(h, 8.6) if math.sin(a) > 0.55 else h
            ring.append(game(math.cos(a) * out_, foot + rng.uniform(-0.5, 0.5), 2.4 + math.sin(a) * out_ * 0.82))
        rings.append(ring)
    p.loft(rings, "basalt", 0.0, caps=(True, True))
    g.lathe([(0, 17.6), (4.6, 17.6), (3.6, 19.0), (1.6, 20.6), (0, 21.2)], game(0, 0, 2.4), "white", 11)
    for i, a in enumerate((0.5, 1.15, 1.95, 2.7, 3.6, 4.4, 5.4)):
        points = []
        for r0, h in ((4.6, 19.8), (6.2, 17.6), (7.9, 14.6), (9.6, 11.6), (11.8, 8.4))[: 3 + (i * 2) % 3]:
            a += rng.uniform(-0.14, 0.14)
            points.append(game(math.cos(a) * r0 * 1.04, h, 2.4 + math.sin(a) * r0 * 0.88))
        g.pipe(points, 1.0, "white", 5, tip=0.35)
    for i in range(9):
        a = i * math.tau / 9 + 0.2
        if abs(math.sin(a) - 1) < 0.25:
            continue  # The vent in its back stays in the open.
        shard(p, game(math.cos(a) * 9.4, 8.0, 2.6 + math.sin(a) * 8.0), game(math.cos(a) * 15.5, 13 + 3 * (i % 2), 2.6 + math.sin(a) * 13.2), 3.6, "obsidian", rng, 5)
    # Blades of black glass, edged with fire, all the way round.
    p, g = pair("TectonFormC")
    for turn, tall, low in ((-108, 14, 2.0), (-78, 19, 4.6), (-46, 22, 7.0), (46, 22, 7.0), (78, 19, 4.6), (108, 14, 2.0)):
        a = math.radians(turn)
        way = Vector((math.sin(a), 0.34 + math.cos(a) * 0.9, 0.5)).normalized()
        foot = Vector((math.sin(a) * 9.5, low + 1.5, 5.6))
        flat = way.cross(Vector((0, 0, 1))).normalized()
        thick = way.cross(flat).normalized()
        edge = [(0, -2.4), (0, 2.4), (0.34, 3.4), (0.3, -3.0), (0.72, 2.0), (0.66, -2.2), (1, 0.4)]
        p.hull([game(*(foot + way * tall * t + flat * w + thick * k * (1 - t) * 1.1)) for t, w in edge for k in (-1, 1)], "obsidian", 0.0)
        for rim in ([(0.05, 2.7), (0.34, 3.7), (0.72, 2.3), (1.03, 0.4)], [(0.05, -2.7), (0.3, -3.3), (0.66, -2.5), (1.03, 0.4)]):
            g.pipe([game(*(foot + way * tall * t + flat * w)) for t, w in rim], 0.55, "white", 5, tip=0.4)

    # Maelgrim, along its back: a sail.
    p, g = pair("MaelgrimFormA")
    webbed(p, g, game(0, 6.6, 3.4), [game(0, 6.6 + math.sin(math.radians(a)) * r, 3.4 + math.cos(math.radians(a)) * r) for a, r in ((36, 11.5), (54, 14), (72, 16), (92, 16), (112, 14), (130, 11))], 0.5)
    # Four long stalks, each with a lamp on the end.
    p, g = pair("MaelgrimFormB")
    for s in (-1, 1):
        for path, size, lamp in (([(5.0, 7.4, 4.4), (9.6, 15.0, 7.6), (14.6, 21.4, 4.6), (17.6, 20.8, -3.0), (17.2, 16.6, -7.4)], 1.35, 2.7), ([(6.6, 4.4, 5.4), (13.6, 8.0, 9.4), (20.4, 11.8, 7.4), (24.0, 9.6, 1.0), (23.4, 5.8, -3.0)], 1.15, 2.2)):
            fine = []
            for k in range(len(path) - 1):
                a, b = Vector(path[k]), Vector(path[k + 1])
                before, after = Vector(path[max(k - 1, 0)]), Vector(path[min(k + 2, len(path) - 1)])
                for j in range(3):
                    t = j / 3
                    fine.append(0.5 * ((2 * a) + (b - before) * t + (2 * before - 5 * a + 4 * b - after) * t * t + (3 * a - before - 3 * b + after) * t ** 3))
            fine.append(Vector(path[-1]))
            p.pipe([game(s * v.x, v.y, v.z) for v in fine], size, "stalk", 8, tip=0.4)
            end = fine[-1]
            g.lathe([(0, -lamp), (lamp * 0.72, -lamp * 0.72), (lamp, 0), (lamp * 0.72, lamp * 0.72), (0, lamp)], game(s * end.x, end.y - lamp * 0.8, end.z), "white", 12)
            for t in range(4):
                b = t * math.pi / 2 + 0.4
                rim = Vector((math.cos(b), 0, math.sin(b)))
                c = Vector((s * end.x, end.y - lamp * 0.8, end.z))
                p.pipe([game(*(c + Vector((0, lamp * 1.05, 0)))), game(*(c + rim * lamp * 1.0 + Vector((0, lamp * 0.5, 0)))), game(*(c + rim * lamp * 1.06 - Vector((0, lamp * 0.5, 0))))], 0.36, "bone", 5, tip=0.2)
            for k in range(3, len(fine) - 2, 2):
                g.lathe([(0, -0.5), (size * 0.9, 0), (0, 0.5)], game(s * fine[k].x, fine[k].y + size * 0.65, fine[k].z), "white", 8)
    # Wings like a ray's.
    p, g = pair("MaelgrimFormC")
    for s in (-1, 1):
        webbed(p, g, game(s * 5.4, 4.6, 6.4), [game(s * (5.4 + math.cos(math.radians(a)) * r), 4.6 + math.sin(math.radians(a)) * r, 6.4 + back) for a, r, back in ((66, 22, 4), (45, 26, 6), (24, 27, 8), (3, 24, 9), (-18, 18, 9), (-38, 13, 8))], 0.6)
    return made


def blob(p, at, r, mat, rng, flat=0.86, rough=0.06, detail=2):
    """A lumpy ball: cloud, leaves or moss."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=r)
    for v in bm.verts:
        v.co *= rng.uniform(1 - rough, 1 + rough)
        v.co.z *= flat
    bm.transform(Matrix.Translation(at))
    p.add(bm, mat, smooth=True)


def pair(name):
    return Prop(name), Prop(name + "_Glow")


def eyes(p, g, x, y, z, r, turn=25, mat="ink"):
    """A lit eye in a dark socket on either side of a face."""
    for s in (-1, 1):
        n = Vector((s * math.sin(math.radians(turn)), math.cos(math.radians(turn)), 0.15)).normalized()
        c = Vector((s * x, y, z))
        rot = [math.degrees(a) for a in n.to_track_quat("Z", "Y").to_euler()]
        p.lathe([(r * 1.35, -r * 0.5), (r * 1.3, r * 0.2), (0, r * 0.25)], tuple(c), mat, 10, rot=rot)
        g.lathe([(r, r * 0.15), (r * 0.8, r * 0.5), (0, r * 0.7)], tuple(c), "white", 10, rot=rot)


def zapling():
    """Brontide's: a storm calf. Too much head, a ruff of cloud, and a spark for a tail. 7 high. Legs hang from the hip."""
    rng = random.Random(8)
    p, g = pair("Zapling")
    body(p, [(-2.9, 0.4, 0.5, 3.3), (-2.4, 1.15, 1.25, 3.2), (-1.0, 1.5, 1.5, 3.1), (0.6, 1.65, 1.6, 3.3), (1.7, 1.2, 1.3, 3.8)], "hide", 12)
    body(p, [(-2.2, 0.8, 0.7, 2.45), (-0.6, 1.15, 0.95, 2.2), (1.0, 1.15, 1.0, 2.4)], "skin", 10)
    for i in range(12):  # The ruff.
        a = 2 * math.pi * i / 12
        blob(p, (1.65 * math.cos(a), 1.25 + rng.uniform(-0.25, 0.2), 3.75 + 1.6 * math.sin(a)), rng.uniform(0.62, 0.85), "cloud", rng)
    for y, r in ((0.2, 0.8), (-0.8, 0.62), (-1.7, 0.45)):
        blob(p, (0, y, 4.75 - (0.3 - y) * 0.25), r, "cloud", rng)
    # Head: broad brow, blunt muzzle, mouth open in a yell.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.25, 1.9, 5.3), (1.35, 1.9, 4.1), (1.15, 3.0, 5.4), (1.15, 3.1, 4.2), (0.72, 4.35, 4.75), (0.75, 4.4, 4.1))], "hide", 0.2)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.95, 2.1, 3.9), (0.85, 2.2, 3.3), (0.62, 4.0, 3.55), (0.55, 3.95, 3.15))], "skin", 0.14)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.3, 2.7, 5.5), (1.3, 3.3, 5.3), (0.2, 3.75, 5.3), (0.25, 2.7, 5.8), (1.25, 3.2, 5.05))], "skin", 0.09)
    g.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.7, 2.4, 3.95), (0.5, 4.0, 3.98), (0.7, 2.4, 4.1), (0.5, 4.0, 4.12))], "white")
    eyes(p, g, 1.0, 3.35, 4.85, 0.3, 38)
    for s in (-1, 1):
        p.pipe([(s * 0.95, 2.4, 5.4), (s * 1.75, 2.4, 5.9), (s * 2.1, 2.9, 6.6), (s * 1.85, 3.5, 7.2)], 0.38, "bone", 8, tip=0.1)
        for y in (3.4, 3.85):
            p.lathe([(0.13, 0), (0, -0.42)], (s * (0.95 - (y - 3) * 0.25), y, 4.15), "bone", 5)
        p.lathe([(0.13, 0), (0, 0.5)], (s * 0.5, 3.85, 3.5), "bone", 5)
        p.hull([(s * 1.2, 2.1, 4.9), (s * 1.25, 2.4, 4.6), (s * 2.3, 1.7, 4.7), (s * 1.3, 2.0, 4.5)], "skin", 0.03)
    g.pipe([(0, -2.8, 3.5), (0.35, -3.5, 4.2), (-0.3, -3.8, 4.7), (0.2, -4.6, 5.7)], 0.2, "white", 4, tip=0.25)
    for s in (-1, 1):  # Charge along the flanks.
        g.pipe([(s * 1.62, 0.6, 3.9), (s * 1.74, -0.1, 3.2), (s * 1.62, -0.6, 3.7), (s * 1.5, -1.5, 3.1)], 0.09, "white", 4)
    leg = Prop("ZaplingLeg")
    leg.lathe([(0.2, -0.5), (0.62, -0.2), (0.7, 0.35), (0.3, 0.7), (0, 0.75)], (0, 0, -0.2), "hide", 10)
    leg.pipe([(0, 0, -0.3), (0, 0.28, -1.1), (0, -0.05, -1.9)], 0.52, "hide", 8, tip=0.8)
    leg.lathe([(0.6, -2.6), (0.62, -2.35), (0.42, -1.8), (0, -1.75)], (0, 0.12, 0), "bone", 10)
    # Grown up: a crown of horn, spines down the back, and bolts standing off its shoulders.
    e, eg = pair("ZaplingElder")
    for s in (-1, 1):
        e.pipe([(s * 1.15, 2.2, 5.2), (s * 2.7, 1.9, 5.5), (s * 3.3, 2.8, 6.5), (s * 2.9, 4.0, 7.7)], 0.46, "bone", 8, tip=0.08)
        e.pipe([(s * 0.8, 2.0, 5.6), (s * 1.2, 1.2, 6.8), (s * 1.0, 0.7, 8.2)], 0.32, "bone", 7, tip=0.1)
        for y, z, k in ((0.6, 4.6, 1.0), (-0.5, 4.4, 0.8), (-1.5, 4.1, 0.65)):
            e.pipe([(s * 0.9, y, z - 0.3), (s * 1.6 * k, y - 0.5, z + 0.8 * k), (s * 1.9 * k, y - 1.2, z + 1.7 * k)], 0.26 * k, "obsidian", 6, tip=0.1)
        eg.pipe([(s * 1.6, 1.0, 4.8), (s * 2.5, 0.5, 5.6), (s * 2.1, 0.0, 6.2), (s * 3.2, -0.8, 7.2)], 0.15, "white", 4, tip=0.2)
    eg.pipe([(0, 1.5, 5.9), (0.3, 1.0, 6.8), (-0.3, 0.7, 7.4), (0.1, 0.1, 8.8)], 0.17, "white", 4, tip=0.2)
    return [p, g, leg, e, eg]


def cragling():
    """Tecton's: a boulder that grew arms. 9.5 high, knuckles nearly on the ground. Arms and legs hang from the joint."""
    rng = random.Random(17)
    p, g = pair("Cragling")
    boulder(p, (0, -0.5, 5.3), 2.75, "basalt", rng, 0.92)
    boulder(p, (0, -0.1, 3.6), 1.9, "stone", rng, 0.8)
    for x, y, z, r in ((-1.9, -0.8, 6.9, 1.45), (1.9, -0.8, 6.8, 1.5), (0, -1.8, 7.4, 1.5), (0.4, -2.5, 5.6, 1.5), (-0.9, -2.3, 4.6, 1.2)):
        boulder(p, (x, y, z), r, "stone" if x else "sandstone", rng, 0.85)
    for x, y, z, r in ((-1.4, -1.3, 8.2, 0.75), (0.9, -1.8, 8.6, 0.8), (1.8, -1.0, 7.9, 0.6)):
        blob(p, (x, y, z), r, "leaf", rng, 0.55, 0.14, 1)
    # The face sits low between the shoulders: a slab of a brow and a heavy jaw.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.5, 1.3, 7.3), (1.45, 1.3, 6.1), (1.35, 2.7, 7.0), (1.3, 2.75, 6.2), (0.5, 3.1, 6.9))], "sandstone", 0.16)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.35, 1.2, 5.0), (1.25, 1.3, 4.1), (1.2, 2.9, 5.05), (0.95, 2.8, 4.2))], "stone", 0.18)
    g.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.15, 1.5, 5.1), (1.05, 2.55, 5.1), (1.15, 1.5, 6.1), (1.05, 2.5, 6.1))], "white")
    for s in (-1, 1):
        g.box((0.75, 0.2, 0.32), (s * 0.68, 2.98, 6.42), "white", rot=(0, s * -14, 0), bevel=0)
        for x in (0.35, 0.95):
            p.hull([(s * x - 0.2, 2.45, 5.0), (s * x + 0.2, 2.45, 5.0), (s * x + 0.2, 2.8, 5.0), (s * x - 0.2, 2.8, 5.0), (s * x, 2.6, 5.65)], "bone", 0.02)
    for a, b in (((-1.6, 1.4, 4.2), (-0.7, 2.05, 3.4)), ((1.7, 1.2, 4.0), (0.6, 2.0, 3.1)), ((0, 2.1, 3.9), (0.1, 1.9, 2.7))):
        c = (Vector(a) + Vector(b)) / 2 + Vector((0.25, 0.1, 0.15))
        g.pipe([a, tuple(c), b], 0.17, "white", 4, tip=0.4)
    arm, ag = pair("CraglingArm")
    boulder(arm, (0, 0, 0), 1.25, "stone", rng, 0.9)
    boulder(arm, (0, 0.2, -1.9), 1.0, "basalt", rng, 1.1)
    boulder(arm, (0, 0.6, -4.3), 1.65, "stone", rng, 0.95)
    for x in (-0.8, 0, 0.8):
        boulder(arm, (x, 1.75, -4.6), 0.62, "sandstone", rng, 0.9)
    ag.lathe([(0.85, -3.05), (0.98, -2.9), (0.85, -2.75)], (0, 0.35, 0), "white", 10, caps=False)
    ag.lathe([(0.7, -1.1), (0.95, -0.95), (0.7, -0.8)], (0, 0.1, 0), "white", 10, caps=False)
    leg = Prop("CraglingLeg")
    boulder(leg, (0, 0, -0.3), 1.05, "basalt", rng, 0.95)
    boulder(leg, (0, 0.25, -2.0), 1.2, "stone", rng, 0.75)
    # Grown up: a shell of slabs, and crystal that has burst out through it.
    e, eg = pair("CraglingElder")
    for x, y, z, r in ((-2.9, -0.8, 7.7, 1.9), (2.9, -0.8, 7.7, 1.9), (0, -2.9, 7.6, 2.1), (-1.5, -3.2, 5.6, 1.7), (1.5, -3.2, 5.4, 1.7)):
        boulder(e, (x, y, z), r, "obsidian", rng, 0.7)
    for tip, at, w in (((-4.4, -1.6, 11.6), (-2.8, -0.9, 8.4), 0.75), ((4.5, -1.5, 11.2), (2.8, -0.9, 8.4), 0.75), ((0.4, -4.0, 12.6), (0, -2.8, 8.6), 0.95), ((-2.4, -3.8, 10.4), (-1.3, -2.8, 8.0), 0.6), ((2.4, -4.0, 10.0), (1.4, -2.8, 7.8), 0.6), ((0, -6.2, 8.6), (0, -3.8, 6.8), 0.65)):
        shard(eg, at, tip, w, "white", rng)
    e.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.8, 1.6, 7.2), (1.7, 3.0, 7.1), (0.4, 3.6, 7.0), (1.5, 1.4, 8.2), (0.5, 2.9, 8.0))], "obsidian", 0.14)
    return [p, g, arm, ag, leg, e, eg]


def snapling():
    """Maelgrim's: a round, toothy thing from the bottom of the sea, up on crab legs, with a light on a stalk. 8.5 high."""
    p, g = pair("Snapling")
    shell = [(0, -3.0), (1.6, -2.6), (2.6, -1.3), (2.85, 0.2), (2.6, 1.6)]
    body(p, [(-2.9, 0.5, 0.5, 4.6), (-2.3, 1.7, 1.45, 4.6), (-0.8, 2.55, 2.15, 4.7), (0.8, 2.75, 2.3, 4.8), (2.0, 2.45, 2.0, 4.9)], "coralA", 14)
    body(p, [(-1.6, 1.4, 1.1, 3.6), (0.2, 2.1, 1.5, 3.6), (1.9, 1.9, 1.3, 3.8)], "fin", 12)
    # Jaws: a wide mouth, open, lit from inside.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((2.35, 1.7, 5.4), (2.2, 1.7, 6.5), (1.7, 3.2, 5.6), (1.4, 3.1, 6.3), (0.5, 3.6, 5.8))], "coralA", 0.2)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((2.3, 1.6, 3.9), (1.9, 1.6, 2.9), (1.75, 3.6, 3.7), (1.2, 3.5, 3.0), (0.5, 4.1, 3.6))], "fin", 0.2)
    g.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.9, 1.5, 4.0), (1.9, 1.5, 5.4), (1.4, 2.4, 4.0), (1.4, 2.4, 5.4))], "white")
    for i in range(7):
        a = -1 + i / 3
        x, y = a * 1.75, 3.9 - 1.5 * a * a
        p.lathe([(0.2, 0), (0, 0.95 - 0.2 * abs(a))], (x, y - 0.25, 3.7), "bone", 5)
        if i < 6:
            b = a + 1 / 6
            p.lathe([(0.2, 0), (0, -0.85)], (b * 1.65, 3.35 - 1.3 * b * b, 5.65), "bone", 5)
    eyes(p, g, 1.55, 2.6, 6.55, 0.42, 30)
    for s in (-1, 1):
        fin(p, [(s * 2.4, 0.4, 5.6), (s * 3.9, -0.6, 6.6), (s * 4.2, -1.8, 5.8), (s * 3.6, -1.6, 4.8), (s * 2.4, -0.8, 4.6)], "fin", 0.14, 2)
    fin(p, [(0, 1.4, 6.9), (0, 0.5, 8.3), (0, -0.6, 7.6), (0, -1.6, 7.6), (0, -2.2, 6.2), (0, 0, 6.6)], "fin", 0.13)
    fin(p, [(0, -2.6, 5.0), (0, -4.6, 6.4), (0, -4.1, 4.7), (0, -4.6, 3.3), (0, -2.6, 4.2)], "fin", 0.13)
    p.pipe([(0, 1.7, 6.8), (0, 2.2, 8.0), (0, 3.4, 8.6), (0, 4.4, 8.1)], 0.16, "stalk", 6, tip=0.6)
    g.lathe([(0.52 * math.sin(t), 7.75 - 0.52 * math.cos(t)) for t in (math.pi * i / 8 for i in range(9))], (0, 4.5, 0), "white", 10)
    leg = Prop("SnaplingLeg")  # Out along +x; turned round for the other side.
    leg.pipe([(0, 0, 0), (1.5, 0, 1.2), (2.4, 0, 0.6)], 0.42, "coralA", 7, tip=0.8)
    leg.pipe([(2.3, 0, 0.75), (3.0, 0, -1.4), (3.3, 0, -3.5)], 0.36, "coralA", 6, tip=0.12)
    claw, cg = pair("SnaplingClaw")
    claw.pipe([(0, 0, 0), (0.3, 1.0, -0.4), (0, 2.0, 0)], 0.42, "coralA", 7)
    body(claw, [(1.8, 0.5, 0.5, 0), (2.6, 1.05, 0.9, 0.1), (3.5, 1.0, 0.8, 0.1), (3.9, 0.7, 0.6, 0.1)], "coralA", 10)
    for s in (-1, 1):
        claw.pipe([(s * 0.55, 3.6, 0.1), (s * 0.95, 4.5, 0.1), (s * 0.25, 5.6, 0.1)], 0.42, "coralA" if s < 0 else "fin", 7, tip=0.1)
    cg.lathe([(0.3, 0.8), (0.24, 1.02), (0, 1.08)], (0, 2.9, 0), "white", 8)
    # Grown up: a spiked shell, long jaw-spines and three lures.
    e, eg = pair("SnaplingElder")
    body(e, [(-3.2, 0.8, 0.7, 5.4), (-2.3, 2.1, 1.7, 5.5), (-0.6, 3.0, 2.3, 5.6), (1.0, 3.0, 2.2, 5.7), (1.7, 2.6, 1.9, 5.8)], "obsidian", 12)
    for x, y, z, up in ((0, 0.8, 7.7, 2.6), (0, -1.0, 7.6, 2.3), (0, -2.5, 6.7, 1.8), (1.8, 0.3, 7.0, 2.0), (-1.8, 0.3, 7.0, 2.0), (1.6, -1.6, 6.6, 1.7), (-1.6, -1.6, 6.6, 1.7)):
        way = Vector((x * 0.55, -0.7, 1)).normalized() * up
        e.pipe([(x, y, z - 0.3), tuple(Vector((x, y, z)) + way * 0.6), tuple(Vector((x, y, z)) + way + Vector((0, -0.4, 0)))], 0.42, "bone", 6, tip=0.08)
    for s in (-1, 1):
        e.pipe([(s * 2.0, 1.9, 3.0), (s * 3.2, 3.0, 2.4), (s * 3.0, 4.6, 3.2)], 0.36, "bone", 7, tip=0.08)
        e.pipe([(s * 0.8, 1.5, 7.3), (s * 1.8, 2.0, 9.0), (s * 2.6, 3.2, 9.3)], 0.15, "stalk", 6, tip=0.6)
        eg.lathe([(0.42 * math.sin(t), 9.1 - 0.42 * math.cos(t)) for t in (math.pi * i / 8 for i in range(9))], (s * 2.7, 3.5, 0), "white", 9)
        for y in (0.9, -0.4, -1.6):
            eg.box((0.16, 0.7, 0.3), (s * (2.95 - 0.12 * y * y), y, 5.1), "white", bevel=0)
    return [p, g, leg, claw, cg, e, eg]


def grown():
    """What the fliers and the roller grow, drawn over the bodies they already have."""
    rng = random.Random(23)
    e, g = pair("StormwingElder")
    for s in (-1, 1):
        e.pipe([(s * 0.6, 2.0, 1.5), (s * 1.9, 1.2, 2.4), (s * 2.5, 1.6, 4.0), (s * 2.0, 2.6, 5.2)], 0.4, "bone", 8, tip=0.08)
        e.pipe([(s * 0.7, 3.0, -0.2), (s * 1.3, 3.8, -0.9), (s * 1.0, 4.9, -1.2)], 0.26, "bone", 6, tip=0.1)
        g.pipe([(s * 1.4, 0.6, 1.2), (s * 2.4, 0.0, 2.2), (s * 1.9, -0.6, 2.8), (s * 3.0, -1.6, 4.0)], 0.14, "white", 4, tip=0.2)
    for y, h in ((1.2, 2.0), (0.1, 1.8), (-1.0, 1.4), (-2.0, 1.1)):
        e.pipe([(0, y, 1.3 - (1.2 - y) * 0.16), (0, y - 0.6, 1.9 + h * 0.5), (0, y - 1.4, 1.6 + h)], 0.3, "obsidian", 6, tip=0.1)
    g.pipe([(0, 1.6, 2.6), (0.4, 1.3, 3.6), (-0.3, 1.0, 4.4), (0.2, 0.5, 6.0)], 0.17, "white", 4, tip=0.2)
    r, rg = pair("RayElder")
    for y, h in ((1.4, 1.5), (0.3, 1.8), (-0.9, 1.5), (-2.0, 1.0)):
        r.pipe([(0, y, 0.5), (0, y - 0.3, 0.6 + h * 0.6), (0, y - 1.1, 0.5 + h)], 0.28, "bone", 6, tip=0.08)
    for s in (-1, 1):
        r.pipe([(s * 1.0, 2.2, 0), (s * 1.9, 3.6, -0.2), (s * 1.2, 5.2, -0.4)], 0.32, "bone", 7, tip=0.08)
        blob(r, (s * 1.35, -1.5, -0.5), 0.85, "obsidian", rng, 0.8)
        rg.lathe([(0.34, 0.5), (0.26, 0.74), (0, 0.8)], (s * 1.35, -1.5, -0.5), "white", 8, rot=(180, 0, 0))
        for y in (1.2, 0.2, -0.8):
            rg.box((0.55, 0.22, 0.12), (s * 1.15, y, 0.62), "white", rot=(0, s * 24, s * 20), bevel=0)
    for i in range(6):  # A club of spines on the tail.
        a = i * math.pi / 3
        r.pipe([(0.2, -7.6, 0), (0.2 + 1.1 * math.cos(a), -8.3, 1.1 * math.sin(a)), (0.2 + 1.5 * math.cos(a), -9.4, 1.5 * math.sin(a))], 0.2, "bone", 5, tip=0.1)
    q, qg = pair("RumblerElder")
    for i in range(14):
        z = 1 - 2 * (i + 0.5) / 14
        a = i * 2.39996 + 0.5
        k = math.sqrt(1 - z * z)
        out = Vector((k * math.cos(a), k * math.sin(a), z))
        if i % 3:
            shard(qg, tuple(out * 2.6), tuple(out * rng.uniform(4.2, 5.0)), 0.55, "white", rng)
        else:
            boulder(q, tuple(out * 2.9), 1.05, "obsidian", rng, 0.9)
    return [e, g, r, rg, q, qg]


def deer():
    """A deer and a leg to hang from it; the antlers are lit when the forest wakes. 5.5 at the shoulder."""
    p = Prop("Deer")
    body(p, [(-2.9, 0.3, 0.35, 5.0), (-2.6, 0.85, 1.0, 4.8), (-1.2, 1.0, 1.15, 4.6), (0.6, 0.95, 1.15, 4.5), (1.9, 0.85, 1.1, 4.8), (2.6, 0.5, 0.7, 5.3)], "fawn", 12)
    body(p, [(-2.0, 0.6, 0.5, 3.95), (0.4, 0.7, 0.5, 3.7), (1.8, 0.55, 0.5, 4.0)], "belly", 10)
    p.loft([[(w * math.cos(t), y + w * 1.15 * math.sin(t) * 0.8, z + w * 0.6 * math.sin(t)) for t in (2 * math.pi * i / 10 for i in range(10))] for y, z, w in ((2.1, 5.0, 0.75), (2.9, 6.1, 0.55), (3.3, 7.3, 0.42))], "fawn", smooth=True)
    body(p, [(2.8, 0.3, 0.35, 7.7), (3.2, 0.5, 0.52, 7.7), (3.9, 0.42, 0.42, 7.6), (4.8, 0.24, 0.24, 7.35), (5.0, 0.12, 0.12, 7.3)], ["fawn", "fawn", "fawn", "ink"], 10)
    for s in (-1, 1):
        fin(p, [(s * 0.35, 3.1, 8.0), (s * 1.3, 2.8, 8.6), (s * 1.5, 2.7, 8.4), (s * 0.45, 2.9, 7.7)], "fawn", 0.1, 1)
        p.lathe([(0, -0.1), (0.13, 0), (0, 0.1)], (s * 0.42, 3.75, 7.8), "ink", 6)
        for i in range(5):  # Dapples.
            y = -1.9 + i * 0.75
            p.lathe([(0.16, -0.03), (0, 0.05)], (s * 0.99 * (0.9 if i in (0, 4) else 1.0), y, 4.9 + 0.25 * (i % 2)), "belly", 6, rot=(0, s * 78, 0))
    p.pipe([(0, -2.8, 5.3), (0, -3.3, 5.3), (0, -3.5, 4.7)], 0.28, "belly", 6, tip=0.4)
    leg = Prop("DeerLeg")
    leg.pipe([(0, 0, 0.3), (0, 0.1, -1.4), (0, -0.25, -2.0), (0, 0, -3.9)], 0.42, "fawn", 7, tip=0.35)
    leg.lathe([(0.24, -4.3), (0.2, -3.9), (0, -3.85)], (0, 0.05, 0), "ink", 6)
    g = Prop("Deer_Glow")
    for s in (-1, 1):
        beam = [(0.22, 3.2, 8.1), (0.7, 2.7, 9.0), (1.5, 2.5, 9.9), (1.6, 3.0, 11.0)]
        g.pipe([(s * x, y, z) for x, y, z in beam], 0.13, "white", 5, tip=0.35)
        for (x, y, z), (dx, dy, dz) in ((beam[1], (0.15, 1.0, 0.5)), (beam[2], (0.7, 0.4, 0.8)), (beam[2], (0.1, 1.1, 0.7))):
            g.pipe([(s * x, y, z), (s * (x + dx * 0.6), y + dy * 0.7, z + dz * 0.4), (s * (x + dx), y + dy, z + dz)], 0.1, "white", 5, tip=0.3)
    return [p, leg, g]


def heart_tree():
    """The oldest tree on the island: a twisted trunk on roots tall enough to walk under. 70 high."""
    rng = random.Random(4)
    p, g = pair("HeartTree")
    for k in range(5):  # Five stems wound into one trunk.
        a = 2 * math.pi * k / 5
        stem = []
        for i, z in enumerate((5, 12, 20, 29, 38)):
            t = a + i * 0.5
            r = (4.6, 3.6, 3.0, 2.8, 3.6)[i]
            stem.append((r * math.cos(t), r * math.sin(t), z))
        p.pipe(stem, 3.3, "bark", 9, tip=0.72)
        foot = a - 0.35
        p.pipe([(4.4 * math.cos(a), 4.4 * math.sin(a), 8), (8 * math.cos(foot), 8 * math.sin(foot), 7.4), (12.5 * math.cos(foot - 0.15), 12.5 * math.sin(foot - 0.15), 3.6), (17 * math.cos(foot - 0.35), 17 * math.sin(foot - 0.35), -1.5)], 2.6, "bark", 8, tip=0.45)
        lit = []
        for i, z in enumerate((9, 15, 22, 30, 37)):  # Sap that shows between them.
            t = a + 0.63 + i * 0.42
            r = (7.0, 6.0, 5.3, 5.0, 5.3)[i]
            lit.append((r * math.cos(t), r * math.sin(t), z))
        g.pipe(lit, 0.75, "white", 5, tip=0.35)
    for k in range(7):
        a = 2 * math.pi * k / 7 + 0.3
        reach, top = rng.uniform(15, 20), rng.uniform(47, 56)
        p.pipe([(2 * math.cos(a), 2 * math.sin(a), 34), (reach * 0.45 * math.cos(a), reach * 0.45 * math.sin(a), 43), (reach * math.cos(a + 0.2), reach * math.sin(a + 0.2), top)], 2.0, "bark", 7, tip=0.35)
        blob(p, (reach * math.cos(a + 0.2), reach * math.sin(a + 0.2), top + 1), rng.uniform(8.5, 10.5), "leaf", rng, 0.62, 0.11)
        for j in range(2):  # Lanterns of fruit under the leaves.
            b = a + 0.2 + rng.uniform(-0.35, 0.35)
            r = reach * rng.uniform(0.75, 1.1)
            z = top - rng.uniform(7, 11)
            p.pipe([(r * math.cos(b), r * math.sin(b), top - 3), (r * math.cos(b), r * math.sin(b), z + 1)], 0.12, "bark", 4)
            g.lathe([(0, 1.3), (0.8, 0.6), (1.1, -0.4), (0, -1.6)], (r * math.cos(b), r * math.sin(b), z), "white", 8)
    blob(p, (0, 0, 60), 13, "leaf", rng, 0.62, 0.1)
    blob(p, (6, -4, 66), 8, "leaf", rng, 0.6, 0.1)
    blob(p, (-7, 3, 65), 7, "leaf", rng, 0.6, 0.1)
    for k in range(6):
        a = rng.uniform(0, 6.28)
        blob(p, (rng.uniform(8, 13) * math.cos(a), rng.uniform(8, 13) * math.sin(a), 0.3), rng.uniform(1.6, 2.8), "leaf", rng, 0.5, 0.14, 1)
    return [p, g]


def great_lily():
    """The flower of the lake: a lily as wide as a house, on pads a commander can stand on."""
    rng = random.Random(6)
    p, g = pair("GreatLily")
    for r, a, k in ((0, 0, 17.0), (26.4, 0.6, 9), (27.4, 2.5, 10), (25.4, 4.4, 8)):
        x, y = r * math.cos(a), r * math.sin(a)
        rim, n = [], 26
        for i in range(n + 1):
            t = a + 0.12 + (2 * math.pi - 0.24) * i / n
            rim.append((x + k * math.cos(t), y + k * math.sin(t)))
        ring_ = [(x + math.cos(a) * k * 0.25, y + math.sin(a) * k * 0.25)] + rim
        p.loft([[(u, v, 0) for u, v in ring_], [(u, v, 0.7) for u, v in ring_]], "lily", 0.12)
        p.pipe([(u, v, 0.9) for u, v in rim], 0.45, "lily", 5)
        for i in range(1, n, 3):
            p.pipe([(x, y, 0.75), (rim[i][0], rim[i][1], 0.95)], 0.22, "kelpB", 4, tip=0.6)
    for turns, count, reach, high, wide in ((0, 9, 15, 7, 5.6), (0.35, 8, 11.5, 12, 5.2), (0, 7, 7.5, 15, 4.4), (0.4, 5, 4.2, 15.5, 3.4)):
        for i in range(count):
            a = turns + 2 * math.pi * i / count
            out, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
            rings = []
            for t, w in ((0.05, 0.25), (0.35, 0.85), (0.65, 1.0), (0.88, 0.6), (1.0, 0.06)):
                c = out * (reach * math.sin(t * math.pi / 2)) + Vector((0, 0, 1 + high * (1 - math.cos(t * math.pi / 2))))
                cup = Vector((0, 0, 0.8 * w))
                h = wide * w / 2
                rings.append([c - side * h + cup, c + Vector((0, 0, -0.18)), c + side * h + cup, c + side * h + cup + Vector((0, 0, 0.3)), c + Vector((0, 0, 0.25)), c - side * h + cup + Vector((0, 0, 0.3))])
            p.loft(rings, "petal", smooth=True)
    p.lathe([(2.6, 1), (3.2, 5), (2.9, 6), (0, 6.4)], (0, 0, 0), "coralE", 14)
    for i in range(16):
        a = i * 2.39996
        r = 0.7 + 2.4 * math.sqrt(i / 16)
        g.pipe([(r * 0.7 * math.cos(a), r * 0.7 * math.sin(a), 6), (r * math.cos(a), r * math.sin(a), 9), (r * 1.4 * math.cos(a), r * 1.4 * math.sin(a), 11 + (i % 3))], 0.24, "white", 5)
        g.lathe([(0, 0.6), (0.55, 0), (0, -0.6)], (r * 1.4 * math.cos(a), r * 1.4 * math.sin(a), 11.4 + (i % 3)), "white", 6)
    q, qg = pair("LilyPads")
    for x, y, k in ((0, 0, 4), (6.5, 2.5, 2.8), (-4.5, 5.2, 3.1), (2.0, -6.6, 2.5), (-6.4, -2.4, 2.1)):
        a = rng.uniform(0, 6.28)
        rim = [(x + k * math.cos(a + 0.2 + 5.88 * i / 14), y + k * math.sin(a + 0.2 + 5.88 * i / 14)) for i in range(15)]
        q.loft([[(x, y, 0)] + [(u, v, 0) for u, v in rim], [(x, y, 0.25)] + [(u, v, 0.32) for u, v in rim]], "lily")
    for x, y, z in ((0.6, 0.6, 0.2), (-4.7, 4.9, 0.2)):
        for tier, (n, r, h) in enumerate(((7, 1.7, 0.8), (5, 1.0, 1.4))):
            for i in range(n):
                a = 2 * math.pi * (i + tier / 2) / n
                q.hull([(x, y, z), (x + r * 0.6 * math.cos(a - 0.35), y + r * 0.6 * math.sin(a - 0.35), z + h * 0.35), (x + r * 0.6 * math.cos(a + 0.35), y + r * 0.6 * math.sin(a + 0.35), z + h * 0.35), (x + r * math.cos(a), y + r * math.sin(a), z + h), (x + r * 0.5 * math.cos(a), y + r * 0.5 * math.sin(a), z + 0.05)], "petal")
        qg.lathe([(0.3, 0.3), (0.36, 0.9), (0, 1.1)], (x, y, z), "white", 7)
    return [p, g, q, qg]


def old_stones():
    """A ring's worth of standing stones: one alone, one gateway, each cut with a sign that lights."""
    rng = random.Random(12)

    def standing(q, x, w, h, d, lean):
        rows = []
        for t, k in ((0, 1.08), (0.3, 1.0), (0.62, 0.96), (0.88, 0.86), (1, 0.6)):
            z = -3 + (h + 3) * t
            rows.append([(x + lean * t + sx * w / 2 * k + rng.uniform(-0.3, 0.3), sy * d / 2 * k + rng.uniform(-0.25, 0.25), z + rng.uniform(-0.3, 0.3)) for sx, sy in ((-1, -0.7), (-0.6, -1), (0.6, -1), (1, -0.7), (1, 0.7), (0.6, 1), (-0.6, 1), (-1, 0.7))])
        q.loft(rows, "stone", 0.25)

    p, g = pair("StandingStone")
    standing(p, 0, 7.5, 24, 4.2, 0.8)
    for s in (-1, 1):  # A spiral, then three lines under it.
        spiral = [(0.4 + (0.5 + 1.9 * i / 22) * math.cos(i * 0.62), s * 2.05, 15.5 + (0.5 + 1.9 * i / 22) * math.sin(i * 0.62)) for i in range(23)]
        g.pipe(spiral, 0.24, "white", 5)
        for i in range(3):
            g.pipe([(-1.5 + 0.2, s * 2.13, 10.8 - i * 1.7), (0.2, s * 2.2, 10.2 - i * 1.7), (1.8, s * 2.13, 10.8 - i * 1.7)], 0.22, "white", 5)
    q, qg = pair("StoneGate")
    standing(q, -9, 7, 27, 5, 0.6)
    standing(q, 9, 7.4, 27, 5, -0.6)
    top = []
    for x, k in ((-14.5, 0.8), (-7, 1.0), (0, 1.06), (7, 1.0), (14.5, 0.78)):
        top.append([(x + rng.uniform(-0.3, 0.3), sy * 3.1 * k, 28.8 + sz * 2.8 * k + rng.uniform(-0.2, 0.2)) for sy, sz in ((-1, -0.7), (-1, 0.7), (-0.6, 1), (0.6, 1), (1, 0.7), (1, -0.7), (0.6, -1), (-0.6, -1))])
    q.loft(top, "stone", 0.3)
    for s in (-1, 1):
        g2 = [(2.3 * math.cos(2 * math.pi * i / 16), s * 3.35, 28.8 + 1.7 * math.sin(2 * math.pi * i / 16)) for i in range(17)]
        qg.pipe(g2, 0.26, "white", 5)
        for x in (-9.5, -6, 6, 9.5):
            qg.pipe([(x - 1, s * 3.2, 28.0), (x, s * 3.3, 29.6), (x + 1, s * 3.2, 28.0)], 0.24, "white", 5)
        for x in (-8.6, 8.6):
            for z in (9, 13, 17):
                qg.pipe([(x - 1.5, s * 2.45, z + 1), (x, s * 2.5, z), (x + 1.5, s * 2.45, z + 1)], 0.24, "white", 5)
    for x, y, r in ((-12, 2.5, 1.7), (-6, -3, 1.4), (12, -2.5, 1.8), (6.5, 3, 1.3)):
        blob(q, (x, y, 0.3), r, "leaf", rng, 0.55, 0.13, 1)
    f, fg = pair("Flowers")
    for i in range(13):
        a = i * 2.39996
        r = 3.3 * math.sqrt((i + 0.5) / 13)
        x, y, h = r * math.cos(a), r * math.sin(a), rng.uniform(1.3, 2.5)
        f.pipe([(x, y, 0), (x * 1.08, y * 1.08, h)], 0.08, "kelpA", 4)
        fin(f, [(x, y, 0.1), (x + 0.6, y + 0.3, 0.9), (x + 0.15, y + 0.1, 0.8)], "kelpB", 0.03, 1)
        mat = ("petal", "coralE", "coralC", "belly")[i % 4]
        for k in range(5):
            b = 2 * math.pi * k / 5 + i
            f.hull([(x * 1.08, y * 1.08, h), (x * 1.08 + 0.5 * math.cos(b - 0.4), y * 1.08 + 0.5 * math.sin(b - 0.4), h + 0.2), (x * 1.08 + 0.5 * math.cos(b + 0.4), y * 1.08 + 0.5 * math.sin(b + 0.4), h + 0.2), (x * 1.08 + 0.72 * math.cos(b), y * 1.08 + 0.72 * math.sin(b), h + 0.12)], mat)
        fg.lathe([(0.2, 0), (0.16, 0.24), (0, 0.3)], (x * 1.08, y * 1.08, h + 0.1), "white", 6)
    return [p, g, q, qg, f, fg]


def sunken_fleet():
    """A grey warship on the sea bed, broken in two: the front half and the back half, open where they tore."""
    rng = random.Random(31)

    def hull(p, rings, torn):
        """Sections from (y, half width, deck height, keel height)."""
        made = []
        for y, w, deck, keel in rings:
            made.append([(-w, deck), (-w * 0.98, deck * 0.6 + keel * 0.4), (-w * 0.72, keel + (deck - keel) * 0.16), (-w * 0.2, keel), (w * 0.2, keel), (w * 0.72, keel + (deck - keel) * 0.16), (w * 0.98, deck * 0.6 + keel * 0.4), (w, deck)])
        loops = [[(x, y, z) for x, z in m] for m, (y, _, _, _) in zip(made, rings)]
        for i in range(len(loops) - 1):
            p.loft(loops[i:i + 2], "wreckhull" if i % 2 else "wreckpale", caps=(i == 0 and torn != 0, i == len(loops) - 2 and torn != 1))
            a, b = loops[i], loops[i + 1]
            p.loft([[a[2], a[3], a[4], a[5]], [b[2], b[3], b[4], b[5]]] if False else [[tuple(Vector(q) + Vector((0, 0, -0.12))) for q in (a[2], a[3], a[4], a[5])], [tuple(Vector(q) + Vector((0, 0, -0.12))) for q in (b[2], b[3], b[4], b[5])]], "keel")
        return loops

    def jag(p, loop, way):
        """Plates and beams bent outwards round the break."""
        for i in range(len(loop)):
            a, b = Vector(loop[i]), Vector(loop[(i + 1) % len(loop)])
            n = max(1, int((b - a).length / 3))
            for k in range(n):
                q, r = a.lerp(b, k / n), a.lerp(b, (k + 1) / n)
                tip = q.lerp(r, rng.uniform(0.2, 0.8)) + Vector((rng.uniform(-1, 1), way * rng.uniform(1.5, 5), rng.uniform(-1, 1)))
                p.hull([tuple(v + Vector((0, 0, h))) for v in (q, r, tip) for h in (0, 0.35)], "burnt")
        lo, hi = min(v[2] for v in loop), max(v[2] for v in loop)
        w = max(v[0] for v in loop)
        for z in (lo + (hi - lo) * 0.38, lo + (hi - lo) * 0.7):  # Decks seen end on.
            p.box((w * 1.75, 5, 0.5), (0, loop[0][1] - way * 2.2, z), "burnt", rot=(way * 6, 0, 0), bevel=0)

    def port(g, x, y, z, s):
        g.lathe([(0.75, 0), (0.6, 0.22), (0, 0.25)], (s * x, y, z), "white", 8, rot=(0, s * 90, 0))

    def growth(p, x, y, z, r, mat):
        blob(p, (x, y, z), r, mat, rng, 0.6, 0.16, 1)

    b, bg = pair("WarshipBow")
    loops = hull(b, [(0, 9.5, 15, 0), (12, 9.3, 15.2, 0), (24, 8, 16, 0.4), (36, 5.4, 17.4, 1.6), (45, 2.4, 19, 4.4), (51, 0.35, 20.6, 11)], 0)
    jag(b, loops[0], -1)
    for y, z in ((6, 15.1), (18, 15.7), (30, 16.8)):
        b.box((14.5 - abs(y - 6) * 0.22, 11.6, 0.5), (0, y, z), "plankOld", rot=(2 + y * 0.09, 0, 0), bevel=0)
    # A gun turret, slewed and drooping: a wreck, not a weapon.
    b.lathe([(5.4, 0), (5.4, 1.4), (5.0, 1.6), (0, 1.6)], (0, 20, 15.8), "wreckhull", 16)
    b.hull([(x, y, z) for x, y, z in ((-4.6, 15, 17.4), (4.6, 15, 17.4), (-3.4, 25.4, 17.4), (3.4, 25.4, 17.4), (-3.9, 16.4, 21.2), (3.9, 16.4, 21.2), (-2.7, 23.4, 20.6), (2.7, 23.4, 20.6))], "wreckpale", 0.3)
    for s in (-1, 1):
        b.pipe([(s * 1.7, 24.5, 19), (s * 1.8, 32, 18.4), (s * 1.9, 38, 17.6 + s * 0.3)], 0.72, "wreckhull", 9, tip=0.75)
    for s in (-1, 1):
        rail(b, [(s * 9.2, 2, 15.6), (s * 7.9, 24, 16.4), (s * 5.2, 36, 17.8), (s * 2.0, 46, 19.4)], 2.4, 0.13, "burnt")
        for y, x in ((5, 9.45), (11, 9.35), (17, 8.75), (29, 6.9)):
            port(bg, x, y, 10.8 + y * 0.03, s)
        b.pipe([(s * 2.9, 43, 15), (s * 3.4, 43.5, 11.5), (s * 3.3, 43, 8)], 0.35, "burnt", 6)
        b.hull([(s * 3.2, 42, 8.6), (s * 3.6, 44.6, 8.8), (s * 3.4, 43.3, 5.4), (s * 4.3, 41.6, 6.6), (s * 4.3, 45.0, 6.6)], "burnt", 0.1)
    for x, y, z, r, m in ((6, 3, 15.8, 2.2, "coralA"), (-7, 10, 15.6, 1.9, "coralE"), (5.4, 13, 15.9, 1.5, "coralF"), (-4, 31, 17.2, 1.7, "coralB"), (-3.2, 17.2, 21.2, 1.5, "coralC"), (9, 8, 6, 1.8, "coralD"), (-9, 20, 7, 2.0, "coralA"), (0.4, 47, 19.6, 1.1, "coralE")):
        growth(b, x, y, z, r, m)
    t, tg = pair("WarshipStern")
    loops = hull(t, [(-44, 5.6, 13.5, 6), (-38, 7.8, 13.5, 2.4), (-28, 9.2, 13.8, 0.5), (-14, 9.6, 14.4, 0), (0, 9.5, 15, 0)], 1)
    jag(t, loops[-1], 1)
    for y in (-6, -18, -30):
        t.box((17.4 - max(0, -y - 24) * 0.35, 11.6, 0.5), (0, y, 14.6 + y * 0.03), "plankOld", bevel=0)
    # The bridge, a funnel that has leaned over, and the mast.
    t.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((7, -4, 14.6), (7, -20, 14.2), (6.4, -5, 21), (6.4, -19, 21))], "wreckpale", 0.25)
    t.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((5.8, -4.4, 21), (5.2, -13, 21), (6.2, -3.6, 25.6), (4.8, -12.4, 25.6))], "wreckhull", 0.25)
    t.box((13.4, 10.6, 0.5), (0, -8, 25.9), "wreckpale", bevel=0.1)
    for i in range(6):
        tg.box((1.5, 0.25, 1.4), (-4.6 + i * 1.84, -3.85, 23.6), "white", rot=(6, 0, 0), bevel=0)
    for s in (-1, 1):
        for y in (-7, -10.5, -14, -17.4):
            port(tg, 6.75, y, 17.8, s)
        for y in (-8, -16, -24, -32):
            port(tg, 9.5 if y > -28 else 8.7, y, 9.6, s)
        rail(t, [(s * 9.2, -2, 15.3), (s * 9.2, -20, 14.7), (s * 7.4, -39, 13.9)], 2.4, 0.13, "burnt")
    t.lathe([(3.0, 0), (2.6, 9), (2.9, 9.4), (2.9, 10.2), (2.0, 10.2), (1.9, 8)], (0, -24, 14), "wreckhull", 14, rot=(16, 10, 0), caps=False)
    t.lathe([(2.75, 6.4), (2.72, 8.2)], (0, -24, 14), "hazard", 14, rot=(16, 10, 0), caps=False)
    t.pipe([(0, -14, 26), (0.6, -14.4, 38), (2.4, -14.8, 46)], 0.7, "burnt", 7, tip=0.4)
    for z, w in ((34, 6), (40, 4)):
        t.pipe([(-w + z * 0.04, -14.5, z - 0.4), (w + z * 0.04, -14.5, z + 0.6)], 0.28, "burnt", 5)
    tg.lathe([(0, 0.8), (0.75, 0), (0, -0.8)], (2.5, -14.8, 46.4), "white", 8)
    for s in (-1, 1):  # Screws, still.
        t.pipe([(s * 4, -34, 2.2), (s * 4.2, -43, 2.8)], 0.5, "burnt", 6)
        for i in range(4):
            a = i * math.pi / 2 + 0.4
            t.hull([(s * 4.2 + r * math.cos(a + d), y, 2.8 + r * math.sin(a + d)) for r, d in ((0.5, 0), (2.4, -0.35), (2.7, 0), (2.4, 0.35)) for y in (-43.4, -43.1 + d * 0.5)], "brass")
    t.hull([(sx * 0.35, y, z) for sx in (-1, 1) for y, z in ((-41, 7), (-46.5, 7), (-42, 0.4), (-46.8, 0.4))], "wreckhull", 0.1)
    for x, y, z, r, m in ((5, -2, 26.4, 1.9, "coralB"), (-7.5, -24, 14.8, 2.3, "coralA"), (6.6, -30, 14.4, 2.0, "coralC"), (-9.2, -10, 6, 1.9, "coralF"), (9.2, -20, 5, 2.1, "coralE"), (-3, -36, 14, 1.8, "coralD"), (-5.8, -18, 21.4, 1.5, "coralE")):
        growth(t, x, y, z, r, m)
    return [b, bg, t, tg]


def coral_arch():
    """Where the reef began: an arch of old coral, grown over with every colour, alight along its edge."""
    rng = random.Random(19)
    p, g = pair("CoralArch")
    line = [(-21, 0, -3), (-19, 1, 9), (-13.5, -0.5, 20), (-4, 0.6, 27), (6, 0, 27.5), (15, -0.8, 21), (20, 0.4, 10), (21.5, 0, -3)]
    p.pipe(line, 4.4, "coralA", 11)
    for i, (x, y, z) in enumerate(line):
        for _ in range(3):
            boulder(p, (x + rng.uniform(-2, 2), y + rng.uniform(-3, 3), z + rng.uniform(-2, 2)), rng.uniform(3.2, 5.0), ("coralA", "reefstone", "coralC")[_], rng, 0.9)
    for i in range(30):
        k = rng.uniform(0.3, 6.7)
        a, b = Vector(line[int(k)]), Vector(line[int(k) + 1])
        at = a.lerp(b, k % 1)
        t = rng.uniform(-0.4, math.pi + 0.4)
        across = Vector((0, 1, 0)) * math.cos(t) + (at - Vector((0, 0, 4))).normalized() * math.sin(t)
        root = at + across * 4.4
        mat = ("coralB", "coralE", "coralF", "coralD", "coralC")[i % 5]
        if i % 3 == 0:
            blob(p, tuple(root), rng.uniform(1.5, 2.6), mat, rng, 0.8, 0.09)
        elif i % 3 == 1:
            for _ in range(4):
                w = (across + Vector((rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), rng.uniform(-0.2, 0.6)))).normalized()
                p.pipe([tuple(root - across), tuple(root + w * 2.2), tuple(root + w * rng.uniform(3.5, 5.5) + Vector((0, 0, 0.8)))], 0.55, mat, 6, tip=0.5)
        else:
            for _ in range(3):
                o = Vector((rng.uniform(-1.2, 1.2), rng.uniform(-1.2, 1.2), 0))
                top = root + o + across * rng.uniform(2.0, 3.6)
                p.pipe([tuple(root + o - across), tuple(top)], 0.75, mat, 8, tip=1.15)
                g.lathe([(0, 0.25), (0.55, 0.1), (0, -0.1)], tuple(top + across * 0.1), "white", 7)
    for y in (-1, 1):
        g.pipe([(x * 0.985, y * 4.55 + v, z - 0.5) for x, v, z in line[1:-1]], 0.4, "white", 5)
        for i in range(1, 7):
            x, v, z = line[i]
            for d in (-2.2, 0.6, 2.9):
                g.lathe([(0, 0.7), (0.65, 0), (0, -0.7)], (x + d, y * 4.6 + v, z + rng.uniform(1.4, 3.0)), "white", 7)
    return [p, g]


def anemone():
    """A garden plant the size of a tower. The arms are lit at the tips, and at the heart."""
    rng = random.Random(27)
    p, g = pair("GiantAnemone")
    p.lathe([(8.5, -1.5), (6.4, 1.2), (5.4, 6), (6.2, 11), (8.4, 14.5), (8.8, 15.6), (7.6, 16.2), (4, 15)], (0, 0, 0), "coralC", 22, caps=False)
    for i in range(11):
        a = 2 * math.pi * i / 11
        p.pipe([(r * math.cos(a), r * math.sin(a), z) for r, z in ((7.2, 0.4), (5.6, 5.5), (6.3, 11), (8.6, 15))], 0.55, "petal", 5)
    g.lathe([(4.6, 14.6), (3.6, 16.2), (0, 16.8)], (0, 0, 0), "white", 14)
    for tier, (n, r, out, up) in enumerate(((17, 7.9, 10.5, 9), (13, 6.2, 6.4, 15), (8, 4.2, 2.8, 18))):
        for i in range(n):
            a = 2 * math.pi * (i + tier * 0.4) / n + rng.uniform(-0.08, 0.08)
            sway = rng.uniform(-0.3, 0.3)
            pts = []
            for t in (0, 0.3, 0.6, 0.85, 1.0):
                rr = r + out * math.sin(t * math.pi * 0.62)
                z = 15.2 + up * math.sin(t * math.pi * (0.62 if tier == 0 else 0.5))
                pts.append((rr * math.cos(a + sway * t), rr * math.sin(a + sway * t), z))
            p.pipe(pts, 0.95, ("coralC", "petal", "coralA")[tier], 7, tip=0.5)
            g.lathe([(0, 0.95), (0.7, 0.55), (0.85, 0), (0.5, -0.7), (0, -0.8)], pts[-1], "white", 8)
    q, qg = pair("SmallAnemone")
    q.lathe([(1.9, -0.5), (1.3, 0.6), (1.4, 2.0), (1.9, 2.8), (1.2, 3.0)], (0, 0, 0), "coralB", 12, caps=False)
    for i in range(12):
        a = 2 * math.pi * i / 12
        k = 1.0 if i % 2 else 0.6
        tip = ((1.2 + 2.3 * k) * math.cos(a), (1.2 + 2.3 * k) * math.sin(a), 4.4 + (1 - k) * 2.6)
        q.pipe([(1.2 * math.cos(a), 1.2 * math.sin(a), 2.6), ((1.2 + 1.6 * k) * math.cos(a), (1.2 + 1.6 * k) * math.sin(a), 4.2), tip], 0.3, "coralE", 5, tip=0.6)
        qg.lathe([(0, 0.3), (0.3, 0), (0, -0.3)], tip, "white", 6)
    return [p, g, q, qg]


def along(p, profile, at, mat, sides=14, caps=True):
    """Turned on a lathe lying down, so that heights run forwards from `at`."""
    return p.lathe(profile, at, mat, sides, rot=(-90, 0, 0), caps=caps)


def across(p, profile, at, mat, sides=14, caps=True):
    """The same, lying sideways."""
    return p.lathe(profile, at, mat, sides, rot=(0, 90, 0), caps=caps)


def both(points):
    return [(s * x, y, z) for s in (-1, 1) for x, y, z in points]


def gun_bases():
    """What a gun stands and turns on, one for each tier."""
    a = Prop("GunBaseA")
    a.lathe([(7.4, 0), (7.6, 0.45), (7.0, 0.95), (5.4, 1.2), (0, 1.2)], (0, 0, 0), "gun", 24)
    for i in range(4):
        ring_wall(a, "hazard", 7.05, 7.75, 0.5, 0.8, math.radians(i * 90 + 25), math.radians(i * 90 + 65), bevel=0.04)
    for i in range(12):
        t = math.radians(i * 30)
        a.lathe([(0.3, 0), (0.3, 0.25), (0, 0.32)], (6.2 * math.cos(t), 6.2 * math.sin(t), 1.0), "steel", 6)

    b, bg = Prop("GunBaseB"), Prop("GunBaseB_Glow")
    b.lathe([(9.0, 0), (9.2, 0.5), (8.4, 1.1), (6.2, 1.6), (0, 1.6)], (0, 0, 0), "gun", 28)
    for i in range(6):
        t0, half = math.radians(i * 60 + 30), math.radians(23)
        ring_wall(b, "dark", 8.2, 9.5, 0.3, 2.9, t0 - half, t0 + half, lean=0.9, bevel=0.12)
        ring_wall(b, "white", 9.25, 9.62, 1.0, 2.2, t0 - half * 0.7, t0 + half * 0.7, lean=0.42, bevel=0.05)
        ring_wall(bg, "white", 8.55, 8.95, 1.15, 1.75, t0 + half + 0.03, t0 + math.radians(60) - half - 0.03, lean=0, bevel=0, steps=2)

    c, cg = Prop("GunBaseC"), Prop("GunBaseC_Glow")
    # A six-sided fort of its own, with a post at each corner.
    c.lathe([(11.4, 0), (11.4, 1.0), (10.6, 1.5), (7.4, 2.0), (0, 2.0)], (0, 0, 0), "gun", 6)
    c.lathe([(7.6, 1.9), (7.6, 2.35), (7.0, 2.6), (0, 2.6)], (0, 0, 0), "dark", 28)
    cg.lathe([(7.62, 2.0), (7.9, 2.05), (7.9, 2.3), (7.62, 2.35)], (0, 0, 0), "white", 28, caps=False)
    for i in range(6):
        t = math.radians(i * 60)
        x, y = 10.4 * math.cos(t), 10.4 * math.sin(t)
        c.box((2.4, 2.8, 3.4), (x, y, 1.7), "dark", rot=(0, 0, i * 60), bevel=0.25, taper=(0.72, 0.8))
        c.box((2.0, 1.5, 0.35), (x * 0.985, y * 0.985, 3.5), "white", rot=(0, 0, i * 60), bevel=0.08)
        cg.box((0.2, 1.1, 1.3), (x * 1.106, y * 1.106, 1.9), "white", rot=(0, -10, i * 60), bevel=0)
        t += math.radians(30)
        x, y = 9.75 * math.cos(t), 9.75 * math.sin(t)
        c.box((0.7, 5.6, 1.5), (x, y, 1.9), "gun", rot=(0, -14, i * 60 + 30), bevel=0.14)
        c.box((0.3, 3.4, 0.6), (x * 1.04, y * 1.04, 1.95), "hazard", rot=(0, -14, i * 60 + 30), bevel=0.03)
    return [a, b, bg, c, cg]


def yoke(p, wide, low, axis, mat="gun", thick=0.9, deep=2.6):
    """Two arms that hold a gun at its axle."""
    for s in (-1, 1):
        p.hull([(s * wide + d, y, z) for d in (-thick / 2, thick / 2) for y, z in ((-deep, low), (deep * 0.8, low), (deep * 0.42, axis + 0.9), (-deep * 0.42, axis + 0.9), (deep * 0.55, axis), (-deep * 0.55, axis))], mat, 0.12)
        across(p, [(1.0, -0.25), (1.0, 0.25), (0.45, 0.4), (0, 0.4)] if s > 0 else [(0, -0.4), (0.45, -0.4), (1.0, -0.25), (1.0, 0.25)], (s * (wide + thick / 2), 0, axis), "brass", 12)


def jacketed(p, at, start, end, r, tip="brass"):
    """A machine gun's barrel in its cooling sleeve."""
    x, y, z = at
    n = max(3, round((end - start) / 1.5))
    along(p, [(r, start), (r, end - 1.8), (r * 0.62, end - 1.6), (r * 0.62, end - 1.0), (r * 1.15, end - 0.9), (r * 1.3, end), (r * 0.7, end), (r * 0.6, end - 0.5), (0, end - 0.5)], at, "gun", 12)
    for i in range(n):
        h = start + 0.4 + (end - 2.6 - start) * i / (n - 1)
        along(p, [(r, h - 0.22), (r * 1.28, h - 0.16), (r * 1.28, h + 0.16), (r, h + 0.22)], at, "steel" if i % 2 else tip, 12, caps=False)


def drum(p, at, r, wide, mat):
    """Rounds on a reel, lying on its side."""
    across(p, [(0, -wide / 2 - 0.15), (r * 0.4, -wide / 2 - 0.15), (r * 0.45, -wide / 2), (r, -wide / 2), (r * 1.04, -wide / 2 + 0.2), (r * 1.04, wide / 2 - 0.2), (r, wide / 2), (r * 0.45, wide / 2), (r * 0.4, wide / 2 + 0.15), (0, wide / 2 + 0.15)], at, mat, 18)
    across(p, [(r * 1.04, -0.2), (r * 1.12, -0.12), (r * 1.12, 0.12), (r * 1.04, 0.2)], at, "brass", 18)


def machine_guns():
    """Blue. One gun, then a pair in a tub, then four to fill the sky."""
    # 1: a post, a shield and somebody's seat.
    a = Prop("SentryTop")
    a.lathe([(3.4, 1.2), (3.4, 1.6), (2.2, 2.0), (1.5, 2.6), (1.3, 4.4), (1.9, 4.8), (1.9, 5.2)], (0, 0, 0), "gun", 16)
    a.lathe([(1.95, 4.75), (2.15, 4.85), (2.15, 5.1), (1.95, 5.2)], (0, 0, 0), "hazard", 16, caps=False)
    yoke(a, 1.9, 5.0, 7.0, "blue", 0.7, 1.9)
    a.pipe([(0, -1.2, 3.4), (0, -3.0, 3.0), (0, -4.3, 3.4)], 0.35, "steel", 8)
    a.box((2.0, 1.8, 0.4), (0, -4.6, 3.6), "blue", bevel=0.14)
    a.box((1.8, 0.4, 2.0), (0, -5.5, 4.7), "blue", rot=(12, 0, 0), bevel=0.14)
    b = Prop("SentryGun")
    b.box((1.9, 5.0, 2.0), (0, -0.2, 0), "gun", bevel=0.2)
    b.box((1.5, 3.4, 0.5), (0, -0.4, 1.1), "blue", bevel=0.12)
    jacketed(b, (0, 0, 0.1), 2.2, 11.0, 0.62)
    for s in (-1, 1):
        # The shield, in two leaves with a slot to see through.
        b.hull([(s * x, y, z) for x, y, z in ((0.75, 3.0, -2.0), (3.6, 2.2, -1.7), (3.9, 2.1, 1.2), (3.0, 2.3, 3.0), (0.75, 3.0, 3.2), (0.75, 3.35, -2.0), (3.7, 2.55, -1.7), (4.0, 2.45, 1.2), (3.1, 2.65, 3.0), (0.75, 3.35, 3.2))], "blue", 0.08)
        b.box((1.7, 0.2, 0.5), (s * 2.1, 3.12, 2.1), "white", rot=(0, 0, s * -16), bevel=0.04)
        b.pipe([(s * 0.5, -2.6, 0.3), (s * 0.8, -3.6, 0.4), (s * 0.8, -3.7, -0.7)], 0.2, "rubber", 6)
    b.box((1.5, 0.3, 0.6), (0, 3.0, 2.9), "blue", bevel=0.05)
    drum(b, (2.0, -0.4, -1.3), 1.5, 1.7, "dark")
    b.pipe([(1.9, -0.4, 0.3), (1.5, -0.2, 1.0), (0.8, 0, 0.9)], 0.4, "brass", 6)

    # 2: a pair, in a tub with walls.
    c, cg = Prop("TwinTop"), Prop("TwinTop_Glow")
    c.lathe([(5.6, 1.6), (5.6, 2.1), (4.6, 2.5), (0, 2.5)], (0, 0, 0), "gun", 20)
    for s in (-1, 1):
        c.hull([(s * x, y, z) for x, y, z in ((3.6, 3.6, 2.3), (5.6, 2.0, 2.3), (5.6, -3.8, 2.3), (3.8, -5.2, 2.3), (3.6, 2.9, 6.4), (4.9, 1.7, 6.6), (4.9, -3.6, 5.6), (3.8, -4.6, 5.4), (3.0, 3.6, 2.3), (3.0, 2.7, 6.0), (3.2, -4.6, 2.3), (3.2, -4.2, 5.2))], "blue", 0.18)
        c.box((0.25, 3.6, 1.3), (s * 5.42, -1.0, 4.1), "white", rot=(0, s * -9, 0), bevel=0.05)
        cg.box((0.2, 2.8, 0.35), (s * 5.72, -1.0, 3.0), "white", rot=(0, s * -9, 0), bevel=0)
        across(c, [(1.3, -0.4), (1.3, 0.5), (0.7, 0.7), (0, 0.7)] if s > 0 else [(0, -0.7), (0.7, -0.7), (1.3, -0.5), (1.3, 0.4)], (s * 4.7, 0, 7.4), "brass", 12)
        c.hull([(s * x, y, z) for x in (3.5, 4.9) for y, z in ((-1.7, 5.4), (1.7, 5.4), (0.9, 8.3), (-0.9, 8.3))], "gun", 0.14)
    c.box((6.4, 0.5, 2.6), (0, -5.0, 3.8), "blue", bevel=0.14)
    c.box((2.4, 2.2, 0.5), (0, -2.6, 3.5), "dark", bevel=0.14)
    c.box((2.2, 0.5, 2.2), (0, -3.8, 4.7), "dark", rot=(10, 0, 0), bevel=0.14)
    d, dg = Prop("TwinGun"), Prop("TwinGun_Glow")
    d.box((6.2, 3.0, 1.6), (0, -0.2, -0.1), "gun", bevel=0.2)
    for s in (-1, 1):
        d.box((1.7, 5.4, 2.1), (s * 1.75, 0.4, 0.2), "dark", bevel=0.18)
        jacketed(d, (s * 1.75, 0, 0.3), 3.0, 14.0, 0.72)
        drum(d, (s * 1.75, -0.8, 2.3), 1.7, 1.6, "blue")
        d.hull([(s * x, y, z) for x, y, z in ((2.7, 2.6, -1.8), (4.3, 2.0, -1.6), (4.3, 1.9, 2.4), (2.7, 2.6, 2.8), (2.7, 3.0, -1.8), (4.4, 2.4, -1.6), (4.4, 2.3, 2.4), (2.7, 3.0, 2.8))], "white", 0.08)
    d.box((1.7, 0.4, 4.4), (0, 2.8, 0.4), "white", bevel=0.08)
    d.box((1.2, 1.4, 1.2), (0, 0.6, 1.6), "gun", bevel=0.12)
    dg.lathe([(0.45, 0), (0, 0.2)], (0, 1.32, 1.6), "white", 10, rot=(-90, 0, 0))

    # 3: four long barrels that throw shells high, and a ring to aim them by.
    e, eg = Prop("FlakTop"), Prop("FlakTop_Glow")
    e.lathe([(7.2, 2.6), (7.2, 3.1), (6.4, 3.4), (0, 3.4)], (0, 0, 0), "gun", 24)
    for s in (-1, 1):
        e.hull([(s * x, y, z) for x, y, z in ((5.0, 3.4, 3.2), (6.6, 2.8, 3.2), (6.6, -4.0, 3.2), (5.0, -5.0, 3.2), (5.2, 1.6, 10.2), (6.2, 1.3, 9.8), (6.2, -1.6, 9.8), (5.2, -1.9, 10.2))], "blue", 0.2)
        e.hull([(s * x, y, z) for x, y, z in ((6.5, 2.2, 4.0), (6.5, -2.8, 4.0), (6.2, 1.0, 8.6), (6.2, -1.2, 8.6), (6.95, 1.8, 4.1), (6.95, -2.4, 4.1), (6.6, 0.8, 8.4), (6.6, -1.0, 8.4))], "white", 0.08)
        eg.box((0.2, 0.7, 3.6), (s * 6.95, -0.2, 6.2), "white", rot=(0, s * -4.5, 0), bevel=0)
        across(e, [(1.5, -0.4), (1.5, 0.5), (0.8, 0.75), (0, 0.75)] if s > 0 else [(0, -0.75), (0.8, -0.75), (1.5, -0.5), (1.5, 0.4)], (s * 6.1, 0, 8.4), "brass", 14)
        # A seat each side, behind, for a crew that is not there.
        e.box((2.0, 2.0, 0.5), (s * 2.6, -4.6, 5.0), "dark", bevel=0.14)
        e.box((1.9, 0.5, 2.2), (s * 2.6, -5.7, 6.2), "dark", rot=(10, 0, 0), bevel=0.14)
        e.pipe([(s * 2.6, -4.6, 4.8), (s * 2.6, -4.2, 3.4)], 0.4, "steel", 8)
    for i in range(5):
        e.lathe([(0.5, 0), (0.5, 1.6), (0.36, 2.1), (0, 2.7)], (-2.4 + i * 1.2, 4.7, 3.4), "brass", 10)
    e.box((7.0, 0.4, 1.7), (0, 5.6, 4.1), "hazard", rot=(-8, 0, 0), bevel=0.08)
    f, fg = Prop("FlakGun"), Prop("FlakGun_Glow")
    across(f, [(1.7, -4.6), (1.7, 4.6)], (0, 0, 0), "gun", 16)
    for s in (-1, 1):
        for up in (-1, 1):
            x, z = s * 2.7, up * 1.55
            f.box((1.8, 5.2, 1.9), (x, -0.6, z), "dark", bevel=0.2)
            along(f, [(0.95, 1.8), (0.95, 5.4), (0.62, 5.7), (0.5, 15.6), (0.6, 15.7), (1.15, 18.0), (0.85, 18.0), (0.4, 16.2), (0, 16.2)], (x, 0, z), "gun", 12)
            for k in range(6):
                along(f, [(0.95, 2.1 + k * 0.55), (1.15, 2.2 + k * 0.55), (1.15, 2.4 + k * 0.55), (0.95, 2.5 + k * 0.55)], (x, 0, z), "brass", 12, caps=False)
            along(f, [(0.62, 9.6), (0.78, 9.7), (0.78, 10.3), (0.6, 10.4)], (x, 0, z), "white", 12, caps=False)
            fg.lathe([(0.98, 5.45), (1.08, 5.5), (1.08, 5.85), (0.7, 5.95)], (x, 0, z), "white", 12, rot=(-90, 0, 0), caps=False)
        # Curved clips of shells above.
        f.hull([(s * 2.7 + d_, y, z) for d_ in (-0.55, 0.55) for y, z in ((-1.6, 2.4), (0.8, 2.4), (-2.6, 5.4), (-0.4, 6.0))], "blue", 0.12)
    f.box((9.8, 0.45, 5.6), (0, 2.6, 0), "white", bevel=0.12)
    f.box((3.0, 0.6, 3.6), (0, 2.6, 0), "blue", bevel=0.12)
    ring(f, 1.6, (0, 0, 0), 0.12, "steel", 5, 16)
    f.parts[-1].data.transform(Matrix.Translation((0, 1.0, 4.6)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
    f.pipe([(0, 1.0, 1.4), (0, 1.0, 3.0)], 0.16, "steel", 5)
    fg.lathe([(0, -0.22), (0.26, 0), (0, 0.22)], (0, 1.0, 4.6), "white", 8)
    return [a, b, c, cg, d, dg, e, eg, f, fg]


def cluster(p, n, r, thick, long, collar="steel"):
    """Barrels round one middle, which spins. It starts at y = 0."""
    along(p, [(r * 0.42, 0), (r * 0.42, long * 0.9), (0, long * 0.95)], (0, 0, 0), "dark", 10)
    for i in range(n):
        t = 2 * math.pi * i / n
        along(p, [(thick, 0), (thick, long - 0.1), (thick * 0.55, long), (thick * 0.45, long - 0.5), (0, long - 0.5)], (r * math.cos(t), 0, r * math.sin(t)), "steel", 8)
    out_ = r + thick
    for h, wide in ((0.0, 0.9), (long * 0.45, 0.45), (long * 0.86, 0.6)):
        along(p, [(out_ * 0.6, h), (out_ * 1.14, h), (out_ * 1.18, h + 0.1), (out_ * 1.18, h + wide - 0.1), (out_ * 1.14, h + wide), (out_ * 0.6, h + wide)], (0, 0, 0), collar if h else "dark", 18)


def miniguns():
    """Yellow. Everything about them turns."""
    a = Prop("WhirlTop")
    a.lathe([(3.6, 1.2), (3.6, 1.7), (2.8, 2.2), (2.0, 3.0), (2.0, 4.6), (2.7, 5.0), (2.7, 5.4), (0, 5.4)], (0, 0, 0), "gun", 16)
    a.lathe([(2.75, 5.0), (2.95, 5.05), (2.95, 5.35), (2.75, 5.4)], (0, 0, 0), "hazard", 16, caps=False)
    yoke(a, 2.3, 5.2, 7.6, "yellow", 0.8, 2.2)
    a.lathe([(2.0, 1.2), (2.0, 4.0), (1.7, 4.3), (0, 4.3)], (-4.0, -2.6, 0), "dark", 16)
    a.lathe([(2.02, 2.2), (2.14, 2.3), (2.14, 3.0), (2.02, 3.1)], (-4.0, -2.6, 0), "yellow", 16, caps=False)
    a.pipe([(-4.0, -2.6, 4.2), (-4.0, -2.4, 6.0), (-3.0, -1.8, 7.2), (-1.4, -1.2, 7.4)], 0.55, "brass", 8)
    b = Prop("WhirlGun")
    along(b, [(1.0, -3.2), (1.5, -3.0), (1.7, -2.4), (1.7, 1.4), (1.45, 1.8), (0, 1.8)], (0, 0, 0), "yellow", 16)
    along(b, [(1.72, -1.2), (1.86, -1.1), (1.86, -0.3), (1.72, -0.2)], (0, 0, 0), "white", 16, caps=False)
    b.box((1.2, 3.0, 1.1), (0, -0.4, 1.8), "gun", bevel=0.16)
    b.box((1.0, 0.9, 0.9), (0, 0.8, 2.5), "dark", bevel=0.12)
    b.box((0.7, 0.1, 0.5), (0, 1.28, 2.55), "lens", bevel=0)
    for s in (-1, 1):
        b.pipe([(s * 1.1, -2.6, 0.2), (s * 1.3, -3.9, 0.2), (s * 0.7, -4.3, 0.2)], 0.2, "rubber", 6)
    c = Prop("WhirlBarrels")
    cluster(c, 6, 0.86, 0.3, 8.0, "brass")

    # 2: one either side of an armoured egg.
    d, dg = Prop("TwinWhirlTop"), Prop("TwinWhirlTop_Glow")
    d.lathe([(5.4, 1.6), (5.4, 2.2), (4.2, 2.7), (3.0, 3.2), (0, 3.2)], (0, 0, 0), "gun", 20)
    d.lathe([(2.6, 3.0), (3.2, 4.0), (3.4, 5.6), (3.2, 7.4), (2.5, 9.0), (1.4, 10.0), (0, 10.4)], (0, -0.4, 0), "yellow", 18)
    d.lathe([(3.42, 5.2), (3.58, 5.3), (3.58, 5.9), (3.42, 6.0)], (0, -0.4, 0), "white", 18, caps=False)
    d.box((3.0, 1.2, 1.6), (0, 2.4, 7.4), "dark", rot=(-8, 0, 0), bevel=0.2)
    dg.box((2.2, 0.15, 0.7), (0, 3.02, 7.45), "white", rot=(-8, 0, 0), bevel=0)
    for s in (-1, 1):
        across(d, [(1.0, 0), (1.0, 2.2), (1.3, 2.3), (1.3, 2.7)] if s > 0 else [(1.3, -2.7), (1.3, -2.3), (1.0, -2.2), (1.0, 0)], (s * 2.6, 0, 7.0), "steel", 14)
        d.lathe([(1.5, 2.4), (1.5, 5.0), (1.2, 5.3), (0, 5.3)], (s * 2.9, -4.0, 0), "dark", 14)
        d.lathe([(1.52, 3.2), (1.64, 3.3), (1.64, 3.8), (1.52, 3.9)], (s * 2.9, -4.0, 0), "hazard", 14, caps=False)
    e, eg = Prop("TwinWhirlGun"), Prop("TwinWhirlGun_Glow")
    for s in (-1, 1):
        x = s * 6.4
        along(e, [(1.2, -4.4), (1.8, -4.2), (2.1, -3.4), (2.1, 1.6), (1.8, 2.1), (0, 2.1)], (x, 0, 0), "yellow", 18)
        along(e, [(2.12, -1.0), (2.28, -0.9), (2.28, 0.2), (2.12, 0.3)], (x, 0, 0), "white", 18, caps=False)
        along(eg, [(2.1, 1.2), (2.2, 1.25), (2.2, 1.6), (2.0, 1.75)], (x, 0, 0), "white", 18, caps=False)
        e.box((1.6, 4.0, 1.4), (x, -1.2, 2.4), "gun", bevel=0.2)
        e.pipe([(x, -4.0, 0.6), (s * 5.4, -5.2, -0.6), (s * 3.8, -5.0, -1.8)], 0.6, "brass", 8)
    across(e, [(0.9, -5.0), (0.9, 5.0)], (0, 0, 0), "steel", 12)

    # 3: a white eye on top that never blinks, and ten barrels a side.
    f, fg = Prop("StormTop"), Prop("StormTop_Glow")
    f.lathe([(7.0, 2.6), (7.0, 3.2), (5.8, 3.8), (0, 3.8)], (0, 0, 0), "gun", 24)
    f.hull(both(((2.6, 3.4, 3.6), (3.4, 2.2, 3.6), (3.4, -4.4, 3.6), (2.4, -5.2, 3.6), (2.3, 2.2, 12.4), (2.8, 1.4, 12.0), (2.8, -3.2, 12.0), (2.2, -3.8, 12.2))), "yellow", 0.25)
    f.lathe([(2.6, 12.2), (2.9, 12.8), (2.9, 15.6), (2.6, 17.2), (1.7, 18.4), (0, 18.9)], (0, -0.8, 0), "white", 20)
    f.lathe([(2.92, 12.9), (3.05, 13.0), (3.05, 13.4), (2.92, 13.5)], (0, -0.8, 0), "gun", 20, caps=False)
    fg.lathe([(2.92, 14.6), (3.02, 14.7), (3.02, 15.1), (2.92, 15.2)], (0, -0.8, 0), "white", 20, caps=False)
    f.box((2.6, 0.9, 1.8), (0, 2.6, 10.4), "dark", rot=(-6, 0, 0), bevel=0.2)
    fg.box((1.9, 0.12, 0.9), (0, 3.08, 10.4), "white", rot=(-6, 0, 0), bevel=0)
    for s in (-1, 1):
        across(f, [(1.5, 0), (1.5, 1.4), (1.9, 1.5), (1.9, 2.0)] if s > 0 else [(1.9, -2.0), (1.9, -1.5), (1.5, -1.4), (1.5, 0)], (s * 2.9, 0, 9.0), "steel", 16)
        # Drums of rounds as big as a car.
        f.lathe([(2.6, 3.4), (2.6, 8.4), (2.2, 8.9), (0, 8.9)], (s * 4.2, -5.6, 0), "dark", 18)
        for z in (4.4, 6.6):
            f.lathe([(2.62, z), (2.8, z + 0.1), (2.8, z + 0.7), (2.62, z + 0.8)], (s * 4.2, -5.6, 0), "yellow", 18, caps=False)
        fg.box((0.4, 0.2, 2.6), (s * 1.6, -5.0, 7.6), "white", rot=(8, 0, 0), bevel=0)
    f.box((4.4, 0.4, 1.6), (0, 3.4, 5.4), "hazard", bevel=0.08)
    g, gg = Prop("StormGun"), Prop("StormGun_Glow")
    for s in (-1, 1):
        x = s * 7.6
        along(g, [(1.6, -5.4), (2.5, -5.0), (2.9, -4.0), (2.9, 1.8), (2.6, 2.6), (0, 2.6)], (x, 0, 0), "yellow", 20)
        along(g, [(2.92, -2.4), (3.14, -2.2), (3.14, -0.6), (2.92, -0.4)], (x, 0, 0), "white", 20, caps=False)
        along(gg, [(2.9, 1.0), (3.05, 1.1), (3.05, 1.6), (2.9, 1.7)], (x, 0, 0), "white", 20, caps=False)
        g.box((2.2, 5.0, 1.6), (x, -1.4, 3.2), "gun", bevel=0.25)
        for i in range(4):
            g.box((1.6, 0.4, 0.4), (x, -3.2 + i * 1.1, 4.1), "dark", bevel=0.05)
        g.pipe([(x, -4.8, 1.0), (s * 7.0, -6.6, 0.8), (s * 5.4, -6.8, 0.2)], 0.85, "brass", 8)
    across(g, [(1.3, -5.2), (1.3, 5.2)], (0, 0, 0), "steel", 14)
    h = Prop("StormBarrels")
    cluster(h, 10, 1.75, 0.42, 11.5, "brass")
    return [a, b, c, d, dg, e, eg, f, fg, g, gg, h]


def cannons():
    """Red. Artillery: a howitzer on wheels, a long gun in a house, and a machine that feeds itself."""
    # 1
    a = Prop("HowitzerTop")
    for s in (-1, 1):
        x = s * 5.0
        across(a, [(2.5, -0.65), (2.95, -0.6), (3.1, -0.3), (3.1, 0.3), (2.95, 0.6), (2.5, 0.65)], (x, 1.0, 4.3), "rubber", 22, caps=False)
        across(a, [(0, -0.7), (0.7, -0.7), (0.8, -0.35), (2.5, -0.35), (2.5, 0.35), (0.8, 0.35), (0.7, 0.7), (0, 0.7)], (x, 1.0, 4.3), "red", 22)
        for i in range(8):
            t = i * math.pi / 4
            for q in (-1, 1):
                a.lathe([(0.42, 0), (0.42, 0.08), (0, 0.08)], (x + q * 0.33, 1.0 + 1.6 * math.cos(t), 4.3 + 1.6 * math.sin(t)), "dark", 8, rot=(0, q * 90, 0))
        # The legs it braces itself with, spread behind.
        a.hull([(s * u + e_, y, z + d) for e_ in (-0.45, 0.45) for d in (-0.5, 0.5) for u, y, z in ((1.6, -0.6, 4.4), (4.6, -10.6, 1.4))], "red", 0.1)
        a.box((0.4, 2.2, 1.9), (s * 4.75, -11.0, 0.95), "steel", rot=(18, 0, 0), bevel=0.06)
        a.box((1.7, 0.4, 1.6), (s * 4.75, -11.4, 0.9), "gun", rot=(18, 0, 0), bevel=0.08)
        a.box((1.1, 1.4, 0.9), (s * 3.4, -6.6, 2.9), "hazard", rot=(17, 0, s * -17), bevel=0.06)
        # Its shield, in two leaves either side of the barrel.
        a.hull([(s * x_, y, z) for x_, y, z in ((1.35, 3.0, 3.2), (3.8, 2.5, 3.0), (4.4, 2.2, 6.6), (3.8, 1.4, 9.4), (1.35, 1.9, 9.8), (1.35, 3.4, 3.2), (3.9, 2.9, 3.0), (4.5, 2.6, 6.6), (3.9, 1.8, 9.4), (1.35, 2.3, 9.8))], "red", 0.1)
        a.box((1.8, 0.2, 0.55), (s * 2.7, 2.5, 7.8), "white", rot=(14, 0, s * -8), bevel=0.04)
        a.hull([(s * x_, y, z) for x_ in (1.0, 1.7) for y, z in ((-1.8, 4.0), (1.8, 4.0), (0.8, 7.0), (-0.8, 7.0))], "gun", 0.1)
    across(a, [(0.6, -4.6), (0.6, 4.6)], (0, 1.0, 4.3), "steel", 10)
    a.lathe([(3.4, 1.2), (3.4, 1.7), (1.8, 2.4), (1.6, 4.0), (0, 4.0)], (0, 0, 0), "gun", 16)
    b = Prop("HowitzerCradle")
    b.box((1.7, 8.4, 0.9), (0, 1.6, -1.2), "gun", bevel=0.14)
    along(b, [(0.5, -2.2), (0.55, -2.0), (0.55, 5.8), (0.35, 6.0), (0, 6.0)], (0, 0, 1.35), "steel", 10)
    across(b, [(0.8, -1.5), (0.8, 1.5)], (0, 0, 0), "brass", 12)
    b.lathe([(1.0, 0), (1.0, 0.25), (0.25, 0.3), (0.25, 0.6), (0, 0.6)], (1.6, -1.6, -0.4), "brass", 12, rot=(0, 90, 0))
    c = Prop("HowitzerBarrel")
    c.box((2.1, 2.4, 2.1), (0, -3.4, 0), "dark", bevel=0.2)
    c.box((1.3, 0.5, 1.4), (0, -4.8, 0), "steel", bevel=0.1)
    along(c, [(1.0, -2.4), (1.0, 3.0), (0.86, 3.3), (0.7, 12.2), (0.74, 12.4), (1.15, 12.5), (1.15, 13.3), (0.76, 13.4), (0.76, 13.9), (1.15, 14.0), (1.15, 14.9), (0.55, 15.0), (0.5, 13.6), (0, 13.6)], (0, 0, 0), "gun", 16)
    along(c, [(0.84, 7.2), (0.96, 7.3), (0.96, 8.5), (0.84, 8.6)], (0, 0, 0), "white", 16, caps=False)

    # 2
    d, dg = Prop("LongGunTop"), Prop("LongGunTop_Glow")
    d.lathe([(6.6, 1.6), (6.6, 2.3), (5.8, 2.8), (0, 2.8)], (0, 0, 0), "gun", 24)
    for s in (-1, 1):
        # A house with a slot down the middle for the gun.
        d.hull([(s * x, y, z) for x, y, z in ((1.5, 5.4, 2.8), (4.2, 4.8, 2.8), (5.8, 2.0, 2.8), (5.8, -5.6, 2.8), (1.5, -5.6, 2.8), (1.5, 3.2, 9.6), (3.4, 2.8, 9.4), (4.7, 1.0, 9.2), (4.7, -5.0, 9.0), (1.5, -5.0, 9.4))], "red", 0.25)
        d.hull([(s * x, y, z) for x, y, z in ((5.75, 1.6, 3.6), (5.75, -4.4, 3.6), (4.95, 0.8, 8.2), (4.95, -4.2, 8.2), (6.15, 1.4, 3.7), (6.15, -4.2, 3.7), (5.3, 0.7, 8.0), (5.3, -4.0, 8.0))], "white", 0.08)
        dg.box((0.2, 3.6, 0.4), (s * 6.0, -1.6, 4.6), "white", rot=(0, s * -10, 0), bevel=0)
        d.box((2.6, 0.3, 0.7), (s * 3.0, 4.55, 4.4), "hazard", rot=(17, 0, s * -13), bevel=0.05)
        for i in range(3):
            d.lathe([(0.5, 0), (0.5, 2.4), (0.36, 3.0), (0, 3.7)], (s * (2.0 + i * 1.25), -6.3, 3.2), "brass", 10)
        d.box((4.2, 1.5, 0.5), (s * 3.3, -6.3, 3.0), "gun", bevel=0.1)
    d.box((3.2, 8.0, 0.6), (0, -1.2, 9.4), "gun", bevel=0.12)
    d.lathe([(1.4, 9.0), (1.45, 9.9), (1.1, 10.2), (0, 10.3)], (3.0, -2.4, 0), "gun", 14)
    d.box((1.4, 1.4, 1.1), (-3.0, 0.6, 9.9), "dark", bevel=0.14)
    dg.box((1.0, 0.1, 0.5), (-3.0, 1.34, 9.95), "white", bevel=0)
    e = Prop("LongGunCradle")
    across(e, [(1.6, -1.4), (1.6, 1.4)], (0, 0, 0), "gun", 16)
    e.box((2.7, 5.6, 2.9), (0, 3.4, 0), "gun", bevel=0.35, taper=(0.86, 1))
    for s in (-1, 1):
        along(e, [(0.55, 2.0), (0.55, 9.2), (0.38, 9.4), (0, 9.4)], (s * 0.85, 0, 1.55), "steel", 10)
        along(e, [(0.57, 7.6), (0.7, 7.7), (0.7, 8.4), (0.57, 8.5)], (s * 0.85, 0, 1.55), "brass", 10, caps=False)
    g = Prop("LongGunBarrel")
    along(g, [(1.25, -2.0), (1.25, 7.0), (1.05, 7.3), (0.92, 15.0), (1.35, 15.4), (1.45, 16.0), (1.45, 18.0), (1.35, 18.6), (0.86, 19.0), (0.76, 25.4), (1.4, 25.6), (1.5, 27.0), (0.84, 27.1), (0.84, 27.7), (1.5, 27.8), (1.4, 29.4), (0.62, 29.5), (0.56, 27.8), (0, 27.8)], (0, 0, 0), "gun", 18)
    along(g, [(1.47, 16.6), (1.56, 16.7), (1.56, 17.3), (1.47, 17.4)], (0, 0, 0), "red", 18, caps=False)
    along(g, [(1.0, 10.4), (1.14, 10.5), (1.12, 12.0), (0.98, 12.1)], (0, 0, 0), "white", 18, caps=False)

    # 3
    h, hg = Prop("AutoCannonTop"), Prop("AutoCannonTop_Glow")
    h.lathe([(7.4, 2.6), (7.4, 3.4), (6.4, 4.0), (0, 4.0)], (0, 0, 0), "gun", 24)
    for s in (-1, 1):
        h.hull([(s * x, y, z) for x, y, z in ((3.4, 5.8, 3.8), (5.6, 4.6, 3.8), (6.6, -6.0, 3.8), (3.4, -7.0, 3.8), (3.4, 2.6, 13.0), (4.8, 2.0, 12.6), (5.2, -3.2, 12.2), (3.4, -3.8, 12.8))], "red", 0.28)
        h.hull([(s * x, y, z) for x, y, z in ((6.1, 3.0, 5.0), (6.6, -4.8, 5.0), (5.1, 1.4, 11.2), (5.45, -2.8, 11.0), (6.55, 2.7, 5.1), (7.05, -4.5, 5.1), (5.5, 1.2, 11.0), (5.85, -2.6, 10.8))], "white", 0.1)
        for i in range(3):
            hg.box((0.2, 1.0, 2.6 - i * 0.4), (s * 6.55, 1.0 - i * 1.7, 7.6), "white", rot=(0, s * -11, 0), bevel=0)
        across(h, [(2.0, -0.4), (2.0, 0.6), (1.2, 0.9), (0, 0.9)] if s > 0 else [(0, -0.9), (1.2, -0.9), (2.0, -0.6), (2.0, 0.4)], (s * 5.1, 0, 10.4), "brass", 16)
        h.box((2.2, 0.35, 1.4), (s * 4.5, 5.1, 5.4), "hazard", rot=(20, 0, s * -24), bevel=0.05)
        # The lift that brings shells up from below.
        h.box((1.8, 1.6, 6.4), (s * 4.6, -7.2, 6.8), "gun", bevel=0.18)
        for i in range(4):
            h.lathe([(0.42, 0), (0.42, 1.0), (0.3, 1.3), (0, 1.6)], (s * 4.6, -8.1, 4.4 + i * 1.6), "brass", 8, rot=(0, s * 90, 0))
    k, kg = Prop("AutoCannonCradle"), Prop("AutoCannonCradle_Glow")
    across(k, [(2.0, -3.2), (2.0, 3.2)], (0, 0, 0), "gun", 18)
    k.box((4.6, 11.0, 4.2), (0, 3.2, 0), "red", bevel=0.4, taper=(0.86, 1))
    k.box((3.2, 8.6, 0.9), (0, 3.0, 2.3), "gun", bevel=0.2)
    for i in range(5):
        k.box((2.6, 0.7, 0.5), (0, 0.4 + i * 1.3, 2.85), "dark", rot=(26, 0, 0), bevel=0.05)
    for s in (-1, 1):
        k.box((0.25, 8.0, 1.0), (s * 2.3, 3.4, 0.6), "white", bevel=0.05)
        kg.box((0.2, 6.6, 0.35), (s * 2.36, 3.6, -0.6), "white", bevel=0)
        along(k, [(0.75, 6.0), (0.75, 14.2), (0.5, 14.5), (0, 14.5)], (s * 1.55, 0, -1.7), "steel", 12)
        along(k, [(0.77, 12.6), (0.95, 12.7), (0.95, 13.6), (0.77, 13.7)], (s * 1.55, 0, -1.7), "brass", 12, caps=False)
    k.box((3.4, 1.0, 3.2), (0, -2.7, 0), "gun", bevel=0.3)
    m, mg = Prop("AutoCannonBarrel"), Prop("AutoCannonBarrel_Glow")
    along(m, [(1.7, 6.0), (1.7, 15.0), (1.35, 15.4), (1.15, 27.0), (1.05, 34.0), (1.75, 34.3), (1.85, 35.5), (1.1, 35.6), (1.1, 36.2), (1.85, 36.3), (1.85, 37.5), (1.1, 37.6), (1.1, 38.2), (1.85, 38.3), (1.75, 39.8), (0.85, 40.0), (0.75, 38.0), (0, 38.0)], (0, 0, 0), "gun", 20)
    for i in range(9):
        # A spring round the sleeve, to throw it forward again.
        along(m, [(1.7, 8.9 + i * 0.68), (2.05, 9.0 + i * 0.68), (2.05, 9.24 + i * 0.68), (1.7, 9.34 + i * 0.68)], (0, 0, 0), "brass", 18, caps=False)
    for y in (18.0, 22.5, 27.0):
        along(m, [(1.2, y), (1.62, y + 0.15), (1.62, y + 1.0), (1.2, y + 1.15)], (0, 0, 0), "steel", 18, caps=False)
        along(mg, [(1.2, y + 1.2), (1.5, y + 1.25), (1.5, y + 1.6), (1.2, y + 1.65)], (0, 0, 0), "white", 18, caps=False)
    along(m, [(1.26, 30.0), (1.4, 30.1), (1.38, 32.0), (1.2, 32.1)], (0, 0, 0), "red", 18, caps=False)
    # Six shells in a wheel at its back. It clicks round one at a time.
    q = Prop("AutoCannonDrum")
    along(q, [(0, 0), (2.7, 0), (2.9, 0.2), (2.9, 0.9), (2.7, 1.1), (1.0, 1.1), (1.0, 3.5), (2.7, 3.5), (2.9, 3.7), (2.9, 4.2), (2.7, 4.4), (0, 4.4)], (0, 0, 0), "dark", 18)
    for i in range(6):
        t = i * math.pi / 3
        along(q, [(0, -0.35), (0.7, -0.35), (0.78, -0.2), (0.78, 4.0), (0.6, 4.9), (0, 5.6)], (1.95 * math.cos(t), 0, 1.95 * math.sin(t)), "brass", 10)
    return [a, b, c, d, dg, e, g, h, hg, k, kg, m, mg, q]


def missile_tip(p, at, r, lying=True):
    """The front of a missile, looking out of its tube."""
    turn = along if lying else p.lathe
    shape = [(r, 0), (r, 0.5), (r * 0.8, 1.1), (r * 0.42, 1.8), (0, 2.2)]
    band = [(r * 1.01, 0.1), (r * 1.07, 0.15), (r * 1.07, 0.45), (r * 1.01, 0.5)]
    if lying:
        along(p, shape, at, "red", 10); along(p, band, at, "white", 10, caps=False)
    else:
        p.lathe(shape, at, "red", 10); p.lathe(band, at, "white", 10, caps=False)


def tubes(p, spots, r, back, front):
    """Open pipes with a missile in each."""
    for x, z in spots:
        along(p, [(r * 0.55, back), (r, back + 0.3), (r, front), (r * 0.84, front), (r * 0.84, front - 1.6), (0, front - 1.6)], (x, 0, z), "gun", 14)
        missile_tip(p, (x, front - 1.9, z), r * 0.66)


def launchers():
    """White. Two pods on a post, a rack of eight, and a block of cells sunk in the ground."""
    # 1
    a = Prop("PodTop")
    a.lathe([(3.8, 1.2), (3.8, 1.8), (2.6, 2.4), (1.9, 3.4), (1.7, 7.4), (2.3, 7.8), (2.3, 8.2), (0, 8.2)], (0, 0, 0), "gun", 16)
    a.lathe([(1.92, 4.4), (2.1, 4.5), (2.05, 5.6), (1.85, 5.7)], (0, 0, 0), "hazard", 16, caps=False)
    yoke(a, 1.9, 7.8, 9.6, "white", 0.7, 1.7)
    for t in (45, 135, 225, 315):
        c_, s_ = math.cos(math.radians(t)), math.sin(math.radians(t))
        a.pipe([(5.0 * c_, 5.0 * s_, 1.3), (1.7 * c_, 1.7 * s_, 5.0)], 0.32, "steel", 6)
    b = Prop("PodLauncher")
    across(b, [(0.85, -3.6), (0.85, 3.6)], (0, 0, 0), "steel", 12)
    b.box((2.4, 3.6, 2.2), (0, 0.2, 0.2), "gun", bevel=0.25)
    b.box((1.5, 0.12, 0.8), (0, 2.04, 0.5), "lens", bevel=0)
    for s in (-1, 1):
        x = s * 4.7
        b.box((2.9, 8.0, 5.2), (x, 0.0, 0), "white", bevel=0.35)
        b.box((3.0, 0.7, 5.3), (x, 2.4, 0), "orange", bevel=0.08)
        tubes(b, [(x, 1.25), (x, -1.25)], 1.12, -5.2, 4.8)
        b.hull([(x + d, y, z) for d in (-0.12, 0.12) for y, z in ((-3.8, 2.5), (-1.4, 2.5), (-4.4, 4.2), (-3.4, 4.2))], "orange", 0)

    # 2
    c, cg = Prop("RackTop"), Prop("RackTop_Glow")
    c.lathe([(6.2, 1.6), (6.2, 2.3), (5.2, 2.8), (0, 2.8)], (0, 0, 0), "gun", 22)
    for s in (-1, 1):
        c.hull([(s * x, y, z) for x, y, z in ((2.2, 3.4, 2.7), (4.0, 2.8, 2.7), (4.0, -4.6, 2.7), (2.2, -5.2, 2.7), (2.4, 0.6, 8.6), (3.6, 0.5, 8.4), (3.6, -2.4, 8.4), (2.4, -2.6, 8.6))], "white", 0.2)
        c.box((0.2, 2.6, 1.0), (s * 4.02, -1.2, 4.6), "orange", rot=(0, s * -3, 0), bevel=0.04)
        cg.box((0.2, 2.2, 0.3), (s * 4.0, -1.2, 6.2), "white", rot=(0, s * -3, 0), bevel=0)
        # Rams that tip the rack.
        c.pipe([(s * 1.1, 3.6, 3.0), (s * 1.1, 2.6, 6.4)], 0.5, "steel", 8)
        c.pipe([(s * 1.1, 2.9, 5.4), (s * 1.1, 2.2, 7.6)], 0.32, "brass", 8)
    c.box((3.6, 3.0, 3.4), (0, -4.2, 4.4), "gun", bevel=0.25)
    c.box((2.6, 0.14, 1.0), (0, -5.74, 5.0), "lens", bevel=0)
    d, dg = Prop("RackLauncher"), Prop("RackLauncher_Glow")
    d.box((13.2, 9.6, 6.4), (0, 0.4, 1.0), "white", bevel=0.45)
    for y in (-2.8, 3.6):
        d.box((13.4, 0.9, 6.6), (0, y, 1.0), "orange", bevel=0.1)
    d.box((13.0, 0.6, 1.0), (0, 0.4, 4.4), "gun", bevel=0.12)
    tubes(d, [(x, z) for x in (-4.8, -1.6, 1.6, 4.8) for z in (-0.6, 2.6)], 1.42, -5.8, 6.0)
    for s in (-1, 1):
        dg.box((0.2, 4.6, 0.35), (s * 6.64, 0.4, 1.0), "white", bevel=0)
        d.box((0.5, 5.6, 1.4), (s * 6.5, 0.4, 2.8), "gun", bevel=0.12)
    # A dish that looks for things to shoot at.
    d.pipe([(0, -1.0, 4.6), (0, -1.0, 6.4)], 0.4, "steel", 8)
    d.lathe([(0.5, 0), (1.5, 0.35), (2.4, 1.1), (2.55, 1.05), (1.5, 0.1), (0.5, -0.3), (0, -0.3)], (0, -1.0, 7.6), "gun", 18, rot=(-78, 0, 0), caps=False)
    dg.lathe([(0, 1.9), (0.3, 1.6), (0, 1.3)], (0, -1.0, 7.6), "white", 8, rot=(-78, 0, 0))
    d.pipe([(0, -1.0, 7.6), (0, 0.5, 7.95)], 0.12, "steel", 5)

    # 3: hatches in a deck. The missiles stand on end under them.
    e, eg = Prop("SiloBlock"), Prop("SiloBlock_Glow")
    e.hull(both(((11.0, 9.6, 0), (11.0, -9.6, 0), (9.6, 11.0, 0), (9.6, -11.0, 0), (10.6, 9.2, 1.4), (10.6, -9.2, 1.4), (9.2, 10.6, 1.4), (9.2, -10.6, 1.4))), "gun", 0.2)
    # Walls round a well, so the cells are really open.
    for s in (-1, 1):
        e.hull([(s * x, y, z) for x, y, z in ((6.4, 9.0, 1.2), (9.2, 9.0, 1.2), (6.4, -9.0, 1.2), (9.2, -9.0, 1.2), (6.4, 8.6, 8.0), (7.9, 8.6, 8.0), (6.4, -8.6, 8.0), (7.9, -8.6, 8.0))], "white", 0.25)
        e.hull([(x, s * y, z) for x in (-6.6, 6.6) for y, z in ((7.4, 1.2), (9.6, 1.2), (7.4, 8.0), (8.7, 8.0))], "white", 0.25)
        for y in (-5.4, -1.8, 1.8, 5.4):
            e.box((0.5, 1.9, 3.0), (s * 8.72, y, 4.2), "gun", rot=(0, s * -11, 0), bevel=0.12)
            eg.box((0.2, 1.2, 0.4), (s * 8.56, y, 6.6), "white", rot=(0, s * -11, 0), bevel=0)
        e.box((12.0, 0.4, 1.3), (0, s * 9.42, 3.0), "hazard", rot=(s * 8, 0, 0), bevel=0.06)
        e.box((7.0, 0.35, 1.1), (0, s * 9.05, 6.0), "orange", rot=(s * 8, 0, 0), bevel=0.05)
    e.box((13.0, 15.0, 0.6), (0, 0, 3.0), "dark", bevel=0)
    e.box((1.2, 15.0, 5.0), (0, 0, 5.6), "gun", bevel=0.1)
    for y in (-3.7, 0, 3.7):
        e.box((13.0, 0.7, 5.0), (0, y, 5.6), "gun", bevel=0.1)
    for s in (-1, 1):
        for y in (-5.55, -1.85, 1.85, 5.55):
            missile_tip(e, (s * 3.5, y, 5.2), 1.05, lying=False)
            e.lathe([(1.05, 3.2), (1.05, 5.2)], (s * 3.5, y, 0), "white", 10)
            ring(eg, 1.62, (s * 3.5, y, 7.3), 0.12, "white", 4, 14)
    # The mast: it finds the kaiju for them.
    e.box((2.0, 2.0, 8.0), (-8.6, -8.4, 5.0), "gun", bevel=0.25, taper=(0.7, 0.7))
    e.lathe([(1.5, 9.0), (1.7, 9.4), (1.7, 11.0), (1.2, 12.2), (0, 12.7)], (-8.6, -8.4, 0), "white", 14)
    eg.lathe([(1.72, 9.8), (1.8, 9.85), (1.8, 10.3), (1.72, 10.35)], (-8.6, -8.4, 0), "white", 14, caps=False)
    # A lid, hinged along its outer edge. It lies shut from x = 0 inwards.
    f = Prop("SiloHatch")
    f.box((5.3, 3.3, 0.6), (-2.75, 0, 0.1), "white", bevel=0.14)
    f.box((3.6, 1.9, 0.25), (-2.75, 0, 0.5), "orange", bevel=0.08)
    for y in (-1.1, 1.1):
        f.box((0.9, 0.6, 0.8), (-0.1, y, 0.1), "steel", bevel=0.1)
    return [a, b, c, cg, d, dg, e, eg, f]


# Where each part of a gun goes when it stands still, as GunShape in the game has it:
# the axle's height, then what hangs on it and how far from it.
BATTERY = {
    "SentryTop": ("GunBaseA", 7.0, {"SentryGun": [(0, 0, 0)]}),
    "TwinTop": ("GunBaseB", 7.4, {"TwinGun": [(0, 0, 0)]}),
    "FlakTop": ("GunBaseC", 8.4, {"FlakGun": [(0, 0, 0)]}),
    "WhirlTop": ("GunBaseA", 7.6, {"WhirlGun": [(0, 0, 0)], "WhirlBarrels": [(0, 1.8, 0)]}),
    "TwinWhirlTop": ("GunBaseB", 7.0, {"TwinWhirlGun": [(0, 0, 0)], "WhirlBarrels": [(-6.4, 2.1, 0, 1.3), (6.4, 2.1, 0, 1.3)]}),
    "StormTop": ("GunBaseC", 9.0, {"StormGun": [(0, 0, 0)], "StormBarrels": [(-7.6, 2.6, 0), (7.6, 2.6, 0)]}),
    "HowitzerTop": ("GunBaseA", 6.6, {"HowitzerCradle": [(0, 0, 0)], "HowitzerBarrel": [(0, 0, 0)]}),
    "LongGunTop": ("GunBaseB", 6.4, {"LongGunCradle": [(0, 0, 0)], "LongGunBarrel": [(0, 0, 0)]}),
    "AutoCannonTop": ("GunBaseC", 10.4, {"AutoCannonCradle": [(0, 0, 0)], "AutoCannonBarrel": [(0, 0, 0)], "AutoCannonDrum": [(0, -7.0, 0)]}),
    "PodTop": ("GunBaseA", 9.6, {"PodLauncher": [(0, 0, 0)]}),
    "RackTop": ("GunBaseB", 8.8, {"RackLauncher": [(0, 0, 0)]}),
    "SiloBlock": (None, 7.9, {"SiloHatch": [(s * 6.3, y, 0, 1, 0 if s > 0 else 180) for s in (-1, 1) for y in (-5.55, -1.85, 1.85, 5.55)]}),
}


def battery_places(places):
    """Every gun put together, a row for each kind and a column for each tier."""
    for i, (top, (base, axle, hung)) in enumerate(BATTERY.items()):
        x, y, turn = (i % 3) * 34 - 34, (i // 3) * -46 + 60, math.radians(-35)
        put = lambda u, v, w, k=1, a=0: (x + u * math.cos(turn) - v * math.sin(turn), y + u * math.sin(turn) + v * math.cos(turn), w, k, math.degrees(turn) + a)
        if base:
            places.setdefault(base, []).append(put(0, 0, 0))
        places[top] = put(0, 0, 0)
        for name, spots in hung.items():
            for u, v, w, *more in spots:
                places.setdefault(name, []).append(put(u, v, w + axle, *more))


MAKERS = {"battery": (gun_bases, machine_guns, miniguns, cannons, launchers), "brood": (zapling, cragling, snapling, grown), "wild": (deer, heart_tree, great_lily, old_stones, sunken_fleet, coral_arch, anemone), "power": (power_station,), "forms": (forms,), "landmarks": (island_cores, town_landmarks, deep_cores_two), "stones": (reef_stones,), "reef": (dome, sea_gate, corals, kelp, sea_rocks, shipwreck, habitats, deep_cores), "subs": (screw, sea_bus, sea_hawk, sea_scout, sea_manta), "fleet": (skylark, gunship, blades, drone, tank, turrets), "yard": (guns, maple), "wildlife": (bird, fishes, turtle, ray, jelly, whale), "harbour": (cargo_ship, dock_crane, tug, yacht, lighthouse, buoy), "lobby": (gate, scope, seats, screen), "props": (jetpack, rumbler, stormwing, stand, wreck, pad, board, button), "weapons": (blaster, longshot, launcher), "pointer": (designator,), "arsenal": (buggy, gun_armour, growths, bomber), "site": (haul_truck, excavator, rock_crusher, rock_piles)}

# How much of the sheet each stud of a prop gets.
DENSITY = {"AutoCannonBarrel": 0.75, "AutoCannonCradle": 0.75, "AutoCannonDrum": 0.75, "AutoCannonTop": 0.75, "FlakGun": 0.75, "FlakTop": 0.75, "GunBaseA": 0.5, "GunBaseB": 0.5, "GunBaseC": 0.5, "HowitzerBarrel": 0.95, "HowitzerCradle": 0.75, "HowitzerTop": 0.75, "LongGunBarrel": 0.75, "LongGunCradle": 0.75, "LongGunTop": 0.75, "PodLauncher": 0.75, "PodTop": 0.75, "RackLauncher": 0.75, "RackTop": 0.75, "SentryGun": 0.95, "SentryTop": 0.75, "SiloBlock": 0.5, "SiloHatch": 0.95, "StormBarrels": 0.75, "StormGun": 0.75, "StormTop": 0.75, "TwinGun": 0.95, "TwinTop": 0.75, "TwinWhirlGun": 0.75, "TwinWhirlTop": 0.75, "WhirlBarrels": 0.95, "WhirlGun": 0.75, "WhirlTop": 0.75, **{f"{k}Form{c}": 0.42 for k in ("Brontide", "Tecton", "Maelgrim") for c in "ABC"}, "Zapling": 1.3, "ZaplingLeg": 1.3, "ZaplingElder": 1.1, "Cragling": 1.0, "CraglingArm": 1.0, "CraglingLeg": 1.0, "CraglingElder": 0.9, "Snapling": 1.1, "SnaplingLeg": 1.1, "SnaplingClaw": 1.1, "SnaplingElder": 1.0, "StormwingElder": 1.0, "RayElder": 1.0, "RumblerElder": 1.0, "Deer": 1.3, "DeerLeg": 1.3, "HeartTree": 0.34, "GreatLily": 0.45, "LilyPads": 0.8, "StandingStone": 0.7, "StoneGate": 0.55, "Flowers": 1.4, "WarshipBow": 0.4, "WarshipStern": 0.4, "CoralArch": 0.45, "GiantAnemone": 0.5, "SmallAnemone": 1.2, "PowerStation": 0.42, "PylonCore": 0.26, "SailCore": 0.24, "ReactorCore": 0.26, "LanternCore": 0.26, "BastionCore": 0.26, "CoolingTower": 0.26, "Radome": 0.4, "DomeFrame": 0.1, "DomePane": 1, "DomeSill": 0.3, "DomeCrown": 0.2, "SeaGate": 0.28, "CoralBranch": 0.8, "CoralFan": 0.8, "CoralBrain": 0.9, "CoralTube": 0.9, "CoralTable": 0.7, "KelpTall": 0.55, "KelpShort": 0.8, "ReefRock": 0.9, "RiftRock": 0.7, "Vent": 0.45, "SeaLamp": 0.8, "Shipwreck": 0.32, "HabPod": 0.6, "LabFoot": 0.45, "LabDrum": 0.36, "LabCap": 0.5, "PearlCore": 0.2, "ForgeCore": 0.2,
           "SeaScrew": 1.0, "SeaBus": 0.8, "SeaHawk": 0.8, "SeaScout": 1.2, "SeaManta": 0.42, "Maple": 0.7, "Skylark": 0.8, "Gunship": 0.8, "HeliBlades": 0.5, "TailBlades": 0.8, "DroneBlades": 1.0, "Drone": 1.2, "TankBody": 0.7, "TankTop": 0.9, "SiegeTop": 0.9, "TankGun": 0.8, "SiegeGun": 0.8, "Bird": 3.0, "BirdWingLeft": 3.0, "BirdWingRight": 3.0, "ReefFish": 3.4, "DartFish": 3.4, "Turtle": 2.0, "Ray": 1.2, "RayWingLeft": 1.2, "RayWingRight": 1.2, "Jelly": 1, "Whale": 0.4, "WhaleTail": 0.4, "ContainerShip": 0.19, "DockCrane": 0.24, "Tug": 0.6, "Yacht": 0.6, "Lighthouse": 0.34, "Buoy": 0.8, "PlayGate": 0.4, "ViewScope": 0.9, "DeckSofa": 0.55, "Planter": 0.7, "DeckLamp": 0.6, "BigScreen": 0.22, "Buggy": 1.0, "BuggyWheel": 1.0, "GunArmour": 0.5, "GunCoils": 0.5, "GrowthFist": 0.8, "GrowthCrystal": 0.8, "GrowthPlate": 0.8, "GrowthCore": 0.8, "GrowthSpur": 0.8, "GrowthRod": 0.7, "HaulTruck": 0.5, "Excavator": 0.5, "RockCrusher": 0.4, "RockPile": 0.4, "CutStone": 0.4, "BrokenSlab": 0.4, "Bomber": 0.4, "Bomb": 0.7, "Blaster": 1.6, "Designator": 1.6, "Longshot": 1.6, "Launcher": 1.3, "Jetpack": 2.5, "Rumbler": 0.95, "Stand": 0.8, "GunWreck": 0.4, "RolePad": 0.5, "InfoBoard": 0.42, "ButtonStand": 0.9, "Stormwing": 0.95, "StormwingWingLeft": 0.7, "StormwingWingRight": 0.7}


# The moon has a file of its own: more materials, more makers, and where they stand for a picture.
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "moon.py")).read(), "moon.py", "exec"))
# So have the two great ships that a laser pointer calls.
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "strike.py")).read(), "strike.py", "exec"))
# And the works, the airfields, the helmets and what there is to find between the cities.
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "works.py")).read(), "works.py", "exec"))
# And the prizes that wait at the finds.
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "relics.py")).read(), "relics.py", "exec"))
# And what makes those places feel lived in.
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "mood.py")).read(), "mood.py", "exec"))
# And the nest a kaiju wakes, with what comes out of it.
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "nest.py")).read(), "nest.py", "exec"))


def material(name, what):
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
    if kind == "cloth":
        c = mix(tone(0.92), tone(1.04), step(big, 0.32, 0.68))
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
    if kind == "ribs":
        # Pressed into upright ridges, the same width on everything.
        s = new("ShaderNodeSeparateXYZ"); link(new("ShaderNodeTexCoord").outputs["Object"], s.inputs[0])
        ridge = step(math_("PINGPONG", math_("ADD", s.outputs[0], s.outputs[1]), 0.8), 0.25, 0.55)
        height = math_("ADD", height, math_("MULTIPLY", ridge, 1.6))
        c = mix(c, tuple(x * 0.62 for x in base[:3]) + (1,), math_("MULTIPLY", math_("SUBTRACT", 1.0, ridge), 0.7))
    if kind == "print":
        # Laid down in rounds by a machine: a soft roll at each, and now and then a darker one.
        s = new("ShaderNodeSeparateXYZ"); link(new("ShaderNodeTexCoord").outputs["Object"], s.inputs[0])
        rounds = math_("MULTIPLY", math_("ADD", s.outputs[2], math_("MULTIPLY", math_("SUBTRACT", big, 0.5), 0.25)), 1.15)
        groove = math_("SUBTRACT", 1.0, step(math_("PINGPONG", rounds, 0.5), 0.0, 0.2))
        height = math_("SUBTRACT", height, math_("MULTIPLY", groove, 1.5))
        c = mix(c, tuple(x * 0.4 for x in base[:3]) + (1,), math_("MULTIPLY", groove, 0.6))
    if kind == "helmet":
        # What a visor shows: the ground, and over it a bright sky. Painted, since nothing up there reflects.
        lift = step(math_("ADD", up.outputs[2], math_("MULTIPLY", math_("SUBTRACT", big, 0.5), 0.3)), -0.12, 0.8)
        c = mix(mix(rgb(under), tone(0.4), step(lift, 0.02, 0.4)), tone(1.0), step(lift, 0.35, 1.0))
        c = mix(c, tuple(x * 0.12 for x in base[:3]) + (1,), grime)
    if kind == "wire":
        # Woven: two sets of strands that cross. Whoever made the mesh has counted the stitches.
        seen = new("ShaderNodeAttribute"); seen.attribute_type, seen.attribute_name = "GEOMETRY", "around"
        s = new("ShaderNodeSeparateXYZ"); link(seen.outputs["Vector"], s.inputs[0])
        strands = [step(math_("PINGPONG", math_(how, s.outputs[1], s.outputs[0]), 0.5), 0.26, 0.36) for how in ("ADD", "SUBTRACT")]
        strand = math_("MAXIMUM", *strands)
        height = math_("ADD", height, math_("MULTIPLY", math_("ADD", *strands), 0.9))
        c = mix(c, tuple(x * 0.12 for x in base[:3]) + (1,), math_("MULTIPLY", math_("SUBTRACT", 1.0, strand), 0.9))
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
    if what == "C":
        e = new("ShaderNodeEmission"); link(c, e.inputs[0]); link(e.outputs[0], final.inputs[0])
    elif what == "mask":
        # Where a car takes its colour: on the paint, and not where that has rubbed off.
        e = new("ShaderNodeEmission"); link(e.outputs[0], final.inputs[0])
        if name == "livery": link(math_("SUBTRACT", 1.0, rub), e.inputs[0])
        else: e.inputs[0].default_value = (0, 0, 0, 1)
    elif what == "R":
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
    bodies = finished()
    painted = [(s, s.material.name) for ob in bodies for s in ob.material_slots]
    for ob in bpy.data.objects:
        ob.hide_render = ob not in bodies
    # Each on its own spot, so they do not shade each other.
    at = 0
    for ob in bodies:
        reach = max(abs(c[0]) for c in ob.bound_box) + 14
        ob.location = (at + reach, 0, 0)
        at += 2 * reach
    scene.render.bake.margin = 0
    import numpy as np

    def baked(what):
        image = bpy.data.images.new("bake", SIZE, SIZE, alpha=True, float_buffer=False)
        image.generated_color = (0, 0, 0, 0)
        if what != "C":
            image.colorspace_settings.name = "Non-Color"
        fresh = {}
        for slot, name in painted:
            if name not in fresh:
                m = fresh[name] = material(name, what)
                n = m.node_tree.nodes.new("ShaderNodeTexImage"); n.image = image; m.node_tree.nodes.active = n
            slot.material = fresh[name]
        for i, ob in enumerate(bodies):
            for x in bpy.data.objects:
                x.select_set(x == ob)
            bpy.context.view_layer.objects.active = ob
            scene.render.bake.use_clear = i == 0
            bpy.ops.object.bake(type="NORMAL" if what == "N" else "EMIT")
            say(what, ob.name)
        # Colour is spread past the edges here: Blender does it one prop at a time, over its neighbours.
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
        return data

    data = baked(job)
    masked = job == "C" and any(name == "livery" for _, name in painted)
    if masked:
        # Never quite nothing: some tools throw away the colour of a pixel that is.
        data[..., 3] = 0.03 + 0.97 * baked("mask")[..., 0]
    final = bpy.data.images.new("final", SIZE, SIZE, alpha=masked)
    final.colorspace_settings.name = "sRGB" if job == "C" else "Non-Color"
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
        n.image.alpha_mode = "CHANNEL_PACKED"
        if data:
            n.image.colorspace_settings.name = "Non-Color"
        elif job == "shots" and n.image.depth == 32:
            # Painted the way the game does it: the object's colour, where the alpha says so.
            tint = t.nodes.new("ShaderNodeMix"); tint.data_type, tint.blend_type = "RGBA", "MULTIPLY"
            own = t.nodes.new("ShaderNodeObjectInfo")
            for a, b in ((n.outputs[1], tint.inputs[0]), (n.outputs[0], tint.inputs[6]), (own.outputs["Color"], tint.inputs[7])):
                t.links.new(a, b)
            return tint.outputs[2]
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
        only = [n for n in os.environ.get("ONLY", "").split(",") if n]  # Just these, for a small change.
        for ob in everything:
            if only and ob.name not in only:
                ob.select_set(False)
                continue
            lo = Vector([min(v.co[i] for v in ob.data.vertices) for i in range(3)])
            hi = Vector([max(v.co[i] for v in ob.data.vertices) for i in range(3)])
            ob.data.transform(Matrix.Translation(-(lo + hi) / 2))
            if ob.name in STREET_SIZES and ob.name != "MoonFactory":
                # What drives in the streets is put down as it comes; all the others are turned round in Studio.
                ob.data.transform(Matrix.Rotation(math.pi, 4, "Z"))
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
        places = {"SeaWave": (0, 0, 0, 1, 0), "PowerStation": (0, 0, 0, 1, 0), "PylonCore": (-150, 0, 0, 1, 0), "SailCore": (-75, 0, 0, 1, 180), "ReactorCore": (0, 0, 0, 1, 0), "LanternCore": (75, 0, 0, 1, 180), "BastionCore": (150, 0, 0, 1, 0), "CoolingTower": (-40, 90, 0, 1, 180), "Radome": (40, 90, 0, 1, 180), "DomeFrame": (0, -300, 0, 0.3, 0), "DomePane": (0, -3000, -900, 0.1, 0), "DomeSill": (-60, -40, 6, 1, 0), "DomeCrown": (90, -90, 10, 0.6, 0), "SeaGate": (0, -50, 0, 1, 0), "CoralBranch": (-34, 20, 0, 1, 0), "CoralFan": (-14, 22, 0, 1, 0), "CoralBrain": (4, 24, 0, 1, 0), "CoralTube": (20, 22, 0, 1, 0), "CoralTable": (38, 20, 0, 1, 0), "KelpTall": (-54, 0, 0, 1, 0), "KelpShort": (54, 20, 0, 1, 0), "ReefRock": (0, 0, 0, 1, 0), "RiftRock": (30, 0, 0, 1, 0), "Vent": (60, -6, 0, 1, 0), "SeaLamp": (-24, 0, 0, 1, 0), "Shipwreck": (-110, -30, 0, 1, 50), "HabPod": (26, -8, 0, 1, 20), "LabFoot": (130, 0, 0, 1, 0), "LabDrum": (130, 0, 13, 1, 0), "LabCap": (130, 0, 53, 1, 0), "PearlCore": (190, -60, 0, 1, 180), "ForgeCore": (-190, -60, 0, 1, 0),
                  "SeaScrew": (0, 30, 5, 1, 0), "SeaBus": (-20, 0, 0, 1, 30), "SeaHawk": (18, -4, 0, 1, -28), "SeaScout": (0, 22, 4, 1, 20), "SeaManta": (0, -40, 22, 1, 25), "Maple": (0, 20, 0, 1, 0), "Skylark": (-20, 0, 0, 1, 30), "Gunship": (16, -6, 0, 1, -25), "HeliBlades": (-20, 0, 12.4, 1, 20), "TailBlades": (0, 30, 6, 1, 60), "Drone": (0, 22, 6, 1, 20), "DroneBlades": (8, 28, 4, 1, 20),
                  "TankBody": (-14, 30, 0, 1, 40), "TankTop": (-14, 30, 6.9, 1, 220), "TankGun": (-26, 40, 2, 1, 90), "SiegeTop": (16, 26, 0, 1, 150), "SiegeGun": (30, 30, 2.2, 1, 90),
                  "Bird": (8, 40, 14, 1.2, 40), "BirdWingLeft": (8, 40, 14, 1.2, 40), "BirdWingRight": (8, 40, 14, 1.2, 40), "ReefFish": (0, 40, 14, 1.6, 60), "DartFish": (-6, 40, 15, 1.6, 100), "Turtle": (12, 34, 7, 1, 50), "Ray": (-12, 30, 8, 1, 30), "RayWingLeft": (-12, 30, 8, 1, 30), "RayWingRight": (-12, 30, 8, 1, 30), "Jelly": (0, 34, 8, 1, 0), "Whale": (0, -14, 12, 1, 70), "WhaleTail": (17.85, -20.5, 12, 1, 70),
                  "ContainerShip": (0, 0, 9, 1, 0), "DockCrane": (90, -20, 0, 1, 0), "Tug": (60, 90, 3.4, 1, 30), "Yacht": (100, 96, 4.4, 1, 60), "Lighthouse": (-80, 50, 5, 1, 0), "Buoy": (30, 110, 2.4, 1, 0),
                  "PlayGate": (0, -8, 0, 1, 0), "ViewScope": (-13, 12, 0, 1, 150), "DeckSofa": (14, 10, 0, 1, -20), "Planter": (24, 4, 0, 1, 0), "DeckLamp": (-22, 6, 0, 1, 20), "BigScreen": (0, -40, 0, 1, 0), "Blaster": (13, 20, 7, 7, 60), "Designator": (0, 20, 7, 7, 60), "Longshot": (0, 12, 17, 5, 60), "Launcher": (-14, 18, 6, 5, 60), "Jetpack": (-14, 10, 4.2, 3.2, 200), "Rumbler": (-5.5, 10, 3.2, 1, 20), "Stand": (6, 7, 0, 1, 0), "ButtonStand": (15, 10, 0, 1, 0),
                  "GunWreck": (-20, -10, 0, 1, 0), "RolePad": (1, -9, 0, 1, 0), "InfoBoard": (21, -10, 0, 1, -8),
                  "Stormwing": (-2, 0, 11, 1, 24), "StormwingWingLeft": (-2, 0, 11, 1, 24), "StormwingWingRight": (-2, 0, 11, 1, 24),
                  "Buggy": (17, 26, 0, 1, 35), "BuggyWheel": (8, 30, 6, 1, 30), "GunArmour": (-14, 14, 0, 0.8, 200), "GunCoils": (-14, 14, 0, 0.8, 200),
                  "GrowthFist": (28, 6, 3, 1, 150), "GrowthCrystal": (18, 4, 2, 1, 0), "GrowthPlate": (8, 8, 5, 1, 90), "GrowthCore": (30, -8, 5, 1, 0), "GrowthSpur": (4, -4, 6, 1, 80), "GrowthRod": (18, -10, 1, 1, 0),
                  "Bomber": (-16, -30, 26, 0.9, -30), "Bomb": (-2, 26, 2, 1, 60),
                  "HaulTruck": (20, -4, 0, 1, 35), "Excavator": (-16, 0, 0, 1, -20), "RockCrusher": (4, -50, 0, 1, 90), "RockPile": (-44, -30, 0, 1, 0), "CutStone": (-2, 16, 0, 1, 20), "BrokenSlab": (44, -40, 0, 1, 0)}
        # Creatures stand in a row on their own legs, young in front and grown behind.
        for x, name, limbs in ((-14, "Zapling", {"Leg": ((-1.0, 0.9, 3.0, 0), (1.0, 0.9, 3.0, 0), (-1.0, -1.5, 3.0, 0), (1.0, -1.5, 3.0, 0))}),
                               (0, "Cragling", {"Arm": ((-3.2, 0.2, 6.6, 0), (3.2, 0.2, 6.6, 0)), "Leg": ((-1.3, -0.4, 2.9, 0), (1.3, -0.4, 2.9, 0))}),
                               (15, "Snapling", {"Leg": tuple((s * 1.9, y, 3.6, a + (180 if s < 0 else 0)) for s in (-1, 1) for y, a in ((0.6, 18 * s), (-0.7, -8 * s), (-1.9, -34 * s))), "Claw": ((-2.6, 1.6, 4.2, 0), (2.6, 1.6, 4.2, 0))})):
            places[name] = [(x, 0, 0, 1, 0), (x, -22, 0, 1.2, 0)]
            places[name + "Elder"] = (x, -22, 0, 1.2, 0)
            for limb, spots in limbs.items():
                places[name + limb] = [(x + u, v, w, 1, a) for u, v, w, a in spots] + [(x + u * 1.2, -22 + v * 1.2, w * 1.2, 1.2, a) for u, v, w, a in spots]
        places.update({"StormwingElder": (-30, 0, 8, 1, 0), "RayElder": (30, 0, 8, 1, 0), "RumblerElder": (44, 0, 6, 1, 0),
                       "Deer": [(-14, 50, 0, 1, 40), (-24, 44, 0, 1, -60)], "DeerLeg": [], "HeartTree": (0, 0, 0, 1, 0), "GreatLily": (110, 0, 0, 1, 0), "LilyPads": (84, 40, 0, 1, 0),
                       "StandingStone": [(-90, 10, 0, 1, 0), (-70, -10, 0, 1, 50)], "StoneGate": (-110, -20, 0, 1, 20), "Flowers": [(-84, 26, 0, 1, 0), (-92, 28, 0, 1, 90)],
                       "WarshipBow": (-20, -130, 0, 1, 200), "WarshipStern": (40, -130, 0, 1, 170), "CoralArch": (130, -120, 0, 1, 0), "GiantAnemone": (190, -20, 0, 1, 0), "SmallAnemone": (170, 4, 0, 1, 0)})
        battery_places(places)
        moon_places(places)
        for x, y, a in ((-14, 50, 40), (-24, 44, -60)):
            t = math.radians(a)
            places["DeerLeg"] += [(x + u * math.cos(t) - v * math.sin(t), y + u * math.sin(t) + v * math.cos(t), 4.3, 1, a) for u in (-0.6, 0.6) for v in (1.6, -2.2)]
        for ob in list(everything):
            spots = places[ob.name.split("_")[0]]
            spots = spots if isinstance(spots, list) else [spots]
            for spot in spots:
                twin = ob if spot is spots[0] else ob.copy()
                if twin is not ob:
                    scene.collection.objects.link(twin)
                twin.location, twin.scale, twin.rotation_euler = spot[:3], (spot[3],) * 3, (0, 0, math.radians(spot[4]))
                twin.color = rgb("%02x%02x%02x" % PAINTS[spot[5]]) if len(spot) > 5 else (1, 1, 1, 1)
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
