"""Writes src/world/ReefMeshes.rbxmx from what reef.py and trees.py printed and the ids
Roblox gave.

    python model.py <their output> <file of "name id" lines> <file to write>
"""
import sys

PICTURE, BUMPS = 91106482187118, 78438166395060
# The leaves of the woods, for the tree of them that grows among the hero props.
LEAVES = 95712656426035
# Seen through at the edges, and from both sides.
SHEETS = {"CoralFan", "CoralTable", "KelpShort", "KelpTall", "HeartTree"}
# The same shape in more than one colour of the same animal. The picture is multiplied.
TINTS = {
    "CoralFan": [(158, 104, 168), (206, 104, 72), (222, 176, 92)],
    "CoralBranch": [(255, 236, 220), (228, 214, 255), (255, 220, 150)],
    "CoralTable": [(255, 250, 240), (206, 214, 190)],
    "CoralBrain": [(232, 196, 176), (198, 186, 170)],
    "CoralTube": [(255, 236, 200), (236, 156, 142)],
    "KelpTall": [(255, 250, 232), (222, 236, 196)],
    "KelpShort": [(255, 255, 240)],
    "HeartTree": [(255, 255, 255)],
    "ReefRock": [(214, 208, 200), (190, 196, 196)],
}
ids = dict(line.split() for line in open(sys.argv[2]) if line.strip())
vector = lambda name, v: f'<Vector3 name="{name}"><X>{v[0]:.4f}</X><Y>{v[1]:.4f}</Y><Z>{v[2]:.4f}</Z></Vector3>'
out = ['<roblox version="4">\n<Item class="Folder" referent="REEF"><Properties><string name="Name">Reef</string></Properties>\n']
count = 0
for line in open(sys.argv[1]):
    if not line.startswith("REEF "):
        continue
    _, name, *numbers = line.split()
    numbers = [float(n) for n in numbers]
    size, middle = numbers[:3], numbers[3:6]
    for which, tint in enumerate(TINTS[name]):
        sheet = name in SHEETS
        rgb = "".join(f"<{c}>{v / 255:.4f}</{c}>" for c, v in zip("RGB", tint))
        out.append(
            f'<Item class="MeshPart" referent="R{count}"><Properties><string name="Name">{name}{f"_{which + 1}" if which else ""}</string>'
            '<bool name="Anchored">true</bool><bool name="CanCollide">false</bool><bool name="CanQuery">false</bool><bool name="CanTouch">false</bool>'
            f'<bool name="DoubleSided">{"true" if sheet or name == "CoralTube" else "false"}</bool>'
            '<token name="Material">272</token><token name="CollisionFidelity">2</token><token name="TopSurface">0</token><token name="BottomSurface">0</token>'
            f'<Color3uint8 name="Color3uint8">4288256409</Color3uint8><Content name="MeshId"><url>rbxassetid://{ids[name]}</url></Content>'
            f'{vector("InitialSize", size)}{vector("size", size)}'
            # Roblox's importer turns a model round to face the other way.
            f'<CoordinateFrame name="PivotOffset"><X>{middle[0]:.4f}</X><Y>{-middle[1]:.4f}</Y><Z>{middle[2]:.4f}</Z>'
            '<R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame></Properties>'
            f'<Item class="SurfaceAppearance" referent="S{count}"><Properties><string name="Name">Skin</string>'
            f'<token name="AlphaMode">{1 if sheet else 0}</token><Color3 name="Color">{rgb}</Color3>'
            + (f'<Content name="ColorMap"><url>rbxassetid://{LEAVES}</url></Content>' if name == "HeartTree" else
               f'<Content name="ColorMap"><url>rbxassetid://{PICTURE}</url></Content><Content name="NormalMap"><url>rbxassetid://{BUMPS}</url></Content>') +
            '</Properties></Item></Item>\n')
        count += 1
out.append("</Item>\n</roblox>\n")
open(sys.argv[3], "w").write("".join(out))
print(count, "pieces")
