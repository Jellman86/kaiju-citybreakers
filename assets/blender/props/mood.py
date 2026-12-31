"""What makes the special places feel lived in: who slept in the ship, who camped by the plane, and
what still burns under the sea.

Read in by props.py after relics.py, whose tools and bronze it uses. Every piece stands on its foot and
looks along +Y. Nobody here is hurt. The travellers are asleep, and the suits are empty."""
MATS.update({
    "moodskin": ("b7a4d6", "e6dcf7", 0.6, 0.12, 0.5, "cloth"),      # The travellers: pale heather.
    "moodlid": ("9a83c0", "c9b8e6", 0.6, 0.12, 0.5, "cloth"),
    "moodfrill": ("e58aa0", "ffd0d6", 0.6, 0.2, 0.4, "cloth"),      # Their feathery ears, their cheeks and their best blankets.
    "moodhem": ("efe3c8", "ffffff", 0.9, 0.2, 0.6, "cloth"),
    "moodquilt": ("b5832f", "ecd08a", 0.9, 0.35, 0.75, "cloth"),
    "moodglass": ("8fb7c9", "e8fbff", 0.12, 0.7, 0.2, "paint"),
    "moodsuit": ("d9d0bd", "a08c74", 0.75, 0.5, 0.85, "cloth"),
    "moodband": ("c4622c", "f0b080", 0.6, 0.6, 0.6, "paint"),
    "moodegg": ("6f5a86", "b7a0cc", 0.55, 0.4, 0.7, "hide"),
    "moodeggin": ("c9a7c0", "f2dcea", 0.7, 0.2, 0.6, "cloth"),
    "mooddirt": ("5b4636", "8a6c50", 0.95, 0.5, 0.85, "cut"),
    "moodlog": ("6b4a32", "a5794f", 0.9, 0.6, 0.8, "cut"),
    "moodcut": ("d3a86f", "f1d6a6", 0.85, 0.3, 0.6, "cloth"),
    "moodsilk": ("ece3cf", "ffffff", 0.9, 0.15, 0.6, "cloth"),
    "moodsilkred": ("d2552f", "f2a37c", 0.9, 0.2, 0.6, "cloth"),
    "moodrope": ("b79a68", "e0c894", 0.95, 0.3, 0.6, "cloth"),
    "moodseat": ("4d6a72", "94aeb2", 0.85, 0.5, 0.75, "cloth"),
    "moodcap": ("8c4a86", "d694c4", 0.55, 0.3, 0.6, "cloth"),
    "moodcapB": ("3f6fa0", "9cc6e2", 0.55, 0.3, 0.6, "cloth"),
    "moodstem": ("ddd2bd", "fff8e8", 0.8, 0.25, 0.7, "cloth"),
    "moodocto": ("e2683c", "ffb78a", 0.5, 0.2, 0.5, "cloth"),
    "moodsand": ("c9b98f", "eadfbd", 0.95, 0.3, 0.7, "cloth"),
    "moodcanvas": ("8f7c58", "c8b48a", 0.95, 0.5, 0.85, "cloth"),
})
# ---- end of materials


def band(p, at, way, r, thick, mat, sides=10, squash=None):
    """A ring that is closed all round: a cuff, a hoop, a halo."""
    ob = p.lathe([(r - thick, 0), (r, -thick), (r + thick, 0), (r, thick), (r - thick, 0)], (0, 0, 0), mat, sides, rot=turned(way), caps=False)
    ob.data.transform(Matrix.Translation(at) @ (Matrix.Diagonal((*squash, 1)) if squash else Matrix()))
    return ob


def sheet_of(p, rows, mat, way, smooth=True):
    """A cloth or plate with nothing behind it, seen from `way`."""
    bm = bmesh.new()
    made = [[bm.verts.new(q) for q in row] for row in rows]
    for a, b in zip(made, made[1:]):
        for i in range(len(a) - 1):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    ob = p.add(bm, mat, 0, smooth)
    if smooth:
        ob.data.set_sharp_from_angle(angle=math.radians(50))
    return facing(ob, way) if way is not None else ob


def tongue(g, at, high, r, lean=(0, 0), sides=5, turn=0.0):
    """One lick of flame."""
    at, rings = Vector(at), []
    for t, w in ((0, 0.6), (0.1, 0.9), (0.26, 1.0), (0.45, 0.8), (0.64, 0.5), (0.83, 0.24), (1.0, 0.02)):
        c = at + Vector((lean[0] * t * t + 0.4 * r * math.sin(t * 6 + turn) * t ** 0.5, lean[1] * t * t + 0.4 * r * math.cos(t * 5 + turn) * t ** 0.5, high * t))
        rings.append([c + Vector((math.cos(turn + math.tau * k / sides), math.sin(turn + math.tau * k / sides), 0)) * r * w for k in range(sides)])
    return g.loft(rings, "white", smooth=False)


# -- the ship and the nest ------------------------------------------------------------
POD = [(0.6, 1.7), (2.2, 2.7), (2.8, 3.0), (4.5, 3.7), (7.0, 4.25), (10.0, 4.4), (12.5, 3.95), (14.2, 3.0), (15.2, 2.1), (16.2, 1.1), (16.9, 0.02)]
POD_GAP = [(0.6, 0), (2.2, 0), (2.8, 26), (4.5, 52), (7.0, 63), (10.0, 65), (12.5, 60), (14.2, 42), (15.2, 0), (17, 0)]


def pod_at(deg, z, grow=0.0):
    r = max(0.05, lerp_line(POD, z)[0] + grow)
    a = math.radians(deg)
    return Vector((r * math.cos(a), 0.88 * r * math.sin(a), z))


def pod_shell(p, g):
    """The bed itself: a seed-case of dark plates with a soft lining, open in front."""
    m = 12
    zs = [z for z, _ in POD]
    for grow, mat in ((0.0, "alienhull"), (-0.4, "alienflesh")):
        bm = bmesh.new()
        rows = []
        for z in zs:
            w = lerp_line(POD_GAP, z)[0]
            rows.append([bm.verts.new(pod_at(90 + w + (360 - 2 * w) * j / m, z, grow)) for j in range(m + 1)])
        for a, b in zip(rows, rows[1:]):
            for j in range(m):
                bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.03)
        ob = outward(p.add(bm, mat, 0, True), (0, 0, 8), 2)
        if grow:
            ob.data.flip_normals()
    # The lip, of bone.
    side = [z for z in zs if 2.2 <= z <= 15.2]
    loop = [pod_at(90 + lerp_line(POD_GAP, z)[0], z, -0.16) for z in side] + [pod_at(90 - lerp_line(POD_GAP, z)[0], z, -0.16) for z in side[-2:0:-1]]
    p.pipe(loop + loop[:1], 0.36, "alienbone", 5)
    # Plates, each tucked under the one above.
    for i, z in enumerate((4.0, 6.7, 9.6, 12.6)):
        w = lerp_line(POD_GAP, z)[0] + 14
        for j in range(5):
            mid = 90 + w + (360 - 2 * w) * (j + 0.5) / 5
            h = (360 - 2 * w) / 10 * 0.97
            p.hull([pod_at(mid + d, z + dz, o) for d, dz, o in ((-h * 0.8, 1.5, 0.0), (h * 0.8, 1.5, 0.0), (-h, 0.1, 0.34), (h, 0.1, 0.34), (0, 0.2, 0.5), (0, -1.7, 0.42), (-h * 0.6, -0.9, 0.3), (h * 0.6, -0.9, 0.3), (0, 1.5, -0.3), (0, -1.2, -0.3))], "alienhull")
    # Quilting down the back of the bed, and light behind the quilting.
    for d in (-52, -26, 0, 26, 52):
        p.pipe([pod_at(270 + d, z, -0.62) for z in (2.9, 5.2, 8.2, 11.2, 13.6)], 0.62, "alienflesh", 5, 0.8)
    for d in (-39, 39, -78, 78):
        g.pipe([pod_at(270 + d, z, -0.46) for z in (3.6, 5.6, 8.4, 11.2, 13.2)], 0.2, "white", 4)
    g.pipe([pod_at(a, 14.1, -0.6) for a in (215, 250, 290, 325)], 0.18, "white", 4)
    # Horns over the brow, blunt ones.
    for s in (-1, 1):
        p.pipe([pod_at(90 + s * 34, 14.7, 0), pod_at(90 + s * 40, 15.6, 0.7), pod_at(90 + s * 34, 16.8, 1.1)], 0.3, "alienbone", 5, 0.45)


def pod_feet(p, rng):
    """Roots that hold it to the ground. They do not lean, though the bed does."""
    for k in range(6):
        a = math.radians(60 * k + 30 + rng.uniform(-8, 8))
        u = Vector((math.cos(a), math.sin(a), 0))
        s = Vector((-u.y, u.x, 0)) * rng.uniform(-0.5, 0.5)
        o = Vector((0, -0.5, 0))
        limb(p, [o + u * 2.0 + Vector((0, 0, 3.4)), o + u * 3.3 + s * 0.4 + Vector((0, 0, 2.3)), o + u * 4.1 + s + Vector((0, 0, 0.9)), o + u * 4.7 + s * 1.6 + Vector((0, 0, -0.2))], [0.6, 0.62, 0.46, 0.3], "alienbone", 5)
    p.lathe([(2.6, -0.3), (2.9, 0.5), (2.2, 1.6)], (0, -0.3, 0), "alienhull", 10)


LEAN = Matrix.Rotation(math.radians(8), 4, "X")


def sleeper(p, g):
    """A traveller, tucked in. It has a big smooth head, feathery ears, four thin arms and no worries."""
    c = Vector((0, 0.15, 11.35))
    nod = Matrix.Rotation(math.radians(9), 4, "Y") @ Matrix.Rotation(math.radians(-7), 4, "X")
    def skull(v, lift=0.0):
        v = Vector(v).normalized()
        k = 1 - 0.3 * max(0, -v.z) ** 1.5
        q = Vector((2.45 * v.x * k, 1.85 * v.y * (1 - 0.12 * max(0, -v.z)) - 0.45 * max(0, v.z) ** 2, 1.95 * v.z))
        return c + nod @ (q + v * lift)
    def look(a, e, lift=0.0):
        a, e = math.radians(a), math.radians(e)
        return skull((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)), lift)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=9, radius=1)
    for v in bm.verts:
        v.co = skull(v.co)
    p.add(bm, "moodskin", 0, True)
    # The body, and a light in the chest that goes slowly up and down.
    limb(p, [(0, -0.7, 5.6), (0, -0.5, 7.4), (0, -0.4, 8.7), (0, -0.3, 9.9)], [(1.5, 1.2), (1.6, 1.2), (1.4, 1.05), (0.62, 0.6)], "moodskin", 9, up=(0, 1, 0))
    g.lathe([(0.5, 0), (0.42, 0.2), (0, 0.32)], (0, 0.52, 8.62), "white", 9, rot=turned((0, 1, 0.25)), caps=False)
    band(p, (0, 0.55, 8.62), (0, 1, 0.25), 0.55, 0.13, "moodlid", 9)
    for s in (-1, 1):
        # Closed eyes: a soft lid and a line that curves like a smile.
        rim = [look(s * 33 + 19 * math.cos(t), -3 + 15 * math.sin(t), -0.04) for t in (math.tau * i / 9 for i in range(9))]
        dome = [look(s * 33 + 11 * math.cos(t), -4 + 9 * math.sin(t), 0.17) for t in (math.tau * i / 6 for i in range(6))]
        p.hull(rim + dome, "moodlid")
        p.pipe([look(s * 33 + 18 * t, -5 - 8 * (1 - t * t), 0.2) for t in (-1, -0.5, 0, 0.5, 1)], 0.12, "ink", 4)
        p.lathe([(0.34, -0.03), (0.24, 0.05), (0, 0.06)], look(s * 45, -27, 0.0), "moodfrill", 7, rot=turned(look(s * 45, -27, 1) - look(s * 45, -27)), caps=False)
        for a, e, r in ((24, 38, 0.17), (12, 47, 0.12), (40, 30, 0.12)):
            p.lathe([(r, 0.0), (0, 0.04)], look(s * a, e, 0.0), "moodlid", 5, rot=turned(look(s * a, e, 1) - look(s * a, e)), caps=False)
        # Three feathery ears a side, laid back.
        for e, long, dz in ((30, 1.25, 0.75), (6, 1.4, 0.15), (-16, 1.1, -0.45)):
            b = look(s * 98, e, -0.15)
            limb(p, [b, b + Vector((s * 0.6 * long, 0.1, dz * 0.4)), b + Vector((s * 0.92 * long, 0.3, dz + 0.2)), b + Vector((s * 0.88 * long, 0.55, dz * 1.6 + 0.2))], [(0.2, 0.3), (0.16, 0.34), (0.12, 0.26), (0.04, 0.06)], "moodfrill", 5, up=(0, 0.2, 1))
        p.pipe([look(s * 16, 66, -0.1), look(s * 20, 60, 0.8), look(s * 34, 44, 1.15), look(s * 44, 30, 0.75)], 0.1, "moodlid", 4, 0.8)
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.24)
        bm.transform(Matrix.Translation(look(s * 46, 27, 0.72)))
        p.add(bm, "moodfrill", 0, True)
        # Two pairs of arms, folded one over the other.
        for line, r in (([(s * 1.25, -0.2, 9.0), (s * 2.35, 0.5, 7.9), (s * 1.3, 1.45, 7.55 + s * 0.16), (-s * 0.55, 1.75 + s * 0.14, 7.7 + s * 0.16)], 0.3), ([(s * 1.4, 0.0, 7.9), (s * 2.5, 1.2, 6.7), (s * 1.6, 2.25, 6.25), (s * 0.55, 2.55, 6.3)], 0.27)):
            limb(p, line, [r, r * 0.95, r * 0.8, r * 0.75], "moodskin", 6)
            a, b = Vector(line[-2]), Vector(line[-1])
            d = (b - a).normalized()
            for k in (-1, 0, 1):
                p.pipe([b - d * 0.1, b + d * 0.4 + Vector((0, 0.12, 0.2 * k)), b + d * 0.8 + Vector((0, -0.02, 0.26 * k - 0.1))], 0.12, "moodskin", 4, 0.7)
    p.pipe([look(12 * t, -31 - 5 * (1 - t * t), 0.02) for t in (-1, -0.4, 0.4, 1)], 0.1, "ink", 4)
    # The blanket. Somebody embroidered the hem.
    rows = []
    for z, w, d, y in ((7.0, 2.35, 1.6, 0.05), (6.0, 2.75, 2.05, 0.1), (4.6, 2.8, 2.15, 0.2), (3.4, 2.35, 2.0, 0.3), (2.6, 1.5, 1.6, 0.35)):
        rows.append([(w * math.cos(t) * k, y + d * math.sin(t) * k, z + 0.16 * math.cos(2 * t)) for t, k in ((math.tau * i / 16, 1.0 if i % 2 else 0.93) for i in range(16))])
    p.loft(rows, "moodquilt", smooth=True)
    p.pipe([(x * 1.03, y * 1.03, z + 0.05) for x, y, z in (rows[0][i % 16] for i in range(17))], 0.2, "moodhem", 4)
    # The end of a tail has got out.
    limb(p, [(0.9, 1.9, 3.5), (1.5, 2.9, 2.9), (2.1, 3.5, 2.0), (2.9, 3.6, 1.5), (3.6, 3.4, 1.8)], [0.46, 0.42, 0.34, 0.25, 0.12], "moodskin", 6)
    for a in (-0.5, 0.5):
        p.hull([(3.45, 3.42, 1.72), (3.9, 3.42 + a, 2.0), (4.35, 3.4 + a * 1.5, 2.6), (3.75, 3.38 + a * 0.2, 2.2), (3.8, 3.32, 1.9)], "moodfrill")


def mood_sleeper_pod():
    p, g = kit("SleeperPod")
    rng = random.Random(21)
    pod_shell(p, g)
    sleeper(p, g)
    # What is left of the front.
    def shard(side, z0, z1, deg, z):
        e = lambda q: 90 + side * lerp_line(POD_GAP, q)[0]
        pts = [(e(z0), z0), (e((z0 + z1) / 2), (z0 + z1) / 2), (e(z1), z1), (90 + side * deg, z)]
        p.hull([pod_at(a, q, o) for a, q in pts for o in (-0.1, -0.24)], "moodglass")
    for q in ((1, 3.0, 5.8, 6, 5.6), (1, 5.4, 8.6, 30, 7.4), (1, 8.4, 10.4, 44, 9.9), (-1, 2.8, 4.4, 22, 4.2), (-1, 12.8, 14.6, 30, 13.8), (1, 12.6, 14.6, 12, 13.7), (-1, 9.8, 11.4, 46, 10.3)):
        shard(*q)
    settle([p, g], LEAN)
    pod_feet(p, rng)
    return [p, g]


def mood_sleeper_pod_open():
    """The same bed, and nobody in it. Whoever it was folded nothing."""
    p, g = kit("SleeperPodOpen")
    rng = random.Random(22)
    pod_shell(p, g)
    # A pillow with a dent in it, and a rumpled blanket with one corner over the lip.
    limb(p, [(-2.5, -1.9, 10.6), (-1.5, -1.7, 10.8), (0, -2.2, 10.7), (1.5, -1.7, 10.8), (2.5, -1.9, 10.6)], [(0.4, 0.8), (0.75, 1.3), (0.6, 1.12), (0.75, 1.3), (0.4, 0.8)], "moodhem", 8, up=(0, 0, 1))
    rows = []
    for z, w, d, y in ((2.5, 1.7, 1.7, 0.2), (3.4, 2.7, 2.2, 0.0), (4.4, 2.9, 2.3, -0.2), (5.1, 2.2, 1.7, -0.6), (4.7, 1.2, 0.9, -0.4)):
        rows.append([(w * math.cos(t) * k, y + d * math.sin(t) * k, z + 0.35 * math.sin(3 * t + z)) for t, k in ((math.tau * i / 14, 1.04 if i % 2 else 0.88) for i in range(14))])
    p.loft(rows, "moodquilt", smooth=True)
    fold = [[Vector(q) for q in row] for row in (((-2.3, 1.2, 4.3), (-1.4, 1.5, 4.9), (-0.4, 1.7, 4.4), (0.5, 1.6, 4.7)), ((-2.6, 2.6, 3.9), (-1.7, 2.8, 4.3), (-0.8, 2.95, 3.75), (0.0, 2.9, 3.95)), ((-2.7, 3.5, 2.8), (-2.0, 3.8, 3.0), (-1.3, 3.75, 2.6), (-0.7, 3.6, 2.8)), ((-2.7, 3.7, 1.7), (-2.3, 4.0, 1.6), (-1.9, 3.95, 1.5), (-1.5, 3.8, 1.8)), ((-2.6, 3.9, 0.8), (-2.45, 4.0, 0.7), (-2.35, 4.0, 0.7), (-2.25, 3.9, 0.8)))]
    p.loft([row + [q - Vector((0, 0.16, 0.16)) for q in row[::-1]] for row in fold], "moodquilt", smooth=True)
    p.pipe([row[-1] + Vector((0.03, 0.02, 0.02)) for row in fold], 0.17, "moodhem", 4)
    p.pipe([row[0] + Vector((-0.03, 0.02, 0.02)) for row in fold], 0.17, "moodhem", 4)
    settle([p, g], LEAN)
    # The lid, on its back beside the bed: glass in a frame of bone.
    marks = len(p.parts), len(g.parts)
    zs, m = (2.8, 4.5, 7.0, 10.0, 12.5, 14.2), 5
    for grow, way in ((0.0, (0, 1, 0)), (-0.2, (0, -1, 0))):
        sheet_of(p, [[pod_at(90 + 5 * (2 * j / m - 1), 2.35, grow) for j in range(m + 1)]] + [[pod_at(90 + lerp_line(POD_GAP, z)[0] * (2 * j / m - 1), z, grow) for j in range(m + 1)] for z in zs] + [[pod_at(90 + 5 * (2 * j / m - 1), 15.0, grow) for j in range(m + 1)]], "moodglass", way)
    ends = [pod_at(90, 2.3, -0.1)] + [pod_at(90 + lerp_line(POD_GAP, z)[0], z, -0.1) for z in zs] + [pod_at(90, 15.1, -0.1)] + [pod_at(90 - lerp_line(POD_GAP, z)[0], z, -0.1) for z in zs[::-1]]
    p.pipe(ends + ends[:1], 0.34, "alienbone", 5)
    p.pipe([pod_at(90, z, -0.3) for z in (2.3, 4.5, 7.0, 10.0, 12.5, 15.1)], 0.26, "alienbone", 4)
    for z in (5.4, 11.6):
        w = lerp_line(POD_GAP, z)[0]
        p.pipe([pod_at(90 + w * t, z, -0.3) for t in (-1, -0.6, -0.2, 0.2, 0.6, 1)], 0.2, "alienbone", 4)
    g.pipe([pod_at(90 + lerp_line(POD_GAP, z)[0] * 0.86, z, -0.3) for z in zs], 0.13, "white", 3)
    lay = Matrix.Translation((9.6, 1.6, 1.15)) @ Matrix.Rotation(math.radians(-24), 4, "Z") @ Matrix.Rotation(math.radians(9), 4, "Y") @ Matrix.Rotation(math.radians(-90), 4, "X") @ Matrix.Translation((0, -2.8, -8.7))
    since(p, marks[0], lay)
    since(g, marks[1], lay)
    for x, y, r in ((7.0, 5.6, 0.9), (12.6, -3.6, 1.1)):
        rock(p, (x, y, 0.1), r, "regolith", rng)
    pod_feet(p, rng)
    return [p, g]


def mood_alien_suit():
    """Four sleeves, a sleeve for a tail, and nobody home."""
    p = Made("AlienSuit")
    rng = random.Random(23)
    p.hull([(-6.0, -3.6, -0.4), (5.6, -3.2, -0.4), (-4.6, -8.6, -0.4), (4.4, -8.2, -0.4), (0, -1.9, -0.4), (-6.3, -5.6, 1.6), (-4.6, -3.2, 2.8), (3.6, -2.7, 2.4), (5.8, -5.4, 1.8), (-3.0, -3.7, 5.0), (-0.6, -3.5, 5.7), (1.9, -3.6, 4.6), (-3.6, -6.3, 4.6), (0.4, -6.4, 5.6), (3.4, -6.4, 3.6), (0.8, -8.8, 1.8)], "regolith")
    rock(p, (5.2, -5.2, 0.2), 1.6, "regolith", rng)
    # The body has sagged, so it is all folds.
    line = [((0, 0.3, 0.9), (2.2, 1.7)), ((0, 0.1, 1.9), (2.55, 1.95)), ((0, -0.3, 2.7), (2.1, 1.6)), ((0, -0.6, 3.6), (2.5, 1.85)), ((0, -1.1, 4.5), (2.1, 1.55)), ((0, -1.5, 5.5), (2.5, 1.7)), ((0, -1.9, 6.5), (2.0, 1.45)), ((0, -2.1, 7.0), (1.4, 1.2))]
    limb(p, [a for a, _ in line], [b for _, b in line], "moodsuit", 12, up=(0, 1, 0.3))
    # A wide collar with only the dark in it.
    way = Vector((0.06, 0.62, 1)).normalized()
    c = Vector((0.0, -1.95, 6.95))
    p.lathe([(0, -1.0), (1.2, -0.9), (1.75, 0.0), (1.85, 0.4), (1.7, 0.75), (1.4, 0.75)], c, "alienbone", 12, rot=turned(way), caps=False)
    p.lathe([(1.5, 0.74), (1.25, 0.0), (0, -0.5)], c, "socket", 12, rot=turned(way), caps=False).data.flip_normals()
    for k in range(5):
        a = math.tau * k / 5 + 0.3
        p.box((0.36, 0.28, 0.3), c + Vector((1.82 * math.cos(a), 1.82 * math.sin(a), 0.42)), "moodband", rot=(0, 0, math.degrees(a) - 90), bevel=0)
    def cuff(line, t, r, mat="moodband"):
        i = int(t)
        a, b = Vector(line[i]), Vector(line[i + 1])
        p.lathe([(r * 0.74, -0.26), (r + 0.16, 0), (r * 0.74, 0.26)], a.lerp(b, t - i), mat, 7, rot=turned(b - a), caps=False, smooth=False)
    def glove(at, way, s, up=(0, 0, 1)):
        d = Vector(way).normalized()
        side = d.cross(Vector(up)).normalized()
        top = side.cross(d)
        at = Vector(at)
        p.hull([at + d * a + side * b + top * h for a, b, h in ((-0.2, 0.36, 0), (-0.2, -0.36, 0), (0.8, 0.52, 0.0), (0.8, -0.52, 0.0), (0.3, 0.4, 0.34), (0.3, -0.4, 0.34), (0.3, 0, -0.26), (0.8, 0, 0.3))], "moodband")
        for b in (-0.4, 0, 0.4):
            p.pipe([at + d * 0.7 + side * b, at + d * 1.2 + side * b * 1.4 + top * 0.12, at + d * 1.65 + side * b * 1.6 - top * 0.12], 0.2, "moodband", 4, 0.8)
    for s in (-1, 1):
        a = [(s * 1.9, -1.8, 6.1), (s * 3.3, -1.2, 4.9), (s * 3.9, -0.1, 2.9), (s * 4.3, 1.1, 1.0), (s * 4.2, 1.9, 0.45)]
        limb(p, a, [0.85, 0.72, 0.78, 0.6, 0.5], "moodsuit", 7)
        cuff(a, 0.7, 0.86); cuff(a, 2.6, 0.72, "alienbone")
        glove(a[-1], (s * -0.1, 1, -0.05), s)
        a = [(s * 1.8, -0.9, 4.2), (s * 3.0, 0.5, 3.3), (s * 2.3, 2.1, 2.5), (s * 1.2, 2.7, 2.6)]
        limb(p, a, [0.7, 0.62, 0.55, 0.46], "moodsuit", 6)
        cuff(a, 1.6, 0.66, "alienbone")
        glove(a[-1], (-s * 1, 0.4, -0.1), s)
        # Legs: one out straight, one with the knee up.
        a = [(s * 1.1, 0.8, 1.4), (s * 1.7, 2.9, 3.2 if s > 0 else 1.6), (s * 2.1, 4.8, 1.7 if s > 0 else 1.2), (s * 2.3, 5.9, 0.95)]
        limb(p, a, [1.05, 0.92, 0.8, 0.7], "moodsuit", 7)
        cuff(a, 1.1, 1.0); cuff(a, 2.4, 0.86, "alienbone")
        b = Vector(a[-1])
        p.hull([b + Vector(q) for q in ((-0.9, -0.6, -0.95), (0.9, -0.6, -0.95), (-1.2, 1.6, -0.95), (1.2, 1.6, -0.95), (0, 2.1, -0.95), (-0.75, -0.6, 0.6), (0.75, -0.6, 0.6), (-0.8, 0.5, 0.6), (0.8, 0.5, 0.6), (-1.0, 1.5, -0.2), (1.0, 1.5, -0.2), (0, 1.9, -0.2))], "moodband")
        p.box((2.5, 2.9, 0.26), b + Vector((0, 0.65, -0.86)), "alienhull", bevel=0)
    # The sleeve for the tail, flat where nothing fills it.
    a = [(1.5, -0.6, 1.0), (3.2, -1.6, 0.8), (5.0, -1.5, 0.6), (6.4, -0.4, 0.45), (6.9, 1.2, 0.35), (6.5, 2.4, 0.3)]
    limb(p, a, [(1.0, 0.8), (0.9, 0.7), (0.8, 0.5), (0.65, 0.4), (0.5, 0.32), (0.25, 0.2)], "moodsuit", 6)
    for t in (1.4, 2.5, 3.5):
        cuff(a, t, 0.86 - 0.12 * t, "alienbone")
    # A pack of dials on the chest, a hose that goes nowhere, and a patch sewn on by hand.
    p.hull([(x, y, z) for x in (-0.95, 0.95) for y, z in ((1.35, 3.2), (0.75, 5.0), (1.85, 3.3), (1.3, 5.0))], "alienbone", 0.09)
    for x, z, r in ((-0.45, 4.45, 0.32), (0.45, 4.5, 0.22), (0.45, 3.85, 0.3)):
        p.lathe([(r, 0), (r * 0.9, 0.14), (0, 0.16)], (x, 1.75 - (z - 3.4) * 0.33, z), "moodband" if r > 0.25 else "alienhull", 7, rot=turned((0, 1, 0.33)), caps=False)
    p.pipe([(0.9, 1.5, 3.6), (1.9, 2.0, 3.9), (2.6, 1.6, 4.7), (2.3, 0.6, 5.4), (1.5, -0.4, 5.9)], 0.18, "alienhull", 5)
    p.box((0.9, 0.1, 0.8), (-1.25, 0.62, 5.35), "moodfrill", rot=(-18, 0, 14), bevel=0)
    # The helmet, as wide as the head it was made for, with room for the ears.
    h = Vector((-6.0, 3.3, 2.15))
    turn_ = Matrix.Translation(h) @ Matrix.Rotation(math.radians(24), 4, "Z") @ Matrix.Rotation(math.radians(9), 4, "Y")
    mark = len(p.parts)
    ball(p, (0, 0, 0), 1.0, "moodsuit", 11, 7, (2.7, 2.2, 2.15))
    rows = []
    for e in (-32, -12, 12, 36):
        k = math.cos(math.radians(e * 1.6))
        rows.append([Vector((2.78 * math.sin(math.radians(a * (0.55 + 0.45 * k))) * math.cos(math.radians(e)), 2.3 * math.cos(math.radians(a * (0.55 + 0.45 * k))) * math.cos(math.radians(e)), 2.22 * math.sin(math.radians(e)))) for a in (-62, -36, -12, 12, 36, 62)])
    sheet_of(p, rows, "helmet", (0, 1, 0))
    edge = rows[0] + [r[-1] for r in rows[1:-1]] + rows[-1][::-1] + [r[0] for r in rows[-2:0:-1]]
    p.pipe(edge + edge[:1], 0.17, "alienbone", 4)
    for s in (-1, 1):
        p.lathe([(1.05, -0.3), (1.0, 0.3), (0, 0.6)], (s * 2.35, -0.3, 0.1), "moodband", 9, rot=(0, 90 * s, 0))
    band(p, (0, -0.1, -1.75), (0, 0, 1), 1.65, 0.24, "alienbone", 10)
    p.pipe([(1.3, -0.9, 1.6), (1.7, -1.0, 2.7), (1.3, -0.9, 3.3), (0.8, -0.8, 3.2)], 0.1, "alienhull", 4)
    since(p, mark, turn_)
    return [p]


def mood_alien_console():
    """A desk for four hands. The last thing it was asked is still on show: the way home."""
    p, g = kit("AlienConsole")
    def arc(deg, r, z):
        a = math.radians(deg)
        return Vector((r * math.cos(a), -2.4 + r * math.sin(a), z))
    n = 12
    degs = [-4 + 188 * i / n for i in range(n + 1)]
    hi = lambda d: 0.55 * math.sin(math.radians(max(0, min(180, d)))) ** 2
    p.loft([[arc(d, r, z + (hi(d) if z > 1 else 0)) for r, z in ((3.9, 3.2), (5.8, 4.5), (6.15, 4.15), (5.9, 3.3), (5.0, 1.2), (5.4, 0), (4.5, 0), (4.5, 2.8))] for d in degs], "alienhull")
    p.pipe([arc(d, 3.9, 3.2 + hi(d)) for d in degs], 0.24, "alienbone", 5)
    p.pipe([arc(d, 5.98, 4.42 + hi(d)) for d in degs], 0.26, "alienbone", 5)
    for d in (12, 42, 138, 168):  # Ribs outside, like the ship's.
        p.pipe([arc(d, 6.1, 4.2 + hi(d)), arc(d, 6.25, 3.0), arc(d, 5.35, 1.3), arc(d, 5.9, -0.1)], 0.3, "alienbone", 5, 1.2)
    for d in (75, 90, 105):
        p.hull([arc(d + a, r, z + hi(d) * k) for a, r, z, k in ((-6, 6.0, 3.9, 1), (6, 6.0, 3.9, 1), (-6.5, 6.2, 3.0, 0.5), (6.5, 6.2, 3.0, 0.5), (0, 5.45, 1.0, 0), (0, 6.35, 2.7, 0.5), (0, 5.5, 3.0, 0))], "alienhull")
    def top(d, k):
        """A spot on the slope of the desk, and which way it looks."""
        return arc(d, 3.9 + 1.9 * k, 3.2 + 1.3 * k + hi(d) + 0.02)
    slope = lambda d: (-0.56 * math.cos(math.radians(d)), -0.56 * math.sin(math.radians(d)), 0.83)
    for i, (d, k, r) in enumerate(((14, 0.35, 0.3), (14, 0.7, 0.22), (27, 0.5, 0.36), (40, 0.3, 0.22), (40, 0.68, 0.3), (54, 0.45, 0.24), (126, 0.45, 0.24), (140, 0.68, 0.3), (140, 0.3, 0.22), (153, 0.5, 0.36), (166, 0.35, 0.3), (166, 0.7, 0.22))):
        lit = i in (0, 4, 5, 8, 9, 11)
        (g if lit else p).lathe([(r, 0), (r * 0.85, 0.16), (0, 0.22)], top(d, k), "white" if lit else "alienbone", 6, rot=turned(slope(d)), caps=False)
    for d in (62, 118):  # Levers for the lower hands.
        q = top(d, 0.6)
        p.pipe([q, q + Vector((0, -0.3, 0.9)), q + Vector((0, -0.8, 1.3))], 0.12, "alienbone", 4)
        tuft(p, q + Vector((0, -0.85, 1.38)), 0.28, "moodfrill", random.Random(1), 1)
    # The cup that holds the picture up.
    c = arc(90, 5.0, 4.45)
    p.lathe([(1.3, -0.4), (1.45, 0.15), (1.1, 0.5), (0.8, 0.25), (0, 0.2)], c, "alienhull", 12)
    for k in range(3):
        a = math.tau * k / 3 + math.pi / 2
        u = Vector((math.cos(a), math.sin(a), 0))
        p.pipe([c + u * 1.25, c + u * 1.95 + Vector((0, 0, 0.9)), c + u * 1.75 + Vector((0, 0, 1.9)), c + u * 1.25 + Vector((0, 0, 2.4))], 0.2, "alienbone", 5, 0.4)
    g.lathe([(0.8, 0.34), (0.5, 0.5), (0, 0.55)], c, "white", 10, caps=False)
    band(g, c + Vector((0, 0, 1.2)), (0, 0, 1), 0.72, 0.05, "white", 12)
    band(g, c + Vector((0, 0, 2.1)), (0, 0, 1), 0.95, 0.05, "white", 12)
    # The planet, drawn in slices, with its ring and its one small moon.
    o, r = c + Vector((0, 0, 5.3)), 1.9
    tip = Euler((math.radians(16), math.radians(-20), 0)).to_matrix().to_4x4()
    marks = len(g.parts)
    cuts = [-1, -0.62, -0.2, 0.28, 0.66, 1]
    for a, b in zip(cuts, cuts[1:]):
        a, b = a + 0.035, b - 0.035
        prof = [(r * math.sqrt(max(0.0, 1 - z * z)), r * z) for z in (a, (a + b) / 2, b)]
        g.lathe([(max(0.02, q), z) for q, z in prof], (0, 0, 0), "white", 14)
    for r0, r1 in ((2.5, 3.0), (3.15, 3.4)):
        g.lathe([(r0, -0.03), (r1, -0.03), (r1, 0.03), (r0, 0.03), (r0, -0.03)], (0, 0, 0), "white", 20, caps=False)
    since(g, marks, Matrix.Translation(o) @ tip)
    ball(g, o + Vector((2.9, 0.4, 1.9)), 0.36, "white", 6, 4)
    # The seat: a stem, a pad, and a back that rises like a fern.
    s0 = Vector((0, -3.4, 0))
    p.lathe([(1.7, -0.1), (1.5, 0.4), (0.6, 0.9), (0.5, 2.0), (1.0, 2.5)], s0, "alienhull", 9)
    p.hull([s0 + Vector(q) for q in ((-1.6, -0.9, 2.4), (1.6, -0.9, 2.4), (-1.5, 1.6, 2.5), (1.5, 1.6, 2.5), (-1.3, -0.9, 3.1), (1.3, -0.9, 3.1), (-1.2, 1.5, 3.0), (1.2, 1.5, 3.0), (0, 1.9, 2.7))], "alienflesh", 0.15)
    spine = [s0 + Vector(q) for q in ((0, -0.8, 2.4), (0, -1.6, 4.2), (0, -1.9, 6.4), (0, -1.6, 8.6), (0, -0.9, 10.2), (0, -0.1, 10.9), (0, 0.5, 10.6))]
    p.pipe(spine, 0.5, "alienbone", 6, 0.35)
    for z, w, y in ((4.0, 1.7, -1.3), (5.5, 1.95, -1.55), (7.0, 1.75, -1.55), (8.4, 1.2, -1.3)):
        for s in (-1, 1):
            p.hull([s0 + Vector(q) for q in ((0, y, z - 0.8), (0, y + 0.4, z - 0.2), (0, y, z + 0.6), (s * w, y + 0.75, z + 0.75), (s * w * 0.9, y + 0.65, z - 0.1), (s * w * 0.8, y + 0.2, z + 0.5), (s * 0.7, y + 0.6, z + 0.1))], "alienflesh")
    for s in (-1, 1):
        p.pipe([s0 + Vector(q) for q in ((s * 0.9, -0.5, 2.6), (s * 2.1, -0.4, 3.0), (s * 2.2, 0.4, 4.2), (s * 2.0, 1.7, 4.3))], 0.26, "alienbone", 5, 0.7)
    return [p, g]


def mood_alien_lamp():
    """It bends over whoever stands beneath it, as a snowdrop does."""
    p, g = kit("AlienLamp")
    line = [(0, -0.6, -0.3), (0.3, -1.2, 3.6), (0.2, -1.6, 8.0), (-0.2, -0.9, 12.4), (-0.2, 0.7, 15.0), (-0.1, 2.6, 15.6), (0, 4.0, 14.4), (0, 4.4, 12.9)]
    limb(p, line, [0.7, 0.55, 0.45, 0.4, 0.36, 0.32, 0.28, 0.3], "alienflesh", 7, up=(1, 0, 0))
    for i, r in ((1, 0.78), (2, 0.68), (3, 0.62), (4, 0.56)):
        d = Vector(line[i + 1]) - Vector(line[i - 1])
        p.lathe([(r * 0.48, -0.4), (r, 0.1), (r * 0.48, 0.3)], line[i], "alienbone", 7, rot=turned(d), caps=False)
    for k in range(5):
        a = math.tau * k / 5 + 0.3
        u = Vector((math.cos(a), math.sin(a), 0))
        p.pipe([Vector((0, -0.6, 1.5)) + u * 0.3, Vector((0, -0.6, 0.8)) + u * 1.3, Vector((0, -0.6, -0.2)) + u * 2.2], 0.36, "alienbone", 4, 0.5)
    # Four plates like petals, and the bulb between them.
    c = Vector((0, 4.45, 12.6))
    for k in range(4):
        a = math.tau * (k + 0.5) / 4
        u, v = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        p.hull([c + u * r_ + v * w + Vector((0, 0, z)) for r_, w, z in ((0.1, 0.3, 0.5), (0.1, -0.3, 0.5), (1.15, 0.75, -0.7), (1.15, -0.75, -0.7), (0.95, 0.5, -0.8), (0.95, -0.5, -0.8), (1.35, 0, -0.5), (1.6, 0, -2.4), (1.45, 0, -2.3))], "alienhull")
    ob = ball(g, c - Vector((0, 0, 1.75)), 1.0, "white", 10, 7, (1.15, 1.15, 1.7))
    p.pipe([Vector(line[2]) + Vector(q) for q in ((0, 0.2, 0.4), (0.9, 0.9, 1.0), (1.6, 0.9, 0.3), (1.7, 0.7, -0.6))], 0.14, "alienbone", 4, 0.8)
    ball(g, Vector(line[2]) + Vector((1.7, 0.68, -0.95)), 0.36, "white", 7, 5, (1, 1, 1.4))
    for k, z in enumerate((5.2, 10.4)):
        q, _ = Vector((0.25, -1.4, z)), None
        s = 1 if k else -1
        p.hull([q + Vector(v) for v in ((0, 0, -0.5), (0, 0.15, 0.4), (s * 1.0, 0.3, 0.9), (s * 1.9, 0.2, 0.5), (s * 1.0, -0.2, 0.5))], "alienhull")
    return [p, g]


def mood_alien_eggs():
    """Speckled, warm, and about to be somebody. One has gone already and left its cap on the floor."""
    p, g = kit("AlienEggs")
    rng = random.Random(26)
    prof = [(0.0, 0.0), (0.62, 0.05), (0.93, 0.25), (1.0, 0.48), (0.86, 0.72), (0.52, 0.92), (0.0, 1.0)]
    def egg(at, r, h, tilt, turn_, sides=11, crack=True):
        m = Matrix.Translation(at) @ Euler((math.radians(tilt[0]), math.radians(tilt[1]), math.radians(turn_))).to_matrix().to_4x4()
        p.lathe([(q * r, z * h) for q, z in prof], (0, 0, 0), "moodegg", sides).data.transform(m)
        on = lambda deg, z, o=0.0: m @ Vector(((lerp_line([(b, a) for a, b in prof], z)[0] * r + o) * math.cos(math.radians(deg)), (lerp_line([(b, a) for a, b in prof], z)[0] * r + o) * math.sin(math.radians(deg)), z * h))
        for k in range(4):  # Bony seams, as on a nutmeg.
            p.pipe([on(90 * k + 20 + 26 * z, z, 0.02) for z in (0.12, 0.34, 0.56, 0.76, 0.92)], 0.085 * r, "alienbone", 3, 0.6)
        for _ in range(4):
            d, z = rng.uniform(0, 360), rng.uniform(0.3, 0.75)
            q = on(d, z)
            p.lathe([(0.13 * r, -0.02), (0, 0.07 * r)], q, "moodeggin", 5, rot=turned(on(d, z, 1) - q), caps=False)
        if crack:
            d0 = crack
            g.pipe([on(d0 + dd, z, 0.02) for dd, z in ((-14, 0.86), (6, 0.76), (-10, 0.64), (12, 0.54), (-4, 0.42), (6, 0.32))], 0.075 * r, "white", 3, 0.4)
            g.pipe([on(d0 + dd, z, 0.02) for dd, z in ((-10, 0.64), (-28, 0.6), (-38, 0.5))], 0.06 * r, "white", 3, 0.3)
            g.pipe([on(d0 + dd, z, 0.02) for dd, z in ((12, 0.54), (30, 0.6), (44, 0.54))], 0.06 * r, "white", 3, 0.3)
    egg((-1.2, -1.6, -0.3), 2.5, 7.2, (6, -4), 0, 12, 70)
    egg((2.7, -1.2, -0.3), 1.9, 5.2, (4, 12), 30, 10, 45)
    egg((-3.7, 1.0, -0.2), 1.45, 3.9, (-8, -14), 60, 9, 40)
    egg((0.2, 2.9, -0.1), 0.95, 2.4, (-16, 6), 10, 8, 70)
    # The one that has hatched: a jagged cup, bright inside, and its cap beside it.
    at, r = Vector((3.4, 2.4, -0.1)), 1.75
    n = 14
    rim = [2.0 + (0.62 if i % 2 else 0.0) + 0.25 * math.sin(i * 1.7) for i in range(n)]
    ring = lambda q, z, o: [at + Vector(((q * r + o) * math.cos(math.tau * i / n), (q * r + o) * math.sin(math.tau * i / n), z)) for i in range(n)]
    top = lambda o: [at + Vector(((0.97 * r + o) * math.cos(math.tau * i / n), (0.97 * r + o) * math.sin(math.tau * i / n), rim[i])) for i in range(n)]
    p.loft([ring(0.6, 0.0, 0), ring(0.92, 0.9, 0), top(0), top(-0.2)], "moodegg", smooth=True, caps=(True, False))
    ob = p.loft([top(-0.2), ring(0.92, 0.9, -0.24), ring(0.55, 0.45, -0.2)], "moodeggin", smooth=True, caps=(False, False))
    ob = outward(ob, at + Vector((0, 0, 1)), 2)
    ob.data.flip_normals()
    facing(g.lathe([(0.62 * r, 0.62), (0, 0.8)], at, "white", 10, caps=False), (0, 0, 1))
    mark = len(p.parts)
    cap = [(0.0, 1.5), (0.8, 1.25), (1.4, 0.62)]
    rows = [[Vector((a * math.cos(math.tau * i / n), a * math.sin(math.tau * i / n), z)) for i in range(n)] for a, z in ((0.05, 1.5), (0.8, 1.2), (1.35, 0.6))]
    rows.append([Vector((1.62 * math.cos(math.tau * i / n), 1.62 * math.sin(math.tau * i / n), 0.35 if i % 2 else -0.15)) for i in range(n)])
    p.loft(rows, "moodegg", smooth=True, caps=(True, False))
    ob = p.loft([[q * (0.985 if row is rows[-1] else 0.92) for q in row] for row in rows], "moodeggin", smooth=True, caps=(True, False))
    outward(ob, (0, 0, 0)).data.flip_normals()
    since(p, mark, Matrix.Translation((-2.0, 4.6, 1.05)) @ Matrix.Rotation(math.radians(-112), 4, "X") @ Matrix.Rotation(math.radians(20), 4, "Z"))
    # What they lie in: warm coils and a few bits of shell.
    for k in range(3):
        pts = [Vector(((4.7 - 0.5 * k) * math.cos(a), (3.7 - 0.3 * k) * math.sin(a), 0.15 + 0.25 * k + 0.2 * math.sin(a * 3 + k))) for a in (k * 1.9 + math.tau * 0.75 * i / 7 for i in range(8))]
        p.pipe(pts, 0.62 - 0.08 * k, "alienflesh", 5, 0.5)
    for x, y in ((1.4, 4.9), (4.9, 4.6), (0.3, 5.3)):
        p.hull([(x, y, 0.05), (x + 0.6, y + 0.1, 0.05), (x + 0.2, y + 0.6, 0.12), (x + 0.3, y + 0.3, 0.3)], "moodeggin")
    return [p, g]


# -- the camp and the old robot ----------------------------------------------------------
def log(p, a, b, r, sides=7, r2=None):
    """A branch, sawn at both ends."""
    a, b = Vector(a), Vector(b)
    rod(p, a, b, r, "moodlog", sides, r2, caps=False)
    d = (b - a).normalized()
    for q, way, w in ((a, -d, r), (b, d, r2 or r)):
        facing(p.lathe([(w, 0), (0, 0.04)], q, "moodcut", sides, rot=turned(way), caps=False), way)


def mood_camp_fire():
    """Still warm. The kettle is on."""
    p, g = kit("CampFire")
    rng = random.Random(27)
    for k in range(9):
        a = math.tau * k / 9 + rng.uniform(-0.1, 0.1)
        rock(p, (2.85 * math.cos(a), 2.85 * math.sin(a), 0.3), rng.uniform(0.62, 0.86), "stone" if k % 3 else "basalt", rng, 0.8)
    p.lathe([(2.6, 0.0), (1.4, 0.28), (0, 0.42)], (0, 0, 0), "char", 9, caps=False)
    for k in range(5):
        a = math.tau * k / 5 + 0.4
        u = Vector((math.cos(a), math.sin(a), 0))
        log(p, u * 2.1 + Vector((0, 0, 0.35)), u * -0.25 + Vector((-u.y * 0.3, u.x * 0.3, 1.75)), 0.34, 6, 0.27)
    # Flames, and embers that have not made up their minds.
    for x, y, h, r, lx, ly in ((0, 0, 4.1, 0.85, 0.3, 0), (0.75, 0.35, 2.9, 0.6, 0.5, 0.2), (-0.7, 0.45, 3.2, 0.62, -0.4, 0.2), (0.1, -0.8, 2.6, 0.58, 0.1, -0.5), (-0.4, 0.95, 1.9, 0.45, -0.2, 0.5)):
        tongue(g, (x, y, 0.55), h, r, (lx, ly), 5, x * 7 + y)
    for x, y, z, r in ((1.3, -0.6, 0.55, 0.3), (-1.4, -0.4, 0.5, 0.34), (0.5, 1.6, 0.45, 0.28), (-0.9, 1.5, 0.45, 0.25), (0.6, 0.3, 4.9, 0.12), (-0.5, 0.1, 5.4, 0.1)):
        g.lathe([(0, -r), (r, 0), (0, r)], (x, y, z), "white", 4, smooth=False)
    # Three sticks, and a kettle made from something off the aeroplane.
    apex = Vector((0, 0, 7.4))
    for a in (0.5, 2.6, 4.7):
        u = Vector((math.cos(a), math.sin(a), 0))
        rod(p, u * 3.4 - Vector((0, 0, 0.1)), apex + u * -0.35 + Vector((0, 0, 0.5)), 0.17, "moodlog", 5, 0.12)
    band(p, apex - Vector((0, 0, 0.1)), (0, 0, 1), 0.3, 0.13, "moodrope", 6)
    rod(p, apex, (0, 0, 6.35), 0.05, "irondark", 3, caps=False)
    p.lathe([(0.55, 4.75), (0.82, 4.95), (0.78, 5.5), (0.42, 5.8), (0.12, 5.86), (0.12, 6.0), (0, 6.04)], (0, 0, 0), "airframe", 9)
    p.pipe([(0.7, 0, 5.15), (1.15, 0, 5.4), (1.3, 0, 5.75)], 0.13, "airframe", 5, 0.7)
    p.pipe([(-0.6, 0, 5.6), (-0.55, 0, 6.15), (0, 0, 6.4), (0.55, 0, 6.15), (0.6, 0, 5.6)], 0.06, "irondark", 3)
    return [p, g]


def mood_camp_tent():
    """A parachute that has found a second job, over two seats out of the first class."""
    p = Made("CampTent")
    rng = random.Random(28)
    n, apex = 12, Vector((0.7, -1.4, 11.6))
    def edge(k):
        a = math.tau * k / n + math.pi / n
        s = math.sin(a)
        z = 7.0 if s > 0.9 else 5.9 if s > 0.6 else 3.2 if s > 0 else 1.6 if s > -0.5 else 0.25
        return Vector((9.4 * math.cos(a), 0.2 + 7.4 * s, z))
    for k in range(n):
        a, b = edge(k), edge(k + 1)
        for under in (0, 1):
            rows = []
            for i in range(5):
                u = i / 4
                sag = -0.75 * math.sin(math.pi * u ** 0.8)
                l, r = apex.lerp(a, max(0.05, u)), apex.lerp(b, max(0.05, u))
                mid = (l + r) / 2 + Vector((0, 0, 0.95 * math.sin(math.pi * min(1, u * 1.0)) ** 0.7 if 0 < u < 1 else 0))
                if u == 1:
                    mid = mid.lerp(Vector((0, 0, mid.z)), 0.09) + Vector((0, 0, 0.5))
                rows.append([q + Vector((0, 0, sag - (0.1 * under if 0 < i < 4 else 0))) for q in (l, mid, r)])
            sheet_of(p, rows, "moodsilkred" if k in (3, 4, 8) else "moodsilk", (0, 0, -1 if under else 1))
    # Poles: a wing strut in the middle, two branches in front.
    rod(p, (0.2, -1.2, -0.2), (0.72, -1.4, 12.1), 0.3, "airframe", 7)
    p.lathe([(0.75, 0), (0.6, 0.35), (0.2, 0.5), (0.2, 1.0), (0, 1.05)], (0.7, -1.4, 11.5), "moodrope", 7)
    for k in range(n):
        q = edge(k)
        out_ = Vector((q.x, q.y - 0.2, 0)).normalized()
        foot = Vector((q.x, q.y, 0)) + out_ * (1.2 + 0.22 * q.z)
        if q.z > 5:
            rod(p, Vector((q.x * 1.02, q.y * 1.02, -0.2)), q + Vector((0, 0, 0.6)), 0.24, "moodlog", 6, 0.17)
        if abs(foot.x) < 11.2 or q.z < 5:
            foot.x = max(-10.9, min(10.9, foot.x))
            rod(p, q, foot, 0.06, "moodrope", 3, caps=False)
            rod(p, foot + out_ * -0.1 - Vector((0, 0, 0.3)), foot + out_ * 0.25 + Vector((0, 0, 0.75)), 0.14, "moodlog", 4)
    # The seats. One has lost an arm; both have been slept in.
    for x, turn_ in ((-3.3, 8), (0.9, -10)):
        mark = len(p.parts)
        p.box((3.0, 2.9, 0.9), (0, 0.4, 1.9), "moodseat", rot=(4, 0, 0), bevel=0.22)
        p.box((3.0, 0.9, 4.2), (0, -1.5, 4.1), "moodseat", rot=(14, 0, 0), bevel=0.24)
        p.box((2.0, 0.75, 1.0), (0, -1.75, 5.9), "moodsilk", rot=(16, 0, 0), bevel=0.18)
        for s in (-1, 1):
            if s > 0 or x < 0:
                p.box((0.42, 2.7, 0.4), (s * 1.75, 0.2, 3.35), "airframedark", bevel=0.08)
                p.box((0.32, 0.4, 1.7), (s * 1.75, -0.7, 2.5), "airframedark", bevel=0)
            p.box((0.3, 2.8, 0.3), (s * 1.1, 0.2, 0.15), "airframedark", bevel=0)
            for y in (-0.9, 1.3):
                p.box((0.28, 0.28, 1.5), (s * 1.1, y, 0.8), "airframedark", bevel=0)
        p.pipe([(-1.3, -0.9, 2.5), (-0.5, 0.6, 2.5), (0.4, 1.95, 2.2), (0.6, 2.05, 1.3)], 0.14, "moodrope", 3)
        since(p, mark, Matrix.Translation((x, 1.5 if x < 0 else 1.9, 0)) @ Matrix.Rotation(math.radians(turn_), 4, "Z"))
    # A blanket over one seat, boxes for a table, and a mug.
    fold = [(1.4, 2.55), (2.6, 2.62), (3.5, 2.6), (3.75, 2.2), (3.7, 1.4), (3.95, 0.7)]
    p.loft([[Vector((x + 0.12 * math.sin(i * 1.7), y + 0.14 * (k % 2), z + 0.08 * (k % 2))) for i, (y, z) in enumerate(fold)] + [Vector((x + 0.12 * math.sin(i * 1.7), y - 0.16, z - 0.14)) for i, (y, z) in reversed(list(enumerate(fold)))] for k, x in enumerate((-4.8, -4.2, -3.6, -3.0, -2.5))], "moodquilt", smooth=True)
    for x, y, z, w, h, t in ((5.4, -0.6, 0, 3.0, 2.3, 14), (5.7, -0.9, 2.3, 2.1, 1.6, -9), (-7.3, 0.4, 0, 2.3, 2.0, 24)):
        p.box((w, w * 0.8, h), (x, y, z + h / 2), "plank", rot=(0, 0, t), bevel=0.07)
        for s in (-1, 1):
            c = Matrix.Rotation(math.radians(t), 4, "Z") @ Vector((s * w * 0.36, 0, 0))
            p.box((w * 0.14, w * 0.84, h + 0.08), (x + c.x, y + c.y, z + h / 2), "plankOld", rot=(0, 0, t), bevel=0)
    p.lathe([(0.3, 0), (0.34, 0.6), (0.28, 0.6), (0.24, 0.1), (0, 0.1)], (4.4, 0.1, 2.3), "enamel", 7, caps=False)
    return [p]


def mood_camp_lantern():
    p, g = kit("CampLantern")
    rng = random.Random(29)
    line = [(0, -0.8, -0.3), (0.25, -0.9, 2.8), (-0.15, -0.7, 5.6), (0.2, -0.6, 8.4), (0.1, 0.2, 10.4), (0.15, 1.5, 10.9), (0.1, 2.3, 10.6)]
    limb(p, line, [0.42, 0.36, 0.33, 0.28, 0.25, 0.2, 0.12], "moodlog", 5, up=(1, 0, 0))
    p.pipe([(-0.1, -0.7, 5.8), (-0.7, -0.6, 6.6), (-0.8, -0.5, 7.3)], 0.17, "moodlog", 3, 0.5)
    for k in range(3):
        a = math.tau * k / 3 + 0.6
        rock(p, (0.95 * math.cos(a), -0.8 + 0.95 * math.sin(a), 0.2), 0.62, "stone", rng)
    band(p, (0.13, 1.35, 10.85), (0, 1, -0.1), 0.24, 0.1, "moodrope", 5)
    # An old storm lantern: tin foot, glass, a wire cage, a tin hat with a chimney.
    c = Vector((0.12, 1.75, 6.75))
    p.pipe([(0.12, 1.7, 10.75), (0.12, 1.75, 9.9)], 0.05, "irondark", 3)
    p.pipe([c + Vector(q) for q in ((-0.95, 0, 0.5), (-1.05, 0, 1.9), (-0.6, 0, 2.9), (0, 0, 3.25), (0.6, 0, 2.9), (1.05, 0, 1.9), (0.95, 0, 0.5))], 0.07, "irondark", 3)
    p.lathe([(0.75, -0.1), (0.95, 0.0), (0.95, 0.42), (0.6, 0.62)], c, "enamel", 8)
    g.lathe([(0.5, 0.6), (0.72, 0.95), (0.72, 1.35), (0.45, 1.8)], c, "white", 9)
    p.lathe([(0.5, 1.75), (0.95, 1.8), (0.9, 1.95), (0.5, 2.25), (0.36, 2.3), (0.5, 2.62), (0, 2.8)], c, "enamel", 7)
    for k in range(4):
        a = math.tau * (k + 0.5) / 4
        p.pipe([c + Vector((r * math.cos(a), r * math.sin(a), z)) for r, z in ((0.62, 0.55), (0.82, 0.95), (0.82, 1.4), (0.6, 1.85))], 0.045, "irondark", 3)
    band(p, c + Vector((0, 0, 1.18)), (0, 0, 1), 0.82, 0.05, "irondark", 6)
    return [p, g]


def mood_glow_shrooms():
    p, g = kit("GlowShrooms")
    rng = random.Random(30)
    for x, y, h, r, lx, ly, mat, sides, spots in ((0.0, -0.6, 7.6, 2.7, 0.5, 0.3, "moodcap", 12, 6), (2.6, 0.6, 5.0, 1.9, 0.8, 0.4, "moodcapB", 10, 5), (-2.4, 0.5, 5.7, 1.8, -0.7, 0.4, "moodcap", 10, 4), (0.7, 2.3, 3.0, 1.35, 0.3, 0.5, "moodcap", 9, 3), (-1.3, 2.4, 2.0, 0.95, -0.3, 0.4, "moodcapB", 8, 2), (3.6, 2.3, 1.7, 0.8, 0.3, 0.3, "moodcapB", 7, 0), (-3.7, 2.0, 1.4, 0.7, -0.2, 0.3, "moodcap", 7, 0)):
        top = Vector((x + lx, y + ly, h - 0.55 * r))
        limb(p, [(x, y, -0.2), (x - lx * 0.4, y - ly * 0.2, h * 0.35), top], [0.3 * r ** 0.7, 0.2 * r ** 0.7, 0.17 * r ** 0.7], "moodstem", 7, up=(0, 1, 0))
        way = Vector((lx * 0.25, ly * 0.35, 1)).normalized()
        m = Matrix.Translation(top) @ way.to_track_quat("Z", "Y").to_matrix().to_4x4()
        prof = [(r * 0.97, -0.02 * r), (r, 0.06 * r), (r * 0.86, 0.3 * r), (r * 0.52, 0.5 * r), (0, 0.6 * r)]
        p.lathe(prof, (0, 0, 0), mat, sides, caps=False).data.transform(m)
        # The gills are the light.
        facing(g.lathe([(r * 0.96, 0.0), (r * 0.5, 0.14 * r), (0.12 * r, 0.02 * r)], (0, 0, 0), "white", sides, caps=False), (0, 0, -1)).data.transform(m)
        for k in range(spots):
            a = math.tau * k / spots + 0.4 + (k % 2) * 0.3
            q, z = ((0.72, 0.4) if k % 2 else (0.44, 0.53))
            q *= r; z *= r
            d = Vector((math.cos(a), math.sin(a), 0))
            s = r * (0.13 if k % 2 else 0.17)
            g.lathe([(s, -0.14), (s * 0.75, 0.05), (0, 0.09)], m @ (d * q + Vector((0, 0, z))), "white", 6, rot=turned(m.to_3x3() @ (d * (1.0 if k % 2 else 0.5) + Vector((0, 0, 1)))), caps=False)
        if r > 1.5:  # A skirt on the stem.
            p.lathe([(0.08 * r, 0.14 * r), (0.4 * r, -0.12 * r), (0.08 * r, 0.02)], Vector((x - lx * 0.4, y - ly * 0.2, h * 0.35)).lerp(top, 0.45), "moodstem", 7, caps=False)
    for x, y, r in ((0.6, 0.8, 1.5), (-2.4, 1.2, 1.2), (2.6, 1.6, 1.2)):
        tuft(p, (x, y, 0), r, "moss", rng, 0.42)
    return [p, g]


def mood_guardian_heart():
    """It fell out of the big one's chest, and it has not stopped."""
    p, g = kit("GuardianHeart")
    rng = random.Random(31)
    # The core, and rings of light about it.
    ball(g, (0, 0, 0), 1.7, "white", 12, 8)
    for k in range(4):  # Straps, so that the core is a thing and not a glare.
        a = math.tau * k / 4 + 0.9
        p.pipe([Vector((1.76 * math.cos(e) * math.cos(a), 1.76 * math.cos(e) * math.sin(a), 1.76 * math.sin(e))) for e in (-1.4, -0.7, 0, 0.7, 1.4)], 0.16, "irondark", 4)
    band(p, (0, 0, 0), (0, 0, 1), 1.78, 0.16, "irondark", 12)
    for s in (-1, 1):
        rod(p, (0, 0, s * 1.6), (0, 0, s * 2.9), 0.55, "irondark", 7, caps=False)
    for z, r in ((-1.75, 2.9), (0, 3.25), (1.75, 2.9)):
        band(g, (0, 0, z), (0, 0, 1), r, 0.15, "white", 16)
    # An iron cage, riveted.
    for z, r in ((-2.7, 3.5), (2.7, 3.5)):
        p.lathe([(r - 0.5, -0.5), (r + 0.35, -0.5), (r + 0.35, 0.5), (r - 0.5, 0.5), (r - 0.5, -0.5)], (0, 0, z), "irondark", 14, caps=False)
    for k in range(6):
        a = math.tau * k / 6 + 0.26
        u = Vector((math.cos(a), math.sin(a), 0))
        if k == 1:  # One bar is torn, and bent out of the way.
            limb(p, [u * 3.6 + Vector((0, 0, -2.6)), u * 4.5 + Vector((0, 0, -1.2)), u * 5.6 + Vector((0, 0, -0.3))], [(0.5, 0.3), (0.48, 0.28), (0.3, 0.2)], "iron", 5, up=u)
            continue
        limb(p, [u * 3.6 + Vector((0, 0, -2.6)), u * 4.3 + Vector((0, 0, -1.0)), u * 4.3 + Vector((0, 0, 1.0)), u * 3.6 + Vector((0, 0, 2.6))], [(0.55, 0.3)] * 4, "ironpaint", 4, up=u, start=math.pi / 4)
        for z in (-1.1, 1.1):
            studs(p, [u * 4.42 + Vector((0, 0, z))], u, 0.24, "irondark")
    for z, s in ((-3.1, -1), (3.1, 1)):  # A dome at either end.
        p.lathe([(3.6, 0), (3.4, s * 0.8), (2.5, s * 1.6), (1.2, s * 2.0), (0, s * 2.05)], (0, 0, z), "ironpaint", 14, caps=False)
        ob = p.lathe([(3.1, -s * 0.05), (0, -s * 0.05)], (0, 0, z), "irondark", 10, caps=False)
        facing(ob, (0, 0, -s))
        band(p, (0, 0, z + s * 1.55), (0, 0, 1), 2.55, 0.2, "coralgold", 10)
    # Two great pipes out of the top, like any heart, and the stubs where the rest was torn away.
    for line, r in (([(-1.0, 0, 4.6), (-1.3, 0.2, 6.2), (-2.6, 0.4, 7.2), (-4.2, 0.5, 6.8), (-5.0, 0.5, 5.6)], 0.95), ([(1.1, 0.3, 4.6), (1.3, 0.5, 6.4), (2.3, 0.9, 7.4)], 0.8)):
        limb(p, line, [r] * len(line), "iron", 8, caps=(True, False))
        a, b = Vector(line[-2]), Vector(line[-1])
        band(p, b, b - a, r + 0.1, 0.22, "irondark", 8)
        facing(p.lathe([(r, -0.1), (0, -0.5)], b, "socket", 8, rot=turned(b - a), caps=False), b - a)
        c = Vector(line[1])
        band(p, c, c - Vector(line[0]), r + 0.12, 0.2, "coralgold", 8)
    p.lathe([(0.9, 0), (0.9, 0.5), (0.75, 0.6), (0, 0.6)], (3.0, 2.1, 3.4), "coralgold", 9, rot=turned((0.7, 0.6, 0.5)))  # Its gauge.
    p.hull([Vector((3.0, 2.1, 3.4)) + Vector((0.7, 0.6, 0.5)).normalized() * 0.62 + Vector(q) for q in ((-0.4, 0.4, 0.1), (0.05, -0.05, 0.05), (0.05, 0.05, -0.05), (0.1, 0.05, 0.1))], "socket")
    settle([p, g], Matrix.Translation((0.2, 0, 2.3)) @ Matrix.Scale(0.92, 4) @ Euler((math.radians(24), math.radians(17), 0)).to_matrix().to_4x4())
    # The hole it made.
    for k in range(9):
        a = math.tau * k / 9 + 0.2
        r = 4.7 + rng.uniform(-0.3, 0.5)
        rock(p, (r * math.cos(a), r * 0.92 * math.sin(a), 0.0), rng.uniform(1.3, 1.9), "mooddirt", rng, rng.uniform(0.5, 0.8))
    # Cables, and what they were joined to.
    for a, long, r, mat in ((1.25, 7.6, 0.3, "socket"), (1.9, 6.6, 0.24, "coralgold"), (2.7, 7.4, 0.3, "socket"), (0.3, 7.3, 0.26, "sockred"), (4.3, 7.0, 0.3, "socket")):
        u, v = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        pts = [u * 2.9 + Vector((0, 0, 2.6)), u * 4.3 + Vector((0, 0, 2.2)), u * 5.4 + v * 0.7 + Vector((0, 0, 0.75)), u * 6.2 - v * 0.2 + Vector((0, 0, 0.2)), u * long - v * 0.9 + Vector((0, 0, 0.25))]
        p.pipe(pts, r, mat, 5)
        band(p, pts[-1], pts[-1] - pts[-2], r * 1.35, 0.14, "irondark", 6)
    for x, y, z, r in ((-3.4, 2.7, 0.7, 1.1), (3.6, -2.4, 0.8, 1.2), (-0.6, -1.4, 6.9, 0.9)):
        tuft(p, (x, y, z), r, "moss", rng, 0.45)
    return [p, g]


MOOD_SHIP = (mood_sleeper_pod, mood_sleeper_pod_open, mood_alien_suit, mood_alien_console, mood_alien_lamp, mood_alien_eggs)
MOOD_CAMP = (mood_camp_fire, mood_camp_tent, mood_camp_lantern, mood_glow_shrooms, mood_guardian_heart)


# -- under the sea ------------------------------------------------------------------------
def fluted(p, a, b, ra, rb, mat="seastone", flutes=10, rows=2, turn=0.0, ragged=None, caps=(True, True)):
    """A length of column between two points, with its flutes. `ragged` breaks the far end."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    u = d.cross(Vector((0, 1, 0)) if abs(d.y) < 0.9 else Vector((1, 0, 0))).normalized()
    w = d.cross(u)
    n, rings = flutes * 2, []
    for i in range(rows):
        t = i / (rows - 1)
        r = ra + (rb - ra) * t
        ring = []
        for k in range(n):
            m = turn + math.tau * k / n
            q = r * (1.0 if k % 2 else 0.87)
            ring.append(a.lerp(b, t) + (u * math.cos(m) + w * math.sin(m)) * q + (d * ragged[k] if ragged and i == rows - 1 else Vector()))
        rings.append(ring)
    ob = p.loft(rings, mat, caps=(caps[0], caps[1] and not ragged))
    if ragged:  # The break is a rough hollow.
        bm = bmesh.new()
        ring = [bm.verts.new(q) for q in rings[-1]]
        mid = [bm.verts.new(b + (q - b) * 0.5 + d * (-0.9 if k % 2 else 0.1)) for k, q in enumerate(rings[-1][::2])]
        for k in range(flutes):
            j = (k + 1) % flutes
            bm.faces.new((ring[2 * k], ring[2 * k + 1], mid[k]))
            bm.faces.new((ring[2 * k + 1], ring[(2 * k + 2) % n], mid[j], mid[k]))
        bm.faces.new(mid)
        facing(p.add(bm, "seastonedark", 0, False), d)
    return ob


def mood_temple_fire():
    """It is not hot, and the water does not trouble it. Nobody has worked out who lights it."""
    p, g = kit("TempleFire")
    rng = random.Random(41)
    p.lathe([(2.0, 4.6), (3.0, 5.2), (3.45, 6.1), (3.75, 6.25), (3.75, 6.7), (3.4, 6.75), (3.2, 6.2), (0, 5.7)], (0, 0, 0), "relicgreen", 14)
    p.lathe([(0, 3.7), (0.45, 3.9), (0.35, 4.2), (1.4, 4.4), (2.2, 4.75)], (0, 0, 0), "relicbronze", 9)
    wave_band(p, 5.3, 3.3, 0.6, 7, "relicbronze", thick=0.13)  # Waves beaten into the side.
    for k in range(3):  # Three legs, each a fish standing on its chin.
        a = math.tau * k / 3 + math.pi / 2
        u, v = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        limb(p, [u * 2.5 + Vector((0, 0, 5.3)), u * 3.5 + Vector((0, 0, 4.0)), u * 2.9 + Vector((0, 0, 2.4)), u * 2.7 + Vector((0, 0, 1.2)), u * 3.6 + Vector((0, 0, 0.35)), u * 4.3 + Vector((0, 0, 0.3))], [(0.3, 0.25), (0.42, 0.36), (0.5, 0.42), (0.55, 0.5), (0.62, 0.45), (0.32, 0.25)], "relicgreen", 6, up=v)
        for s in (-1, 1):
            p.hull([u * 3.5 + Vector((0, 0, 3.9)) + v * s * 0.2, u * 3.3 + Vector((0, 0, 3.2)) + v * s * 0.3, u * 4.3 + Vector((0, 0, 4.3)) + v * s * 0.9, u * 4.0 + Vector((0, 0, 3.5)) + v * s * 1.0, u * 3.7 + Vector((0, 0, 3.6))], "relicbronze")
            p.lathe([(0.17, 0), (0, 0.1)], u * 3.55 + Vector((0, 0, 0.72)) + v * s * 0.42, "relicbronze", 5, rot=turned(v * s + Vector((0, 0, 0.6))), caps=False)
    band(p, (0, 0, 2.2), (0, 0, 1), 2.75, 0.16, "relicbronze", 12)
    for x, y, h, r, lx, ly in ((0, 0, 7.4, 1.5, 0.5, 0), (1.35, 0.5, 5.0, 1.0, 0.8, 0.3), (-1.3, 0.7, 5.6, 1.05, -0.7, 0.3), (0.2, -1.4, 4.4, 0.95, 0.2, -0.7), (-0.5, 1.7, 3.2, 0.75, -0.2, 0.7)):
        tongue(g, (x, y, 5.75), h, r, (lx, ly), 6, x * 5 + y)
    facing(g.lathe([(3.1, 6.25), (1.5, 6.4), (0, 6.5)], (0, 0, 0), "white", 12, caps=False), (0, 0, 1))
    shells(p, (2.7, 2.2, 5.7), (0.6, 0.5, -0.3), rng, 5, 0.3)
    shells(p, (-3.3, -1.6, 0.6), (-0.4, -0.3, 1), rng, 3, 0.28)
    return [p, g]


def wave_band(p, z, r, high, n, mat, thick=0.24):
    """A running wave, cut round a column."""
    pts = []
    for i in range(n * 4 + 1):
        a = math.tau * i / (n * 4)
        k = i % 4
        pts.append(Vector((r * math.cos(a + (0.06 if k == 2 else 0)), r * math.sin(a + (0.06 if k == 2 else 0)), z + high * (0, 0.7, 1.0, 0.25)[k])))
    p.pipe(pts, thick, mat, 3)


def mood_temple_column():
    p = Made("TempleColumn")
    rng = random.Random(42)
    p.box((12.6, 12.6, 2.4), (0, 0, 0.7), "seastonedark", bevel=0.35)
    p.lathe([(5.9, 1.8), (6.0, 2.6), (5.2, 3.2), (4.9, 3.7), (5.2, 4.2), (4.7, 4.7)], (0, 0, 0), "seastone", 14)
    p.lathe([(4.6, 4.6), (4.75, 5.0), (4.75, 8.2), (4.4, 8.6), (3.4, 8.6)], (0, 0, 0), "seastone", 16, caps=False)
    wave_band(p, 5.7, 4.75, 1.9, 8, "seastonedark")
    # Three drums, not quite in line any more.
    fluted(p, (0, 0, 8.4), (0, 0, 20.4), 4.55, 4.35)
    fluted(p, (0.25, -0.1, 20.7), (0.2, -0.1, 31.6), 4.3, 4.1, turn=0.09)
    for z, x in ((20.55, 0.1), (31.75, 0.1)):
        outward(p.lathe([(3.6, -0.4), (3.6, 0.4)], (x, 0, z), "seastonedark", 10, caps=False), (x, 0, z), 2)
    ragged = [2.2 * math.sin(k * math.tau / 20 + 0.8) + 1.4 * math.sin(k * 1.9) + rng.uniform(-0.6, 0.6) for k in range(20)]
    top = max(ragged)
    fluted(p, (-0.1, 0.15, 31.9), (-0.15, 0.15, 44 - top), 4.05, 3.8, turn=-0.05, ragged=ragged)
    # A bite out of the lower drum, and what fell from it.
    for x, y, z, r in ((6.6, 4.4, 0.6, 1.9), (-5.8, 6.2, 0.4, 1.3), (7.6, -2.4, 0.3, 1.1)):
        rock(p, (x, y, z), r, "seastone", rng, 0.8)
    # What lives on it.
    coral(p, (-0.6, 1.4, 41.0), 4.6, rng, "coral", 3)
    coral(p, (4.4, 3.4, 1.8), 4.6, rng, "coralgold", 3)
    coral(p, (4.1, 0.6, 21.4), 2.6, rng, "coral", 3)
    for at, way, n, r in (((3.4, 2.7, 12.5), (0.8, 0.6, 0.2), 5, 0.6), ((-3.3, 2.5, 26.0), (-0.8, 0.6, 0.2), 4, 0.55), ((-2.0, 4.4, 7.4), (-0.4, 0.9, 0), 4, 0.5)):
        shells(p, at, way, rng, n, r)
    for x, y, z, r in ((-3.9, 1.6, 9.4, 1.5), (-5.0, 4.6, 1.9, 1.5)):
        tuft(p, (x, y, z), r, "moss", rng, 0.6)
    return [p]


def mood_temple_column_down():
    """Its neighbour, which did not stand so well."""
    p = Made("TempleColumnDown")
    rng = random.Random(43)
    def drum(x0, x1, y, r0, r1, yaw, turn_, ragged=None):
        m = math.radians(yaw)
        mid = Vector(((x0 + x1) / 2, y, r0 * 0.8))
        d = Vector((math.cos(m), math.sin(m), 0)) * (x1 - x0) / 2
        fluted(p, mid - d, mid + d, r0, r1, turn=turn_, ragged=ragged)
        return mid - d, mid + d, d.normalized()
    ragged = [1.5 * math.sin(k * math.tau / 20) + rng.uniform(-0.7, 0.7) for k in range(20)]
    a0, a1, da = drum(21.2, 9.4, -0.6, 4.5, 4.35, -6, 0.0, ragged)
    b0, b1, db = drum(-5.6, 6.6, 1.0, 4.35, 4.2, 9, 0.12)
    c0, c1, dc = drum(-18.2, -8.2, -0.9, 4.15, 4.0, -7, 0.3)
    for q, d, r in ((a0, -da, 4.5), (b0, -db, 4.35), (b1, db, 4.2), (c1, dc, 4.0)):  # The faces that used to touch: a ring, and a hole for the pin.
        band(p, q + d * 0.02, d, r * 0.66, 0.22, "seastonedark", 8)
        facing(p.lathe([(0.75, 0.0), (0, 0.02)], q + d * 0.06, "socket", 4, rot=turned(d), caps=False), d)
    # The head of the column: a collar, a cushion like a sea-urchin, and a slab with curled corners.
    base, d = c0, -dc
    rot = turned(d)
    p.lathe([(4.1, -0.1), (4.4, 0.25), (4.1, 0.6), (4.8, 1.4), (5.3, 2.3), (4.9, 2.8)], base, "seastone", 12, rot=rot)
    m = Matrix.Translation(base + d * 3.5) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    mark = len(p.parts)
    p.box((10.8, 10.8, 1.6), (0, 0, 0), "seastone", bevel=0.25)
    for sx in (-1, 1):
        for sy in (-1, 1):
            u = Vector((sx, sy, 0)).normalized()
            p.pipe([u * 4.6 + Vector((0, 0, -2.4)), u * 6.4 + Vector((0, 0, -1.9)), u * 7.2 + Vector((0, 0, -0.7)), u * 6.7 + Vector((0, 0, 0.3)), u * 5.9 + Vector((0, 0, -0.2))], 0.62, "seastonedark", 4, 0.6)
    since(p, mark, m @ Matrix.Rotation(math.radians(12), 4, "Z"))
    # Sand has drifted against all three.
    for x, y, sx, sy, h in ((15, 3.0, 8, 3.6, 1.5), (0, -3.2, 9, 3.4, 1.7), (-13, 2.4, 8, 3.4, 1.4), (-21, 1.0, 4, 6.0, 1.2)):
        rows = [[Vector((x + sx * q * math.cos(t), y + sy * q * math.sin(t), z)) for t in (math.tau * i / 8 for i in range(8))] for q, z in ((1.0, -0.5), (0.66, h * 0.66), (0.25, h))]
        p.loft(rows, "moodsand", smooth=True, caps=(False, True))
    for x, y, z, r in ((7.9, 4.2, 0.3, 1.5), (-7.2, 4.9, 0.2, 1.1), (23.0, -3.6, 0.3, 1.3)):
        rock(p, (x, y, z), r, "seastone", rng, 0.8)
    coral(p, (1.6, 1.6, 7.2), 4.4, rng, "coral", 3)
    coral(p, (-15, 3.9, 0.6), 4.0, rng, "coralgold", 3)
    shells(p, (14, 1.5, 6.9), (0, 0.4, 1), rng, 4, 0.6)
    shells(p, (-4.0, 3.6, 5.4), (0, 0.8, 0.6), rng, 4, 0.55)
    for k in range(5):  # A starfish, taking its time.
        a = math.tau * k / 5
        u, v = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
        c = Vector((-12.0, 3.25, 4.3))
        p.hull([c + q for q in (u * 1.5 + Vector((0, 0.05, 0)), v * 0.42, -v * 0.42, Vector((0, 0.45, 0)), Vector((0, -0.4, 0)))], "coral")
    return [p]


def mood_temple_statue():
    """The door-keeper. It has held that pearl since before there were any doors."""
    p, g = kit("TempleStatue")
    rng = random.Random(44)
    p.box((12.4, 12.4, 2.2), (0, 0, 0.6), "seastonedark", bevel=0.3)
    p.box((9.6, 9.6, 4.4), (0, 0, 3.7), "seastone", bevel=0.3, taper=(0.92, 0.92))
    p.box((10.6, 10.6, 1.0), (0, 0, 6.2), "seastonedark", bevel=0.25)
    for t in range(4):  # A wave on every side of the plinth.
        m = Matrix.Rotation(math.tau * t / 4, 4, "Z")
        p.pipe([m @ Vector((-3.4 + 6.8 * i / 12, 4.72 - 0.05 * (i % 4), 3.2 + (0, 0.9, 1.4, 0.4)[i % 4])) for i in range(13)], 0.2, "seastonedark", 4)
    marks = len(p.parts), len(g.parts)
    line = [((0, 0.2, 25.0), 1.25), ((0, -1.2, 23.2), 1.45), ((0, -1.6, 21.0), 1.95), ((0, -0.9, 18.6), 2.55), ((0, -0.5, 16.3), 2.5), ((0, -1.0, 14.0), 1.95), ((0, -1.9, 11.9), 1.5), ((0, -2.2, 9.8), 1.3), ((0, -1.3, 8.0), 1.12), ((0, 0.6, 7.3), 0.98), ((0, 2.7, 7.3), 0.84), ((0, 4.5, 8.4), 0.7), ((0, 5.0, 10.4), 0.58), ((0, 4.1, 12.1), 0.46), ((0, 2.6, 12.6), 0.36), ((0, 1.5, 11.9), 0.22)]
    pts = [Vector(a) for a, _ in line]
    limb(p, pts, [(w, w * 0.92) for _, w in line], "seastone", 9, up=(1, 0, 0))
    for i in range(1, 14):  # The rings a sea-horse is made of.
        d = (pts[i + 1] - pts[i - 1]).normalized()
        w = line[i][1]
        for e, k in ((0, 1.0),) if i > 6 or i < 2 else ((-0.28, 1.0), (0.28, 1.0)):
            q = pts[i] + d * e * 3.0
            p.lathe([(w * 0.8, -0.32), (w * 1.13 * k, 0), (w * 0.8, 0.32)], q, "relicgreen" if i in (2, 5) and e < 0 else "seastone", 9, rot=turned(d), caps=False, smooth=False)
    # Bosses down the front of it.
    for i in range(2, 6):
        d = (pts[i + 1] - pts[i - 1]).normalized()
        f = Vector((1, 0, 0)).cross(d)
        f = f if f.y > 0 else -f
        p.lathe([(0.5, -0.1), (0.4, 0.22), (0, 0.34)], pts[i] + f * line[i][1] * 1.08, "relicbronze", 6, rot=turned(f), caps=False)
    # The head: a long snout, a cheek plate, and a crown that was bronze from the start.
    h = Vector((0, 0.7, 25.9))
    ball(p, h, 1.0, "seastone", 11, 7, (1.35, 1.95, 1.5))
    limb(p, [h + Vector(q) for q in ((0, 0.9, -0.1), (0, 2.4, -0.75), (0, 3.7, -1.25), (0, 4.4, -1.45))], [(1.05, 1.0), (0.6, 0.62), (0.52, 0.56), (0.74, 0.76)], "seastone", 8)
    facing(p.lathe([(0.5, 0.05), (0, 0.02)], h + Vector((0, 4.42, -1.46)), "socket", 7, rot=turned((0, 0.95, -0.3)), caps=False), (0, 1, -0.3))
    for s in (-1, 1):
        e = h + Vector((s * 1.12, 0.75, 0.45))
        w = Vector((s, 0.35, 0.12)).normalized()
        p.lathe([(0.6, -0.25), (0.82, 0.0), (0.76, 0.24), (0.55, 0.26), (0.5, 0.0)], e, "relicbronze", 10, rot=turned(w), caps=False)
        g.lathe([(0.56, 0.05), (0.42, 0.34), (0, 0.46)], e, "white", 9, rot=turned(w), caps=False)
        for k, (y, z, long) in enumerate(((-0.9, 0.3, 1.9), (-1.1, -0.6, 1.6))):  # Fins behind the cheeks.
            b = h + Vector((s * 1.0, y, z))
            p.loft([[b + Vector(q) + Vector((s * 0.75, 0.6, 0)) * o for q in ((-s * 0.1, 0.4, 0.4), (s * 0.9, -long * 0.7, 0.9), (s * 1.1, -long, 0.1), (s * 0.8, -long * 0.7, -0.6), (-s * 0.1, 0.4, -0.5))] for o in (-0.12, 0.12)], "relicgreen")
    p.lathe([(1.0, 0.9), (1.15, 1.1), (1.2, 1.5), (0.95, 1.6)], h + Vector((0, -0.35, 0)), "relicbronze", 10)
    for k in range(5):
        a = math.tau * k / 5 + math.pi / 2
        u, v = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        c = h + Vector((0, -0.35, 1.45))
        p.hull([c + u * 1.1 + v * 0.45, c + u * 1.1 - v * 0.45, c + u * 0.7, c + u * 1.65 + Vector((0, 0, 1.35 if k else 1.9)), c + u * 1.2 + Vector((0, 0, 0.8))], "relicbronze")
    # A fin like a fan on its back.
    root = [(0, -3.0, 21.6), (0, -3.6, 20.2), (0, -3.4, 18.6), (0, -2.9, 17.0)]
    tips = [(0, -4.6, 23.4), (0, -6.6, 21.6), (0, -6.8, 18.8), (0, -4.9, 16.4)]
    for a, b, c, e in zip(root, root[1:], tips, tips[1:]):
        a, b, c, e = map(Vector, (a, b, c, e))
        mid = (c + e) / 2 + ((a + b) / 2 - (c + e) / 2) * 0.22
        p.hull([a + Vector((s * 0.3, 0.8, 0)) for s in (-1, 1)] + [b + Vector((s * 0.3, 0.8, 0)) for s in (-1, 1)] + [q + Vector((s * 0.09, 0, 0)) for q in (c, e, mid) for s in (-1, 1)], "relicgreen")
    for a, c in zip(root, tips):
        p.pipe([Vector(a) + Vector((0, 0.5, 0)), Vector(c) * 1.0 + Vector((0, -0.12, 0.05))], 0.24, "relicbronze", 5, 0.6)
    # The pearl.
    ball(g, (0, 2.35, 9.95), 1.95, "white", 14, 9)
    turn_ = Matrix.Rotation(math.radians(-32), 4, "Z") @ Matrix.Translation((0, -0.6, 0))
    since(p, marks[0], turn_)
    since(g, marks[1], turn_)
    coral(p, (4.4, -3.4, 6.5), 4.4, rng, "coral", 4)
    coral(p, (-5.4, 4.2, 1.6), 3.4, rng, "coralgold", 3)
    shells(p, (-4.1, 3.0, 5.0), (-1, 0.2, 0), rng, 5, 0.5)
    shells(p, (3.0, 4.6, 2.4), (0, 1, 0.2), rng, 5, 0.45)
    for x, y, z, r in ((-3.6, -3.2, 6.7, 1.5), (4.2, 3.6, 6.7, 1.1), (5.2, 4.8, 1.7, 1.3)):
        tuft(p, (x, y, z), r, "moss", rng, 0.45)
    return [p, g]


def mood_sea_lantern():
    """A sea pen: half feather, half lamp-post."""
    p, g = kit("SeaLantern")
    line = [(0, 0, 0.0), (0.3, 0.2, 4.0), (-0.1, 0.4, 8.5), (-0.6, 0.2, 13.0), (-0.3, 0.3, 17.0), (0.6, 0.7, 19.6)]
    def stem(z):
        z = max(0, min(19.6, z))
        return Vector(lerp_line([(c, a, b) for a, b, c in line], z)[:2] + (z,)) if isinstance(lerp_line([(c, a, b) for a, b, c in line], z), tuple) else Vector((*lerp_line([(c, a, b) for a, b, c in line], z), z))
    limb(p, line, [0.62, 0.55, 0.52, 0.42, 0.28, 0.12], "moodstem", 7, up=(0, 1, 0))
    p.lathe([(1.5, -0.4), (1.35, 0.5), (0.8, 1.5), (0.55, 2.4)], (0, 0, 0), "moodstem", 9)
    n = 9
    for i in range(n):
        z = 4.6 + 13.6 * i / (n - 1)
        long = 4.3 * math.sin(math.pi * (0.2 + 0.72 * i / (n - 1))) ** 0.8 + 0.5
        for s in (-1, 1):
            b = stem(z + (0.35 if s > 0 else 0))
            sway = 0.5 * math.sin(i * 1.1 + s)
            tip = b + Vector((s * long, 0.55 + sway, long * 0.62))
            low = b + Vector((s * long * 0.62, 0.7 + sway * 0.7, long * 0.05))
            high = b + Vector((s * long * 0.45, 0.35, long * 0.72))
            root = b - Vector((0, 0, 0.75))
            p.hull([b + Vector((0, 0, 0.35)), root, low + Vector((0, 0.09, 0)), low - Vector((0, 0.09, 0)), high, tip, b + Vector((s * long * 0.4, 0.75, long * 0.3))], "coralC" if i % 2 else "moodcap")
            g.pipe([root + Vector((s * 0.4, 0.1, 0)), low + Vector((s * 0.12, 0, -0.1)), tip + Vector((s * 0.1, 0, 0)), high + Vector((0, 0, 0.12))], 0.17, "white", 3, 0.8)
    ball(g, stem(19.6) + Vector((0.1, 0.05, 0.5)), 0.6, "white", 7, 5, (1, 1, 1.35))
    for z in (1.9, 3.0):
        band(g, stem(z), (0, 0, 1), 0.86 if z < 2 else 0.68, 0.1, "white", 8)
    rng = random.Random(45)
    for x, y, r in ((1.6, 0.9, 0.9), (-1.3, 1.3, 0.7), (-1.0, -1.4, 0.9)):
        rock(p, (x, y, 0.1), r, "seastone", rng)
    return [p, g]


def mood_old_diver():
    """Everybody who finds it thinks it is a man in a brass hat. It is an octopus with a sense of humour."""
    p, g = kit("OldDiver")
    rng = random.Random(46)
    # The chest, much too full to shut.
    for y, h in ((1.9, 2.5), (-1.9, 2.5)):
        p.box((6.2, 0.34, h), (0, y, h / 2), "plankOld", bevel=0)
    for s in (-1, 1):
        p.box((0.34, 3.5, 2.5), (s * 2.95, 0, 1.25), "plankOld", bevel=0)
    for x in (-2.75, 0, 2.75):
        for y in (2.02, -2.02):
            p.box((0.5, 0.26, 2.62), (x, y, 1.26), "relicbronze", bevel=0)
    p.box((1.1, 0.3, 1.1), (0, 2.2, 1.95), "relicbronze", bevel=0.1)
    p.lathe([(0.22, 0), (0, 0.02)], (0, 2.36, 1.95), "socket", 6, rot=(-90, 0, 0), caps=False)
    mark = len(p.parts)
    n, rows = 6, []
    for x in (-3.15, 3.15):
        rows.append([Vector((x, 3.9 * (1 - i / n) , 0)) + Vector((0, 0, 1.35 * math.sin(math.pi * i / n))) for i in range(n + 1)])
    p.loft(rows, "plankOld")
    for x in (-2.75, 0, 2.75):
        p.loft([[Vector((x + dx, 1.95 + (y - 1.95) * 1.05, z * 1.08 - 0.07)) for _, y, z in rows[0]] for dx in (-0.25, 0.25)], "relicbronze")
    since(p, mark, Matrix.Translation((0, -1.95, 2.5)) @ Matrix.Rotation(math.radians(104), 4, "X"))
    # Gold, and more of it on the sand.
    rows = [[Vector((2.8 * q * math.cos(t), 1.75 * q * math.sin(t) , z + 0.12 * math.sin(5 * t))) for t in (math.tau * i / 12 for i in range(12))] for q, z in ((1.0, 2.2), (0.8, 2.75), (0.45, 3.05))]
    g.loft(rows, "white", caps=(False, True))
    def coin(at, way, r=0.42):
        g.lathe([(r, 0), (r, 0.12)], at, "white", 7, rot=turned(way), smooth=False)
    for k in range(13):
        a = math.tau * k / 13 + rng.uniform(-0.2, 0.2)
        coin((2.55 * math.cos(a), 1.6 * math.sin(a), 2.62 + rng.uniform(0, 0.2)), (0.5 * math.cos(a) + rng.uniform(-0.4, 0.4), 0.5 * math.sin(a), 1))
    for x, y in ((3.6, 1.6), (4.2, 2.6), (3.3, 3.0), (-3.7, 2.1), (-2.6, 3.5), (0.2, 3.9), (4.0, 0.2), (-4.2, 0.6)):
        coin((x, y, 0.1), (rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 1), 0.46)
    # The suit: canvas, a brass yoke, lead boots.
    limb(p, [(0, -0.1, 2.7), (0, -0.2, 3.6), (0, -0.4, 4.6), (0, -0.4, 5.6), (0, -0.35, 6.3)], [(1.5, 1.2), (1.75, 1.4), (1.5, 1.2), (1.65, 1.2), (1.3, 1.0)], "moodcanvas", 10, up=(0, 1, 0))
    p.lathe([(1.0, 3.62), (1.88, 3.72), (1.88, 4.1), (1.0, 4.22)], (0, -0.25, 0), "plankDark", 10, caps=False).data.transform(Matrix.Diagonal((1, 0.82, 1, 1)))
    p.lathe([(1.2, 5.6), (2.1, 5.55), (2.15, 5.8), (1.75, 6.3), (1.35, 6.6), (1.35, 6.9), (0.8, 6.95)], (0, 0, 0), "brass", 12, caps=False).data.transform(Matrix.Translation((0, -0.35, 0)) @ Matrix.Diagonal((1, 0.78, 1, 1)))
    c = Vector((0, -0.25, 8.0))
    for s in (-1, 1):
        a = [(s * 0.85, 0.2, 3.1), (s * 1.25, 2.1, 3.9), (s * 1.35, 2.9, 2.3), (s * 1.4, 3.1, 1.1)]
        limb(p, a, [0.85, 0.78, 0.68, 0.72], "moodcanvas", 7)
        p.hull([(s * 1.45 + x, y, z) for x in (-0.62, 0.62) for y, z in ((2.4, 0), (4.4, 0), (2.5, 1.2), (3.5, 1.2), (4.3, 0.65))], "plankDark", 0.08)
        p.box((1.5, 2.4, 0.3), (s * 1.45, 3.4, 0.12), "gun", bevel=0)
        p.box((1.32, 0.3, 0.14), (s * 1.45, 3.45, 1.22), "relicbronze", rot=(-20, 0, 0), bevel=0)
        # Grilles over the side windows.
        w = Vector((s, 0.15, 0.05)).normalized()
        p.lathe([(0.6, 1.5), (0.8, 1.6), (0.8, 1.95), (0.55, 1.95), (0.55, 1.75), (0, 1.72)], c, "brass", 9, rot=turned(w), caps=False)
        for d in (-0.22, 0.22):
            q = c + w * 1.95 + Vector((0, d, 0))
            p.box((0.1, 0.1, 1.15), q, "relicbronze", bevel=0)
    # The right hand rests on a knee.
    a = [(1.45, -0.4, 5.6), (2.6, 0.2, 4.9), (2.5, 1.7, 4.5), (1.7, 2.2, 4.72)]
    limb(p, a, [0.62, 0.62, 0.5, 0.44], "moodcanvas", 7)
    band(p, a[-1], Vector(a[-1]) - Vector(a[-2]), 0.48, 0.12, "brass", 8)
    p.hull([(1.75, 2.0, 4.5), (1.75, 2.4, 4.95), (1.0, 2.7, 4.95), (0.8, 2.4, 4.85), (0.9, 2.9, 4.55), (1.5, 2.9, 4.5), (1.6, 2.2, 5.1)], "plankDark", 0.08)
    # Out of the left sleeve comes an arm with no hand on it, holding up a coin.
    a = [(-1.45, -0.4, 5.6), (-2.7, 0.1, 5.1), (-3.3, 1.1, 5.9)]
    limb(p, a, [0.62, 0.62, 0.55], "moodcanvas", 7)
    band(p, a[-1], Vector(a[-1]) - Vector(a[-2]), 0.56, 0.12, "brass", 8)
    p.pipe([(-3.2, 0.95, 5.75), (-3.6, 1.7, 6.5), (-3.55, 2.0, 7.4), (-3.0, 2.1, 7.9), (-2.55, 2.1, 7.6), (-2.65, 2.05, 7.2)], 0.36, "moodocto", 6, 0.35)
    coin((-3.0, 2.25, 8.35), (0.1, 1, 0.1), 0.62)
    # The helmet, its front window open.
    hat = ball(p, c, 1.75, "brass", 13, 9)
    p.lathe([(0.9, -1.6), (1.75, -1.5), (1.75, -1.2), (0.9, -1.05)], c, "relicbronze", 12, caps=False)
    ahead(p, [(1.02, 1.35), (1.32, 1.42), (1.34, 1.9), (1.05, 1.92), (1.0, 1.5)], c, "relicbronze", 14, caps=False)
    facing(ahead(p, [(1.05, 1.6), (0, 1.62)], c, "socket", 12, caps=False), (0, 1, 0))
    p.lathe([(0.32, 1.65), (0.32, 2.0), (0.5, 2.05), (0.5, 2.25), (0, 2.3)], c, "relicbronze", 7, caps=False)
    door = c + Vector((1.45, 1.75, 0))
    p.lathe([(1.05, -0.1), (1.15, 0), (1.05, 0.1), (0.85, 0.06), (0, 0.03)], door + Vector((0.75, 0.75, 0)), "brass", 10, rot=turned((0.75, -0.75, 0)))
    p.lathe([(0.8, -0.12), (0, -0.14)], door + Vector((0.75, 0.75, 0)), "glass", 9, rot=turned((0.75, -0.75, 0)), caps=False)
    # And the owner.
    o = c + Vector((0, 1.62, 0.02))
    ball(p, o, 0.95, "moodocto", 10, 7, (1.0, 0.62, 0.98))
    for s in (-1, 1):
        e = o + Vector((s * 0.4, 0.5, 0.3))
        ball(p, e, 0.33, "sail", 8, 5)
        p.lathe([(0.2, 0), (0.17, 0.06), (0, 0.08)], e + Vector((-s * 0.03, 0.29, 0.02)), "socket", 7, rot=turned((-s * 0.12, 1, 0.05)), caps=False)
        p.pipe([e + Vector((-0.34, 0.2, 0.22 + 0.06)), e + Vector((0, 0.3, 0.38)), e + Vector((0.34, 0.2, 0.22 + 0.06))], 0.08, "moodocto", 4)
    p.pipe([o + Vector((-0.28, 0.56, -0.22)), o + Vector((0, 0.62, -0.32)), o + Vector((0.28, 0.56, -0.2))], 0.05, "socket", 3)
    for pts in ([(-0.6, 0.0, -0.6), (-0.95, 0.75, -0.95), (-1.15, 0.7, -1.7), (-0.75, 0.75, -2.3), (-0.35, 0.95, -2.1)], [(0.1, 0.1, -0.75), (0.15, 0.8, -1.05), (0.35, 0.7, -1.9), (0.1, 0.85, -2.6), (0.35, 1.1, -2.9)], [(0.65, 0.0, -0.5), (1.1, 0.7, -0.8), (1.55, 0.5, -1.4), (1.5, 0.8, -2.1), (1.1, 1.0, -2.0)], [(-0.75, 0.0, 0.45), (-1.3, 0.7, 0.7), (-1.75, 0.5, 1.4), (-1.5, 0.4, 2.0), (-1.1, 0.5, 1.9)]):
        p.pipe([o + Vector(q) for q in pts], 0.27, "moodocto", 6, 0.35)
    shells(p, (-1.0, -1.2, 9.1), (-0.5, -0.5, 0.8), rng, 4, 0.2)
    shells(p, (2.4, 2.05, 0.6), (0.2, 1, 0), rng, 4, 0.2)
    return [p, g]


MOOD_SEA = (mood_temple_fire, mood_temple_column, mood_temple_column_down, mood_temple_statue, mood_sea_lantern, mood_old_diver)
MAKERS["mood"] = MOOD_SHIP + MOOD_CAMP + MOOD_SEA
DENSITY.update({"SleeperPod": 0.8, "SleeperPodOpen": 0.7, "AlienSuit": 0.85, "AlienConsole": 0.75, "AlienLamp": 0.8, "AlienEggs": 0.9,
                "CampFire": 1.0, "CampTent": 0.55, "CampLantern": 1.1, "GlowShrooms": 1.0, "GuardianHeart": 0.7,
                "TempleFire": 0.9, "TempleColumn": 0.34, "TempleColumnDown": 0.34, "TempleStatue": 0.5, "SeaLantern": 0.6, "OldDiver": 0.95})
_before_the_mood = moon_places


def moon_places(places):
    _before_the_mood(places)
    places.update({"SleeperPod": (-34, 10, 0, 1, 0), "SleeperPodOpen": (-20, 10, 0, 1, 0), "AlienSuit": (-4, 12, 0, 1, 0), "AlienConsole": (14, 12, 0, 1, 0), "AlienLamp": (27, 10, 0, 1, 0), "AlienEggs": (36, 12, 0, 1, 0),
                   "CampFire": (-14, 30, 0, 1, 0), "CampTent": (-34, 32, 0, 1, 0), "CampLantern": (-6, 30, 0, 1, 0), "GlowShrooms": (4, 30, 0, 1, 0), "GuardianHeart": (20, 32, 0, 1, 0),
                   "TempleFire": (-22, -14, 0, 1, 0), "TempleColumn": (-44, -20, 0, 1, 0), "TempleColumnDown": (0, -34, 0, 1, 0), "TempleStatue": (40, -18, 0, 1, 0), "SeaLantern": (24, -14, 0, 1, 0), "OldDiver": (6, -10, 0, 1, 0)})
