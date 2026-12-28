"""The sky nest a kaiju wakes, what lies in it, and what comes out of it.

Read in by props.py after mood.py, whose tools it uses. The nest and its eggs stand on their foot. The
razorwing is written round its own middle and looks along +Y, as the stormwing does."""
MATS.update({
    "nestroot": ("4b3b3f", "a58a72", 0.85, 0.55, 0.85, "cut"),      # What it is woven from: old roots gone to stone.
    "nesthorn": ("cdbb98", "fff2d2", 0.55, 0.5, 0.85, "hide"),      # The claws that stand round it.
    "nestrock": ("565057", "a39a96", 0.88, 0.7, 0.8, "rock"),
    "nestfloor": ("6a4f4a", "a98877", 0.9, 0.3, 0.8, "hide"),
    "nestegg": ("5b4d57", "bfa795", 0.45, 0.45, 0.75, "hide"),
    "nestcaul": ("c39a86", "f4d9c4", 0.6, 0.2, 0.6, "cloth"),       # The inside of a shell.
    "razorhide": ("3a3d49", "8b93a6", 0.55, 0.4, 0.7, "hide"),
    "razorbelly": ("8f8a86", "d8d2c8", 0.6, 0.3, 0.7, "hide"),
    "razorweb": ("5d4a52", "a88b8b", 0.7, 0.25, 0.55, "hide"),
    "razorblade": ("e0d3b4", "fffaf0", 0.4, 0.5, 0.6, "hide"),
})
# ---- end of materials


def around(r, degrees, z):
    a = math.radians(degrees)
    return Vector((r * math.sin(a), r * math.cos(a), z))


# How a claw of the nest leans in: how far out and how high, from its foot to its point.
NEST_CLAW = [(17.6, -1.5), (19.6, 2.5), (20.2, 6.5), (18.8, 10.6), (15.6, 13.8), (11.6, 15.4)]
NEST_CLAWS = 7


def sky_nest():
    """A bowl of stone roots with seven great claws bent over it."""
    p, g = kit("SkyNest")
    rng = random.Random(38)
    p.lathe([(16.5, 2.2), (14.5, 1.0), (10.5, 0.35), (5.0, 0.55), (0, 0.8)], (0, 0, 0), "nestfloor", 28, caps=False)
    for k in range(17):
        big = rng.uniform(2.6, 4.4)
        boulder(p, around(rng.uniform(17.5, 20.5), 360 * k / 17 + rng.uniform(-6, 6), big * 0.12), big, "nestrock", rng)
    # The weave: long roots that go round nearly once, over and under each other.
    for k in range(9):
        start, r = 40 * k + rng.uniform(-8, 8), 15.2 + 0.75 * (k % 4)
        steps = 15
        pts = [around(r + 0.8 * math.sin(i * 1.3 + k * 2), start + i * 17, 0.9 + 1.15 * (k % 3) + 0.75 * math.sin(i * 0.95 + k * 1.7)) for i in range(steps)]
        p.pipe(pts, 1.05 - 0.05 * (k % 3), "nestroot", 6, 0.35)
        for i in range(2, steps - 1, 3):  # Thorns.
            out = around(1, start + i * 17 + rng.uniform(-25, 25), rng.uniform(0.3, 1.3)).normalized()
            p.lathe([(0.42, -0.2), (0.24, 0.9), (0, rng.uniform(2.0, 3.2))], pts[i] + out * 0.6, "nesthorn", 5, rot=turned(out))
    for k in range(NEST_CLAWS):
        at = 360 * (k + 0.5) / NEST_CLAWS
        grow = 0.84 + 0.22 * ((k * 3) % NEST_CLAWS) / NEST_CLAWS
        lean = 7 * (-1) ** k
        line = [around(r if i < 2 else r - (1 - grow) * 3, at + lean * (i / 5) ** 2, z * grow) for i, (r, z) in enumerate(NEST_CLAW)]
        p.pipe(line, 1.75, "nesthorn", 9, 0.05)
        # A root that has grown up round its foot.
        p.pipe([around(18.6 + 2.0 * math.cos(t), at + 6.2 * math.sin(t), 0.1 + t * 0.62) for t in (0, 1, 2, 3, 4, 5, 6, 7)], 0.62, "nestroot", 5, 0.25)
        # Light in a groove down the inside of it.
        inner = [q + (Vector((0, 0, q.z)) - q).normalized() * (1.62 * (1 - 0.95 * (i + 1) / 5.0) + 0.1) for i, q in enumerate(line[1:5])]
        g.pipe(inner, 0.26, "white", 4, 0.3)
    # Cracks across the floor, from under the eggs to the claws.
    for k in range(NEST_CLAWS):
        at = 360 * (k + 0.5) / NEST_CLAWS
        pts = [around(r, at + 9 * (-1) ** i * (0.4 if i in (0, 4) else 1), z) for i, (r, z) in enumerate(((2.6, 0.72), (5.4, 0.62), (8.2, 0.55), (11.0, 0.55), (14.2, 1.1)))]
        g.pipe(pts, 0.3, "white", 4, 0.35)
    facing(g.lathe([(2.9, 0.72), (0, 1.0)], (0, 0, 0), "white", 14, caps=False), (0, 0, 1))
    return [p, g]


EGG = [(0.0, 0.0), (0.55, 0.04), (0.88, 0.2), (1.0, 0.42), (0.92, 0.62), (0.68, 0.82), (0.36, 0.95), (0.0, 1.0)]


def egg_point(degrees, z, r, h, more=0.0):
    """On the shell, `z` of the way up it, and `more` studs out."""
    wide = lerp_line([(b, a) for a, b in EGG], z)[0]
    return around(wide * r + more, degrees, z * h)


def egg_holder(p, r, turn=0.0):
    """Three claws of root that hold one upright."""
    for k in range(3):
        a = 120 * k + turn
        p.pipe([around(r * 1.45, a, -0.3), around(r * 1.42, a + 7, 1.2), around(r * 1.12, a + 13, 2.9), around(r * 1.03, a + 16, 4.3)], 0.52, "nestroot", 6, 0.12)
    p.pipe([around(r * 1.12, 40 * i, 0.35 + 0.18 * math.sin(i * 2.1)) for i in range(10)], 0.5, "nestroot", 6)


def sky_egg():
    """As tall as two people, armoured, and something moves in it."""
    p, g = kit("SkyEgg")
    r, h = 3.0, 8.6
    p.lathe([(a * r, b * h) for a, b in EGG], (0, 0, 0), "nestegg", 16)
    egg_holder(p, r)
    # Plates that lap over each other towards the top, with light between them.
    for k in range(6):
        a = 60 * k + 30
        rows = []
        for z, half in ((0.1, 6), (0.3, 20), (0.5, 22), (0.7, 17), (0.88, 4)):
            rows.append([egg_point(a + half * u, z, r, h, 0.32 if u in (-0.55, 0.0, 0.55) else 0.02) for u in (-1, -0.55, 0.0, 0.55, 1)])
        outward(sheet_of(p, rows, "nesthorn" if k % 2 else "nestegg", None), (0, 0, h / 2))
    for k in range(6):
        a = 60 * k
        g.pipe([egg_point(a + 2.5 * (-1) ** i, z, r, h, 0.03) for i, z in enumerate((0.2, 0.34, 0.48, 0.62, 0.76, 0.88))], 0.2, "white", 4, 0.35)
    for k in range(4):  # A crown of thorns.
        way = around(0.55, 90 * k + 45, 1).normalized()
        p.lathe([(0.32, -0.2), (0.16, 0.7), (0, 1.7)], egg_point(90 * k + 45, 0.93, r, h), "nesthorn", 5, rot=turned(way))
    return [p, g]


def sky_egg_broken():
    """What is left once somebody has shot it, or once it has hatched for the last time."""
    p, g = kit("SkyEggBroken")
    r, h, n = 3.0, 8.6, 15
    egg_holder(p, r)
    rim = [0.36 + (0.15 if i % 2 else 0.0) + 0.06 * math.sin(i * 1.9) for i in range(n)]
    def ring(z, more):
        return [egg_point(360 * i / n, z if not isinstance(z, list) else z[i], r, h, more) for i in range(n)]
    p.loft([ring(0.03, 0), ring(0.2, 0), ring(rim, 0), ring(rim, -0.28)], "nestegg", smooth=True, caps=(True, False))
    ob = p.loft([ring(rim, -0.28), ring(0.2, -0.3), ring(0.07, -0.3)], "nestcaul", smooth=True, caps=(False, False))
    outward(ob, (0, 0, 2), 2).data.flip_normals()
    facing(g.lathe([(0.62 * r, 0.85), (0, 1.0)], (0, 0, 0), "white", 12, caps=False), (0, 0, 1))
    rng = random.Random(5)
    for k in range(5):  # Bits of shell round about.
        at = around(rng.uniform(4.6, 6.4), 72 * k + rng.uniform(-20, 20), 0.55)
        way = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), 0)).normalized()
        side = way.cross(Vector((0, 0, 1)))
        p.hull([at + way * 0.9, at - way * 0.7 + side * 0.5, at - way * 0.3 - side * 0.8, at + Vector((0, 0, 0.42)), at + way * 0.4 + side * 0.6 + Vector((0, 0, 0.2))], "nesthorn" if k % 2 else "nestegg")
    return [p, g]


def skin_between(p, a, b, mat, thick=0.09, hollow=0.2, sag=0.35):
    """The skin of a wing between two lines of as many points, hollow at the back edge."""
    bm, n, m = bmesh.new(), len(a), 5
    grid = []
    for layer in (thick / 2, -thick / 2):
        for k in range(n):
            for j in range(m):
                u, far = j / (m - 1), k / (n - 1)
                dip = math.sin(math.pi * u) * far
                q = Vector(a[k]).lerp(Vector(b[k]), u)
                q = q + (Vector(a[0]).lerp(Vector(b[0]), u) - q) * hollow * dip - Vector((0, 0, sag * dip - layer))
                grid.append(bm.verts.new(q))
    at = lambda l, k, j: grid[l * n * m + k * m + j]
    for k in range(n - 1):
        for j in range(m - 1):
            for l in (0, 1):
                quad = [at(l, k, j), at(l, k + 1, j), at(l, k + 1, j + 1), at(l, k, j + 1)]
                bm.faces.new(quad[::-1] if l else quad)
    for j in range(m - 1):
        bm.faces.new((at(0, n - 1, j), at(0, n - 1, j + 1), at(1, n - 1, j + 1), at(1, n - 1, j)))
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.001)
    bmesh.ops.dissolve_degenerate(bm, dist=0.0005, edges=bm.edges[:])
    return p.add(bm, mat, 0, True)


def bent(a, b, up=0.4, n=5):
    a, b = Vector(a), Vector(b)
    return [a.lerp(b, k / (n - 1)) + Vector((0, 0, up * math.sin(math.pi * k / (n - 1)))) for k in range(n)]


def razorwing():
    """A dart with teeth: narrow, swept back, and bladed along the front of its wings."""
    p, g = kit("Razorwing")
    body(p, [(-10.6, 0.1, 0.1, 0.55), (-8.4, 0.26, 0.26, 0.35), (-5.6, 0.55, 0.5, 0.12), (-2.8, 1.05, 0.9, 0.0), (-0.2, 1.6, 1.25, 0.0), (1.9, 1.75, 1.4, 0.05), (3.7, 1.25, 1.15, 0.3), (5.2, 0.85, 0.9, 0.62), (6.6, 0.82, 0.86, 0.85)], "razorhide", 14)
    # Its belly: plates that lap backwards.
    for y, w, z in ((3.6, 0.95, -0.72), (2.2, 1.25, -1.2), (0.7, 1.3, -1.22), (-0.8, 1.1, -1.06), (-2.2, 0.85, -0.85), (-3.5, 0.62, -0.62)):
        p.hull([(s * x, yy, zz) for s in (-1, 1) for x, yy, zz in ((w * 0.72, y + 0.85, z + 0.16), (w, y - 0.7, z + 0.22), (w * 0.35, y + 0.75, z - 0.02), (w * 0.4, y - 0.95, z - 0.22))], "razorbelly", 0.04)
    # The head: a long wedge, a heavy brow, the lower jaw a little open.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.95, 6.2, 1.55), (1.05, 6.4, 0.75), (0.82, 7.8, 1.65), (0.8, 8.2, 0.78), (0.24, 10.9, 1.0), (0.2, 11.0, 0.72))], "razorhide", 0.12)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.8, 6.3, 0.6), (0.72, 6.5, 0.12), (0.6, 8.2, 0.34), (0.5, 8.2, -0.08), (0.17, 10.3, 0.28), (0.14, 10.2, 0.02))], "razorbelly", 0.06)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.12, 6.9, 1.78), (1.05, 8.1, 1.66), (0.14, 9.5, 1.44), (0.16, 6.3, 2.2), (0.16, 8.2, 2.05), (1.0, 8.0, 1.3))], "razorblade", 0.05)
    for s in (-1, 1):
        # Horns that lie back along its neck.
        p.pipe([(s * 0.8, 6.8, 1.65), (s * 1.25, 5.6, 2.3), (s * 1.45, 4.1, 2.75), (s * 1.25, 2.6, 2.95)], 0.36, "razorblade", 7, 0.05)
        for y, high in ((10.4, 0.42), (9.7, 0.46), (9.0, 0.4), (8.3, 0.36)):
            x = 0.24 + (10.8 - y) * 0.2
            p.lathe([(0.12, 0.04), (0, -high)], (s * x, y, 0.74), "razorblade", 4)
            p.lathe([(0.1, -0.04), (0, high * 0.8)], (s * (x - 0.1), y - 0.3, 0.26), "razorblade", 4)
        g.hull([(s * 1.0, 7.3, 1.22), (s * 0.93, 8.35, 1.2), (s * 1.02, 7.5, 1.02), (s * 0.9, 8.1, 1.05), (s * 0.7, 7.8, 1.12)], "white")
        # Gills: three slits with a fire behind them.
        for k in range(3):
            y = 3.0 - 1.25 * k
            r = (1.52, 1.8, 1.74)[k]
            g.pipe([(s * r * 0.86, y + 0.42, 0.72), (s * (r + 0.02), y, 0.1), (s * r * 0.88, y - 0.42, -0.52)], 0.13, "white", 4, 0.5)
        # Feet, drawn up under it.
        p.pipe([(s * 0.85, -1.2, -0.85), (s * 1.15, -1.9, -1.7), (s * 1.1, -0.9, -2.15)], 0.32, "razorhide", 6, 0.8)
        for k in (-1, 0, 1):
            p.lathe([(0.15, 0), (0.09, 0.45), (0, 0.95)], (s * 1.1 + k * 0.24, -0.9, -2.15), "razorblade", 5, rot=(-112, 0, k * -16))
        # A tail like that of an aeroplane.
        fin_ = [Vector(q) for q in ((s * 0.3, -6.9, 0.35), (s * 0.24, -9.2, 0.55), (s * 3.6, -10.9, 2.5), (s * 3.1, -9.7, 2.2))]
        p.hull([q + Vector((0, 0, t)) for q in fin_ for t in (-0.06, 0.06)], "razorweb")
        p.pipe([fin_[0], fin_[0].lerp(fin_[3], 0.5) + Vector((0, 0.25, 0)), fin_[3], fin_[2]], 0.2, "razorblade", 5, 0.2)
    for y, high in ((4.4, 1.0), (3.1, 1.35), (1.7, 1.55), (0.3, 1.45), (-1.1, 1.2), (-2.5, 0.95), (-3.9, 0.7), (-5.3, 0.5)):
        z = lerp_line([(-5.6, 0.62), (-2.8, 0.9), (-0.2, 1.25), (1.9, 1.45), (3.7, 1.45), (5.2, 1.52)], y)[0]
        p.hull([(0, y + 0.55, z - 0.12), (0, y - 0.55, z - 0.14), (0.13, y, z - 0.1), (-0.13, y, z - 0.1), (0, y - 0.95, z + high)], "razorblade")
    g.pipe([(0, -6.2, 0.62), (0, -7.8, 0.66), (0, -9.4, 0.72), (0, -10.8, 0.7), (0, -12.4, 0.95)], 0.24, "white", 5, 0.12)
    made = [p, g]
    for s, side in ((-1, "Left"), (1, "Right")):
        w, h = kit("RazorwingWing" + side)
        turn = lambda q: Vector((q[0] * s, q[1], q[2]))
        shoulder, elbow, wrist = (1.25, 2.1, 0.6), (4.9, 3.7, 1.35), (8.6, 2.9, 1.0)
        lead = bent(wrist, (15.4, -4.6, 0.1), 0.5)
        ribs = [lead, bent(wrist, (11.0, -5.6, -0.2), 0.4), bent(elbow, (7.0, -5.4, -0.3), 0.45), bent((1.2, -0.4, 0.45), (2.4, -4.6, -0.15), 0.15)]
        ribs = [[turn(q) for q in line] for line in ribs]
        for a, b in zip(ribs, ribs[1:]):
            skin_between(w, a, b, "razorweb")
        # Between the arm and the flank.
        w.hull([turn(q) + Vector((0, 0, t)) for q in (shoulder, elbow, (1.2, -0.4, 0.45)) for t in (-0.07, 0.07)], "razorweb")
        w.pipe([turn(shoulder), turn((3.2, 3.2, 1.15)), turn(elbow)], 0.62, "razorhide", 8, 0.75)
        w.pipe([turn(elbow), turn((6.8, 3.6, 1.3)), turn(wrist)], 0.46, "razorhide", 7, 0.8)
        w.pipe(ribs[0], 0.36, "razorhide", 6, 0.2)
        for line in ribs[1:3]:
            w.pipe(line, 0.2, "razorhide", 5, 0.25)
        # The blades it is called after, along the front of the hand.
        for k in range(4):
            a, b = ribs[0][k], ribs[0][k + 1]
            way = (b - a).normalized()
            out = Vector((way.y * s, -way.x * s, 0)) * (-1)
            out = out if out.y > 0 else -out
            w.hull([a + way * 0.2 + out * 0.1, b - way * 0.1 + out * 0.1, a.lerp(b, 0.75) + out * (1.25 - 0.17 * k) + way * 0.5, a.lerp(b, 0.4) + Vector((0, 0, 0.17)) + out * 0.15, a.lerp(b, 0.4) - Vector((0, 0, 0.17)) + out * 0.15], "razorblade")
        w.lathe([(0.26, 0), (0.16, 0.8), (0, 1.8)], turn(wrist), "razorblade", 5, rot=turned((0.25 * s, 1, 0.12)))
        for line in ribs[1:3]:
            h.pipe([line[k] + Vector((0, 0, 0.17)) for k in range(1, 5)], 0.09, "white", 4, 0.4)
        h.pipe([q + Vector((0, -0.12, 0.3)) for q in ribs[0][1:]], 0.11, "white", 4, 0.4)
        made += [w, h]
    return made


MAKERS["nest"] = (sky_nest, sky_egg, sky_egg_broken, razorwing)
DENSITY.update({"SkyNest": 0.42, "SkyEgg": 0.95, "SkyEggBroken": 0.95, "Razorwing": 1.15, "RazorwingWingLeft": 0.95, "RazorwingWingRight": 0.95})
_before_the_nest = moon_places


def moon_places(places):
    _before_the_nest(places)
    flier = (0, 90, 22, 1, 155)
    places.update({"SkyNest": (0, 0, 0, 1, 0), "SkyEgg": [(*around(6.4, 120 * k, 0.4), 1, 50 * k) for k in range(2)], "SkyEggBroken": (*around(6.4, 240, 0.4), 1, 0),
                   "Razorwing": flier, "RazorwingWingLeft": flier, "RazorwingWingRight": flier})
