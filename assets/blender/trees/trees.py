"""The trees: light shapes for leaves.py's picture to hang on.

    blender -b -P trees.py -- <folder with Leaves.png> <folder to write to>

Every tree is one mesh with one picture, stands on 0, and is a few hundred triangles, because
an iPad draws several hundred of them at once. A leaf card is lit as a piece of the round
crown it belongs to, not as the flat thing it is, which is what makes it look like a tree.
"""
import bpy, sys, os, math, random
from mathutils import Vector, Matrix

ARGS = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = ARGS[0], ARGS[1]
os.makedirs(OUT, exist_ok=True)

# Where things are on the picture: left, bottom, right, top, measured from the bottom left.
EDGE = 0.004
FIR = (0 + EDGE, 0.5 + EDGE, 0.5 - EDGE, 1 - EDGE)
GREEN = (0.5 + EDGE, 0.5 + EDGE, 1 - EDGE, 1 - EDGE)
AUTUMN = (0 + EDGE, 0 + EDGE, 0.5 - EDGE, 0.5 - EDGE)
FROND = (0.5 + EDGE, 0 + EDGE, 0.75 - EDGE, 0.5 - EDGE)
FIR_BARK = (0.755, 0.004, 0.87, 0.496)
BARK = (0.88, 0.004, 0.995, 0.496)


class Shape:
    def __init__(self, seed):
        self.points, self.normals, self.uvs, self.faces = [], [], [], []
        self.random = random.Random(seed)

    def point(self, at, normal, uv, box):
        self.points.append(Vector(at))
        self.normals.append(Vector(normal).normalized())
        self.uvs.append((box[0] + (box[2] - box[0]) * uv[0], box[1] + (box[3] - box[1]) * uv[1]))
        return len(self.points) - 1

    def grid(self, across, along, place, normal, box):
        rows = [[self.point(place(i / across, j / along), normal(i / across, j / along),
                            (i / across, j / along), box) for i in range(across + 1)]
                for j in range(along + 1)]
        for j in range(along):
            for i in range(across):
                a, b, c, d = rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]
                self.faces += [(a, b, c), (a, c, d)]

    def trunk(self, path, sides, box, turns=1.0):
        """Through the points of `path`: (where, how thick)."""
        def place(u, v):
            index = min(int(v * (len(path) - 1)), len(path) - 2)
            part = v * (len(path) - 1) - index
            (a, ra), (b, rb) = path[index], path[index + 1]
            angle = u * 2 * math.pi
            r = ra + (rb - ra) * part
            return Vector(a).lerp(Vector(b), part) + Vector((math.cos(angle) * r, math.sin(angle) * r, 0))
        self.grid(sides, len(path) - 1, place,
                  lambda u, v: (math.cos(u * 2 * math.pi), math.sin(u * 2 * math.pi), 0.1), box)

    def limb(self, path, radius, sides, tip=1.0):
        """A bent tube through the points of `path`, drawn out to `tip` of its width."""
        pts, last, across = [Vector(p) for p in path], None, None
        # The grain runs along it, as much of the strip of bark as is true to its width.
        strip = 2 * math.pi * radius * (BARK[3] - BARK[1]) / (BARK[2] - BARK[0])
        done = self.random.uniform(0, max(0, 1 - sum((b - a).length for a, b in zip(pts, pts[1:])) / strip))
        for index, at in enumerate(pts):
            way = (pts[min(index + 1, len(pts) - 1)] - pts[max(index - 1, 0)]).normalized()
            # Carried on from the ring before, or the tube would wring itself.
            across = (across - way * across.dot(way)).normalized() if across else \
                way.cross(Vector((0.3, 0.2, 1) if abs(way.z) < 0.9 else (1, 0, 0))).normalized()
            other = way.cross(across)
            thick = radius * (1 + (tip - 1) * index / (len(pts) - 1))
            out = [across * math.cos(k / sides * 2 * math.pi) + other * math.sin(k / sides * 2 * math.pi)
                   for k in range(sides + 1)]
            if last:
                (from_at, from_thick, from_out) = last
                low = done
                done = min(1, low + (at - from_at).length / strip)
                box = tuple(BARK[1] + (BARK[3] - BARK[1]) * v for v in (low, done))
                self.grid(sides, 1, lambda u, v: (at + out[round(u * sides)] * thick) if v else
                          (from_at + from_out[round(u * sides)] * from_thick),
                          lambda u, v: out[round(u * sides)] if v else from_out[round(u * sides)],
                          (BARK[0], box[0], BARK[2], box[1]))
            last = (at, thick, out)

    def leaves(self, lobes, cards, card, box, centre):
        """Clumps of leaves round every one of `lobes` (where, how big), lit as from `centre`."""
        r = self.random
        golden = math.pi * (3 - math.sqrt(5))
        for index in range(cards):
            lobe, radius = lobes[index % len(lobes)]
            part = index // len(lobes)
            many = cards / len(lobes)
            level = 1 - 1.72 * (part + 0.5) / many
            flat = math.sqrt(max(0, 1 - level * level))
            angle = golden * index + r.uniform(-0.3, 0.3)
            way = Vector((math.cos(angle) * flat, math.sin(angle) * flat, level)).normalized()
            at = lobe + Vector((way.x, way.y, way.z * 0.82)) * radius * r.uniform(0.62, 0.86)
            # Facing outwards, but not all quite the same way, so that some show from every side.
            face = (way + Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-0.5, 0.8))) * 0.5).normalized()
            right = face.cross(Vector((0, 0, 1)))
            right = right.normalized() if right.length > 0.05 else Vector((1, 0, 0))
            up = right.cross(face).normalized()
            roll = r.uniform(-0.5, 0.5)
            right, up = right * math.cos(roll) + up * math.sin(roll), up * math.cos(roll) - right * math.sin(roll)
            size = card * r.uniform(0.85, 1.18)

            def place(u, v, at=at, right=right, up=up, face=face, size=size):
                bulge = 1 - 2 * max(abs(u - 0.5), abs(v - 0.5))
                return at + right * ((u - 0.5) * size) + up * ((v - 0.5) * size) + face * (bulge * size * 0.2)

            def normal(u, v, place=place, centre=centre):
                return (place(u, v) - centre).normalized() + Vector((0, 0, 0.25))
            # Two folded triangles each way: a card that is not flat catches the light like leaves.
            self.grid(2, 2, place, normal, box) if index % 3 == 0 else self.grid(1, 1, place, normal, box)

    def build(self, name):
        mesh = bpy.data.meshes.new(name)
        # The front of a card is the side its light comes from.
        for index, (a, b, c) in enumerate(self.faces):
            flat = (self.points[b] - self.points[a]).cross(self.points[c] - self.points[a])
            if flat.dot(self.normals[a] + self.normals[b] + self.normals[c]) < 0:
                self.faces[index] = (a, c, b)
        mesh.from_pydata(self.points, [], self.faces)
        layer = mesh.uv_layers.new(name="UVMap")
        for loop in mesh.loops:
            layer.data[loop.index].uv = self.uvs[loop.vertex_index]
        for polygon in mesh.polygons:
            polygon.use_smooth = True
        mesh.normals_split_custom_set_from_vertices(self.normals)
        thing = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(thing)
        return thing


def fir(seed, height, spread, boughs, bare=0.08, droop=0.4):
    """Boughs climb round the trunk one after another, so that there are no rings of them."""
    s = Shape(seed)
    r = s.random
    s.trunk([((0, 0, -1.5), height * 0.02), ((0, 0, height * 0.5), height * 0.012),
             ((0, 0, height * 0.97), 0.05)], 5, FIR_BARK)
    for index in range(boughs):
        # Closer together towards the top, where they are short.
        up = 1 - (1 - (index + 0.5) / boughs) ** 1.35
        up = min(0.985, max(0.0, up + r.uniform(-0.016, 0.016)))
        z = height * (bare + (0.95 - bare) * up)
        angle = index * 2.39996 + r.uniform(-0.3, 0.3)
        long = (spread * (1 - up) ** 0.78 * (0.78 + 0.22 * min(1, up * 7)) + spread * 0.1) * r.uniform(0.78, 1.16)
        wide = long * 0.5 + spread * 0.07
        out = Vector((math.cos(angle), math.sin(angle), 0))
        side = Vector((-out.y, out.x, 0))
        roll = r.uniform(-0.38, 0.38)
        fall = droop * r.uniform(0.7, 1.3) * (1.3 - 1.1 * up)
        lift = 0.1 + 0.75 * up

        def place(u, v, z=z, out=out, side=side, long=long, wide=wide, fall=fall, lift=lift, roll=roll):
            # Up a little from the trunk, then down under its own weight; the edges hang.
            across = (u - 0.5) * 2
            return (out * (long * v * 0.96) + side * (across * wide)
                    + Vector((0, 0, z + long * (lift * v - (fall + lift) * v * v)
                              + across * roll * wide - abs(across) * wide * 0.62)))

        def normal(u, v, out=out, side=side):
            return out * (0.45 + 0.5 * v) + side * ((u - 0.5) * 0.8) + Vector((0, 0, 0.6))
        s.grid(2, 2, place, normal, FIR)
    for turn in (0.3, 0.3 + math.pi / 2):
        side = Vector((math.cos(turn), math.sin(turn), 0))
        top = height * 0.16
        s.grid(1, 1, lambda u, v: side * ((u - 0.5) * top * 0.6) + Vector((0, 0, height * 0.86 + top * v)),
               lambda u, v: side * (u - 0.5) + Vector((0, 0, 0.8)), FIR)
    return s


def leafy(seed, height, crown, box, bare, cards, card):
    """A broad crown of clumps on a trunk that divides. `crown` is half its width."""
    s = Shape(seed)
    r = s.random
    middle = Vector((0, 0, height * (bare + 1) / 2))
    tall = height * (1 - bare) / 2
    fork = height * (bare + 0.08)
    s.trunk([((0, 0, -1.5), height * 0.034), ((r.uniform(-0.5, 0.5), r.uniform(-0.5, 0.5), fork), height * 0.021)],
            6, BARK)
    lobes = []
    count = 5
    for index in range(count):
        angle = index * 2 * math.pi / count + r.uniform(-0.3, 0.3)
        out = crown * r.uniform(0.42, 0.56)
        lobe = Vector((math.cos(angle) * out, math.sin(angle) * out, middle.z + tall * r.uniform(-0.34, 0.2)))
        lobes.append((lobe, crown * r.uniform(0.46, 0.58)))
        if index < 4:
            s.trunk([((0, 0, fork - 1), height * 0.015), (lobe, height * 0.005)], 3, BARK)
    lobes.append((middle + Vector((r.uniform(-1, 1), r.uniform(-1, 1), tall * 0.42)), crown * 0.56))
    lobes.append((middle, crown * 0.6))
    s.leaves(lobes, cards, card, box, middle - Vector((0, 0, tall * 0.35)))
    return s


def heart():
    """The oldest tree on the island: stems wound into one trunk, on roots tall enough to
    walk under. What glows in it is HeartTree_Glow in props.py, which has the same bones."""
    s = Shape(4)
    r = s.random
    for k in range(5):
        a = 2 * math.pi * k / 5
        def on(away, turn, z):
            return (away * math.cos(a + turn), away * math.sin(a + turn), z)
        s.limb([on(15.5, -0.66, -6), on(9.6, -0.4, 2), on(6, -0.16, 7)]
               + [on((4.4, 3.6, 3.0, 2.8, 3.6)[i], i * 0.5, z) for i, z in enumerate((13, 18, 23, 30, 38))], 3.5, 8, 0.68)
        for turn, long, thick in ((0.24, 19, 2.0), (-0.9, 16, 1.5)):
            s.limb([on(4.6, turn, 10), on(8, turn - 0.05, 5.6), on(long * 0.7, turn - 0.16, 1.4), on(long, turn - 0.32, -5)], thick, 6, 0.4)
    lobes = []
    for k in range(7):
        a = 2 * math.pi * k / 7 + 0.3
        reach, top = r.uniform(16.5, 20), r.uniform(48, 55)
        s.limb([(2 * math.cos(a), 2 * math.sin(a), 34), (reach * 0.45 * math.cos(a), reach * 0.45 * math.sin(a), 43),
                (reach * math.cos(a + 0.2), reach * math.sin(a + 0.2), top)], 2.0, 6, 0.35)
        lobes.append((Vector((reach * math.cos(a + 0.2), reach * math.sin(a + 0.2), top + 1.5)), r.uniform(10, 12)))
    for k in range(4):
        a = 2 * math.pi * k / 4 + 0.9
        lobes.append((Vector((9 * math.cos(a), 9 * math.sin(a), 60 + r.uniform(-1.5, 1.5))), r.uniform(9.5, 11)))
    lobes.append((Vector((0, 0, 66)), 9.5))
    s.leaves(lobes, 276, 12.5, GREEN, Vector((0, 0, 44)))
    return s


def palm(seed, height, reach):
    s = Shape(seed)
    r = s.random
    lean = Vector((height * 0.16, height * 0.05, 0))
    path = []
    for step in range(6):
        up = step / 5
        path.append((lean * up ** 1.8 + Vector((0, 0, -1.5 + (height + 1.5) * up)), height * (0.03 - 0.011 * up)))
    s.trunk(path, 6, BARK)
    top = path[-1][0]
    count = 17
    for index in range(count):
        angle = index * 2.4 + r.uniform(-0.15, 0.15)
        young = index / (count - 1)
        rise = 0.05 + 1.05 * young
        long = reach * r.uniform(0.9, 1.1) * (1 - 0.18 * young)
        out = Vector((math.cos(angle), math.sin(angle), 0))
        side = Vector((-out.y, out.x, 0))

        def place(u, v, out=out, side=side, rise=rise, long=long):
            across = (u - 0.5) * 2
            along = v * long
            return (top + out * along * (0.94 - 0.24 * rise)
                    + Vector((0, 0, along * rise - (0.55 + 0.62 * rise) * long * v * v))
                    + side * (across * reach * 0.21) - Vector((0, 0, abs(across) * reach * 0.09)))

        def normal(u, v, out=out, side=side):
            return out * 0.4 + side * ((u - 0.5) * 1.1) + Vector((0, 0, 0.9))
        s.grid(2, 4, place, normal, FROND)
    return s


bpy.ops.wm.read_homefile(use_empty=True)
material = bpy.data.materials.new("Leaves")
material.use_nodes = True
nodes, links = material.node_tree.nodes, material.node_tree.links
shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
picture = nodes.new("ShaderNodeTexImage")
picture.image = bpy.data.images.load(os.path.join(os.path.abspath(SRC), "Leaves.png"))
links.new(picture.outputs["Color"], shader.inputs["Base Color"])
links.new(picture.outputs["Alpha"], shader.inputs["Alpha"])
shader.inputs["Roughness"].default_value = 0.9

TREES = {
    "Pine": lambda: fir(3, 46, 11.5, 52),
    "PineTall": lambda: fir(8, 62, 11, 62, bare=0.17, droop=0.5),
    "Broadleaf": lambda: leafy(5, 35, 12.5, GREEN, 0.2, 56, 10.5),
    "BroadleafWide": lambda: leafy(12, 29, 16, GREEN, 0.17, 63, 11.5),
    "Maple": lambda: leafy(21, 32, 11, AUTUMN, 0.2, 56, 9.5),
    "Bush": lambda: leafy(33, 8.5, 5.4, GREEN, 0.0, 16, 7),
    "Palm": lambda: palm(4, 34, 16),
}
things = {}
for name, make in TREES.items():
    thing = make().build(name)
    thing.data.materials.append(material)
    things[name] = thing
    size = thing.dimensions
    print(f"TREE {name}: {len(thing.data.polygons)} triangles, {size.x:.1f} x {size.z:.1f} x {size.y:.1f}, "
          f"middle {(min(v.co.z for v in thing.data.vertices) + max(v.co.z for v in thing.data.vertices)) / 2:.2f}")

# The one that is not in the woods. It goes to assets/blender/reef/model.py with the corals.
heart_tree = heart().build("HeartTree")
heart_tree.data.materials.append(material)
heart_tree.hide_render = True
low, high = ([pick(v.co[axis] for v in heart_tree.data.vertices) for axis in range(3)] for pick in (min, max))
size, middle = [b - a for a, b in zip(low, high)], [(a + b) / 2 for a, b in zip(low, high)]
print("REEF HeartTree", *(f"{size[a]:.4f}" for a in (0, 2, 1)), *(f"{v:.4f}" for v in (middle[0], middle[2], -middle[1])),
      len(heart_tree.data.polygons))

# A wood seen from across the valley: a few flat pictures of the same trees, on one mesh.
# Where each stands on the far picture, in 64ths of it: left, bottom, width, height.
FAR = {
    "Pine": (0, 0, 16, 32), "PineTall": (16, 0, 16, 32),
    "Broadleaf": (32, 16, 16, 16), "BroadleafWide": (48, 16, 16, 16),
    "Maple": (32, 0, 16, 16), "Palm": (48, 0, 16, 16),
}
WOODS = {
    "WoodPine": [("Pine", 48), ("PineTall", 66), ("Pine", 40), ("PineTall", 58), ("Pine", 52), ("Pine", 34), ("PineTall", 50)],
    "WoodLeaf": [("Broadleaf", 40), ("BroadleafWide", 34), ("Broadleaf", 34), ("BroadleafWide", 38), ("Broadleaf", 44), ("Maple", 34)],
    "WoodMixed": [("Broadleaf", 38), ("Pine", 50), ("BroadleafWide", 34), ("PineTall", 58), ("Maple", 36), ("Pine", 42), ("Broadleaf", 34)],
}


def wood(seed, trees):
    s = Shape(seed)
    r = s.random
    for index, (name, tall) in enumerate(trees):
        left, bottom, w, h = FAR[name]
        box = (left / 64 + 0.002, bottom / 32 + 0.004, (left + w) / 64 - 0.002, (bottom + h) / 32 - 0.004)
        away = 26 * math.sqrt((index + 0.35) / len(trees))
        turn = index * 2.39996 + 0.7
        foot = Vector((math.cos(turn) * away, math.sin(turn) * away, -3))
        wide = tall * w / h
        spin = r.uniform(0, math.pi)
        for face in (spin, spin + math.pi / 2):
            side = Vector((math.cos(face), math.sin(face), 0))
            front = Vector((-side.y, side.x, 0))
            s.grid(1, 1, lambda u, v: foot + side * ((u - 0.5) * wide) + Vector((0, 0, tall * v)),
                   lambda u, v: side * (u - 0.5) + front * 0.3 + Vector((0, 0, 0.55 + 0.4 * v)), box)
    return s


for thing in things.values():
    thing.select_set(True)
heart_tree.select_set(True)
for seed, (name, trees) in enumerate(WOODS.items()):
    thing = wood(seed + 40, trees).build(name)
    thing.select_set(True)
    thing.hide_render = True
    size = thing.dimensions
    print(f"TREE {name}: {len(thing.data.polygons)} triangles, {size.x:.1f} x {size.z:.1f} x {size.y:.1f}")
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "Trees.glb"), export_format="GLB", use_selection=True,
                          export_materials="NONE", export_yup=True)

# A picture of them in a row, to look at.
from math import radians
for index, thing in enumerate(things.values()):
    thing.location.x = (index - 3) * 34
scene = bpy.context.scene
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 4
sun.rotation_euler = (radians(50), radians(10), radians(-40))
scene.collection.objects.link(sun)
world = bpy.data.worlds.new("Sky")
world.use_nodes = True
next(n for n in world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.5, 0.66, 0.9, 1)
scene.world = world
eye = bpy.data.objects.new("Eye", bpy.data.cameras.new("Eye"))
eye.data.type = "ORTHO"
eye.data.ortho_scale = 245
eye.location = (0, -300, 60)
eye.rotation_euler = (radians(84), 0, 0)
scene.collection.objects.link(eye)
scene.camera = eye
scene.render.engine = "CYCLES"
scene.cycles.samples = 24
scene.cycles.transparent_max_bounces = 40
scene.render.resolution_x, scene.render.resolution_y = 1900, 640
scene.view_settings.view_transform = "Standard"
scene.render.image_settings.file_format = "JPEG"
scene.render.filepath = os.path.abspath(os.path.join(OUT, "trees.jpg"))
bpy.ops.render.render(write_still=True)

for thing in things.values():
    thing.hide_render = True
heart_tree.hide_render = False
eye.location, eye.data.ortho_scale = (0, -300, 65), 125
scene.render.resolution_x, scene.render.resolution_y = 900, 640
scene.render.filepath = os.path.abspath(os.path.join(OUT, "heart.jpg"))
bpy.ops.render.render(write_still=True)
heart_tree.hide_render = True
for thing in things.values():
    thing.hide_render = False

# And the far picture: every tree from the side, each in its own square, lit softly from above.
sun.data.energy = 2.2
sun.data.angle = 1.2
sun.rotation_euler = (radians(35), 0, radians(-20))
next(n for n in world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.85, 0.92, 1, 1)
for name, thing in things.items():
    if name not in FAR:
        thing.hide_render = True
        continue
    left, bottom, w, h = FAR[name]
    low = min(v.co.z for v in thing.data.vertices) + 1.5
    high = max(v.co.z for v in thing.data.vertices)
    across = max(abs(v.co.x) for v in thing.data.vertices) * 2
    scale = min((h - 0.6) / (high - low), (w - 0.6) / across)
    thing.scale = (scale,) * 3
    thing.location = (left + w / 2, 0, bottom + 0.1 - low * scale)
eye.data.ortho_scale = 64
eye.location = (32, -300, 16)
eye.rotation_euler = (radians(90), 0, 0)
scene.render.film_transparent = True
scene.cycles.samples = 96
scene.render.resolution_x, scene.render.resolution_y = 1024, 512
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.filepath = os.path.abspath(os.path.join(OUT, "far_raw.png"))
bpy.ops.render.render(write_still=True)
