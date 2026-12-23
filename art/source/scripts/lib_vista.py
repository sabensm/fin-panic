"""Scenery for the title screens (build_beaches.py): hills, cliffs, trees, boats, little buildings. Seen from one camera low
over the water, so nothing has a back. Placed the way that camera sees it: `spot(degrees to the right, metres away)`.
In Blender the camera stands at (0, 4.3) and looks along -Y; its right is -X."""
import math
import random

import numpy as np
from mathutils import Matrix, Vector

import lib_props as K
import lib_sculpt as C
import lib_style as S

P, WHITE = S.PALETTE, "#FFFFFF"
EYE_Y = 4.3  # Postcard.EYE


def spot(deg, far, z=0.0):
    a = math.radians(deg)
    return Vector((-math.sin(a) * far, EYE_Y - math.cos(a) * far, z))


def tall(deg, far):
    """How high something is that reaches `deg` above the horizon from `far` m."""
    return math.tan(math.radians(deg)) * far


def mix(a, b, t):
    """Colours, blended per point."""
    a, b = (np.asarray(C.rgb(q) if isinstance(q, str) else q, float) for q in (a, b))
    t = np.clip(np.asarray(t, float), 0, 1)[:, None]
    return a * (1 - t) + b * t


def waves(x, y, seed, size=1.0):
    """Soft bumps, about -1..1."""
    r = random.Random(seed)
    out = 0
    for i in range(6):
        a, f = r.uniform(0, 6.28), (1 + .55 * i) / size
        out = out + np.sin((x * math.cos(a) + y * math.sin(a)) * f + r.uniform(0, 6.28)) / (1 + .6 * i)
    return out / 2.6


def land(k, fn, nu, nv, paint, wet=.12, weight=None, turn=False):
    """A surface fn(u, v) -> points, coloured by paint(points, normals) -> colours, soft from vertex to vertex."""
    U, V = [q.ravel() for q in np.meshgrid(np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1), indexing="ij")]
    e = 2e-3
    p = fn(U, V)
    n = np.cross(fn(U + e, V) - fn(U - e, V), fn(U, V + e) - fn(U, V - e))
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    flip = n[:, 2].sum() < 0
    n = -n if flip else n
    t = []
    for i in range(nu):
        for q in range(nv):
            a, b, c, d = i * (nv + 1) + q, (i + 1) * (nv + 1) + q, (i + 1) * (nv + 1) + q + 1, i * (nv + 1) + q + 1
            t += [(a, c, b), (a, d, c)] if flip else [(a, b, c), (a, c, d)]
    t = np.array(t)
    ok = np.linalg.norm(np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]), axis=1) > 1e-9
    t = t[ok]
    k.push(p, n, t, paint(p, n)[t], wet, weight)


def ridge(k, crest, far, deep, paint, nu=48, nv=12, seed=1, bumps=.10, size=9.0, steep=.6, shore=0.0):
    """A hill or mountain seen as a skyline. crest: [(degrees right, degrees up)...], joined smoothly. far: how far its foot
    is; deep: from foot to crest (m). steep: under 1 = cliffs that ease off at the top, over 1 = slopes that rise to a peak."""
    crest = sorted(crest)
    table = C.pchip([c[0] for c in crest], [c[1] for c in crest])
    up = lambda d: table(d)[:, 0]
    d0, d1 = crest[0][0], crest[-1][0]

    def fn(u, v):
        d = np.radians(d0 + (d1 - d0) * u)
        q = np.clip(v / .86, 0, 1)
        back = np.clip((v - .86) / .14, 0, 1)
        dist = far + deep * q + deep * .25 * back
        h = np.tan(np.radians(np.maximum(up(np.degrees(d)), 0))) * (far + deep)
        x, y = -np.sin(d) * dist, EYE_Y - np.cos(d) * dist
        z = h * np.sin(q * np.pi / 2) ** (2 * steep) * (1 - .16 * back)
        z = z * (1 + bumps * waves(x, y, seed, size) * np.sin(np.pi * np.clip(q, 0, 1)) ** .7)
        return np.stack([x, y, z - .6 + shore], 1)
    land(k, fn, nu, nv, lambda p, n: paint(p, n), wet=.10)
    return lambda deg: math.tan(math.radians(max(0, float(up(np.array([deg]))[0])))) * (far + deep) - .6


def blobs(k, spots, dark, light, seed=1, seg=8, rings=5, sway=.0):
    """Treetops: fat round heads, sunlit on top. spots: (x, y, z, radius)."""
    r = random.Random(seed)
    for x, y, z, s in spots:
        first = len(k.v)
        k.dot((x, y, z), (s, s * .95, s * r.uniform(.78, .95)), dark, None, seg=seg, rings=rings, rot=Matrix.Rotation(r.uniform(0, 6), 3, "Z"), wet=.12, keep=lambda d: d[:, 2] > -.75)
        up = (k.v[-1][:, 2] - z) / s
        k.c[-1] = mix(dark, light, C.smooth(-.1, .85, up))[k.t[-1] - (k.count - len(k.v[-1]))]
        if sway:
            k.sway(first, lambda p: np.full(len(p), sway))


def paint_soft(k, first, fn):
    """Recolour everything made since part `first`: fn(points, normals, colours at points) -> colours."""
    at = sum(len(v) for v in k.v[:first])
    for i in range(first, len(k.v)):
        t = k.t[i] - at
        k.c[i] = fn(k.v[i][t].reshape(-1, 3), k.n[i][t].reshape(-1, 3), k.c[i].reshape(-1, 3)).reshape(-1, 3, 3)
        at += len(k.v[i])


def glow(k, first, amount=1.0):
    """Lit from inside: the shader adds light, more the later the hour."""
    for i in range(first, len(k.v)):
        n = len(k.v[i])
        k.w[i] = {**{b: w for b, w in k.w[i].items() if b == "loose"}, "glow": np.full(n, amount), "still": np.ones(n)}


# -- little things far away -----------------------------------------------------------------------------------------------

def hut(k, at, yaw, size, col, roof):
    """A striped wooden beach hut: door in the gable, a step, fat boards."""
    with k.at(at, yaw, size):
        def walls(u, v):  # a rounded box, open below
            a = u * 2 * np.pi + np.pi / 4
            q = np.maximum(np.abs(np.cos(a)) ** .22 * np.sign(np.cos(a)), -2), np.abs(np.sin(a)) ** .22 * np.sign(np.sin(a))
            return np.stack([q[0] * .62, q[1] * .70, .12 + v * 1.45], 1)
        k.sheet(walls, 32, 1, lambda u, v: WHITE if int(u * 32) % 2 else col, None, wet=.2, loop=True, flip=(0, 0, .8))
        k.add(C.slab([(-.62, 1.5), (.62, 1.5), (0, 2.22)], C.frame((0, .69, 0), (1, 0, 0), (0, 0, 1)), .05, .05), .06, col, 60, [], None, wet=.2, box_=((-1, .4, 1.2), (1, 1, 2.6)))
        for s in (-1, 1):
            k.add(C.slab([(-.06, -.88), (1.02, -.88), (1.02, .88), (-.06, .88)], C.frame((0, 0, 2.36), (s * .72, 0, -.69), (0, 1, 0)), .085, .08), .07, roof, 90, [], None, wet=.3, box_=((-1.2, -1.2, 1.2), (1.2, 1.2, 2.8)))
        k.add(C.slab([(-.26, .14), (.26, .14), (.26, 1.12), (0, 1.34), (-.26, 1.12)], C.frame((0, .71, 0), (1, 0, 0), (0, 0, 1)), .05, .05), .045, P["navy"], 70, [], None, wet=.3, box_=((-.5, .5, 0), (.5, .95, 1.6)))
        k.dot((0, .80, .06), (.42, .22, .10), P["wood"], None, seg=10, rings=5, wet=.1)


def sailboat(k, hull, sail, stripe):
    """A tubby little sailing boat, side on, at the origin: 2.6 long, floating at z = 0."""
    def f(u, v):
        s, a = u * 2 - 1, v * np.pi
        w = .46 * np.sqrt(np.clip(1 - np.abs(s) ** 2.6, 0, 1))
        return np.stack([s * 1.3 * (1 + .06 * np.cos(a)), np.cos(a) * w, .34 + .12 * s * s - np.sin(a) * .50], 1)
    k.sheet(f, 16, 8, lambda u, v: hull, None, wet=.6, flip=(0, 0, .3))
    k.dot((0, 0, .36), (1.22, .42, .10), P["wood"], None, seg=16, rings=5, wet=.2)
    k.pipe([((.12, 0, .3), .055), ((.10, 0, 3.1), .04)], P["wood"], None, sides=6, n=2, wet=.2)

    def main(u, v):
        x = .06 - (1 - v) * 1.22 * (1 - .0 * u) * u
        return np.stack([x, .20 * np.sin(u * np.pi) * (1 - v) + .0 * u, .62 + v * 2.35 + .05 * u * (1 - v)], 1)

    def jib(u, v):
        return np.stack([.20 + (1 - v) * 1.0 * u, .16 * np.sin(u * np.pi) * (1 - v), .60 + v * 1.95], 1)
    k.sheet(main, 6, 10, lambda u, v: stripe if .32 < v < .52 else sail, None, wet=.1, back=True, flip=(0, -4, 1))
    k.sheet(jib, 5, 8, sail, None, wet=.1, back=True, flip=(0, -4, 1))


def seabird(k):
    """A gull on the wind, seen from a long way off: 2 m from tip to tip."""
    def wing(u, v):
        s = u * 2 - 1
        w = .17 * (1 - np.abs(s) ** 1.8) + .015
        return np.stack([s, (v - .5) * 2 * w + .16 * np.abs(s) ** 1.6, .26 * np.sin(np.abs(s) * 2.3) - .10 * np.abs(s) ** 3], 1)
    k.sheet(wing, 14, 3, lambda u, v: P["navy"] if abs(u * 2 - 1) > .84 else WHITE, None, wet=.1, back=True, flip=(0, 0, -5))
    k.dot((0, -.02, .02), (.09, .30, .09), WHITE, None, seg=8, rings=6, wet=.1)


def surf(k, at, wide, deep, seed=1):
    """A line of foam round something that stands in the sea."""
    r = random.Random(seed)
    j = [r.uniform(0, 6.28) for _ in range(3)]

    def f(u, v):
        a = u * 2 * np.pi
        q = 1 + .10 * np.sin(a * 3 + j[0]) + .07 * np.sin(a * 7 + j[1]) + .05 * np.sin(a * 11 + j[2])
        return np.stack([np.cos(a) * wide * q * (.6 + .4 * v), np.sin(a) * deep * q * (.6 + .4 * v), np.full(len(u), .06)], 1)
    with k.at(at):
        k.sheet(f, 36, 1, WHITE, None, wet=0, loop=True, flip=(0, 0, -5))


# -- rock, carved -----------------------------------------------------------------------------------------------------------

def stack(x, y, r, h, seed=0, taper=.12, squash=1.0, soft=.16, lumps=.07, floor=-9.0):
    """A pillar of rock with a rounded top: the building block of cliffs, towers and headlands."""
    g = random.Random(seed)
    j = [g.uniform(0, 6.28) for _ in range(4)]

    def f(p):
        X, Y, Z = p[:, 0] - x, (p[:, 1] - y) / squash, p[:, 2]
        a = np.arctan2(Y, X)
        up = np.clip(Z / max(h, .01), 0, 1)
        R = r * (1 - taper * up) * (1 + lumps * (np.sin(a * 3 + j[0]) + .7 * np.sin(a * 5 + j[1] + up * 1.5)) + .035 * np.sin(Z / r * 5 + j[2]))
        d, top = np.hypot(X, Y) - R, Z - h * (1 + .05 * np.sin(X / r * 2 + j[3]))
        s = min(soft, r * .6)
        return (np.minimum(np.maximum(d + s, top + s), 0) + np.hypot(np.maximum(d + s, 0), np.maximum(top + s, 0)) - s) * min(1, squash)
    return f


def cliff(k, fields, at, size, rock, bands, green, tris, voxel=.05, box_=((-3, -2, -.3), (3, 2, 3)), join=.10, cap=.60, layers=7.0, wet=True, tilt=0.0, seed=0, turn=0.0, band=.35):
    """Pillars run together into one piece of land: pale rock with darker layers, green lying on whatever is flat enough,
    all with crisp edges. cap: how flat (1 = only level ground). at: where; size: metres per unit."""
    f = C.blend(*fields, k=join) if len(fields) > 1 else fields[0]
    dark = lambda p: band - np.sin(p[:, 2] * layers * 2 + tilt * p[:, 0] * layers + .55 * waves(p[:, 0], p[:, 1], seed, .5))
    grass = lambda p: cap - C.gradient(f, p, .03)[:, 2] + .13 * waves(p[:, 0], p[:, 2], seed + 1, .22)
    paint = [C.Paint(bands, dark, 0.0)]
    if wet:
        paint.append(C.Paint(bands, lambda p: p[:, 2] - .07 - .02 * np.sin(p[:, 0] * 9), 0.0, .9, .6))
    if green:
        paint.append(C.Paint(green[0], grass, 0.0))
        paint.append(C.Paint(green[1], lambda p: grass(p) + .22 + .25 * waves(p[:, 0], p[:, 1], seed + 2, .35), 0.0))
    with k.at(at, turn, size):
        k.add(f, voxel, rock, tris, paint, None, wet=.12, box_=box_)
    return f


def block(k, at, wide, deep, high, col, yaw=0.0, dome=0.0, seg=16, top=None):
    """A little building with soft corners. dome: how far its roof bulges up."""
    def f(u, v):
        a = u * 2 * np.pi + np.pi / 4
        q = np.clip((v - .72) / .28, 0, 1)
        w = 1 - q ** 3
        x, y = (np.abs(g) ** .30 * np.sign(g) for g in (np.cos(a), np.sin(a)))
        return np.stack([x * wide / 2 * w, y * deep / 2 * w, np.minimum(v / .72, 1) * high + dome * np.sin(q * np.pi / 2)], 1)
    with k.at(at, yaw):
        k.sheet(f, seg, 5 if dome else 4, (lambda u, v: top if v > .72 else col) if top else col, None, wet=.15, loop=True, flip=(0, 0, high * .4))


def cloudbank(k, pts, seed=1, seg=9, rings=6):
    """A fat white cloud lying on something: pts (x, y, z, radius)."""
    r = random.Random(seed)
    for x, y, z, s in pts:
        k.dot((x, y, z), (s * r.uniform(1.0, 1.25), s * .8, s * r.uniform(.75, .9)), WHITE, None, seg=seg, rings=rings, wet=0)
        t = k.t[-1] - (k.count - len(k.v[-1]))
        k.c[-1] = mix("#D6DDF2", WHITE, C.smooth(-.75, .15, (k.v[-1][:, 2] - z) / s))[t]
