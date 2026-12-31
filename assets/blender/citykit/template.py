"""Writes src/world/CityKitMeshes.rbxmx: one MeshPart per uploaded kit mesh, ready to clone.

    python3 template.py MANIFEST.json

MANIFEST.json comes out of meshes.py. The uploaded mesh ids live in mesh_ids.json next to this
file. The matching materials are src/world/CityKitSheets.rbxm, saved from Studio because texture
maps on a SurfaceAppearance can only be set there.

Each part's pivot is the point the builder places it by: the foot of the wall line for panels,
the middle of the underside for everything else.
"""
import json, os, re, sys

here = os.path.dirname(os.path.abspath(__file__))
manifest = json.load(open(sys.argv[1]))
ids = json.load(open(os.path.join(here, "mesh_ids.json")))
SWATCH = 133335611291786
SHEETED = re.compile(r"(_|^StreetBox|^Ring|^Roof|^House|^Deck)")


def vector(tag, v):
    return f'<Vector3 name="{tag}"><X>{v[0]:.4f}</X><Y>{v[1]:.4f}</Y><Z>{v[2]:.4f}</Z></Vector3>'


out = ['<roblox version="4">', '<Item class="Folder" referent="KIT"><Properties><string name="Name">Meshes</string></Properties>']
for index, (name, mesh) in enumerate(sorted(ids.items())):
    entry = manifest[name]
    cx, cy, cz = entry["center"]
    panel = re.fullmatch(r"[A-Z][a-z]+\d?_(\d)(x\d)?", name)
    origin = int(panel.group(1)) * 4 if panel and not name.startswith("Box") else 0
    pivot = (origin - cx, -cy, -cz)
    texture = "" if SHEETED.search(name) else f"rbxassetid://{SWATCH}"
    out.append(
        f'<Item class="MeshPart" referent="M{index}"><Properties><string name="Name">{name}</string>'
        '<bool name="Anchored">true</bool><bool name="CanCollide">false</bool><bool name="CanQuery">false</bool>'
        '<bool name="CanTouch">false</bool><token name="Material">272</token><token name="CollisionFidelity">2</token>'
        '<token name="TopSurface">0</token><token name="BottomSurface">0</token>'
        '<Color3uint8 name="Color3uint8">4294967295</Color3uint8>'
        f'<Content name="MeshId"><url>rbxassetid://{mesh}</url></Content>'
        f'<Content name="TextureID">{f"<url>{texture}</url>" if texture else "<null></null>"}</Content>'
        + vector("InitialSize", entry["size"]) + vector("size", entry["size"])
        + f'<CoordinateFrame name="PivotOffset"><X>{pivot[0]:.4f}</X><Y>{pivot[1]:.4f}</Y><Z>{pivot[2]:.4f}</Z>'
        '<R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>'
        '</Properties></Item>'
    )
out += ["</Item>", "</roblox>", ""]
path = os.path.join(here, "../../../src/world/CityKitMeshes.rbxmx")
open(path, "w").write("\n".join(out))
print(len(ids), "meshes ->", os.path.normpath(path))
