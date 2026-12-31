"""The works where a commander's machines are built, the airfields of the cities, helmets for the sea
floor and the moon, and what there is to find in the empty country between. Run by props.py:
SET=works, SET=airbase, SET=helmets and SET=finds.

Every one of these stands on its own origin, or hangs from it, or turns about it. Where parts
belong together the numbers are here once, by name, and the game has the same ones.
"""

MATS.update({
    # The machines' own paint: warmer than the lobby's white, and it has seen weather.
    "plate": ("ddd9cd", "7f8589", 0.5, 0.7, 0.7, "paint"),
    "cladding": ("c9c8bf", "8d8f8e", 0.62, 0.55, 0.75, "ribs"),
    "tarpaper": ("4b5057", "7f868c", 0.8, 0.5, 0.7, "ribs"),
    "socket": ("14161b", "2a2e36", 0.8, 0.2, 0.3, "paint"),
    "sockred": ("cf3f2e", "f2a08c", 0.85, 0.1, 0.35, "cloth"),
    "sockwhite": ("ece9df", "ffffff", 0.85, 0.1, 0.35, "cloth"),
    # The sea's concrete, a ship nobody here built, old bone, old stone and old iron.
    "bunker": ("8f9189", "c3c4b8", 0.9, 0.5, 0.85, "cut"),
    "barnacle": ("c9c3ad", "efead8", 0.85, 0.5, 0.8, "cloth"),
    "alienhull": ("2a2733", "8a80a6", 0.24, 0.75, 0.45, "cut"),
    "alienbone": ("5b5364", "a99fb8", 0.5, 0.5, 0.75, "hide"),
    "alienflesh": ("413049", "8b6f94", 0.45, 0.3, 0.7, "hide"),
    "oldbone": ("d8cdb0", "f6efd8", 0.72, 0.35, 0.8, "cloth"),
    "seastone": ("77877f", "b9c6b8", 0.88, 0.5, 0.85, "cut"),
    "seastonedark": ("55645f", "93a298", 0.9, 0.5, 0.85, "cut"),
    "iron": ("8a5a3e", "c08a5c", 0.88, 0.75, 0.75, "burnt"),
    "ironpaint": ("76806f", "9c5a38", 0.8, 0.85, 0.85, "paint"),
    "irondark": ("4a3a34", "9a5c3a", 0.9, 0.8, 0.7, "burnt"),
    "coral": ("c4574a", "eda184", 0.85, 0.4, 0.7, "cloth"),
    "coralgold": ("c9973f", "f0d490", 0.85, 0.4, 0.7, "cloth"),
    "moss": ("5f7d35", "a8bf62", 0.95, 0.5, 0.75, "cloth"),
    "airframe": ("a9aba4", "d9d8cf", 0.55, 0.7, 0.75, "paint"),
    "airframedark": ("7d8078", "b5b2a4", 0.65, 0.7, 0.8, "paint"),
})
# ---- end of materials


class Made(Prop):
    """A prop whose faces are looked at afresh before they are turned outwards: a piece that has been
    swung more than a quarter turn would otherwise come out inside out."""
    cost = {}

    def add(self, bm, mat, bevel=0.0, smooth=False):
        bm.normal_update()
        ob = super().add(bm, mat, bevel, smooth)
        if os.environ.get("COST"):  # Which line of this file spends the triangles.
            f = sys._getframe(1)
            while f and not f.f_code.co_name.startswith(("works_", "moon_", "air_", "helmet_", "find_", "sub_", "launch_", "relic_", "mood_")):
                f = f.f_back
            key = (self.name, f.f_lineno if f else 0)
            Made.cost[key] = Made.cost.get(key, 0) + sum(len(q.vertices) - 2 for q in ob.data.polygons)
        return ob

    def done(self):
        if os.environ.get("COST"):
            for (name, line), n in sorted(Made.cost.items(), key=lambda q: -q[1]):
                if name == self.name and n > 40:
                    print(f"COST {name}:{line} {n}")
        return super().done()


def kit(name):
    """A prop and its lit half."""
    return Made(name), Made(name + "_Glow")


def turned(way):
    """The turn, in degrees, that takes straight up to `way`."""
    return [math.degrees(a) for a in Vector(way).normalized().to_track_quat("Z", "Y").to_euler()]


def rod(p, a, b, r, mat, sides=8, r2=None, caps=True):
    """A straight round bar with flat ends."""
    a, b = Vector(a), Vector(b)
    return p.lathe([(r, 0), (r if r2 is None else r2, (b - a).length)], a, mat, sides, rot=turned(b - a), caps=caps)


def beam(p, a, b, wide, high, mat, bevel=0.0, up=(0, 0, 1), ends=True):
    """A square bar from one point to another: `high` is measured towards `up`. No `ends` where nobody sees them."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    side = d.cross(Vector(up))
    side = (side if side.length > 1e-4 else d.cross(Vector((0, 1, 0)))).normalized()
    top = side.cross(d)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    if not ends:
        bm.normal_update()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if abs(f.normal.y) > 0.5], context="FACES_ONLY")
    bm.transform(Matrix.Translation((a + b) / 2) @ Matrix((side * wide, d * (b - a).length, top * high)).transposed().to_4x4())
    return p.add(bm, mat, bevel)


def prism(p, outline, lo, hi, mat, axis="y", bevel=0.0):
    """Any flat outline, given a thickness from `lo` to `hi` along an axis. The other two run in order x, y, z."""
    at = {"x": lambda u, v, w: (w, u, v), "y": lambda u, v, w: (u, w, v), "z": lambda u, v, w: (u, v, w)}[axis]
    return p.loft([[at(u, v, w) for u, v in outline] for w in (lo, hi)], mat, bevel)


def pane(p, points, mat, way):
    """A single sheet that is only there from one side: the side `way` points to."""
    bm = bmesh.new()
    face = bm.faces.new([bm.verts.new(q) for q in points])
    bm.normal_update()
    turn = face.normal.dot(Vector(way)) < 0
    ob = p.add(bm, mat)
    if ob.data.polygons[0].normal.dot(Vector(way)) < 0:
        ob.data.polygons[0].flip()
    return ob


def bolts(p, spots, way, r=0.3, mat="steel", high=None, sides=5):
    """Rivet heads: blunt cones, no more than a few sides each."""
    rot = turned(way)
    for at in spots:
        p.lathe([(r, 0), (r * 0.62, high or r * 0.6), (0, high or r * 0.6)], at, mat, sides, rot=rot, smooth=False, caps=False)


def outward(ob, centre=None, axis=None):
    """Turns the faces of an open sheet away from a point, or from a line along an axis."""
    c = Vector(centre or (0, 0, 0))
    for f in ob.data.polygons:
        d = f.center - c
        if axis is not None:
            d[axis] = 0
        if f.normal.dot(d) < 0:
            f.flip()
    return ob


def facing(ob, way):
    """An open disc or cap has no inside to tell which way is out: this says it."""
    way = Vector(way)
    if sum((f.normal * f.area for f in ob.data.polygons), Vector()).dot(way) < 0:
        ob.data.flip_normals()
    return ob


def helix(p, at, r, thick, high, turns, mat, sides=4, steps=9, rot=(0, 0, 0)):
    """A coil spring."""
    m = Matrix.Translation(at) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
    n = round(turns * steps)
    p.pipe([m @ Vector((r * math.cos(i * math.tau / steps), r * math.sin(i * math.tau / steps), high * i / n)) for i in range(n + 1)], thick, mat, sides)


def gear(p, at, r, thick, teeth, mat, rot=(0, 0, 0), hub=True):
    """A cog, cut square."""
    m = Matrix.Translation(at) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
    ring = []
    for i in range(teeth):
        for k, q in ((0.0, 0.76), (0.18, 1.0), (0.52, 1.0)):
            a = (i + k) * math.tau / teeth
            ring.append((r * q * math.cos(a), r * q * math.sin(a)))
    p.loft([[m @ Vector((x, y, z)) for x, y in ring] for z in (-thick / 2, thick / 2)], mat)
    if hub:
        p.lathe([(r * 0.3, thick * 0.4), (r * 0.26, thick * 0.9), (0, thick * 0.7)], at, "socket", 6, rot=rot, caps=False)


def chain(p, a, b, link, mat="steel", thick=0.2):
    """Links turned one across the other, each no more than a slab: it is the turning that says chain."""
    a, b = Vector(a), Vector(b)
    n = max(2, round((b - a).length / link))
    turn = Euler([math.radians(t) for t in turned(b - a)]).to_matrix().to_4x4()
    for i in range(n):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        bm.transform(Matrix.Translation(a.lerp(b, (i + 0.5) / n)) @ turn @ Matrix.Rotation(math.pi / 2 * (i % 2), 4, "Z") @ Matrix.Diagonal((link * 0.62, thick, (b - a).length / n * 1.16, 1)))
        p.add(bm, mat)


def lamp_bay(p, g, x, y, z, r=1.5):
    """A big lamp that hangs under a roof and shines down."""
    p.lathe([(r * 0.3, 0.9), (r * 0.42, 0.2), (r, -0.7), (r, -1.0)], (x, y, z), "gun", 8, caps=False)
    facing(g.lathe([(0, -1.12), (r, -0.98)], (x, y, z), "white", 8, caps=False), (0, 0, -1))


# ---- the works -------------------------------------------------------------------
# The mouth is 54 wide and 25 high in both halls. Two rails for the hoist run from side to side.
WORKS_MOUTH = (27.0, 25.0)
WORKS_RAILS = (1.8, 8.2, 27.0)  # y of the one, y of the other, height of their undersides


def works_floor(p, x, y0, y1, slab, mat="concrete"):
    """A slab with the lines painted on it that say where nobody is to stand."""
    p.box((x * 2, y1 - y0, slab), (0, (y0 + y1) / 2, slab / 2), mat, bevel=0)
    z = slab + 0.03
    for s in (-1, 1):
        for a, b, m in ((11.2, 12.4, "hazard"), (24.4, 25.0, "yellow")):
            pane(p, [(s * a, y0 + 2, z), (s * b, y0 + 2, z), (s * b, y1 - 0.4, z), (s * a, y1 - 0.4, z)], m, (0, 0, 1))


def works_port(p, g, y, wide, high, frame):
    """Where the parts come in at the back: a dark way through with a curtain of rubber strips."""
    pane(p, [(-wide / 2, y + 0.1, 0.3), (wide / 2, y + 0.1, 0.3), (wide / 2, y + 0.1, high), (-wide / 2, y + 0.1, high)], "socket", (0, 1, 0))
    n = 9
    for i in range(n):
        x = -wide / 2 + (i + 0.5) * wide / n
        p.box((wide / n * 0.86, 0.16, high * 0.62 - (i * 7 % 4) * 0.5), (x, y + 1.0, high * 0.69 + (i * 7 % 4) * 0.25), "rubber", rot=(0, 0, (i * 5 % 3 - 1) * 9), bevel=0)
    for s in (-1, 1):
        p.box((1.6, 2.0, high), (s * (wide / 2 + 0.8), y + 0.9, high / 2), frame, bevel=0)
        g.box((0.5, 0.3, high * 0.7), (s * (wide / 2 + 0.7), y + 2.0, high * 0.5), "white", bevel=0)
    p.box((wide + 5, 2.6, 2.2), (0, y + 1.1, high + 0.9), "hazard", bevel=0)


def cabinet(p, g, x, y, z, wide, deep, high, turn, mat="plate"):
    """An electrical cupboard: two doors, a grille, and three lights that say it is alive."""
    m = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z")
    at = lambda *q: tuple(m @ Vector(q))
    p.box((wide, deep, high), at(0, 0, high / 2), mat, rot=(0, 0, turn), bevel=0)
    for s in (-1, 1):
        p.box((wide * 0.42, 0.2, high * 0.8), at(s * wide * 0.23, deep / 2 + 0.04, high * 0.47), "gun", rot=(0, 0, turn), bevel=0)
    for k in range(3):
        g.box((0.4, 0.2, 0.4), at(-wide * 0.3 + k * 0.8, deep / 2 + 0.2, high * 0.76), "white", rot=(0, 0, turn), bevel=0)


def walkway(p, points, wide, high=3.0):
    """A steel gallery with a rail on its open side, given as the line its inner edge runs along."""
    for a, b in zip(points, points[1:]):
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        out_ = Vector((d.y, -d.x, 0))
        beam(p, a + out_ * wide / 2, b + out_ * wide / 2, wide, 0.35, "gun")
        beam(p, a + Vector((0, 0, -0.2)), b + Vector((0, 0, -0.2)), 0.35, 0.9, "yellow")
        for h in (high * 0.55, high):
            beam(p, a + Vector((0, 0, h)), b + Vector((0, 0, h)), 0.26, 0.26, "yellow", ends=False)
        n = max(1, round((b - a).length / 7.5))
        for i in range(n + 1):
            q = a.lerp(b, i / n)
            beam(p, q, q + Vector((0, 0, high)), 0.24, 0.24, "yellow", ends=False)


def works_ladder(p, x, y, z0, z1, turn=0.0, mat="yellow"):
    m = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.radians(turn), 4, "Z")
    for s in (-1, 1):
        beam(p, m @ Vector((s * 0.9, 0, z0)), m @ Vector((s * 0.9, 0, z1)), 0.22, 0.3, mat)
    for i in range(int((z1 - z0) / 2.2)):
        beam(p, m @ Vector((-0.9, 0, z0 + 1 + i * 2.2)), m @ Vector((0.9, 0, z0 + 1 + i * 2.2)), 0.18, 0.18, mat, ends=False)


def hoist_rails(p, half, mat="yellow"):
    """The two beams the hoist runs on, from wall to wall."""
    a, b, z = WORKS_RAILS
    for y in (a, b):
        p.box((half * 2, 0.9, 0.22), (0, y, z + 0.11), mat, bevel=0)
        p.box((half * 2, 0.3, 0.8), (0, y, z + 0.6), mat, bevel=0)


def works_hall():
    """74 wide, 34 deep, 36 high: a sawtooth roof, an open face and all of it steel and ribbed sheet."""
    p, g = kit("WorksHall")
    rng = random.Random(41)
    works_floor(p, 36.6, -17, 17, 0.3)
    wall, edge = 28.4, 36.6
    # Outside in ribbed sheet on a concrete foot, inside in bare lining.
    for s in (-1, 1):
        p.box((0.7, 30.4, wall - 5.4), (s * 36.2, -1.6, 5.4 + (wall - 5.4) / 2), "cladding", bevel=0)
        p.box((1.1, 30.4, 5.2), (s * 36.2, -1.6, 2.6), "concrete", bevel=0)
        p.box((1.2, 30.6, 0.5), (s * 36.3, -1.6, 5.5), "yellow", bevel=0)
        pane(p, [(s * 35.8, -16, 5.2), (s * 35.8, 13, 5.2), (s * 35.8, 13, wall), (s * 35.8, -16, wall)], "tarpaper", (-s, 0, 0))
        for y in (-12.4, -3.4, 5.6):
            # Columns, inside and out.
            p.box((1.5, 1.3, wall - 0.3), (s * 34.9, y, wall / 2 + 0.15), "gun", bevel=0)
            p.box((0.8, 1.1, wall), (s * 36.6, y, wall / 2), "plate", bevel=0)
        # A row of small windows and a downpipe, for the street at the side.
        for y in (-8.0, 1.0, 10.0):
            p.box((0.5, 5.4, 3.4), (s * 36.6, y, 21.6), "plate", bevel=0)
            pane(p, [(s * 36.88, y - 2.3, 20.3), (s * 36.88, y + 2.3, 20.3), (s * 36.88, y + 2.3, 22.9), (s * 36.88, y - 2.3, 22.9)], "glass", (s, 0, 0))
    # The back: sheet either side of the port and over it, a door, a fan and a pipe that has leaked.
    port_w, port_h = 24.0, 17.0
    for s in (-1, 1):
        p.box((edge - port_w / 2, 0.8, wall), (s * (edge + port_w / 2) / 2, -16.5, wall / 2), "cladding", bevel=0)
        p.box((edge - port_w / 2, 1.0, 5.0), (s * (edge + port_w / 2) / 2, -16.5, 2.5), "concrete", bevel=0)
    p.box((port_w, 0.8, wall - port_h), (0, -16.5, (wall + port_h) / 2), "cladding", bevel=0)
    p.box((port_w, 0.5, port_h), (0, -16.7, port_h / 2), "gun", bevel=0)
    for z in (4, 8, 12):
        p.box((port_w, 0.4, 0.5), (0, -16.95, z), "yellow", bevel=0)
    p.box((5.0, 0.6, 7.6), (-24, -16.9, 4.1), "yellow", bevel=0)
    works_port(p, g, -16.4, port_w, port_h, "gun")
    # What the street behind sees: windows high up, a pipe from each gutter, a box of machinery on brackets.
    for x in (-29, -19.5, 19.5, 29):
        p.box((6.4, 0.5, 3.8), (x, -16.95, 21.4), "plate", bevel=0)
        pane(p, [(x + u, -17.22, z) for u, z in ((-2.7, 20.0), (2.7, 20.0), (2.7, 22.8), (-2.7, 22.8))], "glass", (0, -1, 0))
        p.box((0.3, 0.3, 2.8), (x, -17.2, 21.4), "plate", bevel=0)
    for x in (-18.4, 0, 18.4):
        p.pipe([(x, -17.0, wall), (x, -17.3, wall - 1.6), (x, -17.3, 18.6 if x == 0 else 0.6)], 0.42, "gun", 5)
    p.box((7.2, 1.0, 5.0), (26.4, -17.3, 9.4), "plate", bevel=0)
    for u in (-1.7, 1.7):
        p.lathe([(1.5, 0), (1.5, 0.35), (1.2, 0.35), (0, 0.1)], (26.4 + u, -17.8, 9.4), "gun", 10, rot=(90, 0, 0), caps=False)
    # The roof: four teeth, a slope of dark sheet and a wall of glass to each.
    tooth = 18.4
    for i in range(4):
        x0 = -36.8 + i * tooth
        ridge, foot = (x0 + 15.6, 35.4), (x0 + tooth, wall)
        beam(p, (x0 - 0.2 + 7.9, -17.2, 31.95), (x0 - 0.2 + 7.9, 17.4, 31.95), 17.6, 0.5, "tarpaper", up=(-(35.4 - wall), 0, 15.8))
        # Its glass, between bars.
        pane(p, [(ridge[0], y, z) if k else (foot[0], y, z) for k, y, z in ((0, -17, wall), (0, 17, wall), (1, 17, 35.3), (1, -17, 35.3))], "glass", (1, 0, 0.4))
        pane(p, [(ridge[0] - 0.1, y, z) if k else (foot[0] - 0.1, y, z) for k, y, z in ((0, -17, wall), (0, 17, wall), (1, 17, 35.3), (1, -17, 35.3))], "glass", (-1, 0, -0.4))
        for y in (-17, -8.5, 0, 8.5, 17):
            beam(p, (ridge[0], y, 35.4), (foot[0], y, wall), 0.5, 0.5, "plate", ends=False)
        for y in (-12.8, 4.2):
            g.box((0.16, 7.4, 4.6), ((ridge[0] + foot[0]) / 2 + 0.05, y, 31.9), "white", rot=(0, -21.8, 0), bevel=0)
        beam(p, (ridge[0], -17.7, 35.5), (ridge[0], 17.8, 35.5), 1.0, 0.8, "yellow")
        p.box((1.4, 34.4, 0.7), (foot[0] - 0.5, 0, wall), "gun", bevel=0)
        # The gable: ribbed sheet, a fan in a square hole, a yellow board up its edge.
        for y, out_ in ((16.4, 1), (-16.6, -1)):
            prism(p, [(x0, wall), (ridge[0], 35.2), (foot[0], wall)], y - 0.24, y + 0.24, "cladding")
            beam(p, (x0 - 0.2, y + out_ * 0.5, wall + 0.1), (ridge[0] + 0.2, y + out_ * 0.5, 35.5), 0.6, 0.9, "yellow")
        c = (x0 + 12.6, 16.7, 31.0)
        p.lathe([(2.0, 0), (2.0, 0.7), (1.7, 0.7), (0, 0.1)], c, "gun", 8, rot=(-90, 0, 0), caps=False)
        for k in range(4):
            a = k * math.pi / 2 + i * 0.35
            p.box((1.5, 0.12, 0.7), (c[0] + 0.85 * math.cos(a), 17.05, c[2] + 0.85 * math.sin(a)), "steel", rot=(32, -math.degrees(a), 0), bevel=0)
        # A cowl on every other slope, and a hatch on the ones between.
        if i % 2:
            p.pipe([(x0 + 6, -8, 30.5), (x0 + 6, -8, 34.2), (x0 + 6, -6.8, 35.4), (x0 + 6, -5, 35.2)], 1.0, "steel", 8, 1.25)
        else:
            p.box((3.6, 3.6, 1.2), (x0 + 7, 7, 32.0), "plate", rot=(0, -24, 0), bevel=0)
    # Trusses under it. The two over the hoist carry its rails.
    for y in (-12.0, WORKS_RAILS[0], WORKS_RAILS[1]):
        p.box((72, 0.7, 0.8), (0, y, 28.4), "yellow", bevel=0)
        for i in range(4):
            x0 = -36.8 + i * tooth
            for a, b in (((x0 + 5.6, 28.6), (x0 + 9.8, 32.4)), ((x0 + 9.8, 32.4), (x0 + 15.2, 28.6)), ((x0 + 15.2, 28.6), (x0 + 15.4, 35.0))):
                beam(p, (a[0], y, a[1]), (b[0], y, b[1]), 0.45, 0.45, "yellow", ends=False)
    hoist_rails(p, 34.4, "gun")
    # The face: two towers of plate and a girder between them, open so that the light comes through.
    mx, mz = WORKS_MOUTH
    for s in (-1, 1):
        p.box((9.6, 4.0, wall), (s * (mx + 4.8), 14.8, wall / 2), "plate", bevel=0.35)
        p.box((10.2, 4.7, 3.4), (s * (mx + 4.8), 14.9, 1.7), "concrete", bevel=0.3)
        # Plates bolted on, a corner of angle iron, and stripes where a wheel would catch it.
        for z0, z1 in ((4.4, 11.6), (12.4, 19.6), (20.4, 27.4)):
            p.box((7.4, 0.35, z1 - z0), (s * (mx + 5.2), 16.9, (z0 + z1) / 2), "plate", bevel=0)
            bolts(p, [(s * (mx + 5.2) + u * 3.2, 17.05, z) for u in (-1, 1) for z in (z0 + 0.7, z1 - 0.7)], (0, 1, 0), 0.34, "steel", 0.2, 4)
        p.box((1.3, 4.5, mz - 9), (s * (mx + 0.55), 14.9, 9 + (mz - 9) / 2), "yellow", bevel=0)
        p.box((1.5, 4.8, 5.8), (s * (mx + 0.6), 14.9, 6.2), "hazard", bevel=0)
    # Left tower: a door with a lamp and a canopy. Right tower: a grille, a meter and its cable.
    x = -(mx + 5.2)
    p.box((4.2, 0.5, 7.2), (x, 17.1, 3.9), "yellow", bevel=0)
    p.box((3.4, 0.5, 6.4), (x, 17.25, 3.6), "gun", bevel=0)
    g.box((1.4, 0.2, 1.2), (x + 0.6, 17.55, 5.2), "white", bevel=0)
    p.hull([(x + u, y, z) for u in (-2.8, 2.8) for y, z in ((16.9, 9.4), (16.9, 8.6), (18.6, 8.5), (18.6, 8.2))], "gun")
    x = mx + 5.2
    p.box((5.4, 0.4, 5.4), (x, 17.1, 23.8), "gun", bevel=0)
    for k in range(5):
        p.box((4.9, 0.5, 0.35), (x, 17.35, 21.8 + k), "steel", rot=(35, 0, 0), bevel=0)
    cabinet(p, g, x + 0.4, 17.3, 3.2, 3.6, 1.0, 5.0, 0, "yellow")
    p.pipe([(x + 1.4, 17.4, 8.2), (x + 1.4, 17.4, 14.0), (x - 2.6, 17.4, 16.0), (x - 2.6, 17.4, 24.8)], 0.22, "rubber", 4)
    works_ladder(p, -35.4, 17.6, 9.0, 29.4)
    # The girder.
    for z in (mz + 0.4, wall - 0.3):
        for y in (13.6, 16.2):
            p.box((mx * 2, 0.8, 0.8), (0, y, z), "yellow", bevel=0)
    for i in range(12):
        x = -mx + 2.25 + i * 4.5
        up_ = i % 2
        beam(p, (x - 2.25, 16.2, mz + 0.4 if up_ else wall - 0.3), (x + 2.25, 16.2, wall - 0.3 if up_ else mz + 0.4), 0.4, 0.4, "yellow", ends=False)
    p.box((mx * 2, 0.3, wall - mz - 0.1), (0, 14.8, (wall + mz) / 2), "tarpaper", bevel=0)
    # Lamps on brackets that light the yard, a siren, and a strip of light round the way in.
    for x in (-18, -6, 6, 18):
        p.pipe([(x, 16.4, wall - 0.2), (x, 17.8, wall + 0.6), (x, 18.4, wall - 0.4)], 0.18, "gun", 4)
        p.lathe([(0.3, 0.5), (1.3, -0.5), (1.3, -0.7)], (x, 18.4, wall - 0.8), "gun", 8, caps=False, rot=(18, 0, 0))
        facing(g.lathe([(0, -0.85), (1.3, -0.68)], (x, 18.4, wall - 0.8), "white", 8, caps=False, rot=(18, 0, 0)), (0, 0, -1))
    for s in (-1, 1):
        g.box((0.35, 0.5, mz - 9.6), (s * (mx - 0.15), 16.6, 9.4 + (mz - 9.6) / 2), "white", bevel=0)
    g.box((mx * 2, 0.5, 0.35), (0, 16.7, mz - 0.05), "white", bevel=0)
    # Within: a gallery on the left that turns along the back, with a booth at its end to watch from.
    walkway(p, [(-29.8, 11.5, 18.4), (-29.8, -11.0, 18.4), (22.4, -11.0, 18.4)], 5.4)
    works_ladder(p, -30.4, 11.9, 0.3, 18.6)
    for y in (9, 0, -9):
        beam(p, (-35, y, 13.4), (-30, y, 18.1), 0.5, 0.5, "gun")
    p.box((13, 6.4, 0.8), (29.0, -12.6, 18.2), "gun", bevel=0)
    p.box((12.6, 0.5, 2.4), (29.0, -9.6, 19.8), "plate", bevel=0)
    p.box((0.5, 6.0, 2.4), (22.8, -12.6, 19.8), "plate", bevel=0)
    p.box((13.2, 6.8, 0.6), (29.0, -12.6, 25.2), "yellow", bevel=0)
    for x in (22.9, 26.9, 31.0, 35.0):
        p.box((0.4, 0.5, 4.0), (x, -9.6, 23.0), "plate", bevel=0)
    g.box((12.0, 0.15, 3.6), (29.0, -9.9, 22.9), "white", bevel=0)
    # Under the gallery, shelves with what is wanted next; gas bottles; a drum of cable.
    for y in (-4.6, 4.4):
        for z in (0.6, 4.6, 8.6):
            p.box((4.0, 7.6, 0.3), (-33.0, y, z), "yellow", bevel=0)
            for k in range(3):
                h = rng.uniform(1.4, 2.9)
                p.box((rng.uniform(2.2, 3.4), 1.9, h), (-33.0, y - 2.5 + k * 2.5, z + 0.15 + h / 2), rng.choice(("plate", "gun", "steel", "plank", "yellow")), bevel=0)
        for u in (-3.7, 3.7):
            p.box((4.0, 0.3, 11.6), (-33.0, y + u, 5.9), "gun", bevel=0)
    for k in range(3):
        p.lathe([(0.9, 0), (0.9, 5.2), (0.4, 6.0), (0.4, 6.6), (0, 6.6)], (-33.4 + k * 1.95, -13.6, 0.3), ("steel", "yellow", "red")[k], 8)
    # On the right: trays of cable along the wall, dropping to three cupboards.
    for z in (23.4, 20.6):
        p.box((1.6, 23, 0.3), (33.4, 0.8, z), "steel", bevel=0)
        for k in range(3):
            beam(p, (32.95 + k * 0.45, -10.4, z + 0.35), (32.95 + k * 0.45, 12, z + 0.35), 0.35, 0.35, ("rubber", "red", "rubber")[k], ends=False)
    for y in (-6.0, 1.2, 8.4):
        cabinet(p, g, 34.2, y, 0.3, 5.4, 2.2, 8.4 if y else 10, 90)
        p.pipe([(34.0, y, 8.4), (34.0, y + 0.4, 14.5), (33.4, y - 0.8, 20.6)], 0.4, "rubber", 5)
    # Lamps.
    for x in (-24, 0, 24):
        for y in (-5.2, 5.0):
            rod(p, (x, y, 27.4), (x, y, 29.6), 0.12, "gun", 4, caps=False)
            lamp_bay(p, g, x, y, 26.9 if y > 0 else 26.6, 1.7)
    return [p, g]


def vault(wide, tall, steps=16, k=0.5):
    """From one foot over the top to the other: a drum with square shoulders."""
    made = []
    for i in range(steps + 1):
        a = math.pi * i / steps
        c, s = math.cos(a), max(0.0, math.sin(a))
        made.append((wide * math.copysign(abs(c) ** k, c), tall * s ** k if 0 < i < steps else 0.0))
    return made


def mouth_line(outer, half, high):
    """The square way in, with a point to every point of what is round it."""
    made = []
    for x, z in outer:
        t = min(half / abs(x) if abs(x) > 1e-6 else 9, high / z if z > 1e-6 else 9)
        made.append((x * t, z * t))
    for s in (-1, 1):
        i = min(range(len(made)), key=lambda j: (made[j][0] - s * half) ** 2 + (made[j][1] - high) ** 2)
        made[i] = (s * half, high)
    return made


def works_hall_moon():
    """The same hall where there is no air: a quilted shell between ribs, and everything it breathes outside it."""
    p, g = kit("WorksHallMoon")
    works_floor(p, 33.6, -16.6, 17, 0.3, "regolith")
    w, h = 32.4, 33.0
    skin, lining = vault(w, h), vault(w - 1.5, h - 1.5)
    ribs = [-15.4, -7.6, 0.2, 8.0, 14.4]
    # The shell bellies out between one rib and the next.
    rows = []
    for a, b in zip(ribs, ribs[1:]):
        rows += [(a, 0.985), (a + (b - a) * 0.25, 1.022), (a + (b - a) * 0.75, 1.022)]
    rows.append((ribs[-1], 0.985))
    for i in range(len(rows) - 1):
        bm = bmesh.new()
        a, b = ([bm.verts.new((x * k, y, z * k)) for x, z in skin] for y, k in rows[i:i + 2])
        for j in range(len(a) - 1):
            bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
        outward(p.add(bm, "ceramic", 0, True), (0, 0, 10), 1)
    bm = bmesh.new()
    a, b = ([bm.verts.new((x, y, z)) for x, z in lining] for y in (-15.4, 15.0))
    for j in range(len(a) - 1):
        bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
    inside = outward(p.add(bm, "graphite", 0, True), (0, 0, 10), 1)
    inside.data.flip_normals()
    for y in ribs[:-1]:
        archway(p, y - 0.8, y + 0.8, vault(w + 0.9, h + 0.9), vault(w - 2.2, h - 2.2), "gun")
        strap = [[(x, q, z) for q in (y - 0.3, y + 0.3)] for x, z in vault(w + 1.02, h + 1.02)]
        bm = bmesh.new()
        line = [[bm.verts.new(q) for q in two] for two in strap]
        for a, b in zip(line, line[1:]):
            bm.faces.new((a[0], a[1], b[1], b[0]))
        outward(p.add(bm, "yellow"), (0, 0, 8), 1)
    # Behind: a dished end with the port in it.
    port_w, port_h = 24.0, 17.0
    prism(p, vault(w - 0.6, h - 0.6), -16.6, -15.6, "ceramic", "y")
    for k in (0.8, 0.55):
        archway(p, -17.0, -16.5, vault(w * k + 0.6, h * k + 0.6), vault(w * k - 0.6, h * k - 0.6), "gun")
    p.box((port_w, 0.5, port_h), (0, -16.9, port_h / 2), "gun", bevel=0)
    works_port(p, g, -15.5, port_w, port_h, "ceramic")
    # The face: a thick plate with a square way in, bolted all round.
    mx, mz = WORKS_MOUTH
    face = vault(w + 1.6, h + 1.4)
    archway(p, 13.8, 16.6, face, mouth_line(face, mx + 0.4, mz + 0.4), "ceramic")
    archway(p, 16.4, 17.0, [(x * 0.985, z * 0.985) for x, z in face], [(x * 0.93, z * 0.93) for x, z in face], "yellow")
    bolts(p, [(x * 0.957, 16.98, z * 0.957) for x, z in vault(w + 1.6, h + 1.4, 24)[1:-1]], (0, 1, 0), 0.46, "gun", 0.3, 5)
    for s in (-1, 1):
        p.box((1.0, 3.6, 7.0), (s * (mx + 0.45), 15.4, 3.5), "hazard", bevel=0)
        p.box((1.0, 3.4, mz - 7), (s * (mx + 0.45), 15.4, 7 + (mz - 7) / 2), "gun", bevel=0)
        g.box((0.35, 0.5, mz - 7.6), (s * (mx - 0.1), 16.8, 7.4 + (mz - 7.6) / 2), "white", bevel=0)
    p.box((mx * 2 + 2, 3.4, 1.0), (0, 15.4, mz + 0.5), "gun", bevel=0)
    g.box((mx * 2, 0.5, 0.35), (0, 16.8, mz - 0.05), "white", bevel=0)
    # A roller door wound up in its box, with lamps under it.
    rod(p, (-20, 17.4, mz + 3.4), (20, 17.4, mz + 3.4), 1.7, "steel", 10)
    for x in (-20.6, -7, 7, 20.6):
        p.hull([(x + u, y, z) for u in (-0.6, 0.6) for y, z in ((16.4, mz + 1), (16.4, mz + 6), (19.0, mz + 2.0), (19.0, mz + 4.6))], "yellow")
    for x in (-14, 0, 14):
        p.lathe([(0.4, 0.8), (1.4, -0.3), (1.4, -0.6)], (x, 18.3, mz + 1.2), "gun", 8, rot=(24, 0, 0), caps=False)
        facing(g.lathe([(0, -0.75), (1.4, -0.58)], (x, 18.3, mz + 1.2), "white", 8, rot=(24, 0, 0), caps=False), (0, 0, -1))
    # On the left, two tall tanks of what they breathe; on the right three lying ones, and pipes over the top.
    for y, r in ((8.0, 0), (1.4, 1)):
        p.lathe([(0, 1.2), (1.9, 1.6), (2.6, 3.0), (2.6, 21), (1.9, 22.4), (0, 22.8)], (-34.6, y, 0), "ceramic" if r else "foil", 12)
        for z in (5, 18.6):
            p.lathe([(2.6, z - 0.4), (2.85, z), (2.6, z + 0.4)], (-34.6, y, 0), "gun", 12, caps=False)
        p.lathe([(2.0, 0), (1.7, 1.6)], (-34.6, y, 0), "gun", 8)
        p.pipe([(-34.6, y, 22.6), (-34.6, y, 25.6), (-33.0, y, 27.4), (-29.5, y, 28.6)], 0.5, "steel", 6)
    p.box((3.8, 7.4, 8), (-34.8, -7.4, 4.0), "plate", bevel=0)
    for k in range(5):
        p.box((0.5, 6.0, 0.5), (-36.8, -7.4, 2.4 + k * 1.1), "gun", rot=(0, 35, 0), bevel=0)
    for z, m in ((3.4, "foil"), (9.0, "ceramic"), (14.6, "foil")):
        bottle(p, (34.4, -13.6, z), (34.4, 10.6, z), 2.5, m, 10)
        for y in (-7.6, 4.6):
            p.box((4.6, 0.9, 1.0), (34.2, y, z - 2.6), "gun", bevel=0)
    for y in (-7.6, 4.6):
        p.box((0.8, 1.0, 18.4), (36.4, y, 9.2), "yellow", bevel=0)
    p.pipe([(34.4, 11.6, 3.4), (34.4, 12.6, 5.0), (34.4, 12.6, 18), (33.6, 12.4, 22), (29.6, 12.0, 28.6)], 0.55, "steel", 6)
    p.pipe([(34.4, -14, 9.0), (34.4, -15.0, 11.0), (33.8, -14.4, 21), (30.4, -12, 28.0), (17, -11.6, 33.8), (-8, -11.6, 34.0)], 0.6, "steel", 6)
    # Over the top: a radiator folded up like a fan, two vents and a lamp.
    for y in (-3.6, 4.0):
        p.lathe([(2.4, 32.4), (2.4, 34.0), (3.2, 34.4), (3.2, 35.2), (0, 36.0)], (-12, y, 0), "gun", 10)
        g.lathe([(2.45, 33.2), (2.65, 33.4), (2.65, 33.8), (2.45, 34.0)], (-12, y, 0), "white", 10, caps=False)
    for k in range(5):
        p.box((0.35, 9.6, 3.0), (4 + k * 3.0, 0.2, 34.4), "plate", rot=(0, 24 if k % 2 else -24, 0), bevel=0)
    p.box((15, 0.7, 0.7), (10, 0.2, 33.4), "gun", bevel=0)
    # A hatch for people beside the port, and handles to hold on to.
    for x in (-19.5, 19.5):
        p.lathe([(3.4, 0), (3.4, 0.8), (2.8, 1.1), (2.6, 0.7), (0, 0.9)], (x, -16.6, 5.0), "yellow" if x < 0 else "gun", 12, rot=(90, 0, 0), caps=False)
        p.box((0.5, 0.5, 2.2), (x + 1.6, -17.7, 5.0), "steel", bevel=0)
        p.box((7.6, 1.4, 1.0), (x, -17.2, 1.0), "gun", bevel=0)
    # Moon dust heaped against the foot of it.
    for s in (-1, 1):
        p.hull([(s * x, y, z) for x, y, z in ((31.6, -16, 0), (31.6, 13, 0), (36.6, -15, 0), (36.6, 11.6, 0), (32.0, -15.4, 2.8), (32.0, 12, 2.2))], "regolith")
    # Within: rails for the hoist, a gallery along the back, hoses and lamps along the ribs.
    hoist_rails(p, 25.4, "yellow")
    walkway(p, [(-21, -10.4, 18.4), (21, -10.4, 18.4)], 5.0)
    for x in (-20, -13.4, 13.4, 20):
        beam(p, (x, -15.2, 13.8), (x, -10.6, 18.1), 0.5, 0.5, "gun")
    works_ladder(p, -21.6, -10.4, 0.3, 21.4, 90)
    for s in (-1, 1):
        cabinet(p, g, s * 28.4, -4.0, 0.3, 6.0, 2.4, 9.0, -s * 90, "ceramic")
        cabinet(p, g, s * 28.4, 4.2, 0.3, 5.0, 2.4, 6.4, -s * 90, "yellow")
        p.pipe([(s * 28.6, -4, 9.2), (s * 29.0, -3.4, 15.0), (s * 28.2, -1.4, 22.0), (s * 24.4, 0.6, 28.4)], 0.55, "foil", 6)
        p.pipe([(s * 28.6, 4.4, 6.6), (s * 29.2, 4.8, 14.0), (s * 28.4, 6.4, 22.0), (s * 24.4, 7.4, 28.6)], 0.4, "rubber", 5)
        g.box((0.3, 23, 0.7), (s * 29.4, -1, 16.6), "white", bevel=0)
    for x in (-18, 0, 18):
        for y in (-5.2, 5.0):
            rod(p, (x, y, 27.0), (x, y, 31.4), 0.14, "gun", 4, caps=False)
            lamp_bay(p, g, x, y, 26.9 if y > 0 else 26.6, 1.7)
    return [p, g]


def works_belt():
    """What it is all put together on. The slats lie on the bed; the game moves them."""
    p = Made("WorksBelt")
    bed = 2.05
    p.box((18.4, 42.4, 0.5), (0, 0, bed - 0.25), "socket", bevel=0)
    for s in (-1, 1):
        # A channel down each side, legs under it, a rail on top worn bare.
        p.box((0.9, 43.4, 1.5), (s * 9.5, 0, 1.35), "yellow", bevel=0.12)
        p.box((0.7, 45.0, 0.45), (s * 9.55, 0, 2.37), "steel", bevel=0)
        for i in range(8):
            y = -19.6 + i * 5.6
            p.box((0.7, 1.3, 2.0), (s * 9.64, y, 1.0), "gun", bevel=0)
        bolts(p, [(s * 9.95, -16.8 + i * 5.6, 1.6) for i in range(7)], (s, 0, 0), 0.26, "steel")
        for y in (-22.0, 22.0):
            # The ends of the rollers, each in a block that can be slid to pull the belt tight.
            p.box((0.94, 3.4, 1.7), (s * 9.55, y * 0.985, 1.26), "gun", bevel=0)
            p.lathe([(0.75, 0), (0.75, 0.3), (0.3, 0.4), (0, 0.4)], (s * 9.75, y, 1.25), "steel", 8, rot=(0, s * 90, 0), caps=False)
        for y in (-8.4, 14.0) if s > 0 else (-14.0, 8.4):
            # A red button anyone may hit.
            p.box((0.35, 1.5, 1.5), (s * 9.85, y, 1.4), "plate", bevel=0)
            p.lathe([(0.5, 0), (0.5, 0.2), (0.3, 0.36), (0, 0.36)], (s * 9.7, y, 1.45), "red", 8, rot=(0, s * 90, 0), caps=False)
    for y in (-22.0, 22.0):
        p.lathe([(1.05, -8.9), (1.15, -8.4), (1.15, 8.4), (1.05, 8.9)], (0, y, 1.25), "rubber", 14, rot=(0, 90, 0))
        p.box((18.2, 0.7, 0.35), (0, y * 0.93, 0.5), "gun", bevel=0)
    # Rollers seen in the dark under it, and the motor that drives it.
    for y in (-15, -7.5, 0, 7.5, 15):
        p.box((18.4, 0.6, 0.6), (0, y, 1.0), "steel", bevel=0)
    p.box((3.0, 4.2, 1.5), (5.6, -18.4, 0.95), "yellow", bevel=0.2)
    p.lathe([(0.75, 0), (0.75, 4.2), (0.5, 4.5), (0, 4.5)], (2.6, -20.4, 0.9), "gun", 10, rot=(-90, 0, 0))
    for s in (-1, 1):
        for y in (-22.6, 22.6):
            p.box((0.9, 0.8, 1.2), (s * 9.5, y, 1.7), "hazard", bevel=0)
    # One slat, turned up at the edges, worn pale where the wheels go.
    q = Made("WorksSlat")
    prism(q, [(-9.0, 0.0), (-8.7, 0.22), (8.7, 0.22), (9.0, 0.0), (9.0, -0.25), (-9.0, -0.25)], -0.86, 0.86, "gun", "y")
    for s in (-1, 1):
        q.box((2.6, 1.6, 0.12), (s * 5.2, 0, 0.21), "steel", bevel=0)
    q.box((1.2, 0.9, 0.12), (0, 0, 0.21), "hazard", bevel=0)
    return [p, q]


def works_press():
    """A crown on two legs. Its ram is a mesh of its own, and hides up between the plates of the crown."""
    p, g = kit("WorksPress")
    for s in (-1, 1):
        # Each leg is cut from one plate: broad at the foot, a waist, and shoulders for the crown.
        for y in (-3.3, 3.3):
            prism(p, [(s * a, z) for a, z in ((12.0, 0.6), (12.0, 25.6), (14.6, 25.6), (16.0, 24.0), (16.0, 18.4), (14.9, 16.6), (14.9, 6.6), (16.0, 4.2), (16.0, 0.6))], y - 0.6, y + 0.6, "yellow", "y")
        p.box((1.9, 5.4, 24.6), (s * 13.1, 0, 12.6), "gun", bevel=0)
        p.box((3.9, 8.0, 0.8), (s * 14.02, 0, 0.4), "gun", bevel=0)
        p.box((0.24, 7.2, 5.0), (s * 12.05, 0, 3.6), "hazard", bevel=0)
        bolts(p, [(s * 13.4, y, z) for y in (3.9,) for z in (3.0, 9.6, 13.6, 19.0, 23.4)], (0, 1, 0), 0.42, "steel")
        bolts(p, [(s * 13.4, y, z) for y in (-3.9,) for z in (3.0, 9.6, 13.6, 19.0, 23.4)], (0, -1, 0), 0.42, "steel")
        # Pressure bottles strapped to the outside, and the pipe that feeds the ram.
        for y in (-1.3, 1.3):
            p.lathe([(0.3, 7.0), (0.95, 7.6), (0.95, 14.6), (0.4, 15.4), (0.3, 16.2)], (s * 15.0, y, 0), "red", 8)
        for z in (8.8, 13.0):
            p.box((0.6, 5.2, 0.4), (s * 15.8, 0, z), "gun", bevel=0)
        p.pipe([(s * 15.0, 1.3, 16.0), (s * 15.0, 1.8, 18.6), (s * 14.6, 1.8, 25.4), (s * 12.0, 1.4, 26.6), (s * 7.6, 0.6, 26.4)], 0.32, "steel", 6)
        # The two cylinders, let into the top.
        p.lathe([(2.3, 24.4), (2.3, 25.4), (1.8, 25.7), (1.8, 26.6), (1.4, 27.0), (0, 27.0)], (s * 6, 0, 0), "steel", 14)
        rod(p, (s * 6, 0, 24.2), (s * 6, 0, 24.7), 1.6, "socket", 8)
        # A lamp on each shoulder.
        p.lathe([(0.9, 25.4), (0.9, 25.8), (0.7, 25.9)], (s * 14.2, 0, 0), "gun", 8)
        g.lathe([(0.7, 25.8), (0.7, 26.6), (0.4, 27.0), (0, 27.0)], (s * 14.2, 0, 0), "white", 8)
        g.box((0.7, 0.24, 2.4), (s * 13.4, 4.0, 16.4), "white", bevel=0)
        g.box((0.7, 0.24, 2.4), (s * 13.4, -4.0, 16.4), "white", bevel=0)
    # The crown: two deep plates with holes cut to see the ram by, a deck on top, stripes on the lip.
    for y in (-3.62, 3.62):
        prism(p, [(-12.2, 17.0), (-12.2, 19.4), (-10.4, 21.0), (-10.4, 25.0), (10.4, 25.0), (10.4, 21.0), (12.2, 19.4), (12.2, 17.0), (9.0, 17.0), (7.6, 18.8), (-7.6, 18.8), (-9.0, 17.0)], y - 0.3, y + 0.3, "plate", "y")
        p.box((13.6, 0.75, 1.0), (0, y, 19.4), "hazard", bevel=0)
        for x in (-8.6, -4.3, 0, 4.3, 8.6):
            p.box((0.6, 1.0, 3.6), (x, y, 22.6), "plate", bevel=0)
        side = 1 if y > 0 else -1
        bolts(p, [(x, y + side * 0.3, 24.2) for x in (-6.4, -2.2, 2.2, 6.4)], (0, side, 0), 0.34, "steel")
    p.box((23.9, 7.6, 0.8), (0, 0, 25.0), "gun", bevel=0)
    p.box((3.4, 4.0, 1.4), (0, 0, 26.0), "yellow", bevel=0)
    # What it is worked from: a small desk on a stalk by the left leg.
    p.box((0.5, 0.5, 3.4), (-15.2, 3.5, 5.4), "gun", bevel=0)
    p.box((1.5, 1.2, 1.9), (-15.2, 3.4, 7.6), "plate", rot=(-20, 0, 0), bevel=0)
    h = Made("WorksPressHead")
    # Hangs from its top. A heavy block, a neck and a die with a cut face.
    h.box((18.6, 6.0, 2.2), (0, 0, -1.3), "gun", bevel=0.25)
    for s in (-1, 1):
        h.lathe([(1.9, -0.6), (1.9, 0.0), (1.4, 0.0), (0, 0.0)], (s * 6, 0, 0), "steel", 12, caps=False)
        h.box((1.1, 3.4, 5.0), (s * 9.4, 0, -2.5), "steel", bevel=0)
        h.box((3.0, 6.5, 0.6), (s * 3.6, 0, -2.6), "yellow", bevel=0)
    h.hull([(s * x, t * y, z) for s in (-1, 1) for t in (-1, 1) for x, y, z in ((8.0, 2.7, -2.4), (9.4, 3.1, -4.6))], "plate", 0.12)
    h.box((20.0, 6.5, 1.3), (0, 0, -5.2), "hazard", bevel=0)
    h.box((19.2, 6.2, 0.7), (0, 0, -6.1), "steel", bevel=0)
    for i in range(7):
        h.box((1.5, 6.0, 0.6), (-7.8 + i * 2.6, 0, -6.7), "steel", bevel=0)
    return [p, g, h]


def works_arm():
    """A robot that welds, in three pieces that turn on one another."""
    b = Made("WorksArmBase")
    b.box((6.0, 6.0, 0.6), (0, 0, 0.3), "gun", bevel=0.16)
    b.lathe([(2.8, 0.6), (2.7, 1.5), (2.3, 1.8), (2.3, 2.1)], (0, 0, 0), "yellow", 16)
    b.lathe([(2.55, 2.1), (2.7, 2.2), (2.7, 2.7), (2.5, 2.8)], (0, 0, 0), "steel", 16)
    bolts(b, [(s * 2.45, t * 2.45, 0.6) for s in (-1, 1) for t in (-1, 1)], (0, 0, 1), 0.36, "steel", 0.4, 6)
    for s in (-1, 1):
        # Two cheeks that hold the shoulder, joined behind.
        prism(b, [(-2.3, 2.7), (2.3, 2.7), (1.5, 4.6), (1.1, 5.9), (0, 6.35), (-1.1, 5.9), (-2.0, 4.4)], s * 1.45, s * 2.35, "yellow", "x", 0.14)
        b.lathe([(1.0, 0), (1.0, 0.45), (0.7, 0.6), (0, 0.6)], (s * 2.3, 0, 5.0), "gun", 12, rot=(0, s * 90, 0), caps=False)
        bolts(b, [(s * 2.88, 0.6 * math.cos(a), 5 + 0.6 * math.sin(a)) for a in (0.5, 2.6, 4.7)], (s, 0, 0), 0.18, "steel")
        b.box((1.0, 0.24, 0.9), (s * 1.9, 2.18, 3.3), "hazard", rot=(22, 0, 0), bevel=0)
    b.box((3.0, 1.2, 1.7), (0, -1.9, 3.5), "gun", bevel=0.15)
    b.lathe([(0.8, 0), (0.8, 2.0), (0.6, 2.3), (0, 2.3)], (0, -1.4, 4.0), "gun", 10, rot=(64, 0, 0))
    b.pipe([(1.2, -2.5, 0.7), (1.3, -2.9, 1.8), (0.9, -2.7, 3.2)], 0.28, "rubber", 6)
    u = Made("WorksArmUpper")
    # The shoulder drum, a cast arm with a hole through it, a spring to take its weight, and the elbow.
    across(u, [(1.35, -1.38), (1.35, 1.38)], (0, 0, 0), "gun", 16)
    for s in (-1, 1):
        prism(u, [(-1.25, -0.6), (-0.4, -1.3), (0.9, -1.0), (1.3, 0.4), (1.1, 4.0), (0.85, 9.0), (1.05, 11.2), (0.6, 12.9), (-0.6, 12.9), (-1.05, 11.4), (-0.95, 8.6), (-1.35, 4.0)], s * 0.55, s * 1.05, "yellow", "x", 0.1)
        u.lathe([(0.95, 0), (0.95, 0.35), (0.6, 0.5), (0, 0.5)], (s * 1.05, 0, 12), "steel", 10, rot=(0, s * 90, 0), caps=False)
        u.box((0.16, 0.9, 3.0), (s * 1.08, -0.05, 6.4), "plate", bevel=0)
    for z in (2.4, 5.4, 8.4):
        u.box((1.3, 1.5, 0.6), (0, 0, z), "gun", bevel=0)
    across(u, [(1.0, -1.0), (1.0, 1.0)], (0, 0, 12), "gun", 14)
    rod(u, (0, -1.55, 0.6), (0, -1.65, 5.6), 0.5, "steel", 8)
    rod(u, (0, -1.65, 5.6), (0, -1.4, 10.4), 0.26, "steel", 6)
    helix(u, (0, -1.72, 5.7), 0.52, 0.12, 4.0, 5, "sockred", 4, 7)
    u.box((0.8, 1.0, 0.8), (0, -1.2, 10.6), "gun", bevel=0)
    u.pipe([(0.8, -1.4, 0.4), (1.3, -1.5, 3.0), (1.3, -1.35, 8.0), (1.2, -1.3, 10.6), (0.9, -1.5, 12.4)], 0.22, "rubber", 6)
    f, g = kit("WorksArmFore")
    across(f, [(1.2, -0.5), (1.2, 0.5)], (0, 0, 0), "gun", 14)
    # The motors sit behind the elbow to balance what is in front of it.
    f.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.52, -1.9, -0.6), (0.52, -1.9, 1.3), (0.52, 1.6, -0.9), (0.52, 1.4, 1.5))], "yellow", 0.18)
    for x in (-0.95, 0.95):
        f.lathe([(0.42, 0), (0.42, 1.4), (0.3, 1.6), (0, 1.6)], (x, -1.4, 0.5), "gun", 8, rot=(90, 0, 0))
    f.loft([[(s * w, y, z + t * h) for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for y, w, h, z in ((1.2, 0.5, 0.95, 0.3), (2.4, 0.72, 0.8, 0.27), (3.0, 0.66, 0.72, 0.25), (6.4, 0.5, 0.5, 0.1))], "yellow", 0.12)
    f.box((1.0, 1.5, 0.12), (0, 4.0, 0.86), "hazard", rot=(-5, 0, 0), bevel=0)
    along(f, [(0.72, 6.2), (0.72, 7.3), (0.5, 7.5)], (0, 0, 0.1), "gun", 12)
    across(f, [(0.58, -0.62), (0.58, 0.62)], (0, 8.0, 0.1), "steel", 12)
    # The torch hangs its nose, and its wire loops up behind it.
    rod(f, (0, 8.0, 0.1), (0, 9.5, -0.35), 0.42, "gun", 8)
    rod(f, (0, 9.3, -0.3), (0, 10.5, -0.95), 0.32, "brass", 8, 0.2)
    f.lathe([(0.55, 0), (0.62, 0.2), (0.62, 0.45), (0.5, 0.6)], (0, 9.2, -0.26), "steel", 10, rot=turned((0, 1.5, -0.6)))
    f.pipe([(0, 9.0, 0.2), (0, 8.4, 1.5), (0, 6.6, 1.9), (0, 4.4, 1.5), (0, 1.6, 1.9), (0, -0.6, 1.5)], 0.2, "rubber", 6)
    for y, z in ((6.6, 1.0), (3.4, 1.15)):
        f.box((0.3, 0.3, 1.2), (0, y, z), "steel", bevel=0)
    g.lathe([(0.24, 0), (0.17, 0.5), (0, 0.62)], (0, 10.44, -0.92), "white", 8, rot=turned((0, 1.2, -0.65)))
    return [b, u, f, g]


def works_hook():
    """Runs on the two rails and carries what is too heavy to pass by hand. Hangs from its top."""
    p = Made("WorksHook")
    for t in (-1, 1):
        # A carriage on each rail: a plate with two wheels that sit on the lip.
        p.box((10.0, 0.6, 1.5), (0, t * 3.7, -0.9), "yellow", bevel=0.14)
        for x in (-3.6, 3.6):
            p.lathe([(0.7, 0), (0.6, 0.5)], (x, t * 3.45, -0.72), "steel", 8, rot=(t * 90, 0, 0))
        for x in (-4.7, 4.7):
            p.box((0.5, 0.9, 0.9), (x, t * 3.7, -0.9), "rubber", bevel=0)
    for x in (-3.0, 3.0):
        p.box((0.8, 7.4, 0.9), (x, 0, -1.5), "gun", bevel=0)
    p.box((5.4, 3.4, 0.4), (0, 0, -1.9), "hazard", bevel=0)
    # The drum, its motor and a brake.
    across(p, [(0.95, -2.4), (0.95, -2.2), (0.7, -2.1), (0.7, 1.1), (0.95, 1.2), (0.95, 1.4)], (-0.4, 0, -1.05), "steel", 12)
    p.box((1.7, 2.2, 1.7), (2.2, 0, -1.1), "red", bevel=0.18)
    # Four chains to a frame, and four claws on that.
    for s in (-1, 1):
        for t in (-1, 1):
            chain(p, (s * 2.2, t * 1.3, -2.0), (s * 3.2, t * 2.0, -5.9), 0.95, "steel", 0.2)
            p.box((0.9, 0.5, 0.7), (s * 3.2, t * 1.9, -5.85), "yellow", bevel=0)
            prism(p, [(s * x, z) for x, z in ((3.0, -5.9), (4.2, -5.9), (4.7, -7.2), (4.3, -9.0), (2.9, -9.0), (2.9, -8.6), (3.7, -8.5), (3.9, -7.3), (3.6, -6.6), (3.0, -6.6))], t * 2.3 - 0.35, t * 2.3 + 0.35, "gun", "y")
    p.box((8.4, 0.7, 0.8), (0, 1.6, -6.3), "yellow", bevel=0)
    p.box((8.4, 0.7, 0.8), (0, -1.6, -6.3), "yellow", bevel=0)
    for x in (-2.2, 2.2):
        p.box((0.8, 2.6, 0.7), (x, 0, -6.3), "gun", bevel=0)
    return [p]


def works_crate():
    """Somebody has had the lid off. It leans against the side."""
    p = Made("WorksCrate")
    rng = random.Random(6)
    r, h = 2.45, 4.0
    p.box((r * 2, r * 2, 0.3), (-0.3, 0, 0.45), "plankDark", bevel=0)
    for y in (-1.8, 1.8):
        p.box((r * 2, 0.7, 0.3), (-0.3, y, 0.15), "plank", bevel=0)
    for k in range(4):
        a = k * math.pi / 2
        m = Matrix.Translation((-0.3, 0, 0)) @ Matrix.Rotation(a, 4, "Z")
        for i in range(3):
            c = m @ Vector((0, r, 0.95 + i * 1.24 + rng.uniform(-0.03, 0.03)))
            p.box((r * 2 - 0.3, 0.26, 1.14), c, "plank", rot=(0, rng.uniform(-1.4, 1.4), math.degrees(a)), bevel=0)
        # Posts at the corners stand a little proud, with a steel shoe on each.
        c = m @ Vector((r - 0.05, r - 0.05, 0))
        p.box((0.75, 0.75, h + 0.1), (c.x, c.y, h / 2 + 0.3), "plankDark", bevel=0)
        if k % 2:
            p.box((0.84, 0.84, 0.6), (c.x, c.y, h - 0.4), "steel", bevel=0)
    pane(p, [(-0.3 + s * 2.4, t * 2.4, 3.0) for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))], "socket", (0, 0, 1))
    # What came in it.
    gear(p, (-1.0, 0.7, 3.9), 1.5, 0.55, 8, "steel", (24, -14, 0))
    gear(p, (0.9, -0.9, 3.7), 1.15, 0.6, 7, "brass", (-32, 26, 20))
    helix(p, (0.9, 1.0, 2.9), 0.5, 0.14, 2.0, 3, "sockred", 3, 5, (8, 16, 0))
    p.lathe([(0.55, 0), (0.55, 0.9), (0.24, 0.95), (0.24, 2.0), (0.4, 2.05), (0.4, 2.4)], (-0.6, -1.5, 2.9), "gun", 6, rot=(-14, 22, 0))
    # The lid.
    for i in range(3):
        z = 0.85 + i * 1.5
        p.box((0.24, 4.9, 1.4), (2.5 + (1 - i / 2) * 0.44, 0.25, z), "plank", rot=(0, -5, 0), bevel=0)
    for y in (-1.6, 2.1):
        p.box((0.2, 0.6, 4.6), (2.94, y, 2.4), "plankDark", rot=(0, -5, 0), bevel=0)
    return [p]


MAKERS["works"] = (works_hall, works_hall_moon, works_belt, works_press, works_arm, works_hook, works_crate)
DENSITY.update({"WorksHall": 0.27, "WorksHallMoon": 0.27, "WorksBelt": 0.6, "WorksSlat": 1.0, "WorksPress": 0.6, "WorksPressHead": 0.8,
                "WorksArmBase": 1.2, "WorksArmUpper": 1.2, "WorksArmFore": 1.2, "WorksHook": 1.1, "WorksCrate": 1.2})


# Where the pieces of a working factory go, seen from the middle of the hall's floor.
WORKS_LINE = {"WorksBelt": [(0, 6, 0.3)], "WorksPress": [(0, -9, 0.3)], "WorksPressHead": [(0, -9, 24.7)], "WorksHook": [(-9, 5, 27.0)], "WorksCrate": [(-19, 11, 0.3), (18.6, -10, 0.3)]}


def works_line(places, x, y):
    for name, spots in WORKS_LINE.items():
        places.setdefault(name, []).extend((x + u, y + v, w, 1, 0) for u, v, w in spots)
    places.setdefault("WorksSlat", []).extend((x, y - 14 + i * 2.0, 2.6, 1, 0) for i in range(21))
    for s in (-1, 1):
        a = math.radians(s * 90)
        places.setdefault("WorksArmBase", []).append((x + s * 17, y + 4, 0.3, 1, s * 90))
        places.setdefault("WorksArmUpper", []).append((x + s * 17, y + 4, 5.3, 1, s * 90))
        places.setdefault("WorksArmFore", []).append((x + s * 17, y + 4, 17.3, 1, s * 90))


_before_the_works = moon_places


def moon_places(places):
    _before_the_works(places)
    places["WorksHall"], places["WorksHallMoon"] = (-45, 0, 0, 1, 0), (45, 0, 0, 1, 0)
    works_line(places, -45, 0)
    works_line(places, 45, 0)


# ---- helmets ---------------------------------------------------------------------
# Drawn round the middle of a head 1.2 wide. The bubble inside either of them is 2.6 across.
HELMET_NECK = -0.85


def helmet_bubble(name):
    """Glass, one skin of it, open where the neck goes."""
    p = Made(name)
    low = math.asin(HELMET_NECK / 1.3)
    rows = [low + (math.pi / 2 - low) * i / 11 for i in range(12)]
    ob = p.lathe([(1.3 * math.cos(a), 1.3 * math.sin(a)) if i < 11 else (0, 1.3) for i, a in enumerate(rows)], (0, 0, 0), "glass", 22, caps=False)
    ob.data.shade_smooth()
    outward(ob)
    return p


def helmet_shell(p, r, edge, mat, lining, rim, n=24, rows=5, thick=0.09):
    """A shell about the back of the head. `edge` says how far round from straight ahead it starts, for each
    way out from the middle of the face: up is 90 degrees."""
    def at(radius, turn, away):
        a, t = math.radians(away), math.radians(turn)
        q = Vector((radius * math.sin(a) * math.cos(t), radius * math.cos(a), radius * math.sin(a) * math.sin(t)))
        if q.z < HELMET_NECK:  # Where it would go down into the collar it stops at it.
            q.z = HELMET_NECK
            flat = Vector((q.x, q.y, 0))
            most = math.sqrt(radius * radius - HELMET_NECK ** 2)
            if flat.length > most:
                q.x, q.y = flat.x * most / flat.length, flat.y * most / flat.length
        return q
    for radius, m, way in ((r, mat, 1), (r - thick, lining, -1)):
        bm = bmesh.new()
        grid = [[bm.verts.new(at(radius, 360 * i / n, edge(360 * i / n) + (180 - edge(360 * i / n)) * j / rows)) for i in range(n)] for j in range(rows)]
        back = bm.verts.new((0, -radius, 0))
        for a, b in zip(grid, grid[1:]):
            for i in range(n):
                bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
        for i in range(n):
            bm.faces.new((grid[-1][i], grid[-1][(i + 1) % n], back))
        # Nothing across the hole for the neck.
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(v.co.z < HELMET_NECK + 0.001 for v in f.verts)], context="FACES")
        bmesh.ops.dissolve_degenerate(bm, dist=0.004, edges=bm.edges[:])
        ob = outward(p.add(bm, m, 0, True))
        if way < 0:
            ob.data.flip_normals()
    # The rim: a bead that takes the light.
    loop = [at(r - thick * 0.4, 360 * i / n, edge(360 * i / n) - 1.5) for i in range(n + 1)]
    p.pipe(loop, thick * 0.95, rim, 5)
    return at


def helmet_moon():
    p, g = kit("HelmetMoon")
    # Longer over the brow than at the cheeks, and it falls away under the chin.
    edge = lambda a: 79 - 17 * max(0, math.sin(math.radians(a))) + 16 * max(0, -math.sin(math.radians(a)))
    at = helmet_shell(p, 1.43, edge, "ceramic", "gun", "yellow", 20, 4)
    # The collar: two rings that lock on one another, with a catch either side.
    p.lathe([(1.02, -1.02), (1.25, -1.02), (1.25, -0.9), (1.16, -0.87), (1.16, -0.83), (1.24, -0.8), (1.22, -0.68), (1.04, -0.68), (1.02, -1.02)], (0, 0, 0), "gun", 18, caps=False)
    p.lathe([(1.255, -1.0), (1.275, -0.96), (1.255, -0.92)], (0, 0, 0), "yellow", 18, caps=False)
    for a in (38, 142, 218, 322):
        t = math.radians(a)
        p.box((0.2, 0.34, 0.2), (1.24 * math.cos(t), 1.24 * math.sin(t), -0.86), "plate", rot=(0, 0, a), bevel=0)
    # A keel over the crown, and the seam where the back half is hung.
    ridge = [at(1.44, 90, a) for a in (64, 84, 104, 124, 144)]
    p.loft([[q + Vector((s * 0.16, 0, 0)) + q.normalized() * h for s, h in ((-1, -0.05), (-0.7, 0.07), (0.7, 0.07), (1, -0.05))] for q in ridge], "yellow", smooth=True)
    for s in (-1, 1):
        # Ears: a round cap with a grille, the pivot of the shade on it.
        spot = (s * 1.36, -0.08, 0.02)
        rot = (0, s * 90, 0)
        p.lathe([(0.44, -0.08), (0.44, 0.1), (0.34, 0.18), (0, 0.13)], spot, "plate", 14, rot=rot, caps=False)
        p.lathe([(0.18, 0.12), (0.18, 0.24), (0, 0.29)], spot, "yellow", 8, rot=rot, caps=False)
        # A lamp on the brow, in a steel cup on a bracket.
        lamp = Vector((s * 0.98, 0.74, 0.82))
        way = Vector((s * 0.12, 1, -0.06)).normalized()
        p.lathe([(0.1, -0.26), (0.2, -0.16), (0.22, 0.12), (0.17, 0.13)], lamp, "gun", 10, rot=turned(way))
        facing(g.lathe([(0.17, 0.12), (0.1, 0.17), (0, 0.19)], lamp, "white", 10, rot=turned(way), caps=False), way)
        p.box((0.16, 0.34, 0.14), (s * 0.92, 0.5, 0.86), "gun", rot=(18, 0, s * -12), bevel=0)
        # The arm of the shade.
        arm = [Vector((s * 1.6, -0.08 + r * math.cos(math.radians(a)), 0.02 + r * math.sin(math.radians(a)))) for r, a in ((0.2, 80), (0.75, 78), (1.18, 74))]
        arm = [Vector((s * x, q.y, q.z)) for q, x in zip(arm, (1.62, 1.5, 1.2))]
        p.pipe(arm, 0.055, "steel", 5)
    # The shade itself, pushed up out of the way: gilded outside, dark underneath.
    for r, m, way in ((1.66, "visor", 1), (1.61, "socket", -1)):
        bm = bmesh.new()
        rows = []
        for i in range(4):
            tilt = math.radians(60 + i * 12)
            row = []
            for j in range(9):
                x = (j / 4 - 1) * (1.16 - 0.1 * (i in (0, 3)))
                if i in (0, 3) or j in (0, 8):  # The two skins meet along the edge.
                    r_ = 1.635
                else:
                    r_ = r
                q = math.sqrt(r_ * r_ - x * x)
                row.append(bm.verts.new((x, -0.08 + q * math.cos(tilt), 0.0 + q * math.sin(tilt))))
            rows.append(row)
        for i, (a, b) in enumerate(zip(rows, rows[1:])):
            for j in range(8):
                # Cut from the corner inwards, or the two skins would lie on one another there.
                if (i, j) in ((0, 0), (2, 7)):
                    bm.faces.new((a[j], a[j + 1], b[j + 1])); bm.faces.new((a[j], b[j + 1], b[j]))
                elif (i, j) in ((0, 7), (2, 0)):
                    bm.faces.new((a[j], a[j + 1], b[j])); bm.faces.new((a[j + 1], b[j + 1], b[j]))
                else:
                    bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
        ob = outward(p.add(bm, m, 0, True))
        if way < 0:
            ob.data.flip_normals()
    q = lambda x, a, r=1.635: Vector((x, -0.08 + math.sqrt(r * r - x * x) * math.cos(math.radians(a)), math.sqrt(r * r - x * x) * math.sin(math.radians(a))))
    p.pipe([q(x * 1.06, 59.4) for x in (-1, -0.7, -0.35, 0, 0.35, 0.7, 1)], 0.045, "yellow", 5)
    # What it talks and breathes by: an aerial on one side, a box and two hoses behind.
    p.pipe([(1.62, -0.2, 0.2), (1.66, -0.34, 0.9), (1.66, -0.4, 1.5)], 0.03, "gun", 5, 0.6)
    g.lathe([(0, -0.05), (0.05, 0), (0, 0.06)], (1.66, -0.4, 1.53), "white", 6)
    p.box((0.86, 0.3, 0.52), (0, -1.38, -0.36), "plate", rot=(-14, 0, 0), bevel=0.05)
    # The seam where the two halves of the shell close, and the clips along it.
    seam = [Vector((1.435 * math.sin(math.radians(a)), -1.435 * math.cos(math.radians(a)) * math.cos(0.25), 1.435 * math.cos(math.radians(a)) * math.sin(0.25))) for a in (-78, -52, -26, 0, 26, 52, 78)]
    p.pipe(seam, 0.022, "socket", 4)
    for a in (-52, -26, 26, 52):
        q = Vector((1.44 * math.sin(math.radians(a)), -1.44 * math.cos(math.radians(a)) * math.cos(0.25), 1.44 * math.cos(math.radians(a)) * math.sin(0.25)))
        p.box((0.1, 0.05, 0.2), q, "steel", rot=(-14, 0, a), bevel=0)
    p.box((0.5, 0.1, 0.12), (0, -1.55, -0.26), "gun", rot=(-14, 0, 0), bevel=0)
    for s in (-1, 1):
        p.pipe([(s * 0.3, -1.44, -0.55), (s * 0.34, -1.5, -0.82), (s * 0.3, -1.3, -1.02)], 0.08, "rubber", 6)
    return [p, g, helmet_bubble("HelmetMoonGlass")]


def helmet_dive():
    p, g = kit("HelmetDive")
    edge = lambda a: 66 + 10 * max(0, -math.sin(math.radians(a)))
    at = helmet_shell(p, 1.5, edge, "yellow", "socket", "gun", 18, 3, 0.12)
    # The collar sits on the shoulders like a plate, and eight big nuts hold the hat to it.
    p.lathe([(1.1, -1.0), (1.64, -1.2), (1.7, -1.1), (1.38, -0.95), (1.36, -0.74), (1.1, -0.72), (1.1, -1.0)], (0, 0, 0), "plate", 16, caps=False)
    p.lathe([(1.36, -0.92), (1.45, -0.89), (1.45, -0.81), (1.36, -0.78)], (0, 0, 0), "brass", 16, caps=False)
    for i in range(8):
        a = math.tau * (i + 0.5) / 8
        p.lathe([(0.15, -0.04), (0.11, 0.17), (0, 0.19)], (1.53 * math.cos(a), 1.53 * math.sin(a), -1.05), "brass", 5, caps=False)
    # The ring of the window, cast thick, its bolts going round.
    c, r = math.cos(math.radians(64)) * 1.5, math.sin(math.radians(64)) * 1.5
    ring_ = [Vector((q.x, q.y, q.z)) for q in (at(1.5, 360 * i / 18, edge(360 * i / 18)) for i in range(18))]
    for i in range(1, 18, 2):
        q = ring_[i]
        if q.z > -0.6:
            p.lathe([(0.085, 0), (0.06, 0.09), (0, 0.09)], q + Vector((0, 0.03, 0)), "brass", 5, rot=(-90, 0, 0), caps=False)
    p.loft([[q * k + Vector((0, d, 0)) for k, d in ((0.955, 0.02), (1.05, 0.0), (1.05, -0.12), (0.955, -0.12))] for q in [*ring_, ring_[0]]], "gun", caps=(False, False))
    # Three bars stand off from it: one over the brow, one beside each cheek. None of them is in front of a face.
    def bar(turn, spread, out_=1.76):
        pts = []
        for k in range(6):
            t = turn - spread + 2 * spread * k / 5
            away = 47 if 0 < k < 5 else 66
            pts.append(at(out_ if 0 < k < 5 else 1.48, t, away))
        p.pipe(pts, 0.075, "steel", 5)
    bar(90, 44)
    bar(4, 30)
    bar(176, 30)
    for s in (-1, 1):
        # A small round window at each side, a valve wheel on one and the hose on the other.
        out_ = Vector((s * 1, -0.12, 0.12)).normalized()
        p.lathe([(0.46, -0.12), (0.46, 0.08), (0.34, 0.1), (0.34, 0.02)], out_ * 1.47, "gun", 10, rot=turned(out_), caps=False)
        facing(p.lathe([(0.35, 0.03), (0, 0.09)], out_ * 1.47, "glass", 10, rot=turned(out_), caps=False), out_)
        beam(p, out_ * 1.6 + Vector((0, 0, -0.36)), out_ * 1.6 + Vector((0, 0, 0.36)), 0.06, 0.06, "gun")
    # A lamp on the crown in a cage, and a handle to lift it all by.
    way = Vector((0, 1, 0.1)).normalized()
    lamp = Vector((0, 0.42, 1.62))
    p.lathe([(0.14, -0.34), (0.26, -0.2), (0.28, 0.1), (0.22, 0.11)], lamp, "gun", 12, rot=turned(way))
    facing(g.lathe([(0.22, 0.1), (0.14, 0.17), (0, 0.2)], lamp, "white", 12, rot=turned(way), caps=False), way)
    p.box((0.2, 0.4, 0.3), (0, 0.3, 1.46), "gun", bevel=0.03)
    p.pipe([(0, -0.1, 1.46), (0, -0.16, 1.68), (0, -0.55, 1.6), (0, -0.7, 1.28)], 0.06, "steel", 5)
    # The air: from a brass elbow low on the right, round behind, to where it meets the pack.
    p.lathe([(0.2, 0), (0.2, 0.12), (0.15, 0.14), (0.15, 0.26)], Vector((1.12, -0.86, -0.42)), "brass", 10, rot=turned((0.8, -0.62, -0.1)))
    p.pipe([(1.3, -1.0, -0.44), (1.34, -1.28, -0.42), (1.02, -1.62, -0.4), (0.5, -1.76, -0.46), (0.12, -1.66, -0.56), (0, -1.46, -0.6), (0, -1.2, -0.6)], 0.13, "rubber", 7)
    for q, d in (((1.17, -1.47, -0.41), (-0.7, -0.7, 0)), ((0.76, -1.7, -0.43), (-1, -0.3, 0)), ((0.3, -1.73, -0.51), (-1, 0.2, -0.2))):
        p.lathe([(0.17, -0.05), (0.17, 0.05)], q, "steel", 7, rot=turned(d))
    p.lathe([(0.24, 0), (0.24, 0.16), (0.17, 0.3)], (0, -1.32, -0.6), "brass", 10, rot=(90, 0, 0))
    return [p, g, helmet_bubble("HelmetDiveGlass")]


MAKERS["helmets"] = (helmet_moon, helmet_dive)
DENSITY.update({"HelmetMoon": 2.6, "HelmetMoonGlass": 0.7, "HelmetDive": 2.6, "HelmetDiveGlass": 0.7})
_before_the_helmets = moon_places


def moon_places(places):
    _before_the_helmets(places)
    for i, name in enumerate(("HelmetMoon", "HelmetMoonGlass", "HelmetDive", "HelmetDiveGlass")):
        places[name] = (i * 24 - 36, 0, 10, 6, 0)


# ---- the airfields ---------------------------------------------------------------
def hoop(y, w, h, z, lo, hi, n, power=0.8):
    """Points round a body at one place along it: 0 degrees is out to the right, 90 is up."""
    made = []
    for i in range(n + 1):
        a = math.radians(lo + (hi - lo) * i / n)
        c, s = math.cos(a), math.sin(a)
        made.append((w * math.copysign(abs(c) ** power, c), y, z + h * math.copysign(abs(s) ** power, s)))
    return made


def skin(p, rings, lo, hi, n, mats, power=0.8, smooth=True):
    """Plates round a body from one angle to another. `mats` may be one, or one for each stretch between rings."""
    whole = hi - lo >= 360
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        mat = mats if isinstance(mats, str) else mats[i]
        if mat is None:
            continue
        bm = bmesh.new()
        u, v = ([bm.verts.new(q) for q in hoop(*r_, lo, hi, n, power)][:n if whole else n + 1] for r_ in (a, b))
        for k in range(n):
            j = (k + 1) % len(u)
            bm.faces.new((u[k], u[j], v[j], v[k]))
        ob = p.add(bm, mat, 0, smooth)
        for f in ob.data.polygons:
            t = (f.center.y - a[0]) / (b[0] - a[0]) if b[0] != a[0] else 0
            if f.normal.x * f.center.x + f.normal.z * (f.center.z - a[3] - (b[3] - a[3]) * t) < 0:
                f.flip()


def mirrored(points, s):
    return [(s * x, y, z) for x, y, z in points]


def wedge(p, plan, thick, mat, bevel=0.0):
    """A wing or a fin: corners from the root to the tip and back, each with how thick it is there."""
    c = Vector([sum(q[i] for q in plan) / len(plan) for i in range(3)])
    n = (Vector(plan[1]) - Vector(plan[0])).cross(Vector(plan[-1]) - Vector(plan[0])).normalized()
    k = thick if isinstance(thick, (list, tuple)) else [thick] * len(plan)
    p.loft([[Vector(q) + n * side * t / 2 for q, t in zip(plan, k)] for side in (-1, 1)], mat, bevel)


def lattice(p, x, y, z0, z1, w0, w1, bays, mat, leg=0.5, brace=0.3):
    """A square mast of angle iron that narrows as it rises."""
    at = lambda k, t: Vector((x + (w0 + (w1 - w0) * t) / 2 * (1 if k in (0, 3) else -1), y + (w0 + (w1 - w0) * t) / 2 * (1 if k < 2 else -1), z0 + (z1 - z0) * t))
    for k in range(4):
        beam(p, at(k, 0), at(k, 1), leg, leg, mat)
        for i in range(bays):
            a, b = i / bays, (i + 1) / bays
            beam(p, at(k, b), at((k + 1) % 4, b), brace, brace, mat, ends=False)
            beam(p, at(k, a if (i + k) % 2 else b), at((k + 1) % 4, b if (i + k) % 2 else a), brace, brace, mat, ends=False)
    return at


AIR_ROOF = [(47.0, 0), (46.6, 16.5), (41.4, 28.4), (29.0, 33.0), (15.0, 35.0), (0, 35.6)]


def air_roof(out_=0.0):
    side = []
    for x, z in AIR_ROOF:
        k = Vector((x / 47, z / 36)).normalized()
        side.append((x + out_ * k.x, z + (out_ * k.y if z else 0)))
    return side + [(-x, z) for x, z in reversed(side[:-1])]


def air_hangar():
    """96 wide and 62 deep, folded from flat plates over ribs. The doors stand open, stacked to either side."""
    p, g = kit("AirHangar")
    rng = random.Random(8)
    p.box((95, 61, 0.4), (0, 0, 0.2), "concrete", bevel=0)
    for x0, x1, m in ((-0.4, 0.4, "yellow"), (-25.4, -24.6, "yellow"), (24.6, 25.4, "yellow")):
        pane(p, [(x0, -20, 0.44), (x1, -20, 0.44), (x1, 30, 0.44), (x0, 30, 0.44)], m, (0, 0, 1))
    pane(p, [(-37, 27.6, 0.45), (37, 27.6, 0.45), (37, 29.4, 0.45), (-37, 29.4, 0.45)], "hazard", (0, 0, 1))
    outer, inner = air_roof(), air_roof(-0.7)
    ribs = [-29.6, -19.8, -10.0, -0.2, 9.6, 19.4, 26.6]
    for i, (y0, y1) in enumerate(zip(ribs, ribs[1:])):
        for k, ((x0, z0), (x1, z1)) in enumerate(zip(outer, outer[1:])):
            # Sheet by sheet: a few newer ones, a few of glass, a few that have slipped.
            lift = 0.2 if i % 2 else 0.0
            c = Vector((0, 0, 12))
            mid = Vector(((x0 + x1) / 2, 0, (z0 + z1) / 2))
            n = Vector((z1 - z0, 0, x0 - x1)).normalized()
            n = n if n.dot(mid - c) > 0 else -n
            mat = "cladding" if rng.random() < 0.74 else "tarpaper"
            if k in (2, 7) and i % 2:
                mat = "glass"
            pts = [Vector((x0, y0, z0)), Vector((x1, y0, z1)), Vector((x1, y1, z1)), Vector((x0, y1, z0))]
            pane(p, [q + n * lift for q in pts], mat, n)
        for (x0, z0), (x1, z1) in zip(inner, inner[1:]):
            n = Vector((0, 0, 12)) - Vector(((x0 + x1) / 2, 0, (z0 + z1) / 2))
            pane(p, [(x0, y0, z0), (x1, y0, z1), (x1, y1, z1), (x0, y1, z0)], "tarpaper", n)
    for y in ribs[:-1]:
        line = air_roof(0.35)
        archway(p, y - 0.7, y + 0.7, air_roof(1.0), air_roof(-1.9), "gun")
    # A vent runs the length of the ridge, with a row of cowls on it.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, z in ((3.0, 35.0), (2.6, 36.0)) for y in (-26, 16)], "yellow")
    for y in (-22, -13, -4, 5, 13):
        p.box((7.4, 3.0, 0.3), (0, y, 36.0), "gun", bevel=0)
    # The back wall: sheet to the shape of the roof, a tall row of lit windows, two fans and a small door.
    prism(p, air_roof(-0.4), -30.4, -29.8, "cladding")
    for x in (-30, -20, -10, 10, 20, 30):
        p.box((6.6, 0.5, 7.0), (x, -29.6, 20.5), "gun", bevel=0)
        for u in (-1.6, 1.6):
            g.box((2.8, 0.2, 6.2), (x + u, -29.3, 20.5), "white", bevel=0)
        pane(p, [(x + u, -30.46, z) for u, z in ((-3, 17.4), (3, 17.4), (3, 23.6), (-3, 23.6))], "glass", (0, -1, 0))
    p.lathe([(4.4, 0), (4.4, 0.9), (3.9, 0.9), (3.7, 0.1), (0, 0.1)], (0, -29.8, 27.0), "gun", 14, rot=(-90, 0, 0), caps=False)
    for k in range(6):
        a = k * math.pi / 3 + 0.2
        p.box((3.4, 0.16, 1.2), (1.9 * math.cos(a), -29.3, 27 + 1.9 * math.sin(a)), "steel", rot=(28, -math.degrees(a), 0), bevel=0)
    p.box((5.2, 0.6, 8.0), (36, -30.5, 4.4), "yellow", bevel=0)
    # Behind: bars across the sheet, a flue at each side, a heater on the ground and its pipe.
    for z, half in ((9.4, 46), (15.2, 45.6), (25.4, 42)):
        p.box((half * 2, 0.4, 0.6), (0, -30.6, z), "gun", bevel=0)
    for x, h in ((-39.5, 30.0), (4.6, 33.4)):
        p.lathe([(1.1, 0.4), (1.1, h - 1.4), (1.8, h - 1.0), (1.8, h), (0, h + 0.4)], (x, -30.0, 0), "steel", 8)
    p.box((9.0, 1.4, 6.0), (-31.0, -30.3, 3.2), "plate", bevel=0)
    for u in (-2.2, 2.2):
        p.lathe([(1.8, 0), (1.8, 0.3), (0, 0.1)], (-31.0 + u, -31.0, 3.4), "gun", 8, rot=(90, 0, 0), caps=False)
    p.pipe([(-35.4, -30.4, 5.0), (-37.4, -30.4, 5.4), (-38.6, -30.2, 7.0)], 0.6, "steel", 6)
    # The face: a frame of heavy plate that carries the rails the doors slide on.
    line = air_roof(1.0)
    ring_ = mouth_line(line, 37.2, 27.2)
    for i, (x, z) in enumerate(ring_):
        if z < 1:
            ring_[i] = (math.copysign(37.2, x), 0)
    archway(p, 26.6, 28.6, line, ring_, "plate")
    archway(p, 28.4, 29.3, air_roof(1.0), air_roof(-0.9), "yellow")
    for s in (-1, 1):
        # Three leaves a side, one before the other, each ribbed and braced.
        for k, (x, y) in enumerate(((40.2, 30.3), (42.0, 29.5))):
            p.box((6.6, 0.6, 25.6), (s * x, y, 13.2), "cladding" if k else "plate", bevel=0)
        for z in (0.8, 9.0, 17.4, 25.4):
            p.box((6.8, 0.8, 0.8), (s * 40.2, 30.4, z), "yellow", bevel=0)
        for z0, z1 in ((1, 9), (9, 17.4), (17.4, 25.4)):
            beam(p, (s * 37.2, 30.6, z0), (s * 43.2, 30.6, z1), 0.5, 0.5, "yellow", ends=False)
        p.box((6.62, 0.3, 4.4), (s * 40.2, 30.6, 3.2), "hazard", bevel=0)
        p.box((1.0, 3.4, 27.2), (s * 37.0, 27.6, 13.6), "yellow", bevel=0)
        g.box((0.4, 0.5, 21.6), (s * 36.7, 29.4, 16.0), "white", bevel=0)
        # Legs that prop the frame.
        p.hull([(s * x, y, z) for x, y, z in ((44.6, 28.4, 0), (47.8, 28.4, 0), (44.6, 30.8, 0), (47.8, 30.8, 0), (44.6, 28.4, 15), (46.2, 28.4, 15), (44.6, 29.0, 15), (46.2, 29.0, 15))], "gun")
    p.box((80, 3.0, 1.0), (0, 30.0, 27.7), "gun", bevel=0)
    p.box((74, 0.5, 0.5), (0, 30.8, 27.0), "yellow", bevel=0)
    g.box((73, 0.5, 0.4), (0, 29.4, 27.0), "white", bevel=0)
    # Over the way in: six windows, and lamps that light the apron.
    for x in (-22.5, -13.5, -4.5, 4.5, 13.5, 22.5):
        p.box((7.0, 0.5, 2.6), (x, 28.7, 30.2), "gun", bevel=0)
        g.box((6.2, 0.2, 1.8), (x, 28.95, 30.2), "white", bevel=0)
    for x in (-30, -10, 10, 30):
        rod(p, (x, 30, 28.2), (x, 30, 29.4), 0.2, "gun", 4, caps=False)
        p.box((2.6, 1.2, 1.4), (x, 30.6, 29.4), "yellow", rot=(-28, 0, 0), bevel=0)
        g.box((2.2, 0.2, 1.0), (x, 31.12, 29.12), "white", rot=(-28, 0, 0), bevel=0)
    # Lamps in the roof, and a crane that runs the length of it.
    for y in (-15, -5, 5, 15):
        for x in (-18, 18):
            rod(p, (x, y, 29.6), (x, y, 33.4), 0.14, "gun", 4, caps=False)
            lamp_bay(p, g, x, y, 29.0, 2.0)
    for s in (-1, 1):
        p.box((1.0, 54, 1.4), (s * 34, -2.6, 26.4), "yellow", bevel=0)
        for y in (-19.8, -10, -0.2, 9.6, 19.4):
            beam(p, (s * 34, y, 27.2), (s * 37.4, y, 29.2), 0.5, 0.5, "gun", ends=False)
    p.box((68, 1.6, 1.8), (0, -15, 27.6), "yellow", bevel=0)
    p.box((4.6, 3.6, 2.2), (-14, -15, 26.4), "gun", bevel=0)
    rod(p, (-14, -15, 20.4), (-14, -15, 25.4), 0.16, "steel", 4, caps=False)
    p.box((1.2, 1.0, 1.6), (-14, -15, 19.8), "red", bevel=0)
    # Left: a wall of tools over benches, and red cupboards of drawers.
    m = Matrix.Translation((-43.6, 0, 0)) @ Matrix.Rotation(math.radians(-90), 4, "Z")
    at = lambda x, y, z: m @ Vector((x, y, z))
    turn = (0, 0, -90)
    p.box((26, 0.5, 9.0), at(4, 0.2, 10.0), "plank", rot=turn, bevel=0)
    p.box((26.6, 0.8, 0.5), at(4, 0.3, 14.7), "yellow", rot=turn, bevel=0)
    for k in range(11):  # Spanners in order of size, then saws, then hoops of hose.
        x = 15.6 - k * 1.5
        h = 1.6 + k * 0.32
        if k < 7:
            p.box((0.4, 0.3, h), at(x, 0.6, 12.6 - h / 2), "steel", rot=turn, bevel=0)
            p.box((1.0, 0.34, 0.6), at(x, 0.6, 12.6), "steel", rot=turn, bevel=0)
        else:
            p.box((1.0, 0.3, 3.2 - (k % 3) * 0.7), at(x + 0.3, 0.6, 10.6), ("red", "yellow", "gun")[k % 3], rot=(0, 0 if k % 2 else 14, -90), bevel=0)
    for x in (-5.6, -2.2):
        p.lathe([(1.4, -0.2), (1.4, 0.2), (0.9, 0.2), (0.9, -0.2)], at(x, 0.7, 10.6), "rubber", 9, rot=(0, 90, 0), caps=False)
    p.box((27, 3.4, 0.5), at(4, 2.0, 5.2), "steel", rot=turn, bevel=0)
    for x, mat in ((14.4, "red"), (10.2, "red"), (-3.0, "plate"), (-7.2, "plate")):
        p.box((3.8, 3.0, 4.6), at(x, 1.9, 2.7), mat, rot=turn, bevel=0)
        for z in (1.6, 2.7, 3.8):
            p.box((3.0, 0.2, 0.24), at(x, 3.5, z), "steel", rot=turn, bevel=0)
    p.lathe([(1.2, 0), (1.2, 1.4), (0.7, 1.5), (0.7, 2.2), (0, 2.2)], at(3.0, 2.0, 5.4), "gun", 8)
    # Right: a platform on wheels with steps up to it, high enough to stand beside a cockpit.
    x, y = 31, -6
    for sx in (-3.4, 3.4):
        for sy in (-5.4, 5.4):
            beam(p, (x + sx, y + sy, 1.0), (x + sx, y + sy, 10.6), 0.5, 0.5, "yellow", ends=False)
            p.lathe([(0.8, -0.3), (0.8, 0.3)], (x + sx, y + sy, 1.2), "rubber", 8, rot=(0, 90, 0))
        beam(p, (x + sx, y - 5.4, 2.0), (x + sx, y + 5.4, 9.8), 0.35, 0.35, "yellow", ends=False)
        beam(p, (x + sx, y - 5.4, 9.8), (x + sx, y + 5.4, 2.0), 0.35, 0.35, "yellow", ends=False)
    p.box((7.6, 11.8, 0.4), (x, y, 10.8), "gun", bevel=0)
    for z in (12.3, 14.0):
        p.box((0.25, 11.6, 0.25), (x + 3.6, y, z), "yellow", bevel=0)
        p.box((7.4, 0.25, 0.25), (x, y - 5.7, z), "yellow", bevel=0)
    for sx, sy in ((3.6, -5.7), (3.6, 0), (3.6, 5.7), (-3.6, -5.7)):
        beam(p, (x + sx, y + sy, 10.8), (x + sx, y + sy, 14.0), 0.25, 0.25, "yellow", ends=False)
    for sx in (-1.7, 1.7):
        beam(p, (x + sx, y + 5.8, 10.6), (x + sx, y + 14.4, 0.6), 0.3, 0.9, "yellow")
        beam(p, (x + sx, y + 5.8, 13.8), (x + sx, y + 14.4, 3.8), 0.2, 0.2, "yellow", ends=False)
    for k in range(7):
        p.box((3.2, 1.3, 0.24), (x, y + 6.8 + k * 1.15, 9.4 - k * 1.34), "steel", bevel=0)
    # An engine out on its cradle, drums, and a lamp on a stand turned on it.
    p.lathe([(0, 0), (1.0, 0.2), (2.0, 0.4), (2.2, 1.2), (2.2, 5.0), (1.5, 6.4), (1.5, 8.4), (1.9, 10.4), (1.7, 10.4), (0, 8.6)], (28, -26, 4.4), "steel", 12, rot=(-90, 0, -60), caps=False)
    for q in ((25.8, -24.8), (21.4, -22.3)):
        p.box((3.6, 0.7, 3.4), (q[0], q[1], 2.0), "yellow", rot=(0, 0, 30), bevel=0)
    for k, (dx, dy) in enumerate(((0, 0), (2.7, 0.5), (1.2, 2.5))):
        p.lathe([(1.2, 0), (1.2, 3.6), (0, 3.6)], (-30 + dx, -26 + dy, 0.4), ("red", "gun", "yellow")[k], 9)
    for x, y in ((17, -24), (-24, 8)):
        rod(p, (x, y, 0.4), (x, y, 7.4), 0.16, "gun", 5, caps=False)
        p.box((2.4, 0.5, 0.3), (x, y, 0.55), "yellow", bevel=0)
        p.box((0.5, 2.4, 0.3), (x, y, 0.56), "yellow", bevel=0)
        side = 1 if x > 0 else -1
        p.box((1.0, 3.0, 1.6), (x, y, 7.8), "yellow", rot=(0, side * 18, 0), bevel=0)
        g.box((0.2, 2.6, 1.2), (x + side * 0.56, y, 7.62), "white", rot=(0, side * 18, 0), bevel=0)
    return [p, g]


def air_tower():
    """66 high. Eight-sided and slim, with the lift in a cage up its back, and a cab that leans out to see down."""
    p, g = kit("AirTower")
    t = math.pi / 8
    k8 = lambda r, z, a=0.0: [(r * math.cos(t + i * math.pi / 4), r * math.sin(t + i * math.pi / 4), z) for i in range(8)]
    lathe8 = lambda prof, mat, q=p, **kw: q.lathe(prof, (0, 0, 0), mat, 8, smooth=False, turn=t, **kw)
    # The foot: a low house with a canopy, and a berm of concrete the shaft grows from.
    lathe8([(9.6, 0), (9.6, 0.6), (8.6, 1.0), (0, 1.0)], "concrete")
    lathe8([(7.4, 1.0), (7.0, 7.4), (7.7, 7.6), (7.7, 8.4), (5.0, 9.6)], "plate", caps=False)
    lathe8([(7.52, 1.0), (7.46, 2.6)], "hazard", caps=False)
    p.box((4.6, 1.2, 5.8), (0, 6.6, 3.9), "yellow", bevel=0)
    p.box((3.6, 1.2, 5.0), (0, 6.8, 3.5), "gun", bevel=0)
    g.box((2.6, 0.2, 1.4), (0, 7.5, 5.0), "white", bevel=0)
    p.hull([(x, y, z) for x in (-3.2, 3.2) for y, z in ((6.4, 7.6), (6.4, 6.9), (9.6, 7.2), (9.6, 6.9))], "yellow")
    for s in (-1, 1):
        rod(p, (s * 2.9, 9.2, 0.9), (s * 2.9, 9.2, 7.0), 0.18, "gun", 5, caps=False)
        p.box((0.4, 3.4, 2.4), (s * 6.76, 0, 5.0), "gun", bevel=0)
        g.box((0.2, 2.8, 1.8), (s * 6.98, 0, 5.0), "white", bevel=0)
    # The shaft, plate over plate, each one a little narrower.
    stages = [(8.6, 4.9), (17.0, 4.3), (25.4, 3.85), (33.8, 3.5), (43.4, 3.3)]
    for i, ((z0, r0), (z1, r1)) in enumerate(zip(stages, stages[1:])):
        lathe8([(r0, z0), (r1 + 0.12, z1 - 0.1)], "plate" if i % 2 == 0 else "cladding", caps=False)
        lathe8([(r1, z1 - 0.7), (r1 + 0.5, z1 - 0.6), (r1 + 0.5, z1 + 0.2), (r1 - 0.1, z1 + 0.4)], "gun" if i != 1 else "yellow", caps=False)
        for a in (0, 90, 180):
            # Slits of light up three of its sides.
            c = (r0 + r1) / 2 * math.cos(t)
            q = (c * math.cos(math.radians(a)), c * math.sin(math.radians(a)), (z0 + z1) / 2)
            p.box((0.5, 1.5, 5.4), q, "gun", rot=(0, math.degrees(math.atan2(r1 - r0, z1 - z0)), a), bevel=0)
            g.box((0.66, 0.7, 4.6), q, "white", rot=(0, math.degrees(math.atan2(r1 - r0, z1 - z0)), a), bevel=0)
    # The lift: two rails and rungs behind, with a cage stopped part way.
    for s in (-1, 1):
        beam(p, (s * 1.5, -7.0, 1), (s * 1.5, -6.2, 48), 0.5, 0.5, "yellow", ends=False)
    for i in range(12):
        z = 4 + i * 3.8
        y = -7.0 + 0.8 * (z - 1) / 47
        beam(p, (-1.5, y, z), (1.5, y, z), 0.3, 0.3, "yellow", ends=False)
        if i % 3 == 1:
            for s in (-1, 1):
                beam(p, (s * 1.5, y, z), (s * 1.2, -3.0, z), 0.3, 0.3, "gun", ends=False)
    p.box((3.4, 3.0, 5.0), (0, -8.0, 24.0), "yellow", bevel=0)
    for z, m in ((25.0, "glass"),):
        p.box((3.6, 3.2, 1.8), (0, -8.0, z), m, bevel=0)
    # Under the cab: eight brackets out of the shaft, and a gallery with a rail.
    outward(lathe8([(3.2, 42.6), (4.0, 45.0), (7.6, 48.4)], "gun", caps=False), (0, 0, 0), 2)
    for i in range(8):
        a = i * math.pi / 4 + t
        c, s_ = math.cos(a), math.sin(a)
        beam(p, (3.2 * c, 3.2 * s_, 41.0), (9.0 * c, 9.0 * s_, 48.2), 0.6, 0.9, "yellow")
    lathe8([(3, 48.3), (9.8, 48.3), (9.8, 49.0), (7.0, 49.0)], "gun", caps=False)
    for z in (50.6, 52.2):
        ring_ = k8(9.6, z)
        for a, b in zip(ring_, ring_[1:] + ring_[:1]):
            beam(p, a, b, 0.24, 0.24, "yellow", ends=False)
    for i in range(16):
        a, b = Vector(k8(9.6, 49)[i // 2]), Vector(k8(9.6, 49)[(i // 2 + 1) % 8])
        q = a if i % 2 == 0 else (a + b) / 2
        beam(p, q, q + Vector((0, 0, 3.35)), 0.34, 0.34, "yellow")
    # The cab: a skirt of plate, glass that leans out, a bar at each corner and a deep eave.
    lathe8([(6.6, 49.0), (6.9, 51.2), (6.6, 51.3)], "plate", caps=False)
    outward(lathe8([(6.6, 51.2), (8.2, 57.2)], "white", g, caps=False), (0, 0, 0), 2)
    # Blinds drawn half way down on the side the sun is on, and desks that show against the light.
    for i in (0, 1, 7):
        a, b, c, d = (Vector(k8(r_, z)[j]) for r_, z, j in ((8.18, 56.9, i), (8.18, 56.9, (i + 1) % 8), (7.68, 55.0, (i + 1) % 8), (7.68, 55.0, i)))
        pane(p, [q * 1.0 + Vector((q.x, q.y, 0)) * 0.012 for q in (a, b, c, d)], "gun", Vector((a.x + b.x, a.y + b.y, 0)))
    for i in range(8):
        a, b = Vector(k8(6.72, 51.3)[i]), Vector(k8(6.72, 51.3)[(i + 1) % 8])
        for t_, h in ((0.3, 1.5), (0.66, 1.0)):
            q = a.lerp(b, t_ + 0.06 * (i % 3))
            p.box((1.3, 0.3, h), (q.x, q.y, 51.3 + h / 2), "socket", rot=(0, 0, math.degrees(math.atan2(b.y - a.y, b.x - a.x))), bevel=0)
    for i in range(8):
        a, b = Vector(k8(6.75, 51.0)[i]), Vector(k8(8.35, 57.3)[i])
        beam(p, a, b, 0.5, 0.5, "gun", ends=False)
        a2, b2 = Vector(k8(6.72, 51.0)[(i + 1) % 8]), Vector(k8(8.32, 57.3)[(i + 1) % 8])
        beam(p, (a + a2) / 2, (b + b2) / 2, 0.24, 0.24, "gun", ends=False)
    lathe8([(7.6, 56.8), (9.6, 57.4), (9.7, 58.4), (8.0, 59.2), (5.0, 59.9), (0, 60.0)], "plate", caps=False)
    lathe8([(9.66, 57.5), (9.95, 57.6), (9.95, 58.3), (9.72, 58.4)], "yellow", caps=False)
    # What is on the roof: aerials of three lengths, a bar that sweeps, a box and a red lamp.
    p.box((3.0, 2.2, 1.4), (-2.4, -1.6, 60.6), "gun", bevel=0)
    for x, y, h, r in ((2.8, -2.6, 65.4, 0.22), (4.2, 1.4, 63.6, 0.16), (-4.4, 2.2, 64.4, 0.16)):
        rod(p, (x, y, 59.6), (x, y, h), r, "steel", 5, r * 0.5)
    for z in (62.4, 63.6):
        p.box((2.2, 0.16, 0.16), (2.8, -2.6, z), "steel", bevel=0)
    rod(p, (0, 1.0, 59.9), (0, 1.0, 61.6), 0.5, "gun", 8)
    p.box((7.0, 0.8, 1.1), (0, 1.0, 62.0), "yellow", rot=(0, 0, 24), bevel=0)
    rod(p, (0, -1.0, 59.9), (0, -1.0, 64.6), 0.3, "gun", 6)
    g.lathe([(0.5, 64.6), (0.7, 65.0), (0.7, 65.6), (0.3, 66.0), (0, 66.0)], (0, -1.0, 0), "white", 8)
    return [p, g]


def air_radar():
    p = Made("AirRadar")
    p.box((9.6, 9.6, 0.8), (0, 0, 0.4), "concrete", bevel=0)
    at = lattice(p, 0, 0, 0.8, 22.6, 7.6, 3.6, 4, "yellow", 0.6, 0.34)
    for k in range(4):
        q = at(k, 0)
        p.box((1.5, 1.5, 0.6), (q.x, q.y, 1.0), "gun", bevel=0)
    # A platform for whoever greases it, and a ladder up to that.
    p.box((8.0, 8.0, 0.4), (0, 0, 21.0), "gun", bevel=0)
    for z in (22.6, 24.0):
        for s in (-1, 1):
            p.box((8.0, 0.24, 0.24), (0, s * 3.9, z), "yellow", bevel=0)
            p.box((0.24, 8.0, 0.24), (s * 3.9, 0, z), "yellow", bevel=0)
    for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1), (0, 1), (0, -1), (1, 0), (-1, 0)):
        beam(p, (sx * 3.9, sy * 3.9, 21), (sx * 3.9, sy * 3.9, 24.2), 0.34, 0.34, "yellow")
    works_ladder(p, 0, -4.0, 0.8, 21.4, 0, "steel")
    p.lathe([(1.9, 21.2), (1.9, 23.4), (1.5, 23.8), (1.5, 25.4), (1.8, 25.5), (1.8, 26.0), (0, 26.0)], (0, 0, 0), "plate", 14)
    p.lathe([(1.9, 24.0), (2.1, 24.1), (2.1, 24.8), (1.9, 24.9)], (0, 0, 0), "gun", 14, caps=False)
    p.box((2.4, 1.8, 1.8), (0.4, 2.2, 22.2), "red", bevel=0)
    # Its cupboard, with the cable that comes down to it.
    p.box((3.4, 2.4, 4.4), (0.2, 0.2, 3.0), "plate", bevel=0.12)
    p.box((2.6, 0.2, 3.2), (0.2, 1.44, 3.0), "gun", bevel=0)
    p.pipe([(0.6, -0.4, 5.0), (0.8, -0.8, 9.0), (0.4, -0.4, 16.0), (0.6, 0.2, 21.2)], 0.22, "rubber", 5)
    # The dish. Bars, bent and tied, that the wind goes through. It looks along +Y.
    d = Made("AirRadarDish")
    sheet = lambda u, v: Vector((9.0 * u, 3.6 * u * u + 1.3 * v * v - 1.0, 5.4 + 4.6 * v * (1 - 0.28 * u * u)))
    for j in range(9):
        v = j / 4 - 1
        heavy = j in (0, 8)
        d.pipe([sheet(i / 3 - 1, v) for i in range(7)], 0.26 if heavy else 0.13, "yellow" if heavy else "steel", 4 if heavy else 3)
    for i in range(7):
        u = i / 3 - 1
        for a, b in ((-1, -0.34), (-0.34, 0.34), (0.34, 1)):
            q, r_ = sheet(u, a), sheet(u, b)
            beam(d, q - Vector((0, 0.3, 0)), r_ - Vector((0, 0.3, 0)), 0.28, 0.5, "yellow" if abs(u) == 1 else "plate", up=(0, 1, 0))
    # What carries it: a yoke, a spine, a weight behind; and before it a horn on two arms.
    d.lathe([(1.7, 0), (1.7, 0.7), (1.2, 1.0), (1.2, 1.6), (0, 1.6)], (0, 0, 0), "gun", 12)
    d.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.0, -1.6, 1.2), (1.0, 0.9, 1.2), (0.6, -1.5, 6.4), (0.6, -0.9, 6.4))], "yellow", 0.12)
    d.box((9.0, 0.7, 0.8), (0, -1.0, 5.4), "gun", bevel=0)
    d.box((3.6, 1.8, 2.2), (0, -3.0, 3.0), "gun", bevel=0.15)
    d.box((1.0, 2.0, 0.8), (0, -1.8, 3.0), "yellow", bevel=0)
    for s in (-1, 1):
        beam(d, (s * 0.7, 0.4, 1.4), (s * 0.25, 6.4, 4.4), 0.3, 0.4, "steel", ends=False)
    d.box((1.0, 1.0, 1.4), (0, 6.6, 5.0), "gun", bevel=0)
    d.hull([(s * x, y, 5.2 + t_ * z) for s in (-1, 1) for t_ in (-1, 1) for x, y, z in ((0.4, 6.2, 0.4), (0.9, 5.2, 1.1))], "red")
    return [p, d]


def air_sock():
    p = Made("AirSock")
    p.box((3.4, 3.4, 0.7), (0, 0, 0.35), "concrete", bevel=0.15)
    p.lathe([(0.7, 0.7), (0.7, 1.1), (0.3, 1.2), (0.22, 15.0), (0, 15.0)], (0, 0, 0), "plate", 7)
    for z in (4.4, 7.6):
        p.lathe([(0.32, z), (0.3, z + 1.6)], (0, 0, 0), "red", 7, caps=False)
    # A hoop on a swivel keeps its mouth open; it sags as it goes, and each band has slipped a little.
    n = 12
    rings = []
    for i in range(6):
        t_ = i / 5
        y, r_, z = 0.9 + 9.6 * t_, 1.25 - 0.62 * t_, 13.9 - 2.1 * t_ ** 1.7
        rings.append((y, r_ * (1.0 if i % 2 else 0.95), r_ * (1.0 if i % 2 == 0 else 0.93), z + 0.12 * math.sin(i * 2.1)))
    skin(p, rings, 0, 360, n, ["sockred", "sockwhite", "sockred", "sockwhite", "sockred"], 1.0)
    first = len(p.parts)
    skin(p, [(y, w - 0.05, h - 0.05, z) for y, w, h, z in rings], 0, 360, n, ["sockred", "sockwhite", "sockred", "sockwhite", "sockred"], 1.0)
    for ob in p.parts[first:]:
        ob.data.flip_normals()
    ring_ = hoop(0.9, 1.27, 1.22, 13.9, 0, 360, n, 1.0)
    p.pipe(ring_, 0.1, "steel", 4)
    for s in (-1, 1):
        beam(p, (0, 0, 13.9 + s * 0.4), (0, 0.9, 13.9 + s * 1.2), 0.16, 0.16, "steel")
    return [p]


def air_missile(p, x, y, z, long=8.6, r=0.42, mat="white"):
    p.lathe([(r * 0.7, 0), (r, 0.3), (r, long * 0.78), (r * 0.72, long * 0.92), (0, long)], (x, y, z), mat, 8, rot=(-90, 0, 0))
    p.lathe([(r * 1.06, long * 0.62), (r * 1.06, long * 0.7)], (x, y, z), "red", 8, rot=(-90, 0, 0), caps=False)
    for k in range(2):
        for y0, w, c in ((0.3, 1.0, 1.5), (long * 0.5, 0.75, 1.2)):
            p.box((w * 2, c, 0.12), (x, y + y0 + c / 2, z), "gun", rot=(0, 45 + 90 * k, 0), bevel=0)


def air_fighter():
    """46 long, 34 across, and most of it is engine: a mouth, a barrel behind that, and a pilot sat on top."""
    p, g = kit("AirFighter")
    # The barrel. One round duct from the lip to the nozzle, wider than anything else on it.
    duct = [(11.6, 3.3, 3.2, -1.7), (10.6, 3.6, 3.5, -1.65), (5, 3.75, 3.6, -1.4), (-2, 3.7, 3.5, -0.9), (-9, 3.45, 3.3, -0.35), (-15, 3.0, 2.95, 0.05), (-18.4, 2.7, 2.7, 0.2)]
    skin(p, duct, 0, 360, 18, ["yellow", "gun", "gun", "gun", "gun", "slate"], 1.0)
    along(p, [(3.3, 11.6), (2.85, 11.9), (2.7, 11.2), (2.6, 7.4), (0, 7.4)], (0, 0, -1.7), "socket", 18, caps=False)
    along(p, [(0.9, 7.4), (0.7, 8.6), (0, 9.4)], (0, 0, -1.7), "steel", 10, caps=False)
    for k in range(9):
        a = k * math.tau / 9
        p.box((1.7, 0.14, 0.75), (1.7 * math.cos(a), 7.8, -1.7 + 1.7 * math.sin(a)), "steel", rot=(38, -math.degrees(a), 0), bevel=0)
    # What sits on it: nose, seat and spine, white over grey.
    top = [(22.6, 0.35, 0.3, 1.55), (21.4, 0.95, 0.7, 1.6), (18.4, 1.75, 1.2, 1.75), (14.0, 2.35, 1.7, 1.9), (9.0, 2.7, 2.2, 1.9), (3.0, 2.9, 2.6, 1.6), (-4.0, 2.8, 2.7, 1.4), (-11.0, 2.4, 2.5, 1.1), (-17.0, 1.7, 2.2, 0.9), (-18.7, 1.1, 1.3, 0.9)]
    skin(p, top, -14, 194, 10, ["gun", "gun", "plate", "plate", "plate", "plate", "plate", "yellow", "gun"], 0.82)
    skin(p, top, 194, 346, 6, "gun", 0.82)
    p.lathe([(0.42, 0), (0.14, 0.5), (0.06, 1.0), (0, 1.0)], (0, 22.45, 1.55), "steel", 6, rot=(-90, 0, 0))
    # A chin fairing between the nose and the lip.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.5, 15.6, 0.7), (2.4, 11.2, 0.9), (0.5, 15.0, 0.2), (1.9, 11.0, 1.4))], "gun")
    # The canopy: framed glass, a line of light where it shuts, and a hump behind it.
    glass = [(15.4, 0.35, 0.2, 3.1), (13.8, 1.05, 0.95, 3.2), (11.0, 1.5, 1.75, 3.35), (8.0, 1.6, 2.1, 3.5), (5.2, 1.5, 1.9, 3.6)]
    skin(p, glass, 0, 180, 8, "glass", 0.9)
    skin(p, [(5.2, 1.6, 2.0, 3.6), (2.0, 1.55, 1.75, 3.5), (-3.0, 1.2, 1.25, 3.2), (-10.0, 0.7, 0.8, 2.6)], 0, 180, 8, "plate", 0.9)
    p.pipe([(x * 1.02, y, 3.5 + (z - 3.5) * 1.03) for x, y, z in hoop(8.0, 1.62, 2.1, 3.5, 0, 180, 8, 0.9)], 0.11, "plate", 4)
    p.pipe([(x * 1.02, y, z) for x, y, z in hoop(5.3, 1.62, 2.02, 3.6, 0, 180, 8, 0.9)], 0.16, "yellow", 4)
    for s in (-1, 1):
        g.pipe([(s * w * 1.1, y, z + 0.02) for y, w, h, z in glass], 0.09, "white", 4)
    g.box((0.7, 0.12, 0.16), (0, 15.5, 3.16), "white", bevel=0)
    for s in (-1, 1):
        # Wings: thick and short. Swept hard at the root, then a kink, and a panel that droops.
        root, kink, tip = 3.0, 9.6, 16.2
        wedge(p, mirrored([(root, 5.4, 0.1), (kink, -2.6, 0.35), (kink, -12.0, 0.35), (root, -13.0, 0.1)], s), [1.5, 1.0, 0.8, 1.1], "plate")
        wedge(p, mirrored([(kink, -2.6, 0.35), (tip, -5.4, -1.0), (tip, -11.0, -1.0), (kink, -12.0, 0.35)], s), [1.0, 0.5, 0.4, 0.8], "plate")
        # Leading edges in bare metal, a yellow panel out by the tip, flaps with a gap.
        p.pipe([(s * root, 5.7, 0.1), (s * kink, -2.4, 0.35), (s * tip, -5.2, -1.0)], 0.42, "steel", 6, 0.55)
        wedge(p, mirrored([(12.4, -4.2, -0.2), (14.9, -5.2, -0.72), (14.9, -10.6, -0.72), (12.4, -11.0, -0.2)], s), [0.95, 0.72, 0.62, 0.86], "yellow")
        p.box((5.6, 1.8, 0.34), (s * 6.4, -13.0, 0.25), "gun", rot=(-6, 0, 0), bevel=0)
        p.box((5.0, 1.5, 0.28), (s * 12.7, -11.8, -0.3), "gun", rot=(-6, s * 11.6, 0), bevel=0)
        # Rails on the tips.
        p.lathe([(0.12, 0), (0.42, 0.8), (0.42, 5.6), (0.2, 7.0), (0, 7.0)], (s * 16.55, -11.6, -1.08), "gun", 8, rot=(-90, 0, 0))
        g.lathe([(0, 6.7), (0.3, 6.5), (0.24, 7.2), (0, 7.5)], (s * 16.55, -11.6, -1.08), "white", 6, rot=(-90, 0, 0))
        # A shoulder that blends wing and barrel, with a gill in it to let the heat out.
        p.hull(mirrored([(2.4, 7.0, 1.4), (2.6, -11.0, 1.4), (4.6, 1.2, 0.7), (4.7, -9.0, 0.7), (3.2, 3.4, -0.6), (3.2, -10.0, -0.4)], s), "plate")
        for k in range(4):
            p.box((0.3, 1.0, 1.4), (s * 3.7, 0.6 - k * 1.5, 1.35), "socket", rot=(0, s * -58, 0), bevel=0)
        # Foreplanes.
        wedge(p, mirrored([(2.5, 11.6, 1.9), (6.9, 8.4, 2.5), (6.9, 6.8, 2.5), (2.5, 7.6, 1.9)], s), [0.5, 0.22, 0.2, 0.42], "yellow")
        p.lathe([(0.55, 0), (0.55, 0.3), (0, 0.4)], (s * 2.55, 9.4, 1.9), "gun", 8, rot=(0, s * 90, 0), caps=False)
        # Fins, leaning apart, each with a rudder and a cap.
        lean = lambda y, z: (s * (2.3 + (z - 1.6) * 0.42), y, z)
        wedge(p, [lean(-7.4, 1.8), lean(-13.2, 8.2), lean(-17.0, 8.2), lean(-17.0, 1.8)], [0.9, 0.35, 0.3, 0.7], "plate")
        wedge(p, [lean(-17.1, 2.4), lean(-17.1, 7.8), lean(-19.0, 7.6), lean(-18.8, 2.6)], [0.5, 0.26, 0.12, 0.2], "gun")
        wedge(p, [lean(-12.4, 7.4), lean(-13.4, 8.7), lean(-18.2, 8.7), lean(-17.1, 7.4)], [0.52, 0.4, 0.3, 0.44], "yellow")
        # Tail planes, low and level.
        wedge(p, mirrored([(2.6, -14.4, -0.2), (7.4, -18.4, -0.7), (7.4, -20.6, -0.7), (2.6, -20.0, -0.2)], s), [0.6, 0.24, 0.18, 0.4], "slate")
        # Two missiles a side, on pylons.
        for x, z in ((6.6, -2.0), (10.6, -1.8)):
            p.hull(mirrored([(x - 0.18, y, h) for y, h in ((-2.0, 0.2), (-8.6, 0.2), (-3.4, z + 0.3), (-8.0, z + 0.3))] + [(x + 0.18, y, h) for y, h in ((-2.0, 0.2), (-8.6, 0.2), (-3.4, z + 0.3), (-8.0, z + 0.3))], s), "gun")
            air_missile(p, s * x, -9.6, z, 9.4, 0.5)
        # The step the pilot climbs by, and stripes to keep clear of the mouth.
        p.box((0.16, 1.4, 0.9), (s * 2.62, 12.6, 2.2), "gun", rot=(0, s * 8, 0), bevel=0)
    along(p, [(3.74, 9.0), (3.7, 10.0)], (0, 0, -1.62), "hazard", 18, caps=False)
    # The nozzle: a sleeve and petals, and the ring of fire in it.
    along(p, [(2.75, -18.2), (2.95, -18.8), (2.9, -19.8), (2.2, -22.8), (2.0, -22.8), (2.3, -19.6), (0, -19.4)], (0, 0, 0.2), "steel", 16, caps=False)
    for k in range(8):
        a = (k + 0.5) * math.tau / 8
        beam(p, (2.96 * math.cos(a), -19.0, 0.2 + 2.96 * math.sin(a)), (2.32 * math.cos(a), -22.7, 0.2 + 2.32 * math.sin(a)), 0.5, 0.24, "gun", up=(math.cos(a), 0, math.sin(a)))
    facing(g.lathe([(2.12, 0.0), (1.4, -1.0)], (0, -21.0, 0.2), "white", 16, rot=(90, 0, 0), caps=False), (0, -1, 0))
    # Aerials and a lamp on the spine.
    p.hull([(x, y, z) for x in (-0.08, 0.08) for y, z in ((0.4, 5.0), (-1.6, 4.8), (-1.0, 6.3), (-1.7, 6.3))], "gun")
    g.lathe([(0.24, 0), (0.2, 0.24), (0, 0.3)], (0, -4.6, 4.2), "white", 6)
    return [p, g]


def sub_pen():
    """A bunker on the sea floor: two tunnels under a roof as thick as a house, all of it stained."""
    p, g = kit("SubPen")
    rng = random.Random(17)
    docks = (-22.0, 22.0)
    def tunnel(cx, r=17.0, spring=7.0, n=12, foot=0.0):
        return [(cx + r, foot)] + [(cx + r * math.cos(math.pi * i / n), spring + r * math.sin(math.pi * i / n)) for i in range(n + 1)] + [(cx - r, foot)]
    # The body is one casting with the two docks left out of it.
    front, back = 26.0, -28.0
    top = 27.6
    ends = [[(-49, 0), (-47.4, top), (-39, top), (-39, 0)], [(-5, 0), (-5, top), (5, top), (5, 0)], [(39, 0), (39, top), (47.4, top), (49, 0)]]
    for four in ends:
        pane(p, [(x, front, z) for x, z in four], "bunker", (0, 1, 0))
    for cx in docks:
        arch = tunnel(cx)
        for (x0, z0), (x1, z1) in zip(arch, arch[1:]):
            if x0 != x1:  # Over the arch, strip by strip, so that no triangle has to go round a corner.
                pane(p, [(x0, front, z0), (x1, front, z1), (x1, front, top), (x0, front, top)], "bunker", (0, 1, 0))
            pane(p, [(x0, back, z0), (x1, back, z1), (x1, front, z1), (x0, front, z0)], "bunker", (cx - (x0 + x1) / 2, 0, 7 - (z0 + z1) / 2))
    for s in (-1, 1):
        pane(p, [(s * 49, back, 0), (s * 47.4, back, top), (s * 47.4, front, top), (s * 49, front, 0)], "bunker", (s, 0, 0))
        # Behind it is all shut: a slab, ribbed, with a grille and the pipe that lets the used air out.
        p.hull([(s * 30 + x, y, z) for x in (-3, 3) for y, z in ((-29, 0), (-32, 0), (-29, 25), (-30.6, 25))], "bunker")
        p.box((14, 0.8, 7.0), (s * 14.0, back - 2.9, 17.0), "gun", bevel=0)
        for k in range(4):
            p.box((13, 0.6, 0.5), (s * 14.0, back - 3.4, 14.8 + k * 1.5), "steel", rot=(-35, 0, 0), bevel=0)
        p.pipe([(s * 40, back - 2.6, 0), (s * 40, back - 3.0, 18), (s * 36, back - 3.0, 22), (s * 36, back - 2.6, 27.4)], 0.9, "gun", 6)
    p.box((98, 3.4, 27.6), (0, back - 1.4, 13.8), "bunker", bevel=0)
    # The roof: rounded in front and behind, thicker in the middle, and a chip out of one corner.
    def roof(y, k, low):
        rim = [(-50, low), (-50, low + 4.4 * k), (-47, low + 7.6 * k), (-38, low + 9.8 * k), (-18, low + 11.0 * k), (18, low + 11.0 * k), (38, low + 9.8 * k), (47, low + 7.6 * k), (50, low + 4.4 * k), (50, low)]
        return [(x, y, z) for x, z in rim]
    p.loft([roof(-32, 0.55, 27.0), roof(-29.5, 0.88, 27.0), roof(-20, 1.0, 27.0), roof(24, 1.0, 27.0), roof(29.4, 0.9, 27.0), roof(31.6, 0.62, 27.0), roof(32.0, 0.3, 27.0)], "bunker")
    # Slabs let into the top, a ridge between them, hatches, and an eye that watches over it all.
    for s in (-1, 1):
        p.box((27, 40, 1.0), (s * 21, 0, 37.6), "concrete", rot=(0, s * 3.2, 0), bevel=0)
        for y in (-13, 0, 13):
            p.box((28, 0.9, 1.3), (s * 21, y, 37.6), "gun", rot=(0, s * 3.2, 0), bevel=0)
        p.lathe([(3.0, 0), (3.0, 1.2), (2.2, 1.9), (0, 2.0)], (s * 24, -18, 37.4), "gun", 8)
    p.lathe([(6.0, 36.5), (5.6, 38.2), (0, 38.2)], (0, 14, 0), "bunker", 12)
    p.lathe([(4.9, 37.4), (4.7, 39.4), (3.6, 40.8), (1.4, 41.6), (0, 41.6)], (0, 14, 0), "plate", 12)
    for k in range(5):
        a = math.radians(90 + (k - 2) * 27)
        g.box((1.7, 0.3, 0.8), (4.78 * math.cos(a), 14 + 4.78 * math.sin(a), 38.8), "white", rot=(0, 0, math.degrees(a) - 90), bevel=0)
    for x, h in ((-4.0, 47.0), (3.4, 44.5)):
        rod(p, (x, -8, 37), (x, -8, h), 0.3, "gun", 6, 0.14)
    for cx in docks:
        # A steel frame round the mouth, striped at its feet, with a thick lip of yellow.
        arch, inner = tunnel(cx, 18.6), tunnel(cx, 16.6)
        archway(p, front - 0.6, front + 1.6, arch, inner, "gun")
        lip = list(zip(tunnel(cx, 17.7), tunnel(cx, 16.5)))
        for (a, b), (c, d) in zip(lip, lip[1:]):
            pane(p, [(a[0], front + 1.68, a[1]), (c[0], front + 1.68, c[1]), (d[0], front + 1.68, d[1]), (b[0], front + 1.68, b[1])], "yellow", (0, 1, 0))
        for s in (-1, 1):
            p.box((2.3, 2.6, 6.0), (cx + s * 17.6, front + 1.2, 3.0), "hazard", bevel=0)
        for k in range(1, 12, 2):
            a = math.pi * k / 12
            bolts(p, [(cx + 18.05 * math.cos(a), front + 1.6, 7 + 18.05 * math.sin(a))], (0, 1, 0), 0.5, "steel", 0.4, 6)
        # Ribs within, a quay along each side with bollards, and lamps over the water.
        for y in (10, -9):
            archway(p, y - 0.9, y + 0.9, tunnel(cx, 17.3), tunnel(cx, 16.0), "gun")
        for s in (-1, 1):
            p.box((3.2, 50, 3.0), (cx + s * 15.4, -2.0, 1.5), "concrete", bevel=0)
            p.box((0.5, 50.2, 0.7), (cx + s * 13.8, -2.0, 2.9), "yellow", bevel=0)
            for y in (18, 0, -18):
                p.lathe([(0.5, 3.0), (0.45, 4.1), (0.9, 4.4), (0, 4.8)], (cx + s * 14.8, y, 0), "gun", 5, caps=False)
            for y in (18, 1, -18):
                p.box((0.7, 6.4, 1.1), (cx + s * 16.6, y, 9.6), "gun", bevel=0)
                g.box((0.5, 5.8, 0.6), (cx + s * 16.2, y, 9.5), "white", bevel=0)
            g.box((0.5, 0.4, 8.4), (cx + s * 16.7, front + 2.2, 11.0), "white", rot=(0, s * -8, 0), bevel=0)
        for y in (19, 5, -9, -22):
            p.box((2.6, 4.0, 0.8), (cx, y, 23.5), "gun", bevel=0)
            g.box((1.9, 3.4, 0.4), (cx, y, 23.0), "white", bevel=0)
        p.box((27.8, front - back, 0.3), (cx, (front + back) / 2, 0.15), "seastonedark", bevel=0)
        # The wall at the end: a round door that is shut, and a ladder of light either side.
        p.lathe([(9.0, 0), (9.0, 1.2), (7.8, 1.6), (7.4, 0.9), (2.2, 2.0), (0, 2.0)], (cx, back, 11.0), "gun", 14, rot=(-90, 0, 0), caps=False)
        for k in range(6):
            a = k * math.pi / 3
            p.box((5.4, 1.0, 1.1), (cx + 4.8 * math.cos(a), back + 1.5, 11 + 4.8 * math.sin(a)), "yellow", rot=(0, -math.degrees(a), 0), bevel=0)
        facing(g.lathe([(9.8, 0.2), (8.9, 0.8)], (cx, back, 11.0), "white", 14, rot=(-90, 0, 0), caps=False), (0, 1, 0))
        # Cradles to set a boat down on.
        for y in (10, -14):
            p.hull([(cx + x, y + dy, z) for dy in (-0.7, 0.7) for x, z in ((-7, 0.2), (7, 0.2), (-6.6, 3.8), (6.6, 3.8), (-5.4, 3.8), (5.4, 3.8))], "gun")
            for s in (-1, 1):
                p.box((3.4, 2.0, 1.0), (cx + s * 5.4, y, 4.2), "rubber", rot=(0, s * -24, 0), bevel=0)
    # Piers: buttresses either end and a broad one between, with a door for divers, pipes and a lamp.
    for x, w in ((-45, 6.4), (0, 7.6), (45, 6.4)):
        p.hull([(x + sx * w / 2 * k, y, z) for sx in (-1, 1) for y, z, k in ((front - 1, 0, 1), (front + 5.4, 0, 1), (front - 1, 26.6, 0.8), (front + 2.4, 22.0, 0.8), (front + 2.0, 26.6, 0.8))], "bunker")
    p.box((4.6, 1.0, 8.0), (0, 30.8, 4.4), "gun", rot=(7.8, 0, 0), bevel=0)
    p.box((3.4, 1.0, 6.6), (0, 31.1, 4.0), "yellow", rot=(7.8, 0, 0), bevel=0)
    g.box((1.6, 0.3, 1.0), (0, 31.5, 6.2), "white", rot=(7.8, 0, 0), bevel=0)
    p.lathe([(0.4, -1.4), (1.7, -0.8), (1.9, 0.6), (1.5, 0.7)], (0, 29.8, 20.4), "gun", 10, rot=(-100, 0, 0))
    facing(g.lathe([(1.55, 0.6), (0, 1.0)], (0, 29.8, 20.4), "white", 10, rot=(-100, 0, 0), caps=False), (0, 1, 0))
    for s in (-1, 1):
        p.pipe([(s * 2.6, 30.4, 10.4), (s * 2.9, 29.6, 15.6), (s * 2.9, 28.9, 25.6), (s * 2.9, 31.6, 27.6)], 0.5, "gun", 6)
        # Steel showing where the corner of the roof has gone.
    for k in range(5):
        p.pipe([(43.0 + k * 0.9, 28.0 + (k % 3) * 0.5, 35.0 - k * 0.5), (43.6 + k, 31.0, 36.2 - k * 0.5), (44.4 + k, 32.4 - (k % 2), 37.6 - k * 0.8)], 0.18, "burnt", 3)
    # Streaks under the roof, a few feet wide where they start and nothing where they end.
    for i in range(16):
        x = rng.uniform(-46, 46)
        if min(abs(x - c) for c in docks) < 9:
            continue
        w, h = rng.uniform(0.6, 1.6), rng.uniform(5, 14)
        pane(p, [(x - w, front + 0.05 + i * 0.02, 27.0), (x + w, front + 0.05 + i * 0.02, 27.0), (x + w * 0.3, front + 0.05 + i * 0.02, 27.0 - h), (x - w * 0.2, front + 0.05 + i * 0.02, 27.0 - h * 0.9)], "seastonedark", (0, 1, 0))
    for s in (-1, 1):
        for i in range(7):
            y, w, h = rng.uniform(-26, 22), rng.uniform(0.7, 1.8), rng.uniform(6, 18)
            x = lambda z: s * (49.06 + i * 0.03 - 1.6 * z / 27.6)
            pane(p, [(x(27), y - w, 27), (x(27), y + w, 27), (x(27 - h), y + w * 0.3, 27 - h), (x(27 - h), y - w * 0.2, 27 - h)], "seastonedark", (s, 0, 0))
    # And what has settled on it.
    spots = [(-49.2, 30, 2), (-44.6, 31.4, 3.0), (3.4, 31.6, 1.2), (47.6, 30.0, 3.4), (-3.2, 30.6, 9.0), (49.4, 12, 7), (-49.0, 4, 10), (-30, 24, 38.0), (-48.6, -14, 32.4)]
    for i, (x, y, z) in enumerate(spots):
        for k in range(4):
            a = k * 2.4 + i
            d = 0.75 * math.sqrt(k + 0.4)
            side = Vector((1 if x > 48 else -1 if x < -48 else 0, 1 if y > 29 else 0, 1 if z > 31 else 0.12)).normalized()
            u = side.cross(Vector((0.2, 0.3, 1) if side.z < 0.8 else (1, 0, 0))).normalized()
            q = Vector((x, y, z)) + u * d * math.cos(a) + side.cross(u) * d * math.sin(a)
            r_ = rng.uniform(0.6, 1.25)
            p.lathe([(r_, -0.5), (r_ * 0.45, r_ * 0.9), (0, r_ * 0.3)], q, "barnacle", 5, rot=turned(side + u * 0.2 * math.cos(a)), smooth=False, caps=False)
    return [p, g]


def air_dart():
    """Flies through water as the other flies through air. The screw is a mesh of its own, at (0, -19.4, 0.2)."""
    p, g = kit("AirDart")
    hullline = [(14.6, 2.75, 2.6, 0.2), (12.0, 3.2, 3.1, 0.25), (7.0, 3.55, 3.5, 0.35), (0.0, 3.5, 3.5, 0.4), (-6.5, 3.0, 3.1, 0.4), (-12.5, 2.1, 2.2, 0.3), (-17.0, 1.35, 1.4, 0.2), (-18.4, 1.15, 1.15, 0.2)]
    skin(p, hullline, 8, 172, 9, ["gun", "yellow", "yellow", "yellow", "yellow", "plate", "gun"], 0.92)
    skin(p, hullline, 172, 368, 9, ["gun", "plate", "plate", "plate", "plate", "plate", "gun"], 0.92)
    # A blunt nose of glass, thick, in a cage of six bars that meet at a ring.
    nose = [(20.5, 0.0, 0.0), (20.3, 1.3, 1.25), (19.4, 2.1, 2.05), (17.4, 2.62, 2.55), (14.6, 2.75, 2.65)]
    p.lathe([(w, y) for y, w, _ in reversed(nose)], (0, 0, 0.2), "glass", 14, rot=(-90, 0, 0), caps=False)
    along(p, [(0.75, 20.2), (1.15, 20.3), (1.1, 20.9), (0.7, 20.9)], (0, 0, 0.2), "gun", 10)
    facing(along(g, [(0.7, 20.85), (0, 21.1)], (0, 0, 0.2), "white", 10, caps=False), (0, 1, 0))
    for k in range(6):
        a = math.radians(30 + k * 60)
        p.pipe([(w * 1.03 * math.cos(a), y, 0.2 + w * 1.03 * math.sin(a)) for y, w, _ in nose[1:]], 0.17, "plate", 4)
    along(p, [(2.7, 14.0), (3.05, 14.1), (3.05, 14.9), (2.7, 15.0)], (0, 0, 0.2), "gun", 18, caps=False)
    # A back like a fish's: a low sail, open at the front to breathe, with a hatch in its side.
    skin(p, [(6.4, 0.9, 1.5, 3.2), (4.6, 1.3, 2.6, 3.2), (0.0, 1.2, 3.0, 3.1), (-5.0, 0.7, 2.6, 2.7), (-9.0, 0.25, 1.8, 2.1)], 0, 180, 8, "plate", 0.85)
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.75, 6.6, 3.4), (0.55, 6.6, 4.6), (1.0, 4.9, 3.6), (0.8, 4.9, 5.3))], "socket")
    wedge(p, [(0, -2.6, 5.4), (0, -6.4, 8.4), (0, -9.4, 8.2), (0, -9.2, 3.0)], [0.9, 0.3, 0.2, 0.5], "yellow")
    g.box((0.3, 1.2, 0.3), (0, -7.8, 8.44), "white", rot=(-4, 0, 0), bevel=0)
    # A belly keel with two lamps in it.
    p.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.6, 12.0, -2.4), (1.6, -5.0, -2.2), (0.9, 9.6, -4.1), (0.9, -3.0, -4.0))], "gun")
    for s in (-1, 1):
        p.lathe([(0.4, -0.9), (0.72, -0.4), (0.75, 0.4), (0.6, 0.42)], (s * 0.95, 10.8, -3.3), "steel", 10, rot=(-96, 0, 0))
        facing(g.lathe([(0.62, 0.38), (0, 0.6)], (s * 0.95, 10.8, -3.3), "white", 10, rot=(-96, 0, 0), caps=False), (0, 1, 0))
        # The fins: out level to a knuckle, then sharply down, swept like a ray's.
        a, b, c = 3.0, 9.0, 14.7
        wedge(p, mirrored([(a, 8.6, 0.6), (b, 1.4, 1.1), (b, -6.4, 1.1), (a, -7.6, 0.6)], s), [1.7, 1.0, 0.7, 1.2], "yellow")
        wedge(p, mirrored([(b, 1.4, 1.1), (c, -4.6, -4.0), (c, -8.8, -4.0), (b, -6.4, 1.1)], s), [1.0, 0.4, 0.3, 0.7], "plate")
        p.pipe([(s * a, 9.0, 0.6), (s * b, 1.7, 1.1), (s * c, -4.4, -4.0)], 0.45, "steel", 6, 0.5)
        p.lathe([(0.75, 0), (0.95, 0.6), (0.95, 6.6), (0.5, 8.4), (0, 8.8)], (s * b, -6.6, 1.1), "gun", 10, rot=(-90, 0, 0))
        g.lathe([(0.52, 8.3), (0.3, 8.9), (0, 9.0)], (s * b, -6.6, 1.1), "white", 8, rot=(-90, 0, 0), caps=False)
        wedge(p, mirrored([(11.6, -1.4, -1.2), (13.1, -3.0, -2.55), (13.1, -8.2, -2.55), (11.6, -7.6, -1.2)], s), [0.82, 0.62, 0.52, 0.7], "hazard")
        g.lathe([(0, -0.5), (0.36, 0), (0, 0.5)], (s * 14.75, -6.6, -4.05), "white", 6)
        # Trailing edges that move.
        p.box((5.2, 1.7, 0.4), (s * 6.0, -7.9, 0.85), "gun", rot=(5, s * -4, 0), bevel=0)
        # Torpedoes: two a side, hung on short pylons, blunt and red at the nose.
        for x, y0, z in ((5.0, -5.6, -1.6), (7.6, -6.6, -1.2)):
            p.hull(mirrored([(x + d, y, h) for d in (-0.2, 0.2) for y, h in ((2.0, 0.6), (-3.6, 0.6), (1.2, z + 0.5), (-3.0, z + 0.5))], s), "gun")
            p.lathe([(0.3, 0), (0.62, 1.4), (0.68, 2.0), (0.68, 7.6)], (s * x, y0, z), "steel", 10, rot=(-90, 0, 0))
            p.lathe([(0.7, 7.5), (0.66, 8.6), (0.34, 9.3), (0, 9.4)], (s * x, y0, z), "red", 10, rot=(-90, 0, 0), caps=False)
            for k in range(2):
                p.box((2.0, 1.2, 0.12), (s * x, y0 + 0.9, z), "gun", rot=(0, 45 + 90 * k, 0), bevel=0)
        # Portholes, a grab rail, gills.
        for y in (10.0, 7.4):
            q = Vector((s * 3.42, y, 0.9))
            p.lathe([(0.68, -0.3), (0.68, 0.28), (0.46, 0.34)], q, "gun", 10, rot=(0, s * 84, 0))
            facing(g.lathe([(0.46, 0.3), (0, 0.42)], q, "white", 10, rot=(0, s * 84, 0), caps=False), (s, 0, 0))
        p.pipe([(s * 2.0, 9.6, 3.2), (s * 2.1, 9.4, 3.9), (s * 2.1, 4.0, 4.0), (s * 2.0, 3.8, 3.3)], 0.12, "steel", 4)
        for k in range(4):
            p.box((0.3, 0.9, 1.6), (s * (2.95 - k * 0.22), -4.6 - k * 1.5, 1.7), "socket", rot=(0, s * -24, s * 8), bevel=0)
    # The hoop round the screw, held by three struts: one up and two down.
    along(p, [(4.5, -21.0), (4.9, -20.4), (5.0, -18.4), (4.6, -16.8), (4.3, -16.7), (4.3, -20.8), (4.5, -21.0)], (0, 0, 0.2), "gun", 20, caps=False)
    along(p, [(4.93, -19.9), (5.12, -19.7), (5.14, -18.9), (4.98, -18.7)], (0, 0, 0.2), "yellow", 20, caps=False)
    for deg in (90, 210, 330):
        a = math.radians(deg)
        w = Vector((math.cos(a), 0, math.sin(a)))
        o = Vector((0, 0, 0.2))
        wedge(p, [o + w * 1.2 + Vector((0, -13.0, 0)), o + w * 4.4 + Vector((0, -16.8, 0)), o + w * 4.4 + Vector((0, -18.2, 0)), o + w * 1.0 + Vector((0, -17.6, 0))], [0.6, 0.4, 0.3, 0.5], "plate")
    for k in range(6):
        a = k * math.tau / 6 + 0.52
        g.box((0.7, 0.3, 0.3), (4.62 * math.cos(a), -16.9, 0.2 + 4.62 * math.sin(a)), "white", rot=(0, 90 - math.degrees(a), 0), bevel=0)
    # The screw, about its own middle.
    q = Made("AirDartScrew")
    along(q, [(1.1, 1.0), (1.15, 0.2), (1.0, -0.9), (0.5, -1.9), (0, -2.1)], (0, 0, 0), "brass", 12)
    for k in range(7):
        a = k * math.tau / 7
        rows = []
        for r_, turn_, w, sweep in ((0.9, 52, 0.7, 0.0), (2.2, 42, 1.15, 0.14), (3.3, 34, 1.1, 0.34), (4.1, 29, 0.45, 0.56)):
            b = a + sweep
            out_, side = Vector((math.cos(b), 0, math.sin(b))), Vector((-math.sin(b), 0, math.cos(b)))
            t_ = math.radians(turn_)
            d = side * math.cos(t_) + Vector((0, 1, 0)) * math.sin(t_)
            n = side * -math.sin(t_) + Vector((0, 1, 0)) * math.cos(t_)
            rows.append([out_ * r_ + d * w * s + n * t2 for s, t2 in ((-1, 0), (0, 0.2), (1, 0), (0, -0.2))])
        q.loft(rows, "brass", smooth=True)
    return [p, g, q]


# The rails of the launch bay: where a craft's skids stand at rest, and the way it goes.
LAUNCH_RISE = 25.0
LAUNCH_FOOT = (22.0, -15.0, 8.4)  # the top of a rail under the middle of a craft that waits on it
LAUNCH_WAY = (0.0, math.cos(math.radians(LAUNCH_RISE)), math.sin(math.radians(LAUNCH_RISE)))


def launch_bay():
    """Dug into the moon, with a roof that tips back so that two rails can climb out under it."""
    p, g = kit("LaunchBay")
    rng = random.Random(29)
    rise = math.tan(math.radians(LAUNCH_RISE))
    tilt = lambda y, base: base + (y - LAUNCH_FOOT[1]) * rise
    # Three walls that run back, cut to the slope; the middle one is thin.
    under = 26.6  # how high the roof's underside is over the waiting craft
    side = [(-29, 0), (31, 0), (31, 5.0), (24, 14.0), (15.0, tilt(15.0, under)), (-24, tilt(-24, under)), (-29, 17)]
    for x0, x1 in ((-46, -41.4), (-1.6, 1.6), (41.4, 46)):
        prism(p, side, x0, x1, "print", "x")
        c = (x0 + x1) / 2
        w = x1 - x0 + 0.8
        # Steel shoes on the slope of each wall, striped at the foot.
        beam(p, (c, 31.2, 5.0), (c, 24.1, 14.2), w, 0.8, "gun")
        beam(p, (c, 24.1, 14.2), (c, 15.2, tilt(15.0, under)), w, 0.8, "yellow", up=(0, 1, 0.4))
        p.box((w, 1.0, 5.0), (c, 31.0, 2.5), "hazard", bevel=0)
    # Dust banked up against the sides, as they do here.
    for s in (-1, 1):
        p.hull([(s * x, y, z) for x, y, z in ((45, -31, 0), (50, -29, 0), (50, 20, 0), (45, 29, 0), (45, 13, 25), (45, -27, 12), (47.4, 8, 14), (47.6, -22, 9))], "regolith")
        for y, h in ((-18, 12), (-4, 18), (9, 24)):
            p.hull([(s * x, y + dy, z) for dy in (-1.5, 1.5) for x, z in ((45, 0), (50, 0), (45.4, h), (46.8, h))], "ceramic")
    # The back wall, doors for each bay in it, and a floor.
    p.box((92, 3, 18), (0, -30.4, 9), "print", bevel=0)
    p.box((92, 58, 0.6), (0, 0, 0.3), "regolith", bevel=0)
    # What the plain behind it sees: round hatches, a ladder of fins to lose heat by, and pipes between the two.
    for s in (-1, 1):
        p.lathe([(4.6, 0), (4.6, 0.8), (3.9, 1.1), (3.6, 0.6), (0, 0.8)], (s * 10, -31.6, 6.4), "ceramic", 14, rot=(90, 0, 0), caps=False)
        for k in range(3):
            p.box((6.4, 0.7, 0.8), (s * 10, -32.3 - k * 0.06, 6.4), "yellow", rot=(0, 60 * k, 0), bevel=0)
        p.box((10.4, 1.0, 1.0), (s * 10, -32.0, 1.0), "gun", bevel=0)
        for k in range(7):
            p.box((0.5, 1.6, 9.0), (s * (21 + k * 2.6), -32.0, 7.6), "plate", bevel=0)
        p.box((18, 0.8, 1.0), (s * 28.8, -32.0, 12.4), "gun", bevel=0)
        p.pipe([(s * 14.4, -32.0, 9.0), (s * 17, -32.2, 13.4), (s * 20, -32.0, 13.6)], 0.6, "foil", 6)
        p.pipe([(s * 38, -32.0, 12.4), (s * 41.4, -32.0, 12.0), (s * 42.4, -31.6, 0.4)], 0.6, "foil", 6)
    p.box((4.0, 0.8, 8.0), (0, -32.2, 4.0), "gun", bevel=0)
    # The roof: four plates of armour a side, laid like tiles, on ribs that show at the lip.
    d = Vector((0, LAUNCH_WAY[1], LAUNCH_WAY[2]))
    up = Vector((0, -LAUNCH_WAY[2], LAUNCH_WAY[1]))
    base = Vector((0, -5.0, tilt(-5.0, under)))
    for s in (-1, 1):
        for i in range(4):
            for j in range(2):
                a = base + d * (-23.6 + i * 11.6) + up * (1.6 + 0.5 * ((i + j) % 2))
                x = s * (11.7 + j * 23.0)
                beam(p, a + Vector((x, 0, 0)), a + d * 12.4 + Vector((x, 0, 0)), 22.2, 1.5, "ceramic" if rng.random() < 0.8 else "plate", up=up, bevel=0.35)
        for x in (0.9, 23.4, 45.8):
            a = base + d * -24.4 + Vector((s * x, 0, 0))
            beam(p, a, a + d * 47.6, 1.8, 2.8, "gun", up=up)
        a = base + d * 23.2 + Vector((s * 23.2, 0, 0))
        beam(p, a + Vector((-22.6, 0, 0)), a + Vector((22.6, 0, 0)), 1.6, 3.4, "yellow", up=up)
        for k in range(6):
            g.box((4.0, 0.4, 0.7), a + d * 0.9 + Vector((-18.5 + k * 7.4, 0, 0)), "white", rot=(LAUNCH_RISE, 0, 0), bevel=0)
    pane(p, [base + d * k + up * 0.1 + Vector((x, 0, 0)) for k, x in ((-24, -46), (-24, 46), (23, 46), (23, -46))], "graphite", -up)
    p.hull([(x, y, z) for x in (-46.4, 46.4) for y, z in ((-31.8, 15), (-31.8, 18), (-26.0, tilt(-26, under) + 3.4), (-27.6, 16))], "ceramic", 0.4)
    # The rails. Each is a ladder of two beams on trestles, lit along both edges.
    for s in (-1, 1):
        o = Vector((s * LAUNCH_FOOT[0], LAUNCH_FOOT[1], LAUNCH_FOOT[2]))
        for u in (-4.0, 4.0):
            a, b = o + d * -11.5 + Vector((u, 0, 0)), o + d * 50.6 + Vector((u, 0, 0))
            beam(p, a - up * 1.1, b - up * 1.1, 1.2, 1.4, "yellow", up=up)
            beam(p, a - up * 0.2, b - up * 0.2, 0.7, 0.4, "steel", up=up)
            for k in range(14):
                q = o + d * (-8 + k * 4.4) + Vector((u * 1.21, 0, 0)) - up * 0.9
                g.box((0.3, 1.9, 0.5), q, "white", rot=(LAUNCH_RISE, 0, 0), bevel=0)
        for k in range(10):
            q = o + d * (-9 + k * 6.5) - up * 1.5
            beam(p, q - Vector((4, 0, 0)), q + Vector((4, 0, 0)), 0.7, 0.7, "gun", ends=False)
            if k < 9:
                e = o + d * (-9 + (k + 1) * 6.5) - up * 1.5
                t_ = 4 if k % 2 else -4
                beam(p, q - Vector((t_, 0, 0)), e + Vector((t_, 0, 0)), 0.4, 0.4, "gun", ends=False)
        for along_ in (4, 20, 35, 47):
            q = o + d * along_ - up * 1.6
            for u in (-4.0, 4.0):
                beam(p, q + Vector((u, 0, 0)), (q.x + u * 1.5, q.y - 1.0, 0.4), 0.9, 0.9, "gun", ends=False)
            if q.z > 11:
                beam(p, (q.x - 5, q.y - 0.5, q.z * 0.5), (q.x + 5, q.y - 0.5, q.z * 0.5), 0.5, 0.5, "gun", ends=False)
                beam(p, (q.x - 4, q.y, q.z), (q.x + 5.6, q.y - 1, 1.0), 0.45, 0.45, "yellow", ends=False)
        # A stop at the very end, and a cable that runs in the middle to throw it.
        p.box((10.4, 1.2, 1.6), o + d * 50.8 - up * 1.0, "hazard", rot=(LAUNCH_RISE, 0, 0), bevel=0)
        beam(p, o + d * -10 - up * 0.9, o + d * 49 - up * 0.9, 0.5, 0.5, "steel", up=up, ends=False)
        # The blast plate: three leaves, tipped up behind, black where the fire has been, on rams.
        for k in (-1, 0, 1):
            q = Vector((o.x + k * 8.4, -25.6 + abs(k) * 1.4, 8.6))
            p.box((8.2, 1.1, 15.0), q, "graphite", rot=(24, 0, k * 14), bevel=0.2)
            p.box((6.2, 0.4, 11.0), q + Vector((-k * 0.2, 0.62, 0.3)), "char", rot=(24, 0, k * 14), bevel=0)
            for z in (4.4, 8.6, 12.8):
                p.box((7.2, 0.5, 0.6), (q.x - k * 0.25, q.y + 1.1 - (z - 8.6) * 0.44, z), "burnt", rot=(24, 0, k * 14), bevel=0)
        for z in (3.4, 5.2):
            g.box((10, 0.3, 0.4), (o.x, -28.6, z + 9.6), "white", bevel=0)
        # Tanks and a hose for whatever waits there.
        x = s * 37.0
        for y, m in ((-19, "foil"), (-12.4, "ceramic")):
            p.lathe([(0, 0.8), (2.0, 1.2), (2.8, 2.6), (2.8, 8.0), (2.0, 9.4), (0, 9.8)], (x, y, 0), m, 10)
            p.lathe([(2.8, 5.0), (3.05, 5.2), (3.05, 6.0), (2.8, 6.2)], (x, y, 0), "gun", 10, caps=False)
        p.pipe([(x, -12.4, 9.6), (x - s * 1.4, -11.6, 11.8), (x - s * 5.4, -11.2, 9.2), (x - s * 9, -11.4, 10.4)], 0.42, "rubber", 6)
        cabinet(p, g, s * 38.6, 2.0, 0.6, 5.4, 2.6, 7.6, -s * 90 + 180, "ceramic")
        for y in (-20, -8, 4):
            z = tilt(y, under) - 3.6
            g.box((0.4, 7.4, 0.6), (s * 41.1, y, z), "white", rot=(LAUNCH_RISE, 0, 0), bevel=0)
            g.box((0.4, 7.4, 0.6), (s * 1.9, y, z), "white", rot=(LAUNCH_RISE, 0, 0), bevel=0)
    # On the roof: a mast, a dish and two vents set to the slope.
    top = lambda k, x: base + d * k + up * 3.0 + Vector((x, 0, 0))
    q = top(4, -34)
    rod(p, q, q + Vector((0, 0, 3.4)), 0.4, "gun", 6)
    little_dish(p, tuple(q + Vector((0, 0, 3.4))), 3.4, 30, 150)
    for x in (30, 37):
        q = top(-10, x)
        p.lathe([(2.0, -1.2), (2.0, 0.8), (2.6, 1.0), (2.6, 1.8), (0, 2.2)], q, "gun", 10)
    return [p, g]


def air_star():
    """A handle, a hammer's head and two barrels held well away from it. It turns on its small jets alone."""
    p, g = kit("AirStar")
    # The handle: a square girder you can see is a girder, boxed in along the top.
    p.loft([eight(y, w, z0, z1, 0.5, 0.7) for y, w, z0, z1 in ((14, 2.0, -1.2, 2.0), (6, 2.1, -1.4, 2.3), (-8, 1.8, -1.3, 2.1), (-17.5, 1.5, -1.1, 1.7))], "ceramic")
    for s in (-1, 1):
        for z in (-1.9,):
            p.pipe([(s * 1.1, 13.5, z), (s * 1.1, -16, z)], 0.3, "foil", 6)
        for k in range(5):
            p.box((0.3, 2.4, 1.5), (s * 2.08 - s * 0.05 * k, 8.6 - k * 4.6, 0.4), "graphite" if k % 2 else "plate", bevel=0)
    for y in (9.4, 1.6, -6.2, -14.0):
        p.loft([eight(y + dy, 2.35 - 0.02 * abs(y - 9), -1.75, 2.55 - 0.03 * abs(y - 6), 0.6, 0.8) for dy in (-0.4, 0.4)], "gun")
    # The head: a block across the front, heavy at both ends, the seat let into the middle of it.
    p.loft([[(x, y * k + 17.0, z * k + 0.4) for y, z in ((-3.0, -1.7), (-2.4, -2.2), (2.6, -2.2), (3.6, -1.2), (3.6, 0.6), (2.0, 2.2), (-2.4, 2.2), (-3.0, 1.6))] for x, k in ((-8.4, 0.8), (-7.6, 1.0), (-3.0, 0.92), (3.0, 0.92), (7.6, 1.0), (8.4, 0.8))], "ceramic")
    for s in (-1, 1):
        # Faces on the hammer: steel plates that have met things.
        p.loft([[(s * x, y * k + 17.0, z * k + 0.4) for y, z in ((-2.4, -1.4), (-2.0, -1.8), (2.2, -1.8), (3.0, -1.0), (3.0, 0.5), (1.7, 1.8), (-2.0, 1.8), (-2.4, 1.3))] for x, k in ((8.3, 0.9), (9.2, 1.0), (9.6, 0.86))], "steel")
        p.box((1.3, 7.0, 4.8), (s * 6.2, 17.2, 0.4), "yellow", bevel=0)
        # A gun under each end, long and thin.
        p.box((1.6, 5.0, 1.3), (s * 6.0, 16.4, -2.5), "gun", bevel=0)
        along(p, [(0.42, 18.6), (0.42, 21.2), (0.3, 21.3), (0.3, 23.0), (0.44, 23.1), (0.44, 23.9), (0.22, 24.0), (0, 23.4)], (s * 6.0, 0, -2.5), "steel", 7)
        g.box((0.5, 0.2, 1.4), (s * 7.6, 20.55, 0.2), "white", bevel=0)
    skin(p, [(20.5, 0.4, 0.1, 0.9), (20.1, 1.3, 1.5, 1.0), (18.5, 2.0, 2.8, 1.1), (16.4, 2.3, 3.5, 1.1), (14.0, 2.0, 3.0, 1.1), (11.0, 1.2, 1.5, 1.4), (9.6, 0.4, 0.3, 1.4)], 0, 180, 8, ["glass", "glass", "glass", "glass", "ceramic", "ceramic"], 0.85)
    for y, w, h in ((18.5, 2.06, 2.86), (16.4, 2.36, 3.56), (14.0, 2.06, 3.06)):
        p.pipe(hoop(y, w, h, 1.0, 0, 180, 8, 0.85), 0.16, "gun", 4)
    for s in (-1, 1):
        # Barrels: fat, wrapped in foil, white at the ends, on a truss of four struts.
        c = Vector((s * 11.4, 0, -0.6))
        along(p, [(1.6, 7.6), (2.6, 7.0), (3.4, 5.0), (3.5, 3.6)], c, "ceramic", 12)
        along(p, [(3.5, 3.6), (3.5, -7.4)], c, "foil", 12, caps=False)
        along(p, [(3.5, -7.4), (3.6, -7.5), (3.6, -11.0), (2.6, -12.6), (2.0, -12.8)], c, "ceramic", 12)
        for y in (3.4, -2.0, -7.3):
            along(p, [(3.5, y - 0.45), (3.8, y), (3.5, y + 0.45)], c, "gun", 12, caps=False)
        along(p, [(3.68, -9.9), (3.68, -8.6)], c, "yellow", 12, caps=False)
        along(p, [(1.3, -12.6), (1.2, -13.6), (2.0, -15.0), (3.1, -18.6), (2.8, -18.6), (1.7, -15.2), (0, -14.6)], c, "graphite", 12, caps=False)
        facing(g.lathe([(2.45, 17.2), (1.6, 15.7), (0, 15.3)], c, "white", 12, rot=(90, 0, 0), caps=False), (0, -1, 0))
        g.lathe([(0, 0), (0.4, 0.1), (0, 0.6)], c + Vector((0, 7.5, 0)), "white", 8, rot=(-90, 0, 0))
        for y0, y1 in ((4.0, 2.6), (-9.0, -7.4)):
            for z in (-1.0, 1.6):
                beam(p, (s * 1.7, y0, z), (c.x - s * 3.2, y1, c.z + (0.8 if z > 0 else -0.8)), 0.55, 0.55, "gun")
        beam(p, (s * 1.7, 4.0, 1.4), (c.x - s * 3.3, -7.2, 0.0), 0.35, 0.35, "steel", ends=False)
        beam(p, (s * 1.7, -9.0, 1.4), (c.x - s * 3.3, 2.4, 0.0), 0.35, 0.35, "steel", ends=False)
        p.pipe([(s * 1.8, -1.0, 2.0), (s * 4.4, -1.6, 2.7), (c.x - s * 2.6, -2.8, 2.2)], 0.3, "rubber", 5)
        # A radiator stood on each barrel, tipped out.
        p.box((0.25, 8.0, 4.4), (c.x + s * 1.2, -2.4, 4.6), "plate", rot=(0, s * 16, 0), bevel=0)
        p.box((0.5, 8.4, 0.4), (c.x + s * 1.8, -2.4, 6.7), "yellow", rot=(0, s * 16, 0), bevel=0)
        # Small jets wherever there is an edge to put them on.
        for at_, ways in (((s * 14.6, 4.2, 1.2), ((0, 0, 1), (s, 0, 0))), ((s * 14.6, -8.6, 1.2), ((0, 0, 1), (s, 0, 0))), ((s * 8.9, 14.4, 1.9), ((0, 0, 1), (0, -1, 0))), ((s * 8.9, 14.4, -1.4), ((0, 0, -1), (0, -1, 0)))):
            p.box((0.9, 1.3, 0.9), at_, "gun", bevel=0)
            for way in ways:
                q = Vector(at_) + Vector(way) * 0.45
                p.lathe([(0.2, 0), (0.46, 0.8), (0, 0.4)], q, "steel", 6, rot=turned(way), caps=False)
        # Skids.
        for y in (7.0, -9.0):
            beam(p, (s * 1.6, y, -1.0), (s * 4.0, y - 0.6, -5.0), 0.45, 0.45, "gun", ends=False)
        p.pipe([(s * 4.0, 10.8, -4.3), (s * 4.0, 9.4, -5.2), (s * 4.0, -12.0, -5.2)], 0.34, "steel", 6)
    # The tail of the handle: a small engine of its own, tanks, an aerial.
    along(p, [(1.0, -17.4), (0.9, -18.4), (1.7, -20.6), (1.45, -20.6), (0, -18.6)], (0, 0, 0.3), "graphite", 12, caps=False)
    facing(g.lathe([(1.2, 20.1), (0, 19.2)], (0, 0, 0.3), "white", 12, rot=(90, 0, 0), caps=False), (0, -1, 0))
    for s in (-1, 1):
        p.lathe([(0, -1.7), (1.0, -1.3), (1.3, 0), (1.0, 1.3), (0, 1.7)], (s * 2.4, -14.6, 1.4), "foil", 6, rot=(-90, 0, 0))
    p.pipe([(0.8, -10, 2.2), (0.8, -11.5, 6.0)], 0.14, "steel", 4, 0.5)
    g.lathe([(0, -0.3), (0.3, 0), (0, 0.3)], (0.8, -11.6, 6.2), "white", 6)
    return [p, g]


MAKERS["airbase"] = (air_hangar, air_tower, air_radar, air_sock, air_fighter, sub_pen, air_dart, launch_bay, air_star)
DENSITY.update({"AirHangar": 0.2, "AirTower": 0.3, "AirRadar": 0.5, "AirRadarDish": 0.6, "AirSock": 0.7, "AirFighter": 0.62, "SubPen": 0.2, "AirDart": 0.62, "AirDartScrew": 1.0, "LaunchBay": 0.19, "AirStar": 0.62})
AIR_DART_HUB = (0.0, -19.4, 0.2)
_before_the_airfields = moon_places


def moon_places(places):
    _before_the_airfields(places)
    places.update({"AirHangar": (0, 0, 0, 1, 0), "AirTower": (74, 6, 0, 1, 0), "AirRadar": (-70, 10, 0, 1, 0), "AirRadarDish": (-70, 10, 26, 1, 30), "AirSock": (62, 40, 0, 1, 60), "AirFighter": (0, 50, 7, 1, 25),
                   "SubPen": (130, -90, 0, 1, 0), "AirDart": (152, -30, 12, 1, 0), "AirDartScrew": (152, -49.4, 12.2, 1, 0), "LaunchBay": (-130, -90, 0, 1, 0), "AirStar": (-108, -30, 24, 1, 0)})


# ---- what there is to find -------------------------------------------------------
def settle(props, m):
    """Tips a whole thing over, once it is built."""
    for q in props:
        for ob in q.parts:
            ob.data.transform(m)


def lerp_line(line, t):
    """The value at `t` of a line of (place, value, value ...)."""
    if t <= line[0][0]:
        return line[0][1:]
    for a, b in zip(line, line[1:]):
        if t <= b[0]:
            k = (t - a[0]) / (b[0] - a[0])
            return tuple(u + (v - u) * k for u, v in zip(a[1:], b[1:]))
    return line[-1][1:]


def tuft(p, at, r, mat, rng, flat=0.6):
    """Moss, a bush or a clump of coral: a lump with no two sides alike, for very few triangles."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
    for v in bm.verts:
        v.co *= rng.uniform(0.78, 1.14)
        v.co.z *= flat
    bm.transform(Matrix.Translation(at))
    p.add(bm, mat, 0, True)


def bush(p, at, r, rng, n=3):
    """Leaves: a few ragged lumps leaning out of one root."""
    at, a = Vector(at), rng.uniform(0, 6)
    for k in range(n):
        t = a + k * math.tau / n + rng.uniform(-0.5, 0.5)
        s = r * (0.95, 0.72, 0.6, 0.55, 0.5)[k]
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=s)
        for v in bm.verts:
            v.co *= rng.uniform(0.62, 1.22)
        bm.transform(Matrix.Translation(at + Vector((math.cos(t), math.sin(t), 0)) * r * 0.55 + Vector((0, 0, r * (0.35 - 0.22 * k)))))
        p.add(bm, "leaf", 0, False)


def rock(p, at, size, mat, rng, flat=0.75):
    """A boulder without softened edges, for places where there are many."""
    pts = [Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized() * rng.uniform(0.82, 1.0) * size for _ in range(11)]
    p.hull([(at[0] + v.x, at[1] + v.y, at[2] + v.z * flat) for v in pts], mat)


def limb(p, points, widths, mat, sides=8, up=(0, 0, 1), smooth=True, caps=(True, True), start=0.0):
    """A tapering length with an oval section. Each width is one number, or (sideways, towards `up`)."""
    pts, rings, up = [Vector(q) for q in points], [], Vector(up)
    for i, q in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        u = d.cross(up).normalized()
        w = u.cross(d)
        a, b = widths[i] if isinstance(widths[i], (tuple, list)) else (widths[i], widths[i])
        rings.append([q + u * a * math.cos(start + math.tau * k / sides) + w * b * math.sin(start + math.tau * k / sides) for k in range(sides)])
    return p.loft(rings, mat, smooth=smooth, caps=caps)


def since(p, mark, m):
    """Moves only what was built after `mark` (a count of parts)."""
    for ob in p.parts[mark:]:
        ob.data.transform(m)


def frame(at, x, y):
    """The place and turn of something whose own X and Y are to point these ways."""
    x, y = Vector(x).normalized(), Vector(y)
    z = x.cross(y).normalized()
    y = z.cross(x)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = Vector(at)
    return m


def shells(p, at, way, rng, n=5, r=1.0):
    """Barnacles: open cones huddled together."""
    way = Vector(way).normalized()
    u = way.orthogonal().normalized()
    w = way.cross(u)
    for i in range(n):
        a, d = i * 2.4 + rng.uniform(-0.3, 0.3), r * 1.15 * math.sqrt(i)
        s = r * rng.uniform(0.55, 1.1)
        p.lathe([(s * 1.2, -1.1 * r), (s * 0.55, s * 0.85), (0, s * 0.35)], Vector(at) + (u * math.cos(a) + w * math.sin(a)) * d, "barnacle", 5, rot=turned(way), smooth=False, caps=False)


def coral(p, at, high, rng, mat="coral", arms=4):
    """A stag's-horn coral."""
    at = Vector(at)
    for i in range(arms):
        a = i * math.tau / arms + rng.uniform(-0.4, 0.4)
        lean = Vector((math.cos(a), math.sin(a), 0)) * high * rng.uniform(0.25, 0.5)
        h = high * rng.uniform(0.65, 1.0)
        knee = at + lean * 0.7 + Vector((0, 0, h * 0.45))
        p.pipe([at - Vector((0, 0, high * 0.1)), knee, at + lean + Vector((0, 0, h))], high * 0.075, mat, 4, 0.5)
        p.pipe([knee, knee + lean * 0.7 + Vector((0, 0, h * 0.32))], high * 0.05, mat, 4, 0.5)


# The great ring lies in the plane of X and Z, and leans.
RING_MIDDLE, RING_REACH = 14.0, 106.0


def ring_frame(deg):
    a = math.radians(deg)
    out_ = Vector((math.cos(a), 0, math.sin(a)))
    reach = RING_REACH + 5 * math.sin(2 * a + 0.4) + 2.5 * math.sin(5 * a)
    return Vector((0, 2.5 * math.sin(3 * a), RING_MIDDLE)) + out_ * reach, out_, Vector((-math.sin(a), 0, math.cos(a)))


def ring_section(deg, size, squash=1.0):
    """A slice of the hull: a keel outside, a hollow back, and one flank fuller than the other. It turns as it goes round."""
    c, out_, along_ = ring_frame(deg)
    side = Vector((0, 1, 0))
    t = math.radians(16 * math.sin(math.radians(deg * 1.3)))
    u, v = out_ * math.cos(t) + side * math.sin(t), side * math.cos(t) - out_ * math.sin(t)
    shape = ((1.2, 0.0), (0.82, 0.5), (0.2, 0.92), (-0.45, 0.86), (-0.86, 0.42), (-0.7, 0.0), (-0.86, -0.36), (-0.4, -0.72), (0.25, -0.78), (0.86, -0.42))
    return [c + u * a * size + v * b * size * squash for a, b in shape]


def find_ring():
    """What fell here was not made by people. A hull grown in plates, each tucked under the next, and torn across."""
    p, g = kit("WreckRing")
    rng = random.Random(77)
    girth = [(-20, 23.5), (20, 23.0), (70, 20.0), (110, 17.0), (150, 18.0), (180, 21.5), (206, 23.0)]
    size = lambda d: lerp_line(girth, d)[0]
    def stretch(a0, a1, bare0, bare1, step):
        """One piece of the ring, plated between its two bare ends."""
        # Within: a dark gut that runs all through it.
        steps = max(3, round((a1 - a0) / 11))
        g0, g1 = a0 + bare0 * 0.8, a1 - bare1 * 0.8
        p.loft([ring_section(g0 + (g1 - g0) * i / steps, size(g0 + (g1 - g0) * i / steps) * (0.62 + 0.05 * (i % 2)), 0.9) for i in range(steps + 1)], "alienflesh", smooth=True)
        d = a0 + bare0
        k = 0
        while d < a1 - bare1 - 0.5:
            e = min(d + step * rng.uniform(0.82, 1.2), a1 - bare1)
            s0 = size(d) * rng.uniform(0.985, 1.03)
            # Each plate flares at its leading edge and slides beneath the one after it.
            rings = [ring_section(d - 1.6, s0 * 0.9), ring_section(d - 1.2, s0 * 1.06), ring_section(d + (e - d) * 0.45, s0 * 1.02), ring_section(e, s0 * 0.93)]
            p.loft(rings, "alienhull", smooth=True, caps=(False, False))
            c, out_, along_ = ring_frame((d + e) / 2)
            # A crest runs all the way round the keel, blade behind blade.
            fore, aft = ring_section(d - 0.5, s0), ring_section(e + 1.5, s0 * 0.96)
            tall = s0 * (0.34 if k % 3 else 0.52)
            p.hull([fore[0] + out_ * 0.5, fore[1].lerp(fore[0], 0.72), fore[9].lerp(fore[0], 0.72), aft[1].lerp(aft[0], 0.85), aft[9].lerp(aft[0], 0.85), fore[0].lerp(aft[0], 0.12) + out_ * tall * 0.7, aft[0] + out_ * tall], "alienbone" if k % 3 == 0 else "alienhull")
            # Openings with light behind, in short rows that keep to no line.
            if rng.random() < 0.55:
                for flank in (2, 7):
                    q0, q1 = ring_section(d + (e - d) * 0.12, s0 * 1.045), ring_section(d + (e - d) * 0.8, s0 * 1.0)
                    for j in range(rng.randint(2, 4)):
                        t0 = 0.12 + j * 0.23
                        a, b = q0[flank].lerp(q1[flank], t0), q0[flank + 1].lerp(q1[flank + 1], t0)
                        w = (q1[flank] - q0[flank]).normalized()
                        n = Vector((0, 1 if flank == 2 else -1, 0))
                        mid, tall = a.lerp(b, rng.uniform(0.3, 0.7)), (b - a) * rng.uniform(0.12, 0.3)
                        # Slits like closed eyes: pointed at both ends, in a swollen lid.
                        long_ = w * rng.uniform(1.6, 2.6)
                        lid_ = lambda l, t, o0, o1: [mid + long_ * l * f + n * o0 for f in (-1, 1)] + [mid + long_ * l * f * 0.4 + tall * t * h + n * o1 for f in (-1, 1) for h in (-1, 1)]
                        p.hull(lid_(1.45, 1.7, 0.1, 0.5) + [mid - n * 1.2], "alienbone")
                        g.hull(lid_(1.0, 0.8, 0.35, 0.85) + [mid - n * 0.4], "white")
            # Between plates a vein shows.
            if k % 3 != 1:
                loop = ring_section(d - 2.4, size(d) * 1.0)
                run = [loop[j % 10] for j in ((9, 0, 1, 2, 3) if k % 2 else (3, 4, 5, 6, 7, 8))]
                g.pipe(run, 0.42, "white", 3)
            d = e
            k += 1
        # A bare end: ribs like a chest's, some snapped, the decks between them, and rags of plate.
        for start, way, bare in ((a0, 1, bare0), (a1, -1, bare1)):
            if not bare:
                continue
            n = round(bare / 3.1)
            for j in range(n):
                d = start + way * (0.6 + j * bare / n)
                loop = ring_section(d, size(d) * 1.0)
                whole = [*loop, loop[0]]
                gone = rng.randint(0, 9)
                keep = 10 if j > n * 0.6 else rng.randint(5, 8)
                run = [whole[(gone + i) % 10] for i in range(keep + 1)]
                p.pipe(run, 1.15, "alienbone", 5, 0.75)
            for lift, reach_ in ((-0.34, 0.74), (0.12, 0.9), (0.5, 0.72)):
                # Decks. They are not level, nor flat, and that is the wrong thing about them.
                rows = []
                for j in range(5):
                    d = start + way * (rng.uniform(-1.5, 1.0) if j == 0 else 0) + way * bare * 1.1 * j / 4
                    c, out_, along_ = ring_frame(d)
                    w = size(d) * reach_ * (1 if j else rng.uniform(0.5, 0.9))
                    c = c + out_ * size(d) * lift
                    dip = out_ * -1.6
                    rows.append([c - Vector((0, w, 0)), c + dip, c + Vector((0, w, 0)), c + Vector((0, w, 0)) - out_ * 0.9, c + dip - out_ * 0.9, c - Vector((0, w, 0)) - out_ * 0.9])
                p.loft(rows, "alienflesh")
            for j in range(9):
                i = j % 10
                d = start + way * bare
                loop0, loop1 = ring_section(d, size(d) * 1.03), ring_section(start + way * bare * rng.uniform(0.15, 0.75), size(d) * rng.uniform(1.0, 1.16))
                a, b = loop0[i], loop0[(i + 1) % 10]
                t0 = loop1[i].lerp(loop1[(i + 1) % 10], rng.uniform(0.1, 0.9))
                n = (a - ring_frame(d)[0]).normalized()
                p.hull([a, b, t0, a - n * 0.9, b - n * 0.9, t0 - n * 0.5], "alienhull")
            # Cords that held it together hang from the end that is in the air.
            if start == a1 and way < 0 and start > 60:
                for j in range(7):
                    q = ring_section(start - rng.uniform(1, 8), size(start) * 0.7)[rng.choice((3, 4, 5, 6, 7))]
                    h = rng.uniform(16, 46)
                    sway = Vector((rng.uniform(-5, 5), rng.uniform(-4, 4), 0))
                    p.pipe([q + Vector((0, 0, 3)), q - Vector((0, 0, h * 0.4)) + sway * 0.7, q - Vector((0, 0, h * 0.8)) + sway * 0.6, q - Vector((0, 0, h)) + sway * 1.6], rng.uniform(0.6, 1.2), "alienflesh", 5, 0.4)
                    if j % 3 == 0:
                        tip = q - Vector((0, 0, h)) + sway * 1.6
                        g.lathe([(0, -1.6), (0.9, -0.4), (0, 1.2)], tip, "white", 5)
    stretch(-18, 122, 0, 22, 9.4)
    stretch(152, 204, 17, 0, 8.6)
    # Spokes. They held something in the middle of the ring once, and all of them have snapped.
    for deg, long, lean in ((22, 44, 5), (58, 30, -6), (92, 38, 7), (184, 30, -4)):
        c, out_, along_ = ring_frame(deg)
        foot = c - out_ * size(deg) * 0.62
        side = Vector((0, 1, 0))
        rows = []
        for f, w, t in ((-0.1, 15, 5.0), (0.08, 10.5, 4.4), (0.3, 7.4, 3.8), (0.62, 6.4, 3.4), (0.86, 6.8, 3.4)):
            q = foot - out_ * long * f + along_ * lean * f * f
            rows.append([q + along_ * w, q + side * t, q - along_ * w, q - side * t])
        p.loft(rows, "alienhull", smooth=False)
        end = foot - out_ * long * 0.84 + along_ * lean * 0.7
        for u, h in ((-5.6, 7), (-1.4, 2.5), (2.4, 9), (5.4, 3.5)):
            # Torn plate, no two tongues of it as long.
            q = end + along_ * u
            p.hull([q + along_ * a_ + side * b_ + out_ * 1.5 for a_ in (-2.0, 2.0) for b_ in (-2.8, 2.8)] + [q - out_ * h + along_ * rng.uniform(-1.5, 1.5) + side * b_ for b_ in (-0.6, 0.9)], "alienhull")
        p.loft([[end + along_ * a_ * k + side * b_ * k - out_ * o for a_, b_ in ((-4.4, 0), (0, 2.2), (4.4, 0), (0, -2.2))] for o, k in ((-3, 1.0), (4, 0.8))], "alienflesh")
        for s_ in (-1, 1):
            g.pipe([foot + side * s_ * 4.5 + out_ * 1, foot - out_ * long * 0.3 + along_ * lean * 0.09 + side * s_ * 3.8, foot - out_ * long * 0.8 + along_ * lean * 0.64 + side * s_ * 3.45], 0.4, "white", 3)
    # What came off as it broke, under the gap.
    for x, y, s, turn_ in ((-58, 14, 15, 20), (-40, -14, 11, 80), (-66, -22, 9, 140), (-24, 20, 8, 210)):
        t = math.radians(turn_)
        u, v = Vector((math.cos(t), math.sin(t), 0.25)), Vector((-math.sin(t), math.cos(t), 0))
        c = Vector((x, y, 0))
        p.hull([c + u * s * a + v * s * b + Vector((0, 0, s * h)) for a, b, h in ((-0.9, -0.4, -0.5), (-0.8, 0.5, -0.5), (0.8, -0.3, -0.4), (0.5, 0.4, -0.4), (-0.5, 0.0, 0.5), (0.3, -0.1, 0.9), (0.95, 0.1, 0.3))], "alienhull")
    settle([p, g], Matrix.Rotation(math.radians(-7), 4, "X") @ Matrix.Diagonal((0.9, 1, 1, 1)))
    return [p, g]


def find_heart():
    """Its engine: a seed the size of a house, split down one side. There is room within to stand under what still glows."""
    p, g = kit("WreckHeart")
    rng = random.Random(5)
    line = [(-6, 23.0), (0, 26.0), (8, 29.0), (17, 30.0), (27, 28.0), (36, 22.5), (42.5, 15.0), (46.5, 7.0)]
    n = 11
    def at(k, z, grow=0.0, lean=True):
        r = lerp_line(line, z)[0] + grow
        a = math.tau * k / n + 0.62 * (max(z, 0) / 46.5) ** 1.4 + math.pi / 2 - math.tau * 0.5 / n
        return Vector((r * math.cos(a), r * math.sin(a), z)) + (Vector((2.6, -2.0, 0)) * (max(z, 0) / 50) ** 2 if lean else Vector())
    zs = [z for z, _ in line]
    for k in range(n):
        # A rib: thick at the foot, drawn to a hook at the top, with a ridge along its back.
        rows = []
        short = k in (1,)  # One has snapped.
        for i, z in enumerate(zs[:5] if short else zs):
            w = (3.4, 3.2, 2.7, 2.3, 2.0, 1.7, 1.4, 0.9)[i]
            q, side = at(k, z), (at(k + 0.1, z) - at(k - 0.1, z)).normalized()
            out_ = Vector((q.x, q.y, 0)).normalized()
            rows.append([q + out_ * w * 1.25, q + side * w * 0.72 + out_ * 0.2, q - out_ * w * 0.9 + side * w * 0.3, q - out_ * w * 0.9 - side * w * 0.3, q - side * w * 0.72 + out_ * 0.2])
        p.loft(rows, "alienbone", smooth=True)
        if k % 2 == 0 and not short:
            for z in (12, 29):
                q = at(k, z)
                out_ = Vector((q.x, q.y, 0)).normalized()
                p.hull([q + out_ * 2 + Vector((0, 0, h)) + s * out_.cross(Vector((0, 0, 1))) * 0.9 for h in (-3, 3) for s in (-1, 1)] + [q + out_ * rng.uniform(5.0, 6.6) + Vector((0, 0, 5.5))], "alienhull")
    # Between the ribs, plates. The gap in front is the way in; behind it one has burst.
    way_in = {(0, 0), (0, 1), (0, 2), (0, 3), (1, 2), (1, 3), (1, 4), (6, 3), (6, 4), (3, 5), (8, 1), (0, 4)}
    for k in range(n):
        for i in range(len(zs) - 1):
            if (k, i) in way_in:
                continue
            slip = rng.uniform(-0.5, 0.9)
            # Each course laps over the one above it, like the scales of a cone.
            z0, z1 = zs[i] - 1.0, zs[i + 1] + 0.3
            four = [at(k + f, z, slip + o) for f, z, o in ((0.02, z0, 1.1), (0.98, z0, 1.1), (0.98, z1, -0.5), (0.02, z1, -0.5))]
            mid = at(k + 0.5, z0 + (z1 - z0) * 0.35, slip + 1.9)
            inner = [q - Vector((q.x, q.y, 0)).normalized() * 1.5 for q in four]
            bm = bmesh.new()
            o = [bm.verts.new(q) for q in four]; c = bm.verts.new(mid); b = [bm.verts.new(q) for q in inner]
            for j in range(4):
                bm.faces.new((o[j], o[(j + 1) % 4], c))
                bm.faces.new((o[(j + 1) % 4], o[j], b[j], b[(j + 1) % 4]))
            bm.faces.new(b[::-1])
            p.add(bm, "alienhull" if rng.random() < 0.85 else "alienflesh")
            if i in (1, 2, 3) and (k * 3 + i) % 4 == 0:
                # A slit, lit from behind.
                n_ = Vector((mid.x, mid.y, 0)).normalized()
                side = n_.cross(Vector((0, 0, 1)))
                for d_ in (-1, 1):
                    q = mid + side * d_ * 1.7 - n_ * 0.35 + Vector((0, 0, 0.6 * d_))
                    g.hull([q + Vector((0, 0, 2.5)) - n_ * 0.7, q - Vector((0, 0, 2.2)), q + side * 0.55, q - side * 0.55, q + n_ * 0.45], "white")
    # A crooked spine of light up the side of each second rib.
    for k in (0, 2, 4, 7, 9):
        g.pipe([at(k + 0.055 * (-1) ** i, z, 2.6 if i < 5 else 1.8) for i, z in enumerate(zs[1:6 if k % 4 else 4])], 0.3, "white", 3)
    # Shards of the plate that burst, still standing in the gap.
    for f, z, long in ((0.12, 30, 7), (0.9, 25, 6), (0.88, 13, 4), (1.16, 28, 6)):
        a = at(f, z)
        d = (at(0.5 if f < 1 else 1.5, z) - a).normalized()
        p.hull([a + Vector((0, 0, -3)), a + Vector((0, 0, 3)), a + d * long + Vector((0, 0, rng.uniform(-2, 2))), a + Vector((a.x, a.y, 0)).normalized() * 1.2], "alienhull")
    # The floor sags like a bowl. Over it hangs the heart: lobes gripped by bone, and light between them.
    p.lathe([(26.0, -2), (27.5, 1.3), (20, 0.9), (11, 0.5), (0, 0.4)], (0, 0, 0), "alienflesh", 18)
    # Three great vessels stood up out of the crown. They were cut through when it fell.
    for (x, y, z), r_, bend, d_ in (((3, 3, 38), 5.2, (10, 9, 57), 0), ((-6, 0, 39), 4.2, (-18, -3, 54), 1), ((5, -8, 38), 3.4, (12, -17, 50), 2)):
        a_, b_ = Vector((x, y, z)), Vector(bend)
        m_ = a_.lerp(b_, 0.5) + Vector((-(b_ - a_).x * 0.28, -(b_ - a_).y * 0.28, 2.0))
        way = (b_ - m_).normalized()
        p.pipe([a_, a_.lerp(m_, 0.5) + Vector((0, 0, 1)), m_, m_.lerp(b_, 0.5), b_], r_, "alienflesh", 9, 0.86)
        p.lathe([(r_ * 0.84, -1.2), (r_ * 1.12, -0.8), (r_ * 1.1, 1.1), (r_ * 0.7, 1.3), (r_ * 0.62, -0.2), (0, -0.4)], b_, "alienbone", 9, rot=turned(way), caps=False)
        facing(g.lathe([(r_ * 0.6, 0.1), (0, 0.2)], b_, "white", 9, rot=turned(way), caps=False), way)
        for t in (0.3, 0.72):
            q = a_.lerp(m_, 0.5 + t) if t < 0.5 else m_.lerp(b_, t - 0.2)
            p.lathe([(r_ * 0.9, -0.7), (r_ * 1.14, 0), (r_ * 0.9, 0.7)], q, "alienbone", 9, rot=turned(way if t > 0.5 else m_ - a_), caps=False)
    c = Vector((1.0, -4.0, 22.0))
    for k in range(6):
        a = k * math.tau / 6
        q = c + Vector((4.6 * math.cos(a), 4.6 * math.sin(a), 1.8 * (-1) ** k))
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=4.4)
        bm.transform(Matrix.Translation(q) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Diagonal((0.86, 1.0, 1.7, 1)))
        p.add(bm, "alienflesh", 0, True)
    g.lathe([(0, -9.5), (2.6, -7), (3.6, 0), (2.6, 7), (0, 9.5)], c, "white", 9)
    for k in range(5):
        a = (k + 0.5) * math.tau / 5
        w = Vector((math.cos(a), math.sin(a), 0))
        p.pipe([c + w * 6.5 + Vector((0, 0, 7)), c + w * 9.2 + Vector((0, 0, 1)), c + w * 7.0 + Vector((0, 0, -7)), c + w * 2.0 + Vector((0, 0, -11))], 0.9, "alienbone", 5, 0.5)
        far = at(k * n / 5 + 0.3, 35, -2.4)
        p.pipe([c + w * 3 + Vector((0, 0, 6)), (c + far) / 2 + Vector((0, 0, 6)), far], 1.0, "alienflesh", 5, 0.6)
    g.lathe([(7.0, 0.1), (6.4, 1.0), (0, 1.1)], (1, -2, 0), "white", 9, caps=False)
    # Cords as thick as a man's height run out of the crack and away over the ground.
    for i, turn_ in enumerate((-0.27, -0.21, -0.24, 0.17, 0.25, 0.21)):  # A path is left between them.
        a = math.pi / 2 + turn_
        b = a + turn_ * rng.uniform(0.4, 1.8)
        r = rng.uniform(0.8, 1.4)
        inner = Vector((12 * math.cos(a), 12 * math.sin(a), 1.6))
        lip = Vector((25 * math.cos(a), 25 * math.sin(a), rng.uniform(1.6, 5.5)))
        out_ = Vector((28.6 * math.cos(b), 28.6 * math.sin(b), 1.0))
        far = Vector((32.4 * math.cos(b), 32.4 * math.sin(b), -0.4))
        p.pipe([c + Vector((inner.x * 0.3, 3, -7)), inner, lip, out_, far], r, "alienflesh", 5, 0.7)
        if i % 3 == 0:
            g.lathe([(0, -r * 0.8), (r * 0.8, 0), (0, r * 0.9)], far + Vector((0, 0, r * 0.7)), "white", 6)
    return [p, g]


def find_shard():
    p, g = kit("WreckShard")
    rng = random.Random(13)
    # Bent like a piece of a jar: outside smooth and dark, inside ribbed, both ends torn to points.
    long, steps = 46.0, 7
    wide = [(0, 5.0), (0.16, 9.5), (0.45, 10.5), (0.7, 7.6), (0.88, 4.0), (1, 0.6)]
    def at(t, u, lift=0.0):
        """`u` runs from one edge to the other."""
        w = lerp_line(wide, t)[0]
        a = u * 0.95
        r = 11.0 + lift
        x = r * math.sin(a) * w / 9.0 + 2.4 * math.sin(t * 2.2)
        return Vector((x, -r * math.cos(a) + 11.0 + 5.0 * t * t, long * t))
    grid = 5
    rag = [[rng.uniform(-0.6, 0.6) if j in (0, grid) else 0 for j in range(grid + 1)] for _ in range(steps + 1)]
    rows = []
    for i in range(steps + 1):
        t = i / steps
        front = [at(t, (2 * j / grid - 1) + rag[i][j] * 0.35) for j in range(grid + 1)]
        back = [at(t, (2 * j / grid - 1) + rag[i][j] * 0.35, -1.7) for j in range(grid + 1)]
        rows.append(front + back[::-1])
    p.loft(rows, "alienhull", smooth=True)
    for t in (0.14, 0.27, 0.4, 0.53, 0.66, 0.79):
        p.pipe([at(t + 0.02 * math.sin(u * 3), u, -2.3) for u in (-1.06, -0.6, -0.2, 0.2, 0.6, 1.06 if rng.random() < 0.6 else 0.7)], 0.85, "alienbone", 5, 0.7)
    for u in (-0.45, 0.4):
        p.pipe([at(t, u, -2.9) for t in (0.04, 0.3, 0.6, 0.86)], 0.7, "alienflesh", 5, 0.5)
    p.pipe([at(0.72, 0.5, -2.6), at(0.66, 0.9, -5) + Vector((0, 0, -4)), at(0.5, 1.0, -7) + Vector((1, 0, -5)), at(0.42, 0.9, -9) + Vector((2, 0, -6))], 0.6, "alienflesh", 5, 0.4)
    g.pipe([at(t, 0.12 + 0.3 * math.sin(t * 9), 0.25) for t in (0.12, 0.22, 0.32, 0.42, 0.52, 0.62, 0.72)], 0.22, "white", 3)
    g.pipe([at(t, u, 0.25) for t, u in ((0.42, 0.06), (0.47, -0.3), (0.55, -0.55))], 0.18, "white", 3)
    for t, u in ((0.3, -0.5), (0.38, -0.55), (0.2, 0.5)):
        q, n = at(t, u, 0.1), (at(t, u, 1) - at(t, u)).normalized()
        p.lathe([(1.5, -0.4), (1.3, 0.5), (0.8, 0.5)], q, "alienbone", 7, rot=turned(n), caps=False)
        facing(g.lathe([(0.9, 0.35), (0, 0.6)], q, "white", 7, rot=turned(n), caps=False), n)
    # Stuck in at a slant, with the ground pushed up on the low side.
    settle([p, g], Matrix.Translation((-8, 6, -6)) @ Matrix.Rotation(math.radians(31), 4, "Y") @ Matrix.Rotation(math.radians(12), 4, "X"))
    for x, y, r in ((-9, -2, 4.6), (-3, 10, 4.0), (-14, 6, 3.6), (-2, -4, 2.6)):
        rock(p, (x, y, -1.0), r, "regolith", rng, 0.7)
    return [p, g]


def find_pod():
    """It opened from within, some time ago. The seat was made for something with a tail and four elbows."""
    p, g = kit("WreckPod")
    long, r = 7.4, 3.7
    prof = lambda t: r * math.sin(math.pi * min(1, max(0, t))) ** 0.62 * (1.06 - 0.24 * t)
    m = 6
    def at(t, deg, grow=0.0):
        q = max(0.02, prof(t) + grow)
        a = math.radians(deg)
        return Vector((q * math.cos(a), long * (1 - 2 * t), q * math.sin(a) * 0.94))
    def half(lo, hi, mat, lining, m_=None):
        """A bowl with two skins and a lip where they meet."""
        ts = [0.0, 0.08, 0.2, 0.36, 0.52, 0.68, 0.82, 0.93, 1.0]
        for skin_, way in ((0.0, 1), (-0.42, -1)):
            bm = bmesh.new()
            rows = [[bm.verts.new(at(t, lo + (hi - lo) * j / m, skin_ if 0 < i < len(ts) - 1 else 0)) for j in range(m + 1)] for i, t in enumerate(ts)]
            for a, b in zip(rows, rows[1:]):
                for j in range(m):
                    bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
            bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.06)
            ob = outward(p.add(bm, mat if way > 0 else lining, 0, True), (0, 0, 0))
            if way < 0:
                ob.data.flip_normals()
            if m_ is not None:
                ob.data.transform(m_)
        for deg in (lo, hi):
            ob = p.pipe([at(t, deg, -0.2) for t in (0.0, 0.08, 0.24, 0.42, 0.6, 0.78, 0.92, 1.0)], 0.32, "alienbone", 4)
            if m_ is not None:
                ob.data.transform(m_)
    half(-196, 16, "alienhull", "alienflesh")
    # The lid stands up off its hinge like a beetle's wing-case.
    lid = Matrix.Translation((-3.2, 0, 0.9)) @ Matrix.Rotation(math.radians(-62), 4, "Y") @ Matrix.Translation((3.2, 0, -0.9))
    half(24, 156, "alienhull", "alienflesh", lid)
    for y in (-2.6, 2.4):
        p.pipe([(-3.4, y, 0.4), (-4.4, y, 1.4), (-4.2, y, 2.6)], 0.34, "alienbone", 5)
    # Ribs down inside, and a ridge without.
    for t in (0.3, 0.45, 0.6, 0.75):
        p.pipe([at(t, d, -0.62) for d in (-180, -140, -90, -40, 0)], 0.2, "alienbone", 3)
    p.hull([at(t, -186, 0.1) for t in (0.3, 0.7)] + [at(t, -174, 0.1) for t in (0.3, 0.7)] + [at(0.62, -181, 1.5)], "alienhull")
    # The seat: a trough for a tail, a narrow back like a fern, and two pairs of rests, the lower set turned in.
    p.pipe([(0, 4.8, -1.4), (0, 3.4, -2.2), (0, 1.0, -1.9), (0, -1.2, -1.5)], 0.9, "alienflesh", 6, 1.3)
    p.pipe([(0, -1.2, -1.7), (0, -2.4, -0.4), (0, -3.0, 1.2), (0, -2.7, 2.6), (0, -2.0, 3.3)], 0.62, "alienbone", 6, 0.45)
    for k, (z, w) in enumerate(((-0.2, 1.7), (0.7, 1.5), (1.6, 1.2), (2.4, 0.8))):
        y = -2.5 - 0.35 * math.sin(k)
        for s in (-1, 1):
            p.hull([(0, y - 0.2, z - 0.35), (0, y + 0.35, z + 0.2), (s * w, y + 1.1, z + 0.55), (s * w * 0.9, y + 1.0, z + 0.1), (s * 0.5, y + 0.2, z + 0.45)], "alienflesh")
    for s in (-1, 1):
        for y, z, turn_ in ((-1.4, 0.3, 1.0), (0.4, -0.7, -0.6)):
            p.pipe([(s * 2.8, y, z - 1.0), (s * 2.2, y + 0.4, z), (s * 1.7, y + 1.6, z + 0.1), (s * (1.7 - 0.5 * turn_), y + 2.6, z - 0.2)], 0.28, "alienbone", 5, 0.7)
            g.lathe([(0, -0.24), (0.24, 0), (0, 0.24)], (s * (1.7 - 0.5 * turn_), y + 2.65, z - 0.15), "white", 5)
    g.pipe([at(t, -182, 0.06) for t in (0.14, 0.3, 0.5, 0.7, 0.88)], 0.1, "white", 3)
    g.pipe([at(t, 2, 0.06) for t in (0.14, 0.3, 0.5, 0.7, 0.88)], 0.1, "white", 3)
    g.hull([(s * 0.9, 5.2 + a, z) for s in (-1, 1) for a, z in ((0, -0.4), (0.3, 0.5), (0.35, -0.3))], "white")
    settle([p, g], Matrix.Translation((0, 0, 3.6)) @ Euler((math.radians(-7), math.radians(8), 0)).to_matrix().to_4x4())
    rng = random.Random(3)
    for x, y, r_ in ((3.0, 5.6, 1.8), (-2.6, 6.4, 1.4), (3.6, -3.4, 1.5), (-3.8, -4.6, 1.7)):
        rock(p, (x, y, -0.8), r_ * 1.4, "regolith", rng, 0.6)
    p.hull([(sx * 3.4, sy * 5.6, -4.2) for sx in (-1, 1) for sy in (-1, 1)] + [(x, y, z) for x, y, z in ((-4.6, -4, -0.3), (-4.4, 4.6, -0.2), (4.4, -4.2, -0.3), (4.8, 3.6, -0.2), (0, 7.4, -0.4), (0.5, -7.2, -0.3), (-2.6, -4, 1.0), (-2.4, 4, 0.7), (2.6, -3.6, 0.9), (2.6, 3.8, 0.6))], "regolith")
    return [p, g]



def find_bones():
    """Something the size of a train died here long ago, and the current has cleaned it. Its chest makes a hall."""
    p, rng = Made("WhaleBones"), random.Random(21)
    bone = "oldbone"
    back = [(-105, -3.0), (-88, 1.5), (-70, 12), (-50, 28), (-28, 42), (-5, 49), (15, 48), (32, 41), (46, 31)]
    sway = lambda y: 5.5 * math.sin((y + 20) / 38) * min(1, max(0, (40 - y) / 60))
    spine = lambda y: Vector((sway(y), y, lerp_line(back, y)[0]))
    # The backbone: each link a drum with waisted sides, a blade above it and a wing at each side.
    ys, y, step = [], 41.0, 7.4
    while y > -103:
        ys.append(y)
        y -= step
        step = 7.4 if y > -40 else max(3.6, step * 0.94)
    for i, y in enumerate(ys):
        c, way = spine(y), (spine(y - 2) - spine(y + 2)).normalized()
        big = 1.0 if y > -30 else max(0.3, 1 - (-30 - y) / 105)
        long, r = (ys[i] - ys[i + 1]) * 0.84 if i + 1 < len(ys) else 3.0, 3.3 * big
        p.lathe([(r, -long / 2), (r * 0.74, 0), (r, long / 2)], c, bone, 6, rot=turned(way))
        up = Vector((0, 0, 1)) - way * way.z
        tall = big * (9.5 if y > 0 else 8.0) * (0.35 if i in (6, 13) else 1)
        side = Vector((1, 0, 0))
        base = c + up * r * 0.7
        p.hull([base + way * s * long * 0.33 + side * t * 0.85 * big for s in (-1, 1) for t in (-1, 1)] + [base + up * tall + way * (long * 0.35 + s * long * 0.3) + side * t * 0.4 * big for s in (-1, 1) for t in (-1, 1)], bone)
        for s in (-1, 1):
            if (i * 5 + s) % 11 == 0:
                continue
            p.hull([c + side * s * r * 0.7 + way * f * long * 0.28 + up * h * 0.7 * big for f in (-1, 1) for h in (-1, 1)] + [c + side * s * (r + 6.0 * big) + way * (f * long * 0.2 + 1.2 * big) - up * 1.0 * big for f in (-1, 1)], bone)
    # The ribs. Two lie where they fell, and one has lost its lower half.
    for i, y in enumerate(ys[1:12]):
        top = spine(y)
        k = 1 - abs(i - 4.2) / 11
        for s in (-1, 1):
            if (i, s) in ((2, 1), (9, -1)):
                continue
            out_ = 26.5 * k
            foot = Vector((s * out_ * 0.72 + top.x * 0.3, y + 2.0, -5.0))
            line = [top + Vector((s * 2.0, 0, 1.0)), top + Vector((s * out_ * 0.45, 0.6, 1.5 * k)), Vector((top.x * 0.8 + s * out_ * 0.9, y + 1.0, top.z * 0.78)), Vector((top.x * 0.5 + s * out_ * 1.02, y + 0.4, top.z * 0.46)), Vector((top.x * 0.3 + s * out_ * 0.92, y + 1.2, top.z * 0.16)), foot]
            wide = [(1.5, 1.3), (2.0, 1.2), (2.3, 1.1), (2.1, 1.0), (1.7, 0.95), (1.2, 0.8)]
            if (i, s) == (6, 1):
                line, wide = line[:3] + [line[2].lerp(line[3], 0.5)], wide[:3] + [(0.7, 0.5)]
            limb(p, line, [(b, a) for a, b in wide], bone, 5, up=(0, 1, 0))
    for a, m, b, turn_ in (((30, 26, 0.6), (36, 8, 3.4), (30, -12, 0.2), 0), ((-30, -34, 0.4), (-39, -48, 2.6), (-37, -66, 0), 0)):
        limb(p, [a, Vector(a).lerp(Vector(m), 0.6) + Vector((1.5, 0, 0.6)), m, Vector(m).lerp(Vector(b), 0.5) + Vector((1.2, 0, 0)), b], [(1.4, 1.2), (2.1, 1.2), (2.3, 1.1), (1.9, 1.0), (1.0, 0.8)], bone, 6)
    # The flippers, spread on the sand: two arm bones and five long fingers.
    for s in (-1, 1):
        a = Vector((s * 24, 30, 6))
        elbow = Vector((s * 37, 24, 1.4))
        limb(p, [(s * 15, 36, 25), (s * 19, 34, 15), a], [(5.0, 1.0), (3.0, 1.4), (2.6, 2.0)], bone, 6, up=(1, 0, 0))
        limb(p, [a, a.lerp(elbow, 0.5), elbow], [2.7, 1.8, 2.5], bone, 6)
        for f in range(4 if s > 0 else 5):
            t = math.radians(-10 - f * 17)
            way = Vector((s * math.cos(t), math.sin(t), 0))
            q = elbow + way * 2.6 + Vector((0, (1.5 - f) * 1.2, 0))
            for j in range(2):
                long = (11, 8.5)[j] * (1.15 if f in (1, 2) else 0.9)
                e = q + way * long + Vector((0, 0, -0.55))
                limb(p, [q, q.lerp(e, 0.5), e], [1.3 - 0.3 * j, 0.8 - 0.15 * j, 1.1 - 0.4 * j], bone, 4)
                q = e + way * 0.5
    # The skull. The eye sockets are real holes, between the brow, the cheek and the case of the brain.
    top = lambda y: lerp_line([(44, 31), (58, 33), (70, 26), (84, 16.5), (104, 6.5)], y)[0]
    def head(rows, mat=bone):
        """Sections (y, half width, top, under, crown): flat beneath, ridged on top."""
        p.loft([[Vector((x * w, y, z)) for x, z in ((0, t + c), (0.42, t), (0.9, t - (t - u) * 0.4), (1, u + (t - u) * 0.2), (0.7, u), (0, u + (t - u) * 0.16), (-0.7, u), (-1, u + (t - u) * 0.2), (-0.9, t - (t - u) * 0.4), (-0.42, t))] for y, w, t, u, c in rows], mat, smooth=True)
    head([(41, 5.5, 34, 22, 1), (45, 9, 38, 17, 3.0), (52, 9.5, 38, 15, 2.6), (58, 7.0, 34, 14, 1.6), (64, 6.5, 30, 13, 1.0)])
    head([(62, 9.0, 31, 14, 1.0), (68, 14.5, 26, 11, 1.0), (76, 12.5, 20.5, 8.5, 0.6), (88, 8.5, 13.6, 4.5, 0.4), (99, 5.2, 8.4, 1.4, 0.3), (105, 2.6, 5.6, 0.6, 0)])
    for s in (-1, 1):
        limb(p, [(s * 8, 43, 27), (s * 15.5, 46, 21.5), (s * 18.5, 55, 17), (s * 18, 64, 15), (s * 13, 71, 16)], [(1.6, 3.6), (1.7, 3.2), (1.5, 2.6), (1.7, 3.0), (1.6, 3.6)], bone, 6)
        limb(p, [(s * 6, 56, 35.5), (s * 13.5, 60, 31.5), (s * 18, 63.5, 23), (s * 17.6, 64, 16)], [(3.2, 1.5), (2.7, 1.5), (1.8, 1.3), (1.6, 1.4)], bone, 6, up=(0, 1, 0))
        # A horn swept back from each brow: nobody has a name for this animal.
        limb(p, [(s * 6.5, 54, 36), (s * 11, 46, 43), (s * 15, 34, 47.5), (s * 17, 23 if s > 0 else 28, 47)], [3.0, 2.5, 1.7, 0.4 if s > 0 else 1.3], bone, 6)
        # Nostrils, half way down the snout.
        facing(p.lathe([(1.9, -1.2), (1.9, 0.1), (0, 0.15)], (s * 2.9, 79.5, 18.8), "seastonedark", 6, rot=turned((s * 0.16, 0.55, 1)), caps=False), (0, 0.5, 1))
        # Teeth: hooked, longest in front, with gaps.
        for j in range(10):
            if (j * 3 + s) % 7 == 0:
                continue
            y = 70 + j * 3.5
            w, u = lerp_line([(68, 13.6, 11.5), (76, 11.6, 9), (88, 7.8, 5.2), (99, 4.7, 2.0), (105, 2.4, 1.0)], y)
            long = 4.6 + 0.16 * j
            p.pipe([(s * w * 0.88, y, u + 1.2), (s * (w * 0.98), y + 0.4, u - long * 0.5), (s * w * 0.9, y - 0.6, u - long)], 1.1, bone, 4, 0.15)
    # The jaw came loose, and lies open to both sides of the head.
    for s, tip, bulge in ((-1, (-12, 109, 1.0), -25), (1, (18, 103, 0.6), 29)):
        line = [Vector((s * 18, 45, 8)), Vector((s * 21, 52, 4.5)), Vector((bulge, 70, 0.8)), Vector((bulge * 0.9, 88, 0.2)), Vector(tip)]
        limb(p, line, [(1.4, 5.0), (1.7, 5.2), (1.8, 3.8), (1.6, 2.9), (1.2, 1.7)], bone, 7)
        for j in range(7):
            q = line[2].lerp(line[3], j / 3) if j < 3 else line[3].lerp(line[4], (j - 3) / 4)
            p.pipe([q + Vector((0, 0, 1.6)), q + Vector((-s * 0.3, 0.3, 5.2)), q + Vector((-s * 1.0, -0.6, 7.0))], 1.0, bone, 4, 0.15)
    # The sea has moved in.
    for at_, way in (((3, 48, 38.6), (0.2, -0.2, 1)), ((-17.6, 55, 18), (-1, 0, 0.3))):
        shells(p, at_, way, rng, 5, 1.0)
    coral(p, (12, 88, -0.5), 9, rng, "coral", 3)
    coral(p, (-30, 14, -0.5), 8, rng, "coralgold", 3)
    coral(p, (-9, -86, -0.5), 7, rng, "coral", 3)
    return [p]


def carve(p, at, grid, mat, planes=(), m=None, cap=True):
    """A lump of stone from a function of (turn, height), with pieces knocked off flat along `planes`
    (each a direction and how far out it cuts)."""
    turns, rows = grid
    bm = bmesh.new()
    made = []
    for h in rows:
        line = []
        for a in turns:
            q = Vector(at(a, h))
            for way, far in planes:
                way = Vector(way).normalized()
                q -= way * max(0, q.dot(way) - far)
            line.append(bm.verts.new(q))
        made.append(line)
    n = len(turns)
    for a, b in zip(made, made[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    if cap:
        for line, flip in ((made[0], True), (made[-1], False)):
            bm.faces.new(line[::-1] if flip else line)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) == 4], quad_method="SHORT_EDGE")
    if m is not None:
        bm.transform(m)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    ob = p.add(bm, mat, 0, True)
    ob.data.set_sharp_from_angle(angle=math.radians(46))
    return ob


def find_colossus_head():
    """A king whose name went down with his city: broad, flat-nosed, gilled at the jaw, with a crown like a reef."""
    p, g = kit("ColossusHead")
    rng = random.Random(8)
    bell = lambda x, w: math.exp(-(x / w) ** 2)
    def at(a, h):
        """`a` is nought at the nose; `h` runs from 0 at the neck to 1 at the crown's foot."""
        z = -14 + 58 * h
        w = lerp_line([(0, 14.0), (0.1, 15.5), (0.2, 18.0), (0.45, 21.5), (0.68, 21.5), (0.85, 20.0), (1, 17.5)], h)[0]
        d = lerp_line([(0, 14.0), (0.1, 16.0), (0.2, 19.5), (0.45, 22.0), (0.68, 22.0), (0.85, 20.5), (1, 18.0)], h)[0]
        c, s = math.cos(a), math.sin(a)
        r = (abs(s / w) ** 2.5 + abs(c / d) ** 2.5) ** (-1 / 2.5)
        u = abs(a)
        r += 5.0 * bell(h - 0.135, 0.06) * bell(u, 0.42)                                                             # Chin.
        r += (2.9 * bell(h - 0.262, 0.026) + 2.6 * bell(h - 0.338, 0.024)) * bell(u, 0.42) * (1 - 0.25 * bell(u, 0.05))     # Lips.
        r -= 3.0 * bell(h - 0.298 + 0.03 * min(u, 0.6) ** 2, 0.014) * bell(u, 0.5)                                   # The mouth, turned down.
        nose = max(0, min(1, (0.70 - h) / 0.27)) if h > 0.41 else max(0, 1 - (0.41 - h) / 0.035)
        r += (1.6 + 6.6 * nose) * bell(u, 0.11 + 0.13 * nose) * (1 if h < 0.74 else bell(h - 0.74, 0.03))              # A broad nose.
        r += 2.6 * bell(h - 0.43, 0.032) * bell(u - 0.24, 0.09)                                                      # Its wings.
        r -= 6.4 * bell(h - 0.60, 0.062) * bell(u - 0.42, 0.2)                                                      # Sockets.
        r += 4.6 * bell(h - 0.705 - 0.05 * (u - 0.4), 0.036) * bell(u - 0.40, 0.36)                                  # Brows.
        r += 3.0 * bell(h - 0.485, 0.07) * bell(u - 0.72, 0.24)                                                      # Cheeks.
        r -= 1.8 * bell(h - 0.36, 0.07) * bell(u - 0.62, 0.14)                                                       # Hollows beneath them.
        for j in range(3):
            r -= 2.4 * bell(h - (0.338 - 0.078 * j), 0.02) * (1 if 0.95 < u < 1.75 else 0)                            # Gills.
        r += 0.45 * math.sin(a * 7 + h * 23) * math.sin(h * 31 - a * 3) + 0.3 * math.sin(a * 17 + 2) * math.sin(h * 53)
        return r * s, r * c, z
    n = 34
    turns = [math.pi * (1 if t > 0 else -1) * abs(t) ** 1.55 for t in ((2 * i + 1) / n - 1 for i in range(n))]
    rows = [0, 0.06, 0.1, 0.135, 0.17, 0.215, 0.262, 0.284, 0.298, 0.314, 0.338, 0.36, 0.385, 0.41, 0.435, 0.48, 0.53, 0.57, 0.6, 0.63, 0.655, 0.68, 0.705, 0.735, 0.78, 0.88, 1.0]
    tilt = Matrix.Translation((2, -3, 0)) @ Matrix.Rotation(math.radians(13), 4, "Y") @ Matrix.Rotation(math.radians(11), 4, "X")
    broken = (((0.75, 0.45, 0.42), 28.5), ((-0.9, -0.3, 0.55), 35.0), ((0.2, 1, -0.3), 26.6))
    carve(p, at, (turns, rows), "seastone", broken)
    # The eyes: heavy lids over a slit that has not quite gone out.
    for s in (-1, 1):
        q = Vector(at(s * 0.43, 0.6))
        out_ = Vector((q.x * 0.55, q.y, 0)).normalized()
        side = Vector((0, 0, 1)).cross(out_)
        g.hull([q + side * 4.8 * f + out_ * 0.4 for f in (-1, 1)] + [q + side * 2.2 * f + Vector((0, 0, h)) + out_ * 1.0 for f in (-1, 1) for h in (-1.5, 1.3)] + [q - out_ * 1.5], "white")
        for h, r_, lift in ((2.4, 1.5, 1.7), (-2.4, 1.1, -1.2)):
            limb(p, [q + side * 5.6 * f + Vector((0, 0, h * 0.35 + lift * (1 - f * f))) + out_ * (1.3 - 1.2 * f * f) for f in (-1, -0.5, 0, 0.5, 1)], [0.5, r_, r_ * 1.15, r_, 0.5], "seastone", 4, up=out_)
        # Ears like the fins of a flying fish: spines with stone web between them. The left one is broken short.
        root = Vector((s * 20.5, -3, 20))
        tips = []
        for j in range(6):
            t = math.radians(72 - j * 27)
            long = (15, 19, 20, 18, 14, 10)[j] * (1 if s > 0 or j > 2 else 0.45)
            tip = root + Vector((s * math.cos(t) * long * 0.72, -long * 0.42 - 2, math.sin(t) * long))
            base = root + Vector((-s * 1.5, 0, (2.5 - j) * 2.7))
            tips.append((base, tip))
            p.pipe([base, base.lerp(tip, 0.55) + Vector((s * 1.0, 0.6, 0)), tip], 1.3, "seastone", 4, 0.35)
        for (a, b), (c, d) in zip(tips, tips[1:]):
            q1, q2 = a.lerp(b, 0.84), c.lerp(d, 0.84)
            p.hull([v + Vector((0, o, 0)) for v in (a, c, q1, q2, (q1 + q2) / 2 * 0.93 + (a + c) / 2 * 0.07) for o in (-0.45, 0.45)], "seastonedark")
    # The crown: two stepped courses, then a ring of tall tines, some gone.
    for z0, z1, r_ in ((41.5, 45.5, 22.4), (45.5, 48.5, 20.8)):
        p.lathe([(r_ - 4, z0 - 0.4), (r_, z0), (r_ + 0.5, z1 - 0.8), (r_, z1), (r_ - 5, z1)], (0, 0, 0), "seastonedark" if r_ > 22 else "seastone", 14, turn=0.2, smooth=False)
    for j in range(16):
        a = math.tau * j / 16
        c = Vector((math.sin(a) * 22.0, math.cos(a) * 22.0, 43.4))
        if j % 2 == 0:
            p.lathe([(1.9, -1), (1.4, 1.2), (0, 1.5)], c, "coralgold", 6, rot=turned((math.sin(a), math.cos(a), 0)), smooth=False, caps=False)
    for j in range(12):
        a = math.tau * (j + 0.5) / 12
        way = Vector((math.sin(a), math.cos(a), 0))
        side = Vector((way.y, -way.x, 0))
        c = way * 18.6 + Vector((0, 0, 48))
        if j in (2, 3, 8):
            p.hull([c + side * x * 2.6 + way * y * 1.7 + Vector((0, 0, z)) for x in (-1, 1) for y in (-1, 1) for z in (-0.5, 1.6 + 1.6 * (x == 1))], "seastone")
            continue
        h = (12.5 if j in (0, 11) else 9.5 if j % 2 else 7.0)
        p.loft([[c + side * x * w + way * (y * t + lean) + Vector((0, 0, z)) for x, y in ((-1, 0), (0, 1), (1, 0), (0, -1))] for z, w, t, lean in ((-0.5, 2.9, 1.8, 0), (h * 0.3, 2.0, 1.4, 0.2), (h * 0.62, 2.6, 1.2, 0.9), (h, 0.5, 0.4, 2.2))], "seastone")
    # A beard of carved arms, curling away into the sand.
    for s, x, long, r_ in ((-1, 3.4, 19, 2.6), (1, 3.4, 21, 2.6), (-1, 9.4, 17, 2.3), (1, 9.6, 14, 2.3), (0, 0, 24, 2.7)):
        q = Vector((s * x, 24.0 - x * 0.45, -5.5))
        p.pipe([q + Vector((0, -4, 3)), q + Vector((s * 0.6, 2, 0)), q + Vector((s * 2.0, 4 + long * 0.2, -4.0)), q + Vector((s * 3.4, long * 0.5, -7)), q + Vector((s * 4.0, long * 0.7, -10))], r_, "seastone", 5, 0.5)
    def surface(a, h):
        q = Vector(at(a, h))
        for way, far in broken:
            way = Vector(way).normalized()
            q -= way * max(0, q.dot(way) - far)
        return q
    for a, h in ((-0.85, 0.36), (0.66, 0.2), (0.45, 0.85), (1.25, 0.5)):
        q = surface(a, h)
        n_ = (surface(a + 0.06, h) - surface(a - 0.06, h)).cross(surface(a, h + 0.03) - surface(a, h - 0.03)).normalized()
        shells(p, q - (n_ if n_.dot(q) > 0 else -n_) * 0.2, n_ if n_.dot(q) > 0 else -n_, rng, 5, 1.3)
    coral(p, (-18, -4.8, 48.5), 11, rng, "coral", 4)
    settle([p, g], tilt)
    coral(p, (-27, 17, -1), 10, rng, "coralgold", 3)
    coral(p, (27, 14, -1), 8, rng, "coral", 3)
    for x, y, r_ in ((25, 24, 5), (30, 6, 3.6), (-24, 25, 3.4), (-29, -8, 5)):
        rock(p, (x, y, -0.5), r_, "seastone", rng, 0.7)
    return [p, g]


def find_colossus_hand():
    """It asks for something, or offers it. The palm looks forward and up, and a child can stand in it."""
    p, rng = Made("ColossusHand"), random.Random(12)
    lean = Matrix.Rotation(math.radians(17), 4, "X")  # Tips the fingers back; the palm then looks up a little.
    def lump(rows, m=None):
        """Sections (z, half width, half depth, x, y) with a flat front and a rounded back."""
        ring = [(math.cos(t), math.sin(t)) for t in (math.tau * i / 14 for i in range(14))]
        made = [[Vector((x + math.copysign(abs(c) ** 0.7, c) * w, y + (s * d * (0.75 if s > 0 else 1)), z)) + Vector((0.35 * math.sin(z * 1.7 + i * 2), 0.3 * math.sin(z * 2.3 + i), 0)) for i, (c, s) in enumerate(ring)] for z, w, d, x, y in rows]
        return p.loft(made, "seastone", smooth=True)
    lump([(-8, 7.0, 6.0, 0, 0), (-1, 6.8, 5.6, 0, 0), (5, 8.2, 5.2, 0, 0.2), (11, 10.8, 5.0, 0, 0.4), (17, 11.8, 4.6, 0, 0), (22, 11.4, 4.0, 0, -0.4), (24.6, 10.0, 3.0, 0, -0.6)])
    # Pads under the thumb and along the edge, and the lines of the palm.
    limb(p, [(-6.0, 2.4, 3.5), (-6.6, 3.4, 9), (-6.4, 2.8, 14.5)], [(2.6, 1.6), (3.8, 2.2), (2.4, 1.4)], "seastone", 8, up=(0, 1, 0))
    limb(p, [(6.6, 2.4, 4), (7.2, 3.0, 10), (6.8, 2.2, 17)], [(1.8, 1.3), (2.8, 1.8), (1.8, 1.1)], "seastone", 8, up=(0, 1, 0))
    for line in (((-8.5, 3.05, 17.5), (-3, 3.4, 17), (3, 3.4, 18.2), (8.6, 2.75, 20)), ((-2.6, 3.65, 5), (-2.2, 3.7, 9.5), (-4.5, 3.6, 14.5), (-9, 3.0, 16.2))):
        p.pipe(line, 0.42, "seastonedark", 4)
    # A cuff of three worn steps, set with bosses.
    for z, r_, h in ((-5.5, 10.4, 4.6), (-0.9, 9.7, 2.6), (1.7, 9.0, 1.8)):
        p.loft([[Vector((math.cos(t) * r_ * k, math.sin(t) * r_ * 0.86 * k, zz)) for t in (math.tau * i / 16 for i in range(16))] for k, zz in ((0.98, z), (1.0, z + h * 0.8), (0.95, z + h), (0.6, z + h + 0.1))], "seastonedark" if h > 4 else "seastone", caps=(False, False))
    for i in range(9):
        a = math.tau * i / 9 + 0.3
        q = Vector((math.cos(a) * 10.3, math.sin(a) * 8.9, -2.4))
        p.lathe([(1.35, -0.3), (1.0, 0.6), (0, 0.8)], q, "coralgold", 6, rot=turned((q.x, q.y * 1.2, 0)), caps=False, smooth=False)
    # Fingers of three lengths each, a little bent, webbed at the root. The third has gone.
    ends = []
    for x, y, spread, bends, longs, r_ in ((-8.4, -0.4, -10, (4, 24, 26), (8.6, 6.2, 5.0), 2.75), (-2.8, -0.8, -3, (0, 16, 22), (9.8, 7.4, 5.6), 2.95), (2.9, -0.8, 4, (4,), (5.4,), 2.95), (8.4, -0.2, 13, (10, 30, 34), (7.4, 5.4, 4.6), 2.5)):
        q, a = Vector((x, y, 22.0)), 0
        pts, wide = [q - Vector((0, 0, 2))], [(r_ * 1.0, r_ * 1.05)]
        for j, (b, long) in enumerate(zip(bends, longs)):
            a += math.radians(b)
            t = math.radians(spread) * (1 + 0.15 * j)
            way = Vector((math.sin(t) * math.cos(a), math.sin(a), math.cos(t) * math.cos(a)))
            s_ = 1 - 0.14 * j
            pts += [q + way * long * 0.12, q + way * long * 0.5, q + way * long * 0.92]
            wide += [(r_ * s_ * 1.06, r_ * s_ * 1.02), (r_ * s_ * 0.92, r_ * s_ * 0.94), (r_ * s_ * 1.0, r_ * s_ * 0.96)]
            q = q + way * long
        if len(bends) == 3:
            pts += [q + way * 0.9]
            wide[-1] = (r_ * 0.62, r_ * 0.6)
            wide += [(r_ * 0.3, r_ * 0.28)]
            # A nail like a claw's.
            back_ = Vector((0, -1, 0)) - way * -way.y
            back_.normalize()
            side = way.cross(back_)
            e = pts[-1]
            p.hull([e - way * 3.0 + back_ * r_ * 0.72 + side * f * r_ * 0.5 for f in (-1, 1)] + [e - way * 0.4 + back_ * r_ * 0.55 + side * f * r_ * 0.4 for f in (-1, 1)] + [e + way * 1.9 + back_ * 0.4, e - way * 1.2 + back_ * r_ * 0.2], "seastonedark")
        limb(p, pts, wide, "seastone", 9, up=(0, 1, 0))
        ends.append((x, y, spread))
        if len(bends) == 1:
            for j in range(4):
                p.hull([pts[-1] + Vector((math.cos(j * 1.6 + f) * 2.3, math.sin(j * 1.6 + f) * 2.2, 0)) for f in (0, 0.9)] + [pts[-1] + Vector((math.cos(j * 1.6) * 0.8, math.sin(j * 1.6) * 0.8, 1.0 + 0.7 * j)), pts[-1] - Vector((0, 0, 1.0))], "seastonedark")
    for (x0, y0, s0), (x1, y1, s1) in zip(ends, ends[1:]):
        a, b = Vector((x0 + 1.4, y0, 22.5)), Vector((x1 - 1.4, y1, 22.5))
        up0, up1 = Vector((math.sin(math.radians(s0)), 0.05, 1)), Vector((math.sin(math.radians(s1)), 0.05, 1))
        p.hull([v + Vector((0, o, 0)) for v in (a, b, a + up0 * 6.5, b + up1 * 6.0, (a + b) / 2 + (up0 + up1) * 2.0) for o in (-0.7, 0.7)], "seastonedark")
    # The thumb, held out from the rest.
    limb(p, [(-7, 0.6, 5), (-11.5, 1.8, 10), (-15.0, 3.6, 14), (-16.8, 5.4, 18.5), (-16.4, 7.4, 22.4), (-15.6, 8.4, 24.2)], [(3.4, 3.2), (3.6, 3.4), (3.1, 2.9), (3.3, 3.0), (2.4, 2.0), (0.9, 0.8)], "seastone", 9, up=(0, 1, 0))
    p.hull([(-17.6, 6.6, 21), (-15.2, 6.0, 21), (-16.8, 7.6, 24), (-15.0, 7.2, 24), (-15.8, 8.6, 27), (-16.2, 8.4, 21)], "seastonedark")
    shells(p, (10.0, -1.4, 12), (1, -0.3, 0), rng, 7, 1.0)
    shells(p, (-4, -5.2, 9), (-0.2, -1, 0), rng, 7, 1.1)
    shells(p, (-3.6, -4.2, 31), (0, -1, 0.1), rng, 4, 0.7)
    settle([p], lean)
    # What fell off lies in the sand: most of a finger.
    limb(p, [(13, 13, 0.6), (15.6, 17, 1.4), (17.6, 20, 1.6), (20.4, 22.4, 1.0), (23, 23, 0.2)], [2.7, 2.5, 2.7, 2.2, 0.9], "seastone", 8)
    coral(p, (-13, 9, -0.6), 8, rng, "coral", 4)
    coral(p, (14, -4, -0.6), 6.5, rng, "coralgold", 4)
    for x, y, r_ in ((12, 6, 2.6), (-9, 14, 2.0), (8, -13, 2.8), (17, 9, 1.6)):
        rock(p, (x, y, -0.4), r_, "seastone", rng, 0.7)
    return [p]


def find_gate():
    """The way into a drowned city. Its builders liked steps; the sea has taken one shoulder of it."""
    p, rng = Made("SunkenGate"), random.Random(31)
    def block(x0, x1, y0, y1, z0, z1, mat="seastone", loose=0.35, turn_=0.0, lean=0.0):
        """One stone, no two cut alike."""
        c = Vector(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
        m = Matrix.Translation(c) @ Euler((0, math.radians(lean), math.radians(turn_ + rng.uniform(-1, 1) * loose * 2))).to_matrix().to_4x4()
        in_ = 0.9 + rng.uniform(-0.04, 0.04)
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            v.co = Vector((v.co.x * (x1 - x0) + rng.uniform(-loose, loose), v.co.y * (y1 - y0) + rng.uniform(-loose, loose), v.co.z * (z1 - z0 - 0.12)))
        bm.transform(m)
        p.add(bm, mat, 0)
    # Each leg is a stack of courses that steps in as it climbs. (foot, top, inner edge, outer edge, half depth)
    courses = [(-6, 5, 17, 47, 13.5), (5, 13, 18.5, 45, 12), (13, 22, 20, 43, 10.8), (22, 25, 18.8, 44, 11.6), (25, 34, 20.5, 41.5, 10), (34, 43, 20.5, 40, 9.4), (43, 46, 18.6, 41.2, 10.4), (46, 54, 18.0, 38.5, 9.2)]
    for s in (-1, 1):
        for i, (z0, z1, a, b, d) in enumerate(courses):
            band = z1 - z0 <= 3
            if s > 0 and i > 5:
                continue
            cut = 1 if band else 2
            shift = 0.5 + (0.12 if i % 2 else -0.12)
            xs = [a, b] if band else [a, a + (b - a) * shift, b]
            for j, (x0, x1) in enumerate(zip(xs, xs[1:])):
                if s > 0 and i == 5 and j == 1:
                    continue
                for y0, y1 in (((-d, d),) if band or i == 0 else ((-d, rng.uniform(-1.5, 1.5)), (0, d))):
                    if s > 0 and i == 5 and y0 < -1:
                        continue
                    lo, hi = sorted((s * x0, s * x1))
                    block(lo, hi, y0, y1, z0, z1, "seastonedark" if band else "seastone")
    # Over the way: stones that lean on one another towards the middle, and stop where the sea broke through.
    for x0, x1, z0, z1, d, lean in ((-38, -24, 54, 64, 9.4, 0), (-24, -11, 53.4, 64.2, 9.0, 0), (-11, 1.5, 53.8, 64, 9.2, 1.5), (1.5, 11, 52.6, 62.4, 8.8, 5)):
        block(x0, x1, -d, d, z0, z1, "seastone", 0.3, 0, lean)
    for x0, x1, z0, z1, d in ((-41, 3, 64, 67, 10.6), (-36, -17, 67, 73, 8.4), (-17, -2, 67, 72.4, 8.2)):
        block(x0, x1, -d, d, z0, z1, "seastonedark" if z1 - z0 < 3.5 else "seastone", 0.35)
    # Corbels under the lintel, stepped.
    for k in range(3):
        block(-18.6 + k * 0, -14.5 + k * 2.4, -7.5, 7.5, 47.0 + k * 2.2, 49.3 + k * 2.2, "seastone", 0.15)
    # On the crown, a finned sun: the sign of the people who lived here.
    for s in (-1, 1):
        y = s * 6.7
        p.lathe([(6.6, 0), (6.6, 1.1), (5.4, 1.5), (4.6, 0.8), (2.6, 0.8), (2.0, 1.9), (0, 2.2)], (-20.5, y * 1.26, 68.6), "coralgold", 14, rot=turned((0, s, 0)), smooth=False, caps=False)
    for j in range(7):
        a = math.radians(33 + 19 * j)
        c = Vector((-19, 0, 71.6))
        way = Vector((math.cos(a), 0, math.sin(a)))
        side = Vector((-way.z, 0, way.x))
        long = (7, 8, 9, 9.6, 9, 8, 4)[j]
        p.hull([c + way * 1.5 + side * f * 1.5 + Vector((0, o, 0)) for f in (-1, 1) for o in (-2.2, 2.2)] + [c + way * long + side * f * 0.5 + Vector((0, o, 0)) for f in (-1, 1) for o in (-1.2, 1.2)], "seastone")
    # Carved into the legs, front and back: a tall panel with a coiled serpent, worn nearly flat.
    for s, top_ in ((-1, 41), (1, 33)):
        for f in (-1, 1):
            x, y = s * 30.5, f * 10.4
            for a_, b_, h0, h1 in ((-7.5, -6.3, 26, top_), (6.3, 7.5, 26, top_)):
                block(x + a_, x + b_, min(y, y + f * 0.7), max(y, y + f * 0.7), h0, h1, "seastonedark", 0.05)
            if f > 0:
                n = 16 if top_ > 40 else 8
                p.pipe([Vector((x + 4.2 * math.sin(t * 0.9) * (1 - 0.03 * t), y - (0.1 if t < n * 0.55 or top_ < 40 else 0.5), 26.8 + (top_ - 28) * t / n)) for t in range(n + 1)], 1.15, "seastonedark", 4, 0.55)
    # A bowl for fire at each side of the way; one has been tipped over.
    for s in (-1, 1):
        block(s * 23.5 - 4.5, s * 23.5 + 4.5, 14, 22.5, -4.5, 5.0, "seastone", 0.2)
        block(s * 23.5 - 3.4, s * 23.5 + 3.4, 15, 21.5, 5.0, 7.0, "seastonedark", 0.15)
        m = len(p.parts)
        p.lathe([(1.8, 0), (1.3, 2), (4.6, 5.6), (5.0, 6.8), (4.2, 6.9), (1.5, 4.0), (0, 3.8)], (0, 0, 0), "coralgold", 10, smooth=False)
        since(p, m, Matrix.Translation((s * 23.5, 18.2, 7)) if s < 0 else Matrix.Translation((15.6, 28, 3.0)) @ Matrix.Rotation(math.radians(104), 4, "Y"))
    # Steps up into the gate, and paving through it.
    for k in range(3):
        for j in range(3):
            a = -17 + j * 11.4
            block(a, a + 11.2, 13.5, 26 - k * 3.6, -4.4 if k == 0 else 0.6 * k, 0.6 + 0.6 * k, "seastone" if (k + j) % 2 else "seastonedark", 0.12)
    block(-17, 0, -13.5, 13.5, -4.6, 1.8, "seastonedark", 0.1)
    block(0.2, 17, -13.5, 13.5, -4.6, 1.75, "seastone", 0.1)
    # What the break brought down.
    for x, y, z, a, b, c, t, l in ((9, 1, 5.4, 12, 9, 7, 24, 27), (33, 19, 3.2, 13, 9, 8, -32, 12), (44, -18, 2.4, 9, 8, 7, 15, -20), (50, 9, 1.6, 7, 9, 6, 40, 18), (25, -21, 2.0, 11, 7, 6, -14, -9), (2, -24, 0.8, 7, 6, 5, 33, 14), (28, 0, 45.6, 9, 8, 5, 12, -9)):
        block(x - a / 2, x + a / 2, y - b / 2, y + b / 2, z - c / 2, z + c / 2, "seastone" if t > 0 else "seastonedark", 0.6, t, l)
    # Weed hangs from the high stones; shells and coral hold the low ones.
    for x, y, z, long in ((-33, 9.8, 63, 15), (-29, 10.0, 63.6, 9), (-8, 9.6, 53.4, 12), (-3, 9.2, 53, 18), (5, 8.8, 52.6, 10), (8, -9, 52.8, 14), (-14, -9.8, 63, 11), (22, 10.4, 34, 13), (38, 4, 34, 16)):
        q = Vector((x, y, z))
        rows = [[q + Vector((f * w + 1.2 * math.sin(t * 5 + x), 0.25 + 0.7 * math.sin(t * 6), -long * t)) for f in (-1, 0, 1)] + [q + Vector((1.2 * math.sin(t * 5 + x), -0.2 + 0.7 * math.sin(t * 6), -long * t))] for t, w in ((0, 0.8), (0.3, 1.3), (0.65, 1.0), (1, 0.15))]
        p.loft(rows, "moss", smooth=True)
    for at_, way in (((-19.5, 6, 16), (1, 0, 0)), ((-36, 11.2, 12), (0, 1, 0)), ((20, 11.8, 9), (-0.3, 1, 0)), ((-25, -11, 28), (0, -1, 0)), ((-6, 9.4, 58), (0, 1, 0))):
        shells(p, at_, way, rng, 5, 1.4)
    coral(p, (-46, 14, -0.5), 11, rng, "coral", 5)
    coral(p, (38, 6, 34), 9, rng, "coral", 4)
    coral(p, (19, -17, -0.5), 9, rng, "coralgold", 4)
    return [p]


def studs(p, spots, way, r=0.7, mat="iron"):
    """Rivets for the far-seen things: a point is enough."""
    rot = turned(way)
    for at in spots:
        p.lathe([(r, 0), (0, r * 0.8)], at, mat, 4, rot=rot, smooth=False, caps=False)


# The old war's machines: boiler plate, stovepipe and rivets.
def stove(p, a, b, r, mat, hoops=2, sides=10, r2=None, caps=True):
    """A length of pipe with rolled seams standing proud of it."""
    a, b = Vector(a), Vector(b)
    long, r2 = (b - a).length, r if r2 is None else r2
    prof = [(r, 0)]
    for k in range(hoops):
        z = long * (k + 0.5) / hoops
        q = r + (r2 - r) * z / long
        prof += [(q, z - 0.7), (q + 0.65, z), (q, z + 0.7)]
    return p.lathe(prof + [(r2, long)], a, mat, sides, rot=turned(b - a), caps=caps)


def crimp(p, points, r, mat, gores=6, sides=10, caps=(False, False)):
    """A stovepipe elbow: gore beside gore round the bend, as a tinsmith makes it."""
    a, m, b = (Vector(q) for q in points)
    line, wide = [], []
    for i in range(gores * 2 + 1):
        t = i / (gores * 2)
        line.append((1 - t) ** 2 * a + 2 * t * (1 - t) * m + t * t * b)
        wide.append(r * (1.04 if i % 2 else 0.9))
    d = (b - a).cross(m - a)
    return limb(p, line, wide, mat, sides, up=d, caps=caps)


def rivets(p, at, way, r, n, size=0.8, lift=0.0, mat="irondark", start=0.0):
    """A ring of rivet heads round a drum whose axis is `way`."""
    m = Matrix.Translation(at) @ Vector(way).normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
    for k in range(n):
        a = start + math.tau * k / n
        q = Vector((math.cos(a), math.sin(a), 0))
        p.lathe([(size, 0), (0, size * 0.85)], m @ (q * (r + lift - 0.1)), mat, 4, rot=turned(m.to_3x3() @ q), smooth=False, caps=False)


def iron_hand(p, m, bends, thumb=30, wide=1.0):
    """Wrist at the origin, fingers along +Y, the palm looking up. `bends` has three angles for each finger."""
    mark = len(p.parts)
    p.lathe([(5.2, -1), (5.2, 1.5), (4.2, 2.2)], (0, 0, 0), "irondark", 10, rot=(-90, 0, 0))
    p.hull([(x * wide, y, z) for x, y, z in ((-5, 1.5, -2.8), (5, 1.5, -2.8), (-8.6, 7, -3.2), (8.6, 7, -3.2), (-8.4, 16, -2.8), (8.4, 16, -2.8), (-5, 1.5, 1.6), (5, 1.5, 1.6), (-8.6, 7, 1.8), (8.6, 7, 1.8), (-8.4, 16, 1.4), (8.4, 16, 1.4))], "ironpaint")
    p.hull([(x * 0.82, y, z) for x, y, z in ((-7, 5, 1.6), (7, 5, 1.6), (-7.6, 14.5, 1.4), (7.6, 14.5, 1.4), (-6, 6.4, 2.6), (6, 6.4, 2.6), (-6.4, 13.4, 2.4), (6.4, 13.4, 2.4))], "irondark")
    studs(p, [(x, y, 2.0) for x in (-7.4, 7.4) for y in (7.6, 14)], (0, 0, 1), 0.7, "irondark")
    def digit(q, side, a, angles, longs, r):
        axis = Vector((side, 0, 0))
        base = Vector(q)
        for j, (b, long) in enumerate(zip(angles, longs)):
            a += math.radians(b)
            way = Vector((axis.x * math.cos(a), math.cos(a) * math.sqrt(max(0, 1 - side * side)), math.sin(a)))
            across_ = way.cross(Vector((0, 0, 1)) if abs(way.z) < 0.9 else Vector((0, -1, 0))).normalized()
            s_ = r * (1 - 0.1 * j)
            p.lathe([(s_ * 0.78, -s_ * 1.12), (s_ * 0.78, s_ * 1.12)], base, "irondark", 6, rot=turned(across_))
            e = base + way * long
            stove(p, base + way * s_ * 0.5, e - way * s_ * 0.45, s_, "ironpaint" if j % 2 == 0 else "iron", 0, 6, r2=s_ * 0.9)
            base = e
        p.lathe([(r * 0.72, -r * 0.5), (r * 0.7, r * 0.3), (0, r * 0.8)], base, "irondark", 6, rot=turned(way), caps=False)
    for x, b, longs in zip((-6.6, -2.2, 2.2, 6.6), bends, ((8.0, 6.6, 5.2), (9.0, 7.4, 5.6), (8.6, 7.0, 5.4), (7.2, 5.8, 4.6))):
        digit((x * wide, 17.4, -0.6), 0.03 * x, 0, b, longs, 1.95)
    digit((-8.8 * wide, 6.4, 0.2), -0.72, math.radians(8), (0, thumb), (7.6, 6.2), 2.15)
    since(p, mark, m)


def find_guardian():
    """It sat down when the war was over and nobody came to tell it what to do next."""
    p, g = kit("OldGuardian")
    rng = random.Random(1911)
    # -- the boiler, built upright, then bent forward from the hips
    mark, gmark = len(p.parts), len(g.parts)
    p.lathe([(17, -8), (24.5, -1), (26.6, 12), (27.2, 26), (26.0, 50), (23.4, 58), (18.0, 64.5), (9.0, 69), (0, 69)], (0, 0, 10), "ironpaint", 16)
    for z, r_, h in ((12, 25.3, 2.2), (30.5, 27.0, 2.4), (49, 26.7, 2.2), (62.5, 25.0, 2.0)):
        p.lathe([(r_ - 0.8, 0), (r_ + 0.9, 0.2), (r_ + 0.9, h - 0.2), (r_ - 0.8, h)], (0, 0, z), "irondark", 16, caps=False)
        rivets(p, (0, 0, z + h / 2), (0, 0, 1), r_ + 0.9, 16, 0.95, start=math.pi / 16, lift=-0.25)
    on = lambda a, z, lift=0.0: Vector((math.sin(a) * (lerp_line([(10, 26), (22, 26.6), (34, 27.2), (48, 27.0), (60, 26.0)], z)[0] + lift), math.cos(a) * (lerp_line([(10, 26), (22, 26.6), (34, 27.2), (48, 27.0), (60, 26.0)], z)[0] + lift), z))
    # The fire door, on hinges, with a grate below it where the ash came out.
    p.lathe([(10.2, -2.5), (10.2, 1.6), (9.2, 2.4), (7.8, 2.4)], (0, 25.4, 40.5), "irondark", 16, rot=(-90, 0, 0), caps=False)
    p.lathe([(7.9, 1.2), (7.6, 2.8), (5.4, 3.8), (2.4, 4.3), (0, 4.4)], (0, 25.4, 40.5), "iron", 16, rot=(-90, 0, 0), caps=False)
    for z in (36.6, 44.4):
        beam(p, (-10.8, 28.0, z), (3.4, 30.2, z), 1.0, 1.5, "irondark")
        p.box((2.0, 2.4, 3.2), (-11.4, 26.6, z), "irondark", bevel=0)
    p.pipe([(7.6, 28.0, 38.5), (9.6, 29.6, 40.5), (7.6, 28.0, 42.5)], 0.6, "irondark", 5)
    studs(p, [(9.2 * math.cos(math.tau * k / 10), 27.7, 40.5 + 9.2 * math.sin(math.tau * k / 10)) for k in range(10)], (0, 1, 0), 0.75, "iron")
    p.box((15, 4, 6.4), (0, 25.6, 21.4), "irondark", bevel=0)
    for k in range(6):
        p.box((1.0, 1.2, 5.6), (-5.9 + k * 2.36, 27.9, 21.4), "iron", bevel=0)
    # Two dials; one has lost its glass and its needle hangs.
    for x, z, r_ in ((15.5, 53.5, 3.6), (-15.0, 55.0, 2.9)):
        a = math.atan2(x, 21.5)
        q, way = on(a, z - 1.5, -1.6), Vector((math.sin(a), math.cos(a), 0.12))
        p.lathe([(r_, 0), (r_, 2.2), (r_ * 0.8, 1.7), (0, 1.7)], q, "iron", 8, rot=turned(way), caps=False)
        face = q + way * 1.9
        side = way.cross(Vector((0, 0, 1))).normalized()
        beam(p, face, face + side * r_ * 0.4 + Vector((0, 0, (0.55 if x > 0 else -0.7) * r_)), 0.4, 0.3, "socket", up=way)
    # A plate gone from the side: tubes within, and the torn edge curled out.
    a = 0.98
    for k in range(3):
        for q in ((a - 0.2, a - 0.12), (a + 0.12, a + 0.2)):
            pass
    p.hull([on(a + da, z, lift) for da in (-0.26, 0.26) for z in (17, 28.6) for lift in (-3, 0.15)], "socket")
    for k in range(5):
        da = -0.2 + 0.1 * k
        p.pipe([on(a + da, 16.6, 0.5), on(a + da, 22, 0.7 if k != 2 else 2.6), on(a + da, 29, 0.5)], 0.75, "coralgold" if k % 2 else "iron", 5)
    for da0, z0, da1, z1, out_ in ((-0.27, 16.8, -0.27, 23, 3.2), (-0.27, 23, -0.27, 28.8, 1.6), (0.27, 16.8, 0.27, 28.8, 2.6), (-0.2, 28.8, 0.16, 28.8, 2.2)):
        u, v = on(a + da0, z0, -0.2), on(a + da1, z1, -0.2)
        n = (u + v) / 2
        n = Vector((n.x, n.y, 0)).normalized()
        away = ((u + v) / 2 - on(a, 22.8)) * 0.18
        p.hull([u, v, u + n * 0.6, v + n * 0.6, u.lerp(v, 0.35) + n * out_ + away, u.lerp(v, 0.6) + n * (out_ + 0.3) + away * 1.3], "iron")
    # Patches put on in the field, never painted.
    for a, z, w, h in ((-0.72, 19, 0.2, 5.0), (-1.7, 40, 0.24, 6.5), (2.5, 24, 0.22, 6), (0.72, 34.6, 0.12, 3.0)):
        p.hull([on(a + s * w, z + t * h, l) for s in (-1, 1) for t in (-1, 1) for l in (-1.6, 0.75)], "iron")
        studs(p, [on(a + s * w * 0.8, z + t * h * 0.8, 0.7) for s in (-1, 1) for t in (-1, 1)], (math.sin(a), math.cos(a), 0), 0.6, "irondark")
    # Stack and safety valves on its back; the stack leans and has lost its cap.
    limb(p, [(9, -22, 50), (10, -27, 60), (10.5, -28, 74), (12.5, -30.5, 92)], [4.6, 4.8, 4.3, 4.2], "irondark", 8, up=(1, 0, 0), caps=(True, False))
    p.lathe([(4.0, -1), (5.3, -0.6), (5.3, 1.4), (3.7, 1.6), (3.5, -4), (0, -4)], (12.5, -30.5, 92), "iron", 10, rot=turned((2, -2.5, 18)), caps=False)
    p.lathe([(5.0, -1), (5.4, 0), (5.0, 1)], (10.3, -27.6, 68), "iron", 10, rot=turned((0.5, -1, 14)), caps=False)
    for x in (-11, -5.5):
        p.lathe([(1.7, 0), (1.7, 6), (2.6, 6.6), (2.6, 8.4), (0.6, 11.4), (0, 12)], (x, -18.5, 67.5), "coralgold", 6, smooth=False)
    # Shoulders: the right one still holds an arm. The left is an open socket.
    for s in (-1, 1):
        q = Vector((s * 22, 0, 62))
        p.lathe([(13.4, -4), (13.6, 2.5), (12.4, 6.6), (9.4, 9.8), (7.4, 10.4), (7.2, 7.0), (0, 6.6)] if s > 0 else [(13.4, -4), (13.6, 2.5), (12.4, 6.6), (8.6, 10.4), (4, 11.8), (0, 12)], q, "ironpaint", 12, rot=(0, 90 * s, 0))
        p.lathe([(13.0, -0.2), (14.6, 1.1), (13.0, 2.4)], q + Vector((s * 0.4, 0, 0)), "irondark", 12, rot=(0, 90 * s, 0), caps=False)
        rivets(p, q + Vector((s * 1.5, 0, 0)), (s, 0, 0), 14.4, 12, 0.9, start=math.pi / 12, lift=-0.4)
    for k in range(7):  # Torn metal round the empty socket.
        a_ = math.tau * k / 7 + 0.2
        u, v = [Vector((31.6, 7.6 * math.cos(t), 62 + 7.6 * math.sin(t))) for t in (a_, a_ + 0.62)]
        out_ = Vector((0, math.cos(a_ + 0.3), math.sin(a_ + 0.3)))
        p.hull([u, v, u + out_ * 1.2, v + out_ * 1.2, (u + v) / 2 + out_ * rng.uniform(1.5, 4) + Vector((rng.uniform(1.5, 6), 0, 0))], "iron")
    for y, z, long, x in ((3, 58, 19, 5), (-3, 59, 27, 3.5), (0.5, 56.5, 12, 6.5), (-4, 62, 9, 5)):
        p.pipe([(28, y, z), (32 + x * 0.7, y, z - 1), (32 + x, y * 1.3, z - long * 0.45), (31 + x, y * 1.2 + 1, z - long)], 0.75, "socket" if long > 15 else "coralgold", 5)
    # Moss, and bushes where the rain gathered.
    for x, y, z, r_ in ((-24, 4, 74, 7), (-28, -5, 72, 5.5), (-18, -7, 74, 6), (22, 3, 74.4, 6.4), (26, -6, 72.4, 5), (4, -14, 75, 7), (-8, 14, 74, 5)):
        tuft(p, (x, y, z), r_, "moss", rng, 0.34)
    for x, y, z, r_ in ((-25, 0, 77, 4.6), (-20.6, -5, 78.5, 3.8), (23, -3, 77, 4.0)):
        bush(p, (x, y, z), r_ * 0.85, rng, 2)
    p.pipe([(-22, -2, 73), (-23, -2.6, 78), (-21, -3, 83)], 0.7, "plankOld", 5, 0.5)
    bush(p, (-21, -3, 84.5), 4.6, rng, 3)
    for a, z0, z1, w in ((-0.5, 73, 60, 1.6), (0.35, 74, 64, 1.2), (-2.2, 72, 52, 1.8), (2.7, 73, 58, 1.4)):  # Creeper down the plates.
        rs = lambda z: lerp_line([(60, 26.4), (68, 23.8), (74.5, 18.4)], z)[0] + 0.3
        rows = []
        for t in (0, 0.35, 0.7, 1):
            z = z0 + (z1 - z0) * t
            aa = a + 0.05 * math.sin(t * 7)
            q = Vector((math.sin(aa) * rs(z), math.cos(aa) * rs(z), z))
            side = Vector((math.cos(aa), -math.sin(aa), 0))
            n = Vector((math.sin(aa), math.cos(aa), 0.3))
            ww = w * (1.2 - t) + 0.2
            rows.append([q - side * ww, q + n * 0.8, q + side * ww, q - n * 0.6])
        p.loft(rows, "moss", smooth=True)
    # -- the head: a lighthouse lantern on a short neck, hanging
    hmark, hg = len(p.parts), len(g.parts)
    crimp(p, [(0, 0, -4), (0, 1.0, 1), (0, 0, 5)], 7.4, "irondark", 2, 10)
    p.lathe([(8, 3.4), (14.6, 5.0), (15.4, 5.4), (15.4, 7.0), (11, 7.2), (11, 9.8), (0, 9.8)], (0, 0, 0), "iron", 12)
    for k in range(12):  # A rail that somebody once polished.
        a = math.tau * k / 12
        if k != 4:
            rod(p, (14.6 * math.cos(a), 14.6 * math.sin(a), 6.8), (14.6 * math.cos(a), 14.6 * math.sin(a), 10.8), 0.34, "irondark", 4, caps=False)
    p.pipe([(14.6 * math.cos(math.tau * k / 24), 14.6 * math.sin(math.tau * k / 24), 10.8) for k in range(10, 31, 2)], 0.42, "irondark", 3)
    lens = [(9.8, 9.6), (11.2, 12.6), (11.8, 16), (11.8, 20), (11.2, 23.4), (9.8, 26.2)]
    p.lathe([(r_ - 0.35, z) for r_, z in lens], (0, 0, 0), "glass", 12, caps=False)
    for k in range(8):
        a = math.tau * (k + 0.5) / 8
        if k in (5,):
            continue
        p.pipe([(math.cos(a) * (r_ + 0.2), math.sin(a) * (r_ + 0.2), z) for r_, z in lens[::3]], 0.6, "irondark", 3)
    for z, r_ in ((14, 11.4), (22, 11.4)):
        p.lathe([(r_ - 0.5, z - 0.6), (r_ + 0.4, z), (r_ - 0.5, z + 0.6)], (0, 0, 0), "irondark", 12, caps=False)
    # The lamp itself: a round bull's eye that shows it which way it looks.
    p.lathe([(7.8, -2.5), (7.8, 1.6), (6.8, 2.2), (6.2, 1.4)], (0, 10.4, 18), "coralgold", 14, rot=(-90, 0, 0), caps=False)
    facing(g.lathe([(6.4, 0.6), (4.4, 1.7), (2.2, 2.3), (0, 2.5)], (0, 10.6, 18), "white", 14, rot=(-90, 0, 0), caps=False), (0, 1, 0))
    p.lathe([(12.4, 25.6), (13.8, 26.0), (13.8, 27.4), (8.4, 32.0), (3.0, 34.6), (3.0, 37.0), (4.0, 37.6), (0, 40.4)], (0, 0, 0), "ironpaint", 10)
    rod(p, (0, 0, 40), (1.0, 0, 46), 0.3, "irondark", 4)
    # A sun hood over the eye, dented at one side, like a tired eyelid.
    rows = []
    for k in range(7):
        a = math.radians(-78 + 156 * k / 6)
        dent = 1.6 if k == 5 else 0
        for_ = Vector((math.sin(a) * 9.0, 0, math.cos(a) * 9.0 - dent))
        rows.append([Vector((0, y, 18)) + for_ * m_ for y, m_ in ((10.0, 1.0), (16.5 - 0.27 * (k - 3) ** 2, 1.05), (16.5 - 0.27 * (k - 3) ** 2, 0.97), (10.0, 0.9))])
    p.loft(rows, "ironpaint")
    tuft(p, (-5, -4, 32.4), 5, "moss", rng, 0.4)
    bow = Matrix.Translation((0, 5.0, 77.0)) @ Matrix.Rotation(math.radians(9), 4, "Y") @ Matrix.Rotation(math.radians(-40), 4, "X")
    since(p, hmark, bow)
    since(g, hg, bow)
    lean = Matrix.Translation((0, -4, 1.0)) @ Matrix.Translation((0, 0, 8)) @ Matrix.Rotation(math.radians(-8), 4, "X") @ Matrix.Translation((0, 0, -8))
    since(p, mark, lean)
    since(g, gmark, lean)
    # -- the hips and the legs
    p.lathe([(12.5, -22), (13.4, -20), (13.4, 20), (12.5, 22)], (0, -2, 10.5), "irondark", 12, rot=(0, 90, 0))
    def boot(ankle, m):
        mark = len(p.parts)
        p.hull([(x, y, z) for x, y, z in ((-7.6, -8, -9), (7.6, -8, -9), (-9, 16, -9), (9, 16, -9), (-6, 20.5, -9), (6, 20.5, -9), (-7.4, -8, -2), (7.4, -8, -2), (-6.4, 5, 2.6), (6.4, 5, 2.6), (-8.4, 16, -4.6), (8.4, 16, -4.6), (-5.6, 20, -5.4), (5.6, 20, -5.4), (-6, -6.5, 1.6), (6, -6.5, 1.6))], "ironpaint")
        p.hull([(x, y, z) for x, y in ((-8.4, -9), (8.4, -9), (-9.9, 16.6), (9.9, 16.6), (-6.4, 21.8), (6.4, 21.8)) for z in (-11.4, -8.8)], "irondark")
        for y in (2.0, 9.5):
            p.hull([(x, y + dy, z + o) for dy in (-1.2, 1.2) for x, z in ((-8.7, -7.6), (8.7, -7.6), (-7.0, 1.0 - y * 0.42 + 1.6), (7.0, 1.0 - y * 0.42 + 1.6)) for o in (0, 0.9)], "iron")
        p.lathe([(6.2, -9), (6.2, 9)], (0, 0, 1.0), "irondark", 10, rot=(0, 90, 0))
        since(p, mark, Matrix.Translation(ankle) @ m)
    for hip, knee, ankle, m in (((-14, 0, 12), (-23, 31, 47), (-25, 43, 11.0), Matrix.Rotation(math.radians(8), 4, "Z")),
                                ((14, 0, 11), (22, 42, 14.5), (28, 80, 9.5), Matrix.Rotation(math.radians(-11), 4, "Z") @ Matrix.Rotation(math.radians(72), 4, "X"))):
        hip, knee, ankle = Vector(hip), Vector(knee), Vector(ankle)
        a, b = (knee - hip).normalized(), (ankle - knee).normalized()
        k0, k1 = knee - a * 7.5, knee + b * 7.5
        stove(p, hip + a * 4, k0, 8.6, "ironpaint", 1, 10, 7.8)
        crimp(p, [k0, knee + (a - b) * 2.0, k1], 8.0, "irondark", 2, 10)
        stove(p, k1, ankle - b * 1.0, 7.6, "iron", 2, 10, 8.8)
        # The knee: a cap held by two bolts.
        n = (a - b).normalized()
        p.lathe([(6.6, -1.5), (6.2, 1.2), (3.6, 3.0), (0, 3.4)], knee + n * 5.2, "ironpaint", 10, rot=turned(n))
        side = a.cross(b).normalized()
        for s in (-1, 1):
            p.lathe([(3.2, 0), (3.2, 1.4), (1.4, 2.0), (0, 2.0)], knee + n * 0.6 + side * s * 7.0, "coralgold", 6, rot=turned(side * s), caps=False, smooth=False)
            rod(p, hip + a * 14 + side * s * 9.4, knee - a * 3 + side * s * 8.6, 1.0, "iron", 5)
        rivets(p, hip + a * (knee - hip).length * 0.42, a, 8.4, 10, 0.8, 0.0)
        boot(ankle, m)
    # -- the arm that is left, hung over the knee that is up
    sh, el, wr = lean @ Vector((-31.5, 1, 62)), Vector((-48, 11, 38)), Vector((-31, 34.5, 57.5))
    a, b = (el - sh).normalized(), (wr - el).normalized()
    k0, k1 = el - a * 5.5, el + b * 5.5
    stove(p, sh - a * 3, k0, 6.6, "ironpaint", 2, 10, 5.8)
    crimp(p, [k0, el, k1], 6.0, "irondark", 3, 10)
    stove(p, k1, wr - b * 1, 5.8, "iron", 2, 10, 6.8)
    rivets(p, k1 + b * 13, b, 6.5, 8, 0.75, 0.0)
    side = a.cross(b).normalized()
    p.lathe([(2.8, -7), (2.8, 7)], el, "coralgold", 8, rot=turned(side), smooth=False)
    rod(p, k1 + Vector((0, 0, -6.6)), wr + Vector((0, 0, -7)) - b * 6, 0.9, "iron", 5)
    down = Vector((0.55, 0.78, -0.42))
    iron_hand(p, frame(wr, Vector((-0.82, 0.57, 0)), down), ((-2, 26, 24), (4, 30, 26), (0, 34, 22), (8, 26, 30)), 26, 0.95)
    # -- what a hundred years have heaped round it
    for x, y, r_ in ((-16, 26, 6), (34, 30, 5), (-34, -18, 8), (26, -24, 9), (8, 34, 4), (40, 74, 4.6)):
        rock(p, (x, y, -1.0), r_, "irondark" if r_ < 4.5 else "stone" if "stone" in MATS else "seastone", rng, 0.6)
    for x, y, r_ in ((-31, -10, 8), (31, -12, 7), (0, 30, 7), (36, 88, 5)):
        tuft(p, (x, y, 0.2), r_, "moss", rng, 0.4)
    for x, y, r_ in ((-34, 8, 4.4), (36, -4, 4)):
        bush(p, (x, y, 1.6), r_, rng)
    p.hull([(x, y, z) for x, y in ((-27, -24), (27, -24), (-24, 20), (24, 20)) for z in (-4.6, -0.6)], "moss")
    settle([p, g], Matrix.Scale(1.07, 4))
    return [p, g]


def find_guardian_arm():
    """The other arm, thrown a long way off, with its hand open to the sky."""
    p, rng = Made("GuardianArm"), random.Random(44)
    sh, el, wr = Vector((3, -44, 6.4)), Vector((-3.5, -11, 7.6)), Vector((2, 17, 5.0))
    a, b = (el - sh).normalized(), (wr - el).normalized()
    k0, k1 = el - a * 6.5, el + b * 6.5
    stove(p, sh + a * 5, k0, 9.6, "ironpaint", 3, 14, 8.8, caps=False)
    crimp(p, [k0, el, k1], 9.1, "irondark", 4, 14)
    stove(p, k1, wr - b * 1.5, 8.6, "iron", 3, 14, 9.6)
    p.lathe([(9.6, 0), (7.4, 2.2), (0, 2.2)], wr - b * 1.6, "irondark", 14, rot=turned(b), caps=False)
    p.lathe([(9.0, 0), (9.0, 1.4)], k0 - a * 1, "irondark", 14, rot=turned(a))
    for q, n, r_, m_ in ((sh + a * 9, a, 9.6, 14), (sh + a * 22, a, 9.1, 14), (k1 + b * 9, b, 9.1, 14)):
        rivets(p, q, n, r_, m_, 0.8, 0.15)
    # The root, where it came away: a flange bent out of round, plates curled back, and what ran down the middle.
    fr = frame(sh + a * 5, a.cross(Vector((0, 0, 1))), a.cross(a.cross(Vector((0, 0, 1)))) * -1)
    e1, e2 = a.cross(Vector((0, 0, 1))).normalized(), Vector((0, 0, 1))
    c = sh + a * 5
    ring = lambda t, r_, d: c + (e1 * math.cos(t) + e2 * math.sin(t) * (0.9 + 0.1 * math.cos(t))) * r_ - a * d
    p.loft([[ring(math.tau * k / 14, r_, d) for r_, d in ((9.4, -1.2), (11.4, -0.6), (11.4, 1.4), (8.4, 1.6), (8.2, -9), (9.0, -9))] for k in [*range(14), 0]], "irondark", caps=(False, False))
    facing(p.lathe([(8.6, 0), (0, 0)], c + a * 8, "socket", 14, rot=turned(-a), caps=False), -a)
    for k in range(9):
        t = math.tau * k / 9 + rng.uniform(-0.1, 0.1)
        w = rng.uniform(0.18, 0.3)
        u, v = ring(t - w, 9.3, 1.2), ring(t + w, 9.3, 1.2)
        tip = ring(t + rng.uniform(-0.15, 0.15), rng.uniform(10, 13.5), rng.uniform(3, 8.5))
        n = (ring(t, 1, 0) - ring(t, 0, 0)).normalized()
        p.hull([u, v, tip, u - n * 0.9, v - n * 0.9, tip - n * 0.4, u.lerp(tip, 0.5) + n * 0.8, v.lerp(tip, 0.5) + n * 0.8], "iron")
    rod(p, c + a * 6, c - a * 5.5, 2.6, "iron", 8)
    p.lathe([(3.4, 0), (3.9, 1.6), (2.4, 3.4), (0, 3.8)], c - a * 5, "coralgold", 8, rot=turned(-a), smooth=False)
    for t, d, r_, m_ in ((0.4, 5, 6, "socket"), (2.4, 9, 7, "coralgold"), (3.9, 7, 5.6, "socket"), (5.2, 8, 7, "coralgold"), (1.5, 4, 6.4, "socket")):
        q = ring(t, r_, -6)
        e = ring(t, r_ + 3, d)
        p.pipe([q, ring(t, r_, 1), ring(t, r_ + 1.4, d * 0.6), Vector((e.x, e.y, max(0.6, e.z - 5)))], 0.75, m_, 5)
    # Elbow pin, rams and a pipe that has sprung loose.
    p.lathe([(3.6, -10.5), (3.6, 10.5)], el, "coralgold", 9, rot=(0, 90, 0), smooth=False)
    for s in (-1, 1):
        x = Vector((s, 0, 0))
        rod(p, k1 + b * 3 + x * 9.6 + Vector((0, 0, 3)), k1 + b * 13 + x * 10.4 + Vector((0, 0, 3)), 1.5, "irondark", 7)
        rod(p, k1 + b * 13 + x * 10.4 + Vector((0, 0, 3)), wr - b * 2 + x * 10.2 + Vector((0, 0, 3)), 0.9, "steel", 6)
        for q in (k1 + b * 3 + x * 9.4, wr - b * 3 + x * 10.0):
            p.box((2.6, 2.6, 4.4), q + Vector((0, 0, 2.6)), "irondark", bevel=0)
    p.pipe([(-5, -36, 14.6), (-7, -30, 18), (-5, -23, 21), (-1, -17, 19), (-3, -12, 15.6)], 0.8, "coralgold", 6)
    # A hatch hanging open on the forearm; the workings behind it are gone.
    q = (k1 + wr) / 2 + Vector((0, -2, 9.2))
    p.box((8, 9, 1.4), q - Vector((0, 0, 0.1)), "irondark", (math.degrees(math.asin(b.z)), 0, 0), bevel=0)
    p.box((6.4, 7.4, 1.4), q + Vector((0, 0, 0.12)), "socket", (math.degrees(math.asin(b.z)), 0, 0), bevel=0)
    p.box((8, 9, 0.7), q + Vector((-6.2, 0, 3.6)), "ironpaint", (0, 66, 0), bevel=0)
    studs(p, [q + Vector((x, y, 0.6)) for x in (-3.6, 3.6) for y in (-4, 4)], (0, 0, 1), 0.5, "iron")
    iron_hand(p, Matrix.Translation(wr + Vector((0, 1, 0.2))) @ Matrix.Rotation(math.radians(-8), 4, "Z") @ Matrix.Rotation(math.radians(5), 4, "X") @ Matrix.Diagonal((1.12, 1.0, 1.12, 1)), ((12, 34, 34), (10, 26, 30), (8, 38, 36), (16, 44, 40)), 44)
    # Half sunk, and green along the top.
    for x, y, z, r_ in ((1, -30, 15.6, 5.5), (-2, -22, 16, 4), (1, 4, 14.6, 4.6), (9, -34, 9, 3.6)):
        tuft(p, (x, y, z), r_, "moss", rng, 0.32)
    for x, y, r_ in ((-11, -26, 5), (12, -20, 6), (-10, 6, 5.5), (12, 14, 4.6), (13, -40, 5)):
        tuft(p, (x, y, 0.0), r_, "moss", rng, 0.4)
    for x, y, r_ in ((-12, -34, 3.6), (13, -8, 3.2), (-11, 14, 2.6)):
        bush(p, (x, y, 1.2), r_ * 0.9, rng)
    for x, y, r_ in ((-13, -16, 3.4), (14, 24, 2.6), (-12, 30, 2.2)):
        rock(p, (x, y, -0.4), r_, "stone" if "stone" in MATS else "seastone", rng, 0.7)
    p.hull([(x, y, z) for x, y in ((-7, -38), (7, -38), (-6, 14), (6, 14)) for z in (-4.8, -0.6)], "moss")
    settle([p], Matrix.Scale(0.9, 4))
    return [p]


def fuselage(p, rows, n=16, gaps=(), mats=("airframe", "airframedark"), thick=0.7):
    """A hollow body from (y, half width, half height, middle height). `gaps` are (row, first, last) panels that are gone."""
    def ring(y, w, h, z, k=0.0):
        return [Vector((math.sin(a) * (w - k), y, z + math.cos(a) * (h - k))) for a in (math.tau * i / n for i in range(n))]
    for j, (a, b) in enumerate(zip(rows, rows[1:])):
        a0, b0, a1, b1 = ring(*a), ring(*b), ring(*a, thick), ring(*b, thick)
        bm = bmesh.new()
        v = [[bm.verts.new(q) for q in r_] for r_ in (a0, b0, a1, b1)]
        gone = {i % n for r_, lo, hi in gaps if r_ == j for i in range(lo, hi + 1)}
        for i in range(n):
            if i in gone:
                continue
            k = (i + 1) % n
            bm.faces.new((v[0][i], v[0][k], v[1][k], v[1][i]))
            bm.faces.new((v[2][k], v[2][i], v[3][i], v[3][k]))
            if (i - 1) % n in gone:
                bm.faces.new((v[2][i], v[3][i], v[1][i], v[0][i]))
            if k in gone:
                bm.faces.new((v[3][k], v[2][k], v[0][k], v[1][k]))
        holes = lambda at_: {i % n for r_, lo, hi in gaps if r_ == at_ for i in range(lo, hi + 1)}
        for i in set(range(n)) - gone:  # A lip wherever the next panel along is missing.
            k = (i + 1) % n
            if j == 0 or i in holes(j - 1):
                bm.faces.new((v[0][k], v[0][i], v[2][i], v[2][k]))
            if j == len(rows) - 2 or i in holes(j + 1):
                bm.faces.new((v[1][i], v[1][k], v[3][k], v[3][i]))
        bm.normal_update()
        ob = p.add(bm, mats[(j // 2) % 2] if len(mats) > 1 else mats[0], 0, True)
        ob.data.set_sharp_from_angle(angle=math.radians(38))
        c = Vector((0, (a[0] + b[0]) / 2, (a[3] + b[3]) / 2))
        for f in ob.data.polygons:
            d = f.center - c
            far = math.hypot(d.x, d.z)
            wide = min(a[1] + b[1], a[2] + b[2]) / 2
            if abs(f.normal.y) > 0.8:
                continue
            out_ = f.normal.x * d.x + f.normal.z * d.z
            mean = ((d.x / ((a[1] + b[1]) / 2)) ** 2 + (d.z / ((a[2] + b[2]) / 2)) ** 2) ** 0.5
            if abs(out_) / max(far, 1e-3) > 0.5 and (out_ > 0) != (mean > 1 - thick * 0.5 / wide - 0.01):
                f.flip()
    return ring


def torn(p, ring, way, rng, mat, reach=(1.5, 6), skip=()):
    """Skin bent out in tongues round a break."""
    n = len(ring)
    c = sum(ring, Vector()) / n
    for i in range(n):
        if i in skip:
            continue
        a, b = ring[i], ring[(i + 1) % n]
        o = ((a + b) / 2 - c).normalized()
        far, bend, k = rng.uniform(*reach), rng.uniform(-0.8, 1.2), rng.uniform(0.0, 0.7)
        t0, t1 = [a.lerp(b, q) + Vector((0, way * far * m_, 0)) + o * bend for q, m_ in ((k, 1.0), (k + 0.3, rng.uniform(0.5, 1.0)))]
        p.hull([a, b, t0, t1, a - o * 0.6, b - o * 0.6, t0 - o * 0.3, t1 - o * 0.3], mat)


def aerofoil(p, rows, mat, smooth=True):
    """A wing from sections (x, front y, back y, z, thickness, twist of the trailing edge)."""
    made = []
    for x, y0, y1, z, t, drop in rows:
        c = y0 - y1
        made.append([Vector((x, y0, z)), Vector((x, y0 - c * 0.12, z + t * 0.55)), Vector((x, y0 - c * 0.42, z + t * 0.6)), Vector((x, y1, z - drop + 0.12)), Vector((x, y1, z - drop - 0.12)), Vector((x, y0 - c * 0.42, z - t * 0.4)), Vector((x, y0 - c * 0.1, z - t * 0.4))])
    return p.loft(made, mat, smooth=smooth)


def find_nose():
    """The front of a freighter that came down in the trees: you can walk up the hold to the cockpit door."""
    p, rng = Made("PlaneNose"), random.Random(47)
    mid = 6.2
    rows = [(-7, 8.8, 8.8, mid), (0, 8.8, 8.8, mid), (8, 8.8, 8.8, mid), (17, 8.8, 8.8, mid), (26, 8.8, 8.8, mid), (34, 8.6, 8.6, mid - 0.1), (41, 7.9, 8.0, mid - 0.5), (47, 6.4, 6.4, mid - 1.4), (51.5, 4.3, 4.2, mid - 2.2), (54, 2.0, 2.0, mid - 2.6)]
    # Pieces of skin are missing on top and on the left, so that light falls into the hold.
    ring = fuselage(p, rows, 16, ((0, 14, 15), (0, 0, 0), (1, 14, 14), (3, 2, 3), (4, 11, 12)))
    end = ring(*rows[0])
    torn(p, end, -1, rng, "airframedark", (0.8, 4.4), (14, 15, 0))
    p.lathe([(2.05, 0), (1.5, 1.2), (0, 1.8)], (0, 53.9, mid - 2.6), "irondark", 10, rot=(-90, 0, 0))
    # Frames and stringers show in the hold, and the deck runs through.
    for y in (-6, 0.6, 7.6, 25.6):
        p.pipe([(math.sin(a) * 7.9, y, mid + math.cos(a) * 7.9) for a in (math.radians(-126 + 252 * k / 8) for k in range(9))], 0.45, "airframedark", 4)
    p.box((14.4, 41, 0.6), (0, 13.6, 1.3), "plankOld", bevel=0)
    for x in (-3.5, 3.5):
        p.box((0.6, 40.6, 0.3), (x, 13.6, 1.7), "irondark", bevel=0)
    p.box((14.2, 0.6, 12.6), (0, 34.2, 7.4), "airframedark", bevel=0)
    p.box((4.2, 0.5, 7.4), (0, 33.8, 5.3), "socket", bevel=0)
    p.box((3.9, 0.4, 7.1), (3.6, 32.4, 5.2), "ironpaint", (0, 0, 52), bevel=0)
    for x, y, a, h, t in ((-4.2, 22, 4.6, 4.4, 8), (-3.8, 21, 3.2, 3.0, -14), (4.4, 12, 4.8, 3.6, 12)):
        z = 1.6 if h != 3.0 else 6.0
        p.box((a, a, h), (x, y, z + h / 2), "plankOld", (0, 0, t), bevel=0)
        for s in (-1, 1):
            p.box((a + 0.3, a + 0.3, 0.5), (x, y, z + h / 2 + s * h * 0.34), "plankDark", (0, 0, t), bevel=0)
    # Cockpit windows: a band of eight dark panes in a raised frame.
    def on(y, a, lift=0.0):
        w, h, z = lerp_line([r_ for r_ in rows], y)
        return Vector((math.sin(a) * (w + lift), y, z + math.cos(a) * (h + lift)))
    for k in range(8):
        a0, a1 = math.radians(-76 + 19 * k + 1.6), math.radians(-76 + 19 * k + 17.4)
        lo, hi = 45.6 - 0.35 * abs(k - 3.5), 41.8 - 0.35 * abs(k - 3.5)
        p.hull([on(y, a, l) for y in (lo, hi) for a in (a0, a1) for l in (-0.5, 0.35)], "iron" if k == 6 else "socket" if k in (2,) else "glass")
    for y in (40.9,):
        p.pipe([on(y - 0.35 * abs(k - 4), math.radians(-77 + 19.2 * k), 0.2) for k in range(9)], 0.32, "airframedark", 3)
    # A cheat line in faded orange, and round windows under it.
    for s in (-1, 1):
        for y0, y1 in ((-6, 0), (0, 8), (8, 17), (17, 26), (26, 34), (34, 40.6)):
            if (s, y0) in ((1, 17), (-1, 26)):
                continue
            a0, a1 = math.radians(66 * s), math.radians(78 * s)
            q = [on(y, a, 0.12) for y, a in ((y0, a0), (y1, a0), (y1, a1), (y0, a1))]
            pane(p, q, "ironpaint" if (y0 + s) % 3 == 0 else "yellow", (s, 0, 0.3))
        for y in (4, 12, 30):
            if (s, y) == (-1, 30):
                continue
            q = on(y, math.radians(88 * s), -0.1)
            p.lathe([(1.35, -0.3), (1.3, 0.5), (0.9, 0.2), (0, 0.2)], q, "airframedark", 7, rot=(0, 90 * s, 0), caps=False)
    # -- the wing, laid over the top in one piece; the right half has cracked and sags to the ground
    z = mid + 8.9
    p.hull([(x, y, zz) for x, y, zz in ((-7, 26, z - 1.6), (7, 26, z - 1.6), (-7, 4, z - 2.2), (7, 4, z - 2.2), (-5.4, 23.4, z + 1.4), (5.4, 23.4, z + 1.4), (-5.4, 7, z + 0.6), (5.4, 7, z + 0.6))], "airframedark")
    aerofoil(p, [(-65, 17.0, 11.0, z + 1.6, 0.9, 0.1), (-63.6, 18.4, 9.6, z + 1.6, 1.4, 0.2), (-44, 20.6, 7.4, z + 1.1, 2.4, 0.3), (-24, 22.6, 5.6, z + 0.6, 3.0, 0.5), (0, 24, 4, z + 0.3, 3.4, 0.7), (24, 22.6, 5.6, z + 0.2, 3.0, 0.5), (38.4, 21.2, 7.0, z - 0.6, 2.6, 0.4)], "airframe")
    aerofoil(p, [(39.4, 21.8, 7.6, z - 2.6, 2.5, 0.4), (50, 21.4, 9.6, z - 8.8, 2.0, 0.3), (63.4, 20.6, 12.0, z - 15.6, 1.2, 0.2), (65, 19.0, 13.6, z - 16.2, 0.7, 0.1)], "airframe")
    for k in range(5):  # The crack.
        y = 9 + k * 2.7
        p.hull([(38, y - 1.1, z - 0.2), (38, y + 1.1, z - 0.2), (38, y, z - 1.4), (41.4 + 0.8 * (k % 2), y + rng.uniform(-1, 1), z - 1.6 - k % 3)], "airframedark")
    for x0, x1, dz0, dz1, drop in ((-62, -45, 1.45, 1.0, 0.2), (-43, -26, 0.95, 0.55, 0.4)):  # Ailerons hanging.
        p.hull([(x, y, z + dz) for x, y, dz in ((x0, 9.3, dz0), (x1, 7.6, dz1), (x0, 9.3, dz0 - 0.6), (x1, 7.6, dz1 - 0.7), (x0, 6.4, dz0 - 2.0), (x1, 4.2, dz1 - 2.4))], "ironpaint")
    # Four engines. One screw is bent, one has gone, one cowl lies open.
    for i, (x, dz, turn_) in enumerate(((-42, 1.0, 12), (-22, 0.6, 40), (22, 0.2, 70), (48, -9.2, 0))):
        roll = 0 if i < 3 else 26
        mark = len(p.parts)
        p.lathe([(2.0, -9), (3.2, -5.5), (3.9, 0), (4.0, 4.0), (3.4, 5.6), (2.7, 3.0), (0, 3.0)], (0, 0, 0), "airframe" if i != 1 else "iron", 9, rot=(-90, 0, 0))
        p.lathe([(3.6, 0.6), (4.45, 1.9), (3.6, 3.2)], (0, 0, 0), "yellow", 10, rot=(-90, 0, 0), caps=False)
        for k in range(3):  # Cylinders behind the screw.
            a = math.tau * k / 3
            p.box((1.3, 0.7, 1.6), (1.75 * math.cos(a), 3.4, 1.75 * math.sin(a)), "irondark", (0, 90 - math.degrees(a), 0), bevel=0)
        for s in (-1,):
            rod(p, (s * 2.6, -4, -2.6), (s * 2.9, -8, -3.0), 0.6, "irondark", 4)
        if i != 2:
            p.lathe([(1.2, 3), (1.3, 6.6), (0, 8.4)], (0, 0, 0), "irondark", 7, rot=(-90, 0, 0), caps=False)
            for k in range(3):
                a = math.radians(turn_ + 120 * k)
                way = Vector((math.cos(a), 0, math.sin(a)))
                side = Vector((-way.z, 0, way.x))
                bent = Vector((0, -3.6, 0)) if i == 1 and k != 1 else Vector((0, -5, 0)) if i == 3 and k == 2 else Vector()
                if i == 3 and k == 1:
                    continue
                c = Vector((0, 6.3, 0))
                p.loft([[c + way * d + bent * f + side * w * s_ + Vector((0, o, 0)) for s_, o in ((-1, 0.2), (0, 0.36), (1, 0), (0, -0.3))] for d, w, f in ((0.8, 0.5, 0), (3.6, 1.0, 0), (6.6, 1.0, 0.35), (8.2, 0.5, 1))], "irondark")
        since(p, mark, Matrix.Translation((x, 23.4 if i < 3 else 24.0, z + dz - 1.0)) @ Matrix.Rotation(math.radians(roll), 4, "Y"))
    p.lathe([(3.9, 0), (4.25, 0), (4.25, 1.6), (3.9, 1.6), (3.9, 0)], (27, 37, 0.8), "iron", 10, rot=(74, 10, 0), caps=False)
    # The screw that came off stands in the earth.
    c = Vector((30, 40, 5.2))
    p.lathe([(1.3, -1.2), (1.3, 1.2), (0, 2.4)], c, "irondark", 8, rot=(-78, 0, 20))
    for k in range(3):
        a = math.radians(-90 + 120 * k)
        way = Vector((math.cos(a) * 0.94, math.cos(a) * 0.34, math.sin(a)))
        side = Vector((-math.sin(a) * 0.94, -math.sin(a) * 0.34, math.cos(a)))
        n = way.cross(side)
        p.loft([[c + way * d + side * w * s_ + n * o for s_, o in ((-1, 0.2), (0, 0.35), (1, 0), (0, -0.3))] for d, w in ((0.8, 0.5), (4, 1.05), (8, 0.6))], "irondark")
    # Earth ploughed up at the nose, moss on the wing, and a sapling through the roof.
    p.hull([(-12, 46, -4.2), (12, 46, -4.2), (-8, 58, -4.2), (8, 58, -4.2), (-9, 50, 1.4), (9, 51, 1.0), (-3, 56.6, 2.6), (5, 57, 1.8), (-13, 44, -0.4), (13, 45, -0.4), (0, 61, -0.6)], "moss")
    p.hull([(x, y, zz) for x in (-5, 5) for y in (-5, 44) for zz in (-4.4, -1.8)], "moss")
    for x, y, zz, r_ in ((-30, 16, z + 2.4, 5), (-12, 14, z + 2.6, 4.4), (14, 12, z + 2.2, 5.2), (4, 32, mid + 8.4, 4)):
        tuft(p, (x, y, zz), r_, "moss", rng, 0.25)
    p.pipe([(-3, 3, 1.4), (-3.6, 2, 9), (-3, 0, 18), (-1.6, 1, 25)], 0.6, "plankOld", 5, 0.5)
    for q, r_ in (((-1.6, 1, 26), 4.8), ((-4.6, -1.0, 21.5), 3.4), ((1.4, 2.6, 22.6), 3.2)):
        bush(p, q, r_ * 0.8, rng, 2)
    for x, y, r_ in ((-13, 30, 4.4), (60, 14, 4.2), (-11, -4, 3.6)):
        bush(p, (x, y, 0.8), r_ * 0.85, rng)
    return [p]


def find_tail():
    """The other half. The ramp is down, as if somebody might still walk out."""
    p, rng = Made("PlaneTail"), random.Random(48)
    mid = 7.0
    rows = [(27, 8.8, 8.8, mid), (20, 8.8, 8.8, mid), (11, 8.8, 8.8, mid), (2, 8.6, 8.4, mid + 0.4), (-7, 7.8, 7.0, mid + 1.8), (-16, 6.2, 5.3, mid + 3.5), (-24, 4.0, 3.6, mid + 5.0), (-29, 1.8, 1.9, mid + 6.2)]
    ring = fuselage(p, rows, 16, ((0, 2, 3), (1, 3, 3), (0, 11, 11), (3, 7, 8), (4, 7, 8), (2, 13, 13)))
    torn(p, ring(*rows[0]), 1, rng, "airframedark", (0.8, 4.6), (2, 3, 11))
    p.lathe([(1.85, 0), (1.3, 1.4), (0, 2.0)], (0, -28.9, mid + 6.2), "irondark", 12, rot=(90, 0, 0))
    for y in (26, 19.6, 11.4, 3):
        p.pipe([(math.sin(a) * 7.9, y, mid + 0.1 + math.cos(a) * 7.8) for a in (math.radians(-126 + 252 * k / 8) for k in range(9))], 0.45, "airframedark", 4)
    p.box((14.2, 27, 0.6), (0, 13.4, 2.1), "plankOld", bevel=0)
    for x in (-3.5, 3.5):
        p.box((0.6, 26.6, 0.3), (x, 13.4, 2.5), "irondark", bevel=0)
    # The ramp, on two struts.
    m = Matrix.Translation((0, 0.4, 2.2)) @ Matrix.Rotation(math.radians(13.5), 4, "X")
    mark = len(p.parts)
    p.box((7.4, 16, 0.7), (0, -8, -0.2), "airframedark", bevel=0)
    for k in range(6):
        p.box((6.6, 0.5, 0.35), (0, -2.4 - 2.5 * k, 0.25), "iron", bevel=0)
    for s in (-1, 1):
        p.box((0.6, 16, 1.4), (s * 3.9, -8, 0.2), "yellow", bevel=0)
    since(p, mark, m)
    for s in (-1, 1):
        rod(p, (s * 4.2, -7, 0.9), (s * 5.6, -3.6, 5.4), 0.4, "steel", 6)
    # The fin: tall, with a fillet running forward along the spine, and a rudder jammed over.
    z = mid + 7.0
    fin_ = [(-4, z - 1), (-9, z + 4.5), (-14.5, z + 9), (-21.5, z + 26.5), (-24, z + 28.5), (-28.4, z + 28.0), (-26.4, z + 4), (-25.6, z - 1.8)]
    rows_ = []
    for k in (-1, 1):
        rows_.append([(k * 0.35 if j in (0, 1, 2, 3, 4) else k * 0.8, y, zz) for j, (y, zz) in enumerate(fin_)])
    p.hull([q for r_ in rows_ for q in r_] + [(k * 1.3, y, zz) for k in (-1, 1) for y, zz in ((-17, z + 2), (-24, z + 2), (-24.5, z + 18), (-21.5, z + 14))], "airframe")
    p.hull([(x, y, zz) for x, y, zz in ((0.8, -26.4, z + 3.6), (-0.8, -26.4, z + 3.6), (0.7, -28.5, z + 27.6), (-0.7, -28.5, z + 27.6), (3.4, -33.5, z + 3.8), (3.0, -33.8, z + 4.6), (2.6, -33.4, z + 25.4), (2.3, -33.0, z + 26))], "ironpaint")
    for y0, y1, z0, z1 in ((-20.7, -28.4, 21.5, 24.6), (-19.4, -28.2, 17.4, 19.2)):
        for s in (-1, 1):
            k = 0.88 if z1 > 22 else 1.0
            p.hull([(s * x * k, y, z + zz) for x, y, zz in ((0.98, y0 - 1.2, z0), (1.3, y1 + 0.9, z0), (1.24, y1 + 0.7, z1), (0.92, y0 - 2.4, z1), (0, y0 - 1.2, z0), (0, y1 + 0.9, z0), (0, y1 + 0.7, z1), (0, y0 - 2.4, z1))], "yellow")
    # The tailplane: the left half is whole, the right one folded up by a tree.
    zt = mid + 6.6
    aerofoil(p, [(-24.5, -21.4, -26.4, zt + 1.2, 0.6, 0.1), (-23.4, -20.2, -27.4, zt + 1.2, 1.0, 0.1), (-12, -16.8, -28.0, zt + 0.9, 1.6, 0.2), (0, -14, -28.6, zt + 0.6, 2.0, 0.3), (11, -16.6, -28.0, zt + 0.9, 1.6, 0.2)], "airframe")
    aerofoil(p, [(11.4, -17.2, -28.2, zt + 1.6, 1.5, 0.2), (17.6, -19.0, -27.6, zt + 8.0, 1.0, 0.1), (21, -21.0, -26.4, zt + 13.6, 0.5, 0.1)], "airframedark")
    p.hull([(-22.5, -27.3, zt + 1.4), (-3, -28.4, zt + 0.7), (-22.5, -27.3, zt + 0.9), (-3, -28.4, zt), (-22.3, -30.0, zt - 0.6), (-3.4, -31.4, zt - 1.6)], "ironpaint")
    # The orange line goes on, and the windows.
    def on(y, a, lift=0.0):
        w, h, zz = lerp_line([r_ for r_ in rows[::-1]], y)
        return Vector((math.sin(a) * (w + lift), y, zz + math.cos(a) * (h + lift)))
    for s in (-1, 1):
        for y0, y1 in ((20, 26), (11, 20), (2, 11), (-7, 2), (-16, -7), (-24, -16)):
            if (s, y0) in ((1, 20), (1, 11), (-1, 2)):
                continue
            q = [on(y, math.radians(a * s), 0.12) for y, a in ((y0, 66), (y1, 66), (y1, 78), (y0, 78))]
            pane(p, q, "ironpaint" if (y0 + s) % 3 == 0 else "yellow", (s, 0, 0.3))
        for y in (22, 14.5, 6.5):
            if s > 0 and y > 7:
                continue
            p.lathe([(1.35, -0.3), (1.3, 0.5), (0.9, 0.2), (0, 0.2)], on(y, math.radians(88 * s), -0.1), "airframedark", 7, rot=(0, 90 * s, 0), caps=False)
    # A door on the left, off one hinge.
    a0 = [on(y, math.radians(-a), 0.14) for y, a in ((8.6, 74), (4.8, 74), (4.8, 118), (8.6, 118))]
    p.hull([v + Vector((o, 0, 0)) for v in a0 for o in (-0.1, 0.6)], "socket")
    p.box((0.5, 4.0, 7.4), (-11.6, 9.4, 4.6), "airframedark", (8, 14, -34), bevel=0)
    # Freight that slid out of the break.
    for x, y, h, t, l in ((5, 34, 4.2, 20, 14), (-3.4, 36.4, 3.4, -30, -8), (-4, 22, 3.8, 9, 0), (4.4, 15, 4.4, -6, 0)):
        zc = (2.4 if y < 26 else -0.5) + h / 2
        p.box((h, h, h), (x, y, zc), "plankOld", (0, l, t), bevel=0)
        for s in (-1, 1):
            p.box((h + 0.3, h + 0.3, 0.5), Vector((x, y, zc)) + Euler((0, math.radians(l), math.radians(t))).to_matrix() @ Vector((0, 0, s * h * 0.34)), "plankDark", (0, l, t), bevel=0)
    p.lathe([(1.8, 0), (1.95, 0.2), (1.8, 1.8), (1.95, 2.0), (1.8, 3.6), (0, 3.6)], (9, 31, 1.4), "iron", 10, rot=(90, 0, 40))
    for q, e in (((-6.4, 26, 10), (-7.4, 33, 1)), ((5.6, 26, 12.4), (4, 31, 6)), ((-2, 26, 15), (-3, 30, 9))):  # Cables from the break.
        p.pipe([q, Vector(q).lerp(Vector(e), 0.5) + Vector((0, 1, 1.2)), e], 0.28, "socket", 4)
    p.hull([(x, y, zz) for x in (-5, 5) for y in (-2, 26) for zz in (-4.4, -0.9)], "moss")
    for x, y, zz, r_ in ((2, 14, mid + 8.6, 5), (-3, 3, mid + 8.4, 4), (-14, -22, zt + 1.8, 4)):
        tuft(p, (x, y, zz), r_, "moss", rng, 0.25)
    for x, y, r_ in ((-11, 20, 4.6), (12, 8, 5), (10, -6, 3.4), (-9, -10, 4), (3, 40, 2.6)):
        bush(p, (x, y, 0.8), r_ * 0.85, rng)
    for x, y, r_ in ((12, 22, 3), (-12, 32, 2.4), (7, -18, 2.4)):
        rock(p, (x, y, -0.4), r_, "stone" if "stone" in MATS else "seastone", rng, 0.7)
    return [p]


MAKERS["finds"] = (find_ring, find_heart, find_shard, find_pod, find_bones, find_colossus_head, find_colossus_hand, find_gate, find_guardian, find_guardian_arm, find_nose, find_tail)
DENSITY.update({"WreckRing": 0.075, "WreckHeart": 0.2, "WreckShard": 0.42, "WreckPod": 1.0, "WhaleBones": 0.13, "ColossusHead": 0.22, "ColossusHand": 0.34, "SunkenGate": 0.14, "OldGuardian": 0.12, "GuardianArm": 0.24, "PlaneNose": 0.17, "PlaneTail": 0.22})
_before_the_finds = moon_places


def moon_places(places):
    _before_the_finds(places)
    places.update({"WreckRing": (-260, -60, 0, 1, 0), "WreckHeart": (-330, 90, 0, 1, 0), "WreckShard": (-250, 100, 0, 1, 0), "WreckPod": (-210, 120, 0, 1, 0),
                   "WhaleBones": (0, -60, 0, 1, 25), "ColossusHead": (90, 40, 0, 1, 0), "ColossusHand": (150, 90, 0, 1, 0), "SunkenGate": (110, -90, 0, 1, 0),
                   "OldGuardian": (290, -60, 0, 1, 0), "GuardianArm": (230, 90, 0, 1, 40), "PlaneNose": (420, 20, 0, 1, 0), "PlaneTail": (420, -70, 0, 1, 12)})
