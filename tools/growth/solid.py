"""Writes src/client/Effects/GrowthSolid.luau: where each evolution piece really is.

A piece is one mesh, and the box round a pair of antlers is mostly the gap between them.
The game cannot ask the mesh, so this cuts each box into cells and says which of them the
mesh passes through. Run it again when Forms.glb or Moonkin.glb changes:

    python3 tools/growth/solid.py
"""

import json
import math
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
# The small ones came later, and are in the game as PerigonFormA and PerigonFormA_Glow.
SOURCES = ["Forms.glb", "Moonkin.glb", "PerigonFormA_Small.glb", "PerigonFormA_SmallGlow.glb"]
OUT = ROOT / "src/client/Effects/GrowthSolid.luau"
# Cells along the longest side of a box.
CELLS = 20


def meshes(path):
    data = path.read_bytes()
    size = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20 : 20 + size])
    blob = data[28 + size :]

    def read(index):
        accessor = doc["accessors"][index]
        view = doc["bufferViews"][accessor["bufferView"]]
        at = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        kind = {5121: "B", 5123: "H", 5125: "I", 5126: "f"}[accessor["componentType"]]
        wide = {"SCALAR": 1, "VEC3": 3}[accessor["type"]]
        step = view.get("byteStride") or struct.calcsize("<" + kind) * wide
        return [
            struct.unpack_from("<" + kind * wide, blob, at + step * i)
            for i in range(accessor["count"])
        ]

    for node in doc["nodes"]:
        if "mesh" not in node or "Form" not in node.get("name", ""):
            continue
        points, triangles = [], []
        for part in doc["meshes"][node["mesh"]]["primitives"]:
            base = len(points)
            points += read(part["attributes"]["POSITION"])
            flat = [i[0] + base for i in read(part["indices"])]
            triangles += [flat[i : i + 3] for i in range(0, len(flat), 3)]
        yield node["name"], points, triangles


def cells(points, triangles):
    # Roblox turns a model half round when it comes in.
    points = [(-x, y, -z) for x, y, z in points]
    low = [min(p[a] for p in points) for a in range(3)]
    high = [max(p[a] for p in points) for a in range(3)]
    size = [max(high[a] - low[a], 1e-6) for a in range(3)]
    cell = max(size) / CELLS
    count = [max(1, round(size[a] / cell)) for a in range(3)]
    filled = set()
    for triangle in triangles:
        a, b, c = (points[i] for i in triangle)
        # Points close enough together that no cell the triangle crosses is missed.
        longest = max(math.dist(a, b), math.dist(b, c), math.dist(c, a))
        steps = max(1, math.ceil(longest / cell * 3))
        for i in range(steps + 1):
            for j in range(steps + 1 - i):
                u, v = i / steps, j / steps
                at = []
                for axis in range(3):
                    value = a[axis] + (b[axis] - a[axis]) * u + (c[axis] - a[axis]) * v
                    slot = int((value - low[axis]) / size[axis] * count[axis])
                    at.append(min(count[axis] - 1, slot))
                filled.add(tuple(at))
    return count, filled


def main():
    rows = {}
    for source in SOURCES:
        for name, points, triangles in meshes(ROOT / "exports/models/props" / source):
            (nx, ny, nz), filled = cells(points, triangles)
            bits = "".join(
                "1" if (x, y, z) in filled else "0"
                for z in range(nz)
                for y in range(ny)
                for x in range(nx)
            )
            bits += "0" * (-len(bits) % 4)
            packed = "".join(f"{int(bits[i:i + 4], 2):x}" for i in range(0, len(bits), 4))
            name = name.replace("_SmallGlow", "_Glow").replace("_Small", "")
            rows[name] = f'\t{name} = {{ x = {nx}, y = {ny}, z = {nz}, cells = "{packed}" }},'
            share = len(filled) / (nx * ny * nz)
            print(f"{name:28} {nx}x{ny}x{nz} {share:.0%} full")
    body = "\n".join(row for _, row in sorted(rows.items()))
    OUT.write_text(
        "--!strict\n\n"
        "-- Made by tools/growth/solid.py: do not edit. Each evolution piece's box cut into cells,\n"
        "-- and which of them the piece passes through: one bit each, x fastest, then y, then z.\n"
        "export type Solid = { x: number, y: number, z: number, cells: string }\n"
        "local GrowthSolid: { [string]: Solid } = {\n" + body + "\n}\n\n"
        "return table.freeze(GrowthSolid)\n"
    )


main()
