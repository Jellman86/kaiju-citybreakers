"""Shows the pieces of SET=forms on the bodies they are made for.

    blender -b --python worn.py -- PROPS_OUT KAIJU_OUT Brontide

One row from the front and one from behind, from the unevolved body to the last form.
"""
import json, math, os, sys
import bpy
from mathutils import Matrix, Vector

props, bodies, name = sys.argv[sys.argv.index("--") + 1:][:3]
rgb = lambda c: [(v / 255) ** 2.2 for v in c] + [1]
# Hide, glow and stone of each form, the same as src/shared/KaijuForm.luau.
LOOKS = json.load(open(os.path.join(props, "looks.json")))[name.lower()]
LIMB = {"UpperTorso": (0, 0.998, 0), "Head": (0, 6.698, 0)}
ON = {"BrontideFormA": "Head"}
STEP = 74
to_blender = lambda v: Vector((v[0], -v[2], v[1]))

bpy.ops.wm.read_homefile(use_empty=True)
scene = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=os.path.join(bodies, f"{name}.glb"))
body = {o.name: o for o in scene.objects if o.type == "MESH"}
info = json.load(open(os.path.join(bodies, f"{name}.json")))["meshes"]
REST = {"UpperTorso": (0, 0.998, 0), "LowerTorso": (0, -3.199, 0), "Head": (0, 6.698, 0), "UpperArm": (5.889, 1.713, 0), "LowerArm": (5.889, -0.806, 0), "Hand": (5.889, -3.461, 0), "UpperLeg": (1.991, -5.886, 0), "LowerLeg": (1.991, -9.336, 0), "Foot": (1.991, -12.146, 0)}
with bpy.data.libraries.load(os.path.join(props, "forms.blend")) as (src, dst):
    dst.objects = [n for n in src.objects if n.startswith(name)]
pieces = {o.name: o for o in dst.objects if o}


def glowing(color, strength=1.7):
    m = bpy.data.materials.new("lit"); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = b.inputs["Emission Color"].default_value = rgb(color)
    b.inputs["Emission Strength"].default_value = strength
    return m


def tinted(m, color, light=None, strength=2.0):
    m = m.copy(); t = m.node_tree
    b = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")
    for socket, by in ((b.inputs["Base Color"], color), (b.inputs["Emission Color"], light)):
        if by and socket.links:
            source = socket.links[0].from_socket
            mix = t.nodes.new("ShaderNodeMix"); mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"; mix.inputs[0].default_value = 1
            rgba = [i for i in mix.inputs if i.type == "RGBA"]
            t.links.new(source, rgba[0]); rgba[1].default_value = rgb(by)
            t.links.new([o for o in mix.outputs if o.type == "RGBA"][0], socket)
    if light: b.inputs["Emission Strength"].default_value = strength
    return m


sheet = bpy.data.materials.new("sheet"); sheet.use_nodes = True
b = next(n for n in sheet.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
if os.path.exists(os.path.join(props, "Forms_C.png")):
    n = sheet.node_tree.nodes.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(os.path.join(props, "Forms_C.png")); sheet.node_tree.links.new(n.outputs[0], b.inputs["Base Color"])
else:
    n = sheet.node_tree.nodes.new("ShaderNodeRGB"); n.outputs[0].default_value = (0.4, 0.38, 0.36, 1); sheet.node_tree.links.new(n.outputs[0], b.inputs["Base Color"])

for row in (0, 1):
    for level in range(4):
        look = LOOKS[level]
        turn = Matrix.Rotation(math.pi if row else 0, 4, "Z")
        spot = Matrix.Translation((-(level - 1.5) * STEP, -row * 150, row * 0)) @ turn @ Matrix.Scale(look["size"], 4) @ Matrix.Translation((0, 0, 13.6))
        skins = {}
        for label, ob in body.items():
            m = info.get(label)
            if not m: continue
            c = ob.copy(); c.data = ob.data.copy(); scene.collection.objects.link(c)
            left = m["bone"].startswith("Left")
            rest = Vector(REST[m["bone"].removeprefix("Left").removeprefix("Right")])
            if left: rest.x = -rest.x
            c.matrix_world = spot @ Matrix.Translation(to_blender(rest + Vector(m["center"]))) @ ob.matrix_world.to_3x3().to_4x4()
            for s in c.material_slots:
                if m["color"]:
                    s.material = glowing((255, 200, 30) if any(k in label for k in ("StormHeart", "StormKnot", "ChestHeat", "VentHeat", "Pearl", "ReefLight")) else look["glow"])
                else:
                    if s.material not in skins: skins[s.material] = tinted(s.material, look["hide"], look["veins"])
                    s.material = skins[s.material]
        stone, lit = tinted(sheet, look["stone"]), glowing(look["glow"])
        for letter in "ABC"[:level]:
            for end in ("", "_Glow"):
                ob = pieces[f"{name}Form{letter}{end}"]
                c = ob.copy(); c.data = ob.data.copy(); scene.collection.objects.link(c)
                c.matrix_world = spot @ Matrix.Translation(to_blender(LIMB[ON.get(f"{name}Form{letter}", "UpperTorso")]))
                c.data.materials.clear(); c.data.materials.append(lit if end else stone)
                c.data.polygons.foreach_set("material_index", [0] * len(c.data.polygons))
for ob in body.values(): ob.hide_render = True

scene.render.engine = "CYCLES"; scene.cycles.samples = 10; scene.cycles.use_denoising = True
scene.render.threads_mode, scene.render.threads = "FIXED", 5
scene.render.resolution_x, scene.render.resolution_y = 1900, 560
scene.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("w"); scene.world = w; w.use_nodes = True
bg = next(x for x in w.node_tree.nodes if x.type == "BACKGROUND"); bg.inputs[0].default_value, bg.inputs[1].default_value = (0.42, 0.62, 0.9, 1), 0.8
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.2
sun.rotation_euler = (math.radians(-48), 0, math.radians(-30)); scene.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); cam.data.lens = 60; scene.collection.objects.link(cam); scene.camera = cam
ground = bpy.data.meshes.new("g"); ground.from_pydata([(-900, -900, 0), (900, -900, 0), (900, 900, 0), (-900, 900, 0)], [], [(0, 1, 2, 3)])
g = bpy.data.objects.new("g", ground); scene.collection.objects.link(g)
gm = bpy.data.materials.new("g"); gm.use_nodes = True
next(x for x in gm.node_tree.nodes if x.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.2, 0.26, 0.16, 1); ground.materials.append(gm)
for row in (0, 1):
    for ob in scene.objects:
        if ob.type == "MESH" and ob is not g and ob not in body.values(): ob.hide_render = (ob.matrix_world.translation.y < -75) != (row == 1)
    at, mark = Vector((10, -row * 150 + 480, 70)), Vector((0, -row * 150, 21))
    cam.location = at; cam.rotation_euler = (mark - at).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(props, f"Worn_{name}_{row}.png"); bpy.ops.render.render(write_still=True)
