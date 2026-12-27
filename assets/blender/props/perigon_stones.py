# Makes the stones round Perigon's shoulders smaller, most of all those before its chest, where
# its weak spot is. Each shrinks about its own middle, so the picture on them still fits.
# blender -b --python perigon_stones.py -- Moonkin.glb PerigonFormA_Glow.glb <out folder>
import bpy, sys
from mathutils import Vector
kin, glow, out = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_homefile(use_empty=True)
bpy.ops.import_scene.gltf(filepath=kin)
rock = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("PerigonFormA") and "Glow" not in o.name)
for o in list(bpy.data.objects):
    if o is not rock: bpy.data.objects.remove(o)
bpy.ops.import_scene.gltf(filepath=glow)
lit = next(o for o in bpy.data.objects if o is not rock and o.type == "MESH")
def box(o):
    w = [o.matrix_world @ v.co for v in o.data.vertices]
    return [tuple(round(f(p[i] for p in w), 3) for i in range(3)) for f in (min, max)]
print("BEFORE", rock.name, box(rock), lit.name, box(lit), rock.location, lit.location, rock.matrix_world, lit.matrix_world)
def islands(o):
    # Split along the seams of the picture, so find what touches by position.
    vs = o.data.vertices; near = {}
    parent = list(range(len(vs)))
    def f(a):
        while parent[a] != a: parent[a] = parent[parent[a]]; a = parent[a]
        return a
    for v in vs:
        k = tuple(round(c, 3) for c in v.co)
        if k in near: parent[f(v.index)] = f(near[k])
        else: near[k] = v.index
    for e in o.data.edges: parent[f(e.vertices[0])] = f(e.vertices[1])
    groups = {}
    for v in vs: groups.setdefault(f(v.index), []).append(v.index)
    return list(groups.values())
def middle(o, g):
    p = [o.matrix_world @ o.data.vertices[i].co for i in g]
    return Vector([(min(q[k] for q in p) + max(q[k] for q in p)) / 2 for k in range(3)])
rocks = [(g, middle(rock, g)) for g in islands(rock)]
shards = [(g, middle(lit, g)) for g in islands(lit)]
print("COUNT", len(rocks), len(shards))
# The two are each centred on their own box; put the lit half back where it belongs.
best = min(((sum(min(((r[1].x - c.x - dx) ** 2 + (r[1].y - c.y - dy) ** 2) for r in rocks) for _, c in shards), dx, dy) for dx in (1.1, -1.1, 0) for dy in (0.17, -0.17, 0)))
print("BEST", best)
shift = Vector((best[1], best[2], -4.78))
lo, hi = min(c.y for _, c in rocks), max(c.y for _, c in rocks)
def share(c):
    t = (c.y - lo) / (hi - lo)  # 1 at the front, 0 at the back
    return 0.92 - 0.42 * min(1, t * 1.25)
for o, sets in ((rock, rocks), (lit, shards)):
    inv = o.matrix_world.inverted()
    for g, c in sets:
        d = shift if o is lit else Vector()
        home = min(rocks, key=lambda r: (r[1] - c - d).to_2d().length)[1]
        k = share(home); home = home - d
        for i in g:
            v = o.data.vertices[i]
            v.co = inv @ (home + (o.matrix_world @ v.co - home) * k)
    o.data.update()
# Both are centred on their boxes again by Roblox, so say where those middles are now.
print("AFTER", box(rock), box(lit), [round((a + b) / 2, 4) for a, b in zip(*box(rock))], [round((a + b) / 2, 4) for a, b in zip(*box(lit))])
for o, name in ((rock, "PerigonFormA_Small"), (lit, "PerigonFormA_SmallGlow")):
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    o.name = name
    o.data.materials.clear()
    bpy.ops.export_scene.gltf(filepath=f"{out}/{name}.glb", use_selection=True, export_format="GLB", export_yup=True)
