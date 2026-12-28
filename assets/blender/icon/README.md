# Store icon

The store icon is made from the game's own kaiju models and nothing else: no stock pictures,
no generated images. Blender renders plain layers; a short painter turns them into a poster.

**The icon is the look `c_bus`** (`exports/models/store/icon-v38-c-bus.png`): Maelgrim seen from
the street between lit towers, an empty bus crosswise in its jaws, two jets coming in.

| File | What it does |
| --- | --- |
| `icon_shots.py` | The shots: which kaiju, its pose, what it holds, the towers, the camera. |
| `icon_scene.py` | Blender: builds a shot and writes its layers (colour, light, glow, normals, depth) as `.npz`. |
| `icon_looks.py` | The looks: colours, backdrop, line weights, jets. |
| `icon_style.py` | Painter (numpy, scipy, PIL): flat light bands, ink line, rim light, glow. Writes a 1024 PNG without alpha. |
| `icon_sheet.py` | Any pictures on one sheet at 360, 150 and 64 pixels. |
| `view_layers.py` | Raw layers of one shot side by side, to check a pose before painting. |

## Run it (on Quark)

Quark runs real services: one render at a time, five threads (set in `icon_scene.py`), always `nice`.
Work in `~/kaiju-ci/icon`; the kaiju are read from `~/kaiju-ci/kaijuout` (`<Kaiju>.glb` and `.json`).

```sh
ssh <quark> 'mkdir -p ~/kaiju-ci/icon/out'
scp assets/blender/icon/*.py <quark>:kaiju-ci/icon/
ssh <quark>
cd ~/kaiju-ci

# 1. layers: <shot> <out folder> <size> <samples>. 2048 and 64 for a final, 1024 and 24 to try things.
LD_LIBRARY_PATH=$PWD/syslib/usr/lib64 nice -n 15 ./blender/blender -b \
    --python icon/icon_scene.py -- street_bus icon/out 2048 64

# 2. paint: <look,look,...> <folder>. Seconds; no render needed to change colours, lines or jets.
nice -n 15 py/bin/python icon/icon_style.py c_bus icon/out

# 3. sheet: <sheet.png> <picture>=<label> ...
py/bin/python icon/icon_sheet.py icon/out/sheet.png icon/out/c_bus.png="C with a bus"
```

`icon/out/c_bus.png` is the icon; copy it to `exports/models/store/icon-v38-c-bus.png`.
Each look also writes `<look>_strip.png`: the icon at 512, 150 and 64 on the grey of the Roblox
home page. Judge it there, not at full size. Remove `~/kaiju-ci/icon` afterwards; everything
is rebuilt from these scripts.

## The looks

| Look | Shot | What it is |
| --- | --- | --- |
| `c_bus` | `street_bus` | **The icon.** From the street: Maelgrim bowed over you, a bus in its jaws, towers as a frame, two jets. |
| `c_tower` | `street_tower` | The same with a piece of tower in its jaws. Kept to compare: the tower melts into the buildings when small. |
| `a_loom2` | `loom2` | Maelgrim over the roofs at sunset, head cocked, a claw swung up at two jets. The earlier favourite. |
| `b_chomp` | `chomp` | Maelgrim with a tower crosswise in its jaws, on yellow. |
| `a_loom` | `loom` | The first take of A: both claws on the roofs, straight on. |
| `d_ink` | `loom` | Ink, yellow and sea-light only, after the game's own menus. |
| `c_street` | `street` | The first street view. The towers won and the kaiju looked small; `c_bus` is its answer. |
| `try_*` | `try_*` | Tecton, Perigon and Brontide in A's place. Dropped: rock heap, alien, cloud cow. |

## What is changed from the game's model

- The jaw is opened (`open_jaw`): the lower jaw swings down about the corner of the mouth.
- The stalk of Maelgrim's light stands more upright (`raise_lure`), so the light is over the head and not between the eyes.
- The eyes are 12% larger (`grow`).
- The limbs are posed about their joints. Nothing else is modelled; colours come from the game's own texture sheets and are flattened and brightened by the painter.
- In `c_bus` the pearl on its chest is turned down to half (`glow_fade`), so the face keeps the eye.
- Towers, bus, jets and sky are drawn in code and are not game assets. The bus is empty: plain dark glass, no figures, no lettering.
