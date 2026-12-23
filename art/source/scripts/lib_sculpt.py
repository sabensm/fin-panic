"""Clay: the sculpting kit every finished model is built with (run inside Blender).

Why not cages: a cage gives one smooth pillow, so a hand was a pile of pillows with a seam between each. Here a shape is a
*field*: a function that says how far any point is from the surface. Fields melt into each other (`blend`), can be carved,
grown (a swimsuit is the body, 2 cm bigger) and cut by other fields, and the skin that comes out is one piece.

  body = blend(ball(...), limb(...), k=.08)            # clay
  c = Clay()
  c.add(body, voxel=.03, tris=6000, paint=[...], weight=fn)   # skin it, paint it, bind it
  c.dot(...)  c.tooth(...)                              # small parts with exact shapes
  ob = c.finish("Skin")                                 # light baked into the vertices, ready to export

Three things make it look finished on few triangles:
- normals come from the field itself, not from the triangles, so shading is perfectly smooth whatever the mesh is;
- colour borders are *cut* into the mesh along a curve (`Paint` with soft=0), so they are clean at any distance;
- the soft light in the creases is a real Cycles bake (`bake_light`).

Axes while modelling: +Y forward (sharks, props) or -Y forward (the swimmer), +Z up. Everything takes numpy arrays of points.
"""
import math
import os

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import lib_style as S

ZONES = {"A": (1, 0, 0), "B": (0, 1, 0), "C": (0, 0, 1)}  # recolourable parts: the game's shader swaps in real colours
BLACK = "#0B0F17"
PLAIN, GLASS = .5, .98  # vertex alpha: how wet a part is (light.gdshaderinc). 0 = cloth and hair, .98 = eyes; 1 means "not painted"


def rgb(c):
    if isinstance(c, str):
        return np.array(ZONES[c] if c in ZONES else S.hex_to_linear(c)[:3], float)
    return np.asarray(c, float)


def mixed(a, b, t):
    return rgb(a) * (1 - t) + rgb(b) * t


def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def v3(p):
    return np.asarray(p, float)


# -- curves -----------------------------------------------------------------------------------------------------------

def curve(pts, n=40, closed=False):
    """A smooth curve through the points (Catmull-Rom); works on points with any number of columns."""
    p = np.asarray(pts, float)
    m = len(p)
    out = []
    segs = m if closed else m - 1
    for i in range(segs):
        if closed:
            a, b, c, d = p[(i - 1) % m], p[i], p[(i + 1) % m], p[(i + 2) % m]
        else:
            b, c = p[i], p[i + 1]
            a = p[i - 1] if i > 0 else 2 * b - c
            d = p[i + 2] if i + 2 < m else 2 * c - b
        k = max(2, int(math.ceil(n / segs)))
        for s in range(k):
            t = s / k
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed:
        out.append(p[-1])
    return np.array(out)


def pchip(xs, ys):
    """Interpolate a table without overshoot. ys may have several columns. Returns fn(x)."""
    o = np.argsort(xs)
    x, y = np.asarray(xs, float)[o], np.asarray(ys, float)[o]
    y = y.reshape(len(x), -1)
    h = np.diff(x)[:, None]
    d = np.diff(y, axis=0) / h
    m = np.zeros_like(y)
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, len(x) - 1):
        same = d[i - 1] * d[i] > 0
        w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
        with np.errstate(divide="ignore", invalid="ignore"):
            m[i] = np.where(same, (w1 + w2) / (w1 / d[i - 1] + w2 / d[i]), 0)

    def f(q):
        q = np.clip(np.asarray(q, float), x[0], x[-1])
        i = np.clip(np.searchsorted(x, q, side="right") - 1, 0, len(x) - 2)
        t = ((q - x[i]) / h[i, 0])[:, None]
        hh = h[i]
        return ((1 + 2 * t) * (1 - t) ** 2) * y[i] + t * (1 - t) ** 2 * hh * m[i] + t * t * (3 - 2 * t) * y[i + 1] + t * t * (t - 1) * hh * m[i + 1]
    return f


# -- fields: fn(points Nx3) -> distance, negative inside -----------------------------------------------------------------

def ball(at, r, rot=None):
    """An ellipsoid. r: radius or (x, y, z)."""
    at, r = v3(at), np.broadcast_to(v3(r), (3,)).astype(float)
    R = None if rot is None else np.array(rot)[:3, :3]

    def f(p):
        q = p - at
        if R is not None:
            q = q @ R
        a = np.linalg.norm(q / r, axis=1)
        b = np.linalg.norm(q / (r * r), axis=1)
        return np.where(b > 1e-9, a * (a - 1) / np.maximum(b, 1e-9), -r.min())
    return f


def limb(pts, n=24, flat=None, up=(0, 0, 1)):
    """A soft tube along a smooth curve through [(position, radius)]. flat: squash across `up` (1 = round, .5 = half as thick)."""
    c = curve([list(p) + [r] for p, r in pts], n) if len(pts) > 2 else np.array([list(p) + [r] for p, r in pts], float)
    a, b = c[:-1], c[1:]
    scale = None
    if flat is not None:
        u = v3(up) / np.linalg.norm(up)
        scale = np.eye(3) + (1 / flat - 1) * np.outer(u, u)
        a, b = a.copy(), b.copy()
        a[:, :3] = a[:, :3] @ scale
        b[:, :3] = b[:, :3] @ scale

    def f(p):
        if scale is not None:
            p = p @ scale
        best = np.full(len(p), 1e9)
        for s, e in zip(a, b):
            d = e[:3] - s[:3]
            t = np.clip(((p - s[:3]) @ d) / max(d @ d, 1e-12), 0, 1)
            best = np.minimum(best, np.linalg.norm(p - s[:3] - t[:, None] * d, axis=1) - (s[3] + (e[3] - s[3]) * t))
        return best * (flat if flat is not None and flat < 1 else 1)
    return f


def trunk(stations, axis="y", round_=2.0, caps=(.0, .0)):
    """A body along an axis from cross-sections. y axis: (y, half width, top, bottom). z axis: (z, half width, half depth, y shift).
    round_: 2 = oval, more = squarer; may be a list, one per station. caps: length at each end (low, high) that rounds off."""
    st = np.asarray(sorted(stations, key=lambda s: s[0]), float)
    if np.ndim(round_):
        order = np.argsort([s[0] for s in stations])
        rd = np.asarray(round_, float)[order]
    else:
        rd = np.full(len(st), float(round_))
    g = pchip(st[:, 0], np.column_stack([st[:, 1:4], rd]))
    lo, hi = st[0, 0], st[-1, 0]
    ax = "xyz".index(axis)

    def f(p):
        t = p[:, ax]
        q = g(t)
        if axis == "y":
            w, mid, h, side, up = q[:, 0], (q[:, 1] + q[:, 2]) / 2, (q[:, 1] - q[:, 2]) / 2, p[:, 0], p[:, 2]
        else:
            w, h, mid, side, up = q[:, 0], q[:, 1], q[:, 2], p[:, 0], p[:, 1]
        k = np.ones(len(p))
        out = np.zeros(len(p))
        for end, cap, sign in ((lo, caps[0], 1), (hi, caps[1], -1)):
            inside = (t - end) * sign  # how far in from the end
            if cap > 0:
                e = np.clip(1 - inside / cap, 0, 1)
                k = np.minimum(k, np.sqrt(np.maximum(1 - e * e, .0025)))
            out = np.maximum(out, -inside)
        w, h = np.maximum(w * k, 1e-3), np.maximum(h * k, 1e-3)
        n = q[:, 3]
        u, v = np.abs(side) / w, np.abs(up - mid) / h
        r = (u ** n + v ** n) ** (1 / n)
        grad = np.sqrt((u / w) ** 2 + (v / h) ** 2) / np.maximum(np.sqrt(u * u + v * v), 1e-6)
        d = (r - 1) / np.maximum(grad, 1e-6)
        d = np.where(r < 1, np.maximum(d, -np.minimum(w, h)), d)
        return np.where(out > 0, np.maximum(d, 0) * .7 + out, d)
    f.at = lambda y: g(np.array([y]))[0]
    return f


def flat2(poly):
    """Signed distance to a closed 2D outline. Returns fn(u, v)."""
    p = np.asarray(poly, float)
    q = np.roll(p, -1, axis=0)

    def f(u, v):
        d2, wind = np.full(len(u), 1e18), np.zeros(len(u), int)
        for a, b in zip(p, q):
            e = b - a
            wu, wv = u - a[0], v - a[1]
            t = np.clip((wu * e[0] + wv * e[1]) / max(e @ e, 1e-12), 0, 1)
            d2 = np.minimum(d2, (wu - e[0] * t) ** 2 + (wv - e[1] * t) ** 2)
            left = e[0] * wv - e[1] * wu
            wind += ((a[1] <= v) & (b[1] > v) & (left > 0)).astype(int) - ((a[1] > v) & (b[1] <= v) & (left < 0)).astype(int)
        return np.where(wind != 0, -1, 1) * np.sqrt(d2)
    return f


def slab(outline, place, thick, rim, bend=None, taper=None, smooth_n=72):
    """A pillow with any outline. outline: 2D points (smoothed into a curve; smooth_n=0 keeps corners). place: Matrix from
    (u, v, w) to the model; w is the thin way. thick: half thickness. rim: how wide the rounded edge is (a big one = lens).
    bend: fn(u, v) -> shift along w. taper: fn(u, v) -> scales the thickness."""
    c = curve(outline, smooth_n, closed=True) if smooth_n else np.asarray(outline, float)
    inside = flat2(c)
    M = np.array(place)
    R, o = M[:3, :3], M[:3, 3]
    inv = np.linalg.inv(R)

    def f(p):
        q = (p - o) @ inv.T
        u, v, w = q[:, 0], q[:, 1], q[:, 2]
        if bend is not None:
            w = w - bend(u, v)
        th = thick * (taper(u, v) if taper is not None else 1.0)
        th = np.maximum(th, 1e-3)
        d = inside(u, v)
        a = np.maximum(rim + d, 0) / rim
        r = np.sqrt(a * a + (w / th) ** 2)
        grad = np.sqrt((a / rim) ** 2 + (w / (th * th)) ** 2) / np.maximum(r, 1e-6)
        return (r - 1) / np.maximum(grad, 1 / rim)
    return f


def ring(at, R, r, rot=None, squash=1.0):
    """A torus round the local Z. R may be (x, y). squash scales its height."""
    at = v3(at)
    M = None if rot is None else np.array(rot)[:3, :3]
    Rx, Ry = (R if np.ndim(R) else (R, R))

    def f(p):
        q = p - at
        if M is not None:
            q = q @ M
        a = np.arctan2(q[:, 1] / Ry, q[:, 0] / Rx)
        cx, cy = np.cos(a) * Rx, np.sin(a) * Ry
        return np.sqrt((q[:, 0] - cx) ** 2 + (q[:, 1] - cy) ** 2 + (q[:, 2] / squash) ** 2) - r
    return f


def box(at, half, r, rot=None):
    at, half = v3(at), v3(half)
    M = None if rot is None else np.array(rot)[:3, :3]

    def f(p):
        q = p - at
        if M is not None:
            q = q @ M
        q = np.abs(q) - (half - r)
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - r
    return f


def plane(at, normal):
    """Everything behind the plane."""
    at, n = v3(at), v3(normal) / np.linalg.norm(normal)
    return lambda p: (p - at) @ n


def lathe(profile, at=(0, 0, 0), n=60, rot=None, squash=(1, 1), smooth_=True):
    """A turned shape: closed profile of (radius, z), smoothed. The axis is the local Z."""
    pts = [(r, z) for r, z in profile]
    c = curve(pts, n) if smooth_ else np.asarray(pts, float)
    ins = flat2(np.vstack([c, (c * (-1, 1))[::-1]]))  # mirrored, so the axis isn't an edge
    at = v3(at)
    M = None if rot is None else np.array(rot)[:3, :3]

    def f(p):
        q = p - at
        if M is not None:
            q = q @ M
        return ins(np.hypot(q[:, 0] / squash[0], q[:, 1] / squash[1]), q[:, 2])
    return f


# -- putting fields together ----------------------------------------------------------------------------------------------

def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * h * k / 6


def blend(*fs, k=.05):
    """Melt fields into one. k: how far from the join the clay starts to flow."""
    def f(p):
        d = fs[0](p)
        for g in fs[1:]:
            d = smin(d, g(p), k)
        return d
    return f


def carve(a, b, k=.03):
    return lambda p: -smin(-a(p), b(p), k)


def both(a, b, k=.0):
    """Only where the two overlap."""
    return lambda p: -smin(-a(p), -b(p), k)


def grow(f, r):
    if callable(r):
        return lambda p: f(p) - r(p)
    return lambda p: f(p) - r


def mirror(f, k=0.0):
    """The same on both sides (x)."""
    def g(p):
        q = p.copy()
        q[:, 0] = np.abs(q[:, 0])
        d = f(q)
        if k:
            q[:, 0] = -q[:, 0]
            d = smin(d, f(q), k)
        return d
    return g


def moved(f, M):
    inv = np.linalg.inv(np.array(M))
    return lambda p: f(p @ inv[:3, :3].T + inv[:3, 3])


def gradient(f, p, e=2e-3):
    g = np.empty_like(p)
    for i in range(3):
        d = np.zeros(3)
        d[i] = e
        g[:, i] = f(p + d) - f(p - d)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


# -- from field to mesh ---------------------------------------------------------------------------------------------------

def _chunks(f, p, n=200000):
    return np.concatenate([f(p[i:i + n]) for i in range(0, len(p), n)])


def bounds(f, lo, hi, n=36):
    """Tighten a rough box round the surface."""
    lo, hi = v3(lo), v3(hi)
    ax = [np.linspace(a, b, n) for a, b in zip(lo, hi)]
    g = np.stack(np.meshgrid(*ax, indexing="ij"), -1).reshape(-1, 3)
    step = (hi - lo) / (n - 1)
    near = _chunks(f, g) < np.linalg.norm(step)
    if not near.any():
        raise ValueError("nothing there")
    return np.maximum(lo, g[near].min(0) - step), np.minimum(hi, g[near].max(0) + step)


def skin(f, voxel, box_=((-3, -4, -2), (3, 4, 3))):
    """Surface nets: one vertex per crossed cell, then pulled exactly onto the surface."""
    lo, hi = bounds(f, *box_)
    n = np.maximum(np.ceil((hi - lo) / voxel).astype(int) + 1, 3)
    ax = [lo[i] + np.arange(n[i]) * voxel for i in range(3)]
    g = np.stack(np.meshgrid(*ax, indexing="ij"), -1).reshape(-1, 3)
    d = _chunks(f, g).reshape(n)
    s = d < 0
    corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    count = sum(s[i:n[0] - 1 + i, j:n[1] - 1 + j, k:n[2] - 1 + k].astype(int) for i, j, k in corners)
    cells = np.argwhere((count > 0) & (count < 8))
    index = np.full(n, -1)
    index[tuple(cells.T)] = np.arange(len(cells))
    acc, num = np.zeros((len(cells), 3)), np.zeros(len(cells))
    for a in corners:
        for q in range(3):
            if a[q]:
                continue
            b = list(a)
            b[q] = 1
            da, db = d[tuple((cells + a).T)], d[tuple((cells + b).T)]
            hit = (da < 0) != (db < 0)
            t = np.where(hit, da / np.where(hit, da - db, 1), 0)
            pt = np.tile(np.array(a, float), (len(cells), 1))
            pt[:, q] = t
            acc[hit] += pt[hit]
            num[hit] += 1
    v = lo + (cells + acc / num[:, None]) * voxel
    faces = []
    for q in range(3):
        u, w = (q + 1) % 3, (q + 2) % 3
        a = [slice(None)] * 3
        b = [slice(None)] * 3
        a[q], b[q] = slice(0, -1), slice(1, None)
        cross = np.argwhere(s[tuple(a)] != s[tuple(b)])
        cross = cross[(cross[:, u] > 0) & (cross[:, w] > 0)]
        eu, ew = np.eye(3, dtype=int)[u], np.eye(3, dtype=int)[w]
        quad = np.stack([index[tuple((cross - o).T)] for o in (eu + ew, ew, 0 * eu, eu)], 1)
        flip = ~s[tuple(cross.T)]
        quad[flip] = quad[flip][:, ::-1]
        faces.append(quad[(quad >= 0).all(1)])
    faces = np.concatenate(faces)
    v = settle(f, v, 4, voxel)
    for _ in range(3):  # even the net out, then back onto the surface
        near, cnt = np.zeros_like(v), np.zeros(len(v))
        for i in range(4):
            j = (i + 1) % 4
            for a, b in ((i, j), (j, i)):
                np.add.at(near, faces[:, a], v[faces[:, b]])
                np.add.at(cnt, faces[:, a], 1)
        v = settle(f, v * .4 + near / np.maximum(cnt, 1)[:, None] * .6, 2, voxel)
    return v, faces


def settle(f, v, times, limit):
    for _ in range(times):
        d = f(v)
        v = v - gradient(f, v) * np.clip(d, -limit, limit)[:, None]
    return v


def thin(v, t, tris, keep=None):
    """Fewer triangles where the shape is calm (Blender's collapse). keep: vertices on a colour border, left alone."""
    if not tris or tris >= len(t):
        return v, t
    me = bpy.data.meshes.new("thin")
    me.from_pydata(v.tolist(), [], t.tolist())
    ob = bpy.data.objects.new("thin", me)
    bpy.context.scene.collection.objects.link(ob)
    m = ob.modifiers.new("Thin", "DECIMATE")
    m.ratio = tris / len(t)
    if keep is not None and keep.any():
        g = ob.vertex_groups.new(name="free")
        g.add(np.nonzero(~keep)[0].tolist(), 1.0, "REPLACE")
        m.vertex_group, m.vertex_group_factor = "free", 1000.0
    out = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    out.calc_loop_triangles()
    nv = np.array([p.co[:] for p in out.vertices])
    nf = np.array([q.vertices[:] for q in out.loop_triangles])
    ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh_clear()
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    return nv, nf


def cut(f, v, t, line, snap=.22):
    """Split triangles along line(p) = 0, so a colour can change exactly there. Points close to the line slide onto it."""
    s = line(v)
    for _ in range(2):  # slide the near ones over
        e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
        a, b = s[e[:, 0]], s[e[:, 1]]
        hit = (a * b < 0)
        q = a[hit] / (a[hit] - b[hit])
        eh = e[hit]
        for idx, other, frac in ((eh[:, 0], eh[:, 1], q), (eh[:, 1], eh[:, 0], 1 - q)):
            close = frac < snap
            i, first = np.unique(idx[close], return_index=True)
            v[i] = v[i] + (v[other[close][first]] - v[i]) * frac[close][first][:, None]
            s[i] = 0.0
        if f is not None:
            v = settle(f, v, 1, .02)
        z = s == 0.0
        s = line(v)
        s[z] = 0.0
    new, verts, out = {}, list(v), []

    def mid(i, j):
        key = (min(i, j), max(i, j))
        if key not in new:
            q = s[i] / (s[i] - s[j])
            new[key] = len(verts)
            verts.append(v[i] + (v[j] - v[i]) * q)
        return new[key]

    sgn = np.sign(s)[t]
    split = (sgn.max(1) > 0) & (sgn.min(1) < 0)
    out = [tuple(q) for q in t[~split]]
    for a, b, c in t[split]:
        sg = [0 if s[i] == 0 else (1 if s[i] > 0 else -1) for i in (a, b, c)]
        tri = [a, b, c]
        if 0 in sg:
            k = sg.index(0)
            p, q, r = tri[k], tri[(k + 1) % 3], tri[(k + 2) % 3]
            m = mid(q, r)
            out += [(p, q, m), (p, m, r)]
        else:
            k = next(i for i in range(3) if sg[i] != sg[(i + 1) % 3] and sg[i] != sg[(i + 2) % 3])
            p, q, r = tri[k], tri[(k + 1) % 3], tri[(k + 2) % 3]
            m, n = mid(p, q), mid(p, r)
            out += [(p, m, n), (m, q, r), (m, r, n)]
    verts = np.array(verts)
    if f is not None and len(verts) > len(v):
        verts[len(v):] = settle(f, verts[len(v):], 2, .02)
    return verts, np.array(out)


def rims(v, t):
    """The open edges of a mesh, as closed loops of points."""
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    seen = {(a, b) for a, b in e.tolist()}
    after = {a: b for a, b in seen if (b, a) not in seen}
    out = []
    while after:
        a, b = after.popitem()
        loop = [a]
        while b in after:
            loop.append(b)
            b = after.pop(b)
        if b == a or len(loop) > 8:
            out.append(v[loop + ([b] if b != a else [])])
    return out


def evened(loop, n, soften=3):
    """A closed loop as n evenly spaced points, with the wobble taken out."""
    p = np.vstack([loop, loop[:1]])
    at = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    fine = np.stack([np.interp(np.linspace(0, at[-1], n * 4, endpoint=False), at, p[:, i]) for i in range(3)], 1)
    for _ in range(soften):
        fine = (np.roll(fine, 1, 0) + 2 * fine + np.roll(fine, -1, 0)) / 4
    return fine[::4]


class Paint:
    """A layer of colour where field(p) < 0. soft: 0 cuts a clean border; more fades over that many metres. amount: 0..1."""

    def __init__(self, color, where, soft=0.0, amount=1.0, wet=None):
        self.color, self.where, self.soft, self.amount, self.wet = color, where, soft, amount, wet


class Clay:
    def __init__(self):
        self.v, self.n, self.t, self.c, self.a, self.w, self.ghosts = [], [], [], [], [], [], []  # c, a: per triangle corner
        self.count = 0
        self.fields = []

    # -- adding parts
    def push(self, v, n, t, c, a, weight, ghost=False):
        self.ghosts.append(np.full(len(t), ghost))
        t = np.asarray(t)
        self.v.append(v)
        self.n.append(n)
        self.t.append(t + self.count)
        self.c.append(np.broadcast_to(c, (len(t), 3, 3)).copy() if np.ndim(c) < 3 else c)
        self.a.append(np.broadcast_to(a, (len(t), 3)).copy())
        if weight is None:
            weight = "still"
        w = weight(v) if callable(weight) else {weight: np.ones(len(v))}
        self.w.append(w)
        self.count += len(v)

    def add(self, f, voxel, color, tris=0, paint=(), weight=None, wet=PLAIN, box_=((-3, -4, -2), (3, 4, 3)), hide=None, normal=None):
        """Skin a field and paint it. hide: a field; triangles wholly inside it are dropped (nobody sees them).
        normal: a smoother field to take the shading from."""
        v, q = skin(f, voxel, box_)
        t = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        hard = [layer.where for layer in paint if layer.soft == 0]
        for where in hard:  # borders first, on the fine mesh, then thin round them
            v, t = cut(f, v, t, where)
        if hide is not None:
            t = t[~(hide(v) < 0)[t].all(1)]
            used, inv = np.unique(t, return_inverse=True)
            v, t = v[used], inv.reshape(-1, 3)
        keep = np.zeros(len(v), bool)
        for where in hard:
            keep |= np.abs(where(v)) < voxel * .02
        v, t = thin(v, t, tris, keep)
        v = settle(f, v, 2, voxel * .5)
        for where in hard:  # thinning nudges the borders: put them back exactly
            v, t = cut(f, v, t, where, .3)
        used, inv = np.unique(t, return_inverse=True)
        v, t = v[used], inv.reshape(-1, 3)
        n = gradient(normal or f, v)
        # Drop slivers.
        area = np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1)
        t = t[area > 1e-9]
        cen = v[t].mean(1)
        c = np.tile(rgb(color), (len(t), 3, 1))
        a = np.full((len(t), 3), float(wet))
        for layer in paint:
            col = layer.color(v[t].reshape(-1, 3)).reshape(-1, 3, 3) if callable(layer.color) else rgb(layer.color)
            if layer.soft == 0:
                k = np.repeat((layer.where(cen) < 0).astype(float)[:, None], 3, 1)
            else:
                k = 1 - smooth(-layer.soft / 2, layer.soft / 2, layer.where(v))[t]
            k = k * layer.amount
            c = c * (1 - k[..., None]) + col * k[..., None]
            if layer.wet is not None:
                a = a * (1 - k) + layer.wet * k
        self.fields.append(f)
        self.push(v, n, t, c, a, weight)
        return f

    def shell(self, f, region, voxel, color, tris=0, paint=(), weight=None, wet=PLAIN, edge=None, edge_r=(.016, .012), step=.052, box_=((-3, -4, -2), (3, 4, 3))):
        """Cloth: the skin of a field where region < 0, open at the edge, which is finished with an exact rolled hem
        (edge = its colour, edge_r = half its width and half its thickness)."""
        v, q = skin(f, voxel, box_)
        t = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        v, t = cut(f, v, t, region)
        t = t[region(v[t].mean(1)) < 0]
        used, inv = np.unique(t, return_inverse=True)
        v, t = v[used], inv.reshape(-1, 3)
        loops = rims(v, t)
        hard = [layer.where for layer in paint if layer.soft == 0]
        for where in hard:
            v, t = cut(f, v, t, where)
        keep = np.abs(region(v)) < voxel * .02
        for where in hard:
            keep |= np.abs(where(v)) < voxel * .02
        v, t = thin(v, t, tris, keep)
        v = settle(f, v, 2, voxel * .5)
        for where in hard:
            v, t = cut(f, v, t, where, .3)
        used, inv = np.unique(t, return_inverse=True)
        v, t = v[used], inv.reshape(-1, 3)
        cen = v[t].mean(1)
        c, a = np.tile(rgb(color), (len(t), 3, 1)), np.full((len(t), 3), float(wet))
        for layer in paint:
            k = np.repeat((layer.where(cen) < 0).astype(float)[:, None], 3, 1) if layer.soft == 0 else (1 - smooth(-layer.soft / 2, layer.soft / 2, layer.where(v))[t])
            k = k * layer.amount
            c = c * (1 - k[..., None]) + rgb(layer.color) * k[..., None]
            if layer.wet is not None:
                a = a * (1 - k) + layer.wet * k
        self.push(v, gradient(f, v), t, c, a, weight)
        if edge:
            for loop in loops:
                size = np.linalg.norm(loop - np.roll(loop, 1, 0), axis=1).sum()
                if size < .15:
                    continue
                pts = evened(loop, max(10, int(size / step)))
                pts = settle(f, pts, 3, .03)
                self.band(pts, gradient(f, pts), edge, weight, edge_r[0], edge_r[1], sides=6, closed=True, wet=wet)

    def band(self, pts, nrm, color, weight=None, wide=.03, thick=.012, sides=8, closed=False, wet=PLAIN, square=2.0):
        """An exact strap or hem along points with a given outward direction. wide, thick: half sizes (wide may be a list).
        square: 2 = oval, 4 = a flat strap with round edges. color: one, or a list with one per step."""
        p, nrm = np.asarray(pts, float), np.asarray(nrm, float)
        d = np.roll(p, -1, 0) - np.roll(p, 1, 0) if closed else np.gradient(p, axis=0)
        d /= np.linalg.norm(d, axis=1, keepdims=True)
        nrm = nrm - np.einsum("ij,ij->i", nrm, d)[:, None] * d
        nrm /= np.linalg.norm(nrm, axis=1, keepdims=True)
        across = np.cross(d, nrm)
        wide = np.broadcast_to(np.asarray(wide, float), (len(p),))[:, None, None]
        ph = 2 * np.pi * (np.arange(sides) + .5) / sides
        cu, cv = np.sign(np.cos(ph)) * np.abs(np.cos(ph)) ** (2 / square), np.sign(np.sin(ph)) * np.abs(np.sin(ph)) ** (2 / square)
        nu, nv = np.sign(cu) * np.abs(cu) ** (square - 1), np.sign(cv) * np.abs(cv) ** (square - 1)
        v = p[:, None] + across[:, None] * cu[None, :, None] * wide + nrm[:, None] * cv[None, :, None] * thick
        n = across[:, None] * nu[None, :, None] / wide + nrm[:, None] * nv[None, :, None] / thick
        v, n = v.reshape(-1, 3), n.reshape(-1, 3)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        m, t = len(p), []
        for i in range(m if closed else m - 1):
            j = (i + 1) % m
            for s_ in range(sides):
                e = (s_ + 1) % sides
                a, b, c, g = i * sides + s_, i * sides + e, j * sides + e, j * sides + s_
                t += [(a, g, c), (a, c, b)]
        many = isinstance(color, list)
        cols = np.array([rgb(color[i % len(color)]) for i in range(m if closed else m - 1) for _ in range(sides * 2)]) if many else None
        if not closed:  # flat ends
            for at, i in ((0, 0), (len(v), m - 1)):
                b, face = len(v), (-d[0] if i == 0 else d[-1])
                v = np.vstack([v, v[i * sides:(i + 1) * sides]])
                n = np.vstack([n, np.tile(face, (sides, 1))])
                t += [(b, b + s_, b + s_ + 1) if i else (b, b + s_ + 1, b + s_) for s_ in range(1, sides - 1)]
                if many:
                    cols = np.vstack([cols, np.tile(rgb(color[0] if i == 0 else color[(m - 2) % len(color)]), (sides - 2, 1))])
        t = np.array(t)
        fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        wrong = np.einsum("ij,ij->i", fn, n[t[:, 0]]) < 0
        t[wrong] = t[wrong][:, ::-1]
        self.push(v, n, t, np.repeat(cols[:, None], 3, 1) if many else rgb(color), wet, weight)

    def dot(self, at, r, color, weight=None, seg=16, rings=10, rot=None, wet=PLAIN, keep=None, ghost=False):
        """An exact little ellipsoid (eyes, buttons). keep: fn(directions) -> bool leaves part of it.
        ghost: blocks no light in the bake (eyelids, which are tucked away most of the time)."""
        r = np.broadcast_to(v3(r), (3,)).astype(float)
        R = np.eye(3) if rot is None else np.array(rot)[:3, :3]
        th = np.pi * np.arange(1, rings) / rings
        ph = 2 * np.pi * np.arange(seg) / seg
        d = np.vstack([[0, 0, 1], np.stack([np.outer(np.sin(th), np.cos(ph)), np.outer(np.sin(th), np.sin(ph)), np.outer(np.cos(th), np.ones(seg))], -1).reshape(-1, 3), [0, 0, -1]])
        t = [(0, 1 + s, 1 + (s + 1) % seg) for s in range(seg)]
        for q in range(rings - 2):
            for s in range(seg):
                i, j, k, m = 1 + q * seg + s, 1 + (q + 1) * seg + s, 1 + (q + 1) * seg + (s + 1) % seg, 1 + q * seg + (s + 1) % seg
                t += [(i, j, k), (i, k, m)]
        last = len(d) - 1
        t += [(last, last - seg + (s + 1) % seg, last - seg + s) for s in range(seg)]
        t = np.array(t)
        if keep is not None:
            ok = keep(d)
            t = t[ok[t].all(1)]
            used, inv = np.unique(t, return_inverse=True)
            d, t = d[used], inv.reshape(-1, 3)
        n = d / r
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        self.push(v3(at) + (d * r) @ R.T, n @ R.T, t, rgb(color), wet, weight, ghost)

    def turned(self, prof, color, weight=None, seg=12, at=(0, 0, 0), rot=None, wet=PLAIN, squash=(1, 1)):
        """A turned part (tooth, peg, pole): profile (radius, z) from bottom to top; exact and cheap. color may be a list, one per band."""
        R = np.eye(3) if rot is None else np.array(rot)[:3, :3]
        p = np.asarray(prof, float)
        ph = 2 * np.pi * np.arange(seg) / seg
        tan = np.gradient(p, axis=0)
        nr, nz = tan[:, 1], -tan[:, 0]
        v = np.stack([np.outer(p[:, 0], np.cos(ph)) * squash[0], np.outer(p[:, 0], np.sin(ph)) * squash[1], np.outer(p[:, 1], np.ones(seg))], -1).reshape(-1, 3)
        n = np.stack([np.outer(nr, np.cos(ph)) / squash[0], np.outer(nr, np.sin(ph)) / squash[1], np.outer(nz, np.ones(seg))], -1).reshape(-1, 3)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        t, cols = [], []
        many = isinstance(color, (list, tuple)) and isinstance(color[0], str)
        for i in range(len(p) - 1):
            for s in range(seg):
                a, b, c, d = i * seg + s, i * seg + (s + 1) % seg, (i + 1) * seg + (s + 1) % seg, (i + 1) * seg + s
                for tri in ((a, b, c), (a, c, d)):
                    t.append(tri)
                    cols.append(rgb(color[i] if many else color))
        t, cols = np.array(t), np.array(cols)
        area = np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1)
        t, cols = t[area > 1e-10], cols[area > 1e-10]
        self.push(v3(at) + v @ R.T, n @ R.T, t, np.repeat(cols[:, None], 3, 1), wet, weight)

    def pipe(self, pts, color, weight=None, sides=8, n=12, wet=PLAIN, flat=1.0, up=(0, 0, 1), caps=True):
        """An exact soft tube along a curve through [(position, radius)], with round ends. flat squashes it across `up`.
        color may be fn(t 0..1) -> colour."""
        c = curve([list(p) + [r] for p, r in pts], n) if len(pts) > 2 or n > len(pts) else np.array([list(p) + [r] for p, r in pts], float)
        if caps:
            for end in (0, -1):
                p, q = c[end], c[1 if end == 0 else -2]
                d = p[:3] - q[:3]
                d = d / np.linalg.norm(d)
                extra = [np.append(p[:3] + d * p[3] * math.sin(a), p[3] * max(math.cos(a), .02)) for a in (.7, 1.25, math.pi / 2)]
                c = np.vstack([extra[::-1], c]) if end == 0 else np.vstack([c, extra])
        d = np.gradient(c[:, :3], axis=0)
        d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
        ref = v3(up)
        side = np.cross(d, ref)
        bad = np.linalg.norm(side, axis=1) < .15
        side[bad] = np.cross(d[bad], (0, 1, 0) if abs(ref[1]) < .8 else (1, 0, 0))
        for i in range(1, len(side)):  # no twist
            if side[i] @ side[i - 1] < 0:
                side[i] = -side[i]
        side /= np.linalg.norm(side, axis=1, keepdims=True)
        deep = np.cross(side, d)
        ph = 2 * np.pi * (np.arange(sides) + .5) / sides
        off = side[:, None] * np.cos(ph)[None, :, None] + deep[:, None] * np.sin(ph)[None, :, None] * flat
        v = (c[:, None, :3] + off * c[:, None, 3:4]).reshape(-1, 3)
        nn = side[:, None] * np.cos(ph)[None, :, None] + deep[:, None] * np.sin(ph)[None, :, None] / flat
        slope = np.gradient(c[:, 3]) / np.maximum(np.linalg.norm(np.gradient(c[:, :3], axis=0), axis=1), 1e-6)
        nn = nn - d[:, None] * np.clip(slope, -6, 6)[:, None, None]
        nn = nn.reshape(-1, 3)
        nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
        t, cols = [], []
        m = len(c)
        for i in range(m - 1):
            col = rgb(color((i + .5) / (m - 1)) if callable(color) else color)
            for s in range(sides):
                a, b, e, g = i * sides + s, i * sides + (s + 1) % sides, (i + 1) * sides + (s + 1) % sides, (i + 1) * sides + s
                t += [(a, g, e), (a, e, b)]
                cols += [col, col]
        t, cols = np.array(t), np.array(cols)
        fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        if (np.einsum("ij,ij->i", fn, nn[t[:, 0]]) < 0).mean() > .5:
            t = t[:, ::-1]
        keep = np.linalg.norm(fn, axis=1) > 1e-10
        self.push(v, nn, t[keep], np.repeat(cols[keep][:, None], 3, 1), wet, weight)

    def sheet(self, fn, nu, nv, color, weight=None, wet=PLAIN, loop=False, back=False, flip=False, tint=None):
        """An exact surface fn(u, v) -> points (u, v in 0..1), nu x nv cells; loop closes it in u. color: a colour, or
        fn(u, v at cell middles) -> colours, one per cell, so stripes and bands have perfect edges. back: also its other side.
        flip: turn it inside out, or a point inside it to face away from.
        tint: (colour, fn(v) -> 0..1) washes softly over all of it."""
        us, vs = np.linspace(0, 1, nu + 1)[:nu if loop else nu + 1], np.linspace(0, 1, nv + 1)
        U, V = [q.ravel() for q in np.meshgrid(us, vs, indexing="ij")]
        e = 1e-3
        p = fn(U, V)
        n = np.cross(fn(U + e, V) - fn(U - e, V), fn(U, V + e) - fn(U, V - e))
        size = np.linalg.norm(n, axis=1, keepdims=True)
        if isinstance(flip, tuple):
            flip = np.einsum("ij,ij->i", p - np.array(flip, float), n).sum() < 0
        n = np.where(size > 1e-12, n / np.maximum(size, 1e-12) * (-1 if flip else 1), [0, 0, 1.0])
        m, t, c = nv + 1, [], []
        for i in range(nu):
            j = (i + 1) % len(us)
            for q in range(nv):
                col = rgb(color((i + .5) / nu, (q + .5) / nv) if callable(color) else color)
                a, b, d, g = i * m + q, j * m + q, j * m + q + 1, i * m + q + 1
                for tri in ((a, b, d), (a, d, g)):
                    t.append(tri[::-1] if flip else tri)
                    c.append(col)
        t, c = np.array(t), np.array(c)
        ok = np.linalg.norm(np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]), axis=1) > 1e-9
        t, c = t[ok], np.repeat(c[ok][:, None], 3, 1)
        if tint:
            w = tint[1](V)[t][..., None]
            c = c * (1 - w) + rgb(tint[0]) * w
        self.push(p, n, t, c, wet, weight)
        if back:
            self.push(p - n * (.004 if back is True else back), -n, t[:, ::-1], c[:, ::-1], wet, weight)

    def decal(self, on, center, normal, outline, color, weight=None, lift=.006, wet=PLAIN, rings=2, up=(0, 1, 0), wrap=True):
        """A flat mark laid on a field's surface (nostrils, freckles, gills): outline in metres round `center`."""
        nrm = v3(normal) / np.linalg.norm(normal)
        u = np.cross(v3(up), nrm)
        u /= np.linalg.norm(u)
        w = np.cross(nrm, u)
        o = np.asarray(outline, float)
        m = len(o)
        flat = np.vstack([[0, 0]] + [o * q for q in np.linspace(1 / rings, 1, rings)]) + 0.0
        flat[0] = o.mean(0)
        flat[1:] = np.vstack([flat[0] + (o - flat[0]) * q for q in np.linspace(1 / rings, 1, rings)])
        p = v3(center) + flat[:, :1] * u + flat[:, 1:] * w
        if wrap:
            for _ in range(6):  # drop straight along the normal, so the mark keeps its shape
                d = on(p)
                p = p - nrm * np.clip(d, -.06, .06)[:, None]
        n = gradient(on, p)
        p = p + n * lift
        t = [(0, 1 + i, 1 + (i + 1) % m) for i in range(m)]
        for r in range(rings - 1):
            for i in range(m):
                a, b, c, e = 1 + r * m + i, 1 + r * m + (i + 1) % m, 1 + (r + 1) * m + (i + 1) % m, 1 + (r + 1) * m + i
                t += [(a, e, c), (a, c, b)]
        t = np.array(t)
        fn = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
        t[np.einsum("ij,ij->i", fn, n[t[:, 0]]) < 0] = t[np.einsum("ij,ij->i", fn, n[t[:, 0]]) < 0][:, ::-1]
        self.push(p, n, t, rgb(color), wet, weight)

    def absorb(self, old, wet=.3):
        """Take over shapes made with lib_character.Sculpt, so that everything is lit in one bake. wet: a number or fn(colours)."""
        v = np.array([p[:] for p in old.v], float)
        t, c = [], []
        for f, col in zip(old.f, old.c):
            for i in range(1, len(f) - 1):
                t.append((f[0], f[i], f[i + 1]))
                c.append(rgb(col))
        t, c = np.array(t), np.array(c)
        fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        n = np.zeros_like(v)
        for i in range(3):
            np.add.at(n, t[:, i], fn)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        bones = {b for w in old.w for b in w}
        w = {b: np.array([q.get(b, 0.0) for q in old.w]) for b in bones}
        a = np.repeat(wet(c)[:, None], 3, 1) if callable(wet) else wet
        self.push(v, n, t, np.repeat(c[:, None], 3, 1), a, lambda _v: w)

    # -- the finished mesh
    def finish(self, name, shade=.55, cool=1.0, around=(), pose=None, samples=96, reach=0.0, bounce=1.0, uv="rest", loose=None):
        """Join the parts, bake the soft light into the vertices, bind to bones.
        shade: how deep the baked light goes. around: other Clays that block light too. pose: fn(v, weights) -> v, how the
        body is held while baking (arms out, so armpits don't go black). bounce: how much colour neighbours throw."""
        v, n, t, a, weights = np.vstack(self.v), np.vstack(self.n), np.vstack(self.t), np.vstack(self.a), self.weights()
        c = self.lit(shade, cool, around, pose, samples, reach, bounce) if shade > 0 else np.vstack(self.c)
        me = bpy.data.meshes.new(name)
        me.from_pydata(v.tolist(), [], t.tolist())
        me.shade_smooth()
        attr = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        attr.data.foreach_set("color", np.concatenate([c, a[..., None]], -1).ravel().astype(np.float32))
        me.color_attributes.active_color = attr
        layer = me.uv_layers.new(name="Rest")  # rest position (across, up): the shader prints swimsuit patterns with it
        q = v[t].reshape(-1, 3)
        if uv == "loose":  # islands and seaweed: how freely a point sways
            lw = weights.get("loose", np.zeros(len(v)))[t].ravel()
            glow = weights.get("glow", np.zeros(len(v)))[t].ravel()  # lit windows and lamps (vista.gdshader)
            layer.data.foreach_set("uv", np.column_stack([lw, 1 - glow]).ravel().astype(np.float32))
        else:
            layer.data.foreach_set("uv", np.column_stack([q[:, 0], 1 - q[:, 2]]).ravel().astype(np.float32))
        me.normals_split_custom_set_from_vertices(n.tolist())
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        for bone in sorted(weights):
            w = weights[bone]
            g = ob.vertex_groups.new(name=bone)
            for i in np.nonzero(w > .002)[0]:
                g.add([int(i)], float(w[i]), "REPLACE")
        me.materials.append(vertex_paint())
        print(f"TRIS {name} {len(t)}")
        return ob

    def lit(self, shade=.55, cool=1.0, around=(), pose=None, samples=96, reach=0.0, bounce=1.0):
        """The colours with the baked light in them, one per triangle corner."""
        t, c = np.vstack(self.t), np.vstack(self.c)
        way = os.environ.get("LIGHT", "C")  # the lighting test: A the old short-range estimate, B a bake without colour, C this
        light = estimate(self, around) if way == "A" else bake_light(self, around, pose, samples, reach)
        if way == "B":
            light = np.repeat((light @ np.array([.3, .5, .2]))[:, None], 3, 1)
        lum = light @ np.array([.3, .5, .2])
        tint = np.clip(light / np.maximum(lum, 1e-3)[:, None], .6, 1.6)
        k = 1 - shade * (1 - np.clip(lum, 0, 1))
        if _zoned(c):
            return c * k[t][..., None]
        col = np.stack([k ** (1 + .12 * cool), k ** (1 + .05 * cool), k ** max(.2, 1 - .15 * cool)], -1)
        deep = np.clip((1 - lum) * bounce, 0, 1)[:, None]
        return c * (col * (1 + (tint - 1) * deep * .8))[t]

    def weights(self):
        out, at = {}, 0
        for v, w in zip(self.v, self.w):
            for b, x in w.items():
                out.setdefault(b, np.zeros(self.count))[at:at + len(v)] = x
            at += len(v)
        return out


def _zoned(c):
    """Painted in recolour zones: every corner is a mix of A, B and C."""
    return bool(np.allclose(c.reshape(-1, 3).sum(1), 1, atol=1e-3))


# -- light ----------------------------------------------------------------------------------------------------------------

def estimate(clay, around=(), reach=.45):
    """The first kit's shadow: 24 short rays per vertex. Kept only for the lighting test (docs/art/ART_DECISIONS.md)."""
    v, n = np.vstack(clay.v), np.vstack(clay.n)
    tv, tt, base = [], [], 0
    for o in [clay, *around]:
        tv += np.vstack(o.v).tolist()
        tt += (np.vstack(o.t)[~np.concatenate(o.ghosts)] + base).tolist()
        base += o.count
    tree = BVHTree.FromPolygons(tv, tt)
    i = np.arange(24) + .5
    z, a = np.sqrt(1 - i / 24 * .94), i * 2.39996
    fan = np.stack([np.cos(a) * np.sqrt(1 - z * z), np.sin(a) * np.sqrt(1 - z * z), z], 1)
    out = np.ones(len(v))
    for q in range(len(v)):
        rays = fan @ np.array(look_at(n[q])).T
        out[q] = 1 - sum(tree.ray_cast(Vector(v[q] + n[q] * .012), Vector(r), reach)[0] is not None for r in rays) / 24
    return np.repeat(out[:, None], 3, 1)


def bake_light(clay, around=(), pose=None, samples=96, reach=0.0):
    """What a white sky sends to each vertex, blocked by the shape itself and coloured by what it bounces off: 1 = open.
    A real Cycles bake (direct and indirect diffuse light). Sun, sky colour and rim are the shader's job, so not in here."""
    v, n, t = np.vstack(clay.v), np.vstack(clay.n), np.vstack(clay.t)
    c = np.vstack(clay.c)
    if _zoned(c):
        c = np.tile(np.array([.62, .5, .42]), (len(t), 3, 1))
    if pose is not None:
        v, n = pose(v, n, clay.weights())
    scene = bpy.context.scene
    made = []

    def mesh(name, v, n, t, c):
        me = bpy.data.meshes.new(name)
        me.from_pydata(v.tolist(), [], t.tolist())
        me.shade_smooth()
        at = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        at.data.foreach_set("color", np.concatenate([np.clip(c, 0, .9), np.ones(c.shape[:2] + (1,))], -1).ravel().astype(np.float32))
        me.normals_split_custom_set_from_vertices(n.tolist())
        ob = bpy.data.objects.new(name, me)
        scene.collection.objects.link(ob)
        me.materials.append(vertex_paint())
        made.append(ob)
        return ob

    solid = ~np.concatenate(clay.ghosts)
    ob = mesh("bake", v, n, t[solid], c[solid])
    seen = np.zeros(len(v), bool)
    seen[t[solid]] = True
    for i, o in enumerate(around):
        ov, on = np.vstack(o.v), np.vstack(o.n)
        if pose is not None:
            ov, on = pose(ov, on, o.weights())
        oc = np.vstack(o.c)
        if _zoned(oc):
            oc = np.tile(np.array([.62, .5, .42]), (len(oc), 3, 1))
        on_ = ~np.concatenate(o.ghosts)
        mesh(f"around{i}", ov, on, np.vstack(o.t)[on_], oc[on_])
    hidden = [o for o in scene.objects if o not in made and not o.hide_render]
    for o in hidden:
        o.hide_render = True
    out_attr = ob.data.color_attributes.new("Light", "FLOAT_COLOR", "POINT")
    ob.data.color_attributes.active_color = out_attr
    ob.data.color_attributes.render_color_index = 1
    world = bpy.data.worlds.new("bake")
    world.use_nodes = True
    bg = next(q for q in world.node_tree.nodes if q.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (1, 1, 1, 1), 1.0
    old, scene.world = scene.world, world
    engine = scene.render.engine
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = scene.cycles.diffuse_bounces = 3
    scene.render.bake.target = "VERTEX_COLORS"
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, target="VERTEX_COLORS")
    raw = np.zeros(len(v) * 4, np.float32)
    ob.data.color_attributes["Light"].data.foreach_get("color", raw)
    light = raw.reshape(-1, 4)[:, :3].astype(float)
    # A vertex buried in a neighbouring part sees nothing: give it what the visible ones beside it see.
    tree_v, tree_t, base = [], [], 0
    for o in made:
        tree_v += [p.co[:] for p in o.data.vertices]
        tree_t += [[base + q for q in f.vertices] for f in o.data.polygons]
        base += len(o.data.vertices)
    tree = BVHTree.FromPolygons(tree_v, tree_t)
    light[~seen] = 1.0
    dark = np.nonzero(light.mean(1) < .10)[0]
    buried = np.zeros(len(v), bool)
    for i in dark:
        p, d = Vector(v[i] + n[i] * .004), Vector(n[i])
        hit = tree.ray_cast(p, d)
        buried[i] = hit[0] is not None and hit[1].dot(d) > 0
    e = np.unique(np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1), axis=0)

    def spread(x, w):
        acc, cnt = x * w[:, None], w.copy()
        for i, j in ((0, 1), (1, 0)):
            np.add.at(acc, e[:, i], x[e[:, j]] * w[e[:, j], None])
            np.add.at(cnt, e[:, i], w[e[:, j]])
        return acc / np.maximum(cnt, 1e-6)[:, None], cnt
    known = (~buried).astype(float)
    for _ in range(6):
        fill, cnt = spread(light, known)
        light = np.where((known == 0)[:, None], fill, light)
        known = np.where((known == 0) & (cnt > 0), 1.0, known)
    for _ in range(2):  # take the noise out
        light, _c = spread(light, np.ones(len(v)))
    scene.world, scene.render.engine = old, engine
    for o in made:
        me = o.data
        bpy.data.objects.remove(o)
        bpy.data.meshes.remove(me)
    bpy.data.worlds.remove(world)
    for o in hidden:
        o.hide_render = False
    return np.clip(light, 0, 1.2)


def vertex_paint():
    mat = bpy.data.materials.get("character")
    if mat:
        return mat
    mat = bpy.data.materials.new("character")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = next(q for q in nodes if q.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.8
    att = nodes.new("ShaderNodeVertexColor")
    att.layer_name = "Col"
    mat.node_tree.links.new(att.outputs["Color"], bsdf.inputs["Base Color"])
    mat.use_backface_culling = True
    return mat


def look_at(d, up=(0, 0, 1)):
    """Rotation whose local Z points along d."""
    z = Vector(d).normalized()
    x = Vector(up).cross(z)
    x = x.normalized() if x.length > 1e-3 else Vector((1, 0, 0))
    return Matrix((x, z.cross(x), z)).transposed()


def frame(at, u, v):
    """Matrix from (u, v, w): two directions in the model, the third across them."""
    u, v = Vector(u).normalized(), Vector(v).normalized()
    w = u.cross(v)
    m = Matrix((u, v, w)).transposed().to_4x4()
    m.translation = Vector(at)
    return m
