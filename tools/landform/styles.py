"""How the towns are painted when they are too far off to be drawn (far.py, far_glb.py)."""

# What the houses of each kind of city are painted: walls first, then roofs. The same as
# they have near by, near enough for a mile of haze to hide the difference.
WALLS = [(214, 206, 190), (112, 190, 188), (226, 150, 120), (232, 200, 130), (122, 156, 186), (176, 190, 200),
         (150, 92, 76), (168, 160, 150), (136, 140, 142), (196, 176, 150), (236, 234, 226), (92, 112, 136)]
STYLES = {
    "Downtown": (4, 5, 0, 11, 4, 10), "Harbour": (1, 2, 3, 0, 1, 4), "Industrial": (6, 8, 7, 9, 6), "Fortress": (7, 9, 8, 0),
    "Town": (0, 6, 10, 9, 3), "MoonPort": (10, 5, 8), "MoonGarden": (10, 5, 0), "MoonMine": (8, 7, 9),
    "MoonStation": (10, 5, 11), "MoonCamp": (10, 5, 7),
}
ROOFS = [(150, 146, 138), (112, 112, 114), (142, 84, 68)]
MOON_ROOFS = [(196, 196, 194), (150, 152, 156), (176, 170, 160)]
