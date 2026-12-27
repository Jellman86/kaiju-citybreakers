"""What grows on the sea floor: light shapes for skin.py's picture.

    blender -b -P reef.py -- <folder with Reef.png> <folder to write to>

Each stands on 0 where it is planted and keeps the name and about the size of the one it
took the place of, so that everything already placed fits.
"""
import bpy, sys, os, math, random
from mathutils import Vector, Matrix

ARGS = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = ARGS[0], ARGS[1]
PX = 1 / 1024


def cell(x, y, w, h, edge=2):
    """Left, bottom, right and top on the picture, from pixels counted from its top left."""
    return ((x + edge) * PX, 1 - (y + h - edge) * PX, (x + w - edge) * PX, 1 - (y + edge) * PX)


FAN, KELP = cell(0, 0, 512, 512), cell(512, 0, 256, 1024, 1)
TABLE, BRAIN = cell(768, 0, 256, 256), cell(768, 256, 256, 256)
BARK, SPONGE = cell(768, 512, 256, 256), cell(768, 768, 256, 256)
TUFT, ROCK = cell(0, 512, 512, 256), cell(0, 768, 512, 256)
UP = Vector((0, 0, 1))


class Shape:
    def __init__(self, seed):
        self.points, self.normals, self.uvs, self.faces = [], [], [], []
        self.random = random.Random(seed)

    def grid(self, across, along, place, normal, box, uv=None):
        rows = []
        for j in range(along + 1):
            row = []
            for i in range(across + 1):
                u, v = i / across, j / along
                self.points.append(Vector(place(u, v)))
                self.normals.append(None if normal is None else Vector(normal(u, v)).normalized())
                a, b = uv(u, v) if uv else (u, v)
                self.uvs.append((box[0] + (box[2] - box[0]) * a, box[1] + (box[3] - box[1]) * b))
                row.append(len(self.points) - 1)
            rows.append(row)
        faces = []
        for j in range(along):
            for i in range(across):
                a, b, c, d = rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]
                faces += [(a, b, c), (a, c, d)]
        if normal is None:
            sums = {}
            for a, b, c in faces:
                n = (self.points[b] - self.points[a]).cross(self.points[c] - self.points[a])
                for index in (a, b, c):
                    key = tuple(round(x, 2) for x in self.points[index])
                    sums[key] = sums.get(key, Vector()) + n
            for row in rows:
                for index in row:
                    n = sums.get(tuple(round(x, 2) for x in self.points[index]), UP)
                    self.normals[index] = n.normalized() if n.length > 0 else UP.copy()
        self.faces += faces

    def tube(self, a, b, ra, rb, sides, box, va, vb, turns=1.0):
        way = (b - a).normalized()
        x = way.cross(Vector((0.3, 0.9, 0.1))).normalized()
        y = way.cross(x)
        ring = lambda u: x * math.cos(u * 2 * math.pi) + y * math.sin(u * 2 * math.pi)
        self.grid(sides, 1, lambda u, v: a.lerp(b, v) + ring(u) * (ra + (rb - ra) * v), lambda u, v: ring(u),
                  box, lambda u, v: ((u * turns) % 1.0001, va + (vb - va) * v))

    def build(self, name, material):
        for index, (a, b, c) in enumerate(self.faces):
            flat = (self.points[b] - self.points[a]).cross(self.points[c] - self.points[a])
            if flat.dot(self.normals[a] + self.normals[b] + self.normals[c]) < 0:
                self.faces[index] = (a, c, b)
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.points, [], self.faces)
        layer = mesh.uv_layers.new(name="UVMap")
        for loop in mesh.loops:
            layer.data[loop.index].uv = self.uvs[loop.vertex_index]
        for polygon in mesh.polygons:
            polygon.use_smooth = True
        mesh.normals_split_custom_set_from_vertices(self.normals)
        thing = bpy.data.objects.new(name, mesh)
        thing.data.materials.append(material)
        bpy.context.collection.objects.link(thing)
        return thing


def fan(seed):
    """Two sheets of net across the current, one behind the other."""
    s = Shape(seed)
    for turn, size, dx, dy in ((0.0, 17.5, 0, 0), (0.55, 11.5, 4.6, 1.8), (-0.5, 9.5, -5.2, 1.2)):
        side = Vector((math.cos(turn), math.sin(turn), 0))
        front = Vector((-side.y, side.x, 0))
        bend = s.random.uniform(0.1, 0.2)

        def place(u, v):
            across = (u - 0.5) * 2
            return Vector((dx, dy, -0.5)) + side * (across * size / 2) + UP * (v * size * 0.86) \
                + front * (size * (bend * across * across + 0.16 * v * v))
        s.grid(4, 3, place, lambda u, v: front * 0.8 + UP * 0.5 + side * (u - 0.5), FAN)
    return s


def table(seed):
    """Plates one above another, each a little dished, on one foot."""
    s = Shape(seed)
    r = s.random
    s.tube(Vector((0, 0, -1.5)), Vector((0.6, 0.2, 5.8)), 2.4, 1.3, 6, BARK, 0.02, 0.45)
    s.tube(Vector((0.4, 0, 3.4)), Vector((-3.4, 2, 7.6)), 1.1, 0.7, 5, BARK, 0.1, 0.5)
    for x, y, z, wide, tip in ((1, 0.3, 5.6, 16.5, 0.05), (-3.4, 2.2, 7.8, 10.5, -0.09), (4.2, -2.6, 8.9, 8.4, 0.12)):
        spin = r.uniform(0, 6.28)
        lean = r.uniform(0, 6.28)
        for under in (0, 1):
            def place(u, v):
                a, b = (u - 0.5) * 2, (v - 0.5) * 2
                away = math.hypot(a, b)
                p = Vector((a * math.cos(spin) - b * math.sin(spin), a * math.sin(spin) + b * math.cos(spin), 0)) * wide / 2
                p.z = 0.9 * away ** 2.2 + tip * (p.x * math.cos(lean) + p.y * math.sin(lean)) - under * 0.55 * max(0, 1 - away)
                return p + Vector((x, y, z))
            s.grid(4, 4, place, lambda u, v: UP * (1 if not under else -1) + Vector((u - 0.5, v - 0.5, 0)) * 0.5, TABLE)
    return s


def branch(seed):
    """Staghorn: every branch divides, and turns up towards the light. The tips are pale."""
    s = Shape(seed)
    r = s.random

    def grow(p, way, thick, left):
        long = r.uniform(2.1, 3.3) * (0.7 + 0.1 * left)
        q = p + way * long
        last = left == 0
        s.tube(p, q, thick, thick * (0.35 if last else 0.82), 5 if left > 1 else 4, BARK,
               0.62 if last else 0.05 + 0.08 * (4 - left), 0.98 if last else 0.13 + 0.12 * (4 - left))
        if last:
            return
        for _ in range(3 if left == 4 else 2):
            turn = Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0.25, 0.7))).normalized()
            grow(q - way * 0.15, (way * 0.75 + turn * 0.72 + UP * 0.3).normalized(), thick * 0.8, left - 1)
    for index in range(3):
        a = index * 2.1 + r.uniform(-0.3, 0.3)
        grow(Vector((math.cos(a) * 0.8, math.sin(a) * 0.8, -1.2)),
             Vector((math.cos(a) * 0.75, math.sin(a) * 0.75, 0.85)).normalized(), 0.62, 4)
    return s


def lump(s, x, y, wide, tall, box, tiles, rough, sides=12, rings=5, sink=1.0):
    """A dome with bumps on it. Its picture is wrapped over it from the top, like paper over
    a ball, and laid again and again where that would stretch it."""
    r = s.random
    waves = [(r.randint(1, 4), r.uniform(0, 6.28), r.uniform(0.4, 1), r.uniform(1, 5)) for _ in range(5)]
    aspect = (box[2] - box[0]) / (box[3] - box[1])
    around = [[Vector() for _ in range(sides + 1)] for _ in range(rings + 1)]
    paper = [[(0, 0)] * (sides + 1) for _ in range(rings + 1)]
    for j in range(rings + 1):
        for i in range(sides + 1):
            angle, down = (i % sides) / sides * 2 * math.pi, (1 - j / rings) * math.pi * 0.5
            flat, up = math.sin(down), math.cos(down)
            bump = 1 + rough * sum(w * math.sin(f * angle + o + up * k) for f, o, w, k in waves) / 2.4 * min(1, flat * 1.6)
            around[j][i] = Vector((x + math.cos(angle) * flat * wide * bump, y + math.sin(angle) * flat * wide * bump,
                                   up ** 0.75 * tall * bump - sink))
            far = down / (math.pi / 2) * 0.5 * tiles
            angle = i / sides * 2 * math.pi
            paper[j][i] = (0.5 + math.cos(angle) * far / aspect, 0.5 + math.sin(angle) * far)
    if rough > 0.15:
        for j in range(1, rings):
            for i in range(sides):
                push = Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))) * wide * 0.045
                around[j][i] += push
            around[j][sides] = around[j][0]
    first = len(s.points)
    for j in range(rings):
        for i in range(sides):
            corners = ((j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i))
            for pick in ((0, 1, 2), (0, 2, 3)):
                own = [corners[k] for k in pick]
                if len({tuple(round(v, 4) for v in around[a][b]) for a, b in own}) < 3:
                    continue
                us, vs = [paper[a][b][0] for a, b in own], [paper[a][b][1] for a, b in own]
                shift = [max(min(math.floor(min(t)), 1e9), 0) if max(t) - math.floor(min(t)) <= 1 else min(t) if max(t) - min(t) < 1 else 0 for t in (us, vs)]
                if min(us) < 0 and max(us) <= 0:
                    shift[0] = math.floor(min(us))
                if min(vs) < 0:
                    shift[1] = math.floor(min(vs)) if max(vs) - math.floor(min(vs)) <= 1 else min(vs)
                if min(us) < 0:
                    shift[0] = math.floor(min(us)) if max(us) - math.floor(min(us)) <= 1 else min(us)
                base = len(s.points)
                for (a, b), u, v in zip(own, us, vs):
                    s.points.append(around[a][b].copy())
                    s.normals.append(None)
                    s.uvs.append((box[0] + (box[2] - box[0]) * min(1, u - shift[0]), box[1] + (box[3] - box[1]) * min(1, v - shift[1])))
                s.faces.append((base, base + 1, base + 2))
    sums = {}
    key = lambda p: tuple(round(v, 3) for v in p)
    for a, b, c in s.faces:
        if a >= first:
            n = (s.points[b] - s.points[a]).cross(s.points[c] - s.points[a])
            for index in (a, b, c):
                sums[key(s.points[index])] = sums.get(key(s.points[index]), Vector()) + n
    for index in range(first, len(s.points)):
        n = sums[key(s.points[index])]
        s.normals[index] = n.normalized() if n.length > 0 else UP.copy()


def brain(seed):
    s = Shape(seed)
    lump(s, 0, 0, 5.2, 5.6, BRAIN, 1.0, 0.1, 14, 6)
    lump(s, 4.6, 2.2, 2.8, 3.0, BRAIN, 0.55, 0.1, 10, 4)
    lump(s, -4.2, -2.6, 2.3, 2.3, BRAIN, 0.5, 0.12, 9, 4)
    return s


def tubes(seed):
    """A cluster of sponges, open at the top and dark inside."""
    s = Shape(seed)
    r = s.random
    for index in range(8):
        a, d = index * 2.4, 0.5 + 2.1 * math.sqrt(index / 8)
        foot = Vector((math.cos(a) * d * 0.8, math.sin(a) * d * 0.8, -0.8))
        tall = r.uniform(4.6, 8.8) * (1.1 - d * 0.14)
        way = Vector((math.cos(a) * 0.24 * d / 2, math.sin(a) * 0.24 * d / 2, 1)).normalized()
        thick = r.uniform(0.72, 1.05)
        mid, top = foot + way * tall * 0.5 + Vector((r.uniform(-0.2, 0.2), r.uniform(-0.2, 0.2), 0)), foot + way * tall
        s.tube(foot, mid, thick * 0.72, thick * 0.95, 8, SPONGE, 0.02, 0.45)
        s.tube(mid, top, thick * 0.95, thick * 1.12, 8, SPONGE, 0.45, 0.865)
        # Down inside it.
        before = len(s.points)
        s.tube(top, top - way * 1.6, thick * 1.12, thick * 0.6, 8, SPONGE, 0.9, 0.98)
        for i in range(before, len(s.points)):
            s.normals[i] = (-s.normals[i] + way * 0.4).normalized()
        s.grid(8, 1, lambda u, v: top - way * 1.55 + (way.cross(Vector((0.3, 0.9, 0.1))).normalized() * math.cos(u * 6.2832)
               + way.cross(way.cross(Vector((0.3, 0.9, 0.1))).normalized()) * math.sin(u * 6.2832)) * thick * 0.62 * (1 - v),
               lambda u, v: way, SPONGE, lambda u, v: (u, 0.95))
    return s


def kelp(seed, strands, tall, apart, wide):
    """Ribbons as long as the water is deep, held up by their floats and swept one way."""
    s = Shape(seed)
    r = s.random
    for index in range(strands):
        a, d = index * 2.4 + r.uniform(-0.4, 0.4), apart * math.sqrt((index + 0.3) / strands)
        foot = Vector((math.cos(a) * d, math.sin(a) * d, -0.8))
        high = tall * r.uniform(0.7, 1.04)
        sweep = Vector((r.uniform(0.1, 0.2), r.uniform(-0.06, 0.1), 0)) * high
        wave, phase = r.uniform(0.02, 0.045) * high, r.uniform(0, 6.28)
        lengths = max(0.4, high / (wide * 4))
        start = r.uniform(0, 0.5)
        for face in (0, math.pi / 2):
            turn = a + face + r.uniform(-0.2, 0.2)
            side = Vector((math.cos(turn), math.sin(turn), 0))
            pieces = max(1, math.ceil(lengths))
            for piece in range(pieces):
                low, top = piece / pieces, (piece + 1) / pieces

                def place(u, v):
                    t = low + (top - low) * v
                    narrow = min(1, (1 - t) * 4 + 0.25) * min(1, t * 5 + 0.35)
                    return foot + UP * (t * high) + sweep * t ** 1.7 \
                        + Vector((math.sin(t * 5 + phase), math.cos(t * 4 + phase), 0)) * wave * t \
                        + side * ((u - 0.5) * wide * narrow)
                s.grid(1, 3, place, lambda u, v: side * (u - 0.5) * 1.5 + Vector((-0.4, -0.4, 0.7)), KELP,
                       (lambda u, v: (u, start * (1 - 0) + v * lengths)) if pieces == 1 and lengths < 0.5 else None)
    return s


def weed(seed):
    s = Shape(seed)
    r = s.random
    for index in range(5):
        turn = index * 1.26 + r.uniform(-0.2, 0.2)
        side = Vector((math.cos(turn), math.sin(turn), 0))
        front = Vector((-side.y, side.x, 0))
        at = Vector((math.cos(turn * 2) * 1.6, math.sin(turn * 2) * 1.6, -0.5)) if index else Vector((0, 0, -0.5))
        size = r.uniform(9.5, 13)
        s.grid(2, 2, lambda u, v: at + side * ((u - 0.5) * size) + UP * (v * size * 0.62) + front * (v * v * size * 0.14),
               lambda u, v: UP + side * (u - 0.5), TUFT)
    ribbons = kelp(seed + 1, 3, 15, 3.4, 6)
    base = len(s.points)
    s.points += ribbons.points
    s.normals += ribbons.normals
    s.uvs += ribbons.uvs
    s.faces += [tuple(i + base for i in face) for face in ribbons.faces]
    return s


def rock(seed):
    s = Shape(seed)
    lump(s, 0, 0, 7.6, 11.5, ROCK, 1.9, 0.3, 13, 6, 1.5)
    lump(s, 5.6, 3.2, 4.6, 6.4, ROCK, 1.2, 0.3, 10, 5, 1.2)
    lump(s, -5.8, 2.4, 3.9, 4.6, ROCK, 1.0, 0.3, 9, 4, 1)
    lump(s, 1.2, -5.8, 2.6, 2.4, BRAIN, 0.5, 0.1, 9, 4, 0.7)
    base = Vector((-4.6, -4.2, 0))
    for index in range(4):
        a = index * 1.7
        top = base + Vector((math.cos(a) * 1.5, math.sin(a) * 1.5, 3.2 + index * 0.5))
        s.tube(base + Vector((math.cos(a) * 0.5, math.sin(a) * 0.5, -0.6)), top, 0.42, 0.2, 4, BARK, 0.2, 0.96)
    return s


bpy.ops.wm.read_homefile(use_empty=True)
material = bpy.data.materials.new("Reef")
material.use_nodes = True
nodes, links = material.node_tree.nodes, material.node_tree.links
shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
picture = nodes.new("ShaderNodeTexImage")
picture.image = bpy.data.images.load(os.path.join(os.path.abspath(SRC), "Reef.png"))
links.new(picture.outputs["Color"], shader.inputs["Base Color"])
links.new(picture.outputs["Alpha"], shader.inputs["Alpha"])
shader.inputs["Roughness"].default_value = 0.9
KINDS = {
    "CoralFan": lambda: fan(2), "CoralTable": lambda: table(3), "CoralBranch": lambda: branch(6),
    "CoralBrain": lambda: brain(8), "CoralTube": lambda: tubes(5), "KelpShort": lambda: weed(9),
    "KelpTall": lambda: kelp(4, 6, 62, 6.5, 9), "ReefRock": lambda: rock(12),
}
things = []
for name, make in KINDS.items():
    thing = make().build(name, material)
    things.append(thing)
    low = [min(v.co[i] for v in thing.data.vertices) for i in range(3)]
    high = [max(v.co[i] for v in thing.data.vertices) for i in range(3)]
    # As Roblox sees it: y up, and z towards the back.
    size = (high[0] - low[0], high[2] - low[2], high[1] - low[1])
    middle = ((high[0] + low[0]) / 2, (high[2] + low[2]) / 2, -(high[1] + low[1]) / 2)
    print("REEF", name, *(f"{v:.4f}" for v in size), *(f"{v:.4f}" for v in middle), len(thing.data.polygons))
for thing in things:
    thing.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "Reef.glb"), export_format="GLB", use_selection=True,
                          export_materials="NONE", export_yup=True)

for index, thing in enumerate(things):
    thing.location = ((index % 4 - 1.5) * 24, -(index // 4) * 26 + (30 if index == 6 else 0), 0)
floor = bpy.data.meshes.new("Floor")
floor.from_pydata([(-90, -60, 0), (90, -60, 0), (90, 90, 0), (-90, 90, 0)], [], [(0, 1, 2, 3)])
ground = bpy.data.objects.new("Floor", floor)
sand = bpy.data.materials.new("Sand")
sand.use_nodes = True
next(n for n in sand.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.5, 0.44, 0.34, 1)
floor.materials.append(sand)
scene = bpy.context.scene
scene.collection.objects.link(ground)
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.2
sun.rotation_euler = (math.radians(35), math.radians(12), math.radians(-30))
scene.collection.objects.link(sun)
world = bpy.data.worlds.new("Sea")
world.use_nodes = True
next(n for n in world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.24, 0.42, 0.5, 1)
scene.world = world
eye = bpy.data.objects.new("Eye", bpy.data.cameras.new("Eye"))
eye.data.lens = 27
eye.location = (0, -92, 36)
eye.rotation_euler = (math.radians(77), 0, 0)
scene.collection.objects.link(eye)
scene.camera = eye
scene.render.engine = "CYCLES"
scene.cycles.samples = 24
scene.cycles.transparent_max_bounces = 40
scene.render.resolution_x, scene.render.resolution_y = 1700, 950
scene.view_settings.view_transform = "Standard"
scene.render.image_settings.file_format = "JPEG"
scene.render.filepath = os.path.abspath(os.path.join(OUT, "reef.jpg"))
bpy.ops.render.render(write_still=True)
