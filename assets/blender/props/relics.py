"""The prizes: one thing at each great find, for whoever gets there first. Three weapons, three
small friends that float at a shoulder, and the stone that turns in the air above each of them.

Read in by props.py after works.py, whose tools it uses. The weapons are held as the other four are:
the middle of the fist is the origin, the muzzle looks along +Y. The friends look along +Y too."""
MATS.update({
    "relicgreen": ("578f74", "d8a452", 0.58, 0.95, 0.85, "paint"),  # Sea-green, with bronze where hands and sand have rubbed.
    "relicbronze": ("a87436", "f0c878", 0.42, 0.7, 0.9, "paint"),
    "relicdeep": ("2f5a4c", "7fae90", 0.7, 0.7, 0.8, "paint"),
    "relicwrap": ("5a3a2a", "9a6d4c", 0.9, 0.5, 0.8, "cloth"),
    "relicstone": ("b9b0a0", "ece6d8", 0.9, 0.8, 0.9, "cut"),
    "relicband": ("857c70", "cfc6b6", 0.9, 0.8, 0.9, "cut"),
})
# ---- end of materials


def ahead(p, prof, at, mat, sides=12, **more):
    """Spun round an axis that looks forward: (radius, how far ahead)."""
    return p.lathe(prof, at, mat, sides, rot=(-90, 0, 0), **more)


def ball(p, at, r, mat, sides=10, rows=6, squash=(1, 1, 1), way=(0, 0, 1)):
    """A whole ball, its poles along `way`."""
    prof = [(r * math.sin(math.pi * i / rows), -r * math.cos(math.pi * i / rows)) for i in range(rows + 1)]
    prof[0], prof[-1] = (0, -r), (0, r)
    ob = p.lathe(prof, (0, 0, 0), mat, sides, rot=turned(way))
    ob.data.transform(Matrix.Translation(at) @ Matrix.Diagonal((*squash, 1)))
    return ob


# -- held in the fist ----------------------------------------------------------------
def relic_railgun():
    """Two rails and nothing between them but light. It was never meant to leave the aeroplane."""
    p, g = kit("Railgun")
    grip(p)
    mid = 0.76
    # The drum behind the fist: six cells in a cage, too big for the gun and proud of it.
    ahead(p, [(0.2, -1.78), (0.4, -1.74), (0.5, -1.64), (0.5, -1.5), (0.4, -1.46)], (0, 0, mid), "gun", 12)
    ahead(p, [(0.36, -1.5), (0.36, -0.66)], (0, 0, mid), "dark", 12, caps=False)
    ahead(p, [(0.4, -0.74), (0.52, -0.7), (0.52, -0.5), (0.4, -0.4), (0.3, -0.34)], (0, 0, mid), "gun", 12)
    for k in range(6):
        a = math.tau * (k + 0.5) / 6
        c, s = math.cos(a), math.sin(a)
        p.box((0.15, 0.86, 0.17), (0.43 * c, -1.09, mid + 0.43 * s), "yellow", rot=(0, -math.degrees(a), 0), bevel=0.03)
        b = math.tau * k / 6
        g.box((0.07, 0.68, 0.13), (0.38 * math.cos(b), -1.09, mid + 0.38 * math.sin(b)), "white", rot=(0, -math.degrees(b), 0), bevel=0)
    facing(g.lathe([(0.2, 0), (0, 0.03)], (0, -1.79, mid), "white", 10, rot=(90, 0, 0), caps=False), (0, -1, 0))
    # The body: a white wedge with a yellow back, plates screwed on, a rib of fins on top.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.27, -0.46, 0.44), (0.3, -0.46, 0.9), (0.2, -0.4, 1.12), (0.29, 0.95, 0.4), (0.31, 0.95, 0.94), (0.2, 0.8, 1.16), (0.24, 0.3, 0.36))], "white", 0.045)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.34, 0.62, 0.36), (0.35, 0.62, 1.0), (0.24, 0.62, 1.18), (0.33, 1.12, 0.3), (0.34, 1.12, 1.06), (0.24, 1.1, 1.24), (0.3, 1.22, 0.4), (0.3, 1.22, 1.1))], "yellow", 0.04)
    for s in (-1, 1):
        p.box((0.05, 0.62, 0.3), (s * 0.3, 0.16, 0.7), "gun", bevel=0.02)
        g.box((0.05, 0.44, 0.07), (s * 0.325, 0.16, 0.7), "white", bevel=0)
        for y in (-0.3, 0.52):
            ahead_ = turned((s, 0, 0))
            p.lathe([(0.05, 0), (0.05, 0.06), (0, 0.065)], (s * 0.255, y, 0.92), "steel", 6, rot=ahead_, smooth=False, caps=False)
        # The fat cable from the drum to the rails.
        p.pipe([(s * 0.36, -0.62, 0.56), (s * 0.47, -0.2, 0.44), (s * 0.46, 0.4, 0.34), (s * 0.34, 0.85, 0.42)], 0.065, "rubber", 5)
        for y, z in ((-0.02, 0.4), (0.5, 0.35)):
            p.box((0.17, 0.09, 0.19), (s * 0.46, y, z), "steel", bevel=0)
    for k in range(5):
        p.box((0.36, 0.07, 0.2), (0, -0.26 + 0.17 * k, 1.18), "gun", rot=(-14, 0, 0), bevel=0)
    # A plain sight, folded up, set to one side.
    p.box((0.1, 0.34, 0.12), (0, 0.84, 1.26), "gun", bevel=0.02)
    ahead(p, [(0.12, 0.0), (0.16, 0.02), (0.16, 0.1), (0.12, 0.12), (0.12, 0.0)], (0, 0.86, 1.46), "steel", 8, caps=False)
    # The rails. From the side the sky shows between them.
    for s in (-1, 1):
        z = mid + s * 0.27
        p.box((0.2, 2.5, 0.13), (0, 2.26, z), "steel", bevel=0.02)
        p.hull([(x * 0.17, y, mid + s * q) for x in (-1, 1) for y, q in ((1.05, 0.32), (1.05, 0.5), (3.2, 0.32), (3.0, 0.46), (1.4, 0.54))], "gun", 0.02)
        for y0, y1, mat in ((1.36, 1.98, "white"), (2.1, 2.62, "white"), (2.74, 3.06, "yellow")):  # Armour in three lengths.
            p.hull([(x * w, y, mid + s * q) for x in (-1, 1) for w, q in ((0.235, 0.33), (0.235, 0.48), (0.13, 0.6)) for y in ((y0 + (0.05 if q > 0.5 else 0)), y1 - (0.09 if q > 0.5 else 0))], mat, 0.025)
        # The jaws at the muzzle.
        p.hull([(x * w, y, mid + s * q) for x in (-1, 1) for w, y, q in ((0.2, 3.1, 0.2), (0.24, 3.1, 0.52), (0.16, 3.52, 0.21), (0.17, 3.66, 0.34), (0.2, 3.34, 0.62), (0.13, 3.62, 0.5))], "gun", 0.03)
        g.box((0.1, 2.3, 0.05), (0, 2.24, mid + s * 0.19), "white", bevel=0)
        g.box((0.12, 0.05, 0.09), (0, 3.6, mid + s * 0.34), "white", rot=(s * 14, 0, 0), bevel=0)
    # Two yokes keep the rails from springing apart; a third is a hazard-striped collar at the root.
    for y in (2.04, 2.68):
        for s in (-1, 1):
            p.hull([(s * x, y + d, mid + t * z) for t in (-1, 1) for d in (-0.055, 0.055) for x, z in ((0.22, 0.5), (0.32, 0.42), (0.32, 0.1), (0.24, 0.16))], "gun")
    p.box((0.5, 0.14, 1.12), (0, 1.27, mid), "hazard", bevel=0.05)
    # What jumps from rail to rail.
    zig = [(0, 1.36, mid), (0.03, 1.6, mid + 0.12), (-0.03, 1.72, mid - 0.09), (0.02, 1.98, mid + 0.07), (-0.02, 2.2, mid - 0.12), (0.03, 2.42, mid + 0.1), (0, 2.6, mid - 0.05), (-0.03, 2.86, mid + 0.11), (0.02, 3.02, mid - 0.08), (0, 3.26, mid + 0.04), (0, 3.44, mid - 0.2)]
    g.pipe(zig, 0.03, "white", 3)
    # A handle for the other hand, under the lower rail.
    p.hull([(x * 0.1, y, z) for x in (-1, 1) for y, z in ((1.42, 0.24), (1.86, 0.24), (1.48, -0.28), (1.72, -0.32), (1.46, 0.0))], "rubber", 0.03)
    return [p, g]


def relic_trident():
    """The temple's own spear. The sea has had it for an age, and the pearl has not noticed."""
    p, g = kit("Trident")
    rng = random.Random(40)
    z = 0.68
    # The grip is bound in hide over bronze; it fills the fist just as the others do.
    p.box((0.26, 0.42, 0.92), (0, -0.04, -0.1), "relicwrap", rot=(-14, 0, 0), bevel=0.06)
    for k in range(3):
        q = -0.42 + 0.27 * k
        p.box((0.29, 0.45, 0.06), (0, -0.04 + (q + 0.1) * 0.25, q), "relicbronze", rot=(-4, 0, 0), bevel=0.015)
    p.pipe([(0, 0.2, 0.22), (0, 0.5, 0.12), (0, 0.66, 0.24), (0, 0.6, 0.46)], 0.05, "relicbronze", 5)
    p.hull([(s * x, y, h) for s in (-1, 1) for x, y, h in ((0.15, -0.3, 0.3), (0.15, 0.62, 0.3), (0.2, -0.42, 0.56), (0.2, 0.8, 0.56), (0.12, -0.5, 0.82), (0.12, 0.9, 0.82))], "relicgreen", 0.03)
    # The shaft swells and narrows, and two waves wind along it.
    line = [(0.14, -2.0), (0.19, -1.7), (0.15, -1.3), (0.17, -0.6), (0.19, 0.2), (0.16, 0.95), (0.18, 1.3)]
    ahead(p, line, (0, 0, z), "relicgreen", 9)
    for turn_ in (0, math.pi):
        pts = []
        for i in range(31):
            y = -1.66 + 2.85 * i / 30
            r = lerp_line([(b, a) for a, b in line], y)[0] + 0.025
            a = turn_ + 7.6 * i / 30 * 2 + 0.5 * math.sin(i * 1.05)
            pts.append((r * math.cos(a), y, z + r * math.sin(a)))
        p.pipe(pts, 0.042, "relicbronze", 4)
    for y, r in ((-1.72, 0.27), (-0.62, 0.25), (1.02, 0.27)):
        ahead(p, [(0.14, -0.1), (r, -0.05), (r, 0.05), (0.14, 0.1)], (0, y, z), "relicbronze", 9, caps=False)
    # The tail of a fish for a counterweight.
    ahead(p, [(0.0, -2.2), (0.13, -2.14), (0.16, -1.94), (0.12, -1.8)], (0, 0, z), "relicbronze", 8)
    for s in (-1, 1):
        p.hull([(x, y, z + s * h) for x in (-0.045, 0.045) for y, h in ((-1.96, 0.04), (-2.14, 0.0))] + [(x, y, z + s * h) for x in (-0.02, 0.02) for y, h in ((-2.36, 0.62), (-2.62, 0.68), (-2.36, 0.22), (-2.14, 0.42))], "relicgreen", 0.01)
        for a, b in (((-2.1, 0.1), (-2.5, 0.62)), ((-2.12, 0.05), (-2.38, 0.36))):
            p.pipe([(0, a[0], z + s * a[1]), (0, b[0], z + s * b[1])], 0.05, "relicbronze", 4, 0.5)
    # The pearl in its cage.
    c = Vector((0, 1.78, z))
    ball(g, c, 0.3, "white", 12, 8)
    ahead(p, [(0.17, 1.24), (0.31, 1.32), (0.33, 1.42), (0.24, 1.5), (0.16, 1.5)], (0, 0, z), "relicgreen", 9)
    for k in range(5):
        a = math.tau * (k + 0.25) / 5
        u = Vector((math.cos(a), 0, math.sin(a)))
        p.pipe([c + u * r + Vector((0, y, 0)) for r, y in ((0.25, -0.38), (0.4, -0.2), (0.45, 0.02), (0.38, 0.24), (0.2, 0.42))], 0.055, "relicbronze", 5)
    # The head: a crescent like a breaking wave, and three prongs that spread flat, to be seen from above.
    ahead(p, [(0.2, 2.1), (0.3, 2.16), (0.3, 2.26), (0.17, 2.36), (0.12, 2.6)], (0, 0, z), "relicgreen", 9)
    limb(p, [(-0.87, 2.66, z), (-0.76, 2.36, z), (-0.42, 2.17, z), (0, 2.14, z), (0.42, 2.17, z), (0.76, 2.36, z), (0.87, 2.66, z)], [(0.13, 0.1), (0.16, 0.13), (0.17, 0.15), (0.18, 0.16), (0.17, 0.15), (0.16, 0.13), (0.13, 0.1)], "relicgreen", 7)
    for s in (-1, 1):  # Curls where the wave breaks.
        p.pipe([(s * 0.74, 2.36, z), (s * 0.98, 2.2, z), (s * 1.17, 2.32, z), (s * 1.16, 2.5, z), (s * 1.03, 2.5, z)], 0.08, "relicbronze", 5, 0.5)
    for x, y0, y1, lean, big in ((0, 2.4, 3.98, 0, 1.05), (-0.86, 2.5, 3.6, -0.1, 0.95), (0.86, 2.5, 3.6, 0.1, 0.95)):
        long = y1 - y0
        blade = lambda f0, w0, f1, w1, f2, mat, q, t: q.hull([(x + lean * f + s * w, y0 + long * f, z + h) for f, w, th in ((f0, w0, t), (f1, w1, t), (f2, 0.012, 0.015)) for s in (-1, 1) for h in ((0,) if w > 0.02 else (-th, th))] + [(x + lean * f, y0 + long * f, z + h) for f, th in ((f0, t), (f1, t * 1.1)) for h in (-th, th)], mat)
        p.pipe([(x, y0 - 0.1, z), (x + lean * 0.5, y0 + long * 0.42, z)], 0.1 * big, "relicgreen", 6)
        blade(0.28, 0.1 * big, 0.48, 0.19 * big, 0.86, "relicbronze", p, 0.085)
        for s in (-1, 1):  # Barbs.
            p.hull([(x + s * a * big, y0 + long * b, z + h) for a, b, h in ((0.12, 0.5, 0.04), (0.12, 0.5, -0.04), (0.1, 0.34, 0.04), (0.1, 0.34, -0.04), (0.3, 0.27, 0))], "relicgreen")
        blade(0.56, 0.17 * big, 0.68, 0.16 * big, 1.0, "white", g, 0.1)
    # What the sea has added.
    for y in (-1.2, -0.98):
        shells(p, (0.105, y, z + 0.09), (0.8, 0, 0.7), rng, 3, 0.075)
    shells(p, (-0.105, 0.72, z + 0.1), (-0.8, 0, 0.8), rng, 3, 0.07)
    shells(p, (0.3, 2.24, z + 0.13), (0.1, 0, 1), rng, 4, 0.08)
    for x, y, long, w in ((0.05, 1.03, 0.62, 0.09), (-0.08, 1.0, 0.4, 0.07)):
        rows = []
        for i in range(5):
            t = i / 4
            q = Vector((x + 0.09 * math.sin(t * 5 + x * 20), y - 0.12 * t + 0.05 * math.sin(t * 7), z - 0.2 - long * t))
            k = w * (1 - 0.8 * t)
            rows.append([q + Vector((-k, 0, 0)), q + Vector((0, 0.025, 0)), q + Vector((k, 0, 0)), q - Vector((0, 0.025, 0))])
        p.loft(rows, "moss", smooth=True)
    return [p, g]


def relic_raygun():
    """Nobody made this. It was cut from something that was still growing, and it still watches."""
    p, g = kit("RayGun")
    z = 0.86
    # What the hand closes on: a hooked bone, the same size as the other grips.
    limb(p, [(0, 0.06, 0.5), (0, 0.04, 0.2), (0, -0.05, -0.12), (0, -0.16, -0.42), (0, -0.1, -0.66), (0, 0.08, -0.74)], [(0.16, 0.24), (0.14, 0.2), (0.15, 0.22), (0.14, 0.2), (0.1, 0.13), (0.03, 0.04)], "alienflesh", 7, up=(0, 1, 0))
    for q in (0.02, -0.18, -0.38):
        p.lathe([(0.12, -0.05), (0.2, 0), (0.12, 0.05)], (0, -0.04 + q * 0.27, q), "alienbone", 7, rot=(-12, 0, 0), caps=False)
    p.pipe([(0, 0.2, 0.3), (0, 0.44, 0.16), (0, 0.5, 0.0)], 0.05, "alienbone", 5, 0.3)
    # The body, and the tail that curls over it like a fern.
    line = [((0, 1.0, z), 0.3), ((0, 0.72, z), 0.42), ((0, 0.38, z - 0.01), 0.55), ((0, 0.0, z - 0.02), 0.6), ((0, -0.4, z), 0.55), ((0, -0.76, z + 0.1), 0.45), ((0, -1.02, z + 0.34), 0.35), ((0, -1.06, z + 0.66), 0.27), ((0, -0.88, z + 0.9), 0.21), ((0, -0.62, z + 0.94), 0.16), ((0, -0.46, z + 0.78), 0.12), ((0, -0.54, z + 0.62), 0.08)]
    limb(p, [a for a, _ in line], [(w, w) for _, w in line], "alienflesh", 11, up=(1, 0, 0))
    # Shells over it, each tucked beneath the next, from the neck to the curl.
    for i, k in enumerate((1, 2, 3, 4, 5, 6, 7)):
        (a, ra), (b, rb) = line[k], line[k + 1]
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        n = d.cross(Vector((1, 0, 0))).normalized()
        n = n if (n.z > 0 or k > 5) else -n
        rows = []
        for t, r in ((-0.12, ra * 0.92), (-0.1, ra + 0.085), (0.45, (ra + rb) / 2 + 0.075), (1.06, rb + 0.0)):
            q = a.lerp(b, t)
            rows.append([q + (Vector((1, 0, 0)) * math.cos(m) + n * math.sin(m)) * r for m in (math.radians(-38 + 256 * j / 9) for j in range(10))])
        under = [[q + (a.lerp(b, 0.5) - q).normalized() * 0.09 for q in row] for row in rows[1:]]
        p.loft([row + inner[::-1] for row, inner in zip(rows[1:], under)], "alienhull", smooth=True)
    # A row of thorns down the back.
    for y, h, zz in ((0.62, 0.17, 0.48), (0.24, 0.25, 0.62), (-0.18, 0.28, 0.65), (-0.56, 0.24, 0.62)):
        p.hull([(x, y + d, z + zz - 0.05) for x in (-0.06, 0.06) for d in (-0.13, 0.11)] + [(0, y - 0.2, z + zz + h)], "alienbone")
    # Three ribbed rings, each bigger than the last, then a mouth like a flower's.
    ahead(p, [(0.27, 0.8), (0.21, 1.1), (0.2, 1.5), (0.24, 1.66)], (0, 0, z), "alienflesh", 11)
    for y, r in ((1.02, 0.36), (1.26, 0.41), (1.5, 0.47)):
        ahead(p, [(0.2, -0.1), (r - 0.04, -0.075), (r, 0.0), (r - 0.06, 0.06), (0.2, 0.07)], (0, y, z), "alienbone", 11, caps=False)
        for k in range(5):
            a = math.tau * (k + 0.25) / 5
            u = Vector((math.cos(a), 0, math.sin(a)))
            q = Vector((0, y, z)) + u * (r - 0.03)
            v = Vector((-u.z, 0, u.x))
            p.hull([q + v * 0.05, q - v * 0.05, q + Vector((0, 0.06, 0)), q - Vector((0, 0.08, 0)), q + u * 0.13 - Vector((0, 0.08, 0))], "alienhull")
    ahead(p, [(0.22, 1.56), (0.34, 1.64), (0.47, 1.8), (0.54, 1.98), (0.5, 2.0), (0.42, 1.84), (0.28, 1.72)], (0, 0, z), "alienhull", 12, caps=False)
    for k in range(6):
        a = math.tau * (k + 0.5) / 6
        u = Vector((math.cos(a), 0, math.sin(a)))
        v = Vector((-u.z, 0, u.x))
        c = Vector((0, 0, z))
        p.hull([c + u * r + v * w + Vector((0, y, 0)) for r, w, y in ((0.36, 0.09, 1.62), (0.36, -0.09, 1.62), (0.55, 0.12, 1.86), (0.55, -0.12, 1.86), (0.46, 0.1, 1.88), (0.46, -0.1, 1.88), (0.6, 0, 2.14))], "alienbone")
    facing(ahead(g, [(0.455, 1.96), (0.36, 1.84), (0.24, 1.76), (0.1, 1.74), (0, 1.84)], (0, 0, z), "white", 12, caps=False), (0, 1, 0))
    # The eye. It lies along the side, and the slit in it follows you.
    for s in (-1, 1):
        c = Vector((s * 0.6, 0.1, z + 0.1))
        n = Vector((s, 0.05, 0.18)).normalized()
        u = Vector((0, 1, -0.1)).normalized()
        v = n.cross(u).normalized()
        v = v if v.z > 0 else -v
        rim = lambda grow, out_: [c + u * (0.44 * grow * math.cos(t)) + v * (0.2 * grow * math.sin(t) * (1 if abs(math.cos(t)) < 0.8 else 0.72)) + n * out_ for t in (math.tau * i / 12 for i in range(12))]
        p.loft([rim(1.0, -0.12), rim(1.32, -0.02), rim(1.24, 0.12), rim(0.98, 0.09), rim(0.94, -0.02)], "alienbone", smooth=True, caps=(False, False))
        g.hull(rim(1.0, 0.0) + rim(0.55, 0.13) + [c + n * 0.15], "white")
        p.hull([c + u * a + v * b + n * o for a, b, o in ((0.0, 0.17, 0.1), (0.0, -0.17, 0.1), (0.055, 0, 0.19), (-0.055, 0, 0.19), (0.04, 0.09, 0.17), (-0.04, 0.09, 0.17), (0.04, -0.09, 0.17), (-0.04, -0.09, 0.17), (0, 0, 0.0))], "alienhull")
    # Cords underneath, from the belly to the mouth.
    for x, r in ((-0.16, 0.05), (0.02, 0.065), (0.19, 0.045)):
        p.pipe([(x, 0.3, z - 0.54), (x * 1.5, 0.72, z - 0.56), (x * 1.7, 1.14, z - 0.5), (x * 1.6, 1.62, z - 0.34)], r, "alienflesh", 5)
    return [p, g]


# -- at the shoulder -----------------------------------------------------------------
def dented(ob, at, r, deep):
    """Knocks a dent into what was just made."""
    at = Vector(at)
    for v in ob.data.vertices:
        d = (v.co - at).length
        if d < r:
            v.co -= at.normalized() * deep * (1 - (d / r) ** 2)
    return ob


def relic_helper_guardian():
    """A head with nobody under it. It woke when the hatch was opened, and has been pleased ever since."""
    p, g = kit("HelperGuardian")
    rng = random.Random(6)
    # The skull: boiler plate, a riveted belt, and the brim of the same hat the big one wears.
    p.lathe([(2.2, -0.62), (2.34, -0.1), (2.3, 0.6), (2.02, 1.3), (1.5, 1.75)], (0, 0, 0), "ironpaint", 16)
    p.lathe([(2.0, -0.6), (2.1, -0.86), (2.42, -0.8), (2.42, -0.44), (2.1, -0.38)], (0, 0, 0), "irondark", 16, caps=False)
    rivets(p, (0, 0, -0.62), (0, 0, 1), 2.4, 16, 0.12, start=math.pi / 16, mat="iron")
    p.lathe([(1.7, 1.42), (2.62, 1.36), (2.66, 1.56), (1.5, 2.02), (0.66, 2.42), (0.6, 2.62), (0, 2.66)], (0, 0, 0), "ironpaint", 16)
    p.lathe([(1.4, 1.8), (1.72, 1.9), (1.66, 2.02), (1.2, 2.16)], (0, 0, 0), "iron", 16)
    # The jaw hangs a little to one side, and somebody has kicked it.
    mark = len(p.parts)
    jaw = p.lathe([(2.16, 0), (2.2, -0.42), (1.96, -0.98), (1.4, -1.42), (0.7, -1.6), (0, -1.62)], (0, 0, 0), "iron", 16)
    dented(jaw, (1.45, 1.35, -0.62), 1.15, 0.5)
    p.lathe([(1.9, 0.1), (1.9, -0.1), (2.3, -0.08), (2.3, 0.1), (1.9, 0.12)], (0, 0, 0), "irondark", 16, caps=False)
    for k in range(5):  # A grate for a grin, one bar short.
        a = math.radians(66 + 12 * k)
        if k != 3:
            q = Vector((2.08 * math.cos(a), 2.08 * math.sin(a), -0.62))
            p.box((0.16, 0.26, 0.72), q, "irondark", rot=(-24, 0, math.degrees(a) - 90), bevel=0)
    p.box((0.72, 0.1, 0.5), (-1.42, 1.32, -0.62), "coralgold", rot=(20, 0, 47), bevel=0.02)  # A patch.
    studs(p, [(-1.7, 1.14, -0.5), (-1.26, 1.56, -0.5)], (-0.7, 0.7, -0.2), 0.07, "irondark")
    since(p, mark, Matrix.Translation((0.08, 0.1, -1.02)) @ Matrix.Rotation(math.radians(5), 4, "Y") @ Matrix.Rotation(math.radians(-5), 4, "X"))
    p.lathe([(1.98, -1.3), (1.98, -0.7)], (0, 0, 0), "socket", 12)
    # One eye, far too big for it.
    ez = 0.42
    ahead(p, [(1.5, 1.0), (1.62, 1.1), (1.62, 2.3), (1.5, 2.46), (1.27, 2.46), (1.2, 2.2)], (0, 0.36, ez), "coralgold", 18, caps=False)
    ahead(p, [(1.62, 1.72), (1.76, 1.88), (1.62, 2.06)], (0, 0.36, ez), "irondark", 18, caps=False)
    facing(ahead(g, [(1.28, 2.26), (1.05, 2.42), (0.6, 2.53), (0, 2.58)], (0, 0.36, ez), "white", 18, caps=False), (0, 1, 0))
    ahead(p, [(0.5, 2.44), (0.48, 2.6), (0, 2.64)], (0, 0.36, ez + 0.06), "socket", 12)
    ahead(g, [(0.15, 2.58), (0.13, 2.68), (0, 2.69)], (0.17, 0.36, ez + 0.25), "white", 8)
    for k in range(6):
        a = math.tau * (k + 0.5) / 6
        p.lathe([(0.12, 0), (0, 0.1)], (1.4 * math.cos(a), 2.81, ez + 1.4 * math.sin(a)), "irondark", 4, rot=(-90, 0, 0), smooth=False, caps=False)
    # The lid over it, cocked: it is always about to ask something.
    rows = []
    for k in range(9):
        a = math.radians(-74 + 148 * k / 8 + 11)
        u = Vector((math.sin(a), 0, math.cos(a)))
        o = Vector((0, 0.36, ez))
        far = 2.98 - 0.42 * (abs(k - 4) / 4) ** 2
        rows.append([o + u * r + Vector((0, y, 0)) for r, y in ((1.66, 2.0), (1.76, far), (1.64, far + 0.02), (1.54, 2.0))])
    p.loft(rows, "ironpaint")
    # Ears: a bolt on each side. One has grown a gun, the other a chimney.
    for s in (-1, 1):
        p.lathe([(0.86, -0.3), (0.86, 0.2), (0.7, 0.32), (0, 0.34)], (s * 2.24, -0.1, 0.1), "irondark", 10, rot=(0, 90 * s, 0))
        p.lathe([(0.42, 0.3), (0.42, 0.62), (0.3, 0.7), (0, 0.7)], (s * 2.24, -0.1, 0.1), "coralgold", 6, rot=(0, 90 * s, 0), smooth=False)
    ahead(p, [(0.24, 0.0), (0.34, 0.1), (0.34, 0.7), (0.26, 0.78), (0.26, 1.6), (0.36, 1.68), (0.36, 1.96), (0.28, 2.0), (0, 1.7)], (2.76, 0.0, -0.36), "iron", 9)
    p.box((0.3, 0.5, 0.5), (2.6, 0.4, -0.2), "irondark", bevel=0)
    p.pipe([(-2.5, -0.5, 0.3), (-2.72, -0.8, 0.55), (-2.78, -0.92, 1.0), (-2.86, -1.0, 1.75)], 0.23, "iron", 8)
    p.lathe([(0.2, -0.1), (0.36, -0.06), (0.36, 0.1), (0.24, 0.12), (0.2, -0.05), (0, -0.05)], (-2.87, -1.01, 1.78), "irondark", 8, caps=False)
    # The propeller on its cap, on a mast that is not quite straight.
    m = Matrix.Translation((0, 0, 2.58)) @ Matrix.Rotation(math.radians(6), 4, "Y")
    mark = len(p.parts)
    p.lathe([(0.3, 0), (0.24, 0.16), (0.12, 0.2), (0.12, 0.62), (0.3, 0.64), (0.34, 0.84), (0.2, 1.02), (0, 1.08)], (0, 0, 0), "coralgold", 9)
    for k in range(3):
        a = math.tau * k / 3 + 0.35
        way, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        droop = -0.22 if k == 1 else 0.0
        p.loft([[way * d + side * w * f + Vector((0, 0, 0.74 + h * w * f + o + droop * (d / 2.7) ** 2)) for f, o in ((-1, 0), (0, 0.045), (1, 0), (0, -0.045))] for d, w, h in ((0.2, 0.16, 0.5), (0.8, 0.34, 0.45), (2.0, 0.42, 0.3), (2.6, 0.3, 0.25))], "iron")
        p.loft([[way * d + side * w * f + Vector((0, 0, 0.74 + h * w * f + o + droop * (d / 2.7) ** 2)) for f, o in ((-1, 0), (0, 0.07), (1, 0), (0, -0.07))] for d, w, h in ((2.24, 0.42, 0.28), (2.72, 0.28, 0.25))], "yellow")
    since(p, mark, m)
    # Moss, a fern, and one flower that it is proud of.
    for x, y, zz, r in ((-1.15, -0.55, 1.98, 1.05), (-1.9, 0.35, 1.58, 0.75), (-0.55, -1.5, 1.8, 0.95), (1.45, -1.3, 1.62, 0.7)):
        tuft(p, (x, y, zz), r, "moss", rng, 0.45)
    for k in range(4):
        a = 2.2 + k * 0.75
        q = Vector((-1.25, -0.4, 2.2))
        w = Vector((math.cos(a), math.sin(a), 0))
        p.hull([q + w * 0.05, q + w * 0.4 + Vector((-w.y, w.x, 0)) * 0.13 + Vector((0, 0, 0.42)), q + w * 0.4 - Vector((-w.y, w.x, 0)) * 0.13 + Vector((0, 0, 0.42)), q + w * 0.85 + Vector((0, 0, 0.3)), q + w * 0.4 + Vector((0, 0, 0.34))], "leaf")
    # The neck it once had, and two wires.
    p.lathe([(1.0, -2.5), (1.15, -2.9), (0.9, -3.0), (0.8, -2.8), (0, -2.7)], (0.1, 0, 0), "irondark", 10, caps=False)
    for x, y, dx, mat in ((0.35, 0.2, 0.3, "coralgold"), (-0.3, -0.2, -0.25, "socket"), (0.1, -0.4, 0.05, "socket")):
        p.pipe([(x, y, -2.6), (x + dx * 0.4, y, -3.0), (x + dx * 1.4, y - 0.1, -3.3 - abs(dx))], 0.09, mat, 5, 0.7)
    return [p, g]


def relic_helper_ray():
    """A clockwork manta, cast for a sea king's child. It flies in water, and does not mind air."""
    p, g = kit("HelperRay")
    rng = random.Random(9)
    # Each wing is three plates that slide one beneath another, lifted as if in the middle of a beat.
    wing = [(0.0, 1.75, -1.75, 0.0, 0.62), (0.9, 1.62, -1.6, 0.04, 0.6), (1.7, 1.12, -1.34, 0.24, 0.42), (2.5, 0.42, -1.16, 0.66, 0.28), (3.05, -0.3, -1.12, 1.12, 0.17), (3.4, -0.92, -1.22, 1.5, 0.07)]
    def at(x):
        return lerp_line(wing, x)
    def plate(x0, x1, s, mat, lift):
        rows = []
        for i in range(3):
            x = x0 + (x1 - x0) * i / 2
            y0, y1, zz, t = at(x)
            k = lift * (1 - i / 2)
            rows.append((s * x, y0 + k, y1 - k, zz + k * 0.4, t + k * 1.1, 0.0))
        aerofoil(p, rows, mat)
    for s in (-1, 1):
        for x0, x1, mat, lift in ((0.7, 1.85, "relicgreen", 0.1), (1.7, 2.62, "relicgreen", 0.08), (2.5, 3.4, "relicgreen", 0.06)):
            plate(x0, x1, s, mat, lift)
        for x in (1.72, 2.52):  # A bronze rib where two plates meet.
            y0, y1, zz, t = at(x)
            c = y0 - y1
            p.pipe([(s * x, y0 + 0.14, zz + 0.02), (s * x, y0 - c * 0.14, zz + t * 0.62 + 0.05), (s * x, y0 - c * 0.45, zz + t * 0.66 + 0.06), (s * x, y0 - c * 0.78, zz + t * 0.3 + 0.04), (s * x, y1 - 0.2, zz)], 0.085, "relicbronze", 5, 0.7)
        # The leading edge, and the curl at the tip.
        p.pipe([(s * x, at(x)[0] + 0.05, at(x)[2]) for x in (0.8, 1.3, 1.75, 2.2, 2.65, 3.05, 3.35)] + [(s * 3.5, -1.0, 1.72), (s * 3.42, -1.3, 1.86)], 0.11, "relicbronze", 5, 0.5)
        # Long grooves inlaid with bronze, running with the water.
        for x0, x1, f in ((0.98, 1.62, 0.36), (0.98, 1.62, 0.64), (1.82, 2.44, 0.5), (2.62, 3.1, 0.5)):
            pts = []
            for i in range(4):
                x = x0 + (x1 - x0) * i / 3
                y0, y1, zz, t = at(x)
                pts.append((s * x, y0 - (y0 - y1) * (f + 0.05 * math.sin(math.pi * i / 3)), zz + t * 0.6 + 0.05))
            p.pipe(pts, 0.05, "relicbronze", 3, 0.4)
    # The body: a long low dome, with a keel plate that carries the spots.
    ball(p, (0, 0, 0), 1.0, "relicgreen", 14, 7, (1.18, 1.98, 0.86), way=(0, 1, 0))
    p.lathe([(1.0, -0.06), (1.09, 0), (1.0, 0.06)], (0, 0, 0), "relicbronze", 18, caps=False).data.transform(Matrix.Translation((0, 0, -0.02)) @ Matrix.Diagonal((1.13, 1.88, 1.6, 1)))
    top = lambda y: 0.86 * math.sqrt(max(0.0, 1 - (y / 1.98) ** 2))
    ys = [1.0, 0.56, 0.12, -0.34, -0.82, -1.3]
    p.loft([[(s * w, y, top(y) * 0.985 + h) for s, w, h in ((-1, k, -0.1), (-1, k * 0.7, 0.09), (1, k * 0.7, 0.09), (1, k, -0.1))] for y, k in ((1.35, 0.14), (1.0, 0.33), (0.1, 0.36), (-0.8, 0.3), (-1.6, 0.17))], "relicbronze")
    for i, y in enumerate(ys):
        r = 0.21 - 0.02 * i
        slope = turned((0, y / 1.98 ** 2 * 0.86 / max(0.25, top(y)) * 0.86, 1))
        q = (0, y, top(y) + 0.06)
        p.lathe([(r + 0.1, -0.05), (r + 0.06, 0.09), (r - 0.03, 0.03)], q, "relicgreen", 8, rot=slope, caps=False)
        g.lathe([(r, 0.0), (r * 0.8, 0.1), (0, 0.15)], q, "white", 8, rot=slope, caps=False)
    # Two big eyes on the corners of the head, set to be seen from above and from the front.
    for s in (-1, 1):
        c = Vector((s * 0.86, 1.5, 0.42))
        n = Vector((s * 0.42, 0.8, 0.42)).normalized()
        p.lathe([(0.36, -0.42), (0.5, -0.12), (0.49, 0.2)], c, "relicgreen", 10, rot=turned(n))
        p.lathe([(0.42, 0.14), (0.54, 0.22), (0.4, 0.38), (0.36, 0.2)], c, "relicbronze", 12, rot=turned(n), caps=False)
        g.lathe([(0.42, 0.22), (0.36, 0.42), (0.2, 0.53), (0, 0.56)], c, "white", 12, rot=turned(n))
        look = (n + Vector((-s * 0.22, 0.12, 0.02))).normalized()
        p.lathe([(0.17, 0.47), (0.15, 0.6), (0, 0.63)], c, "socket", 8, rot=turned(look))
        # A lid: half shut, and so rather pleased with itself.
        up_ = (Vector((0, 0, 1)) - n * n.z).normalized()
        side = n.cross(up_)
        rows = []
        for k in range(7):
            a = math.radians(-80 + 160 * k / 6)
            u = up_ * math.cos(a) + side * math.sin(a)
            rows.append([c + u * r + n * d for r, d in ((0.5, 0.14), (0.54, 0.4), (0.4, 0.52), (0.42, 0.3))])
        p.loft(rows, "relicgreen", smooth=True)
        # The horns of a manta, curled at the ends.
        limb(p, [(s * 0.62, 1.62, -0.08), (s * 0.74, 2.1, -0.16), (s * 0.7, 2.5, -0.12), (s * 0.5, 2.72, 0.06), (s * 0.36, 2.62, 0.2)], [(0.14, 0.26), (0.13, 0.27), (0.11, 0.22), (0.09, 0.15), (0.05, 0.07)], "relicbronze", 6)
    # The smile.
    p.pipe([(-0.66, 1.72, 0.06), (-0.46, 1.86, -0.12), (0, 1.98, -0.22), (0.46, 1.86, -0.12), (0.66, 1.72, 0.06)], 0.07, "socket", 5)
    # The tail: links that grow smaller, and a fluke.
    line = [Vector(q) for q in ((0, -1.8, 0.05), (0, -2.15, 0.08), (0.05, -2.5, 0.16), (0.14, -2.84, 0.3), (0.26, -3.16, 0.5))]
    for i, (a, b) in enumerate(zip(line, line[1:])):
        r = 0.27 - 0.045 * i
        p.lathe([(r * 0.6, 0), (r, 0.08), (r * 0.8, (b - a).length * 0.86), (r * 0.5, (b - a).length)], a, "relicgreen" if i % 2 else "relicbronze", 6, rot=turned(b - a))
    e = line[-1]
    for s in (-1, 1):
        p.hull([e + Vector(q) for q in ((0, 0.1, 0.05), (0, 0.1, -0.05), (s * 0.5, -0.34, 0.06), (s * 0.56, -0.5, 0.05), (s * 0.12, -0.26, 0.04), (0, -0.16, 0))], "relicgreen")
    # Beneath: a small gun, a wind-up key it no longer needs, and what lives there now.
    ahead(p, [(0.16, 0.2), (0.24, 0.3), (0.24, 0.8), (0.15, 0.88), (0.15, 1.5), (0.23, 1.6), (0.21, 1.78), (0, 1.6)], (0, 0, -0.98), "relicbronze", 7)
    p.box((0.2, 0.6, 0.36), (0, 0.5, -0.78), "relicdeep", bevel=0)
    shells(p, (-1.02, -0.72, 0.5), (-0.4, -0.3, 1), rng, 5, 0.13)
    shells(p, (2.0, -0.55, 0.58), (0, 0, 1), rng, 4, 0.11)
    return [p, g]


def relic_helper_pod():
    """It hatched, looked round, and chose somebody."""
    p, g = kit("HelperPod")
    rng = random.Random(15)
    tall = [(-1.7, 0.6), (-1.35, 1.3), (-0.8, 1.86), (-0.1, 2.12), (0.7, 1.98), (1.5, 1.5), (2.2, 0.92), (2.8, 0.36), (3.0, 0.1)]
    def at(deg, zz, grow=0.0):
        r = lerp_line(tall, zz)[0] + grow
        a = math.radians(deg)
        lean = 0.10 * max(0, zz) ** 2 * 0.5
        return Vector((r * math.cos(a), r * math.sin(a) * 1.04 - lean, zz))
    p.lathe([(r * 0.94, zz) for zz, r in tall[:-2]], (0, 0, 0), "alienflesh", 13)
    # Wing-cases: one each side and one behind, open a finger's width, so that light comes out between.
    def case(a0, a1, z0, z1, lift, mat="alienhull", n=6, m=6, flare=0.16):
        out_, in_ = [], []
        for i in range(m + 1):
            zz = z1 + (z0 - z1) * i / m
            pinch = 0.16 + 0.84 * math.sin(math.pi * min(1, 0.14 + 0.62 * i / m))
            mid_, half_ = (a0 + a1) / 2, (a1 - a0) / 2 * min(1, pinch * 1.02)
            k = lift + flare * (i / m) ** 2 + 0.09 * (i % 2)
            out_.append([at(mid_ + half_ * (2 * j / n - 1), zz, k + 0.12 * math.cos(math.pi * (j / n - 0.5))) for j in range(n + 1)])
            in_.append([at(mid_ + half_ * 0.98 * (2 * j / n - 1), zz, k - 0.1) for j in range(n + 1)])
        p.loft([a + [b[-1], b[n // 2], b[0]] for a, b in zip(out_, in_)], mat)
        return out_
    for a0, a1 in ((-28, 62), (118, 208), (218, 322)):
        rows = case(a0, a1, -1.25, 2.75, 0.1)
        for i, j, w in ((3, 1, 0.14), (3, 5, 0.17), (5, 1, 0.18), (5, 5, 0.13)):  # Pale warts, as a toad has.
            q = rows[i][j]
            p.lathe([(w, -0.06), (w * 0.8, 0.05), (0, 0.09)], q, "alienbone", 5, rot=turned((q.x, q.y, 0.15 * q.z)), caps=False)
        # A ridge down the middle of each, and a hooked hem.
        p.pipe([rows[i][3] + (rows[i][3] - Vector((0, rows[i][3].y * 0.0, rows[i][3].z))).normalized() * 0.03 for i in range(1, 7)], 0.09, "alienbone", 5, 1.5)
        for j in (1, 3, 5):
            q = rows[-1][j]
            u = Vector((q.x, q.y, 0)).normalized()
            v = Vector((-u.y, u.x, 0))
            p.hull([q + v * 0.16 + Vector((0, 0, 0.16)), q - v * 0.16 + Vector((0, 0, 0.16)), q - u * 0.14, q + u * 0.06, q + u * 0.22 - Vector((0, 0, 0.42 if j == 3 else 0.28))], "alienbone")
    # Light in the seams.
    for a, z0, z1 in ((213, -1.2, 2.5), (327, -1.2, 2.5), (90, 1.4, 2.5)):
        g.pipe([at(a, z0 + (z1 - z0) * i / 6, 0.03) for i in range(7)], 0.1, "white", 3)
    for k in range(7):  # And in a ring of pores under the hem.
        a = 360 * (k + 0.75) / 7
        if not 55 < a < 125:
            q = at(a, -1.28, 0.0)
            ball(g, q, 0.1, "white", 5, 3)
    # A crest of three horns where the cases meet.
    for a, h in ((90, 0.5), (210, 0.85), (330, 0.85)):
        q = at(a, 2.2, 0.0)
        u = Vector((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        p.pipe([q - Vector((0, 0, 0.2)), q + u * 0.22 + Vector((0, 0, h * 0.5)), q + u * (0.5 if a > 90 else 0.1) + Vector((0, 0, h))], 0.15, "alienbone", 5, 0.15)
    # The eye: most of its face.
    c = Vector((0, 1.62, 0.28))
    n_ = Vector((0, 1, 0.06)).normalized()
    m = turned(n_)
    p.lathe([(0.9, -0.3), (1.2, 0.0), (1.22, 0.24), (1.02, 0.42), (0.88, 0.3)], c, "alienbone", 16, rot=m, caps=False)
    g.lathe([(0.9, 0.12), (0.82, 0.42), (0.52, 0.66), (0, 0.76)], c, "white", 16, rot=m)
    p.lathe([(0.36, 0.62), (0.34, 0.76), (0.18, 0.84), (0, 0.86)], c + Vector((0, 0, 0.02)), "alienhull", 10, rot=m)
    g.lathe([(0.12, 0.78), (0.1, 0.88), (0, 0.9)], c + Vector((0.14, 0, 0.2)), "white", 7, rot=m)
    for up_, reach in ((1, 0.52), (-1, 0.24)):  # Lids above and below, soft and a little sleepy.
        rows = []
        for k in range(9):
            a = math.radians(-82 + 164 * k / 8)
            u = Vector((math.sin(a), 0, math.cos(a) * up_))
            cut = reach * math.cos(a) ** 0.8
            rows.append([c + u * 1.12 + n_ * 0.3, c + u * (1.06 - cut * 0.3) + n_ * (0.5 + cut * 0.35), c + u * (0.98 - cut) + n_ * (0.44 + cut * 0.66), c + u * (0.94 - cut * 0.8) + n_ * 0.34])
        p.loft(rows, "alienflesh", smooth=True)
    # Two feelers like brows; they do most of its talking.
    for s in (-1, 1):
        p.pipe([(s * 0.5, 1.62, 1.4), (s * 0.78, 2.1, 1.92), (s * 1.18, 2.3, 2.3), (s * 1.62, 2.2, 2.34)], 0.085, "alienbone", 5, 0.6)
        ball(p, (s * 1.66, 2.19, 2.34), 0.15, "alienflesh", 6, 4)
    # Three legs that hang and curl, ringed like a prawn's.
    for a, bend in ((90, 0.55), (212, 0.8), (328, 0.8)):
        u = Vector((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        v = Vector((-u.y, u.x, 0))
        pts = [u * 0.55 + Vector((0, 0, -1.4)), u * 0.95 + Vector((0, 0, -1.95)), u * 1.12 + v * 0.1 + Vector((0, 0, -2.6)), u * 0.98 + v * 0.2 + Vector((0, 0, -3.2)), u * (0.98 + bend * 0.45) + v * 0.24 + Vector((0, 0, -3.62)), u * (0.98 + bend) + v * 0.2 + Vector((0, 0, -3.5)), u * (0.95 + bend) + v * 0.12 + Vector((0, 0, -3.24))]
        limb(p, pts, [0.32, 0.27, 0.21, 0.17, 0.13, 0.09, 0.04], "alienflesh", 6, up=v)
        for i, r in ((1, 0.35), (2, 0.29), (3, 0.24)):
            d = (pts[i + 1] - pts[i - 1]).normalized()
            p.lathe([(r * 0.45, -0.12), (r, -0.04), (r * 0.45, 0.14)], pts[i], "alienhull", 6, rot=turned(-d), caps=False)
    return [p, g]


# -- over the spot -------------------------------------------------------------------
def relic_stone():
    """A spindle of old stone with a star cut through it. It hangs in the air, and says: here."""
    p, g = kit("RelicStone")
    rng = random.Random(77)
    c, n = 5.0, 40
    # A star has ten sides; four points to a side let the stone round it be knapped rough.
    corner = [(1.72 if k % 2 == 0 else 0.76, math.pi / 2 + math.tau * k / 10) for k in range(10)]
    corner = [Vector((r * math.cos(a), 0, r * math.sin(a))) for r, a in corner]
    star = [corner[k // 4].lerp(corner[(k // 4 + 1) % 10], (k % 4) / 4) for k in range(n)]
    outline = [(0.0, 9.0), (0.55, 8.35), (0.62, 7.95), (1.3, 7.7), (2.5, 6.3), (2.85, 5.0), (2.55, 3.6), (1.45, 2.25), (0.78, 1.85), (0.72, 1.4), (0.0, 0.0)]
    def rim(q):
        """Where a line from the star's middle through `q` leaves the stone."""
        d = q.normalized()
        s = 1 if d.x >= 0 else -1
        best = 9.0
        for (x0, z0), (x1, z1) in zip(outline, outline[1:]):
            ax, az, bx, bz = s * x0, z0 - c, s * x1, z1 - c
            den = d.x * (bz - az) - d.z * (bx - ax)
            if abs(den) < 1e-6:
                continue
            t = (ax * (bz - az) - az * (bx - ax)) / den
            u = (ax * d.z - az * d.x) / den
            if t > 0 and -1e-4 <= u <= 1.0001:
                best = min(best, t)
        return d * best
    edge = [rim(q) for q in star]
    rough = [[rng.uniform(-1, 1) for _ in range(n)] for _ in range(4)]
    def ring(f, y, jag, k):
        out_ = []
        for i in range(n):
            q = star[i].lerp(edge[i], f)
            q = q * (1 + jag * rough[k][i] / max(1.0, q.length))
            # Thin towards the two points, thick in the middle.
            thin = max(0.16, 1 - (abs(q.z) / 4.4) ** 1.7)
            out_.append((q, y * thin, i))
        return out_
    hole = 0.98
    for s in (-1, 1):
        rows = [[Vector((0, s * hole, c)) + q for q in star]]
        rows.append([Vector((0, s * (hole + 0.16), c)) + q * 1.0 for q in [star[i] + star[i].normalized() * 0.07 for i in range(n)]])
        rows.append([Vector((0, s * (hole + 0.14), c)) + star[i] + star[i].normalized() * 0.3 for i in range(n)])
        rows.append([Vector((0, s * (hole - 0.02), c)) + star[i] + star[i].normalized() * 0.36 for i in range(n)])
        # The star sits in a round boss, with one deep groove cut about it; outside that the stone was left as it broke.
        round_ = lambda r, y: [Vector((0, s * y, c)) + q.normalized() * r for q in star]
        groove = [round_(2.2, 0.9), round_(2.27, 0.72), round_(2.35, 0.72), round_(2.43, 0.93)]
        rim_ = [groove[-1]]
        for f, y, jag, k in ((0.4, 0.8, 0.22, 0), (0.75, 0.6, 0.24, 1)):
            row = []
            for i in range(n):
                q = star[i].normalized() * 2.45
                q = q.lerp(edge[i], f) * (1 + jag * rough[k][i] * min(1, (edge[i].length - 2.45) / 1.6) / 2.4)
                thin = max(0.2, 1 - (max(0, abs(q.z) - 1.2) / 3.5) ** 1.3)
                row.append(Vector((q.x, s * (y * thin + 0.09 * rough[2][(i * 3 + k) % n]), c + q.z)))
            rim_.append(row)
        rim_.append([Vector((q.x, s * yy, c + q.z)) for q, yy, i in ring(1.0, 0.34, 0.05, 3)])
        for lines, mat in ((rows + [groove[0]], "relicstone"), (groove, "relicband"), (rim_, "relicstone")):
            bm = bmesh.new()
            made = [[bm.verts.new(q) for q in row] for row in lines]
            for a, b in zip(made, made[1:]):
                for i in range(n):
                    j = (i + 1) % n
                    bm.faces.new((a[i], a[j], b[j], b[i]))
            facing(p.add(bm, mat, 0, False), (0, s, 0))
        if s < 0:
            rows_back = rim_[-1]
        else:
            rows_front = rim_[-1]
    bm = bmesh.new()  # The narrow edge that joins the two faces.
    a, b = [[bm.verts.new(q) for q in row] for row in (rows_back, rows_front)]
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[i], a[j], b[j], b[i]))
    outward(p.add(bm, "relicstone", 0, False), (0, 0, c))
    # The walls of the star are the light.
    bm = bmesh.new()
    a, b = [[bm.verts.new(q + Vector((0, y, c))) for q in corner] for y in (-hole, hole)]
    for i in range(10):
        j = (i + 1) % 10
        bm.faces.new((a[i], a[j], b[j], b[i]))
    ob = g.add(bm, "white", 0, False)
    outward(ob, (0, 0, c)).data.flip_normals()
    for s in (-1, 1):  # A tally up the two narrow edges, where hands have turned it.
        for zz in (3.3, 4.1, 4.9, 5.7, 6.5):
            e = rim(Vector((s * 1.0, 0, (zz - c) * 0.42)))
            u = Vector((e.x, 0, e.z)).normalized()
            q = Vector((e.x, 0, c + e.z))
            v = Vector((-u.z, 0, u.x))
            p.hull([q + v * a + Vector((0, b, 0)) + u * o for a, b, o in ((0.26, 0, 0.0), (-0.26, 0, 0.0), (0, 0.3, 0.0), (0, -0.3, 0.0), (0, 0, 0.17), (0, 0, -0.2))], "relicband")
    # Bands round the two necks, stepped, with a notch cut in every side.
    for zz, r, h, up_ in ((1.62, 0.92, 0.5, 1), (8.02, 0.78, 0.42, -1)):
        for d, k in ((0, 1.0), (up_ * h * 0.72, 1.22)):
            p.lathe([(r * k * 0.7, -h / 2), (r * k, -h / 2 + 0.06), (r * k * 0.97, h / 2 - 0.06), (r * k * 0.7, h / 2)], (0, 0, zz + d), "relicband" if d == 0 else "relicstone", 8, turn=math.pi / 8, smooth=False).data.transform(Matrix.Diagonal((1, 0.74, 1, 1)))
        for j in range(4):
            a = math.tau * j / 4
            q = Vector((math.cos(a) * r * 0.95, math.sin(a) * r * 0.7, zz))
            p.hull([q + Vector((0, 0, 0.17)), q - Vector((0, 0, 0.17)), q + Vector((-math.sin(a), math.cos(a), 0)) * 0.17, q - Vector((-math.sin(a), math.cos(a), 0)) * 0.17, q + Vector((math.cos(a), math.sin(a), 0)) * 0.12], "relicstone")
    return [p, g]


MAKERS["relics"] = (relic_railgun, relic_trident, relic_raygun, relic_helper_guardian, relic_helper_ray, relic_helper_pod, relic_stone)
DENSITY.update({"Railgun": 1.7, "Trident": 1.7, "RayGun": 1.8, "HelperGuardian": 0.95, "HelperRay": 1.0, "HelperPod": 1.0, "RelicStone": 0.75})
_before_the_prizes = moon_places


def moon_places(places):
    _before_the_prizes(places)
    places.update({"Railgun": (-5, 4, 1.4, 1, 60), "Trident": (0, 6, 1.4, 1, 60), "RayGun": (5, 6, 1.4, 1, 60), "HelperGuardian": (-9, -4, 4, 1, 0), "HelperRay": (0, -4, 4, 1, 0), "HelperPod": (9, -4, 4.4, 1, 0), "RelicStone": (0, -14, 1, 1, 0)})
