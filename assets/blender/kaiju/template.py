"""Writes src/world/KaijuMeshes.rbxmx: every uploaded kaiju mesh, sorted by kaiju and limb.

    python3 template.py DIR_WITH_MANIFESTS

The manifests (Brontide.json and the others) come out of run.py and the uploaded ids live in
mesh_ids.json next to this file. Layout: Meshes / <Kaiju> / <avatar part> / <mesh>. A limb's own
mesh is called Body and takes a sheet from src/world/KaijuSheets.rbxm; the rest are plain neon.
Each pivot is the middle of the avatar part the mesh hangs on.
"""
import json, os, sys

here = os.path.dirname(os.path.abspath(__file__))
ids = json.load(open(os.path.join(here, "mesh_ids.json")))
NEON, PLASTIC = 288, 272
# Shown until a sheet has loaded, so a slow connection sees a plain kaiju and not a white one.
PLAIN = {"Brontide": (112, 98, 158), "Tecton": (150, 138, 120), "Maelgrim": (38, 92, 108), "Perigon": (150, 153, 164)}
count = 0


def item(kind, name, inside="", props=""):
    global count
    count += 1
    return f'<Item class="{kind}" referent="K{count}"><Properties><string name="Name">{name}</string>{props}</Properties>\n{inside}</Item>\n'


def vector(tag, v):
    return f'<Vector3 name="{tag}"><X>{v[0]:.4f}</X><Y>{v[1]:.4f}</Y><Z>{v[2]:.4f}</Z></Vector3>'


kinds = ""
for kind in ("Brontide", "Tecton", "Maelgrim", "Perigon"):
    limbs = {}
    for name, m in json.load(open(os.path.join(sys.argv[1], kind + ".json")))["meshes"].items():
        short = "Body" if m["sheet"] else name.split("_", 1)[1]
        r, g, b = m["color"] or PLAIN[kind]
        x, y, z = (-c for c in m["center"])
        limbs.setdefault(m["bone"], []).append(item("MeshPart", short, props=(
            '<bool name="CanCollide">false</bool><bool name="CanQuery">false</bool><bool name="CanTouch">false</bool>'
            '<bool name="Massless">true</bool>'
            f'<token name="Material">{PLASTIC if m["sheet"] else NEON}</token><token name="CollisionFidelity">2</token>'
            # The simplified far version of a head loses the middle of its tusks and horns.
            f'<token name="RenderFidelity">{1 if short == "Body" and m["bone"] == "Head" else 0}</token>'
            f'<Color3uint8 name="Color3uint8">{0xFF000000 | r << 16 | g << 8 | b}</Color3uint8>'
            f'<Content name="MeshId"><url>rbxassetid://{ids[name]}</url></Content>'
            + vector("InitialSize", m["size"]) + vector("size", m["size"])
            + f'<CoordinateFrame name="PivotOffset"><X>{x:.4f}</X><Y>{y:.4f}</Y><Z>{z:.4f}</Z>'
            '<R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>')))
    kinds += item("Folder", kind, "".join(item("Folder", limb, "".join(parts)) for limb, parts in sorted(limbs.items())))
path = os.path.normpath(os.path.join(here, "../../../src/world/KaijuMeshes.rbxmx"))
open(path, "w").write('<roblox version="4">\n' + item("Folder", "Meshes", kinds) + "</roblox>\n")
print(len(ids), "meshes ->", path)
