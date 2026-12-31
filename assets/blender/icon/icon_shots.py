"""The shots for the store icon: which kaiju, how it stands, where the towers and the camera are.
Blender axes: the kaiju looks along +y, up is +z, and its feet stand at z = -13.6.
Pose angles are degrees about x, y, z at a joint: +x lifts a head or swings an arm forward and up."""


def skyline(row, seed=1, camera_y=None, fine=1.1, **more):
    """(x, y, width, depth, height, roof) rows into tower() arguments. Roof 0 has a mast, 1 a short one, 2 none."""
    out = [dict(at=(x, y), size=(w, d, h), roof=roof, seed=seed * 100 + i, **more) for i, (x, y, w, d, h, roof) in enumerate(row)]
    if camera_y is not None:
        # Windows the same size on the picture whether the tower is near or far: it reads as
        # one drawn city, and a near tower does not turn into a cottage with three windows.
        for t in out: t["grain"] = fine * (camera_y - t["at"][1]) / 23
    return out


SHOTS = {
    # A: Maelgrim leans over the roofs, hands on two of them, and roars down at you.
    "loom": dict(
        kaiju=dict(kind="Maelgrim", jaw=32, lure=38, grow={"Eye": 1.12}, pose={
            "UpperTorso": (-12, 0, 0), "Head": (-8, 0, 0),
            "RightUpperArm": (50, -30, 0), "RightLowerArm": (8, 0, 0), "RightHand": (-6, 0, 0),
            "LeftUpperArm": (50, 30, 0), "LeftLowerArm": (8, 0, 0), "LeftHand": (-6, 0, 0),
        }),
        camera=dict(at=(0, 46, -6), look=(0, 9, 3.5), lens=48),
        sun=(-0.45, 1.0, -0.12),
        towers=skyline([(-12.5, 16, 5, 5, 8.0, 2), (12.5, 16, 5, 5, 9.5, 2),
                        (-19, 22, 5.5, 5, 13, 1), (19, 23, 5.5, 5, 11.5, 0), (-6.5, 24, 4.4, 4, 6.5, 2), (-1, 23, 4.6, 4, 8.5, 2), (5, 25, 4.6, 4, 7, 1),
                        (-13, 30, 5, 4, 7.5, 2), (11, 31, 5, 4, 6.5, 0), (-3, 33, 4, 4, 4.5, 2), (3.5, 34, 4, 4, 5.5, 1)], camera_y=46, fine=0.52),
    ),
    # A, second take: the same, but with its head cocked and one claw swung up to strike.
    "loom2": dict(
        kaiju=dict(kind="Maelgrim", jaw=34, lure=38, grow={"Eye": 1.12}, turn=-7, pose={
            "UpperTorso": (-12, -4, 0), "Head": (-8, -7, 6),
            "RightUpperArm": (20, -112, 0), "RightLowerArm": (30, -22, 0), "RightHand": (10, 0, 0),
            "LeftUpperArm": (50, 30, 0), "LeftLowerArm": (8, 0, 0), "LeftHand": (-6, 0, 0),
        }),
        camera=dict(at=(0, 46, -6), look=(0.5, 9, 3.5), lens=48),
        sun=(-0.45, 1.0, -0.12),
        towers=skyline([(-12.5, 16, 5, 5, 8.0, 2), (12.5, 16, 5, 5, 6.0, 2),
                        (-19, 22, 5.5, 5, 13, 1), (19, 23, 5.5, 5, 11.5, 0), (-6.5, 24, 4.4, 4, 6.5, 2), (-1, 23, 4.6, 4, 8.5, 2), (5, 25, 4.6, 4, 7, 1),
                        (-13, 30, 5, 4, 7.5, 2), (11, 31, 5, 4, 6.5, 0), (-3, 33, 4, 4, 4.5, 2), (3.5, 34, 4, 4, 5.5, 1)], camera_y=46, fine=0.52),
    ),
    # The other three in the same place, to judge every face by the same question.
    "try_tecton": dict(
        kaiju=dict(kind="Tecton", pose={"UpperTorso": (-8, 0, 0),
            "RightUpperArm": (46, -30, 0), "LeftUpperArm": (46, 30, 0)}),
        camera=dict(at=(0, 46, -6), look=(0, 9, 3.2), lens=45), sun=(-0.5, 1.0, 0.45),
        towers=skyline([(-19, 22, 5.5, 5, 13, 1), (19, 23, 5.5, 5, 11.5, 0), (-6.5, 24, 4.4, 4, 6.5, 2), (-1, 23, 4.6, 4, 8.5, 2), (5, 25, 4.6, 4, 7, 1),
                        (-13, 30, 5, 4, 7.5, 2), (11, 31, 5, 4, 6.5, 0)]),
    ),
    "try_perigon": dict(
        kaiju=dict(kind="Perigon", scale=1.25, at=(0, 0, 3.4), pose={"UpperTorso": (-8, 0, 0), "Head": (-10, 0, 0),
            "RightUpperArm": (60, -30, 0), "LeftUpperArm": (60, 30, 0)}),
        camera=dict(at=(0, 46, -6), look=(0, 5, 6), lens=45), sun=(-0.5, 1.0, 0.45),
        towers=skyline([(-19, 22, 5.5, 5, 13, 1), (19, 23, 5.5, 5, 11.5, 0), (-6.5, 24, 4.4, 4, 6.5, 2), (-1, 23, 4.6, 4, 8.5, 2), (5, 25, 4.6, 4, 7, 1),
                        (-13, 30, 5, 4, 7.5, 2), (11, 31, 5, 4, 6.5, 0)]),
    ),
    "try_brontide": dict(
        kaiju=dict(kind="Brontide", pose={"UpperTorso": (-8, 0, 0), "Head": (-6, 0, 0),
            "RightUpperArm": (46, -30, 0), "LeftUpperArm": (46, 30, 0)}),
        camera=dict(at=(0, 46, -6), look=(0, 9, 3.2), lens=45), sun=(-0.5, 1.0, 0.45),
        towers=skyline([(-19, 22, 5.5, 5, 13, 1), (19, 23, 5.5, 5, 11.5, 0), (-6.5, 24, 4.4, 4, 6.5, 2), (-1, 23, 4.6, 4, 8.5, 2), (5, 25, 4.6, 4, 7, 1),
                        (-13, 30, 5, 4, 7.5, 2), (11, 31, 5, 4, 6.5, 0)]),
    ),
    # B: a tower crosswise in its jaws, like a dog with a stick.
    "chomp": dict(
        kaiju=dict(kind="Maelgrim", jaw=36, turn=14, lure=14, grow={"Eye": 1.12}, pose={
            "UpperTorso": (-6, 0, 0), "Head": (-3, 16, -5),
            "RightUpperArm": (10, -105, 0), "RightLowerArm": (25, -20, 0),
            "LeftUpperArm": (40, 30, 0), "LeftLowerArm": (10, 0, 0),
        }),
        held=[dict(part="Head", size=(2.5, 2.5, 15), seed=5, at=(-7.2, 2.9, -3.9), tilt=(0, 90, 0), grain=0.95, lit=0.75, roof=0),
              dict(part="Head", size=0.8, seed=1, at=(-9.3, 3.5, -6.5)), dict(part="Head", size=0.55, seed=2, at=(-8.2, 4.5, -8.6)),
              dict(part="Head", size=0.7, seed=3, at=(9.2, 3.0, -6.2)), dict(part="Head", size=0.5, seed=4, at=(9.9, 4.0, -8.8)),
              dict(part="Head", size=0.4, seed=6, at=(-10.2, 3.0, -10.4))],
        camera=dict(at=(3, 48, -4), look=(-0.5, 8, 4.0), lens=49, roll=-4), sun=(-0.5, 1.0, 0.25),
        towers=skyline([(-8.6, 25, 4, 4, 10.5, 0), (-4.6, 27, 3.6, 4, 8, 2), (-0.6, 26, 3.6, 4, 8.6, 2), (3.4, 27, 3.8, 4, 7.5, 1), (7.8, 25, 4.2, 4, 9.5, 2),
                        (-12.5, 22, 4, 4, 12, 2), (12, 22, 4, 4, 11, 0)], camera_y=48, fine=0.52),
    ),
    # C: from the street. It bends down between the towers and reaches for you.
    "street": dict(
        kaiju=dict(kind="Maelgrim", jaw=30, pose={
            "UpperTorso": (-16, 0, 0), "Head": (-8, 0, 0),
            "RightUpperArm": (72, -15, 0), "RightLowerArm": (20, 0, 0), "RightHand": (-15, 0, 0),
            "LeftUpperArm": (25, 30, 0),
        }),
        camera=dict(at=(2, 31, -12.8), look=(0, 10, 2.5), lens=20), sun=(-0.3, 1.0, 0.25),
        towers=skyline([(-11.5, 17, 7, 7, 16, 2), (11.8, 18, 7, 7, 17.5, 2), (-13, 26, 7, 7, 19, 2), (13.5, 27, 7, 7, 18, 2),
                        (-20, -14, 6, 6, 12, 0), (-12, -18, 6, 6, 9, 2), (13, -16, 6, 6, 10, 1), (21, -12, 6, 6, 13, 2)], grain=1.15),
    ),
}

# C, the icon: from the street, the kaiju bowed over you with something crosswise in its jaws.
# The towers stand at the sides as a frame; three low lit blocks in front hide its feet.
_street = dict(
    kaiju=dict(kind="Maelgrim", jaw=38, lure=24, grow={"Eye": 1.12}, pose={
        "UpperTorso": (-26, 0, 0), "Head": (-20, -6, 6),
        "RightUpperArm": (20, -112, 0), "RightLowerArm": (30, -22, 0), "RightHand": (10, 0, 0),
        "LeftUpperArm": (45, 28, 0), "LeftLowerArm": (10, 0, 0),
    }),
    camera=dict(at=(1.5, 22.5, -12.6), look=(0, 7, 1.3), lens=21), sun=(-0.3, 1.0, 0.25),
    towers=skyline([(-13.5, 13, 7, 7, 17, 2), (13.5, 14, 7, 7, 18.5, 2), (-15.5, 5, 7, 7, 15, 2), (15.5, 6, 7, 7, 14, 2),
                    (-22, -14, 6, 6, 12, 2), (-13, -18, 6, 6, 9, 2), (13, -16, 6, 6, 10, 2), (22, -12, 6, 6, 13, 2)], grain=1.1)
           + skyline([(-4.4, 11.5, 3.4, 3.5, 3.6, 2), (-0.6, 12.5, 3.6, 3.5, 2.4, 2), (3.4, 11.8, 3.6, 3.5, 3.1, 2)], seed=3, grain=0.62),
)
# With an empty bus in its jaws: the one that is THE icon.
SHOTS["street_bus"] = dict(_street, held=[
    dict(part="Head", bus=dict(length=11.0, height=2.5, width=2.1, bend=7), at=(0, 3.0, -3.9), tilt=(0, 0, 0))])
# The same with the piece of tower from B, to compare.
SHOTS["street_tower"] = dict(_street, held=[
    dict(part="Head", size=(2.5, 2.5, 13.5), seed=5, at=(-6.6, 2.9, -3.9), tilt=(0, 90, 0), grain=0.95, lit=0.75, roof=0),
    dict(part="Head", size=0.7, seed=1, at=(-8.4, 3.5, -6.3)), dict(part="Head", size=0.5, seed=2, at=(-7.6, 4.3, -8.2)),
    dict(part="Head", size=0.6, seed=3, at=(8.4, 3.0, -6.0)), dict(part="Head", size=0.45, seed=4, at=(9.0, 4.0, -8.4))])
