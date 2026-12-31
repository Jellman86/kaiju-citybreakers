"""Assembles sample buildings from citykit.glb and the sheets, to check the kit before upload.

    blender -b --python preview.py -- OUT_DIR NAME      (NAME: close, street or skyline)
"""
import json, math, os, sys
import bpy

out, shot = sys.argv[sys.argv.index("--") + 1 :][:2]
bpy.ops.wm.read_homefile(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(out, "citykit.glb"))
kit = {o.name: o.data for o in bpy.data.objects if o.type == "MESH"}
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
cache = {}


def material(sheet, tint):
    key = (sheet, tint)
    if key in cache:
        return cache[key]
    m = bpy.data.materials.new(str(key))
    m.use_nodes = True
    t = m.node_tree
    bsdf = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")

    def tex(kind, data):
        path = os.path.join(out, f"{sheet}_{kind}.png")
        if not os.path.exists(path):
            return None
        n = t.nodes.new("ShaderNodeTexImage")
        n.image = bpy.data.images.load(path, check_existing=True)
        n.image.alpha_mode = "CHANNEL_PACKED"
        if data:
            n.image.colorspace_settings.name = "Non-Color"
        return n

    c = tex("C", False)
    mix = t.nodes.new("ShaderNodeMix")
    mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
    inputs = [s for s in mix.inputs if s.type == "RGBA"]
    t.links.new(c.outputs[0], inputs[0])
    inputs[1].default_value = (*[(v / 255) ** 2.2 for v in tint], 1)
    if sheet == "Swatch":
        mix.inputs[0].default_value = 0
    else:
        t.links.new(c.outputs[1], mix.inputs[0])
    t.links.new([s for s in mix.outputs if s.type == "RGBA"][0], bsdf.inputs["Base Color"])
    r, n = tex("R", True), tex("N", True)
    if r:
        sep = t.nodes.new("ShaderNodeSeparateColor")
        t.links.new(r.outputs[0], sep.inputs[0])
        t.links.new(sep.outputs[1], bsdf.inputs["Roughness"])
    if n:
        nm = t.nodes.new("ShaderNodeNormalMap")
        t.links.new(n.outputs[0], nm.inputs["Color"])
        t.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    cache[key] = m
    return m


def put(name, sheet, tint, x, y, z, turn=0, scale=(1, 1, 1)):
    me = kit[name].copy()
    me.materials.clear()
    me.materials.append(material(sheet, tint))
    o = bpy.data.objects.new(name, me)
    o.location, o.rotation_euler, o.scale = (x, y, z), (0, 0, turn), scale
    bpy.context.scene.collection.objects.link(o)


def tower(cx, cy, family, tint, bx, bz, floors, row, ringname="RingPlain", trim=(232, 226, 212), roof=(90, 88, 86), far=False, hat=()):
    sheet = "Stucco" if family == "Balcony" else family
    w, d = bx * 8, bz * 8
    z = 13
    if far:
        put(f"StreetBox{row}", "Street", tint, cx, cy, 0, 0, (bx / 4, bz / 4, 1))
    sides = ((0, -d / 2, 0, bx, w), (w / 2, 0, math.pi / 2, bz, d), (0, d / 2, math.pi, bx, w), (-w / 2, 0, -math.pi / 2, bz, d))
    if not far:
        for sx, sy, turn, n, length in sides:
            # Panels start at their left end.
            ox, oy = -length / 2 * math.cos(turn), -length / 2 * math.sin(turn)
            put(f"Street{row}_{n}", "Street", tint, cx + sx + ox, cy + sy + oy, 0, turn)
    left = floors
    while left > 0:
        n = next(k for k in ((8, 4, 2, 1) if far else (4, 2, 1)) if k <= left)
        if far:
            a, b = sorted((bx, bz))
            put(f"Box_{a}x{b}x{n}", sheet, tint, cx, cy, z, 0 if bx <= bz else math.pi / 2)
        else:
            for sx, sy, turn, k, length in sides:
                ox, oy = -length / 2 * math.cos(turn), -length / 2 * math.sin(turn)
                put(f"{family}_{k}x{n}", sheet, tint, cx + sx + ox, cy + sy + oy, z, turn)
        z += n * 10
        left -= n
    put(ringname, "Trim", trim, cx, cy, z, 0, (w / 40, d / 40, 1))
    put("Deck", "Roof", roof, cx, cy, z + 1.6, 0, (w / 40, d / 40, 1))
    for name, px, py, turn in hat:
        put(name, "Swatch", (255, 255, 255), cx + px, cy + py, z + 1.6, turn)


def home(cx, cy, hip, tint, roof):
    k = "Hip" if hip else "Gable"
    put("House" + k, "Siding", tint, cx, cy, 0)
    put("Roof" + k, "Tiles", roof, cx, cy, 9.6)
    put("Porch", "Swatch", (255,) * 3, cx, cy - 8, 0)
    put("Chimney", "Swatch", (255,) * 3, cx + 6, cy + 3, 11)


row1 = [("Brick", (150, 84, 62), 4, 3, 5, 0, "RingCornice"), ("Deco", (214, 202, 180), 4, 3, 9, 1, "RingCornice"),
        ("Glass", (206, 212, 216), 4, 4, 11, 1, "RingFin"), ("Office", (196, 188, 176), 4, 3, 7, 1, "RingPlain")]
row2 = [("Balcony", (244, 208, 170), 4, 3, 6, 0, "RingCornice"), ("Brutal", (150, 152, 150), 4, 4, 5, 2, "RingPlain"),
        ("Factory", (164, 100, 70), 6, 4, 2, 2, "RingPlain"), ("Stucco", (176, 214, 214), 3, 3, 4, 3, "RingCornice")]
hats = [(("WaterTower", 6, 2, 0.3), ("StairHead", -8, 3, 0), ("Vents", 0, -6, 0)), (("Mast", 0, 0, 0),), (("HvacRow", 0, 4, 0), ("Dish", -9, -9, 0)),
        (("Billboard", 0, -8, 0), ("Hvac", -8, 5, 0), ("Hvac", 4, 6, 1.57)), (("StairHead", 6, 2, 0), ("Skylight", -6, 0, 0)),
        (("HvacRow", 0, 6, 0), ("Dish", 6, -6, 0)), (("Skylight", -12, 0, 0), ("Skylight", 4, 0, 0), ("Vents", 16, 6, 0)), (("Solar", 0, 0, 0),)]
far = shot == "skyline"
for i, (f, tint, bx, bz, n, r, ringname) in enumerate(row1):
    tower(i * 44, 0, f, tint, bx, bz, n, r, ringname, hat=hats[i], far=far)
for i, (f, tint, bx, bz, n, r, ringname) in enumerate(row2):
    tower(i * 44, -86, f, tint, bx, bz, n, r, ringname, hat=hats[4 + i], far=far)
put("FireEscape", "Swatch", (255,) * 3, 4, -12, 13)
for i, (hip, tint, roof) in enumerate(((0, (238, 232, 216), (104, 62, 52)), (1, (164, 182, 156), (78, 84, 92)), (0, (138, 164, 186), (126, 88, 60)))):
    home(i * 44 + 14, -150, hip, tint, roof)
put("Deck", "Roof", (120, 118, 116), 60, -60, 0, 0, (12, 12, 1))

scene = bpy.context.scene
scene.render.engine, scene.cycles.device, scene.cycles.samples = "CYCLES", "CPU", 24
scene.cycles.use_denoising = True
scene.render.threads_mode, scene.render.threads = "FIXED", 5
scene.render.resolution_x, scene.render.resolution_y = 1500, 850
scene.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("w")
scene.world = w
w.use_nodes = True
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value, bg.inputs[1].default_value = (0.45, 0.62, 0.85, 1), 0.8
sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
sun.data.energy, sun.data.angle, sun.rotation_euler = 3.4, 0.02, (0.85, 0.15, -0.6)
scene.collection.objects.link(sun)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
scene.collection.objects.link(cam)
scene.camera = cam
from mathutils import Vector
places = {"close": ((-55, -215, 95), (72, -40, 38), 40), "street": ((28, -190, 14), (52, -80, 26), 26), "skyline": ((-55, -215, 95), (72, -40, 38), 40)}
eye, look, lens = places[shot]
cam.location, cam.data.lens = eye, lens
cam.data.clip_end = 5000
cam.rotation_euler = (Vector(look) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
scene.render.filepath = os.path.join(out, f"preview_{shot}.png")
bpy.ops.render.render(write_still=True)
