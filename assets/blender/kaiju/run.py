"""Builds one kaiju: meshes, texture sheets, GLB, manifest and preview renders."""
import json, math, os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
import numpy as np
import importlib
from sculpt import *
from surface import relief, paint, STORM, CRACK, CLOUD, STONE, BASALT, SLAB

# A job is kaiju:Upper or kaiju:Lower to mesh and bake one sheet, then kaiju:join to put the
# halves together, export and render. The two bakes do not depend on each other.
out, job = sys.argv[sys.argv.index("--") + 1:][:2]
kind, stage = job.split(":")
quick = os.environ.get("QUICK") == "1"
SIZE = 512 if quick else 1024
SHEETS = {"Upper": ("UpperTorso", "Head"), "Lower": ("LowerTorso", "RightUpperArm", "RightLowerArm", "RightHand", "RightUpperLeg", "RightLowerLeg", "RightFoot")}
body = importlib.import_module(kind)
name = kind.capitalize()
theme, limbs, glows = body.THEME, body.limbs(), body.glows()
t0 = time.time()
def say(*a): print(f"[{time.time() - t0:5.1f}s]", *a, flush=True)

bpy.ops.wm.read_homefile(use_empty=True)
scene = bpy.context.scene
to_blender = lambda v: np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1)
from_blender = lambda v: np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1)


def body_distance(p):
    """The whole creature, for shading where one limb darkens another."""
    d = np.full(len(p), 20.0, F)
    flipped = p * np.array([-1, 1, 1], F)
    for limb in limbs:
        r = np.array(REST[limb.name], F)
        d = np.minimum(d, limb.distance(p - r, near=3.2)[0])
        if limb.name.startswith("Right"):
            d = np.minimum(d, limb.distance(flipped - r, near=3.2)[0])
    return d


def make(limb):
    v, q = surface_nets(limb)
    r = np.array(REST.get(limb.name, (0, 0, 0)), F)
    # Big facets and billows go into the mesh itself, so they show against the sky.
    f = lambda p: limb.distance(p, near=1.5)[0]
    order = np.lexsort(np.floor(v / 2).T)
    back = np.argsort(order)
    def push(p):
        n = gradient(f, p, 0.08)
        d, m, i = limb.distance(p, near=1.5)
        lift = relief(p + r, m, i) * np.isin(m, (CLOUD, STONE, BASALT, SLAB))
        return p + n * (lift - d)[:, None]
    v = chunks(push, v[order], 6000)[back]
    me = bpy.data.meshes.new(limb.name)
    me.from_pydata(to_blender(v).tolist(), [], q.tolist())
    ob = bpy.data.objects.new(limb.name, me)
    scene.collection.objects.link(ob)
    # Drop crumbs the smooth joins can leave behind.
    bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
    seen, islands = set(), []
    for s in bm.verts:
        if s.index in seen: continue
        stack, isle = [s], []
        seen.add(s.index)
        while stack:
            x = stack.pop(); isle.append(x)
            for e in x.link_edges:
                y = e.other_vert(x)
                if y.index not in seen: seen.add(y.index); stack.append(y)
        islands.append(isle)
    for isle in islands:
        if len(isle) < 60: bmesh.ops.delete(bm, geom=isle, context="VERTS")
    bm.to_mesh(me); bm.free()
    total = sum(len(p.vertices) - 2 for p in me.polygons)
    mod = ob.modifiers.new("d", "DECIMATE"); mod.ratio = min(1, limb.triangles / total); mod.use_collapse_triangulate = True
    bpy.context.view_layer.objects.active = ob
    for x in scene.objects: x.select_set(x == ob)
    bpy.ops.object.modifier_apply(modifier="d")
    me.validate(); me.shade_smooth()
    say(limb.name, total, "->", len(me.polygons), "islands", len(islands))
    return ob


half = lambda s: os.path.join(out, f"{kind}_{s}.blend")
if stage == "join":
    objects = {}
    for s in SHEETS:
        with bpy.data.libraries.load(half(s)) as (src, dst): dst.objects = list(src.objects)
        for ob in dst.objects:
            scene.collection.objects.link(ob); objects[ob.name] = ob
    glow_objects = [(bone, objects.pop(limb.name), limb.name, color) for bone, limb, color in glows]
else:
    objects = {limb.name: make(limb) for limb in limbs if limb.name in SHEETS[stage]}
    if stage == "Upper":
        for bone, limb, color in glows: make(limb)


def unwrap(names):
    """One layout shared by all the limbs of a sheet; the head gets more room than its size."""
    for x in scene.objects: x.select_set(x.name in names)
    kept = {}
    for n in names:
        ob = objects[n]
        me = ob.data
        co = np.empty(len(me.vertices) * 3, F); me.vertices.foreach_get("co", co); kept[n] = co.copy()
        # Laid out on a smoothed copy: every dent would otherwise start a new island.
        ed = np.empty(len(me.edges) * 2, np.int32); me.edges.foreach_get("vertices", ed); ed = ed.reshape(-1, 2)
        co = co.reshape(-1, 3); count = np.bincount(ed.ravel(), minlength=len(co))[:, None]
        for _ in range(3):
            total = np.zeros_like(co); np.add.at(total, ed[:, 0], co[ed[:, 1]]); np.add.at(total, ed[:, 1], co[ed[:, 0]])
            co = 0.5 * co + 0.5 * total / np.maximum(count, 1)
        co = co.ravel().astype(F)
        me.vertices.foreach_set("co", co * (1.35 if n == "Head" else 1.1 if n == "RightHand" else 1)); me.update()
    bpy.context.view_layer.objects.active = objects[names[0]]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.004, area_weight=0.3, correct_aspect=False, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=0.004, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    for n in names:
        objects[n].data.vertices.foreach_set("co", kept[n]); objects[n].data.update()


def bake(sheet, names):
    C = np.zeros((SIZE, SIZE, 3), F); N = np.zeros((SIZE, SIZE, 3), F); N[:] = (0.5, 0.5, 1)
    R = np.full((SIZE, SIZE), 0.8, F); E = np.zeros((SIZE, SIZE, 3), F); have = np.zeros((SIZE, SIZE), bool)
    for n in names:
        limb = next(l for l in limbs if l.name == n); me = objects[n].data
        me.calc_tangents()
        L = len(me.loops)
        def loops(attr, w):
            a = np.empty(L * w, F); me.loops.foreach_get(attr, a); return a.reshape(L, w) if w > 1 else a
        vi = np.empty(L, np.int32); me.loops.foreach_get("vertex_index", vi)
        co = np.empty(len(me.vertices) * 3, F); me.vertices.foreach_get("co", co)
        P = from_blender(co.reshape(-1, 3))[vi]
        NO, TA, SG = from_blender(loops("normal", 3)), from_blender(loops("tangent", 3)), loops("bitangent_sign", 1)
        uv = np.empty(L * 2, F); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(L, 2)
        px = np.stack([uv[:, 0] * SIZE - 0.5, (1 - uv[:, 1]) * SIZE - 0.5], 1)
        where, tri, bary = [], [], []
        for t in range(L // 3):
            a, b, c = px[3 * t:3 * t + 3]
            x0, y0 = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int), 0)
            x1, y1 = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int), SIZE - 1)
            det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
            if abs(det) < 1e-9: continue
            ys, xs = np.mgrid[y0:y1 + 1, x0:x1 + 1]
            u = ((xs - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (ys - a[1])) / det
            v = ((b[0] - a[0]) * (ys - a[1]) - (xs - a[0]) * (b[1] - a[1])) / det
            ok = (u >= -0.02) & (v >= -0.02) & (u + v <= 1.02)
            if ok.any():
                where.append(np.stack([ys[ok], xs[ok]], 1)); tri.append(np.full(ok.sum(), t))
                bary.append(np.stack([1 - u[ok] - v[ok], u[ok], v[ok]], 1))
        where, tri, bary = np.concatenate(where), np.concatenate(tri), np.concatenate(bary).astype(F)
        def lerp(a): return sum(a[tri * 3 + i] * bary[:, i:i + 1] for i in range(3))
        p, nn, ta, sg = lerp(P), lerp(NO), lerp(TA), SG[tri * 3]
        nn /= np.linalg.norm(nn, axis=1, keepdims=True)
        order = np.lexsort(np.floor(p / 2.5).T)
        r = np.array(REST[n], F)
        skin = dict(theme, veins=None) if n in theme["veins"].get("not", ()) else theme
        data = np.concatenate([p, nn], 1)[order].astype(F)

        def shade(x):
            q, low = x[:, :3], x[:, 3:]
            full = lambda s: (lambda d, m, i: d - relief(s + r, m, i))(*limb.distance(s, near=1.6))
            start = q
            for _ in range(4):
                q = q - low * (full(q) * F(0.85))[:, None]
                q = start + np.clip(q - start, -0.9, 0.9)
            normal = gradient(full, q, 0.035)
            plain = gradient(lambda s: limb.distance(s, near=1.6)[0], q, 0.12)
            # Where the search slid off onto something else, trust the mesh.
            bad = (normal * low).sum(1) < 0.05
            normal[bad] = low[bad]; plain[bad] = low[bad]
            _, mat, pid = limb.distance(q, near=1.6)
            e = F(0.32)
            edge = (limb.distance(q - plain * e, near=1.6)[0] + e) / e
            shut = np.zeros(len(q), F)
            for h, w in ((0.35, 0.3), (0.9, 0.3), (1.9, 0.25), (3.0, 0.15)):
                shut += w * np.clip((h - body_distance(q + r + (0.6 * plain + 0.4 * normal) * F(h))) / h, 0, 1.2)
            col, rough, glow = paint(q + r, normal, plain[:, 1], mat, pid, edge, np.clip(1 - shut, 0, 1), skin)
            return np.concatenate([normal, col, rough[:, None], glow], 1).astype(F)
        got = chunks(shade, data, 5000)[np.argsort(order)]
        normal = got[:, :3]
        ta = ta - nn * (ta * nn).sum(1, keepdims=True); ta /= np.linalg.norm(ta, axis=1, keepdims=True) + 1e-9
        bi = np.cross(nn, ta) * sg[:, None]
        # from_blender keeps handedness, so the cross product still points the right way.
        tn = np.stack([(normal * ta).sum(1), (normal * bi).sum(1), np.maximum((normal * nn).sum(1), 0.05)], 1)
        tn /= np.linalg.norm(tn, axis=1, keepdims=True)
        y, x = where.T
        N[y, x] = tn * 0.5 + 0.5; C[y, x] = got[:, 3:6]; R[y, x] = got[:, 6]; E[y, x] = got[:, 7:10]; have[y, x] = True
        say("baked", n, len(p))
    say(sheet, f"{have.mean():.0%} of the sheet used")
    for _ in range(8):
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            h2 = np.roll(have, (dy, dx), (0, 1)); fill = h2 & ~have
            for M in (C, N, R, E): M[fill] = np.roll(M, (dy, dx), (0, 1))[fill]
            have = have | fill
    C[~have] = C[have].mean(0)
    base = os.path.join(out, f"{name}_{sheet}")
    png(base + "_C.png", C); png(base + "_N.png", N); png(base + "_R.png", np.repeat(R[..., None], 3, 2)); png(base + "_E.png", E)


def image(path, data):
    i = bpy.data.images.load(path)
    if data: i.colorspace_settings.name = "Non-Color"
    return i


def material(sheet):
    m = bpy.data.materials.new(f"{name}_{sheet}"); m.use_nodes = True; t = m.node_tree
    b = next(x for x in t.nodes if x.type == "BSDF_PRINCIPLED")
    base = os.path.join(out, f"{name}_{sheet}")
    def tex(k, data=True):
        n = t.nodes.new("ShaderNodeTexImage"); n.image = image(f"{base}_{k}.png", data); return n
    t.links.new(tex("C", False).outputs[0], b.inputs["Base Color"])
    nm = t.nodes.new("ShaderNodeNormalMap"); t.links.new(tex("N").outputs[0], nm.inputs["Color"]); t.links.new(nm.outputs[0], b.inputs["Normal"])
    sp = t.nodes.new("ShaderNodeSeparateColor"); t.links.new(tex("R").outputs[0], sp.inputs[0]); t.links.new(sp.outputs[1], b.inputs["Roughness"])
    t.links.new(tex("E", False).outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 1.8
    return m


if stage != "join":
    unwrap(SHEETS[stage]); bake(stage, SHEETS[stage])
    bpy.ops.wm.save_as_mainfile(filepath=half(stage))
    sys.exit(0)

manifest = {"kaiju": kind, "meshes": {}}
for sheet, names in SHEETS.items():
    m = material(sheet)
    for n in names: objects[n].data.materials.append(m)


def finish(ob, label, bone, sheet=None, color=None):
    """Centres the mesh on its own box and records where that box sits in the limb."""
    me = ob.data
    co = np.empty(len(me.vertices) * 3, F); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    lo, hi = co.min(0), co.max(0); mid = (lo + hi) / 2
    me.vertices.foreach_set("co", (co - mid).ravel()); me.update()
    c, s = from_blender(mid[None])[0], np.abs(from_blender((hi - lo)[None])[0])
    ob.name = me.name = label
    manifest["meshes"][label] = {"bone": bone, "center": [round(float(x), 4) for x in c], "size": [round(float(x), 4) for x in s],
                                 "triangles": len(me.polygons), "sheet": sheet, "color": color}
    r = np.array(REST[bone.replace("Left", "Right")], F) * ([-1, 1, 1] if bone.startswith("Left") else [1, 1, 1])
    ob.location = to_blender((r + c)[None])[0].tolist()


final = []
for sheet, names in SHEETS.items():
    for n in names:
        ob = objects[n]
        if n.startswith("Right"):
            twin = ob.copy(); twin.data = ob.data.copy(); scene.collection.objects.link(twin)
            bm = bmesh.new(); bm.from_mesh(twin.data)
            for v in bm.verts: v.co.x = -v.co.x
            bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); bm.to_mesh(twin.data); bm.free()
            finish(twin, f"{name}_{n.replace('Right', 'Left')}", n.replace("Right", "Left"), sheet); final.append(twin)
        finish(ob, f"{name}_{n}", n, sheet); final.append(ob)
for bone, ob, label, color in glow_objects:
    m = bpy.data.materials.new(label); m.use_nodes = True
    b = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
    lin = [(c / 255) ** 2.2 for c in color] + [1]
    b.inputs["Base Color"].default_value = lin; b.inputs["Emission Color"].default_value = lin; b.inputs["Emission Strength"].default_value = 1.6
    ob.data.materials.append(m)
    finish(ob, f"{name}_{label}", bone, None, color); final.append(ob)
json.dump(manifest, open(os.path.join(out, f"{name}.json"), "w"), indent=1)
say("triangles", sum(m["triangles"] for m in manifest["meshes"].values()))

# Preview: front three-quarter, back three-quarter and the face.
scene.render.engine = "CYCLES"; scene.cycles.samples = 12; scene.cycles.use_denoising = True
scene.render.threads_mode = "FIXED"; scene.render.threads = 6
scene.render.resolution_x, scene.render.resolution_y = 680, 680
scene.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("w"); scene.world = w; w.use_nodes = True
bg = next(x for x in w.node_tree.nodes if x.type == "BACKGROUND"); bg.inputs[0].default_value = (0.42, 0.62, 0.9, 1); bg.inputs[1].default_value = 0.75
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.2; sun.data.angle = 0.03; sun.data.color = (1, 0.95, 0.86)
sun.rotation_euler = (math.radians(50), 0, math.radians(35)); scene.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); cam.data.lens = 52; scene.collection.objects.link(cam); scene.camera = cam
from mathutils import Vector
ground = bpy.data.meshes.new("g"); ground.from_pydata([(-200, -200, -13.6), (200, -200, -13.6), (200, 200, -13.6), (-200, 200, -13.6)], [], [(0, 1, 2, 3)])
go = bpy.data.objects.new("g", ground); scene.collection.objects.link(go)
gm = bpy.data.materials.new("g"); gm.use_nodes = True
next(x for x in gm.node_tree.nodes if x.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.2, 0.3, 0.12, 1); ground.materials.append(gm)
# Blender's front is +z out of the screen: the kaiju looks along +y here.
for shot, at, look in (("front", (26, 48, 6), (0, 0, -1)), ("back", (-30, -44, 14), (0, 0, 0)), ("face", (13, 25, 9), (0, 3, 6.5))):
    cam.location = at; cam.rotation_euler = (Vector(look) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(out, f"{name}_{shot}.png"); bpy.ops.render.render(write_still=True)
say("rendered")
go.select_set(False)
for x in scene.objects: x.select_set(x in final)
for ob in final: ob.location = (0, 0, 0)
bpy.ops.export_scene.gltf(filepath=os.path.join(out, f"{name}.glb"), export_format="GLB", use_selection=True, export_image_format="AUTO")
# Each half on its own too, so a fix to one does not mean uploading both again.
for sheet, names in SHEETS.items():
    for x in scene.objects: x.select_set(x in final and x.name.removeprefix(name + "_").replace("Left", "Right") in names)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, f"{name}_{sheet}.glb"), export_format="GLB", use_selection=True, export_image_format="AUTO")
say("exported")
