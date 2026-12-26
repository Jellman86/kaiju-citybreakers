"""What stands, drives and crawls on the moon. Run by props.py, which has the tools and the bake:
SET=moonbase the domes, homes and landmarks, SET=moonwild what lies between them, SET=moonfleet
the vehicles, SET=moonstreet the traffic, the cargo and the vehicle works, and SET=moonkin what
Perigon turns into and its young.

People here print with moon dust and wrap what matters in gold foil, so nothing looks like the
sea floor: grey layered shells, white ceramic, foil and mango orange. What is not theirs is dark
and smooth, with thin lines of light.
"""

MATS.update({
    "print": ("9a9ba3", "c9cbd2", 0.92, 0.45, 0.65, "print"),
    "regolith": ("85868f", "c4c5cd", 0.95, 0.6, 0.75, "cut"),
    "foil": ("d99a2e", "ffe9a8", 0.3, 0.55, 0.55, "cut"),
    "ceramic": ("ece8df", "b4afa4", 0.4, 0.35, 0.5, "paint"),
    "mango": ("ff861c", "ffd3a2", 0.45, 0.45, 0.5, "paint"),
    "graphite": ("2c2d34", "8b8d99", 0.55, 0.65, 0.45, "paint"),
    "solar": ("16264f", "6f92d6", 0.22, 0.3, 0.3, "ribs"),
    "visor": ("241a10", "e8a63c", 0.12, 0.25, 0.2, "paint"),
    "sprout": ("4f9f3f", "bde880", 0.85, 0.3, 0.6, "cloth"),
    "sproutB": ("7fb93c", "e2f29a", 0.85, 0.3, 0.6, "cloth"),
    "ghost": ("a6aab0", "dfe3e6", 0.45, 0.35, 0.75, "cloth"),
    "void": ("1a1922", "77738f", 0.25, 0.7, 0.4, "cut"),
    "gloss": ("0a0a11", "3a4060", 0.06, 0.1, 0.1, "cloth"),
    # What the game paints in the colour of each car. It is white here.
    "livery": ("f2efe8", "a9a499", 0.36, 0.35, 0.5, "paint"),
    # A visor with the sky painted into it: dark at the brow of the ground, gold above.
    "helmet": ("f0a63a", "2a180c", 0.1, 0.0, 0.25, "helmet"),
    # Woven wheels, and lamps that look lit without a mesh of their own.
    "wire": ("a9b0ba", "e6ebf0", 0.45, 0.2, 0.4, "wire"),
    "lampwhite": ("fff6d8", "ffffff", 0.2, 0.0, 0.0, "cloth"),
    "lampred": ("ff4a2e", "ff8a6a", 0.25, 0.0, 0.0, "cloth"),
    "lampblue": ("5fe9ff", "ffffff", 0.2, 0.0, 0.0, "cloth"),
    "lampamber": ("ffb52e", "ffe9a8", 0.2, 0.0, 0.0, "cloth"),
})


def polar(r, a, z=0.0):
    return (r * math.cos(a), r * math.sin(a), z)


def dish(p, g, at, r, tilt, turn, mat="ceramic"):
    rot = (tilt, 0, turn)
    p.lathe([(0.12 * r, 0), (0.55 * r, 0.12 * r), (0.95 * r, 0.4 * r), (r, 0.38 * r), (0.6 * r, 0.05 * r), (0.15 * r, -0.12 * r), (0, -0.12 * r)], at, mat, 18, rot=rot, caps=False)
    m = Matrix.Translation(at) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
    p.pipe([m @ Vector((0, 0, 0)), m @ Vector((0, 0, 0.62 * r))], 0.05 * r, "graphite", 5)
    if g:
        g.lathe([(0, 0.54 * r), (0.1 * r, 0.64 * r), (0, 0.76 * r)], at, "white", 8, rot=rot)


def solar_wing(p, at, wide, long, tilt, turn, mast=0.0):
    x, y, z = at
    if mast:
        p.pipe([(x, y, z - mast), (x, y, z)], 0.35, "graphite", 6)
    p.box((wide, long, 0.3), at, "solar", rot=(tilt, 0, turn), bevel=0)
    p.box((wide + 0.7, long + 0.7, 0.2), (x, y, z - 0.22), "foil", rot=(tilt, 0, turn), bevel=0.04)


# ---- the domes -------------------------------------------------------------------
# Rows of joints up the glass. The rows at 0, 27, 54 and 84 are where its panes meet.
MOON_ROWS = (0, 13.5, 27, 40.5, 54, 69, 84)


def moon_dome():
    """A twelfth of the frame: a net of triangles, where the sea's domes have arches."""
    f = Prop("MoonDomeFrame")
    at = lambda a, row, lift=1.0: dome_point(a, MOON_ROWS[row], lift)
    for row in range(len(MOON_ROWS)):
        ends = (-15, -5, 5, 15) if row % 2 == 0 else (-10, 0, 10, 20)
        thick = 2.0 if row % 2 == 0 else 1.3
        for a, b in zip(ends, ends[1:]):
            f.pipe([at(a, row), at((a + b) / 2, row, 2.2), at(b, row)], thick, "ceramic", 6)
        for a in ends[:-1]:
            x, y, z = at(a, row, 1.5)
            f.lathe([(0, -2.6), (2.6, -1.4), (3.2, 0), (2.6, 1.4), (0, 2.6)], (x, y, z), "foil", 8)
    for row in range(len(MOON_ROWS) - 1):
        for a in (-15, -5, 5):
            low, high = (a, a) if row % 2 == 0 else (a + 5, a + 5)
            for lean in (-5, 5):
                f.pipe([at(low, row), at(high + lean, row + 1)], 1.35, "ceramic", 5)
    # The wall it stands on: moon dust printed in layers, with a lit gutter.
    s, g = Prop("MoonDomeSill"), Prop("MoonDomeSill_Glow")
    s.hull([(x, y, z) for x in (-18.6, 18.6) for y, z in ((-9, -6), (13, -6), (-7.5, 4), (-5.5, 7.5), (5.5, 7.5), (8.5, 4))], "print", 0.5)
    for x in (-14, 0, 14):
        s.hull([(x + dx, y, z) for dx in (-2.2, 2.2) for y, z in ((-7, 2), (9.5, -4), (6.5, 7.6), (-5.6, 8.8), (4.6, 9.6))], "ceramic", 0.35)
        s.box((4.8, 1.0, 1.0), (x, 7.4, 6.0), "mango", rot=(-52, 0, 0), bevel=0.12)
    for x in (-7, 7):
        s.box((8.6, 2.2, 1.0), (x, 7.6, 5.9), "foil", rot=(-52, 0, 0), bevel=0.15)
        g.box((7.0, 0.5, 0.8), (x, 6.0, 7.7), "white", bevel=0)
        g.box((7.0, 0.5, 1.0), (x, -6.7, 5.7), "white", bevel=0)
    # A lamp on top, opened out like a flower to the sun.
    crown, cg = Prop("MoonDomeCrown"), Prop("MoonDomeCrown_Glow")
    crown.lathe([(47, -4), (50, -1.5), (48, 2.4), (26, 7), (13, 9), (11, 15), (0, 16)], (0, 0, 0), "ceramic", 24)
    crown.lathe([(47, -4), (38, -6), (12, -7), (0, -7)], (0, 0, 0), "graphite", 24, caps=False)
    for i in range(8):
        a = i * math.pi / 4
        crown.box((17, 34, 0.9), polar(37, a, 19), "solar", rot=(28, 0, math.degrees(a) - 90), bevel=0)
        crown.box((18.4, 35.4, 0.7), polar(37, a, 18.3), "foil", rot=(28, 0, math.degrees(a) - 90), bevel=0.1)
        crown.pipe([polar(12, a, 9), polar(22, a, 12.6), polar(37, a, 18)], 1.0, "graphite", 6)
        cg.box((8, 1.4, 1.4), polar(49.6, a + 0.39, -0.6), "white", rot=(0, 0, math.degrees(a + 0.39) - 90), bevel=0)
    cg.lathe([(8, 16), (9.6, 21), (7, 27), (0, 30)], (0, 0, 0), "white", 16)
    cg.lathe([(11, -7.1), (9, -8), (0, -8.4)], (0, 0, 0), "white", 20)
    return [f, s, g, crown, cg]


def moon_gate():
    """An airlock a road goes through. Six-sided, in two rings with a curtain of air. The road runs along Y."""
    p, g = Prop("MoonGate"), Prop("MoonGate_Glow")
    outline = [(-34, -2), (-35, 12), (-22, 34), (22, 34), (35, 12), (34, -2)]
    def frame(y0, y1, inner, outer, mat, bevel=0.4):
        shape = lambda k: [(x * k, z * k if z > 0 else z) for x, z in outline]
        rings = [[(x0, y0, z0), (x1, y0, z1), (x1, y1, z1), (x0, y1, z0)] for (x0, z0), (x1, z1) in zip(shape(inner), shape(outer))]
        p.loft(rings, mat, bevel=bevel)
    frame(-15, 15, 0.86, 0.95, "print")
    for y in (-13, 0, 13):
        frame(y - 2.6, y + 2.6, 0.82, 1.06, "ceramic")
        frame(y - 0.9, y + 0.9, 0.81, 1.1, "mango", 0.15)
    for s in (-1, 1):
        for y in (-13, 13):
            p.hull([(s * x, y + dy, z) for x, dy, z in ((30, -5, 0), (30, 5, 0), (42, -5, 0), (42, 5, 0), (33, -4, 14), (33, 4, 14), (37, -4, 13), (37, 4, 13))], "regolith", 0.5)
            g.lathe([(1.5, 0), (1.7, 1.6), (0, 3.2)], (s * 35, y, 13.6), "white", 8)
        for k in range(3):
            p.lathe([(0, -9), (1.7, -8), (2.1, -6.6), (2.1, 6.6), (1.7, 8), (0, 9)], (s * (35.4 - k * 1.3), 0, 3 + k * 4.2), "foil", 10, rot=(-90, 0, 0))
    for y in (-15.9, 15.9):
        for x0, z0, x1, z1 in ((-31, 12, -20, 30), (-14, 31.6, 14, 31.6), (20, 30, 31, 12)):
            mid, turn = ((x0 + x1) / 2, y, (z0 + z1) / 2), -math.degrees(math.atan2(z1 - z0, x1 - x0))
            g.box((math.hypot(x1 - x0, z1 - z0) * 0.86, 0.5, 1.2), mid, "white", rot=(0, turn, 0), bevel=0)
    # Two tall numbers' worth of stripes beside the road, for whoever comes in too fast.
    for y in (-19, 19):
        for s in (-1, 1):
            p.box((1.4, 1.4, 9), (s * 31, y, 4.5), "hazard", bevel=0.15)
            g.lathe([(0.8, 0), (0.8, 1.2), (0, 1.8)], (s * 31, y, 9), "white", 8)
    curtain = Prop("MoonGate_Curtain")
    curtain.hull([(x * 0.83, y, z * 0.83 if z > 0 else z) for x, z in outline for y in (-0.4, 0.4)], "white")
    return [p, g, curtain]


def moon_lamp():
    """Beside the roads: a mast on three feet with a panel to feed it."""
    p, g = Prop("MoonLamp"), Prop("MoonLamp_Glow")
    for i in range(3):
        a = i * math.tau / 3 + 0.5
        p.pipe([(0, 0, 3.4), polar(1.8, a, 1.6), polar(2.6, a, 0.1)], 0.22, "foil", 6)
        p.lathe([(0.8, -0.2), (0.8, 0.1), (0, 0.3)], polar(2.6, a, 0.1), "graphite", 8)
    p.pipe([(0, 0, 2.6), (0, 0, 14), (0, 1.2, 16.2), (0, 4.4, 17)], 0.34, "ceramic", 8)
    p.box((1.5, 3.4, 0.6), (0, 5.0, 17.1), "graphite", bevel=0.12)
    g.box((1.1, 2.8, 0.2), (0, 5.0, 16.76), "white", bevel=0)
    p.lathe([(0.5, 0), (0.5, 0.9)], (0, 0, 10), "mango", 8)
    solar_wing(p, (0, -1.8, 13.4), 4.6, 2.8, -38, 0)
    return [p, g]


# ---- homes -----------------------------------------------------------------------
def dome_rings(r, tall, steps=9, scallop=0.35):
    """The outline of a printed dome: a small shelf at every layer."""
    prof = [(r, 0)]
    for i in range(steps):
        t0, t1 = i / steps * math.pi / 2, (i + 1) / steps * math.pi / 2
        a, b = (r * math.cos(t0), tall * math.sin(t0)), (r * math.cos(t1), tall * math.sin(t1))
        prof += [(a[0] + scallop * (1 - i / steps), (a[1] * 0.75 + b[1] * 0.25)), (a[0] * 0.35 + b[0] * 0.65 + scallop * (1 - i / steps), a[1] * 0.25 + b[1] * 0.75), (max(b[0], 0), b[1])]
    return prof


def moon_homes():
    # Two printed shells grown into one another, 32 x 22 x 24.
    p, g = Prop("MoonHome"), Prop("MoonHome_Glow")
    p.lathe(dome_rings(11.4, 17), (-4.4, 0, 0), "print", 26)
    p.lathe(dome_rings(7.6, 11), (8, 0.6, 0), "print", 22)
    p.lathe([(3.4, 15.4), (3.4, 18.2), (2.6, 19), (0, 19.2)], (-4.4, 0, 0), "ceramic", 16)
    g.lathe([(3.45, 16.2), (3.6, 16.4), (3.6, 17.4), (3.45, 17.6)], (-4.4, 0, 0), "white", 16, caps=False)
    # Way in: a square lock with a round-cornered door.
    p.hull([(x, y, z) for x in (-8.6, -0.2) for y, z in ((6, 0), (12.4, 0), (6, 9.4), (11.6, 8.2), (12.4, 6.8))], "ceramic", 0.4)
    p.box((5.6, 0.7, 6.4), (-4.4, 12.4, 3.4), "mango", bevel=0.3)
    p.box((4.0, 0.7, 5.2), (-4.4, 12.65, 3.0), "graphite", bevel=0.4)
    g.box((2.2, 0.3, 1.0), (-4.4, 13.0, 4.3), "white", bevel=0)
    p.box((7, 3, 0.7), (-4.4, 13.6, 0.35), "foil", bevel=0.1)
    # Windows let into the shell under heavy brows.
    for x0, r, tall, turns in ((-4.4, 11.4, 17, (0.35, 2.75, 4.0, 4.9)), (8, 7.6, 11, (1.0, 0.0, 5.0))):
        for a in turns:
            t = 0.42
            c = Vector((x0 + r * math.cos(t) * math.cos(a) * 1.02, r * math.cos(t) * math.sin(a) * 1.02, tall * math.sin(t)))
            turn = math.degrees(a) - 90
            p.box((5.0, 2.4, 4.0), c, "ceramic", rot=(16, 0, turn), bevel=0.7)
            out = Vector((math.cos(a), math.sin(a), 0.28)) * 1.15
            g.box((3.4, 0.5, 2.5), c + out, "white", rot=(16, 0, turn), bevel=0)
    # Air in gold bottles, a panel and a whip.
    for k in (0, 1):
        p.lathe([(0, 0), (1.5, 0.4), (1.9, 1.4), (1.9, 6), (1.5, 7), (0, 7.4)], (4.6 + k * 4.0, -8.6, 0), "foil", 12)
    p.pipe([(4.6, -8.6, 7.2), (6.6, -8.8, 8.6), (8.6, -8.6, 7.2)], 0.3, "graphite", 6)
    solar_wing(p, (8.4, 0.4, 14.6), 8.6, 5.6, 24, 18, 3.6)
    p.pipe([(-8.6, -2, 14), (-9.4, -2.2, 21.4)], 0.14, "graphite", 5)
    g.lathe([(0, -0.5), (0.5, 0), (0, 0.5)], (-9.4, -2.2, 21.8), "white", 8)

    # A garden under glass, 40 long.
    q, h, glass = Prop("MoonGarden"), Prop("MoonGarden_Glow"), Prop("MoonGarden_Glass")
    arch = [math.radians(a) for a in range(0, 181, 15)]
    q.box((40, 25, 2.4), (0, 0, 1.2), "print", bevel=0.4)
    for x in (-19, -9.5, 0, 9.5, 19):
        q.pipe([(x, 11.4 * math.cos(a), 2.4 + 13.6 * math.sin(a)) for a in arch], 0.62, "ceramic", 6)
    for a in (35, 90, 145):
        y, z = 11.4 * math.cos(math.radians(a)), 2.4 + 13.6 * math.sin(math.radians(a))
        q.pipe([(-19, y, z), (19, y, z)], 0.42, "foil", 5)
    for s in (-1, 1):
        q.hull([(s * x, 10.9 * math.cos(a), 2.4 + 13 * math.sin(a)) for a in arch for x in (18.6, 19.8)], "ceramic", 0.15)
        q.box((1.0, 6.4, 8), (s * 20, 0, 6.0), "mango", bevel=0.35)
        h.box((0.4, 3.6, 2.4), (s * 20.6, 0, 7.4), "white", bevel=0)
    rng = random.Random(5)
    for row, y in enumerate((-7, -2.4, 2.4, 7)):
        q.box((35, 2.6, 1.6), (0, y, 3.0), "graphite", bevel=0.2)
        for i in range(12):
            x = -16 + i * 2.9 + rng.uniform(-0.4, 0.4)
            tall = rng.uniform(1.6, 2.6) * (1.6 if row in (1, 2) else 1.0)
            blob(q, (x, y, 3.8 + tall * 0.7), rng.uniform(1.2, 1.7), "sprout" if (i + row) % 3 else "sproutB", rng, 1.0 + tall * 0.16, 0.22, 1)
        h.box((34, 0.5, 0.35), (0, y, 12.6 - abs(y) * 0.36), "white", bevel=0)
        q.box((34.6, 0.9, 0.35), (0, y, 12.95 - abs(y) * 0.36), "graphite", bevel=0)
    glass.loft([[(x, 11.2 * math.cos(a), 2.4 + 13.3 * math.sin(a)) for a in arch] for x in (-18.8, 18.8)], "white", smooth=True)

    # What a tower is stacked from: a lander's foot, rings of rooms, a cap.
    foot, fg = Prop("SpireFoot"), Prop("SpireFoot_Glow")
    foot.lathe([(8.4, 2.4), (9.6, 3.6), (9.6, 10.4), (8.6, 13), (0, 13)], (0, 0, 0), "foil", 8, smooth=False, turn=math.pi / 8)
    foot.lathe([(3.4, 0.6), (4.4, 2.6)], (0, 0, 0), "graphite", 14)
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        foot.pipe([polar(8.6, a, 11), polar(11.2, a, 5.4), polar(12.4, a, 0.8)], 0.75, "ceramic", 7)
        foot.pipe([polar(8.4, a, 4), polar(11.8, a, 2.6)], 0.4, "graphite", 6)
        foot.lathe([(2.6, -0.5), (2.6, 0.2), (1.0, 0.9)], polar(12.4, a, 0.4), "graphite", 12)
        b = i * math.pi / 2
        foot.box((0.8, 7.6, 5.6), polar(9.2, b, 7), "graphite", rot=(0, 0, math.degrees(b)), bevel=0.2)
        fg.box((0.4, 5.8, 3.6), polar(9.6, b, 7), "white", rot=(0, 0, math.degrees(b)), bevel=0)
    drum, dg = Prop("SpireDrum"), Prop("SpireDrum_Glow")
    for k in range(4):
        z, turn = k * 10, k * 0.4
        drum.lathe([(8.2, z), (10.2, z + 1.0), (10.2, z + 7.6), (8.2, z + 8.8)], (0, 0, 0), "ceramic", 12, smooth=False, turn=turn)
        drum.lathe([(7.4, z + 8.6), (7.4, z + 10.1)], (0, 0, 0), "graphite", 12, caps=False)
        drum.lathe([(10.25, z + 1.1), (10.5, z + 1.3), (10.5, z + 2.0), (10.25, z + 2.2)], (0, 0, 0), "mango" if k % 2 else "foil", 12, smooth=False, turn=turn, caps=False)
        for i in range(12):
            a = turn + (i + 0.5) * math.pi / 6
            if (i * 5 + k * 3) % 7 == 0:  # Here a hatch, there a tank.
                drum.lathe([(0, z + 1.4), (1.2, z + 2.0), (1.4, z + 3), (1.4, z + 6), (1.2, z + 7), (0, z + 7.4)], polar(10.6, a), "foil", 9)
                continue
            drum.box((0.5, 3.9, 3.9), polar(9.9, a, z + 4.9), "graphite", rot=(0, 0, math.degrees(a)), bevel=0.3)
            if (i * 7 + k * 5) % 11 < 7:
                dg.box((0.3, 2.9, 2.7), polar(10.12, a, z + 4.9), "white", rot=(0, 0, math.degrees(a)), bevel=0)
    for a in (0.6, 2.7, 4.8):
        drum.pipe([polar(11.2, a, 0), polar(11.2, a, 40)], 0.55, "graphite", 6)
    cap, cg = Prop("SpireCap"), Prop("SpireCap_Glow")
    cap.lathe([(8.2, 0), (10.6, 0.8), (10.6, 2.0), (8.8, 3.2)], (0, 0, 0), "ceramic", 12, smooth=False)
    cap.lathe([(8.4, 3), (7.6, 5.6), (5.2, 7.6), (2.2, 8.4), (0, 8.5)], (0, 0, 0), "visor", 18)
    for i in range(6):
        a = i * math.pi / 3
        cap.pipe([polar(8.7, a, 3), polar(7.8, a, 5.7), polar(5.3, a, 7.8), polar(1.6, a, 8.7)], 0.35, "ceramic", 5)
    dish(cap, cg, (3.4, -5.4, 8.4), 4.2, 38, 150)
    cap.pipe([(-2, 0, 8.2), (-2, 0, 13)], 0.25, "graphite", 5)
    cg.lathe([(0, -0.6), (0.6, 0), (0, 0.6)], (-2, 0, 13.2), "white", 8)
    cg.lathe([(10.65, 1.0), (10.75, 1.4), (10.65, 1.8)], (0, 0, 0), "white", 12, smooth=False, caps=False)
    return [p, g, q, h, glass, foot, fg, drum, dg, cap, cg]


def moon_works():
    # A rocket on its stand, 26 x 26 x 64.
    p, g = Prop("MoonRocket"), Prop("MoonRocket_Glow")
    p.lathe([(13, 0), (13, 2.2), (11.6, 3.2), (6, 3.2), (5, 1), (0, 1)], (0, 0, 0), "print", 8, smooth=False, turn=math.pi / 8)
    p.lathe([(3.6, 8), (5.2, 9.4), (5.2, 40), (4.6, 47), (3.0, 53), (1.2, 57), (0, 58)], (0, 0, 0), "ceramic", 20)
    for z0, z1, mat in ((13, 17.4, "mango"), (30, 31.6, "graphite"), (37, 41.4, "mango")):
        r1 = 5.24 if z1 < 40 else 5.1
        p.lathe([(5.22, z0), (5.34, z0 + 0.1), (5.34, z1 - 0.1), (r1, z1)], (0, 0, 0), mat, 20, caps=False)
    p.lathe([(4.72, 46.4), (3.12, 53), (1.3, 57.1), (0, 58.2)], (0, 0, 0), "graphite", 20)
    p.pipe([(0, 0, 57.8), (0, 0, 63.4)], 0.2, "graphite", 5)
    p.lathe([(1.2, 8.6), (3.4, 4.2), (3.7, 4.2), (1.6, 9)], (0, 0, 0), "graphite", 16, caps=False)
    g.lathe([(3.1, 4.6), (0, 6.4)], (0, 0, 0), "white", 14)
    for i in range(4):
        a = i * math.pi / 2 + 0.3
        c, s = math.cos(a), math.sin(a)
        p.hull([(r * c - t * s, r * s + t * c, z) for t in (-0.35, 0.35) for r, z in ((4.8, 10), (4.8, 22), (10.4, 4.6), (10.4, 10.4), (9.2, 3.2))], "mango", 0.1)
        p.lathe([(1.0, 0), (1.0, 2.4)], polar(10, a, 1.8), "graphite", 8)
    for z in (24, 34, 44):
        g.lathe([(0.8, 0), (0.8, 0.4), (0, 0.5)], (0, 5.2 if z < 44 else 4.8, z), "white", 12, rot=(-90, 0, 0))
        p.lathe([(1.2, -0.3), (1.2, 0.3), (0.85, 0.4)], (0, 5.1 if z < 44 else 4.7, z), "graphite", 12, rot=(-90, 0, 0))
    # The tower that holds it up, with arms and a hose.
    for x in (-2.4, 2.4):
        for y in (-11.6, -8):
            p.pipe([(x, y, 0), (x, y, 56)], 0.4, "graphite", 5)
    for k in range(7):
        z = 4 + k * 8
        p.box((5.6, 4.4, 0.5), (0, -9.8, z), "graphite", bevel=0)
        p.pipe([(-2.4, -8, z - 4), (2.4, -8, z)], 0.24, "foil", 5)
        p.pipe([(2.4, -11.6, z - 4), (-2.4, -11.6, z)], 0.24, "foil", 5)
    for z in (22, 38, 52):
        p.box((2.4, 7, 1.0), (0, -5.8 if z < 50 else -6.6, z), "mango", bevel=0.15)
    p.pipe([(1.6, -8, 30), (2.2, -6.6, 24), (1.4, -5.2, 27)], 0.4, "graphite", 6)
    g.lathe([(0.7, 0), (0.7, 1.0), (0, 1.6)], (0, -9.8, 56), "white", 8)

    # Fuel: three foil balls on a rack, 36 x 24 x 24.
    q, h = Prop("MoonTanks"), Prop("MoonTanks_Glow")
    q.box((36, 24, 1.8), (0, 0, 0.9), "print", bevel=0.35)
    for i, (x, y, r, mat) in enumerate(((-10.4, 1, 7.4, "foil"), (5, -2.6, 8.4, "ceramic"), (14.2, 6.4, 3.9, "foil"))):
        z = 4.4 + r
        q.lathe([(r * math.sin(t), z - r * math.cos(t)) for t in (math.pi * k / 12 for k in range(13))], (x, y, 0), mat, 20)
        q.lathe([(r + 0.05, z - 0.8), (r + 0.55, z - 0.5), (r + 0.55, z + 0.5), (r + 0.05, z + 0.8)], (x, y, 0), "graphite", 20, caps=False)
        for k in range(5):
            a = k * math.tau / 5 + i
            q.pipe([polar_at(x, y, r + 0.3, a, z), polar_at(x, y, r + 0.9, a, 1.6)], 0.4, "graphite", 6)
        q.lathe([(1.3, z + r - 0.3), (1.3, z + r + 0.8), (0.7, z + r + 1.4)], (x, y, 0), "mango", 10)
        h.lathe([(0.5, z + r + 1.4), (0, z + r + 2.2)], (x, y, 0), "white", 8)
    q.pipe([(-10.4, 1, 19.4), (-6, 0, 22.6), (0, -1.6, 23), (5, -2.6, 21.6)], 0.6, "graphite", 7)
    q.pipe([(5, 4.6, 6), (5, 9.4, 4), (-12, 9.6, 4), (-16, 9.6, 2)], 0.7, "mango", 7)
    q.box((6, 3.4, 5), (-2.4, 9.4, 4), "graphite", bevel=0.3)
    h.box((3.6, 0.3, 1.4), (-2.4, 11.2, 5), "white", bevel=0)

    # A long shed with moon dust heaped over it, 44 x 30 x 24.
    w, v = Prop("MoonShed"), Prop("MoonShed_Glow")
    arch = [math.radians(a) for a in range(0, 181, 15)]
    rng = random.Random(3)
    rings = [[(x, (14.6 + rng.uniform(-0.5, 0.5)) * math.cos(a), max(0, (21 + rng.uniform(-0.6, 0.6)) * math.sin(a) ** 0.8)) for a in arch] for x in (-19.4, -12, -4, 4, 12, 19.4)]
    w.loft(rings, "regolith", 0)
    for s in (-1, 1):
        w.hull([(s * x, 13.2 * math.cos(a), 19.4 * math.sin(a) ** 0.85) for a in arch for x in (19, 21.4)], "ceramic", 0.3)
        w.hull([(s * x, 9.6 * math.cos(a), 14.6 * math.sin(a) ** 0.7) for a in arch for x in (21.2, 21.9)], "graphite", 0.12)
        for k in range(4):
            w.box((0.5, 15.6 - k * 1.6, 0.6), (s * 22, 0, 2.4 + k * 3.2), "mango" if k == 0 else "foil", bevel=0.06)
        v.box((0.4, 10, 0.8), (s * 21.7, 0, 16.4), "white", bevel=0)
    for x in (-8, 8):
        w.lathe([(2.6, 18), (2.6, 23), (3.2, 23.4), (3.2, 24.4), (0, 24.6)], (x, 0, 0), "ceramic", 14)
        v.lathe([(2.65, 21.4), (2.8, 21.6), (2.8, 22.4), (2.65, 22.6)], (x, 0, 0), "white", 14, caps=False)
    return [p, g, q, h, w, v]


def polar_at(x, y, r, a, z):
    return (x + r * math.cos(a), y + r * math.sin(a), z)


# ---- what a city is there for ----------------------------------------------------
def moon_cores():
    """62 across and 168 high, like every core."""
    rng = random.Random(12)
    # Moon Gardens: the one tree up here, in a cage of air.
    p, g, glass = Prop("GardenCore"), Prop("GardenCore_Glow"), Prop("GardenCore_Glass")
    p.lathe([(31, 0), (31, 5), (28, 8), (28, 13), (24, 16)], (0, 0, 0), "print", 12, smooth=False)
    p.lathe([(28.2, 8.6), (28.8, 9), (28.8, 12), (28.2, 12.4)], (0, 0, 0), "mango", 12, smooth=False, caps=False)
    for i in range(6):
        a = i * math.tau / 6
        p.pipe([polar(26, a, 10), polar(18, a, 26), polar(13, a, 44), polar(17, a, 62), polar(27, a, 76)], 2.2, "ceramic", 7, 0.7)
        p.lathe([(0, 0), (3, 1), (3.6, 4), (3.6, 14), (3, 17), (0, 18)], polar(23, a + 0.52, 14), "foil", 12)
        g.lathe([(0, -1.4), (1.6, 0), (0, 1.4)], polar(13.6, a, 44), "white", 8)
    p.lathe([(8, 14), (6.4, 40), (8, 60), (20, 72), (27, 77), (29, 82), (27, 84)], (0, 0, 0), "ceramic", 18)
    g.lathe([(6.7, 34), (7.4, 35), (7.4, 47), (6.9, 48)], (0, 0, 0), "white", 18, caps=False)
    p.lathe([(26, 82), (24, 85), (14, 88), (0, 89)], (0, 0, 0), "regolith", 14)
    middle, r = 118, 35
    trunk = [(0, 0, 86), (1.5, 1, 98), (-1, 0, 108), (0, -1, 118)]
    p.pipe(trunk, 4.4, "bark", 8, 0.7)
    for i in range(7):
        a = i * 2.4
        tip = polar(rng.uniform(13, 19), a, rng.uniform(112, 130))
        p.pipe([(0, 0, 104 + i), (tip[0] * 0.4, tip[1] * 0.4, tip[2] - 7), tip], 1.9, "bark", 6, 0.4)
        blob(p, (tip[0], tip[1], tip[2] + 3), rng.uniform(8, 10.5), "sprout" if i % 2 else "sproutB", rng, 0.8, 0.12, 2)
    blob(p, (0, 0, 134), 12, "sprout", rng, 0.75, 0.12, 2)
    blob(p, (2, -3, 126), 13, "sproutB", rng, 0.8, 0.12, 2)
    # The cage: the same triangles as the dome over the city.
    rows = [(-52, 0), (-20, 1), (12, 0), (42, 1), (70, 0)]
    spot = lambda up, i, odd, k=1.0: (k * r * math.cos(math.radians(up)) * math.cos((i + odd / 2) * math.tau / 8), k * r * math.cos(math.radians(up)) * math.sin((i + odd / 2) * math.tau / 8), middle + k * r * math.sin(math.radians(up)))
    heart = Vector((0, 0, middle))
    def bar(a, b, mat):  # Bent, so that it lies on the glass.
        a, b = Vector(a), Vector(b)
        p.pipe([a] + [heart + (a.lerp(b, k) - heart).normalized() * r for k in (0.33, 0.67)] + [b], 0.85, mat, 5)
    for (up, odd), (up2, odd2) in zip(rows, rows[1:]):
        for i in range(8):
            for step in ((0, 1) if odd else (0, -1)):
                bar(spot(up, i, odd), spot(up2, i + step, odd2), "ceramic")
    for up, odd in rows:
        for i in range(8):
            bar(spot(up, i, odd), spot(up, i + 1, odd), "foil" if up == 12 else "ceramic")
    for i in range(8):
        p.pipe([spot(70, i, 0), (0, 0, middle + r + 1)], 0.8, "ceramic", 5)
    p.lathe([(4.5, 150), (5.5, 153), (4, 157), (1, 159), (0.6, 166)], (0, 0, 0), "foil", 12)
    g.lathe([(0, 164.6), (1.6, 166.2), (0, 168)], (0, 0, 0), "white", 10)
    glass.lathe([(r * 0.985 * math.cos(math.radians(a)), middle + r * 0.985 * math.sin(math.radians(a))) for a in range(-56, 91, 12)] + [(0, middle + r * 0.985)], (0, 0, 0), "white", 24)

    # Rocket Port: the big one, held between two towers and ready to go.
    f, h = Prop("RocketCore"), Prop("RocketCore_Glow")
    f.loft([[(s * x, y, z) for s, x, y in ((1, 31, -22), (1, 31, 22), (1, 22, 31), (-1, 22, 31), (-1, 31, 22), (-1, 31, -22), (-1, 22, -31), (1, 22, -31))] for z in (0, 6)], "print", 0.6)
    f.lathe([(21, 6), (20, 10), (15, 10), (13, 4), (0, 4)], (0, 0, 0), "graphite", 18)
    f.lathe([(8, 22), (11, 27), (11, 96), (10.4, 112), (8, 128), (4.6, 141), (1.6, 149), (0, 151)], (0, 0, 0), "ceramic", 28)
    f.lathe([(10.5, 111), (8.12, 128), (4.72, 141), (1.7, 149.2), (0, 151.4)], (0, 0, 0), "visor", 28)
    f.pipe([(0, 0, 150), (0, 0, 162)], 0.7, "graphite", 6, 0.4)
    h.lathe([(0, 160), (1.8, 164), (0, 168)], (0, 0, 0), "white", 10)
    for z0, z1, mat in ((34, 42, "mango"), (58, 60, "graphite"), (76, 78, "graphite"), (88, 98, "mango")):
        f.lathe([(11.05, z0), (11.35, z0 + 0.3), (11.35, z1 - 0.3), (10.95, z1)], (0, 0, 0), mat, 28, caps=False)
    for k in range(3):
        z = 104 + k * 8
        for i in range(8):
            a = i * math.tau / 8 + k * 0.39
            rr = 10.75 - k * 0.62
            h.lathe([(1.15, 0), (0, 0.4)], polar(rr, a, z), "white", 10, rot=(0, 90, math.degrees(a)))
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        x, y = 15.4 * math.cos(a), 15.4 * math.sin(a)
        f.lathe([(3.4, 21), (5, 24), (5, 74), (4.2, 82), (2.2, 89), (0, 92)], (x, y, 0), "ceramic", 18)
        f.lathe([(5.04, 60), (5.3, 60.3), (5.3, 67.7), (5.04, 68)], (x, y, 0), "mango", 18, caps=False)
        f.lathe([(1.8, 23), (4.6, 14), (5.0, 14), (2.4, 24)], (x, y, 0), "graphite", 16, caps=False)
        h.lathe([(4.2, 14.6), (3.2, 10), (0, 6)], (x, y, 0), "white", 14)
        for z in (32, 70):
            f.pipe([(x * 0.66, y * 0.66, z), (x * 0.8, y * 0.8, z)], 1.3, "graphite", 6)
        b = i * math.pi / 2
        c, s = math.cos(b), math.sin(b)
        f.hull([(rr * c - t * s, rr * s + t * c, z) for t in (-0.7, 0.7) for rr, z in ((10.6, 26), (10.6, 52), (20, 14), (20, 26))], "mango", 0.2)
    for s in (-1, 1):
        for x in (22.5, 28.5):
            for y in (-3, 3):
                f.pipe([(s * x, y, 5), (s * x, y, 122)], 0.85, "graphite", 6)
        for k in range(10):
            z = 12 + k * 12
            f.box((7.4, 7.4, 1.0), (s * 25.5, 0, z), "graphite", bevel=0.1)
            if k < 9:
                for y in (-3, 3):
                    f.pipe([(s * 22.5, y, z), (s * 28.5, y, z + 12)], 0.45, "foil", 5)
        for z in (48, 84, 116):
            f.box((14, 3, 2.2), (s * 17, 0, z), "mango", bevel=0.25)
            h.box((8, 0.4, 0.7), (s * 18, 1.7, z), "white", bevel=0)
        f.lathe([(3.4, 122), (3.4, 126), (1.2, 128), (0.8, 136)], (s * 25.5, 0, 0), "ceramic", 10)
        h.lathe([(0, 135), (1.4, 136.6), (0, 138.4)], (s * 25.5, 0, 0), "white", 8)
        dish(f, h, (s * 27, -25, 14), 6.5, 46, s * 24)
        f.lathe([(3, 5), (1.6, 13)], (s * 27, -25, 0), "graphite", 10)
    return [p, g, glass, f, h]


def gravity_engine():
    """What a power station is up here: three great rings round a ball of light. It holds the city down.
    84 long, 66 deep and 86 high."""
    p, g = Prop("GravityEngine"), Prop("GravityEngine_Glow")
    p.loft([[(s * x, y, z) for s, x, y in ((1, 42, -20), (1, 42, 20), (1, 29, 33), (-1, 29, 33), (-1, 42, 20), (-1, 42, -20), (-1, 29, -33), (1, 29, -33))] for z in (0, 5)], "print", 0.5)
    p.lathe([(26, 5), (25, 9), (19, 12), (12, 13)], (0, 0, 0), "ceramic", 12, smooth=False)
    p.lathe([(25.6, 6.4), (26.6, 6.8), (26.6, 8.4), (25.4, 8.8)], (0, 0, 0), "mango", 12, smooth=False, caps=False)
    g.lathe([(9.5, 13), (8, 15), (5, 17), (0, 18)], (0, 0, 0), "white", 18)
    middle = Vector((0, 0, 50))
    for r, wide, thick, tilt, turn, mat in ((33.6, 6.4, 2.6, 0, 0, "ceramic"), (28.2, 5.2, 2.2, 62, 35, "foil"), (23, 4.4, 2.0, -48, -30, "graphite")):
        rings = []
        for k in range(37):
            a = k * math.tau / 36
            c, s = math.cos(a), math.sin(a)
            rings.append([(rr * c, y, rr * s) for rr, y in ((r - thick / 2, -wide / 2), (r + thick / 2, -wide / 2), (r + thick / 2, wide / 2), (r - thick / 2, wide / 2))])
        for target, scale, mm in ((p, 1.0, mat),):
            ob = target.loft(rings, mm, smooth=False, caps=(False, False))
            m = Matrix.Translation(middle) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(tilt), 4, "X")
            ob.data.transform(m)
        for y in (-wide / 2 - 0.15, wide / 2 + 0.15):
            lit = [[((rr) * math.cos(k * math.tau / 36), y + dy, rr * math.sin(k * math.tau / 36)) for rr, dy in ((r - 0.5, -0.2), (r + 0.5, -0.2), (r + 0.5, 0.2), (r - 0.5, 0.2))] for k in range(37)]
            g.loft(lit, "white", caps=(False, False)).data.transform(m)
        for k in range(8):
            a = k * math.tau / 8 + 0.2
            q = m @ Vector((r * math.cos(a), 0, r * math.sin(a)))
            p.box((3.4, 3.4, 3.4), q, "mango" if r < 30 else "graphite", rot=(tilt, math.degrees(-a), turn), bevel=0.5)
    g.lathe([(11 * math.sin(t), 50 - 11 * math.cos(t)) for t in (math.pi * i / 14 for i in range(15))], (0, 0, 0), "white", 22)
    # The outer ring stands in two cradles.
    for s in (-1, 1):
        p.hull([(s * x, y, z) for x, y, z in ((24, -8, 5), (24, 8, 5), (40, -8, 5), (40, 8, 5), (33.4, -5, 34), (33.4, 5, 34), (38, -5, 38), (38, 5, 38))], "ceramic", 0.6)
        p.box((3, 12, 14), (s * 38.6, 0, 20), "mango", rot=(0, s * -8, 0), bevel=0.4)
        for y in (-21, 21):
            p.lathe([(0, 5), (5, 5), (5.4, 7), (5.4, 17), (4.4, 20), (0, 21)], (s * 31, y, 0), "foil", 14)
            p.lathe([(5.45, 10), (5.8, 10.2), (5.8, 12.8), (5.45, 13)], (s * 31, y, 0), "graphite", 14, caps=False)
            p.pipe([(s * 26, y, 9), (s * 20, y * 0.8, 9), (s * 15, y * 0.55, 10)], 1.5, "graphite", 7)
    bolt = [(1.6, 7.4), (-4.6, -0.9), (-0.9, -0.9), (-2.4, -7.4), (4.6, 1.5), (0.8, 1.5)]
    for face in (-1, 1):
        p.box((15, 4, 17), (0, face * 28, 13), "graphite", bevel=0.6)
        p.box((18, 5.4, 1.8), (0, face * 28, 22), "mango", bevel=0.3)
        flat = [(-face * u, v) for u, v in bolt]
        g.loft([[(u * 0.9, face * 30, 13 + v * 0.9) for u, v in flat], [(u * 0.9, face * 31.2, 13 + v * 0.9) for u, v in flat]], "white")
    return [p, g]


# ---- between the cities ----------------------------------------------------------
def moon_ground():
    rng = random.Random(31)
    made = []
    # Boulders: chipped, lying in their own dust.
    for name, seed, stones in (("MoonBoulder", 1, ((0, 0, 7.4), (6.4, 3.4, 3.4), (-5.4, -4.6, 2.6))), ("MoonSlab", 2, ((0, 0, 8.2), (-7, 3, 3.0)))):
        p = Prop(name)
        rr = random.Random(seed)
        for x, y, r in stones:
            pts = []
            for i in range(26):
                z = 1 - 2 * (i + 0.5) / 26
                a = i * 2.39996
                q = math.sqrt(1 - z * z)
                k = r * rr.uniform(0.82, 1.06)
                pts.append((x + q * math.cos(a) * k * (1.25 if name == "MoonSlab" else 1), y + q * math.sin(a) * k, r * 0.42 + z * k * (0.55 if name == "MoonSlab" else 0.82)))
            p.hull(pts, "regolith", 0.3)
        made.append(p)
    # A pillar that a crater's edge has left standing.
    p = Prop("MoonPillar")
    for i in range(5):
        a = i * 1.3
        p.hull([(math.cos(a) * 2.2 * i ** 0.5 + rng.uniform(-3.4, 3.4) * k, math.sin(a) * 2.2 * i ** 0.5 + rng.uniform(-3.4, 3.4) * k, z * (30 - i * 4.6)) for z, k in ((-0.08, 1.3), (0.3, 1.1), (0.6, 0.85), (1, 0.35)) for _ in range(6)], "regolith", 0.25)
    made.append(p)
    # Crystals, in a cracked grey crust.
    for name, count, tall, spread, seed in (("MoonCrystal", 9, 34, 6.5, 4), ("MoonCrystalSmall", 5, 9, 2.4, 9)):
        p, g = pair(name)
        rr = random.Random(seed)
        for i in range(count):
            a = i * 2.39996
            r = spread * (i / count) ** 0.6
            lean = 0.12 + 0.75 * (i / count)
            h = tall * (1 - 0.62 * i / count) * rr.uniform(0.86, 1.1)
            foot = Vector((r * math.cos(a), r * math.sin(a), -tall * 0.05))
            tip = foot + Vector((math.cos(a) * h * lean, math.sin(a) * h * lean, h))
            shard(g, foot, tip, tall * 0.2 * (1 - 0.35 * i / count), "white", rr, 6)
            shard(p, foot + Vector((math.cos(a + 1), math.sin(a + 1), 0)) * spread * 0.2, foot + (tip - foot) * rr.uniform(0.3, 0.5) + Vector((math.cos(a + 1), math.sin(a + 1), 0)) * spread * 0.5, tall * 0.15, "void", rr, 5)
        for i in range(9 if tall > 20 else 5):
            a = i * math.tau / (9 if tall > 20 else 5)
            boulder(p, polar(spread * 1.35, a, 0), tall * 0.1 * rr.uniform(0.8, 1.3), "regolith", rr)
        made += [p, g]
    # Left behind by the first people here: a small lander's legs, and a probe that fell over.
    p, g = pair("OldLander")
    p.lathe([(6.6, 5), (7.4, 6.6), (7.4, 10.6), (6.4, 12)], (0, 0, 0), "foil", 8, smooth=False)
    p.lathe([(2.0, 5.2), (3.4, 1.8), (3.6, 1.8), (2.3, 5.4)], (0, 0, 0), "graphite", 14, caps=False)
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        p.pipe([polar(6.8, a, 10.4), polar(10.6, a, 5), polar(12, a, 0.6)], 0.5, "foil", 6)
        p.pipe([polar(6.6, a, 6), polar(11.2, a, 2.6)], 0.28, "graphite", 5)
        p.lathe([(2.2, -0.4), (2.4, 0.2), (0.8, 0.7)], polar(12, a, 0.3), "foil", 12)
    p.box((2.4, 0.3, 9), (0, 8.8, 5.4), "ceramic", rot=(24, 0, 0), bevel=0.05)
    p.lathe([(4.8, 12), (4.4, 13.4), (2.4, 14), (0, 14)], (0, 0, 0), "graphite", 8, smooth=False)
    dish(p, g, (3.6, -2, 13.6), 3.2, 52, -120)
    p.pipe([(16, 10, 0), (16, 10, 13)], 0.2, "ceramic", 5)
    p.box((6.2, 0.14, 3.8), (19.2, 10, 11), "mango", bevel=0)
    p.box((6.3, 0.2, 1.1), (19.2, 10, 11), "ceramic", bevel=0)
    made += [p, g]
    p, g = pair("OldProbe")
    p.box((4.4, 4.4, 4), (0, 0, 3.2), "foil", rot=(18, 14, 20), bevel=0.25)
    p.box((11, 3.8, 0.25), (7.4, 1.6, 2.6), "solar", rot=(6, 22, 20), bevel=0)
    p.box((7, 3.8, 0.25), (-6.2, -2.2, 3.8), "solar", rot=(-10, -14, 26), bevel=0)
    dish(p, g, (0.4, -1.6, 5.6), 2.8, 30, 200)
    p.pipe([(0, 0, 5), (-1.6, 2.6, 9.4)], 0.12, "graphite", 5)
    g.box((0.7, 0.7, 0.4), (0.4, 0.6, 5.5), "white", rot=(18, 14, 20), bevel=0)
    made += [p, g]
    return made


def fallen_ship():
    """What it came in: a broken ring, half in the ground. 150 across."""
    p, g = pair("FallenShip")
    rng = random.Random(77)
    # A great ring lying tilted, open where it broke.
    R, tilt = 62, Matrix.Rotation(math.radians(15), 4, "X") @ Matrix.Rotation(math.radians(-7), 4, "Y")
    lift = Matrix.Translation((0, 0, 7))
    def around(r, z, a):
        return lift @ tilt @ Vector((r * math.cos(a), r * math.sin(a), z))
    sections = [(-0.35, 1.7), (1.86, 3.5), (3.72, 5.35)]
    for a0, a1 in sections:
        rings, n = [], max(6, round((a1 - a0) * 9))
        for k in range(n + 1):
            a = a0 + (a1 - a0) * k / n
            swell = 1 + 0.16 * math.sin(k * 1.7) * (k % 2)
            ends = 0.5 + 0.5 * min(1, k / 1.5, (n - k) / 1.5)
            rings.append([around(R + r * swell * ends, z * swell * ends, a) for r, z in ((-13, -1), (-9, 6), (0, 9), (10, 5.4), (15, -1), (9, -7), (-8, -7))])
        p.loft(rings, "void", 0.35)
        for r, z in ((-9.4, 6.6), (10.6, 5.9)):
            g.pipe([around(R + r, z, a0 + 0.1 + (a1 - a0 - 0.2) * k / n) for k in range(n + 1)], 0.62, "white", 5)
        # Ribs that show where the skin has gone.
        for a in (a0 - 0.07, a1 + 0.07, a1 + 0.16):
            p.pipe([around(R + r, z, a) for r, z in ((-13, -1), (-9, 6), (0, 9.4), (10, 5.6), (15, -1))], 0.8, "ghost", 6)
    # Its middle, sunk up to the brow, with one great lit eye of a door.
    p.lathe([(26, -4), (24, 5), (18, 12), (10, 16), (0, 17)], (0, 0, 0), "void", 14, smooth=False)
    for i in range(7):
        a = i * math.tau / 7
        p.pipe([polar(26, a, 0), polar(22, a, 9), polar(13, a, 15.6), polar(5, a, 18)], 1.1, "ghost", 6)
        g.pipe([polar(25, a + 0.45, 2), polar(20.4, a + 0.45, 10.4), polar(11.4, a + 0.45, 15.8)], 0.55, "white", 5)
    for i in range(3):
        a = 0.6 + i * 2.1
        p.pipe([polar(23, a, 6), (*polar(36, a)[:2], 14), tuple(around(R - 10, 3, a))], 2.6, "void", 7, 0.8)
    g.lathe([(7, 15.8), (6, 17.6), (0, 18.6)], (0, 0, 0), "white", 20)
    # Splinters thrown out of the ground round it.
    for i in range(11):
        a = i * math.tau / 11 + 0.2
        r = rng.uniform(38, 46) if i % 2 else rng.uniform(80, 88)
        x, y, _ = polar(r, a)
        shard(p, (x, y, -2), (x * 1.08 + rng.uniform(-4, 4), y * 1.08 + rng.uniform(-4, 4), rng.uniform(9, 22)), rng.uniform(4, 7), "void", rng, 5)
    pillar, pg = pair("AlienPillar")
    pillar.hull([(x * k, y * k, z) for z, k in ((-3, 1.15), (16, 1.0), (30, 0.72), (37, 0.2)) for x, y in ((3.4, 1.4), (3.4, -1.4), (-3.4, 1.4), (-3.4, -1.4), (0, 2.6), (0, -2.6))], "void", 0.25)
    for s in (-1, 1):
        for z, w in ((8, 3.0), (13, 1.8), (18, 2.6), (22, 1.2)):
            pg.box((w, 0.4, 0.8), (0.4 if w > 2 else -0.8, s * 2.35 * (1 - (z - 8) * 0.013), z), "white", rot=(s * 2, 0, 0), bevel=0)
        pg.lathe([(1.1, -0.2), (1.3, 0), (1.1, 0.2)], (0, s * 1.95, 28), "white", 12, rot=(90, 0, 0), caps=False)
    return [p, g, pillar, pg]


def slinger():
    """A rail that throws whoever drives onto it to the other side of the moon. 26 wide and 74 long; it throws along +Y."""
    p, g = pair("Slinger")
    path = [(-37, 1.2), (-20, 1.2), (-6, 2.4), (8, 6.6), (20, 13.2), (30, 21.6), (36, 28)]
    p.box((24, 26, 2), (0, -26, 0.4), "print", bevel=0.4)
    p.loft([[(x, y, z + dz) for x, dz in ((-8, 0), (8, 0), (8, -1.4), (-8, -1.4))] for y, z in path], "graphite", 0.1)
    for s in (-1, 1):
        p.loft([[(s * x, y, z + dz) for x, dz in ((8, -2.2), (11, -2.2), (11, 1.6), (8.6, 2.6), (8, 1.6))] for y, z in path], "ceramic", 0.2)
        g.loft([[(s * x, y, z + dz) for x, dz in ((8.7, 2.5), (9.7, 2.2), (9.7, 2.5), (8.7, 2.9))] for y, z in path], "white", 0)
        for y, z in path[3:]:
            p.pipe([(s * 9.6, y, z - 2), (s * 11.6, y - 5, 0)], 0.9, "foil", 7)
            p.pipe([(s * 9.6, y, z - 2), (s * 9.8, y + 1, 0)], 0.7, "graphite", 6)
        p.lathe([(0, 0), (3.6, 0.4), (4, 2), (4, 9), (3.2, 11), (0, 12)], (s * 15, -26, 0), "foil", 14)
        p.pipe([(s * 15, -22, 5), (s * 14, -15, 4), (s * 10.6, -12, 2)], 1.0, "graphite", 7)
    # Hoops that pull harder and harder, and arrows on the way in.
    for y, z, r in ((-12, 2.0, 13), (6, 6, 13), (21, 14, 13), (33, 25, 13)):
        ring_ = [(r * math.cos(math.radians(a)), y - 3 * math.sin(math.radians(a)) * (0.2 + z / 30), z + r * math.sin(math.radians(a))) for a in range(-8, 189, 14)]
        p.pipe(ring_, 1.5, "mango", 8)
        g.pipe([(x * 0.9, yy + 0.3, z + (zz - z) * 0.9) for x, yy, zz in ring_], 0.45, "white", 5)
    for y in (-35, -29, -23):
        g.loft([[(x, y + dy, 1.5 + dz) for x, dy in ((-4, 0), (0, 3), (4, 0), (4, 1.6), (0, 4.6), (-4, 1.6))] for dz in (0, 0.25)], "white")
    return [p, g]


# ---- vehicles --------------------------------------------------------------------
def mesh_wheel(p, at, r, w, turn=90):
    """A wheel woven from wire, as you need where there is no air to put in a tyre. It turns about X."""
    x, y, z = at
    rot = (0, turn, 0)
    p.lathe([(r * 0.9, -w / 2), (r, -w * 0.3), (r, w * 0.3), (r * 0.9, w / 2), (r * 0.84, w * 0.3), (r * 0.84, -w * 0.3), (r * 0.9, -w / 2)], at, "steel", 22, rot=rot, caps=False)
    for i in range(18):
        a = i / 18 * math.tau
        p.box((w * 0.92, r * 0.16, r * 0.1), (x, y - r * 1.01 * math.sin(a), z + r * 1.01 * math.cos(a)), "graphite", rot=(math.degrees(a), 0, (i % 2 * 2 - 1) * 20), bevel=0)
    for i in range(6):
        a = i / 6 * math.tau
        p.pipe([(x, y - r * 0.25 * math.sin(a), z + r * 0.25 * math.cos(a)), (x, y - r * 0.86 * math.sin(a + 0.35), z + r * 0.86 * math.cos(a + 0.35))], r * 0.075, "mango", 5)
    p.lathe([(r * 0.3, -w * 0.4), (r * 0.36, 0), (r * 0.3, w * 0.4), (0, w * 0.46)], at, "ceramic", 12, rot=rot)
    p.lathe([(r * 0.3, w * 0.4), (0, -w * 0.46)], at, "ceramic", 12, rot=(0, turn, 0))


def moon_rover():
    """The buggy up here. An open frame, two seats, foil on everything that must stay cool, and a cluster of thrusters at each corner to jump with."""
    p, g = pair("MoonRover")
    p.box((5.0, 10.6, 0.5), (0, 0.2, 2.1), "graphite", bevel=0.15)
    for s in (-1, 1):
        p.pipe([(s * 2.6, 6.0, 2.2), (s * 2.75, 2, 2.3), (s * 2.75, -4, 2.3), (s * 2.5, -5.6, 2.4)], 0.3, "ceramic", 8)
        p.box((1.7, 1.7, 0.45), (s * 1.15, -0.6, 3.0), "ceramic", bevel=0.18)
        p.box((1.7, 0.4, 2.2), (s * 1.15, -1.7, 4.1), "ceramic", rot=(-14, 0, 0), bevel=0.16)
        p.box((1.2, 0.2, 1.5), (s * 1.15, -1.5, 4.1), "mango", rot=(-14, 0, 0), bevel=0.05)
        # Roll hoop with a bar of lamps.
        p.pipe([(s * 2.6, -2.6, 2.4), (s * 2.4, -2.5, 6.4), (s * 1.6, -2.4, 7.2), (0, -2.4, 7.4)], 0.2, "ceramic", 7)
        p.pipe([(s * 2.4, -2.5, 6.2), (s * 2.5, -5.2, 2.6)], 0.16, "graphite", 6)
        for x in (0.7, 1.7):
            p.lathe([(0.42, -0.35), (0.5, 0), (0.42, 0.15)], (s * x, -2.2, 7.5), "graphite", 10, rot=(-90, 0, 0))
            g.lathe([(0.38, 0.1), (0, 0.24)], (s * x, -2.2, 7.5), "white", 10, rot=(-90, 0, 0))
        # Fenders like curled orange peel, and a jet inside each.
        for y in (3.75, -3.6):
            rings = []
            for k in range(7):
                a = math.radians(24 + k * 22)
                rings.append([(s * x, y + r * math.cos(a), 1.8 + r * math.sin(a)) for x, r in ((2.7, 2.25), (4.6, 2.35), (4.6, 2.2), (2.7, 2.1))])
            p.loft(rings, "mango", 0)
            p.pipe([(s * 2.3, y, 2.2), (s * 3.4, y, 1.8)], 0.3, "graphite", 6)
            quad(p, (s * 2.95, y * 0.5, 2.5), 0.3, ((0, 0, -1), (0, 1 if y > 0 else -1, 0)), s)
        g.box((0.8, 0.1, 0.3), (s * 1.9, -6.0, 2.7), "white", bevel=0)
    # Nose: a foil box, a hazard bar and two big eyes.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((2.1, 3.4, 2.3), (1.7, 6.8, 2.2), (1.9, 3.4, 3.7), (1.4, 6.4, 3.0))], "foil", 0.14)
    for s in (-1, 1):
        p.lathe([(0.55, -0.4), (0.66, 0), (0.56, 0.2)], (s * 1.05, 6.7, 3.1), "graphite", 12, rot=(-84, 0, 0))
        g.lathe([(0.5, 0.14), (0, 0.3)], (s * 1.05, 6.7, 3.1), "white", 12, rot=(-84, 0, 0))
    p.pipe([(-2.3, 6.6, 1.7), (-1.4, 7.5, 1.7), (1.4, 7.5, 1.7), (2.3, 6.6, 1.7)], 0.2, "graphite", 7)
    p.pipe([(0, 1.6, 2.4), (0, 1.5, 3.9)], 0.16, "graphite", 6)
    p.box((2.4, 0.3, 1.2), (0, 1.7, 4.2), "graphite", rot=(-24, 0, 0), bevel=0.1)
    g.box((1.7, 0.1, 0.7), (0, 1.5, 4.22), "white", rot=(-24, 0, 0), bevel=0)
    # Behind the seats: air, a battery and a dish that looks for home.
    for x in (-1.2, 0, 1.2):
        p.lathe([(0, 2.4), (0.45, 2.6), (0.55, 3), (0.55, 4.8), (0.4, 5.2), (0, 5.3)], (x, -3.6, 0), "foil", 10)
    p.box((3.8, 1.5, 1.4), (0, -5.0, 3.1), "ceramic", bevel=0.18)
    p.pipe([(-2.1, -4.8, 2.8), (-2.2, -5.0, 8.6)], 0.09, "graphite", 5)
    dish(p, g, (1.7, -4.8, 5.4), 1.7, 42, 24)
    p.pipe([(1.7, -4.8, 3.6), (1.7, -4.8, 5.3)], 0.14, "graphite", 5)
    w = Prop("MoonWheel")
    mesh_wheel(w, (0, 0, 0), 1.72, 1.6)
    return [p, g, w]


def nozzle(p, at, way, r):
    """A small bell, pointing where its gas goes."""
    way = Vector(way).normalized()
    rot = [math.degrees(a) for a in way.to_track_quat("Z", "Y").to_euler()]
    p.lathe([(r * 0.35, -0.3 * r), (r * 0.42, 0.3 * r), (r * 0.85, 1.7 * r), (r * 0.72, 1.7 * r), (r * 0.3, 0.5 * r), (0, 0.4 * r)], at, "graphite", 10, rot=rot, caps=False)


def quad(p, at, r=0.5, ways=((0, 0, 1), (0, 0, -1), (0, 1, 0), (0, -1, 0)), side=0):
    """Reaction thrusters: a little block with a nozzle each way. A puff from one pushes the other way."""
    p.box((r * 2.1, r * 2.1, r * 2.1), at, "ceramic", bevel=r * 0.3)
    p.box((r * 2.3, r * 0.6, r * 2.3), at, "mango", bevel=0.03)
    for way in (*ways, *(((side, 0, 0),) if side else ())):
        nozzle(p, Vector(at) + Vector(way) * r * 1.2, way, r)


def leg(p, foot, hip, pad=1.3, mat="foil"):
    knee = [(a + b) / 2 for a, b in zip(foot, hip)]
    knee[2] += 0.6
    p.pipe([hip, knee, foot], 0.28, mat, 6)
    p.lathe([(pad, -0.2), (pad, 0.12), (pad * 0.4, 0.4)], (foot[0], foot[1], 0.24), "graphite", 12)


def moon_hopper():
    """Where the helicopter would stand: a lander's cabin, all window at the front, steered by puffs of gas."""
    p, g = pair("Hopper")
    n = 10
    ring8 = lambda y, r, z, turn=math.pi / 8: [(r * math.cos(turn + k * math.pi / 4), y, z + r * 0.92 * math.sin(turn + k * math.pi / 4)) for k in range(8)]
    p.loft([ring8(-7.4, 2.4, 6.2), ring8(-5.6, 3.9, 6.2), ring8(2.4, 4.2, 6.0), ring8(4.4, 3.9, 5.9)], "ceramic", 0.2)
    p.loft([ring8(4.3, 3.6, 5.9), ring8(6.6, 3.1, 5.7), ring8(8.2, 1.7, 5.4)], "visor", 0.12)
    for k in range(8):
        a = math.pi / 8 + k * math.pi / 4
        p.pipe([(r * math.cos(a), y, z + r * 0.92 * math.sin(a)) for y, r, z in ((4.3, 3.95, 5.9), (6.65, 3.2, 5.7), (8.3, 1.75, 5.4))], 0.17, "ceramic", 5)
    p.loft([ring8(-0.6, 4.35, 6.05), ring8(0.9, 4.35, 6.05)], "mango", 0.08)
    p.box((5.6, 6.6, 2.6), (0, -1.4, 2.7), "foil", bevel=0.3)
    # Crown: a hatch, a dish and a beacon.
    p.lathe([(1.7, 9.4), (1.7, 10.4), (1.3, 10.9), (0, 11)], (0, -1.4, 0), "graphite", 12)
    dish(p, g, (0, -5.0, 10.4), 2.3, 52, 180)
    g.lathe([(0.35, 10.9), (0.35, 11.5), (0, 11.9)], (0, -1.4, 0), "white", 8)
    for s in (-1, 1):
        for y in (3.4, -5.6):
            leg(p, (s * 5.2, y * 1.05, 0.3), (s * 2.6, y * 0.7, 3.2))
            # Thrusters at each corner, out on a truss.
            x, yy = s * 7.6, y * 1.15
            for z in (6.0, 7.2):
                p.pipe([(s * 3.4, y * 0.8, z + (z - 6.6) * 0.9), (x, yy, z * 0.4 + 6.6 * 0.6)], 0.17, "foil", 5)
            for k in range(3):
                t = 0.25 + k * 0.27
                p.pipe([(s * 3.4 + (x - s * 3.4) * t, y * 0.8 + (yy - y * 0.8) * t, 6.6 - 0.9 * (1 - t)), (s * 3.4 + (x - s * 3.4) * (t + 0.14), y * 0.8 + (yy - y * 0.8) * (t + 0.14), 6.6 + 0.8 * (1 - t))], 0.1, "graphite", 4)
            quad(p, (x, yy, 6.7), 0.62, side=s)
            g.lathe([(0.2, 0), (0, 0.34)], (x, yy, 7.42 + 0.3), "white", 8)
        p.box((0.24, 3.0, 4.2), (s * 4.15, -2.6, 6.0), "graphite", bevel=0.2)
        g.box((0.2, 1.7, 1.2), (s * 4.3, -2.6, 7.0), "white", bevel=0)
        p.lathe([(0.55, -0.3), (0.62, 0.2), (0.5, 0.35)], (s * 1.9, 7.0, 3.2), "graphite", 10, rot=(-90, 0, 0))
        g.lathe([(0.45, 0.3), (0, 0.5)], (s * 1.9, 7.0, 3.2), "white", 10, rot=(-90, 0, 0))
    for x in (-1.1, 1.1):
        p.lathe([(0, -3), (0.9, -2.6), (1.1, -1.8), (1.1, 1.8), (0.9, 2.6), (0, 3)], (x * 1.2, -8.4, 6.2), "foil", 10)
    # The one that sets it down, under its middle.
    p.lathe([(0.7, 2.0), (0.9, 1.5), (1.7, 0.7), (1.55, 0.7), (0.7, 1.6)], (0, -1.4, 0), "graphite", 16, caps=False)
    return [p, g]


def moon_tether():
    """The gunship here: two long prongs with a reel of cable between them."""
    p, g = pair("TetherShip")
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.2, 7.4, 5.2), (2.8, 3.0, 4.6), (2.8, -7.6, 4.8), (1.4, -10.4, 5.8), (1.0, 6.6, 6.6), (2.6, 1.6, 8.0), (2.4, -7.0, 8.2), (1.2, -10.2, 7.6))], "ceramic", 0.25)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.8, 7.0, 6.3), (1.8, 2.4, 7.4), (0.9, 5.2, 7.9), (1.3, 1.4, 9.0), (1.5, -0.6, 8.6))], "visor", 0.14)
    p.pipe([(0, 7.1, 6.5), (0, 5.1, 8.1), (0, 1.2, 9.2)], 0.16, "ceramic", 5)
    # The reel, and the hook it fires.
    p.lathe([(2.1, -1.9), (2.1, -1.5), (1.2, -1.4), (1.2, 1.4), (2.1, 1.5), (2.1, 1.9), (0, 1.9)], (0, 4.4, 3.4), "graphite", 16, rot=(0, 90, 0))
    p.lathe([(1.2, -1.35), (1.75, -1.2), (1.75, 1.2), (1.2, 1.35)], (0, 4.4, 3.4), "mango", 16, rot=(0, 90, 0), caps=False)
    p.pipe([(0, 5.6, 2.4), (0, 9.8, 2.8)], 0.42, "graphite", 8)
    for i in range(3):
        a = i * math.tau / 3 + 0.5
        p.pipe([(0, 9.6, 2.8), (0.7 * math.cos(a), 10.8, 2.8 + 0.7 * math.sin(a)), (0.9 * math.cos(a), 10.2, 2.8 + 0.9 * math.sin(a))], 0.2, "steel", 5, 0.4)
    g.lathe([(0.3, 0), (0, 0.8)], (0, 10.6, 2.8), "white", 8, rot=(-90, 0, 0))
    for s in (-1, 1):
        # The prongs: this is what you see first.
        p.hull([(s * x, y, z) for x, y, z in ((3.0, 4.6, 5.0), (3.0, -4.0, 4.8), (4.6, 5.0, 5.0), (4.6, -4.6, 4.8), (3.2, 4.0, 6.6), (4.4, 4.0, 6.6), (4.6, 13.6, 5.2), (5.2, 13.6, 5.2), (4.7, 13.2, 5.9))], "graphite", 0.12)
        p.hull([(s * x, y, z) for x, y, z in ((3.4, 5.4, 6.4), (4.4, 5.4, 6.4), (4.5, 10.4, 5.95), (5.0, 10.4, 5.95), (3.4, 5.4, 6.75), (4.4, 5.4, 6.75), (4.5, 10.2, 6.25), (5.0, 10.2, 6.25))], "mango", 0.03)
        g.lathe([(0, -0.5), (0.4, 0), (0, 0.5)], (s * 4.95, 13.8, 5.5), "white", 8)
        g.box((0.14, 5.4, 0.3), (s * 4.55, 8.4, 5.4), "white", rot=(0, 0, s * -4), bevel=0)
        # Stub wings with a ball of gas on each, and thrusters at their corners.
        p.hull([(s * x, y, z) for x in (2.4, 7.0) for y, z in ((-1.6, 6.2), (-5.4, 6.2), (-2.0, 6.9), (-5.0, 6.9))], "ceramic", 0.1)
        p.lathe([(1.5 * math.sin(t), -1.5 * math.cos(t)) for t in (math.pi * i / 10 for i in range(11))], (s * 5.2, -3.4, 7.6), "foil", 14)
        for y in (0.6, -7.4):
            p.pipe([(s * 6.8, -3.4 + (1.4 if y > 0 else -1.4), 6.5), (s * 7.6, y, 6.5)], 0.3, "graphite", 6)
            quad(p, (s * 7.7, y, 6.5), 0.55, side=s)
        p.lathe([(0, 2.6), (0.32, 2.0), (0.36, -2), (0, -2.2)], (s * 5.2, -3.2, 5.4), "foil", 10, rot=(-90, 0, 0))
        leg(p, (s * 3.2, 1.6, 0.3), (s * 2.2, 0.6, 4.8), 1.0, "graphite")
    leg(p, (0, -8.6, 0.3), (0, -7.6, 5.0), 1.0, "graphite")
    p.lathe([(1.6, 0), (1.8, 0.4), (1.2, 2.2), (1.4, 2.2)], (0, -10.0, 6.7), "graphite", 14, rot=(90, 0, 0), caps=False)
    g.lathe([(1.0, 1.2), (0, 0.9)], (0, -10.0, 6.7), "white", 12, rot=(90, 0, 0))
    return [p, g]


def moon_small():
    """The scout: a white ball with one amber eye and thrusters on four arms. And the bomber: a flat dart with a belly of foil."""
    p, g = pair("MoonDrone")
    p.lathe([(2.3 * math.sin(t), -2.3 * math.cos(t)) for t in (math.pi * i / 12 for i in range(13))], (0, 0, 0.4), "ceramic", 18)
    p.lathe([(2.35, -0.35), (2.5, -0.2), (2.5, 0.2), (2.35, 0.35)], (0, 0, 0.4), "mango", 18, caps=False)
    p.lathe([(1.3, 1.6), (1.6, 1.9), (1.5, 2.4), (1.2, 2.5)], (0, 0, 0.4), "graphite", 16, rot=(-90, 0, 0))
    g.lathe([(1.15, 2.3), (0.8, 2.6), (0, 2.8)], (0, 0, 0.4), "white", 16, rot=(-90, 0, 0))
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * 4.1, sy * 3.5
            p.pipe([(sx * 1.6, sy * 1.3, 0.8), (x, y, 1.0)], 0.3, "graphite", 6)
            quad(p, (x, y, 1.0), 0.42, side=sx)
    solar_wing(p, (0, -3.6, 1.6), 5.6, 2.2, 12, 0)
    p.pipe([(0, -1.6, 1.8), (0, -2.2, 4.4)], 0.07, "graphite", 5)
    g.lathe([(0, -0.2), (0.22, 0), (0, 0.22)], (0, -2.2, 4.5), "white", 8)

    b, h = pair("MoonBomber")
    b.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.6, 25, 0.6), (4.4, 10, -1.6), (5.6, -14, -1.8), (4.4, -20, 0.6), (0.5, 24, 1.4), (3.6, 8, 3.4), (4.4, -14, 4.2), (3.6, -20, 3.2))], "ceramic", 0.3)
    b.box((7, 22, 1.4), (0, -4, -2.0), "foil", bevel=0.3)
    b.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.7, 18, 2.2), (2.0, 10, 3.0), (1.0, 14.6, 3.7), (1.4, 8, 4.4), (1.8, 5.6, 3.9))], "visor", 0.15)
    for s in (-1, 1):
        b.hull([(s * x, y, z) for x, y, z in ((4, 8, -0.8), (4, -17, -0.6), (4, 6, 1.4), (4, -16, 1.8), (28, -14, 0.4), (28, -20, 0.4), (28, -14.4, 1.0), (28, -19.6, 1.0))], "ceramic", 0.12)
        b.hull([(s * x, y, z) for x, y, z in ((22, -8.9, 0.1), (22, -19.4, 0.1), (22, -9.2, 1.4), (22, -19, 1.4), (28.4, -13.8, 0.2), (28.4, -20.2, 0.2), (28.4, -14.2, 1.2), (28.4, -19.8, 1.2))], "mango", 0.05)
        b.hull([(s * x, y, z) for x in (27.9, 28.6) for y, z in ((-13, 0.4), (-20.6, 0.4), (-18.6, 7), (-22, 7))], "graphite", 0.06)
        # One ball of gas either side, and thrusters at the tips, the nose and along the tail.
        b.lathe([(2.6 * math.sin(t), -2.6 * math.cos(t)) for t in (math.pi * i / 12 for i in range(13))], (s * 9.5, -12, 1.6), "foil", 16)
        quad(b, (s * 24.5, -21.4, 0.8), 0.9)
        quad(b, (s * 3.0, 13, 1.0), 0.7, side=s)
        for x in (7, 11, 15):
            nozzle(b, (s * x, -17.6, 0.6), (0, -1, 0), 1.0)
        h.box((9, 0.4, 0.4), (s * 13, 1.0, 0.9), "white", rot=(0, 0, s * -36), bevel=0)
    return [p, g, b, h]


def moon_tanks():
    """Six woven wheels where the others have tracks. Takes the same turrets."""
    p, g = pair("MoonTankBody")
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((4.4, 8.6, 2.4), (4.4, -9.2, 2.4), (4.6, 10.4, 4.0), (4.6, -10, 4.2), (4.6, 7, 5.6), (4.6, -9.6, 5.8))], "graphite", 0.2)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((8.6, 8.0, 4.8), (8.6, -9.4, 4.8), (8.4, 6.2, 5.7), (8.4, -9.4, 5.9), (6.4, 4.4, 6.7), (6.4, -8.4, 6.7), (3.6, 10.8, 4.6))], "ceramic", 0.2)
    for s in (-1, 1):
        for y in (-6.6, 0, 6.6):
            mesh_wheel(p, (s * 7.4, y, 2.6), 2.7, 2.8)
            p.pipe([(s * 3.8, y, 3.6), (s * 6.2, y, 2.6)], 0.5, "foil", 7)
        for y in (-3.3, 3.3):
            p.box((2.6, 2.6, 0.5), (s * 7.6, y, 5.0), "mango", bevel=0.12)
        p.box((0.24, 14.6, 0.34), (s * 8.7, -0.8, 5.35), "mango", bevel=0.05)
        p.lathe([(0.7, -0.3), (0.75, 0.3), (0.6, 0.45)], (s * 5.4, 8.6, 5.6), "graphite", 12, rot=(-90, 0, 0))
        g.lathe([(0.6, 0.38), (0, 0.55)], (s * 5.4, 8.6, 5.6), "white", 12, rot=(-90, 0, 0))
        g.box((1.4, 0.1, 0.4), (s * 6.0, -9.7, 5.4), "white", bevel=0)
        for k in range(2):
            p.lathe([(0, -2.6), (0.7, -2.3), (0.9, -1.7), (0.9, 1.7), (0.7, 2.3), (0, 2.6)], (s * (5.6 + k * 1.7), -7.2, 7.2), "foil", 10, rot=(-90, 0, 0))
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((3.6, 10.6, 4.5), (3.9, 7.6, 5.75), (3.6, 10.75, 4.7), (3.9, 7.7, 5.95))], "hazard", 0.04)
    solar_wing(p, (0, -7.4, 7.4), 6.4, 4.4, -7, 0)
    p.pipe([(-6.6, -8.8, 5.9), (-6.7, -9.2, 11.5)], 0.08, "graphite", 5)
    g.lathe([(0, -0.25), (0.28, 0), (0, 0.25)], (-6.7, -9.2, 11.7), "white", 8)
    p.lathe([(4.2, 6.5), (4.4, 6.85), (4.0, 6.95), (0, 6.95)], (0, 0, 0), "graphite", 24)
    return [p, g]


# ---- its own kind ----------------------------------------------------------------
def moon_forms():
    """What Perigon turns into. All of it hangs on its chest, so its head turns inside."""
    rng = random.Random(44)
    made = []
    # Moon rock comes up off the ground and stays there, in a ring round its shoulders.
    p, g = pair("PerigonFormA")
    made += [p, g]
    for i in range(11):
        a = i * math.tau / 11 + 0.28
        r = 15.5 + rng.uniform(-1.2, 1.2)
        c = Vector((math.cos(a) * r, 7.4 + math.sin(a) * 2.6 + rng.uniform(-1, 1), math.sin(a) * r * 0.86 + 1.5))
        size = rng.uniform(2.5, 3.9) * (1.25 if math.sin(a) > 0.2 else 0.9)
        pts = []
        for k in range(18):
            z = 1 - 2 * (k + 0.5) / 18
            q = math.sqrt(1 - z * z)
            w = size * rng.uniform(0.72, 1.12)
            pts.append(game(c.x + q * math.cos(k * 2.4) * w * 0.8, c.y + z * w * 1.35, c.z + q * math.sin(k * 2.4) * w * 0.8))
        p.hull(pts, "regolith", 0.12)
        # Torn out by the root: the underside still burns.
        shard(g, game(c.x, c.y - size * 0.5, c.z), game(c.x + rng.uniform(-0.6, 0.6), c.y - size * 1.75, c.z), size * 0.62, "white", rng, 6)
    # Then four more arms, folded over its back like a spider's.
    p, g = pair("PerigonFormB")
    made += [p, g]
    for s in (-1, 1):
        for root, elbow, wrist, claw, thick in (((2.4, 4.8, 4.0), (13.5, 19.5, 10.5), (21.5, 9.0, 1.0), (19.5, -1.0, -7.5), 1.15), ((2.6, 0.2, 4.2), (15.5, 5.5, 12.5), (21.0, -6.5, 5.0), (18.0, -13.0, -1.5), 1.0)):
            mirror = lambda q: game(s * q[0], q[1], q[2])
            p.pipe([mirror(root), mirror([(a * 0.5 + b * 0.5) + k for a, b, k in zip(root, elbow, (0, 1.2, 0.8))]), mirror(elbow)], thick, "ghost", 8, 0.75)
            p.pipe([mirror(elbow), mirror([(a * 0.5 + b * 0.5) + k for a, b, k in zip(elbow, wrist, (1.6, 0.8, 0))]), mirror(wrist)], thick * 0.78, "ghost", 7, 0.7)
            p.lathe([(0, -thick * 1.6), (thick * 1.25, -thick * 0.8), (thick * 1.45, 0), (thick * 1.25, thick * 0.8), (0, thick * 1.6)], mirror(elbow), "ghost", 10)
            for k in (-1, 0, 1):
                tip = [c + d for c, d in zip(claw, (k * 2.2, abs(k) * 0.8, k * 1.4))]
                bend = [(a + b) / 2 + d for a, b, d in zip(wrist, tip, (1.4 + k, 0.6, -0.8))]
                p.pipe([mirror(wrist), mirror(bend), mirror(tip)], thick * 0.5, "bone", 6, 0.08)
            g.lathe([(0, -0.9), (1.15 * thick, 0), (0, 0.9)], mirror(wrist), "white", 8)
            g.pipe([mirror([a + d for a, d in zip(root, (0.6, 0.8, 0.9))]), mirror([(a * 0.5 + b * 0.5) + k for a, b, k in zip(root, elbow, (0, 1.9, 1.6))]), mirror([a + d for a, d in zip(elbow, (0, 0.9, 1.0))])], 0.34, "white", 5, 0.6)
    # Last, a broken ring of its own ship behind its head.
    p, g = pair("PerigonFormC")
    made += [p, g]
    c, R = Vector((0, 15.5, 10.5)), 23.0
    for a0, a1, k in ((-28, 62, 1.0), (74, 150, 1.12), (161, 208, 0.9)):
        rings, inner = [], []
        n = max(5, (a1 - a0) // 9)
        for j in range(n + 1):
            a = math.radians(a0 + (a1 - a0) * j / n)
            fat = 2.7 * k * (0.35 + 0.65 * min(1, j / 1.2, (n - j) / 1.2)) * (1.12 if j % 2 else 0.94)
            at = lambda r, z: game(c.x + math.cos(a) * r, c.y + math.sin(a) * r, c.z + z - math.sin(a) * 2.0)
            rings.append([at(R - fat, 0), at(R - fat * 0.3, -1.5), at(R + fat, -0.8), at(R + fat * 1.25, 0.4), at(R + fat * 0.6, 1.8), at(R - fat * 0.5, 1.6)])
            inner.append(at(R - fat - 0.25, -0.1))
        p.loft(rings, "void", 0.12)
        g.pipe(inner, 0.5, "white", 5)
    for i, turn in enumerate((-12, 14, 40, 84, 106, 128, 146, 172, 196)):
        a = math.radians(turn)
        reach = 9.5 if i % 2 else 6.0
        foot, tip = R + 1.5, R + 2 + reach
        at = lambda r: game(c.x + math.cos(a) * r, c.y + math.sin(a) * r, c.z - math.sin(a) * 2.0 + (r - R) * 0.18)
        shard(p, at(foot), at(tip), 3.0, "void", rng, 5)
        shard(g, at(tip - 1.2), at(tip + 3.2), 1.3, "white", rng, 5)
    return made


def moon_young():
    """Small grey ones that walk, and eyes that float. Each has a piece drawn over it when it is grown."""
    # Greyling: nearly all head. Its hips are at 3.4 and its shoulders at 5.
    p, g = pair("Greyling")
    p.lathe([(0, 2.9), (0.75, 3.1), (0.95, 3.7), (0.62, 4.6), (0.95, 5.2), (0.45, 5.9), (0.34, 6.6)], (0, 0, 0), "ghost", 12)
    for z, r in ((3.9, 0.98), (4.3, 0.84), (4.7, 0.82)):
        p.lathe([(r * 0.92, z - 0.12), (r, z), (r * 0.92, z + 0.12)], (0, 0, 0), "ghost", 12, caps=False)
    # A long skull, pointed at the chin and leaning back.
    rings = []
    for z, w, front, back in ((5.7, 0.35, 1.3, -0.2), (6.3, 0.95, 1.75, -0.8), (7.2, 1.75, 1.95, -1.7), (8.3, 2.35, 1.9, -2.5), (9.3, 2.3, 1.5, -2.9), (10.1, 1.6, 0.7, -2.7), (10.6, 0.6, -0.3, -1.9)):
        mid, half = (front + back) / 2, (front - back) / 2
        rings.append([(w * math.cos(k * math.tau / 16), mid + half * math.sin(k * math.tau / 16), z) for k in range(16)])
    p.loft(rings, "ghost", smooth=True)
    for s in (-1, 1):
        # Black eyes, tilted, with one cold point of light in each.
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1)
        bm.transform(Matrix.Translation((s * 1.12, 1.42, 7.95)) @ Euler((math.radians(-8), math.radians(s * 34), math.radians(-s * 36))).to_matrix().to_4x4() @ Matrix.Diagonal((0.62, 0.42, 1.12, 1)))
        p.add(bm, "gloss", smooth=True)
        g.lathe([(0, -0.2), (0.24, 0), (0, 0.2)], (s * 1.22, 1.86, 7.9), "white", 8, rot=(-90, 0, -s * 30))
    p.pipe([(-0.42, 1.78, 6.42), (0, 1.9, 6.32), (0.42, 1.78, 6.42)], 0.1, "ink", 5)
    leg, arm = Prop("GreylingLeg"), Prop("GreylingArm")
    leg.pipe([(0, 0, 0.1), (0.1, 0.7, -1.4), (0, -0.25, -3.0)], 0.32, "ghost", 7, 0.62)
    for k in (-1, 0, 1):
        leg.pipe([(0, -0.25, -3.0), (k * 0.35, 0.5, -3.18), (k * 0.6, 1.25, -3.3)], 0.2, "ghost", 5, 0.4)
    arm.pipe([(0, 0, 0), (0.42, 0.15, -1.6), (0.25, 0.9, -3.0)], 0.24, "ghost", 7, 0.7)
    for k in (-1, 0, 1):
        arm.pipe([(0.25, 0.9, -3.0), (0.25 + k * 0.28, 1.4, -3.8), (0.25 + k * 0.4, 1.3, -4.7)], 0.13, "ghost", 5, 0.25)
    # Longfinger: grown. Moon stone over its shoulders, and light where the stone has split.
    e, eg = pair("GreylingElder")
    rng = random.Random(8)
    for s in (-1, 1):
        e.hull([(s * (1.1 + rng.uniform(0, 1.5)), rng.uniform(-1, 0.8), rng.uniform(4.9, 6.3)) for _ in range(12)], "regolith", 0.08)
        shard(e, (s * 1.7, -0.6, 5.6), (s * 3.5, -1.8, 8.2), 0.9, "void", rng, 5)
        shard(eg, (s * 1.3, -0.9, 5.8), (s * 2.2, -2.4, 7.6), 0.42, "white", rng, 5)
        eg.pipe([(s * 0.5, -2.2, 10.2), (s * 1.1, -2.6, 9.2), (s * 1.0, -2.6, 8.0)], 0.13, "white", 5)
    for i in range(5):
        z = 10.5 - i * 1.15
        shard(e, (0, -1.9 - 0.75 * math.sin(i * 0.8), z), (0, -4.1 - 0.9 * math.sin(i * 0.8), z + 0.9), 0.8 - i * 0.08, "void", rng, 5)
    # Gloamling: an eye the size of a car, with fingers hanging where a body should be.
    q, h = pair("Gloamling")
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=2.5)
    for v in bm.verts:
        if v.co.y < 0:
            v.co.y *= 1.35
        v.co.z *= 0.92
    q.add(bm, "ghost", smooth=True)
    # Heavy lids round a black ball, and a slit of light.
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.75)
    bm.transform(Matrix.Translation((0, 1.35, 0.1)))
    q.add(bm, "gloss", smooth=True)
    for sign, lift in ((1, 0.55), (-1, -0.4)):
        q.pipe([(2.1 * math.sin(a), 1.35 + 1.25 * math.cos(a), 0.1 + sign * 1.25 * math.cos(a) + lift * 0.2) for a in (math.radians(d) for d in range(-80, 81, 20))], 0.44, "ghost", 7)
    h.hull([(x, y, z) for x, y, z in ((0, 2.95, 1.0), (0, 2.95, -0.8), (0.42, 3.05, 0.1), (-0.42, 3.05, 0.1), (0, 3.3, 0.1))], "white")
    for i in range(7):
        a = math.pi * (1.0 + 1.0 * i / 6) if i % 2 else math.pi * (i / 6)
        x, y = 1.5 * math.cos(a), 1.3 * math.sin(a) - 0.6
        long = 3.4 + (i * 37 % 5) * 0.45
        q.pipe([(x, y, -1.5), (x * 1.5, y * 1.2, -1.5 - long * 0.4), (x * 1.35, y * 1.3 - 0.4, -1.5 - long * 0.75), (x * 0.95, y - 1.0, -1.5 - long)], 0.34, "ghost", 6, 0.2)
        q.lathe([(0, -0.36), (0.36, 0), (0, 0.36)], (x * 1.5, y * 1.2, -1.5 - long * 0.4), "ghost", 7)
    # Nightgaze: grown. A crown of splinters, and small eyes all round.
    f, fg = pair("GloamlingElder")
    for i in range(9):
        a = math.radians(-20 + i * 27.5)
        d = Vector((math.cos(a), -0.45, math.sin(a)))
        shard(f, d * 2.2, d * (4.6 if i % 2 else 3.7), 0.95, "void", rng, 5)
        if i % 2:
            shard(fg, d * 4.0, d * 5.3, 0.4, "white", rng, 5)
    for s in (-1, 1):
        for x, y, z in ((1.9, 1.0, 1.35), (2.3, 0.0, 0.3), (1.95, 0.9, -1.0)):
            fg.lathe([(0, -0.2), (0.32, 0), (0, 0.25)], (s * x * 1.06, y, z), "white", 8, rot=(0, s * 90, 0))
    return [p, g, leg, arm, e, eg, q, h, f, fg]


MAKERS.update({
    "moonbase": (moon_dome, moon_gate, moon_lamp, moon_homes, moon_works, moon_cores, gravity_engine),
    "moonwild": (moon_ground, fallen_ship, slinger),
    "moonfleet": (moon_rover, moon_hopper, moon_tether, moon_small, moon_tanks),
    "moonkin": (moon_forms, moon_young),
})
DENSITY.update({
    "MoonDomeFrame": 0.09, "MoonDomeSill": 0.3, "MoonDomeCrown": 0.2, "MoonGate": 0.28, "MoonLamp": 0.8, "MoonHome": 0.55, "MoonGarden": 0.45, "SpireFoot": 0.5, "SpireDrum": 0.36,
    "SpireCap": 0.5, "MoonRocket": 0.4, "MoonTanks": 0.4, "MoonShed": 0.34, "GardenCore": 0.17, "RocketCore": 0.18, "GravityEngine": 0.24,
    "MoonBoulder": 0.8, "MoonSlab": 0.7, "MoonPillar": 0.45, "MoonCrystal": 0.55, "MoonCrystalSmall": 1.0, "OldLander": 0.75, "OldProbe": 0.9, "FallenShip": 0.24, "AlienPillar": 0.7, "Slinger": 0.42,
    "MoonRover": 1.1, "MoonWheel": 1.0, "Hopper": 0.85, "TetherShip": 0.85, "MoonDrone": 1.1, "MoonBomber": 0.42, "MoonTankBody": 0.75,
    "PerigonFormA": 0.42, "PerigonFormB": 0.5, "PerigonFormC": 0.42, "Greyling": 1.2, "GreylingLeg": 1.2, "GreylingArm": 1.2, "GreylingElder": 1.0, "Gloamling": 1.1, "GloamlingElder": 0.9,
})


def moon_places(places):
    """Where each of them stands to have its picture taken."""
    places.update({
        "MoonDomeFrame": (0, -420, 0, 0.5, 0), "MoonDomeSill": (0, 62, 6, 1, 0), "MoonDomeCrown": (0, -160, 160, 1, 0), "MoonGate": (-100, 0, 0, 1, 0), "MoonLamp": [(-50, 40, 0, 1, 0), (-150, 30, 0, 1, 90)],
        "MoonHome": [(0, 0, 0, 1, 0), (38, 6, 0, 1, 130)], "MoonGarden": (-24, 36, 0, 1, 0), "SpireFoot": (70, -20, 0, 1, 0), "SpireDrum": [(70, -20, 13, 1, 0), (70, -20, 53, 1, 40)], "SpireCap": (70, -20, 93, 1, 0),
        "MoonRocket": (-30, -30, 0, 1, 180), "MoonTanks": (28, 40, 0, 1, 180), "MoonShed": (110, 10, 0, 1, 30), "GardenCore": (-70, -120, 0, 1, 180), "RocketCore": (20, -130, 0, 1, 180), "GravityEngine": (120, -110, 0, 1, 180),
        "MoonBoulder": (-20, 30, 0, 1, 0), "MoonSlab": (4, 36, 0, 1, 0), "MoonPillar": (-46, 0, 0, 1, 0), "MoonCrystal": (30, 10, 0, 1, 0), "MoonCrystalSmall": [(12, 34, 0, 1, 0), (44, 30, 0, 1, 90)], "OldLander": (-10, 0, 0, 1, 20), "OldProbe": (22, 42, 0, 1, 30),
        "FallenShip": (0, -150, 0, 1, 0), "AlienPillar": [(-60, -60, 0, 1, 20), (60, -70, 0, 1, -30)], "Slinger": (120, -20, 0, 1, 30),
        "MoonRover": (0, 40, 0, 1, 35), "MoonWheel": [(s * 3.72 * math.cos(math.radians(35)) - y * math.sin(math.radians(35)), 40 + s * 3.72 * math.sin(math.radians(35)) + y * math.cos(math.radians(35)), 1.8, 1, 35) for s in (-1, 1) for y in (3.75, -3.6)],
        "Hopper": (-20, 14, 0, 1, 30), "TetherShip": (20, 10, 0, 1, -28), "MoonDrone": (-12, 40, 6, 1, 20), "MoonTankBody": (18, 40, 0, 1, -30), "MoonBomber": (0, -46, 26, 1, 25),
        "PerigonFormA": (-46, 0, 26, 1, 180), "PerigonFormB": (0, 0, 26, 1, 180), "PerigonFormC": (50, 0, 14, 1, 180),
        "Greyling": [(-8, 60, 0, 1, 0), (-22, 56, 0, 1.12, 0)], "GreylingElder": (-22, 56, 0, 1.12, 0), "Gloamling": [(8, 60, 8, 1, 0), (24, 56, 9, 1.12, 0)], "GloamlingElder": (24, 56, 9, 1.12, 0),
        "GreylingLeg": [(x + s * 0.6 * k, y, 3.4 * k, k, 0) for x, y, k in ((-8, 60, 1), (-22, 56, 1.12)) for s in (-1, 1)],
        "GreylingArm": [(x + s * 0.95 * k, y, 5.2 * k, k, 0) for x, y, k in ((-8, 60, 1), (-22, 56, 1.12)) for s in (-1, 1)],
    })


def moon_cores_two():
    """The other two cities' cores, 168 high as well."""
    # Deep Dig: a drill as big as a tower, half way into the moon, and what it found.
    p, g = pair("DrillCore")
    rng = random.Random(66)
    for i in range(16):
        a = i * math.tau / 16
        x, y, _ = polar(27 + rng.uniform(-2, 2), a)
        p.hull([(x + rng.uniform(-6, 6), y + rng.uniform(-6, 6), z) for z in (-2, 3, 5 + rng.uniform(0, 7)) for _ in range(5)], "regolith", 0.3)
    p.lathe([(24, 0), (22, 4), (12, 2), (0, 1)], (0, 0, 0), "void", 18, caps=False)
    for i in range(9):
        a = i * 2.4 + 0.4
        foot = polar(rng.uniform(16, 21), a, 2)
        shard(g, foot, (foot[0] * 1.2, foot[1] * 1.2, rng.uniform(16, 30)), rng.uniform(4, 6.5), "white", rng, 6)
    # The bit: a cone with a blade wound round it.
    p.lathe([(1, -2), (5, 12), (10, 36), (11.5, 48), (9, 52), (9, 58)], (0, 0, 0), "steel", 20)
    for start in (0, math.pi):
        rings = []
        for k in range(43):
            t = k / 42
            a, z = start + t * math.tau * 3, 2 + t * 46
            r = 3 + 8.6 * (z / 48) ** 0.85
            rings.append([(rr * math.cos(a), rr * math.sin(a), z + dz) for rr, dz in ((r - 1, -1.0), (r + 3.6, -0.3), (r + 3.6, 0.4), (r - 1, 1.2))])
        p.loft(rings, "mango", 0)
    # The motor above it, and the head with its lit windows.
    p.lathe([(9, 56), (15, 59), (16.5, 63), (16.5, 86), (15, 90), (11, 92)], (0, 0, 0), "graphite", 12, smooth=False)
    for z in (66, 73, 80):
        p.lathe([(16.6, z), (17.6, z + 0.6), (17.6, z + 2.4), (16.6, z + 3)], (0, 0, 0), "foil", 12, smooth=False, caps=False)
    p.lathe([(6.5, 90), (6.5, 132), (8.5, 134), (8.5, 139), (6, 141)], (0, 0, 0), "ceramic", 16)
    for z in (100, 110, 120):
        g.lathe([(6.6, z), (7, z + 0.4), (7, z + 2.2), (6.6, z + 2.6)], (0, 0, 0), "white", 16, caps=False)
    # Four lattice legs that lean together over it.
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        rail = lambda z, w: (((44 - 0.215 * z) * math.cos(a) - w * math.sin(a)) * 0.98, ((44 - 0.215 * z) * math.sin(a) + w * math.cos(a)) * 0.98, z)
        for w in (-3.4, 3.4):
            p.pipe([rail(0, w), rail(146, w * 0.5)], 1.3, "ceramic", 6)
        for k in range(9):
            z0, z1 = k * 16, (k + 1) * 16
            s = 1 if k % 2 else -1
            p.pipe([rail(z0, 3.4 * s * (1 - z0 / 292)), rail(z1, -3.4 * s * (1 - z1 / 292))], 0.6, "mango", 5)
        p.lathe([(6.4, 0), (6.4, 3), (4.4, 5), (0, 5)], rail(0, 0), "print", 10)
        for z, inner in ((74, 16), (96, 7)):
            x, y, _ = rail(z, 0)
            r = math.hypot(x, y)
            p.pipe([(x, y, z), (x * inner / r, y * inner / r, z)], 1.4, "graphite", 6)
    p.lathe([(11, 142), (15, 144), (15, 150), (12, 153), (0, 154)], (0, 0, 0), "graphite", 12, smooth=False)
    p.lathe([(15.1, 145.4), (15.8, 145.8), (15.8, 148.2), (15.1, 148.6)], (0, 0, 0), "mango", 12, smooth=False, caps=False)
    for i in range(12):
        a = (i + 0.5) * math.tau / 12
        if i % 3:
            g.box((0.4, 4.4, 2.0), polar(14.7, a, 151.0), "white", rot=(0, -30, math.degrees(a)), bevel=0)
    p.pipe([(0, 0, 153), (0, 0, 164)], 0.9, "graphite", 6, 0.4)
    g.lathe([(0, 162.5), (1.8, 165), (0, 168)], (0, 0, 0), "white", 10)

    # Echo Station: an ear turned to the stars.
    q, h = pair("DishCore")
    q.loft([[(s * x, y, z) for s, x, y in ((1, 30, -20), (1, 30, 20), (1, 20, 30), (-1, 20, 30), (-1, 30, 20), (-1, 30, -20), (-1, 20, -30), (1, 20, -30))] for z in (0, 8)], "print", 0.6)
    q.lathe([(24, 8), (24, 13), (20, 16), (13, 20), (10, 40), (9.4, 72), (13, 80), (13, 88), (0, 89)], (0, 0, 0), "ceramic", 16)
    for z in (30, 44, 58):
        q.lathe([(11.2 - z * 0.02, z), (11.9, z + 0.6), (11.9, z + 3.4), (11.1 - z * 0.02, z + 4)], (0, 0, 0), "mango" if z == 44 else "graphite", 16, caps=False)
    for i in range(12):
        a = i * math.tau / 12
        h.box((0.5, 3.0, 4.4), polar(24.0, a, 10.6), "white", rot=(0, 0, math.degrees(a)), bevel=0)
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        q.hull([(r * math.cos(a) - t * math.sin(a), r * math.sin(a) + t * math.cos(a), z) for t in (-1.6, 1.6) for r, z in ((25, 8), (9, 8), (9, 52), (11, 52), (26, 13))], "ceramic", 0.3)
    # A fork holds the bowl by its rim's axle.
    for s in (-1, 1):
        q.hull([(s * x, y, z) for x, y, z in ((8, -5, 84), (8, 5, 84), (14, -5, 82), (14, 5, 82), (24, -4, 112), (24, 4, 112), (29, -4, 110), (29, 4, 110))], "graphite", 0.5)
        q.lathe([(5.2, -3.4), (6, -2), (6, 2), (5.2, 3.4), (0, 3.6)], (s * 27, 0, 112), "foil", 14, rot=(0, 90, 0))
    R, m = 34, Matrix.Translation((0, 2, 116)) @ Matrix.Rotation(math.radians(-38), 4, "X")
    bowl = [(3, -11), (12, -9.6), (22, -5), (30, 1.6), (R, 7), (R + 1.4, 6.6), (31, 0), (23, -7), (12, -12), (3, -14), (0, -14)]
    q.lathe([(0, -11)] + bowl, (0, 0, 0), "ceramic", 32, caps=False).data.transform(m)
    q.lathe([(R + 0.6, 6), (R + 2, 6.4), (R + 2, 8), (R + 0.2, 8)], (0, 0, 0), "mango", 32, caps=False).data.transform(m)
    q.lathe([(6, -18), (11, -14), (13, -10.6)], (0, 0, 0), "graphite", 14).data.transform(m)
    for i in range(16):
        a = i * math.tau / 16
        q.pipe([m @ Vector(polar(12, a, -12.8)), m @ Vector(polar(23.4, a, -7.9)), m @ Vector(polar(31.6, a, -0.6))], 0.8, "graphite", 5)
    for r, z in ((13, -8.9), (23.4, -3.9)):
        h.lathe([(r, z), (r + 0.5, z + 0.7), (r + 1.0, z + 0.25)], (0, 0, 0), "white", 32, caps=False).data.transform(m)
    for i in range(3):
        a = i * math.tau / 3 + 0.5
        q.pipe([m @ Vector(polar(31, a, 3)), m @ Vector(polar(3, a, 34))], 1.0, "foil", 6)
    q.lathe([(0, 30), (4, 31), (4.6, 35), (3, 39), (0, 39.4)], (0, 0, 0), "graphite", 14).data.transform(m)
    h.lathe([(0, 23), (2.4, 27.4), (3.4, 30.8), (0, 31)], (0, 0, 0), "white", 14).data.transform(m)
    # Its small sisters round the foot.
    for x, y, r, turn in ((24, -24, 6.4, 30), (-24, -24, 6.4, -30), (-25, 23, 5, 200)):
        q.lathe([(2.4, 8), (1.4, 15)], (x, y, 0), "graphite", 8)
        dish(q, h, (x, y, 16), r, 40, turn)
    q.pipe([(0, -12, 88), (0, -13, 160)], 1.2, "graphite", 6, 0.4)
    h.lathe([(0, 158.6), (1.6, 161.4), (0, 164.4)], (0, -13, 0), "white", 10)
    return [p, g, q, h]


MAKERS["moonbase"] = (moon_dome, moon_gate, moon_lamp, moon_homes, moon_works)
MAKERS["mooncity"] = (moon_cores, moon_cores_two, gravity_engine)
DENSITY.update({"DrillCore": 0.18, "DishCore": 0.18})
_places = moon_places


def moon_places(places):
    _places(places)
    places.update({"DrillCore": (-150, -130, 0, 1, 180), "DishCore": (100, -130, 0, 1, 180), "GravityEngine": (190, -110, 0, 1, 180)})


# ---- in the streets --------------------------------------------------------------
# Every one of these takes the place of something in the cities on Earth, so it is as
# long and as wide as that, to the stud. Each is one mesh, wheels and all.
STREET_SIZES = {"MoonBuggy": (6.955, 10.399), "MoonCab": (5.786, 8.57), "MoonHauler": (6.784, 11.974), "MoonTruck": (7.4, 12.6),
                "MoonBus": (9.0, 31.424), "MoonCargo": (8.0, 20.12), "MoonFactory": (74.0, 34.0)}


def fitted(p, high=None):
    """Moves and stretches all of it, by a hair, to exactly the size it has to be."""
    points = [v.co for ob in p.parts for v in ob.data.vertices]
    lo = Vector([min(q[i] for q in points) for i in range(3)])
    hi = Vector([max(q[i] for q in points) for i in range(3)])
    wide, long = STREET_SIZES[p.name]
    by = Vector((wide / (hi.x - lo.x), long / (hi.y - lo.y), high / (hi.z - lo.z) if high else 1))
    assert max(abs(k - 1) for k in by) < 0.05, f"{p.name} would be stretched by {tuple(by)}"
    m = Matrix.Diagonal((*by, 1)) @ Matrix.Translation((-(lo.x + hi.x) / 2, -(lo.y + hi.y) / 2, -lo.z))
    for ob in p.parts:
        ob.data.transform(m)
    return m


def woven_wheel(p, x, y, r, w, cleats=6, hub="ceramic", z=None):
    """Closed, so that it takes a third of what the rover's do. The weave of the tread is in the paint."""
    side = 1 if x > 0 else -1
    at, rot, z = (x, y, r if z is None else z), (0, 90 * side, 0), r if z is None else z
    sides = 12
    tread = p.lathe([(r * 0.86, -w * 0.5), (r, -w * 0.3), (r, w * 0.3), (r * 0.86, w * 0.5)], at, "wire", sides, rot=rot, caps=False)
    # Where on the tread each corner is, counted in stitches, for the pattern.
    me, stitches = tread.data, max(8, round(math.tau * r / 0.75))
    around = me.attributes.new("around", "FLOAT_VECTOR", "CORNER")
    for face in me.polygons:
        middle = math.atan2(face.center.z - z, face.center.y - y)
        for i in face.loop_indices:
            q = me.vertices[me.loops[i].vertex_index].co
            turn = (math.atan2(q.z - z, q.y - y) - middle + math.pi) % math.tau - math.pi
            around.data[i].vector = ((q.x - x) * stitches / (math.tau * r), (middle + turn) * stitches / math.tau, 0)
    p.lathe([(r * 0.86, w * 0.5), (r * 0.74, w * 0.46), (r * 0.66, w * 0.12), (0, w * 0.12)], at, "graphite", sides, rot=rot, caps=False)
    p.lathe([(0, -w * 0.4), (r * 0.86, -w * 0.5)], at, "graphite", sides, rot=rot, caps=False)
    p.lathe([(r * 0.36, w * 0.18), (r * 0.3, w * 0.5), (0, w * 0.56)], at, hub, 8, rot=rot, caps=False)
    for i in range(5):
        a = i * math.tau / 5
        p.box((w * 0.16, r * 0.5, r * 0.2), (x + side * w * 0.26, y + r * 0.47 * math.cos(a), z + r * 0.47 * math.sin(a)), "mango", rot=(math.degrees(a), 0, 0), bevel=0)
    for i in range(cleats):
        a = i * math.tau / cleats + 0.3
        p.box((w * 0.7, r * 0.2, r * 0.12), (x, y + r * 0.985 * math.cos(a), z + r * 0.985 * math.sin(a)), "graphite", rot=(math.degrees(a) - 90, 0, 0), bevel=0)


def mudguard(p, x0, x1, y, z, r, a0=18, a1=162, mat="livery", steps=5, thick=0.16):
    rings = []
    for k in range(steps + 1):
        a = math.radians(a0 + (a1 - a0) * k / steps)
        rings.append([(x, y + q * math.cos(a), z + q * math.sin(a)) for x, q in ((x0, r), (x1, r), (x1, r - thick), (x0, r - thick))])
    p.loft(rings, mat)


def lamp_eye(p, at, r, lens="lampwhite", tilt=-90, rim="graphite", sides=10):
    """A round lamp that looks forward, or back where `tilt` is 90."""
    p.lathe([(r * 0.7, -r * 0.7), (r * 1.1, -r * 0.2), (r * 1.1, r * 0.35), (r * 0.86, r * 0.35)], at, rim, sides, rot=(tilt, 0, 0))
    p.lathe([(r * 0.86, r * 0.3), (0, r * 0.62)], at, lens, sides, rot=(tilt, 0, 0), caps=False)


def glazing_bars(p, profile, place, x0, thick, belt=True):
    """Two bars over a ball of glass, a little to either side of its middle, and a belt round it.
    `profile` is what the ball was turned from: how far out it is and how far ahead."""
    rows = [(r, y) for r, y in profile if r > x0]
    first, second = next((a, b) for a, b in zip(profile, profile[1:]) if a[0] <= x0 < b[0])
    k = (x0 - first[0]) / (second[0] - first[0])
    start = (x0, first[1] + (second[1] - first[1]) * k)
    for s in (-1, 1):
        p.pipe([place @ Vector((s * x0, y * 1.01, 1.01 * math.sqrt(max(0, r * r - x0 * x0)))) for r, y in [start] + rows], thick, "ceramic", 5)
    if belt:
        side = [(r, y) for r, y in profile if r > 0.05]
        p.pipe([place @ Vector((x * 1.01, y * 1.01, 0)) for x, y in [(-r, y) for r, y in reversed(side)] + [profile[0]] + side], thick, "ceramic", 5)


def little_dish(p, at, r, tilt, turn):
    rot = (tilt, 0, turn)
    p.lathe([(0, 0), (0.6 * r, 0.12 * r), (r, 0.42 * r), (0.96 * r, 0.32 * r), (0.5 * r, -0.04 * r), (0, -0.14 * r)], at, "ceramic", 12, rot=rot)
    m = Matrix.Translation(at) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
    p.pipe([m @ Vector((0, 0, 0)), m @ Vector((0, 0, 0.6 * r))], 0.06 * r, "graphite", 4)
    p.lathe([(0, 0.5 * r), (0.13 * r, 0.62 * r), (0, 0.76 * r)], at, "lampblue", 6, rot=rot)


def bottle(p, a, b, r, mat, sides=10, band=None):
    """A tank with round ends that lies from one point to the other."""
    a, b = Vector(a), Vector(b)
    long, way = (b - a).length, (b - a).normalized()
    rot = [math.degrees(q) for q in way.to_track_quat("Z", "Y").to_euler()]
    p.lathe([(0, 0), (r * 0.7, r * 0.14), (r, r * 0.55), (r, long - r * 0.55), (r * 0.7, long - r * 0.14), (0, long)], a, mat, sides, rot=rot)
    if band:
        for k in (0.25, 0.75):
            p.lathe([(r, long * k - 0.16), (r * 1.07, long * k - 0.12), (r * 1.07, long * k + 0.12), (r, long * k + 0.16)], a, band, sides, rot=rot, caps=False)


def eight(y, w, low, high, under=0.5, over=0.5):
    """A slice across a body: a box with its four long corners cut off."""
    return [(-w + under, y, low), (w - under, y, low), (w, y, low + under), (w, y, high - over), (w - over, y, high), (-w + over, y, high), (-w, y, high - over), (-w, y, low + under)]


def moon_buggy():
    """The hatchback's place: a tub with four wheels at its corners, two seats and nothing over them but a bar."""
    p = Prop("MoonBuggy")
    p.loft([eight(-4.5, 1.35, 1.6, 2.5, 0.3, 0.3), eight(-3.6, 1.7, 1.25, 2.75), eight(-1.6, 1.8, 1.1, 2.5), eight(1.5, 1.8, 1.1, 2.5), eight(2.0, 1.75, 1.1, 2.9), eight(3.9, 1.45, 1.35, 2.75), eight(4.7, 1.2, 1.7, 2.35, 0.25, 0.25)], "livery", 0.1)
    p.box((2.5, 3.9, 0.1), (0, -0.3, 2.52), "graphite", bevel=0)
    # A box of foil where another car has its engine, and one long lamp.
    p.box((2.0, 1.7, 0.9), (0, 2.95, 3.05), "foil", rot=(-6, 0, 0), bevel=0.2)
    p.box((2.7, 0.5, 0.75), (0, 4.45, 2.85), "graphite", bevel=0.14)
    for s in (-1, 1):
        for y in (3.3, -3.25):
            woven_wheel(p, s * 2.72, y, 1.55, 1.5)
            mudguard(p, s * 1.7, s * 3.45, y, 1.55, 1.98)
        p.box((1.35, 1.5, 0.5), (s * 0.85, -0.3, 2.85), "ceramic", bevel=0.14)
        p.box((1.35, 0.45, 1.9), (s * 0.85, -1.35, 3.7), "ceramic", rot=(-12, 0, 0), bevel=0.14)
        p.box((0.95, 0.2, 1.3), (s * 0.85, -1.12, 3.75), "mango", rot=(-12, 0, 0), bevel=0)
        p.box((0.95, 1.1, 0.14), (s * 0.85, -0.25, 3.12), "mango", bevel=0)
        # A bar to roll on, with lamps, and one to hold on to.
        p.pipe([(s * 1.72, -1.9, 2.4), (s * 1.66, -2.0, 4.9), (s * 1.1, -2.0, 5.5), (0, -2.0, 5.6)], 0.17, "ceramic", 6)
        p.pipe([(s * 1.64, -2.1, 4.8), (s * 1.2, -4.1, 2.6)], 0.13, "graphite", 5)
        p.pipe([(s * 1.86, 1.7, 3.0), (s * 1.95, 0.9, 3.35), (s * 1.95, -1.1, 3.35), (s * 1.8, -1.9, 3.0)], 0.12, "graphite", 5)
        lamp_eye(p, (s * 0.62, -1.9, 5.85), 0.34)
        p.box((1.0, 0.12, 0.4), (s * 0.66, 4.72, 2.87), "lampwhite", bevel=0)
        p.box((0.75, 0.16, 0.28), (s * 0.85, -4.5, 2.15), "lampred", bevel=0)
        bottle(p, (s * 0.68, -3.0, 2.6), (s * 0.68, -3.0, 4.5), 0.56, "foil", 9)
    p.pipe([(0, 1.7, 2.6), (0, 1.35, 3.6)], 0.16, "graphite", 6)
    p.box((1.9, 0.24, 0.95), (0, 1.3, 3.9), "graphite", rot=(-28, 0, 0), bevel=0.08)
    p.box((1.5, 0.1, 0.6), (0, 1.17, 3.92), "lampblue", rot=(-28, 0, 0), bevel=0)
    p.pipe([(-0.85, 1.5, 2.6), (-0.85, 0.75, 3.35)], 0.1, "ceramic", 5)
    p.box((0.7, 0.16, 0.16), (-0.85, 0.72, 3.4), "mango", bevel=0)
    p.pipe([(-1.9, 4.3, 1.5), (-1.2, 5.1, 1.55), (1.2, 5.1, 1.55), (1.9, 4.3, 1.5)], 0.17, "graphite", 6)
    p.pipe([(1.05, -4.0, 2.6), (1.05, -4.0, 4.6)], 0.11, "graphite", 5)
    little_dish(p, (1.05, -4.0, 4.6), 1.05, 44, 20)
    p.pipe([(-1.15, -4.2, 2.5), (-1.2, -4.4, 6.2)], 0.06, "graphite", 4)
    p.box((0.06, 1.0, 0.62), (-1.2, -3.88, 5.85), "mango", bevel=0)
    fitted(p)
    return [p]


def moon_cab():
    """The taxi's: a helmet on wheels. Gold glass in front, a white shell behind, foil round its feet."""
    p = Prop("MoonCab")
    oval = Matrix.Diagonal((1, 1.5, 1, 1))
    p.lathe([(1.9, 0.75), (2.35, 0.95), (2.5, 1.9)], (0, 0, 0), "foil", 16, smooth=False).data.transform(oval)
    p.lathe([(2.5, 1.85), (2.66, 1.95), (2.66, 2.5), (2.3, 3.0)], (0, 0, 0), "livery", 16).data.transform(oval)
    # From the middle of the glass to the back of the shell, round an axis that points ahead.
    egg = lambda a0, a1, n, k: [(k * math.sin(math.radians(a)), k * math.cos(math.radians(a))) for a in (a0 + (a1 - a0) * i / n for i in range(n + 1))]
    place = Matrix.Translation((0, -0.15, 2.75)) @ Matrix.Diagonal((2.36, 3.3, 2.5, 1))
    for profile, mat, caps in ((egg(0, 84, 4, 1.0), "helmet", False), (egg(80, 180, 5, 1.045), "livery", False), ([(0.99, 0.2), (1.075, 0.17), (1.075, 0.06), (1.0, 0.03)], "mango", False)):
        p.lathe([(max(0, r), z) for r, z in profile], (0, 0, 0), mat, 16, rot=(-90, 0, 0), caps=caps).data.transform(place)
    # The frame of the glass.
    glazing_bars(p, egg(0, 84, 4, 1.0), place, 0.4, 0.1, False)
    for s in (-1, 1):
        for y in (2.55, -2.5):
            woven_wheel(p, s * 2.3, y, 1.15, 1.12, 0)
            mudguard(p, s * 1.5, s * 2.86, y, 1.15, 1.45)
        # A round door with its own small window.
        p.lathe([(1.02, -0.2), (1.02, 0.1), (0.8, 0.16)], (s * 2.3, -1.15, 3.1), "ceramic", 12, rot=(0, s * 78, 0))
        p.lathe([(0.78, 0.1), (0, 0.24)], (s * 2.3, -1.15, 3.1), "helmet", 12, rot=(0, s * 78, 0), caps=False)
        lamp_eye(p, (s * 1.12, 3.72, 2.15), 0.42)
        p.box((0.7, 0.16, 0.26), (s * 1.25, -3.65, 2.25), "lampred", rot=(0, 0, s * 18), bevel=0)
        bottle(p, (s * 0.1, -3.55, 3.05), (s * 1.5, -3.35, 3.05), 0.42, "foil", 8)
    p.box((1.7, 0.8, 0.9), (0, -3.6, 2.1), "graphite", bevel=0.14)
    p.pipe([(-1.5, 3.55, 1.3), (-0.9, 4.15, 1.35), (0.9, 4.15, 1.35), (1.5, 3.55, 1.3)], 0.15, "graphite", 6)
    # For hire.
    p.box((1.5, 0.8, 0.25), (0, -0.75, 5.32), "graphite", bevel=0.06)
    p.hull([(s * x, -0.75 + y, z) for s in (-1, 1) for x, y, z in ((0.65, 0.3, 5.4), (0.65, -0.3, 5.4), (0.5, 0.2, 5.8), (0.5, -0.2, 5.8))], "lampamber")
    p.pipe([(1.0, -2.1, 4.7), (1.15, -2.5, 6.0)], 0.05, "graphite", 4)
    fitted(p)
    return [p]


def moon_hauler():
    """The pickup's: a cab like a diver's helmet, and a flat bed with three canisters strapped down on it."""
    p = Prop("MoonHauler")
    p.box((2.3, 11.2, 0.7), (0, -0.1, 1.75), "graphite", bevel=0.1)
    # The cab is a helmet: a shell, a collar and a ball of glass.
    place = Matrix.Translation((0, 3.75, 4.05)) @ Matrix.Diagonal((2.5, 2.1, 2.42, 1))
    glass = [(math.sin(a), math.cos(a)) for a in (math.radians(d) for d in (0, 24, 48, 70, 90))]
    for profile, mat in ((glass, "helmet"), ([(1.0, 0.05), (1.03, -0.3), (1.0, -0.72), (0.84, -0.9), (0, -0.9)], "livery"), ([(0.98, 0.2), (1.08, 0.16), (1.08, -0.04), (1.0, -0.08)], "mango")):
        p.lathe(profile, (0, 0, 0), mat, 16, rot=(-90, 0, 0), caps=False).data.transform(place)
    glazing_bars(p, glass, place, 0.36, 0.1)
    p.box((3.6, 3.4, 0.8), (0, 3.9, 1.95), "foil", bevel=0.2)
    for s in (-1, 1):
        for profile, mat in (([(0.72, -0.2), (0.72, 0.1), (0.54, 0.14)], "ceramic"), ([(0.56, 0.08), (0, 0.16)], "helmet")):
            p.lathe(profile, (s * 2.5, 2.75, 4.3), mat, 10, rot=(0, s * 90, 0), caps=False)
        for y in (4.05, -1.75, -4.5):
            woven_wheel(p, s * 2.7, y, 1.38, 1.3, 0)
        mudguard(p, s * 1.9, s * 3.35, 4.05, 1.38, 1.72)
        p.box((1.1, 0.5, 0.7), (s * 1.3, 5.75, 1.95), "graphite", bevel=0.12)
        p.box((0.85, 0.12, 0.42), (s * 1.3, 6.03, 1.97), "lampwhite", bevel=0)
        p.box((0.9, 0.16, 0.3), (s * 2.3, -5.92, 2.5), "lampred", bevel=0)
        p.box((0.24, 7.7, 0.55), (s * 3.2, -2.1, 3.0), "ceramic", bevel=0.06)
        bottle(p, (s * 1.16, -5.5, 4.2), (s * 1.16, 1.2, 4.2), 1.14, "foil" if s < 0 else "ceramic", 12)
    p.box((6.3, 7.8, 0.3), (0, -2.1, 2.9), "graphite", bevel=0.05)
    p.box((6.5, 0.3, 0.7), (0, -5.95, 2.9), "hazard", bevel=0.05)
    p.box((5.2, 0.3, 2.6), (0, 1.6, 4.1), "ceramic", bevel=0.12)
    p.box((4.0, 0.36, 0.5), (0, 1.55, 4.9), "mango", bevel=0)
    bottle(p, (0, -5.1, 6.15), (0, 0.9, 6.15), 1.1, "foil", 12)
    for y in (-4.1, -0.5):
        rings = [[(x * k, y + dy, 2.95 + (z - 2.95) * q) for dy, k, q in ((-0.28, 1.0, 1.0), (0.28, 1.0, 1.0), (0.28, 0.95, 0.96), (-0.28, 0.95, 0.96))] for x, z in ((-2.75, 2.95), (-2.42, 4.6), (-1.05, 7.0), (0, 7.36), (1.05, 7.0), (2.42, 4.6), (2.75, 2.95))]
        p.loft(rings, "mango")
        for s in (-1, 1):
            p.box((0.3, 0.8, 0.5), (s * 2.72, y, 3.25), "graphite", bevel=0)
    p.lathe([(0.5, 6.2), (0.5, 6.5), (0.32, 6.6), (0.28, 6.95), (0, 7.1)], (0, 2.9, 0), "lampamber", 8)
    fitted(p)
    return [p]


def moon_truck():
    """The red truck's: a scoop on four great wheels, heaped with moon dust, with a cab under its lip."""
    p = Prop("MoonTruck")
    rng = random.Random(14)
    p.box((2.6, 11.4, 0.9), (0, -0.3, 2.3), "graphite", bevel=0.12)
    p.box((5.4, 1.0, 1.0), (0, 3.6, 1.95), "graphite", bevel=0)
    p.box((5.4, 1.0, 1.0), (0, -3.3, 1.95), "graphite", bevel=0)
    for s in (-1, 1):
        for y in (3.6, -3.3):
            woven_wheel(p, s * 2.85, y, 1.9, 1.65, 7)
        mudguard(p, s * 1.9, s * 3.65, 3.6, 1.9, 2.3, 10, 150)
    # The cab: eight-sided, like the cabins they came down in.
    turn = math.pi / 8
    for profile, mat in (([(1.6, 2.5), (2.2, 2.9), (2.2, 3.9), (2.1, 4.1)], "foil"), ([(2.2, 4.0), (1.75, 5.95)], "helmet"), ([(1.8, 5.8), (2.05, 5.95), (2.0, 6.2), (1.4, 6.8), (0, 6.9)], "livery"), ([(2.2, 3.8), (2.36, 3.9), (2.36, 4.2), (2.15, 4.3)], "ceramic")):
        p.lathe(profile, (0, 4.2, 0), mat, 8, smooth=False, turn=turn, caps=False)
    for k in range(8):
        a = turn + k * math.pi / 4
        if math.sin(a) > -0.5:
            p.pipe([(r * math.cos(a), 4.2 + r * math.sin(a), z) for r, z in ((2.22, 4.1), (1.78, 5.95))], 0.13, "ceramic", 5)
    p.box((3.8, 0.6, 0.8), (0, 6.0, 3.0), "graphite", bevel=0.14)
    for s in (-1, 1):
        p.box((1.3, 0.12, 0.5), (s * 1.0, 6.33, 3.02), "lampwhite", bevel=0)
        p.box((0.8, 0.2, 0.3), (s * 1.6, -5.95, 2.5), "lampred", bevel=0)
        p.pipe([(s * 1.6, 1.6, 2.6), (s * 1.75, -0.6, 3.7)], 0.24, "foil", 6)
    p.pipe([(-1.9, 5.9, 2.2), (-1.2, 6.35, 2.2), (1.2, 6.35, 2.2), (1.9, 5.9, 2.2)], 0.2, "graphite", 6)
    # The scoop: narrow below, wide above, with a lip over the cab and a spout behind.
    side = [(-5.4, 3.3, 2.2), (1.7, 3.3, 2.2), (2.3, 6.9, 3.35), (-5.9, 6.5, 3.35), (-6.2, 5.0, 2.9)]
    p.hull([(s * x, y, z) for s in (-1, 1) for y, z, x in side], "livery", 0.14)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((3.3, 2.1, 6.5), (3.3, 2.1, 7.0), (2.7, 5.5, 7.35), (2.7, 5.5, 7.05))], "livery", 0.08)
    p.box((5.5, 0.4, 0.5), (0, 5.5, 7.2), "hazard", bevel=0.05)
    for s in (-1, 1):
        p.pipe([(s * 3.4, 2.3, 7.0), (s * 3.4, -5.95, 6.6)], 0.26, "ceramic", 6)
        for k in range(4):
            y = 1.2 - k * 1.95
            p.hull([(s * x, y + dy, z) for dy in (-0.22, 0.22) for x, z in ((2.2, 3.3), (2.5, 3.2), (3.62, 6.6), (3.2, 6.6))], "graphite", 0)
        p.box((0.12, 1.3, 0.7), (s * 2.98, 0.22, 5.1), "mango", rot=(0, s * 18, 0), bevel=0)
    p.box((6.2, 0.4, 0.45), (0, -5.95, 6.6), "ceramic", bevel=0.05)
    heap = [(3.0 * u, -1.9 + 3.7 * v, 6.5) for u, v in ((1, 0.8), (1, -0.8), (-1, 0.8), (-1, -0.8), (0.6, 1.05), (-0.6, 1.05), (0.6, -1.05), (-0.6, -1.05))]
    for i in range(22):
        a, q = i * 2.39996, math.sqrt((i + 0.5) / 22)
        heap.append((2.75 * q * math.cos(a), -1.9 + 3.5 * q * math.sin(a), 6.7 + 1.75 * (1 - q * q) + rng.uniform(-0.18, 0.18)))
    p.hull(heap, "regolith", 0)
    for x, y, z, size in ((1.1, -0.4, 8.0, 0.75), (-1.3, -2.9, 7.75, 0.85), (0.3, -3.9, 7.4, 0.6)):
        p.hull([(x + size * rng.uniform(0.7, 1.05) * a, y + size * rng.uniform(0.7, 1.05) * b, z + size * rng.uniform(0.7, 1) * c) for a in (-1, 0.4) for b in (-0.8, 0.9) for c in (-0.8, 0.8)], "regolith", 0)
    p.lathe([(0.32, 7.3), (0.32, 7.75), (0, 7.95)], (2.1, 5.1, 0), "lampamber", 8)
    fitted(p)
    return [p]


def moon_bus():
    """The bus's: three rooms in a row on six wheels, so that nobody has to put a helmet on."""
    p = Prop("MoonBus")
    p.box((5.2, 27, 1.0), (0, -0.8, 1.9), "graphite", bevel=0)
    p.loft([eight(-14.7, 3.2, 2.7, 6.7, 0.9, 1.0), eight(-14.0, 4.02, 2.1, 7.35, 1.0, 1.3), eight(9.6, 4.02, 2.1, 7.35, 1.0, 1.3)], "livery", 0.1)
    p.loft([eight(-13.6, 3.6, 1.7, 3.0, 0.7, 0.2), eight(9.4, 3.6, 1.7, 3.0, 0.7, 0.2)], "foil")
    # The nose: a great ball of glass over a chin.
    place = Matrix.Translation((0, 9.7, 4.75)) @ Matrix.Diagonal((3.95, 5.3, 2.6, 1))
    bulge = lambda d: (math.sin(math.radians(d)) ** 0.75, math.cos(math.radians(d)) ** 0.85)
    glass = [bulge(d) for d in (0, 16, 38, 62, 90)]
    p.lathe(glass, (0, 0, 0), "helmet", 16, rot=(-90, 0, 0), caps=False).data.transform(place)
    glazing_bars(p, glass, place, 0.4, 0.17)
    p.loft([eight(9.5, 4.02, 2.0, 3.9, 0.9, 0.2), eight(12.6, 3.75, 2.0, 3.8, 0.9, 0.3), eight(15.1, 2.5, 2.3, 3.5, 0.6, 0.4)], "livery", 0.1)
    for s in (-1, 1):
        p.box((1.5, 0.4, 0.8), (s * 1.6, 15.1, 2.95), "graphite", bevel=0.14)
        p.box((1.2, 0.12, 0.5), (s * 1.6, 15.32, 2.97), "lampwhite", bevel=0)
        p.box((0.9, 0.2, 0.4), (s * 2.3, -14.65, 3.5), "lampred", bevel=0)
    p.pipe([(-2.6, 13.6, 2.1), (-2.0, 15.2, 2.1), (2.0, 15.2, 2.1), (2.6, 13.6, 2.1)], 0.24, "graphite", 6)
    # Where one room is joined to the next.
    for y in (9.6, 1.7, -6.2):
        p.loft([eight(y + d, 4.16, 1.96, 7.5, 1.05, 1.36) for d in (-0.42, 0.42)], "graphite", 0)
        p.loft([eight(y + d, 4.26, 1.9, 7.6, 1.08, 1.4) for d in (-0.14, 0.14)], "ceramic", 0)
    # Eight round-cornered windows to a side, but for the doors.
    for s in (-1, 1):
        spots = [-12.6, -10.2, -7.9, -4.3, -1.95, 0.3 if s < 0 else None, 3.7, 6.0, None]
        for y in spots:
            if y is None:
                continue
            wide = Matrix.Translation((0, y, 4.95)) @ Matrix.Diagonal((1, 1.02, 1.0, 1))
            for profile, mat in (([(1.12, 0), (1.12, 0.15), (0.9, 0.2)], "graphite"), ([(0.94, 0.13), (0, 0.13)], "helmet")):
                p.lathe(profile, (0, 0, 0), mat, 8, rot=(0, 90 * s, 0), smooth=False, turn=math.pi / 8, caps=False).data.transform(Matrix.Translation((s * 4.0, 0, 0)) @ wide)
        for y0, y1 in ((-13.4, -6.8), (-5.5, 1.1), (2.4, 8.9)):
            p.box((0.14, y1 - y0, 0.42), (s * 4.04, (y0 + y1) / 2, 3.45), "mango", bevel=0)
        for y in (10.3, -1.0, -11.0):
            woven_wheel(p, s * 3.72, y, 1.72, 1.5, 0)
            mudguard(p, s * 3.0, s * 4.5, y, 1.72, 2.12, 8, 172)
    for s, y in ((1, 0.55), (-1, 8.1), (1, 8.1)):
        p.box((0.2, 1.7, 3.5), (s * 4.02, y, 4.55), "ceramic", bevel=0.06)
        p.box((0.24, 1.2, 2.9), (s * 4.06, y, 4.5), "graphite", bevel=0)
        p.box((0.28, 0.7, 0.3), (s * 4.08, y, 5.5), "lampblue", bevel=0)
    # On the roof: panels, air and a hatch.
    for y in (-10.2, 5.6):
        p.box((5.0, 5.4, 0.18), (0, y, 7.72), "solar", bevel=0)
        p.box((5.4, 5.8, 0.16), (0, y, 7.58), "foil", bevel=0)
    for s in (-1, 1):
        bottle(p, (s * 1.0, -5.2, 7.75), (s * 1.0, 0.8, 7.75), 0.55, "foil", 8)
    p.box((3.6, 0.5, 0.7), (0, -2.2, 7.7), "graphite", bevel=0)
    p.lathe([(0.35, 7.4), (0.35, 8.0), (0, 8.25)], (0, 9.6, 0), "lampamber", 8)
    # A door at the back that fits any other bus, or any house.
    for profile, mat in (([(2.0, 0), (2.0, 0.7), (1.6, 0.95), (1.6, 0.6)], "ceramic"), ([(1.62, 0.62), (0, 0.62)], "graphite"), ([(0.5, 0.6), (0.4, 0.85), (0, 0.9)], "mango")):
        p.lathe(profile, (0, -14.6, 4.7), mat, 14, rot=(90, 0, 0), caps=False)
    fitted(p)
    return [p]


def moon_cargo():
    """The container's: a pressed drum in a cage, flat above and below so that they stack."""
    p = Prop("MoonCargo")
    p.loft([eight(y, w, 4.03 - h, 4.03 + h, c, c) for y, w, h, c in ((-9.6, 3.0, 3.0, 1.3), (-8.9, 3.65, 3.65, 1.7), (8.9, 3.65, 3.65, 1.7), (9.6, 3.0, 3.0, 1.3))], "livery")
    for y, thick, mat in ((-9.2, 0.45, "ceramic"), (-3.1, 0.34, "graphite"), (3.1, 0.34, "graphite"), (9.2, 0.45, "ceramic")):
        p.loft([eight(y + d, 4.0, 0, 8.06, 1.25, 1.25) for d in (-thick, thick)], mat)
    for s in (-1, 1):
        for z in (0.2, 7.86):
            p.box((0.8, 19.0, 0.4), (s * 2.3, 0, z), "graphite", bevel=0)
        for y in (-6.1, 0, 6.1):
            p.box((0.2, 3.6, 0.55), (s * 3.66, y, 4.03), "foil", bevel=0)
        p.box((0.24, 1.5, 1.1), (s * 3.68, 7.0, 5.0), "hazard", bevel=0)
        p.box((0.3, 0.5, 0.3), (s * 3.7, 5.6, 5.0), "lampblue", bevel=0)
        # A lid to turn at either end.
        rot = (-90 * s, 0, 0)
        p.lathe([(2.5, 0), (2.3, 0.3), (0.9, 0.52), (0, 0.52)], (0, s * 9.5, 4.03), "foil", 14, rot=rot, caps=False)
        p.lathe([(1.0, 0.4), (1.15, 0.56), (0.85, 0.56)], (0, s * 9.5, 4.03), "mango", 10, rot=rot)
        for a in (0.3, 2.4, 4.5):
            p.box((0.5, 0.3, 1.2), (2.35 * math.cos(a), s * 9.62, 4.03 + 2.35 * math.sin(a)), "graphite", rot=(0, 90 - math.degrees(a), 0), bevel=0)
    fitted(p, 8.06)
    return [p]


def hall(wide, tall, steps=12, k=1.0):
    """The outline of a hangar, from one foot over the top to the other."""
    return [(k * wide * math.cos(a), max(0, k * tall * math.sin(a) ** 0.72)) for a in (math.pi * i / steps for i in range(steps + 1))]


def archway(p, y0, y1, outer, inner, mat, bevel=0.0):
    """A thick arch, standing across Y."""
    rings = [[(x, y, z) for x, z in (o, i) for y in (y0, y1)] for o, i in zip(outer, inner)]
    return p.loft([[a, b, d, c] for a, b, c, d in rings], mat, bevel)


def robot_arm(p, g, x, y, reach, turn):
    """Bolted to the floor: a shoulder, an elbow and something bright in its fingers."""
    m = Matrix.Translation((x, y, 1.2)) @ Matrix.Rotation(math.radians(turn), 4, "Z")
    at = lambda *q: tuple(m @ Vector(q))
    p.lathe([(2.0, 0), (2.0, 0.9), (1.4, 1.5), (1.3, 2.6)], at(0, 0, 0), "graphite", 9)
    shoulder, elbow, wrist, tip = at(0, 0, 3.4), at(0, -1.6, 9.2), at(0, reach * 0.72, 9.8), at(0, reach, 6.9)
    for spot, r in ((shoulder, 1.35), (elbow, 1.15), (wrist, 0.8)):
        p.lathe([(r, -r), (r, r)], spot, "mango", 9, rot=(0, 90, turn))
    p.pipe([shoulder, elbow], 0.85, "ceramic", 6, 0.8)
    p.pipe([elbow, wrist], 0.68, "ceramic", 6, 0.75)
    p.pipe([wrist, tip], 0.42, "graphite", 6, 0.7)
    g.lathe([(0, -0.7), (0.5, 0), (0, 0.7)], tip, "white", 6)


def moon_factory():
    """The works behind the yard, where the warehouse is on Earth: 74 wide, 34 deep and 32 high.
    A hall with its door rolled up and a cab half made inside, between two sheds."""
    p, g = pair("MoonFactory")
    rng = random.Random(23)
    p.box((74, 34, 1.2), (0, 0, 0.6), "print", bevel=0)
    wide, tall = 22.5, 27.0
    # The hall: moon dust outside, dark inside, with white ribs over it.
    outer, inner = hall(wide, tall), hall(wide - 1.6, tall - 1.6)
    rows = [[(x + (rng.uniform(-0.4, 0.4) if 0 < i < 12 else 0), y, z + (rng.uniform(-0.4, 0.4) if 0 < i < 12 else 0)) for i, (x, z) in enumerate(outer)] for y in (-16, -5, 5, 13)]
    p.loft([row + [(x, row[0][1], z) for x, z in reversed(inner)] for row in rows], "regolith", 0, caps=(False, False))
    p.loft([[(x * k, y, z * k) for k in (1.0, 0.985) for x, z in (inner if k == 1.0 else reversed(inner))] for y in (-15.8, 13)], "graphite", 0, caps=(False, False))
    # The wall behind, which looks on to the next street.
    p.hull([(x, y, z) for x, z in hall(wide - 0.3, tall - 0.3) for y in (-16.2, -15.4)], "graphite", 0)
    archway(p, -16.7, -15.6, hall(wide + 0.9, tall + 0.9), hall(wide - 2.0, tall - 2.0), "ceramic")
    for z, half in ((5.0, 19.4), (9.4, 18.6), (13.8, 17.0), (18.2, 14.2)):
        p.box((half * 2, 0.5, 0.8), (0, -16.4, z), "foil" if z > 6 else "mango", bevel=0)
    p.box((9.0, 0.7, 7.6), (0, -16.5, 4.9), "ceramic", bevel=0.3)
    p.box((7.0, 0.7, 6.4), (0, -16.8, 4.4), "graphite", bevel=0)
    g.box((4.4, 0.3, 0.9), (0, -17.1, 6.2), "white", bevel=0)
    g.box((16, 0.3, 0.9), (0, -16.5, 21.6), "white", bevel=0)
    for y in (-12.5, -1.5):
        archway(p, y - 0.9, y + 0.9, hall(wide + 0.9, tall + 0.9), hall(wide - 0.5, tall - 0.5), "ceramic")
    # Its face, and the door rolled up under it.
    archway(p, 12.2, 15.6, hall(wide + 1.6, tall + 1.6), hall(wide - 3.4, tall - 3.6), "ceramic")
    archway(p, 15.4, 16.3, hall(wide - 2.6, tall - 2.8), hall(wide - 3.7, tall - 3.9), "mango")
    archway(g, 15.5, 16.0, hall(wide + 0.3, tall + 0.3), hall(wide - 0.4, tall - 0.4), "white")
    door = [(x, z) for x, z in hall(wide - 3.3, tall - 3.5, 24) if z > 18.4]
    p.hull([(x, y, z) for x, z in door for y in (12.9, 13.7)], "graphite", 0)
    for z, half in ((20.0, 13.4), (21.6, 11.0)):
        p.box((half * 2, 0.3, 0.7), (0, 13.8, z), "foil", bevel=0)
    p.box((31.6, 1.3, 1.1), (0, 13.4, 18.2), "hazard", bevel=0.12)
    # Nobody walks in: two posts with light between them.
    p.box((37.6, 1.0, 0.5), (0, 16.2, 1.4), "hazard", bevel=0)
    for s in (-1, 1):
        p.box((1.3, 1.5, 5.6), (s * 18.2, 16.2, 3.8), "graphite", bevel=0)
        p.box((1.5, 1.7, 0.8), (s * 18.2, 16.2, 5.6), "mango", bevel=0)
    for z in (2.8, 4.2):
        g.box((35.2, 0.24, 0.24), (0, 16.2, z), "white", bevel=0)
    # Inside: lit lines on the floor and the walls, and a crane from side to side.
    p.box((38, 28.6, 0.3), (0, -1.2, 1.3), "graphite", bevel=0)
    for s in (-1, 1):
        g.box((0.6, 26, 0.16), (s * 6.4, -1.4, 1.5), "white", bevel=0)
        g.box((0.4, 24, 0.7), (s * 19.6, -2, 9.4), "white", bevel=0)
        p.box((1.4, 27, 1.2), (s * 16.8, -1.6, 14.4), "ceramic", bevel=0)
        for y in (-13, 9):
            p.box((1.2, 1.2, 13), (s * 16.8, y, 7.6), "graphite", bevel=0)
    p.box((34.6, 2.2, 1.8), (0, 5.4, 15.8), "mango", bevel=0)
    p.box((4.4, 3.4, 1.6), (-7.2, 5.4, 14.4), "graphite", bevel=0)
    p.pipe([(-7.2, 5.4, 13.8), (-7.2, 5.4, 11.8)], 0.2, "graphite", 4)
    bottle(p, (-9.4, 5.4, 10.6), (-5.0, 5.4, 10.6), 1.3, "foil", 8)
    g.lathe([(6.2, -0.6), (7.2, -0.1), (7.2, 0.1), (6.2, 0.6)], (0, -15.2, 11.6), "white", 14, rot=(90, 0, 0), caps=False)
    p.lathe([(6.2, 0.4), (3.0, 0.9), (0, 0.9)], (0, -15.4, 11.6), "ceramic", 12, rot=(-90, 0, 0), caps=False)
    robot_arm(p, g, -11.4, 1.6, 7.4, -98)
    robot_arm(p, g, 11.4, -2.4, 7.4, 82)
    # What they are at work on.
    p.lathe([(7.2, 1.3), (7.2, 2.0), (6.6, 2.4), (0, 2.4)], (0, 0, 0), "print", 16)
    g.lathe([(7.25, 1.6), (7.4, 1.75), (7.25, 1.9)], (0, 0, 0), "white", 16, caps=False)
    p.lathe([(2.4, 3.6), (3.2, 4.2), (3.2, 5.2), (2.6, 5.8)], (0, 0, 0), "ceramic", 12).data.transform(Matrix.Diagonal((1, 1.45, 1, 1)))
    p.lathe([(2.6, 5.6), (2.3, 7.4), (1.3, 8.6), (0, 9.0)], (0, 0, 0), "helmet", 12).data.transform(Matrix.Translation((0, 0.4, 0)) @ Matrix.Diagonal((1, 1.35, 1, 1)))
    for s in (-1, 1):
        for y in (2.9, -2.9):
            p.lathe([(1.4, -0.5), (1.4, 0.5)], (s * 3.0, y, 3.8), "graphite", 10, rot=(0, 90, 0))
    # The sheds on either side.
    for s in (-1, 1):
        x0 = s * 29.6
        shed = hall(7.0, 14.2, 8)
        p.loft([[(x0 + x, y, z) for x, z in shed] for y in (-15.4, -4, 10.4)], "print", 0)
        archway(p, 8.9, 10.7, [(x0 + x, z) for x, z in hall(7.4, 14.8, 8)], [(x0 + x, z) for x, z in hall(6.6, 13.8, 8)], "ceramic")
        p.box((6.0, 0.8, 7.4), (x0, 10.6, 4.9), "mango", bevel=0.25)
        p.box((4.6, 0.8, 6.2), (x0, 10.9, 4.5), "graphite", bevel=0)
        g.box((3.0, 0.4, 0.8), (x0, 11.2, 6.2), "white", bevel=0)
        for y in (-8.4, -2.6, 3.2):
            p.box((1.6, 3.6, 3.2), (s * 36.0, y, 6.2), "ceramic", rot=(0, s * -8, 0), bevel=0)
            g.box((0.4, 2.4, 1.9), (s * 36.8, y, 6.3), "white", rot=(0, s * -8, 0), bevel=0)
    for x, z in ((-34.2, 9.6), (-28.8, 8.4)):
        p.lathe([(0, 1), (2.1, 1.4), (2.5, 2.4), (2.5, z - 1.4), (2.1, z - 0.4), (0, z)], (x, 14.0, 0), "foil", 10)
        p.lathe([(2.7, 5.0), (2.7, 6.2)], (x, 14.0, 0), "graphite", 10, caps=False)
    p.pipe([(-34.2, 14.0, 9.2), (-34.2, 11.6, 11.4), (-31.8, 7.6, 14.2)], 0.5, "graphite", 6)
    # Finished ones wait in a rack for a set of wheels.
    p.box((11, 3.6, 0.6), (30.5, 14.6, 1.5), "graphite", bevel=0)
    for k in range(4):
        p.lathe([(1.5, -0.5), (1.5, 0.5)], (27.0 + k * 2.3, 14.6, 3.2), "steel", 10, rot=(0, 76, 0))
    # Over it all: two vents, a panel to the sun and a dish.
    for y in (-8.6, 6.0):
        p.lathe([(2.3, 26), (2.3, 29.6), (3.0, 30.0), (3.0, 31.2), (0, 31.5)], (0, y, 0), "ceramic", 12)
        g.lathe([(2.35, 28.2), (2.55, 28.4), (2.55, 29.1), (2.35, 29.3)], (0, y, 0), "white", 12, caps=False)
    solar_wing(p, (28.6, -5, 18.4), 13, 10, 22, 0, 5.0)
    p.pipe([(-29.6, -4, 14), (-29.6, -4, 17.6)], 0.5, "graphite", 6)
    little_dish(p, (-29.6, -4, 17.8), 4.6, 40, 24)
    m = fitted(p, 32)
    for ob in g.parts:
        ob.data.transform(m)
    return [p, g]


MAKERS["moonstreet"] = (moon_buggy, moon_cab, moon_hauler, moon_truck, moon_bus, moon_cargo, moon_factory)
DENSITY.update({"MoonBuggy": 1.0, "MoonCab": 1.0, "MoonHauler": 0.9, "MoonTruck": 0.85, "MoonBus": 0.62, "MoonCargo": 0.5, "MoonFactory": 0.26})
# The colours the game paints them in. White is what they are made in.
PAINTS = {"white": (255, 255, 255), "mango": (255, 146, 62), "lagoon": (104, 204, 214), "berry": (226, 112, 146)}
_all_but_the_street = moon_places


def moon_places(places):
    _all_but_the_street(places)
    row = {"MoonCab": (-22, 1), "MoonBuggy": (-11, 1), "MoonHauler": (1, 1), "MoonTruck": (14, 1)}
    for name, (x, k) in row.items():
        places[name] = [(x, 40 - 20 * i, 0, k, 180 if i else 0, paint) for i, paint in enumerate(PAINTS)]
    places["MoonBus"] = [(29, 22, 0, 1, 0, "white"), (43, 22, 0, 1, 180, "lagoon")]
    places["MoonCargo"] = [(-40, 40, 0, 1, 20, "mango"), (-40, 40, 8.06, 1, 22, "white"), (-52, 38, 0, 1, 96, "lagoon"), (-46, 12, 0, 1, 90, "berry")]
    places["MoonFactory"] = (0, -90, 0, 1, 0)
