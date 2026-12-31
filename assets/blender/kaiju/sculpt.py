"""Sculpts a kaiju from smooth volumes and bakes it down to a light, textured mesh per limb.

    blender -b --python run.py -- OUT_DIR KAIJU

Everything is in the units the game's body modules use: a 4x reference avatar, x to its right
arm, y up, -z the way it faces. Each limb is written about the centre of its avatar part.
"""
import math, zlib, struct
from concurrent.futures import ThreadPoolExecutor
import numpy as np

F = np.float32
THREADS = 5
# Where each avatar part sits when the rig is at rest.
REST = {
    "UpperTorso": (0, 0.998, 0), "LowerTorso": (0, -3.199, 0), "Head": (0, 6.698, 0),
    "RightUpperArm": (5.889, 1.713, 0), "RightLowerArm": (5.889, -0.806, 0), "RightHand": (5.889, -3.461, 0),
    "RightUpperLeg": (1.991, -5.886, 0), "RightLowerLeg": (1.991, -9.336, 0), "RightFoot": (1.991, -12.146, 0),
}


def rot(x=0, y=0, z=0):
    x, y, z = (math.radians(a) for a in (x, y, z))
    cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return rx @ ry @ rz


def facing(normal, up=(0, 1, 0)):
    """Rotation whose z axis points along `normal`."""
    z = np.array(normal, float); z /= np.linalg.norm(z)
    x = np.cross(up, z)
    x = np.array([1.0, 0, 0]) if np.linalg.norm(x) < 1e-3 else x / np.linalg.norm(x)
    return np.stack([x, np.cross(z, x), z], axis=1)


def curve(points, count):
    """Catmull-Rom through the points."""
    p = [np.array(q, float) for q in points]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for i in range(count + 1):
        t = i / count * (len(p) - 3)
        k = min(int(t), len(p) - 4); t -= k
        a, b, c, d = p[k:k + 4]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out


# ---- noise -------------------------------------------------------------------
def _hash(ix, iy, iz, seed=0):
    with np.errstate(over="ignore"):
        h = (ix.astype(np.int64) * 73856093 ^ iy.astype(np.int64) * 19349663 ^ iz.astype(np.int64) * 83492791) + seed * 2654435761
        h = (h ^ (h >> 13)) * 1274126177
        h = h ^ (h >> 16)
    return ((h & 0xFFFFFF) / F(0xFFFFFF)).astype(F)


def noise(p, seed=0):
    i = np.floor(p); f = p - i
    u = f * f * (3 - 2 * f)
    i = i.astype(np.int32)
    total = 0
    for dx in (0, 1):
        wx = u[:, 0] if dx else 1 - u[:, 0]
        for dy in (0, 1):
            wy = u[:, 1] if dy else 1 - u[:, 1]
            for dz in (0, 1):
                wz = u[:, 2] if dz else 1 - u[:, 2]
                total = total + wx * wy * wz * _hash(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz, seed)
    return total.astype(F)


def fbm(p, octaves=3, seed=0):
    total, amp, norm = 0, 1.0, 0
    for o in range(octaves):
        total = total + amp * noise(p * F(2 ** o) + o * 17.3, seed + o)
        norm += amp; amp *= 0.5
    return total / norm


def worley(p, seed=0):
    """Nearest and second nearest distance, plus the nearest cell's id and its offset."""
    i = np.floor(p).astype(np.int32)
    n = len(p)
    f1, f2 = np.full(n, 9, F), np.full(n, 9, F)
    cell = np.zeros(n, F); off = np.zeros((n, 3), F)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                a, b, c = i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz
                r1, r2, r3 = _hash(a, b, c, seed + 1), _hash(a, b, c, seed + 2), _hash(a, b, c, seed + 3)
                q = np.stack([p[:, 0] - a - r1, p[:, 1] - b - r2, p[:, 2] - c - r3], 1)
                d = np.sqrt((q * q).sum(1))
                near = d < f1
                f2 = np.where(near, f1, np.minimum(f2, d))
                f1 = np.where(near, d, f1)
                cell = np.where(near, r1 * 0.7 + r2 * 0.3, cell)
                off[near] = q[near]
    return f1, f2, cell, off


# ---- volumes -----------------------------------------------------------------
class Volume:
    """One piece: a distance function in its own frame, a material, and how softly it joins."""

    def __init__(self, fn, center, R, reach, mat, k, cut):
        self.fn, self.c, self.R, self.reach, self.mat, self.k, self.cut = fn, np.array(center, F), R.astype(F), reach, mat, k, cut

    def __call__(self, p):
        return self.fn((p - self.c) @ self.R)


class Limb:
    def __init__(self, name, triangles, voxel=0.2, detail=1.0):
        self.name, self.triangles, self.voxel, self.detail = name, triangles, voxel, detail
        self.vols = []

    def _add(self, fn, center, R, reach, mat, k, cut=False):
        self.vols.append(Volume(fn, center, np.eye(3) if R is None else R, reach, mat, k, cut))

    def ell(self, center, size, mat, k=0.8, R=None, cut=False):
        r = np.array(size, F) / 2

        def fn(q):
            a = q / r
            k0 = np.sqrt((a * a).sum(1)) + 1e-6
            b = a / r
            return k0 * (k0 - 1) / (np.sqrt((b * b).sum(1)) + 1e-6)
        self._add(fn, center, R, float(r.max()), mat, k, cut)

    def box(self, center, size, mat, k=0.15, R=None, edge=0.3, cut=False):
        h = np.maximum(np.array(size, F) / 2 - edge, 0.02)

        def fn(q):
            a = np.abs(q) - h
            m = np.maximum(a, 0)
            return np.sqrt((m * m).sum(1)) + np.minimum(a.max(1), 0) - F(edge)
        self._add(fn, center, R, float(np.linalg.norm(np.array(size) / 2)), mat, k, cut)

    def column(self, base, height, width, mat, k=0.1, R=None, edge=0.12):
        """A hexagonal prism standing on `base`."""
        w, h = width / 2 - edge, height / 2 - edge
        R = np.eye(3) if R is None else R

        def fn(q):
            x, z = np.abs(q[:, 0]), np.abs(q[:, 2])
            a = np.maximum(x * F(0.866) + z * F(0.5), z) - F(w)
            b = np.abs(q[:, 1]) - F(h)
            m = np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2)
            return m + np.minimum(np.maximum(a, b), 0) - F(edge)
        self._add(fn, np.array(base) + R @ np.array([0, height / 2, 0]), R, math.hypot(width * 0.6, height / 2), mat, k)

    def tube(self, points, r0, r1, mat, k=0.4, count=10, flat=1.0, power=1.0, cut=False):
        """A tapering run along a curve: horns, claws, tails, necks."""
        c = curve(points, count) if count else [np.array(q, float) for q in points]
        n = len(c) - 1
        radii = [r0 + (r1 - r0) * (i / n) ** power for i in range(n + 1)]
        segs = [(c[i].astype(F), (c[i + 1] - c[i]).astype(F), radii[i], radii[i + 1]) for i in range(n)]
        mid = sum(c) / len(c)

        def fn(q):
            best = None
            for a, ab, ra, rb in segs:
                a = a - mid.astype(F)
                t = np.clip(((q - a) @ ab) / max(float(ab @ ab), 1e-6), 0, 1)
                e = q - a - t[:, None] * ab
                if flat != 1.0:
                    e = e * np.array([1, 1 / flat, 1], F)
                d = np.sqrt((e * e).sum(1)) - (ra + (rb - ra) * t)
                best = d if best is None else np.minimum(best, d)
            return best.astype(F)
        self._add(fn, mid, None, max(np.linalg.norm(q - mid) for q in c) + max(r0, r1) * max(1, flat), mat, k, cut)

    def scute(self, center, normal, size, mat, k=0.06, thick=0.55, bend=6.0, up=(0, 1, 0), point=0.5, ridge=0.25, spin=0.0):
        """An armour plate that wraps the body: `size` wide and tall, coming to a blunt point below."""
        R = facing(normal, up) @ rot(0, 0, spin)
        w, h = size[0] / 2, size[1] / 2

        def fn(q):
            x, y = np.abs(q[:, 0]), q[:, 1]
            z = q[:, 2] + (x * x + y * y) / F(2 * bend)
            side = x - F(w) * (1 - 0.12 * (y / F(h)))
            foot = (x * F(point) - y) / F(math.hypot(1, point)) - F(h * (1 - 0.35 * point))
            head = (x * F(0.35) + y) / F(1.06) - F(h)
            o = np.maximum(np.maximum(side, foot), head) + F(0.2)
            t = np.abs(z - F(ridge) * np.maximum(1 - x / F(w * 0.5), 0) * 0.6) - F(thick / 2) + F(0.2)
            m = np.sqrt(np.maximum(o, 0) ** 2 + np.maximum(t, 0) ** 2)
            return (m + np.minimum(np.maximum(o, t), 0) - F(0.2)) * F(0.8)
        self._add(fn, center, R, math.hypot(w, h) + thick, mat, k)

    def distance(self, p, near=4.0):
        """Distance, material and piece number for points that lie close together."""
        lo, hi = p.min(0), p.max(0)
        d = np.full(len(p), 20.0, F)
        raw = np.full(len(p), 20.0, F)
        mat = np.zeros(len(p), np.int16); pid = np.zeros(len(p), np.int16)
        for index, v in enumerate(self.vols):
            gap = np.linalg.norm(np.maximum(np.maximum(lo - v.c, v.c - hi), 0)) - v.reach
            if gap > (v.k if v.cut else near):
                continue
            e = v(p)
            if v.cut:
                wins = -e > d
                d = np.maximum(d, -e)
                mat[wins] = v.mat; pid[wins] = index; raw[wins] = d[wins]
                continue
            wins = e < raw
            raw = np.minimum(raw, e)
            mat[wins] = v.mat; pid[wins] = index
            h = np.maximum(v.k - np.abs(d - e), 0) / max(v.k, 1e-4)
            d = np.minimum(d, e) - h * h * F(v.k * 0.25)
        return d, mat, pid


def chunks(fn, p, size=60000):
    """Runs fn over slices of p on a few threads and joins what comes back."""
    parts = [p[i:i + size] for i in range(0, len(p), size)]
    with ThreadPoolExecutor(THREADS) as pool:
        got = list(pool.map(fn, parts))
    if isinstance(got[0], tuple):
        return tuple(np.concatenate(g) for g in zip(*got))
    return np.concatenate(got)


# ---- meshing -----------------------------------------------------------------
def surface_nets(limb):
    s = limb.voxel
    lo = np.min([v.c - v.reach for v in limb.vols if not v.cut], 0) - 3 * s
    hi = np.max([v.c + v.reach for v in limb.vols if not v.cut], 0) + 3 * s
    n = np.ceil((hi - lo) / s).astype(int) + 1
    D = np.full(n, 20.0, F)
    B = 24
    blocks = [(i, j, k) for i in range(0, n[0], B) for j in range(0, n[1], B) for k in range(0, n[2], B)]

    def work(b):
        i, j, k = b
        ax = [lo[a] + s * np.arange(b[a], min(b[a] + B, n[a])) for a in range(3)]
        g = np.stack(np.meshgrid(*ax, indexing="ij"), -1).astype(F)
        d = limb.distance(g.reshape(-1, 3), near=1.2)[0]
        D[i:i + B, j:j + B, k:k + B] = d.reshape(g.shape[:3])
    with ThreadPoolExecutor(THREADS) as pool:
        list(pool.map(work, blocks))
    S = D < 0
    c = [S[a:n[0] - 1 + a, b:n[1] - 1 + b, e:n[2] - 1 + e] for a in (0, 1) for b in (0, 1) for e in (0, 1)]
    count = sum(x.astype(np.int8) for x in c)
    cells = np.argwhere((count > 0) & (count < 8))
    corners = np.array([(a, b, e) for a in (0, 1) for b in (0, 1) for e in (0, 1)])
    vals = np.stack([D[cells[:, 0] + a, cells[:, 1] + b, cells[:, 2] + e] for a, b, e in corners], 1)
    pos, hits = np.zeros((len(cells), 3)), np.zeros(len(cells))
    for a in range(8):
        for b in range(a + 1, 8):
            if np.abs(corners[a] - corners[b]).sum() == 1:
                x = (vals[:, a] < 0) != (vals[:, b] < 0)
                t = np.where(x, vals[:, a] / np.where(x, vals[:, a] - vals[:, b], 1), 0)
                pos += np.where(x[:, None], corners[a] + t[:, None] * (corners[b] - corners[a]), 0)
                hits += x
    verts = lo + s * (cells + pos / hits[:, None])
    index = np.full(n, -1, np.int64)
    index[tuple(cells.T)] = np.arange(len(cells))
    quads = []
    for axis in range(3):
        u, v = (axis + 1) % 3, (axis + 2) % 3
        a = np.take(S, range(n[axis] - 1), axis); b = np.take(S, range(1, n[axis]), axis)
        for inside, flip in ((a & ~b, False), (~a & b, True)):
            e = np.argwhere(inside)
            e = e[(e[:, u] > 0) & (e[:, v] > 0)]
            q = []
            for du, dv in ((1, 1), (0, 1), (0, 0), (1, 0)):
                w = e.copy(); w[:, u] -= du; w[:, v] -= dv
                q.append(index[tuple(w.T)])
            q = np.stack(q, 1)
            quads.append(q[:, ::-1] if flip else q)
    quads = np.concatenate(quads)
    quads = quads[(quads >= 0).all(1)]
    return verts.astype(F), quads


TET = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], F)


def gradient(fn, p, e):
    g = sum(t * fn(p + t * F(e))[:, None] for t in TET)
    return g / (np.linalg.norm(g, axis=1, keepdims=True) + 1e-9)


def png(path, rgb):
    a = (np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8)
    h, w = a.shape[:2]
    raw = b"".join(b"\0" + a[y].tobytes() for y in range(h))
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))
    head = struct.pack(">IIBBBBB", w, h, 8, {1: 0, 3: 2, 4: 6}[a.shape[2] if a.ndim == 3 else 1], 0, 0, 0)
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", head) + chunk(b"IDAT", zlib.compress(raw, 7)) + chunk(b"IEND", b""))
