"""What can be walked into on the big finds, worked out from the models themselves.

A model is cut into small cubes; a cube with enough of the model's skin in it is solid, and
so is one that nothing outside can get to. Neighbours are then joined into as few boxes as
will do. What lies flat on the ground is left out, so that nobody trips over it: decks and
paving get a thin plate of their own.

A packed model has its origin in its middle; the set's list says where its foot was.

    blender -b -P solids.py -- <model.glb> <set.json> <out.luau>
"""
import json
import math
import sys

import bpy
from mathutils import Vector

# Cube size across and up, and how high the lowest thing is that counts.
# Then plates: middle x, top, middle z, size x, size z (as Roblox has them).
KINDS = {
    "WreckRing": (9, 9, 3, []),
    "WreckHeart": (4.5, 6, 3.4, []),
    "WreckShard": (5, 6, 2, []),
    "WreckPod": (3, 3, 1, []),
    "WhaleBones": (6, 7, 3, []),
    "ColossusHead": (7, 7, 3, []),
    "ColossusHand": (5, 6, 3, []),
    "SunkenGate": (5, 6, 3.4, [(0, 1.8, 0, 36, 40)]),
    "OldGuardian": (7, 7, 3, []),
    "GuardianArm": (5, 5, 2, []),
    "PlaneNose": (4, 5, 3.2, [(0, 1.6, -14, 16, 46)]),
    "PlaneTail": (4, 5, 4.2, [(0, 2.4, -10, 14, 50)]),
}


def cells_of(name, across, up, least):
    mesh = bpy.data.objects[name]
    x, y, z = places[name]["center"]
    middle = Vector((x, -z, y))
    mesh.data.calc_loop_triangles()
    area = {}
    for tri in mesh.data.loop_triangles:
        a, b, c = (mesh.matrix_world @ mesh.data.vertices[i].co + middle for i in tri.vertices)
        n = max(1, math.ceil(max((b - a).length, (c - a).length, (c - b).length) / 1.2))
        bit = tri.area / (n * n)
        for i in range(n):
            for j in range(n - i):
                for k in range(2 if j < n - i - 1 else 1):
                    u, v = (i + (1 + k) / 3) / n, (j + (1 + k) / 3) / n
                    p = a + (b - a) * u + (c - a) * v
                    if p.z < least:
                        continue
                    key = (math.floor(p.x / across + 0.5), math.floor((p.z - least) / up), math.floor(-p.y / across + 0.5))
                    area[key] = area.get(key, 0) + bit
    return {key for key, a in area.items() if a > across * min(across, up) * 0.3}


def fill(cells):
    lo = [min(c[i] for c in cells) - 1 for i in range(3)]
    hi = [max(c[i] for c in cells) + 1 for i in range(3)]
    lo[1] += 1  # Nothing gets in from under the ground.
    outside, queue = set(), [(lo[0], hi[1], lo[2])]
    while queue:
        c = queue.pop()
        if c in outside or c in cells or any(c[i] < lo[i] or c[i] > hi[i] for i in range(3)):
            continue
        outside.add(c)
        for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)):
            queue.append((c[0] + d[0], c[1] + d[1], c[2] + d[2]))
    return {(x, y, z) for x in range(lo[0], hi[0] + 1) for y in range(lo[1], hi[1] + 1) for z in range(lo[2], hi[2] + 1)} - outside


def grow(cells, start):
    """The biggest box from one corner cube, whichever way round it is grown."""
    best = None
    for order in ((0, 1, 2), (1, 0, 2), (2, 1, 0), (0, 2, 1), (1, 2, 0), (2, 0, 1)):
        size = [1, 1, 1]
        for axis in order:
            while True:
                others = [i for i in range(3) if i != axis]
                edge = start[axis] + size[axis]
                face = []
                for i in range(size[others[0]]):
                    for j in range(size[others[1]]):
                        c = [0, 0, 0]
                        c[axis], c[others[0]], c[others[1]] = edge, start[others[0]] + i, start[others[1]] + j
                        face.append(tuple(c))
                if not all(c in cells for c in face):
                    break
                size[axis] += 1
        volume = size[0] * size[1] * size[2]
        if not best or volume > best[0]:
            best = (volume, tuple(start), tuple(size))
    return best


def boxes_of(cells):
    left, found = set(cells), []
    while left:
        _, at, size = max((grow(left, c) for c in left), key=lambda b: (b[0], b[1]))
        found.append((at, size))
        left -= {(at[0] + x, at[1] + y, at[2] + z) for x in range(size[0]) for y in range(size[1]) for z in range(size[2])}
    return found


source, listed, target = sys.argv[sys.argv.index("--") + 1:]
places = json.load(open(listed))
bpy.ops.wm.read_homefile(use_empty=True)
bpy.ops.import_scene.gltf(filepath=source)
bpy.context.view_layer.update()
lines = [
    "--!strict",
    "",
    "-- What can be walked into on the big finds: middle, then size. Written by",
    "-- assets/blender/props/solids.py out of the models; do not edit it by hand.",
    "",
    "return table.freeze({",
]
for name, (across, up, least, plates) in KINDS.items():
    cells = fill(cells_of(name, across, up, least))
    # Nobody misses a lone cube or two on something this size.
    small = 1 if len(cells) < 60 else 2 if len(cells) < 450 else 3
    boxes = [(at, size) for at, size in boxes_of(cells) if size[0] * size[1] * size[2] >= small]
    print(name, len(cells), "cubes", len(boxes), "boxes")
    lines.append(f"\t{name} = {{")
    for (x, y, z), (w, h, d) in boxes:
        # The lowest go down into the ground.
        foot = least + y * up if y > 0 else -2
        top = least + (y + h) * up
        mid = ((x + (w - 1) / 2) * across, (foot + top) / 2, (z + (d - 1) / 2) * across)
        lines.append("\t\t{ %s }," % ", ".join(f"{v:.4g}" for v in (*mid, w * across, top - foot, d * across)))
    for x, top, z, w, d in plates:
        lines.append("\t\t{ %s }," % ", ".join(f"{v:.4g}" for v in (x, top - 1, z, w, 2, d)))
    lines.append("\t},")
lines.append("}) :: { [string]: { { number } } }")
open(target, "w").write("\n".join(lines) + "\n")
