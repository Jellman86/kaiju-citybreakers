"""What is on each badge: things from the game's own prop sheets and kaiju, and where the camera
is. The same axes as icon_shots.py: a thing looks along +y, up is +z."""

_far = 120


def _camera(x=0.0, z=0.0, lens=100, up=0.12, side=0.0):
    """From far off, so nothing is bent by the lens. `up` and `side` are how much from there."""
    return dict(at=(x + side * _far, _far, z + up * _far), look=(x, 0, z), lens=lens)


SHOTS = {
    # The same city as on badge_saved, after a kaiju has been.
    "badge_smashed": dict(
        towers=[dict(at=(-8.4, 0, -12), size=(6, 6, 8.5), seed=11, roof=2, grain=1.5, lit=0.2, tilt=(0, -7, 0)),
                dict(at=(-0.6, 3, -12), size=(7.4, 7, 11), seed=12, roof=2, grain=1.55, lit=0.3),
                dict(at=(2.6, 3, 0.6), size=(7.4, 7, 11), seed=16, roof=0, grain=1.55, lit=0.45, tilt=(0, 34, 0)),
                dict(at=(8.8, 0, -12), size=(6.4, 6, 6.5), seed=13, roof=2, grain=1.5, lit=0.2, tilt=(0, 9, 0)),
                dict(at=(-4.4, 7, -12.4), size=(5, 5, 4), seed=14, roof=2, grain=1.3, lit=0.2, tilt=(0, 14, 0)),
                dict(at=(4.2, 7, -12.4), size=(5, 5, 3.6), seed=15, roof=2, grain=1.3, lit=0.2, tilt=(0, -12, 0))],
        chunks=[dict(at=(-4.6, 7, 1.6), size=1.5, seed=1), dict(at=(-8.2, 7, 4.6), size=1.1, seed=2), dict(at=(-3.2, 7, 6.6), size=0.8, seed=3),
                dict(at=(6.4, 8, -1.8), size=1.2, seed=4), dict(at=(10.2, 8, -3.4), size=0.8, seed=5), dict(at=(-10.6, 7, 0.2), size=0.8, seed=6)],
        camera=_camera(z=-0.5, lens=128, up=0.16, side=0.10), sun=(-0.6, 0.7, 0.5),
    ),
    # Maelgrim at its biggest, roaring.
    "badge_grown": dict(
        kaiju=dict(kind="Maelgrim", jaw=36, lure=34, grow={"Eye": 1.12}, pose={
            "UpperTorso": (-14, 0, 0), "Head": (-10, 0, 0),
            "RightUpperArm": (30, -112, 0), "RightLowerArm": (30, -22, 0), "RightHand": (10, 0, 0),
            "LeftUpperArm": (30, 112, 0), "LeftLowerArm": (30, 22, 0), "LeftHand": (10, 0, 0)}),
        camera=dict(at=(0, 46, -8), look=(0, 9, 4.3), lens=48), sun=(-0.45, 1.0, -0.05),
    ),
    # The city still stands.
    "badge_saved": dict(
        towers=[dict(at=(-8.2, 0, -12), size=(6, 6, 13), seed=11, roof=2, grain=1.5), dict(at=(0, 3, -12), size=(7.4, 7, 22), seed=12, roof=0, grain=1.55),
                dict(at=(8.4, 0, -12), size=(6.4, 6, 16), seed=13, roof=1, grain=1.5), dict(at=(-3.8, 7, -12), size=(5, 5, 7), seed=14, roof=2, grain=1.3),
                dict(at=(4.6, 7, -12), size=(5, 5, 8.5), seed=15, roof=2, grain=1.3)],
        camera=_camera(z=-0.5, lens=128, up=0.16, side=0.10), sun=(-0.6, 0.7, 0.5),
    ),
    "badge_pilot": dict(
        props=[dict(file="Airbase", names=("AirFighter",), at=(-1, 0, 0), turn=(24, -30, 46))],
        camera=_camera(lens=100, up=0.3), sun=(-0.3, 1.0, 1.2),
    ),
    # A bomb on the back of a kaiju.
    "badge_climber": dict(
        kaiju=dict(kind="Tecton", only=("UpperTorso",), turn=180, at=(0, -10, -4)),
        mines=[dict(at=(0, 9.5, 1), turn=(-62, 0, 14), scale=1.25)],
        camera=_camera(z=1, lens=165, up=0.12), sun=(-0.6, 0.9, 0.7),
    ),
    "badge_nest": dict(
        props=[dict(file="Nest", names=("SkyNest",), at=(0, 0, -8)),
               dict(file="Nest", names=("SkyEgg",), at=(-7.5, 3, -4.5), turn=(0, -8, 20), scale=1.25),
               dict(file="Nest", names=("SkyEgg",), at=(7.5, 3, -4.5), turn=(0, 8, -30), scale=1.25),
               dict(file="Nest", names=("SkyEgg",), at=(0, 9, -4.8), turn=(6, 0, 70), scale=1.45)],
        camera=_camera(z=0.4, lens=96, up=0.36), sun=(-0.4, 1.0, 0.9),
    ),
    "badge_treasure": dict(
        props=[dict(file="Relics", names=("RelicStone",), turn=(0, 0, 16))],
        camera=_camera(z=4.4, lens=400, up=0.05), sun=(-0.6, 0.9, 0.7),
    ),
    "badge_deep": dict(
        props=[dict(file="Helmets", names=("HelmetDive", "HelmetDiveGlass"), turn=(0, 0, -24))],
        camera=_camera(z=0.42, lens=800, up=0.08), sun=(-0.6, 0.8, 0.9),
    ),
    "badge_moon": dict(
        props=[dict(file="Helmets", names=("HelmetMoon", "HelmetMoonGlass"), turn=(0, 0, 24))],
        camera=_camera(z=0.25, lens=790, up=0.08), sun=(0.5, 1.0, 0.9),
    ),
}
