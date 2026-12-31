"""Store icon, step 1 of 2: poses a kaiju over a small city and renders the layers the
painter (icon_style.py) needs. Nothing here decides the look; it only makes clean layers.

Run on Quark, one render at a time, from ~/kaiju-ci (see README.md next to this file):

    LD_LIBRARY_PATH=$PWD/syslib/usr/lib64 nice -n 15 ./blender/blender -b \
        --python icon/icon_scene.py -- <shot> <out folder> [size] [samples]

It reads kaijuout/<Kaiju>.glb and <Kaiju>.json and writes <out>/<shot>.npz: colour, light,
glow, normals, depth and which-thing-is-where, as plain numpy arrays.
"""
import json, math, os, sys
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(1, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "badges"))
from icon_shots import SHOTS
try:
    from badge_shots import SHOTS as BADGES
    SHOTS = {**SHOTS, **BADGES}
except ImportError:
    pass

args = sys.argv[sys.argv.index("--") + 1:]
shot_name, out = args[0], args[1]
SIZE = int(args[2]) if len(args) > 2 else 512
SAMPLES = int(args[3]) if len(args) > 3 else 32
SHOT = SHOTS[shot_name]
KAIJU_DIR = os.environ.get("KAIJU_DIR", "kaijuout")
PROPS_DIR = os.environ.get("PROPS_DIR", "propsout")
GROUND = -13.6

# Where each limb's own origin sits, in Roblox axes (from assets/blender/kaiju/sculpt.py).
REST = {
    "UpperTorso": (0, 0.998, 0), "LowerTorso": (0, -3.199, 0), "Head": (0, 6.698, 0),
    "RightUpperArm": (5.889, 1.713, 0), "RightLowerArm": (5.889, -0.806, 0), "RightHand": (5.889, -3.461, 0),
    "RightUpperLeg": (1.991, -5.886, 0), "RightLowerLeg": (1.991, -9.336, 0), "RightFoot": (1.991, -12.146, 0),
}
# Where each limb turns, and what it hangs from. Roblox axes, right side; left is mirrored.
JOINTS = {
    "LowerTorso": ((0, -3.2, 0), None), "UpperTorso": ((0, -1.5, 0), "LowerTorso"), "Head": ((0, 5.5, 1.0), "UpperTorso"),
    "RightUpperArm": ((5.4, 3.0, 0), "UpperTorso"), "RightLowerArm": ((5.9, 0.4, 0), "RightUpperArm"),
    "RightHand": ((5.9, -2.6, 0), "RightLowerArm"),
    "RightUpperLeg": ((2.0, -4.6, 0), "LowerTorso"), "RightLowerLeg": ((2.0, -7.8, 0), "RightUpperLeg"),
    "RightFoot": ((2.0, -11.3, 0), "RightLowerLeg"),
}
# Things in the picture, by number, so the painter can tell them apart.
ID_KAIJU, ID_TOWER, ID_HELD, ID_PROP = 1, 2, 3, 4


def to_blender(v):
    return Vector((v[0], -v[2], v[1]))


def mirror(name, v):
    return (-v[0], v[1], v[2]) if name.startswith("Left") else v


bpy.ops.wm.read_homefile(use_empty=True)
scene = bpy.context.scene


def load_kaiju(kind, at=(0, 0, 0), turn=0.0, scale=1.0):
    """Puts the limbs where the game puts them and hangs each from the joint it turns on."""
    before = set(scene.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(KAIJU_DIR, f"{kind}.glb"))
    parts = {o.name.split("_", 1)[1]: o for o in scene.objects if o not in before}
    manifest = json.load(open(os.path.join(KAIJU_DIR, f"{kind}.json")))["meshes"]
    root = bpy.data.objects.new(f"{kind}_root", None)
    scene.collection.objects.link(root)
    root.location, root.rotation_euler, root.scale = at, (0, 0, math.radians(turn)), (scale,) * 3
    joints, where = {}, {}
    for name in ("LowerTorso", "UpperTorso", "Head", "RightUpperArm", "RightLowerArm", "RightHand", "RightUpperLeg",
                 "RightLowerLeg", "RightFoot", "LeftUpperArm", "LeftLowerArm", "LeftHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot"):
        pivot, parent = JOINTS[name.replace("Left", "Right")]
        if parent and name.startswith("Left"):
            parent = parent.replace("Right", "Left")
        j = bpy.data.objects.new(f"{kind}_{name}_joint", None)
        scene.collection.objects.link(j)
        where[name] = to_blender(mirror(name, pivot))
        j.parent = joints.get(parent, root)
        j.location = where[name] - (where[parent] if parent else Vector())
        joints[name] = j
    for label, ob in parts.items():
        info = manifest[f"{kind}_{label}"]
        bone = info["bone"]
        rest = mirror(bone, REST[bone.replace("Left", "Right")])
        ob.parent = joints[bone]
        ob.location = to_blender([r + c for r, c in zip(rest, info["center"])]) - where[bone]
        ob.pass_index = ID_KAIJU
        ob["center"] = info["center"]
    return {"root": root, "joints": joints, "parts": parts}


def pose(kaiju, angles):
    """Degrees about Blender's x, y, z at each joint. x up lifts the front; arms swing forward."""
    for name, a in angles.items():
        kaiju["joints"][name].rotation_euler = [math.radians(x) for x in a]


def open_jaw(kaiju, degrees, hinge=(-1.3, -3.2), lower=(-2.6, -4.5), upper=(0.3, -2.0)):
    """Swings the lower jaw down. The head is one skin, so every point gets a share of the swing:
    all of it below the mouth, none above, and the shares spread along the skin in between.
    That keeps each tooth with the gum it grows from. Numbers are (y, z) in the head's Roblox axes."""
    ob = kaiju["parts"]["Head"]
    me, c = ob.data, np.array(ob["center"])
    n = len(me.vertices)
    co = np.empty(n * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    p = np.stack([co[:, 0], co[:, 2], -co[:, 1]], 1) + c
    is_low = (p[:, 1] < lower[0]) & (p[:, 2] < lower[1])
    is_up = (p[:, 1] > upper[0]) | (p[:, 2] > upper[1])
    e = np.empty(len(me.edges) * 2, int); me.edges.foreach_get("vertices", e); e = e.reshape(-1, 2)
    w = (p[:, 1] < -1.8).astype(float)
    w[is_low], w[is_up] = 1, 0
    free = ~(is_low | is_up)
    count = np.bincount(e.ravel(), minlength=n).astype(float)
    for _ in range(900):
        total = np.bincount(e[:, 0], w[e[:, 1]], n) + np.bincount(e[:, 1], w[e[:, 0]], n)
        w[free] = (total / np.maximum(count, 1))[free]
    a = -np.radians(degrees) * w
    y, z = p[:, 1] - hinge[0], p[:, 2] - hinge[1]
    p[:, 1] = hinge[0] + y * np.cos(a) - z * np.sin(a)
    p[:, 2] = hinge[1] + y * np.sin(a) + z * np.cos(a)
    p -= c
    me.vertices.foreach_set("co", np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1).ravel()); me.update()


def raise_lure(kaiju, degrees, pivot=(3.0, -4.6)):
    """Maelgrim only: stands the stalk of its light more upright, so the light hangs over the
    head and not in front of the eyes. Pivot is (y, z) in the head's Roblox axes."""
    a = np.radians(degrees)

    def turn(y, z):
        y, z = y - pivot[0], z - pivot[1]
        return pivot[0] + y * np.cos(a) - z * np.sin(a), pivot[1] + y * np.sin(a) + z * np.cos(a)

    ob = kaiju["parts"]["Head"]
    me, c = ob.data, np.array(ob["center"])
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    p = np.stack([co[:, 0], co[:, 2], -co[:, 1]], 1) + c
    w = np.clip((p[:, 1] - 4.4) / 1.4, 0, 1) * (np.abs(p[:, 0]) < 1.9) * (p[:, 2] < -3.4)
    y, z = turn(p[:, 1], p[:, 2])
    p[:, 1], p[:, 2] = p[:, 1] + (y - p[:, 1]) * w, p[:, 2] + (z - p[:, 2]) * w
    p -= c
    me.vertices.foreach_set("co", np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1).ravel()); me.update()
    lure = kaiju["parts"]["Lure"]
    c = np.array(lure["center"])
    y, z = turn(c[1], c[2])
    lure.location += Vector((0, -(z - c[2]), y - c[1]))


def flat(name, color, glow=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = 0.9
    if glow:
        b.inputs["Emission Color"].default_value = (*color, 1); b.inputs["Emission Strength"].default_value = glow
    return m


WALL = flat("wall", (0.5, 0.5, 0.5))
LIT = flat("lit", (1.0, 0.85, 0.45), 2.0)
UNLIT = flat("unlit", (0.12, 0.12, 0.14))


def tower(at, size, seed, lit=0.62, tilt=(0, 0, 0), index=ID_TOWER, roof=True, floors_from=0.0, grain=1.3):
    """A plain block with rows of windows, some lit. `at` is the middle of its foot."""
    rng = np.random.default_rng(seed)
    w, d, h = size
    bm = bmesh.new()

    def box(cx, cy, z0, sx, sy, sz, mat):
        got = bmesh.ops.create_cube(bm, size=1)
        for v in got["verts"]:
            v.co = Vector((cx + v.co.x * sx, cy + v.co.y * sy, z0 + (v.co.z + 0.5) * sz))
        for f in {f for v in got["verts"] for f in v.link_faces}: f.material_index = mat

    box(0, 0, 0, w, d, h, 0)
    if roof:
        kind = rng.integers(0, 3) if roof is True else roof
        if kind == 0:
            box(0, 0, h, w * 0.6, d * 0.6, h * 0.08 + 0.6, 0); box(w * 0.1, 0, h, 0.16, 0.16, h * 0.08 + 3.2, 0)
        elif kind == 1:
            box(-w * 0.2, d * 0.1, h, w * 0.3, d * 0.3, 0.9, 0); box(w * 0.22, -d * 0.15, h, 0.14, 0.14, 2.4, 0)
        else:
            box(0, 0, h, w * 0.82, d * 0.82, 0.5, 0)
    # Windows: quads a hair off the wall, on all four sides.
    cols_w, cols_d = max(2, round(w / grain)), max(2, round(d / grain))
    rows = max(2, round(h / (grain * 1.15)))
    for side, (cols, span, nx, ny) in enumerate(((cols_w, w, 0, 1), (cols_w, w, 0, -1), (cols_d, d, 1, 0), (cols_d, d, -1, 0))):
        for r in range(rows):
            z = (r + 0.5) * h / rows
            if z < floors_from: continue
            for c in range(cols):
                u = (c + 0.5) / cols * span - span / 2
                hw, hh = span / cols * 0.3, h / rows * 0.29
                off = (d if ny else w) / 2 + 0.03
                if ny:
                    pts = [(u - hw, ny * off, z - hh), (u + hw, ny * off, z - hh), (u + hw, ny * off, z + hh), (u - hw, ny * off, z + hh)]
                else:
                    pts = [(nx * off, u - hw, z - hh), (nx * off, u + hw, z - hh), (nx * off, u + hw, z + hh), (nx * off, u - hw, z + hh)]
                if (ny or nx) < 0: pts.reverse()
                if nx > 0: pts.reverse()
                f = bm.faces.new([bm.verts.new(q) for q in pts])
                f.material_index = 1 if rng.random() < lit else 2
    me = bpy.data.meshes.new("tower"); bm.to_mesh(me); bm.free()
    for m in (WALL, LIT, UNLIT): me.materials.append(m)
    ob = bpy.data.objects.new("tower", me); scene.collection.objects.link(ob)
    ob.location = (at[0], at[1], GROUND if len(at) < 3 else at[2])
    ob.rotation_euler = [math.radians(a) for a in tilt]
    ob.pass_index = index
    return ob


def paint_pot(name, r, g, b):
    """A flat colour given as it should look on screen (0-255)."""
    return flat(name, tuple((c / 255) ** 2.2 for c in (r, g, b)))


BUS = [paint_pot("bus_body", 255, 200, 10), paint_pot("bus_glass", 28, 30, 66), paint_pot("bus_tyre", 24, 20, 24),
       paint_pot("bus_hub", 214, 214, 222), paint_pot("bus_band", 244, 58, 44), paint_pot("bus_lamp", 255, 250, 236)]


def bus(length=10.0, height=2.3, width=2.1, bend=0.0):
    """An empty city bus, lying along x with its side to +y and its wheels to -z, centred on
    its middle. `bend` folds it in the middle, as a thing bitten would. No one is aboard: the
    windows are plain dark glass."""
    bm = bmesh.new()
    L, H, W = length / 2, height, width / 2

    def box(x0, x1, y0, y1, z0, z1, mat):
        got = bmesh.ops.create_cube(bm, size=1)
        for v in got["verts"]:
            v.co = Vector(((x0 + x1) / 2 + v.co.x * (x1 - x0), (y0 + y1) / 2 + v.co.y * (y1 - y0), (z0 + z1) / 2 + v.co.z * (z1 - z0)))
        for f in {f for v in got["verts"] for f in v.link_faces}: f.material_index = mat

    z0 = -H / 2
    box(-L, L, -W, W, z0 + 0.28 * H, z0 + H, 0)                       # body
    box(-L * 0.985, L * 0.985, -W * 0.96, W * 0.96, z0 + 0.14 * H, z0 + 0.3 * H, 2)   # dark underside
    box(-L, L, -W - 0.02, W + 0.02, z0 + 0.36 * H, z0 + 0.47 * H, 4)   # band along the side
    count = 6
    for side in (-1, 1):
        for i in range(count):
            a = -L + 0.07 * length + i * (0.86 * length / count)
            box(a, a + 0.86 * length / count * 0.76, side * W - 0.03, side * W + 0.03, z0 + 0.56 * H, z0 + 0.88 * H, 1)
        for x in (-L * 0.62, L * 0.62):
            wheel = bmesh.ops.create_cone(bm, cap_ends=True, segments=14, radius1=0.25 * H, radius2=0.25 * H, depth=0.34)
            hub = bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=0.11 * H, radius2=0.11 * H, depth=0.4)
            for got, mat in ((wheel, 2), (hub, 3)):
                for v in got["verts"]:
                    v.co = Vector((x + v.co.x, side * (W - 0.1) + v.co.z, z0 + 0.25 * H + v.co.y))
                for f in {f for v in got["verts"] for f in v.link_faces}: f.material_index = mat
    for end in (-1, 1):                                                # windscreen and lamps
        box(end * L - 0.03, end * L + 0.03, -W * 0.82, W * 0.82, z0 + 0.52 * H, z0 + 0.9 * H, 1)
        for y in (-W * 0.6, W * 0.6):
            box(end * L - 0.04, end * L + 0.04, y - 0.16, y + 0.16, z0 + 0.32 * H, z0 + 0.42 * H, 5)
    if bend:
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, 0), plane_no=(1, 0, 0))
        k = math.tan(math.radians(bend))
        for v in bm.verts:
            v.co.z += abs(v.co.x) * k
    me = bpy.data.meshes.new("bus"); bm.to_mesh(me); bm.free()
    for m in BUS: me.materials.append(m)
    ob = bpy.data.objects.new("bus", me); scene.collection.objects.link(ob)
    ob.pass_index = ID_PROP
    return ob


_sheets = {}


def props(file, names, at=(0, 0, 0), turn=(0, 0, 0), scale=1.0, hide=()):
    """Things from one of the game's prop sheets, put together as the game does it. `turn` is in
    degrees about Blender's x, y, z. A lamp of a thing is its own piece, called <name>_Glow."""
    if file not in _sheets:
        before = set(scene.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(PROPS_DIR, f"{file}.glb"))
        _sheets[file] = {o.name.split(".")[0]: o for o in scene.objects if o not in before}
        for o in _sheets[file].values(): o.hide_render = True
    where = json.load(open(os.path.join(PROPS_DIR, f"{file.lower()}.json")))
    where = where.get("meshes", where)
    root = bpy.data.objects.new(f"{file}_root", None); scene.collection.objects.link(root)
    root.location, root.rotation_euler, root.scale = at, [math.radians(a) for a in turn], (scale,) * 3
    for name in names:
        for piece in (name, f"{name}_Glow"):
            if piece not in _sheets[file] or piece in hide: continue
            ob = _sheets[file][piece].copy(); scene.collection.objects.link(ob)
            ob.parent, ob.location, ob.rotation_euler = root, to_blender(where[piece]["center"]), (0, 0, 0)
            ob.hide_render, ob.pass_index = False, ID_PROP
    return root


def mine(at, turn=(0, 0, 0), scale=1.0):
    """The bomb a climber leaves on a kaiju's back (MineShape.luau): a dark disc, stripes, a lamp."""
    pots = [paint_pot("mine_dark", 46, 48, 58), paint_pot("mine_stripe", 255, 200, 10), flat("mine_lamp", (1, 0.02, 0.01), 2.0)]
    bm = bmesh.new()

    def add(got, mat):
        for f in {f for v in got["verts"] for f in v.link_faces}: f.material_index = mat

    add(bmesh.ops.create_cone(bm, cap_ends=True, segments=40, radius1=5.5, radius2=5.2, depth=1.6), 0)
    for aside in (-3.3, 0, 3.3):
        long = 2 * math.sqrt(5.2 ** 2 - (abs(aside) + 0.7) ** 2)
        got = bmesh.ops.create_cube(bm, size=1)
        for v in got["verts"]: v.co = Vector((aside + v.co.x * 1.4, v.co.y * long, 0.86 + v.co.z * 0.3))
        add(got, 1)
    got = bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=1.7)
    for v in got["verts"]: v.co.z += 1.3
    add(got, 2)
    me = bpy.data.meshes.new("mine"); bm.to_mesh(me); bm.free()
    for m in pots: me.materials.append(m)
    ob = bpy.data.objects.new("mine", me); scene.collection.objects.link(ob)
    ob.location, ob.rotation_euler, ob.scale, ob.pass_index = at, [math.radians(a) for a in turn], (scale,) * 3, ID_PROP
    return ob


def chunk(at, size, seed, index=ID_HELD):
    """A lump of broken wall."""
    rng = np.random.default_rng(seed)
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=size)
    for v in bm.verts: v.co *= rng.uniform(0.6, 1.25)
    me = bpy.data.meshes.new("chunk"); bm.to_mesh(me); bm.free(); me.materials.append(WALL)
    ob = bpy.data.objects.new("chunk", me); scene.collection.objects.link(ob)
    ob.location, ob.pass_index = at, index
    ob.rotation_euler = rng.uniform(0, 6, 3)
    return ob


# ---- build the shot -------------------------------------------------------------------------
k = SHOT.get("kaiju", {})
kaiju = load_kaiju(k["kind"], k.get("at", (0, 0, 0)), k.get("turn", 0), k.get("scale", 1)) if k else None
if k.get("only"):
    for name, part in kaiju["parts"].items(): part.hide_render = name not in k["only"]
for p in SHOT.get("props", ()):
    props(**p)
for m in SHOT.get("mines", ()):
    mine(**m)
if k.get("jaw"):
    open_jaw(kaiju, k["jaw"], **k.get("jaw_at", {}))
if k.get("lure"):
    raise_lure(kaiju, k["lure"])
for part, by in k.get("grow", {}).items():
    kaiju["parts"][part].scale = (by,) * 3
if k:
    pose(kaiju, k.get("pose", {}))
for hide in k.get("hide", ()):
    kaiju["parts"][hide].hide_render = True
for t in SHOT.get("towers", ()):
    tower(**t)
for c in SHOT.get("chunks", ()):
    chunk(**c)
for h in SHOT.get("held", ()):
    # Something that rides on a limb (a bus or a tower in the jaws, rubble falling from it): placed in
    # that limb's own space, so it follows the pose.
    if "bus" in h:
        ob = bus(**h["bus"])
    elif "size" in h and not isinstance(h["size"], (int, float)):
        ob = tower(at=(0, 0, 0), size=h["size"], seed=h["seed"], index=ID_HELD, roof=h.get("roof", 2), grain=h.get("grain", 1.3), lit=h.get("lit", 0.62))
    else:
        ob = chunk((0, 0, 0), h["size"], h["seed"])
    ob.parent = kaiju["parts"][h["part"]]
    ob.location, ob.rotation_euler = h["at"], [math.radians(a) for a in h.get("tilt", (0, 0, 0))]

cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
c = SHOT["camera"]
cam.data.lens = c["lens"]; cam.data.clip_end = 2000
cam.location = c["at"]
cam.rotation_euler = (Vector(c["look"]) - Vector(c["at"])).to_track_quat("-Z", "Y").to_euler()
cam.rotation_euler.rotate_axis("Z", math.radians(c.get("roll", 0)))

sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); scene.collection.objects.link(sun)
sun.data.energy, sun.data.angle = 4.0, 0.02
# "sun" is where the light comes from, as seen from the kaiju.
sun.rotation_euler = (-Vector(SHOT.get("sun", (-0.5, 0.8, 0.7)))).to_track_quat("-Z", "Y").to_euler()
w = bpy.data.worlds.new("w"); scene.world = w; w.use_nodes = True
bg = next(x for x in w.node_tree.nodes if x.type == "BACKGROUND")
bg.inputs[0].default_value, bg.inputs[1].default_value = (1, 1, 1, 1), 0.25

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = SAMPLES
scene.cycles.use_denoising = False
scene.cycles.max_bounces = 2
scene.render.threads_mode, scene.render.threads = "FIXED", 5
scene.render.resolution_x = scene.render.resolution_y = SIZE
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.cycles.pixel_filter_type = "BLACKMAN_HARRIS"
scene.view_settings.view_transform = "Standard"
vl = scene.view_layers[0]
for p in ("combined", "z", "normal", "diffuse_color", "diffuse_direct", "emit", "object_index", "ambient_occlusion"):
    setattr(vl, f"use_pass_{p}", True)
os.makedirs(out, exist_ok=True)
# Blender 5 writes the extra layers only through a File Output node.
PASSES = {"Image": "Combined", "Diffuse Color": "DiffCol", "Diffuse Direct": "DiffDir", "Emission": "Emit",
          "Normal": "Normal", "Depth": "Depth", "Object Index": "IndexOB", "Ambient Occlusion": "AO"}
tree = bpy.data.node_groups.new("layers", "CompositorNodeTree")
scene.compositing_node_group = tree
layers = tree.nodes.new("CompositorNodeRLayers")
save = tree.nodes.new("CompositorNodeOutputFile")
save.directory, save.file_name = os.path.abspath(out), shot_name
save.format.media_type = "MULTI_LAYER_IMAGE"
save.format.file_format = "OPEN_EXR_MULTILAYER"
save.format.color_depth = "32"
save.file_output_items.clear()
for socket, name in PASSES.items():
    src = layers.outputs[socket]
    kind = {"VALUE": "FLOAT", "VECTOR": "VECTOR", "RGBA": "RGBA"}[src.type]
    save.file_output_items.new(kind, name)
    tree.links.new(src, save.inputs[name])
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = os.path.join(out, f"{shot_name}_beauty.png")
bpy.ops.render.render(write_still=True)
exr = next(os.path.join(out, f) for f in sorted(os.listdir(out)) if f.startswith(shot_name) and f.endswith(".exr"))

import OpenImageIO as oiio
# The file holds one part per layer.
src = oiio.ImageInput.open(exr)
parts, sub = {}, 0
while src.seek_subimage(sub, 0):
    spec = src.spec()
    data = np.asarray(src.read_image(sub, 0, 0, spec.nchannels, "float")).reshape(spec.height, spec.width, spec.nchannels)
    for i, c in enumerate(spec.channelnames):
        parts[c if "." in c else f"{spec.getattribute('name')}.{c}"] = data[..., i]
    sub += 1
src.close()


def layer(key, n):
    got = sorted((c for c in parts if c.split(".")[-2] == key), key=lambda c: "RGBAXYZVW".index(c[-1]) if c[-1] in "RGBAXYZVW" else 9)
    if len(got) < n:
        raise SystemExit(f"no layer {key} in {sorted(parts)}")
    return np.stack([parts[c] for c in got[:n]], -1).astype(np.float32)


rot = np.array(cam.matrix_world.to_3x3().inverted())
np.savez_compressed(
    os.path.join(out, f"{shot_name}.npz"),
    rgba=layer("Combined", 4), color=layer("DiffCol", 3), light=layer("DiffDir", 3), glow=layer("Emit", 3),
    normal=layer("Normal", 3), depth=layer("Depth", 1)[..., 0], index=layer("IndexOB", 1)[..., 0], ao=layer("AO", 3)[..., 0],
    camera=rot.astype(np.float32),
)
os.remove(exr)
print("WROTE", os.path.join(out, f"{shot_name}.npz"), sorted(parts))
