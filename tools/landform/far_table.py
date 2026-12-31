"""python far_table.py <log of far_glb.py> <ids.txt> <FarPieces.luau>: writes the table the
game places the far land by.

ids.txt has a line "name id" for each mesh of Far.glb as Roblox numbered them, and for
picture_island, picture_moon, picture_base, picture_isles and picture_night. Run stylua on what comes out.
"""
import sys

LOG, IDS, OUT = sys.argv[1:4]
ids = dict(line.split() for line in open(IDS) if line.strip())
number = lambda text: f"{float(text):g}"
land, cities = [], []
for line in open(LOG):
    if not line.startswith("FAR "):
        continue
    _, label, by, x, y, z, *_ = line.split()
    row = f'mesh = "rbxassetid://{ids.pop(label)}", scale = {by}, middle = Vector3.new({number(x)}, {number(y)}, {number(z)})'
    if label.startswith("FarCity_"):
        cities.append(f"\t{label[8:]} = {{ {row} }},")
    else:
        land.append(f'\t{{ kind = "{label.split("_")[1]}", {row} }},')
pictures = [f'\t\t{kind} = "rbxassetid://{ids.pop("picture_" + kind)}",' for kind in ("island", "moon", "base", "isles", "night")]
assert not ids, f"nothing is called {list(ids)}"
new = "\n"
open(OUT, "w").write(f"""--!strict

-- What tools/landform/far_glb.py says of its meshes, and the ids Roblox gave them: how much
-- smaller each was written than it is, and where its middle goes from the middle of its map.
-- Written by tools/landform/far_table.py.
export type Piece = {{ mesh: string, scale: number, middle: Vector3 }}
export type Land = Piece & {{ kind: "island" | "moon" | "isles" }}

local land: {{ Land }} = {{
{new.join(land)}
}}
local cities: {{ [string]: Piece }} = {{
{new.join(sorted(cities))}
}}

return table.freeze({{
	Pictures = table.freeze({{
{new.join(pictures)}
	}}),
	Land = land,
	Cities = cities,
}})
""")
