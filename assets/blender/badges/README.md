# Badge pictures

Ten round pictures for the game's badges on Roblox, in the manner of the [store icon](../icon/README.md)
and made with the same two scripts: Blender renders plain layers, a painter turns them into a poster.
Everything on them is one of the game's own models, or drawn in code (the footprint, the towers, the bomb).

| File | What it does |
| --- | --- |
| `badge_shots.py` | What is on each: which props or kaiju, how they are turned, the camera. |
| `badge_style.py` | The colours and the ground of each, the footprint, the ring, and a sheet with all ten. |
| `../icon/icon_scene.py` | Renders a shot, of the icon or of a badge. |
| `../icon/icon_style.py` | The painter. |

Commanders' badges have yellow or white rings and kaiju's red ones; the rest are about a place.

## Run it (on Quark)

`icon` and `badges` have to lie next to each other. The props are read from `~/kaiju-ci/propsout`, the
kaiju from `~/kaiju-ci/kaijuout`.

```sh
rsync -a assets/blender/icon assets/blender/badges <quark>:kaiju-ci/art/
ssh <quark>
cd ~/kaiju-ci && mkdir -p art/out
# one shot: <shot> <out folder> <size> <samples>. 1536 and 40 for a final, 512 and 12 to try things.
LD_LIBRARY_PATH=$PWD/syslib/usr/lib64 nice -n 15 ./blender/blender -b \
    --python art/icon/icon_scene.py -- badge_moon art/out 1536 40
# all of them, painted, and a sheet at 300 and 56 pixels to judge them by
nice py/bin/python art/badges/badge_style.py art/out
```

Remove `~/kaiju-ci/art` afterwards.
