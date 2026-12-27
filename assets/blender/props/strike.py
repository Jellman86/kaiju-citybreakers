"""What a laser pointer calls where there are no bombers. Run by props.py: SET=strike.

The attack submarine pulls up side on, a long way off, opens the eight hatches behind its sail
and leaves. The warship does the same from high over the moon, and is seen from underneath: its
four guns are a mesh of their own (OrbitGun, whose middle is the joint it swings on), so that
they can be turned on whatever is down there.

STRIKE_TUBES and STRIKE_MOUNTS are where the missiles and the guns go. The game has the same
numbers in src/client/Effects/StrikeCraft.luau.
"""

STRIKE_TUBES = [(s * 4.6, y, 21.4) for y in (12, 0, -12, -24) for s in (1, -1)]
STRIKE_MOUNTS = [(0, y, -25.0) for y in (152, 84, 16, -52)]


def strike_sub():
    """300 long. A fat grey tube with a white back, its sail and tail in the commanders' yellow."""
    p, g = pair("StrikeSub")
    n = 28
    # The hull: a round nose, a long middle and a tail drawn out to the screw. Dark below, as they are.
    line = [(150, 0.6, 0.6), (148.6, 5.2, 5.2), (144, 9.6, 9.6), (135, 13.4, 13.4), (121, 16.0, 16.0), (102, 17, 17), (56, 17, 17), (10, 17, 17), (-36, 17, 17), (-72, 15.8, 15.8), (-100, 12.2, 12.2), (-124, 8.2, 8.2), (-138, 6.0, 6.0)]
    ring = lambda y, r, lo, hi, out=0.0: [((r + out) * math.cos(a), y, (r + out) * math.sin(a)) for a in (math.radians(lo + (hi - lo) * k / 14) for k in range(15))]
    for (y0, r0, _), (y1, r1, _), top in zip(line, line[1:], ["gun", "gun", "gun", "slate", "white", "slate", "slate", "slate", "slate", "white", "slate", "gun"]):
        for lo, hi, mat in ((-8, 188, top), (188, 352, "dark")):
            bm = bmesh.new()
            a, b = ([bm.verts.new(q) for q in ring(y, r, lo, hi)] for y, r in ((y0, r0), (y1, r1)))
            for i in range(14):
                bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
            ob = p.add(bm, mat, 0, True)
            # An open strip has no inside to tell which way is out.
            for f in ob.data.polygons:
                if f.normal.x * f.center.x + f.normal.z * f.center.z < 0:
                    f.flip()
    # Where one length of it is welded to the next, and a line of yellow at the water line.
    for y in (102, 74, 38, -4, -38, -72):
        r = 17.25 if y > -60 else 16.05
        p.lathe([(r - 0.5, -0.55), (r, -0.4), (r, 0.4), (r - 0.5, 0.55)], (0, y, 0), "gun", 40, rot=(-90, 0, 0), caps=False)
    for s in (-1, 1):
        p.pipe([(s * 15.9, 121, -2.2), (s * 16.95, 102, -2.2), (s * 16.95, -36, -2.2), (s * 15.75, -72, -2.2), (s * 12.2, -100, -2.0)], 0.75, "yellow", 6)
        # Long ears down its side.
        for y in (84, 20, -44):
            p.hull([(s * x, y + dy, z) for x, dy, z in ((16.0, -13, -8.6), (16.0, 13, -8.6), (17.4, -11, -7.4), (17.4, 11, -7.4), (18.2, -11, 2.6), (18.2, 11, 2.6), (16.6, -13, 4.6), (16.6, 13, 4.6))], "gun", 0.3)
            for k in range(4):
                p.box((0.6, 4.6, 8.0), (s * 18.0, y - 8.1 + k * 5.4, -2.4), "dark", bevel=0.15)
        # Portholes in groups, one deck over the other.
        for y in (112, 107, 102, 97, 58, 53, 48, 43, 2, -3, -8, -13, -58, -63, -68):
            r = 17 if y > -40 else 15.9
            a = math.radians(28)
            p.lathe([(1.35, -0.3), (1.35, 0.35), (1.0, 0.5)], (s * r * math.cos(a), y, r * math.sin(a)), "steel", 12, rot=(0, s * 62, 0))
            g.lathe([(1.0, 0.4), (0, 0.62)], (s * r * math.cos(a), y, r * math.sin(a)), "white", 12, rot=(0, s * 62, 0))
        # Torpedo doors at the cheek.
        for z in (-2.6, -7.0):
            p.lathe([(2.1, -0.4), (2.1, 0.5), (1.6, 0.7), (0, 0.72)], (s * 11.9, 139, z), "dark", 14, rot=(-90, 0, -s * 58))
    # A flat deck along its back, with the slots the water runs out of.
    p.loft([[(s * w, y, z) for s, w, z in ((-1, 7.6, z0 - 3.2), (-1, 6.2, z0), (1, 6.2, z0), (1, 7.6, z0 - 3.2))] for y, z0 in ((128, 15.0), (116, 17.6), (30, 18.4), (22, 18.6), (-58, 18.4), (-84, 15.0))], "white", 0.5)
    for s in (-1, 1):
        for y in (*range(34, 112, 7), *range(-54, -34, 7)):
            p.box((0.5, 4.2, 1.1), (s * 7.1, y, 16.9), "dark", rot=(0, s * -24, 0), bevel=0)
    # The missile deck stands proud of it, striped round the edge: eight open hatches.
    p.loft([[(s * w, y, z) for s, w, z in ((-1, 10.6, 14.6), (-1, 8.8, z0), (1, 8.8, z0), (1, 10.6, 14.6))] for y, z0 in ((21, 18.6), (18, 20.6), (-30, 20.6), (-34, 18.4))], "gun", 0.4)
    for y in (17.6, -29.6):
        p.box((17.0, 1.4, 0.5), (0, y, 20.7), "hazard", bevel=0.08)
    for x, y, z in STRIKE_TUBES:
        side = 1 if x > 0 else -1
        p.lathe([(3.7, -1.2), (3.7, 0.2), (3.3, 0.5), (2.9, 0.3), (2.9, -0.6), (0, -0.6)], (x, y, z - 0.4), "steel", 20, caps=False)
        g.lathe([(2.8, -0.5), (2.2, -0.35), (2.0, -0.5)], (x, y, z - 0.4), "white", 20, caps=False)
        p.lathe([(3.5, -0.55), (3.6, 0.0), (3.2, 0.6), (0, 0.9)], (x + side * 5.1, y, z + 3.4), "yellow", 20, rot=(0, side * 76, 0))
        p.pipe([(x + side * 3.4, y - 1.6, z - 0.4), (x + side * 4.8, y - 1.2, z + 1.6)], 0.45, "steel", 6)
        p.pipe([(x + side * 3.4, y + 1.6, z - 0.4), (x + side * 4.8, y + 1.2, z + 1.6)], 0.45, "steel", 6)
    # The sail: rounded in front, drawn out behind.
    def foil(z, nose, tail, w):
        points = []
        for k in range(24):
            a = math.tau * k / 24
            y = math.cos(a)
            points.append((w * math.sin(a) * (1 if y > 0 else 1 - 0.55 * y * y), (nose + tail) / 2 + 0.0 + y * (nose - tail) / 2 * (0.86 if y > 0 else 1), z))
        return points
    p.loft([foil(16, 77, 26, 7.4), foil(20, 73, 29, 6.2), foil(44, 70, 33, 5.4), foil(47, 68, 35, 4.6)], "yellow", smooth=True)
    p.loft([foil(23.0, 73.4, 28.4, 6.4), foil(27.0, 73.0, 29.0, 6.25)], "hazard", smooth=True)
    p.loft([foil(46.4, 66, 38, 4.0), foil(48.4, 65, 39, 3.6)], "dark", smooth=True)
    for x, y, z, r in ((0, 60, 66, 0.8), (1.5, 55, 58, 0.55), (-1.4, 51, 73, 0.4), (0, 45, 55, 1.1)):
        p.pipe([(x, y, 46), (x, y, z)], r, "steel", 8)
        p.lathe([(r * 1.7, -1.4), (r * 1.9, -0.8), (r * 1.9, 1.4), (0, 2.0)], (x, y, z), "dark", 10)
    g.lathe([(0.9, 0), (0.9, 1.4), (0, 2.0)], (-1.4, 51, 75.2), "white", 10)
    for s in (-1, 1):
        # Eyes along the front of the sail, two great lamps under them, and its wings.
        for k in range(4):
            a = math.radians(14 + k * 21)
            g.box((2.2, 0.8, 1.9), (s * 5.6 * math.sin(a), 52 + 17.4 * math.cos(a), 40.6), "white", rot=(0, 0, -s * math.degrees(a) * 0.72), bevel=0)
        p.lathe([(2.0, -2.2), (2.5, -0.6), (2.5, 1.2), (2.0, 1.4)], (s * 4.6, 71.0, 19.4), "steel", 14, rot=(-90, 0, -s * 8))
        g.lathe([(1.95, 1.0), (1.4, 1.8), (0, 2.1)], (s * 4.6, 71.0, 19.4), "white", 14, rot=(-90, 0, -s * 8))
        p.hull([(s * x, y, z) for x, y, z in ((4, 63, 32), (4, 47, 32), (4, 61, 34.4), (4, 49, 34.4), (24, 57.6, 32.6), (24, 47.6, 32.6), (24, 57, 33.6), (24, 48.2, 33.6))], "white", 0.3)
        p.hull([(s * x, y, z) for x, y, z in ((21.4, 58.6, 32.2), (21.4, 47.2, 32.2), (21.4, 58.2, 34.1), (21.4, 47.6, 34.1), (26, 57.4, 32.4), (26, 47.4, 32.4), (26, 57, 33.8), (26, 47.8, 33.8))], "yellow", 0.25)
        g.lathe([(0, -0.8), (0.9, 0), (0, 0.8)], (s * 26.4, 52.4, 33.1), "white", 8)
        # The tail: planes either side with plates on their ends.
        p.hull([(s * x, y, z) for x, y, z in ((6, -104, -1.2), (6, -132, -1.0), (6, -106, 1.2), (6, -131, 1.0), (29, -117, -0.6), (29, -133, -0.6), (29, -117.6, 0.6), (29, -132.6, 0.6))], "slate", 0.25)
        p.hull([(s * x, y, z) for x, y, z in ((8, -126, -1.0), (8, -138, -0.6), (8, -126, 1.0), (8, -138, 0.6), (28, -130, -0.7), (28, -139, -0.4), (28, -130, 0.7), (28, -139, 0.4))], "yellow", 0.2)
        p.hull([(s * x, y, z) for x in (28.4, 29.9) for y, z in ((-116, -7), (-116, 7), (-134, -9), (-134, 9), (-138, -8), (-138, 8))], "white", 0.3)
        g.lathe([(0, -0.8), (0.9, 0), (0, 0.8)], (s * 30.2, -127, 0), "white", 8)
    for up, tall in ((1, 34), (-1, 25)):
        p.hull([(x, y, up * z) for x in (-1.2, 1.2) for y, z in ((-102, 7), (-132, 6))] + [(x, y, up * z) for x in (-0.6, 0.6) for y, z in ((-118, tall), (-133, tall))], "slate", 0.25)
        p.hull([(x, y, up * z) for x, y, z in ((-1.1, -127, 7.6), (1.1, -127, 7.6), (0, -141, 7.6), (-0.7, -130, tall + 1), (0.7, -130, tall + 1), (0, -141, tall + 1))], "yellow", 0.2)
        p.hull([(x, y, up * z) for x in (-1.0, 1.0) for y, z in ((-116.4, tall - 4), (-134, tall - 4), (-117.4, tall + 0.6), (-134, tall + 0.6))], "hazard", 0.1)
    g.lathe([(0, -0.8), (0.9, 0), (0, 0.8)], (0, -126, 35.6), "white", 8)
    # The screw turns inside a hoop. It is a mesh the game has already.
    p.lathe([(9.6, -5.5), (10.6, -4.4), (11.2, 1), (10.4, 5.5), (9.3, 5.7), (9.3, 0), (9.2, -5.5)], (0, -146, 0), "gun", 28, rot=(-90, 0, 0), caps=False)
    for k in range(6):
        a = k * math.tau / 6 + 0.3
        p.hull([(r * math.cos(a) + w * math.sin(a), y, r * math.sin(a) - w * math.cos(a)) for r in (4.6, 9.8) for w in (-0.4, 0.4) for y in (-139.4, -142.6)], "gun", 0.08)
    return [p, g]


def strike_ship():
    """480 long, and it is the belly that is seen. A blunt head, a spine hung with plates and tanks,
    two sails to lose its heat by, and four engines."""
    p, g = pair("OrbitShip")
    slab = lambda rings, mat, bevel=0.8: p.loft([[(-w, y, lo), (-w * k, y, lo - d), (w * k, y, lo - d), (w, y, lo), (w * k2, y, hi), (-w * k2, y, hi)] for y, w, lo, hi, d, k, k2 in rings], mat, bevel)
    # The head: a wedge with a split jaw, plated white over grey.
    slab([(240, 9, -4, 3, 3, 0.7, 0.6), (222, 25, -9, 8, 5, 0.7, 0.7), (186, 38, -12, 15, 7, 0.72, 0.62), (160, 38, -12, 17, 8, 0.72, 0.6), (146, 24, -10, 13, 6, 0.7, 0.7)], "graphite", 1.0)
    slab([(236, 12, -1, 5, 1, 0.9, 0.6), (220, 27, -3, 10, 2, 0.95, 0.66), (188, 40.5, -4, 17.5, 3, 0.96, 0.58), (166, 40.5, -4, 19.5, 3, 0.96, 0.56)], "ceramic", 1.0)
    for s in (-1, 1):
        # Belly plates on the jaw, and a stripe down each cheek.
        p.hull([(s * x, y, z) for x, y, z in ((4, 226, -14.6), (15, 221, -14.4), (4, 178, -20.4), (26, 184, -19.4), (4, 226, -12), (15, 221, -11), (4, 178, -16), (26, 184, -15))], "ceramic", 0.7)
        p.hull([(s * x, y, z) for x, y, z in ((40.0, 187, -5), (41.6, 187, -4), (41.6, 187, 1), (41.6, 168, -4), (41.6, 168, 1), (40, 168, -5))], "mango", 0.1)
        p.hull([(s * x, y, z) for x, y, z in ((28.6, 219, -3.4), (30.4, 217, -2.8), (30.4, 217, 2), (38.4, 198, -3.4), (38.4, 198, 1), (36, 199, -4.4))], "mango", 0.1)
        for k in range(5):
            y = 214 - k * 9.4
            x = 29.5 + (214 - y) * 0.42
            if x < 41:
                g.box((0.8, 4.6, 1.6), (s * (x + 1.2), y, 6.2), "white", rot=(0, 0, s * 22), bevel=0)
    # The spine.
    p.box((30, 300, 26), (0, 6, -1), "graphite", bevel=2.0)
    p.box((12, 292, 34), (0, 6, -1), "graphite", bevel=1.2)
    rng = random.Random(19)
    for k in range(7):
        y = 132 - k * 39
        for s in (-1, 1):
            # Plates down both flanks, no two the same length, with gaps to see the pipes by.
            long = rng.uniform(27, 34)
            p.hull([(s * x, y + dy * long / 2, z) for dy in (-1, 1) for x, z in ((15.5, -11), (18.4, -9), (18.4, 8), (15.5, 11))], "ceramic", 0.7)
            p.hull([(s * x, y + dy * (long / 2 - 3), z) for dy in (-1, 1) for x, z in ((18, -5.5), (19.1, -4.6), (19.1, -1.6), (18, -0.7))], "mango" if k in (1, 4) else "ceramic", 0.15)
            if k % 2:
                for j in range(5):
                    g.box((0.6, 2.6, 1.5), (s * 18.6, y - 9 + j * 4.5, 4.4), "white", bevel=0)
        # Across the belly between one gun and the next: two plates and a painted bar.
        p.box((25, 24 if k % 2 else 18, 2.4), (0, y, -15.2), "ceramic", bevel=0.5)
        if k in (0, 2, 4):
            p.box((25.6, 5.0, 2.5), (0, y - 8, -15.4), "mango", bevel=0.2)
    for s in (-1, 1):
        p.pipe([(s * 13, 148, -13.2), (s * 13, -140, -13.2)], 1.1, "foil", 8)
        p.pipe([(s * 9.4, 148, 13.6), (s * 9.4, -140, 13.6)], 1.3, "foil", 8)
        for y in (112, 34, -44, -108):
            g.lathe([(1.5, 0), (1.2, 0.8), (0, 1.1)], (s * 10.8, y, -16.4), "white", 10, rot=(180, 0, 0))
        # Tanks in gold foil, slung under its shoulders.
        for y in (118, 50, -18):
            p.lathe([(0, -25), (4.6, -23.4), (7.6, -18.5), (8.2, -13), (8.2, 13), (7.6, 18.5), (4.6, 23.4), (0, 25)], (s * 26.6, y, -4), "foil", 18, rot=(-90, 0, 0))
            for dy in (-13, 13):
                p.lathe([(8.3, -1), (8.8, -0.7), (8.8, 0.7), (8.3, 1)], (s * 26.6, y + dy, -4), "graphite", 18, rot=(-90, 0, 0), caps=False)
                p.pipe([(s * 14, y + dy, -2), (s * 20, y + dy, -3)], 1.4, "graphite", 6)
    # The gun mounts: four drums, each with a collar the gun hangs in.
    for x, y, z in STRIKE_MOUNTS:
        p.lathe([(12.5, 11), (13.5, 9.4), (13.5, 5.4), (11.5, 3.4), (0, 3.4)], (x, y, z), "graphite", 20)
        p.lathe([(13.6, 6.4), (14.2, 6.8), (14.2, 8.2), (13.6, 8.6)], (x, y, z), "mango", 20, caps=False)
        for s in (-1, 1):
            p.hull([(s * a, y + b, z + c) for a in (6.6, 9.4) for b, c in ((-5, 5), (5, 5), (-3.4, -3.4), (3.4, -3.4))], "ceramic", 0.5)
        for k in range(8):
            a = k * math.tau / 8 + 0.39
            g.box((3.0, 0.7, 1.0), (x + 13.6 * math.cos(a), y + 13.6 * math.sin(a), z + 5.0), "white", rot=(0, 0, math.degrees(a) + 90), bevel=0)
    # Where they steer it from: a tower on its back, and what it listens with.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((12, -46, 15), (12, -112, 15), (8, -58, 34), (9, -108, 36))], "ceramic", 1.0)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((14, -66, 32), (14, -100, 32), (12, -64, 40), (13, -102, 42))], "graphite", 0.8)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((13, -70, 42), (12, -98, 42), (9, -76, 49), (9, -96, 49))], "ceramic", 0.6)
    for j in range(7):
        g.box((2.6, 0.8, 2.4), (-10.5 + j * 3.5, -64.6, 36.4), "white", rot=(-14, 0, 0), bevel=0)
    for s in (-1, 1):
        for j in range(6):
            g.box((0.8, 3.0, 2.0), (s * 13.6, -72 - j * 4.8, 36.6), "white", bevel=0)
    for x, y, h in ((0, -88, 86), (-4.5, -94, 70), (5, -92, 64)):
        p.pipe([(x, y, 48), (x, y, h)], 0.8, "graphite", 6, 0.4)
        g.lathe([(0, -1.2), (1.3, 0), (0, 1.4)], (x, y, h + 0.6), "white", 8)
    dish(p, g, (0, 40, 26), 15, 28, 0)
    p.pipe([(0, 40, 14), (0, 40, 26)], 2.0, "graphite", 8)
    # The sails: ribbed, black, and as wide as it is tall. They give it its shape from a long way off.
    for s in (-1, 1):
        m = Matrix.Translation((s * 18, -96, 4)) @ Matrix.Rotation(math.radians(s * 16), 4, "Y")
        at = lambda x, y, z: m @ Vector((s * x, y, z))
        p.hull([at(x, y, z) for z in (-1.0, 1.0) for x, y in ((0, 34), (0, -36), (92, 6), (92, -40))], "solar", 0.2)
        for k in range(5):
            x = 8 + k * 20
            top, low = 34 - 28 * x / 92, -36 - 4 * x / 92
            p.hull([at(x + dx, y, z) for dx in (-1.1, 1.1) for y in (top + 1.2, low - 1.2) for z in (-1.8, 1.8)], "foil", 0.15)
        p.hull([at(x, y, z) for z in (-2, 2) for x, y in ((90, 8), (90, -42), (96, 5), (96, -40))], "mango", 0.2)
        p.pipe([at(-6, 36, 0), at(92, 8, 0)], 1.7, "ceramic", 7)
        p.pipe([at(-6, -36, 0), at(92, -41, 0)], 1.7, "ceramic", 7)
        g.lathe([(0, -1.6), (1.8, 0), (0, 1.6)], at(97, -18, 0), "white", 8)
        g.pipe([at(4, 30.5, -1.4), at(88, 5, -1.4)], 0.6, "white", 5)
    # The engines: a great block, four bells and what burns in them.
    slab([(-132, 24, -13, 15, 5, 0.8, 0.8), (-148, 36, -18, 21, 6, 0.8, 0.8), (-192, 36, -18, 21, 6, 0.8, 0.8), (-204, 30, -15, 18, 5, 0.8, 0.8)], "graphite", 1.2)
    slab([(-151, 38, -8, 23, 3, 0.96, 0.76), (-186, 38, -8, 23, 3, 0.96, 0.76)], "ceramic", 0.8)
    p.box((40, 9, 2.6), (0, -168, -24.0), "mango", bevel=0.3)
    p.box((40, 14, 2.4), (0, -182, -23.8), "ceramic", bevel=0.4)
    for x in (-18, 18):
        for z in (-9, 11):
            p.lathe([(7.0, 6), (7.4, 0), (9.0, -4), (13.4, -17), (14.0, -27), (12.8, -27), (12, -17), (6, -4), (0, -3)], (x, -200, z), "graphite", 20, rot=(-90, 0, 0), caps=False)
            p.lathe([(12.6, -13), (13.7, -13.4), (14.2, -16.6), (13.6, -17.4)], (x, -200, z), "mango", 20, rot=(-90, 0, 0), caps=False)
            g.lathe([(11.2, -18.5), (8, -14), (0, -12)], (x, -200, z), "white", 20, rot=(-90, 0, 0), caps=False)
    # The gun, looking along +Y from the joint it swings on.
    q, h = pair("OrbitGun")
    q.lathe([(0, -6.4), (5.2, -6.0), (6.2, -4.2), (6.2, 4.2), (5.2, 6.0), (0, 6.4)], (0, 0, 0), "graphite", 18, rot=(0, 90, 0))
    q.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((5.4, -14, -4.6), (5.4, -14, 4.6), (4.0, -17, -3), (4.0, -17, 3), (5.4, 13, -4.4), (5.4, 13, 4.4), (4.2, 17, -3.4), (4.2, 17, 3.4))], "ceramic", 0.6)
    q.box((11.4, 5, 9.6), (0, -8.4, 0), "mango", bevel=0.4)
    q.lathe([(3.5, 14), (3.5, 30), (2.8, 32), (2.8, 66), (4.0, 67.4), (4.0, 76), (3.4, 77.4), (2.0, 77.4), (2.0, 70), (0, 70)], (0, 0, 0), "graphite", 16, rot=(-90, 0, 0))
    for y in (36, 43, 50, 57):
        q.lathe([(3.0, -1.6), (4.5, -1.1), (4.5, 1.1), (3.0, 1.6)], (0, y, 0), "foil", 16, rot=(-90, 0, 0), caps=False)
        h.lathe([(3.0, 2.0), (3.7, 2.4), (3.7, 4.2), (3.0, 4.6)], (0, y, 0), "white", 16, rot=(-90, 0, 0), caps=False)
    for s in (-1, 1):
        q.pipe([(s * 4.6, 12, 0), (s * 4.6, 33, 0)], 1.3, "steel", 8)
        q.box((0.7, 5.6, 1.6), (s * 4.0, 71.6, 0), "mango", bevel=0.1)
    h.lathe([(1.9, 76.6), (0, 75.8)], (0, 0, 0), "white", 14, rot=(-90, 0, 0))
    return [p, g, q, h]


MAKERS["strike"] = (strike_sub, strike_ship)
DENSITY.update({"StrikeSub": 0.17, "OrbitShip": 0.115, "OrbitGun": 0.3})
_moon = moon_places


def moon_places(places):
    _moon(places)
    places.update({"StrikeSub": (0, 0, 60, 1, 0), "OrbitShip": (0, -900, 420, 1, 0), "OrbitGun": [(x, y - 900, z + 420, 1, 0) for x, y, z in STRIKE_MOUNTS]})
