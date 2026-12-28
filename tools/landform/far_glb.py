"""blender -b -P far_glb.py -- <folder with Far_*.obj> <data folder>: makes Far.glb of them.

Roblox leaves out whatever is further off than the settings of a machine allow, and it
measures that to the box round a mesh. So the land is few meshes, each of which reaches
from one side of the map to the other: whoever is on the map is inside its box, and it is
always drawn. A part may not be that big, but a SpecialMesh in one may, so all of it is
written smaller than it is (SCALE) and made big again in the game (FarLand).
"""
import bpy, sys, os, math, random
from mathutils import Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from moon_shapes import CELLS, shape
from styles import STYLES

OUT, DATA = (os.path.abspath(a) for a in sys.argv[sys.argv.index("--") + 1:])
# Set to "moon" to make nothing but the cities of the moon.
ONLY = os.environ.get("ONLY")
SCALE = {"island": 8, "moon": 4, "isles": 16, "city": 8}
HALF = 4352
MOON_HALF, MOON_X = 2560, -20480
bpy.ops.wm.read_homefile(use_empty=True)
everything = []
turn = lambda v: Vector((v.x, -v.z, v.y))  # Roblox has Y up, and so has a GLB
materials = {}


def material_for(name):
    if name not in materials:
        material = materials[name] = bpy.data.materials.new(name)
        material.use_nodes = True
        nodes = material.node_tree.nodes
        shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
        shader.inputs["Roughness"].default_value = 1
        picture = nodes.new("ShaderNodeTexImage")
        picture.image = bpy.data.images.load(f"{OUT}/Far_{name}.png")
        material.node_tree.links.new(picture.outputs["Color"], shader.inputs["Base Color"])
    return materials[name]


def build(label, kind, picture, points, normals, uvs, faces):
    by = SCALE[kind]
    # Drawn from the side its normals are on.
    faces = [(a, b, c) if (points[b] - points[a]).cross(points[c] - points[a]).dot(normals[a] + normals[b] + normals[c]) > 0
             else (a, c, b) for a, b, c in faces]
    mesh = bpy.data.meshes.new(label)
    mesh.from_pydata([turn(p) / by for p in points], [], faces)
    layer = mesh.uv_layers.new(name="UVMap")
    for loop in mesh.loops:
        layer.data[loop.index].uv = uvs[loop.vertex_index]
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    mesh.normals_split_custom_set_from_vertices([turn(n).normalized() for n in normals])
    thing = bpy.data.objects.new(label, mesh)
    thing.data.materials.append(material_for(picture))
    bpy.context.collection.objects.link(thing)
    everything.append(thing)
    # Where its middle goes, for the game, and how big it is there.
    low, high = [min(p[a] for p in points) for a in range(3)], [max(p[a] for p in points) for a in range(3)]
    print("FAR", label, by, *(f"{(a + b) / 2:.2f}" for a, b in zip(low, high)), *(f"{b - a:.2f}" for a, b in zip(low, high)), len(faces))


for name in ("island", "moon", "isles") if not ONLY else ():
    points, uvs, tiles = [], [], []
    for line in open(f"{OUT}/Far_{name}.obj"):
        word = line.split()
        if word[0] == "o":
            tiles.append((word[1], []))
        elif word[0] == "v":
            points.append(Vector([float(n) for n in word[1:]]))
        elif word[0] == "vt":
            uvs.append((float(word[1]), float(word[2])))
        else:
            tiles[-1][1].append([int(w.split("/")[0]) - 1 for w in word[1:]])
    # One normal for a place, whichever tiles meet there.
    normals = {}
    key = lambda p: (round(p.x), round(p.z)) if name != "isles" else (round(p.x), round(p.z), round(p.y * 50))
    for _, faces in tiles:
        for a, b, c in faces:
            n = (points[b] - points[a]).cross(points[c] - points[a])
            for index in (a, b, c):
                k = key(points[index])
                normals[k] = normals.get(k, Vector((0, 0, 0))) + n
    groups = {}
    if name == "isles":
        # A ring of them on the horizon that nobody can go to, each turned and stretched.
        chance = random.Random(11)
        many = 15
        whole = ([], [], [], [])
        for index in range(many):
            faces = tiles[index % 2][1]
            used = sorted({i for face in faces for i in face})
            angle, away = index / many * math.tau + chance.uniform(-0.16, 0.16), chance.uniform(5900, 8600)
            wide, spin = chance.uniform(0.7, 1.4), chance.uniform(0, math.tau)
            tall = wide * chance.uniform(0.45, 0.9)
            cos, sin = math.cos(spin), math.sin(spin)
            base = len(whole[0])
            for i in used:
                p, n = points[i], normals[key(points[i])]
                whole[0].append(Vector(((p.x * cos - p.z * sin) * wide + math.cos(angle) * away, p.y * tall - 1.6,
                                        (p.x * sin + p.z * cos) * wide + math.sin(angle) * away)))
                whole[1].append(Vector((n.x * cos - n.z * sin, n.y * wide / tall, n.x * sin + n.z * cos)))
                whole[2].append(uvs[i])
            to = {old: base + new for new, old in enumerate(used)}
            whole[3].extend([to[i] for i in face] for face in faces)
        build("Far_isles", "isles", "isles", *whole)
        continue
    for label, faces in tiles:
        column, row = (int(n) for n in label.split("_")[2:])
        # Every other tile in each half of the island, so that both reach all the way over it.
        groups.setdefault((column + row) % 2 if name == "island" else 0, []).extend(faces)
    for which, faces in groups.items():
        used = sorted({i for face in faces for i in face})
        to = {old: new for new, old in enumerate(used)}
        build(f"Far_{name}_{which + 1}", name, name, [points[i] for i in used], [normals[key(points[i])] for i in used],
              [uvs[i] for i in used], [[to[i] for i in face] for face in faces])

# The cities, a box for each building, painted from the corner of the picture of the land.
# On the moon they are drums, barrels and domes, and have a picture of their own.
cities, domes = {}, {}
for line in open(f"{DATA}/towns.txt"):
    word = line.split()
    if word[0] == "building" and word[1] != "deep" and ONLY in (None, word[1]):
        cities.setdefault((word[1], word[2]), []).append((word[3], [float(n) for n in word[4:12]], int(word[12]), word[13]))
    elif word[0] == "dome":
        domes[word[2]] = [float(n) for n in word[3:]]
for (region, city), buildings in cities.items():
    points, normals, uvs, faces = [], [], [], []
    half, origin = (MOON_HALF, MOON_X) if region == "moon" else (HALF, 0)

    def quad(corners, normal, cell):
        """One normal for all of it, or one for each corner."""
        base = len(points)
        points.extend(corners)
        normals.extend(normal if isinstance(normal, list) else [normal] * 4)
        uvs.extend(cell)
        faces.extend(([base, base + 1, base + 2], [base, base + 2, base + 3]))
    for style, (x, y, z, ux, uz, w, h, d), seed, kind in buildings:
        x -= origin
        # Inside the real one, which is drawn over it from near by.
        w, d, h = w * 0.94 / 2, d * 0.94 / 2, max(4, h * 0.97 - 1)
        side, front = Vector((ux, 0, uz)), Vector((-uz, 0, ux))
        middle, up = Vector((x, y - 1, z)), Vector((0, h + 1, 0))
        if region == "moon":
            shape(quad, kind, seed, middle, side, front, w, h + 1, d)
            continue
        choices = STYLES.get(style, STYLES["Town"])
        wall = choices[seed % len(choices)]
        # Each wall is three swatches across and four down, 32 by 16 of 1024.
        left, top = wall % 3 * 32 / 1024, wall // 3 * 16 / 1024
        u0, u1, v0, v1 = left + 0.001, left + 31 / 1024, 1 - top - 15.5 / 1024, 1 - top - 0.001
        for out, along, a, b in ((side, front, w, d), (-side, -front, w, d), (front, -side, d, w), (-front, side, d, w)):
            low, high = middle + out * a - along * b, middle + out * a + along * b
            quad([low, high, high + up, low + up], out, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
        # The roofs are in the picture of the island.
        spot = ((x + HALF) / (2 * HALF), 1 - (z + HALF) / (2 * HALF))
        quad([middle + up + side * a * w + front * b * d for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], Vector((0, 1, 0)), [spot] * 4)
    if city in domes:
        # The steel of the dome. The glass is too clear to miss from this far.
        x, y, z, wide, tall = domes[city]
        middle = Vector((x - origin, y, z))

        def on(turn, up):
            """A place on the dome, and which way is out of it there."""
            out = Vector((math.cos(turn) * math.cos(up), math.sin(up), math.sin(turn) * math.cos(up)))
            return middle + Vector((out.x * wide, out.y * tall, out.z * wide)), out

        def rib(a, b, flat):
            (p, n), (q, m) = a, b
            along = (q - p).normalized()
            side = along.cross(n).normalized() * flat / 2
            quad([p - side, q - side, q + side, p + side], n, CELLS["Steel"])
            quad([p - side, q - side, q + side, p + side], -n, CELLS["Steel"])
        for index in range(12):
            for step in range(6):
                rib(on(index / 12 * math.tau, step / 6 * 1.5), on(index / 12 * math.tau, (step + 1) / 6 * 1.5), 8)
        for up in (0.02, 0.42, 0.84, 1.22):
            for index in range(24):
                rib(on(index / 24 * math.tau, up), on((index + 1) / 24 * math.tau, up), 12 if up < 0.1 else 6)
    # Two specks at the bottom of the sea hold its box open as wide as the map.
    for corner in (-1, 1):
        base = len(points)
        points.extend(Vector((corner * half + a, -70, corner * half + b)) for a, b in ((0, 0), (-corner * 4, 0), (0, -corner * 4)))
        normals.extend([Vector((0, 1, 0))] * 3)
        uvs.extend([(0.5, 0.5), (0.51, 0.5), (0.5, 0.51)])
        faces.append([base, base + 1, base + 2])
    build(f"FarCity_{city}", "city", "base" if region == "moon" else "island", points, normals, uvs, faces)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/Far.glb", export_format="GLB", export_materials="NONE", export_yup=True)

scene = bpy.context.scene
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.5
sun.rotation_euler = Vector((-0.82, 0.12, 0.55)).to_track_quat("Z", "Y").to_euler()
scene.collection.objects.link(sun)
world = bpy.data.worlds.new("Sky")
world.use_nodes = True
next(n for n in world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.4, 0.5, 0.62, 1)
scene.world = world
eye = bpy.data.objects.new("Eye", bpy.data.cameras.new("Eye"))
eye.data.clip_end = 60000
eye.data.lens = 26
scene.collection.objects.link(eye)
scene.camera = eye
scene.render.engine = "CYCLES"
scene.cycles.samples = 16
scene.render.resolution_x, scene.render.resolution_y = 1600, 750
scene.view_settings.view_transform = "Standard"
scene.render.image_settings.file_format = "JPEG"
moon_places = {city for region, city in cities if region == "moon"}
for thing in everything:
    thing.scale = [SCALE["isles" if "isles" in thing.name else "city" if "City" in thing.name else thing.name.split("_")[1]] / 8] * 3
for name, half, spot in (("isles", 8000 / 8, (-0.5, -1.25, 0.2)), ("island", 4352 / 8, (0.3, -0.75, 0.16)), ("moon", 2560 / 8, (-0.5, -1.25, 0.42))):
    if ONLY not in (None, name):
        continue
    for thing in everything:
        thing.hide_render = not (name in thing.name or name == "island" and "moon" not in thing.name and thing.name[8:] not in moon_places or name == "moon" and thing.name[8:] in moon_places)
    eye.location = [a * half for a in spot]
    eye.rotation_euler = (Vector((0, 0, 0)) - eye.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = f"{OUT}/look_{name}.jpg"
    bpy.ops.render.render(write_still=True)
