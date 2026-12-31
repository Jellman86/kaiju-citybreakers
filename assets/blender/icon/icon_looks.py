"""The looks for the store icon: which shot, which colours, which backdrop."""
import numpy as np
from icon_style import rgb, INK

LOOKS = {
    # A: teal monster against a low orange sun; the complement makes it jump.
    "a_loom": dict(
        shot="loom",
        backdrop=dict(
            sky=[(0.0, rgb(120, 22, 60)), (0.45, rgb(244, 70, 40)), (0.8, rgb(255, 150, 30))],
            center=(0.5, 0.36), disc=(0.36, rgb(255, 214, 64), 0.16), points=20, halo=(0.16, rgb(255, 168, 40), 0.8),
            rays=(11, rgb(255, 120, 40), 0.35, 0.4),
        ),
        kaiju=dict(
            saturation=1.55, smooth=4.5, soft=3.2, gamma=0.78, flats=6, cool_glow=rgb(170, 255, 240), bands=(0.26, 0.05),
            shade=rgb(96, 84, 170), mid=rgb(200, 192, 222), lit=rgb(255, 255, 255) * 1.15, lift=0.03,
            mouth=rgb(214, 44, 84), warm_shade=rgb(170, 84, 120), warm_mid=rgb(232, 190, 200), warm_light=0.1,
            fin=rgb(240, 96, 84), teeth=rgb(255, 248, 228),
            rim2=(0.0, -1.0, rgb(255, 150, 40), 0.55), rim2_off_fins=1.0,
            rim=rgb(255, 244, 170), rim_from=(0.75, 0.55), rim_at=0.40,
        ),
        tower=dict(shade=rgb(26, 18, 46), lit=rgb(52, 34, 84), window=rgb(255, 226, 110), dark=rgb(16, 11, 30)),
        line=dict(outer=7.0, inner=2.2, part=3.5),
        jets=[(0.14, 0.17, 0.10, -20, 0.05, 0.30), (0.89, 0.31, 0.07, 205, -0.04, 0.22)],
    ),
}
LOOKS["b_chomp"] = dict(
    shot="chomp",
    backdrop=dict(
        sky=[(0.0, rgb(255, 196, 0)), (0.7, rgb(255, 150, 20)), (1.0, rgb(250, 96, 30))],
        center=(0.48, 0.46), disc=(0.30, rgb(255, 236, 130), 0.0), halo=(0.25, rgb(255, 224, 80), 0.9),
        rays=(9, rgb(255, 226, 90), 0.55, 1.1),
    ),
    kaiju=dict(LOOKS["a_loom"]["kaiju"], rim=rgb(255, 250, 200), cool_glow=rgb(120, 225, 225)),
    tower=dict(shade=rgb(30, 18, 50), lit=rgb(58, 34, 88), window=rgb(255, 240, 150), dark=rgb(18, 11, 32)),
    line=dict(outer=8.0, inner=2.2, part=4.0),
)
LOOKS["c_street"] = dict(
    shot="street",
    backdrop=dict(
        sky=[(0.0, rgb(255, 120, 30)), (0.5, rgb(255, 196, 40)), (1.0, rgb(255, 236, 130))],
        center=(0.5, 0.42), rays=(10, rgb(255, 150, 30), 0.4, 0.2),
    ),
    kaiju=dict(LOOKS["a_loom"]["kaiju"], bands=(0.22, 0.04)),
    tower=dict(shade=rgb(24, 20, 52), lit=rgb(50, 40, 96), window=rgb(255, 226, 110), dark=rgb(15, 12, 34)),
    line=dict(outer=7.0, inner=2.2, part=3.5),
    foot=(0.9, 0.5, INK),
)
# D: a poster in three pots of paint: ink, the commanders' yellow and Maelgrim's own sea-light.
# The skin goes to ink; only eyes, teeth, claws and the lights stay.
LOOKS["d_ink"] = dict(
    shot="loom",
    backdrop=dict(
        sky=[(0.0, rgb(255, 200, 10)), (1.0, rgb(255, 200, 10))],
        center=(0.5, 0.40), disc=(0.39, rgb(255, 246, 222), 0.0),
        dots=(0.024, rgb(255, 132, 24), 0.42, 1.0, 0.5),
    ),
    kaiju=dict(
        saturation=1.0, smooth=2.0, bands=(0.26, 0.05), recolor=(rgb(21, 16, 14), 0.0, rgb(255, 246, 222)), pale_at=0.66,
        shade=rgb(255, 255, 255), mid=rgb(255, 255, 255), lit=rgb(255, 255, 255), lit_ink=rgb(22, 74, 84),
        rim=rgb(96, 255, 230), rim_from=(0.0, 1.0), rim_at=0.36, rim_strength=1.0,
        rim2=(1.0, 0.0, rgb(96, 255, 230), 0.5),
    ),
    tower=dict(shade=rgb(21, 16, 14), lit=rgb(21, 16, 14), window=rgb(255, 246, 222), dark=rgb(21, 16, 14)),
    line=dict(outer=5.0, inner=1.6, part=3.0),
    bloom=((5, 0.4), (22, 0.3)), corners=0.15,
)
LOOKS["a_loom2"] = dict(LOOKS["a_loom"], shot="loom2", jets=[(0.86, 0.14, 0.10, 200, -0.05, 0.30), (0.10, 0.40, 0.07, -25, 0.04, 0.2)])
# C with the bus: THE icon. Sunset behind it, the street's towers as a dark frame.
LOOKS["c_bus"] = dict(
    shot="street_bus",
    backdrop=dict(
        sky=[(0.0, rgb(120, 22, 60)), (0.4, rgb(244, 70, 40)), (0.85, rgb(255, 150, 30))],
        center=(0.5, 0.46), disc=(0.36, rgb(255, 214, 64), 0.14), points=20, halo=(0.16, rgb(255, 168, 40), 0.8),
        rays=(11, rgb(255, 120, 40), 0.35, 0.4),
    ),
    kaiju=dict(LOOKS["a_loom"]["kaiju"], bands=(0.22, 0.04), cool_glow=rgb(130, 230, 230), glow_fade=(0.52, 0.64, 0.5)),
    tower=dict(shade=rgb(24, 18, 50), lit=rgb(50, 36, 92), window=rgb(255, 226, 110), dark=rgb(15, 11, 32)),
    line=dict(outer=7.0, inner=2.2, part=3.5),
    bloom=((6, 0.45), (26, 0.4)),
    jets=[(0.19, 0.12, 0.15, -22, 0.05, 0.30), (0.85, 0.19, 0.13, 204, -0.05, 0.30)], jets_in_front=True,
    foot=(0.9, 0.55, INK),
)
# The same with a piece of tower in its jaws, to compare.
LOOKS["c_tower"] = dict(LOOKS["c_bus"], shot="street_tower")
for _k in ("tecton", "perigon", "brontide"):
    LOOKS["try_" + _k] = dict(LOOKS["a_loom"], shot="try_" + _k)
