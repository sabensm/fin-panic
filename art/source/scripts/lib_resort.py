"""Resorts for the title screens (build_beaches.py, build_blockouts.py), after Mike's photos: hotels, villas, palms by the hundred,
parasols, pools and slides. Our own buildings: no twin towers joined by an arch, nobody's real hotel. Far things have no back:
the title camera stands in the shallows and never goes round them."""
import math
import random

import numpy as np

import lib_props as K
import lib_sculpt as C
import lib_style as S
import lib_vista as V
from lib_vista import mix, spot

P, WHITE = S.PALETTE, "#FFFFFF"


def two(a, b, seed, size=9):
    return lambda p, n: mix(a, b, .5 + .5 * V.waves(p[:, 0], p[:, 1], seed, size))


def thatch(k, at, half, tall, rows=3):
    """A shaggy straw roof: skirts of thatch, each lapping over the one below."""
    first = len(k.v)
    with k.at(at):
        for r in range(rows):
            t0, t1 = r / rows, (r + 1.28) / rows

            def f(u, v, t0=t0, t1=t1, r=r):
                a = u * 2 * np.pi
                t = C.lerp(max(t0 - .04, .02), t1, v)
                sq = 1 / (np.abs(np.cos(a)) ** 5 + np.abs(np.sin(a)) ** 5) ** .2  # a square with soft corners
                shag = 1 + .035 * np.sin(a * 19 + r * 2) * v ** 2
                w = (.10 + .90 * t ** .92) * sq * shag
                z = tall * (1 - t) + .10 * (1 - v) * (r > 0) + .075 * np.sin(v * np.pi) - .05 * np.abs(np.sin(a * 9.5 + r)) * v ** 3
                return np.stack([np.cos(a) * w * half[0], np.sin(a) * w * half[1], z], 1)
            k.sheet(f, 32, 3, lambda u, v: P["sand_wet"] if v < .27 else (P["sand_top"] if v > .74 else P["sand"]), None, wet=K.DRY, loop=True, back=False, flip=(0, 0, -2))
        k.dot((0, 0, tall + .02), (max(.34, half[0] * .165), max(.30, half[1] * .20), .17), P["wood"], None, seg=10, rings=6, wet=K.DRY)
    k.sway(first, lambda p: np.clip((at[2] + .25 - p[:, 2]) / .5, 0, 1) * .10)


def daybed(k, x, y, z, yaw):
    """A resort daybed: a deep cream mattress with coral piping on a wooden frame, its back up, two cushions, and a side table with
    a drink. The profile is the lounger's (K.lounger), so `seat` in scripts/beaches.gd fits both."""
    with k.at((x, y, z), yaw):
        path = C.curve([(0, -1.38, .43), (0, -1.0, .47), (0, -.45, .47), (0, -.10, .475), (0, .16, .63), (0, .55, 1.09), (0, 1.02, 1.71)], 200)
        far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
        path = np.stack([np.interp(np.linspace(0, far[-1], 19), far, path[:, i]) for i in range(3)], 1)
        up = np.cross(np.gradient(path, axis=0), [-1.0, 0, 0])
        k.band(path, up, P["cream"], None, .92, .125, sides=14, wet=K.CLOTH, square=4)
        for s in (-1, 1):
            k.pipe([(tuple(p + n / np.linalg.norm(n) * .085 + [s * .90, 0, 0]), .034) for p, n in zip(path[::2], up[::2])], P["coral"], None, sides=6, n=16, wet=K.CLOTH)
            k.pipe([((s * .99, -1.42, .30), .095), ((s * .99, -.08, .31), .095), ((s * .99, .42, .78), .090), ((s * .99, 1.12, 1.68), .085)], P["wood"], None, sides=8, n=8, wet=K.DRY)
            for dy, h in ((-1.20, .30), (.14, .36)):
                k.pipe([((s * .99, dy, h), .10), ((s * 1.01, dy, -.12), .115)], P["wood_dark"], None, sides=8, n=2, wet=K.DRY, caps=False)
            f = C.frame((s * .47, .80, 1.60), (1, 0, 0), (0, .60, .80))
            k.add(C.slab([(-.40, -.19), (.40, -.19), (.40, .19), (-.40, .19)], f, .10, .17, smooth_n=48), .05, P["coral"] if s > 0 else P["boat_teal"], 150, [], None, wet=K.CLOTH, box_=K.near((s * .47, .80, 1.60), .62))
        k.pipe([((-.95, -1.44, .30), .095), ((.95, -1.44, .30), .095)], P["wood"], None, sides=8, n=2, wet=K.DRY)
        k.turned([(.30, -.12), (.10, .02), (.09, .30), (.42, .34), (.42, .42), (0, .42)], P["wood"], None, seg=18, at=(-1.52, -.40, 0), wet=K.DRY)
        K.drink(k, (-1.52, -.40, .60))


def big_leaf(k, at, size, seed):
    """A glossy banana-leaf plant in a fat white pot."""
    x, y, z = at
    k.turned([(.30, 0), (.38, .05), (.50, .55), (.52, .64), (.42, .66), (0, .58)], [WHITE, WHITE, P["cream"], WHITE, P["wood_dark"]], None, seg=16, at=at, wet=.5)
    r = random.Random(seed)
    first = len(k.v)
    for i in range(8):
        g, out = size * r.uniform(.85, 1.2), r.uniform(.55, .85)
        with k.at((x, y, z + .58), 6.2832 * i / 8 + r.uniform(-.2, .2)):
            def f(u, v, g=g, out=out):
                q, s = np.clip(u, 0, 1), v * 2 - 1
                w = .29 * size * np.sin(np.pi * np.clip(.04 + .93 * q, 0, 1)) ** .7
                return np.stack([.08 + g * out * q, s * w, g * (1.30 * q - .62 * q ** 2.6) + .16 * w * np.abs(s) * 2], 1)
            k.sheet(f, 9, 6, lambda u, v: P["leaf_rib"] if .34 < v < .66 else (P["leaf_light"] if v > .5 else P["leaf"]), None, wet=.6, back=True, flip=(3, 0, -5))
    k.sway(first, lambda p: np.clip((p[:, 2] - z - .8) / 2, 0, 1) * .15)


def villa(k, at, yaw, w, col, roof, floors=2):
    """A gingerbread villa: pale walls, a white veranda all along the front, and a steep roof."""
    d, h = w * .7, 2.7 * floors
    wing(k, at, yaw, w, d, h, col, WHITE, floors, 3, roof, .62, seed=int(w * 10))
    with k.at(at, yaw):
        y = d * .5 + 1.5
        for fl in range(floors):
            z = 2.7 * fl
            k.sheet(lambda u, v: np.stack([(u - .5) * w * 1.12, d * .5 + v * 1.7, np.full(len(u), z + .1)], 1), 2, 1, WHITE, None, wet=.2, flip=(0, 0, z - 5))
            k.sheet(lambda u, v: np.stack([(u - .5) * w * 1.12, np.full(len(u), y + .1), z - .25 + v * 1.0], 1), 21, 1, lambda u, v: WHITE if int(u * 21) % 2 == 0 else col, None, wet=.2, flip=(0, -9, z))
            k.sheet(lambda u, v: np.stack([(u - .5) * w * 1.12, np.full(len(u), y + .1), z + 2.7 - v * (.34 + .30 * np.abs(np.cos(u * np.pi * 4)))], 1), 24, 1, WHITE, None, wet=.2, back=True, flip=(0, -9, z))  # lace
            for q in np.linspace(-.5, .5, 5):
                k.pipe([((q * w * 1.08, y, z - .2), .13), ((q * w * 1.08, y, z + 2.7), .13)], WHITE, None, sides=5, n=2, wet=.2)
        k.sheet(lambda u, v: np.stack([(u - .5) * w * 1.24, d * .5 - .2 + v * 2.2, h + .55 - .75 * v], 1), 6, 1, roof, None, wet=.2, back=True, flip=(0, 0, -5))
        k.sheet(lambda u, v: np.stack([(u - .5) * w * 1.3, np.full(len(u), y - .1), -4.5 + v * 4.4], 1), 6, 1, P["sand_top"], None, wet=.1, flip=(0, -9, -2))  # its terrace wall


GLASS, GLASS2 = "#4FA9BC", "#8FD6DC"
THRIFTY = False  # fewer triangles where nobody can count them (build_resorts.py: bigger crowds than Cabana Cove's)


def wing(k, at, yaw, w, d, h, wall, trim, floors, bays, roof=None, rise=.35, win=(GLASS, GLASS2), seed=0):
    """A block of hotel: soft corners, a grid of windows with a pale sill under each, a cornice, and a roof or a parapet.
    Only the front and the sides: the camera never goes round."""
    r = random.Random(seed)
    c = min(w, d) * .10
    front = [(-w / 2 + c, d / 2)] + [(-w / 2 + c + (w - 2 * c) * q / (2 * bays + 1), d / 2) for q in range(1, 2 * bays + 1)] + [(w / 2 - c, d / 2)]
    path = [(-w / 2, -d / 2), (-w / 2, d / 2 - c), (-w / 2 + c * .3, d / 2 - c * .3)] + front + [(w / 2 - c * .3, d / 2 - c * .3), (w / 2, d / 2 - c), (w / 2, -d / 2)]
    path = np.array(path)
    n, m = len(path) - 1, 2 * floors + 2
    lights = {(i, j): r.random() for i in range(n) for j in range(m)}

    def f(u, v):
        q = np.clip(u, 0, 1) * n
        return np.stack([np.interp(q, range(n + 1), path[:, 0]), np.interp(q, range(n + 1), path[:, 1]), v * h], 1)

    def col(u, v):
        i, j = int(u * n), int(v * m)
        if 3 < i < n - 3 and i % 2 == 0 and 0 < j < m - 1 and j % 2 == 1:
            return win[0] if lights[i, j] < .62 else win[1]
        if j == m - 1 or (3 <= i < n - 3 and j % 2 == 0 and j > 0 and i % 2 == 0):
            return trim
        return wall
    with k.at(at, yaw):
        k.sheet(f, n, m, col, None, wet=.15, flip=(0, -d, h * .5))
        lip = np.concatenate([path, path[::-1][:0]])
        k.pipe([((x * 1.03, y * 1.03, h), .035 * h ** .7 + .22) for x, y in lip[1:-1]], trim, None, sides=4 if THRIFTY else 6, n=len(lip), wet=.2)
        if roof:  # hipped, with eaves
            def hip(u, v):
                a = u * 2 * np.pi + np.pi / 4
                x, y = (np.abs(g) ** .28 * np.sign(g) for g in (np.cos(a), np.sin(a)))
                t = 1 - v
                return np.stack([x * (w * .5 * 1.08 * t + max(w - d, 0) * .5 * v), y * d * .5 * 1.12 * t, h + .1 + d * rise * v], 1)
            k.sheet(hip, *((16, 2) if THRIFTY else (24, 3)), roof, None, wet=.25, loop=True, flip=(0, 0, h - 3))
        else:
            k.sheet(lambda u, v: np.stack([(u - .5) * w * .96, (v - .5) * d * .96, np.full(len(u), h)], 1), 2, 1, trim, None, wet=.1, flip=(0, 0, 0))


def cupola(k, x, y, z, r, col, gold=True):
    k.turned([(r * .82, 0), (r * .82, r * .8), (r * 1.05, r * .86), (r * 1.05, r * 1.0), (r * .98, r * 1.05), (r * .90, r * 1.45), (r * .62, r * 1.85), (r * .22, r * 2.12), (0, r * 2.16)],
             [WHITE, WHITE, WHITE, col, col, col, col, col], None, seg=16, at=(x, y, z), wet=.4)
    if gold:
        k.pipe([((x, y, z + r * 2.0), r * .10), ((x, y, z + r * 2.9), r * .03)], P["shell_light"], None, sides=6, n=2, wet=.5)


def far_palm(k, at, tall_, seed, leaves=8, dark="#2F8F45", light="#77C95A"):
    """A palm for the crowd: a couple of hundred triangles."""
    r = random.Random(seed)
    x, y, z = at
    lean, way = r.uniform(.05, .20) * tall_, r.uniform(0, 6.28)
    tx, ty = x + math.cos(way) * lean, y + math.sin(way) * lean * .4
    k.pipe([((x, y, z - .5), .055 * tall_), ((x + (tx - x) * .35, y, z + tall_ * .5), .038 * tall_), ((tx, ty, z + tall_), .030 * tall_)], P["wood"], None, sides=5, n=4, wet=.1)
    first = len(k.v)
    leaves -= THRIFTY
    for i in range(leaves):
        a, L, up = 6.28 * i / leaves + r.uniform(-.2, .2), tall_ * r.uniform(.42, .54), r.uniform(.15, .55)

        def f(u, v, a=a, L=L, up=up):
            q, s = np.clip(u, 0, 1), v * 2 - 1
            w = L * .19 * np.sin(np.pi * (.10 + .88 * q)) ** .8
            out = L * q * (1 - .12 * q)
            zz = tall_ + L * (up * q - (up + .62) * q ** 2.2) - np.abs(s) * w * .55
            return np.stack([tx + np.cos(a) * out - np.sin(a) * s * w, ty + np.sin(a) * out + np.cos(a) * s * w, z + zz], 1)
        k.sheet(f, 4 if THRIFTY else 5, 2, lambda u, v, i=i: light if (i + int(v * 2)) % 2 else dark, None, wet=.35, back=True, flip=(tx, ty, z - 9))
    k.sway(first, lambda p: np.full(len(p), .25))


def grove(k, a, b, n, f0, f1, high, seed, z=0.0):
    r = random.Random(seed)
    for i in range(n):
        d = a + (b - a) * (i + r.uniform(.1, .9)) / n
        far_palm(k, spot(d, r.uniform(f0, f1), z), high * r.uniform(.8, 1.2), seed * 100 + i)


def parasols(k, a, b, n, far, z, tops, size=1.0, straw=False):
    for i in range(n):
        o = spot(a + (b - a) * (i + .5) / n, far + (i % 2) * 2.5, z)
        with k.at(o, .4 * i, size):
            k.pipe([((0, 0, -.2), .09), ((0, 0, 2.3), .07)], P["wood"] if straw else WHITE, None, sides=5, n=2, wet=.2)
            c = tops[i % len(tops)]
            k.sheet(lambda u, v: np.stack([np.cos(u * 6.2832) * 1.75 * v, np.sin(u * 6.2832) * 1.75 * v, 3.1 - 1.15 * v ** 1.3], 1), 16, 3,
                    (lambda u, v: P["wood"] if v > .67 and int(u * 16) % 2 else "#E3BC74" if v < .67 else "#CFA05C") if straw else (lambda u, v, c=c: WHITE if int(u * 8) % 2 else c), None, wet=.15, loop=True, back=True, flip=(0, 0, 0))


def slide(k, pts, r, col, rim):
    """A waterslide: a fat half pipe with water running down it."""
    path = C.curve(pts, 34)
    d = np.gradient(path, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    side = np.cross(d, [0, 0, 1.0])
    side /= np.linalg.norm(side, axis=1, keepdims=True)
    up = np.cross(side, d)

    def at(u, v, rr):
        q = np.clip(u, 0, 1) * (len(path) - 1)
        g = lambda m: np.stack([np.interp(q, range(len(path)), m[:, i]) for i in range(3)], 1)
        a = np.pi * (v * 1.1 - .05)
        return g(path) - g(side) * (np.cos(a) * rr)[:, None] - g(up) * (np.sin(a) * rr)[:, None]
    k.sheet(lambda u, v: at(u, v, r), 33, 8, lambda u, v: rim if v < .13 or v > .87 else col, None, wet=.7, back=True, flip=(0, 0, 60))
    k.sheet(lambda u, v: at(u, .28 + .44 * v, r * .90), 33, 2, lambda u, v: WHITE if (int(u * 33) * 7) % 5 == 0 else "#8FE6F2", None, wet=.95, flip=(0, 0, -60))
    for i in range(5, 33, 7):
        x, y, z = path[i]
        k.pipe([((x, y, z - r), r * .20), ((x, y, -1), r * .22)], WHITE, None, sides=6, n=2, wet=.2)


def falls(k, at, wide, steps, high, deep, stone="#FFE9D6"):
    """Pools stepping down to the beach, each spilling into the next."""
    x, y, z = at
    for i in range(steps):
        y1, z1, w = y - i * deep, z + i * high, wide * (1 - .07 * i)
        k.sheet(lambda u, v: np.stack([x + (u - .5) * w * 1.12, y1 + .25 + .2 * np.cos((u - .5) * 3), z1 + (v - 1) * high + .25], 1), 12, 1, stone, None, wet=.3, flip=(x, y1 - 5, z1))
        k.sheet(lambda u, v: np.stack([x + (u - .5) * w * .86, y1 + .55 + .2 * np.cos((u - .5) * 3), z1 + (v - 1) * high + .30], 1), 17, 1, lambda u, v: WHITE if int(u * 17) % 3 == 0 else "#7FE0EE", None, wet=.9, flip=(x, y1 - 5, z1))
        k.sheet(lambda u, v: np.stack([x + (u - .5) * w, y1 + .3 - v * deep, np.full(len(u), z1 + .28)], 1), 4, 1, "#49CFE3", None, wet=.95, flip=(x, y1, z1 - 9))


def lawn(k, a, b, far, deep, deg, seed, green=("#3FA050", "#7CCB4E")):
    V.ridge(k, [(a, deg), ((a + b) / 2, deg * 1.05), (b, deg)], far, deep, two(green[0], green[1], seed, 4), 44, 5, seed, .05, 6, .5)


def strand(k, far, deep, tone=("#FFF3DA", "#FBE3BA")):
    V.ridge(k, [(-40, .75), (0, .7), (40, .75)], far, deep, two(tone[0], tone[1], 3, 7), 44, 5, 4, .0, 9, .7)


def recolour(k, first, swaps):
    """Swap whole colours in everything made since part `first`: {old: new}."""
    for old, new in swaps.items():
        a, b = np.array(C.rgb(P.get(old, old))), np.array(C.rgb(P.get(new, new)))
        for i in range(first, len(k.c)):
            hit = np.abs(k.c[i] - a).max(-1) < 2e-3
            k.c[i][hit] = b


EVENING = ("#FFD98A", "#FFE9B8")  # a wing's `win` once the lamps are on


def yacht(k, at, yaw, long, hull=WHITE, stripe="navy", decks=3, lit=True):
    """A motor yacht, side on, bow towards +X: a long raked hull with a stripe, decks stepping back, and a mast of little domes."""
    stripe = P.get(stripe, stripe)
    with k.at(at, yaw, long / 10):
        def side(u, v):  # stern .. bow
            s = u * 2 - 1
            half = 1.05 * np.clip(1 - np.clip(s, 0, 1) ** 2.4, 0, 1) ** .7 * (.62 + .38 * v ** .6)
            a = v * 1.0
            return np.stack([s * 5 + .85 * v * np.clip(s, 0, 1) ** 2, half, -.25 + a * (1.30 + .55 * np.clip(s, 0, 1) ** 1.6)], 1)
        paint = lambda u, v: stripe if .58 < v < .74 else hull
        k.sheet(side, 18, 7, paint, None, wet=.8, flip=(0, -3, .5))
        k.sheet(lambda u, v: side(u, v) * [1, -1, 1], 18, 7, paint, None, wet=.8, flip=(0, 3, .5))
        k.sheet(lambda u, v: np.stack([side(u, np.ones(len(u)))[:, 0], side(u, np.ones(len(u)))[:, 1] * (1 - 2 * v), side(u, np.ones(len(u)))[:, 2] - .10], 1), 14, 1, P["wood"], None, wet=.3, flip=(0, 0, -9))
        for i in range(decks):
            x0, x1, z, w = -4.1 + .55 * i, 2.5 - 1.35 * i, 1.02 + .92 * i, .84 - .10 * i

            def deck(u, v, x0=x0, x1=x1, z=z, w=w):
                a = u * 2 * np.pi + np.pi / 4
                x, y = (np.abs(g) ** .32 * np.sign(g) for g in (np.cos(a), np.sin(a)))
                rake = -.55 * v * (x > 0) * np.abs(x)
                return np.stack([(x0 + x1) / 2 + x * (x1 - x0) / 2 + rake, y * w, z + v * .86], 1)
            q = len(k.v)
            k.sheet(deck, 28, 4, lambda u, v: ("#FFDF9A" if lit else "#2C5878") if .25 < v < .75 else WHITE, None, wet=.6, loop=True, flip=((x0 + x1) / 2, 0, z + .4))
            if lit:
                hot = np.zeros(len(k.v[q]))
                hot[(k.v[q][:, 2] > z + .3) & (k.v[q][:, 2] < z + .6)] = .45
                k.w[q] = {"glow": hot, "still": np.ones(len(hot))}
            k.pipe([((x0 - .55, 0, z + .90), w * 1.10), ((x1 - .35, 0, z + .90), w * .95)], WHITE, None, sides=10, n=2, wet=.5, flat=.10)
        top = 1.02 + .92 * decks
        k.pipe([((-1.8, 0, top - .1), .16), ((-2.2, 0, top + .95), .09)], WHITE, None, sides=7, n=2, wet=.5)
        k.pipe([((-2.65, 0, top + .62), .06), ((-1.55, 0, top + .62), .06)], WHITE, None, sides=6, n=2, wet=.5)
        for x in (-2.55, -1.65):
            k.dot((x, 0, top + .80), .20, WHITE, None, seg=10, rings=6, wet=.6)
        k.pipe([((-5.1, 0, 1.0), .035), ((-5.5, 0, 1.75), .03)], P["wood"], None, sides=5, n=2)
        k.sheet(lambda u, v: np.stack([-5.45 - u * .75, .07 * np.sin(u * 7), 1.30 + v * .42 - .10 * u], 1), 6, 2, lambda u, v: P["coral"] if v < .5 else P["cream"], None, wet=.1, back=True, flip=(-5, -9, 1))


def bulbs(k, a, b, sag, n, r=.07, wire=.022, colour="#FFE7A6"):
    """A string of lights."""
    a, b = np.array(a, float), np.array(b, float)
    f = lambda t: a + (b - a) * t - np.array([0, 0, sag * 4 * t * (1 - t)])
    k.pipe([(tuple(f(t)), wire) for t in np.linspace(0, 1, 9)], P["navy"], None, sides=4, n=14, wet=.1, caps=False)
    first = len(k.v)
    for i in range(n):
        p = f((i + .5) / n)
        k.dot((p[0], p[1], p[2] - r), (r, r, r * 1.25), colour, None, seg=7, rings=5, wet=.6)
    V.glow(k, first, .8)


def water_villa(k, at, yaw, size, lit=True):
    """A villa on stilts over the lagoon: a steep thatched roof, folding glass, a deck with its own steps down."""
    with k.at(at, yaw, size):
        for x in (-1.5, 1.5):
            for y in (-1.2, 1.1, 2.3):
                k.pipe([((x, y, -.6), .10), ((x, y, .95), .10)], P["wood_dark"], None, sides=5, n=2, wet=.3)
        k.pipe([((-2.0, .5, .95), .16), ((2.0, .5, .95), .16)], P["wood"], None, sides=6, n=2, wet=.15)
        k.sheet(lambda u, v: np.stack([(u - .5) * 4.2, -1.5 + v * 4.1, np.full(len(u), 1.08)], 1), 6, 1, lambda u, v: P["wood"] if int(u * 6) % 2 else "#CC9058", None, wet=.15, flip=(0, 0, -9))
        k.sheet(lambda u, v: np.stack([(u - .5) * 4.2, np.full(len(u), 2.6), .84 + v * .26], 1), 2, 1, P["wood_dark"], None, wet=.15, flip=(0, -9, 1))
        V.block(k, (0, -.2, 1.05), 3.0, 2.5, 1.65, "#E8BC85", 0, .05, 12)
        first = len(k.v)
        for x in (-.95, 0, .95):
            k.dot((x, 1.08, 1.85), (.36, .05, .62), "#FFD98A" if lit else GLASS, None, seg=8, rings=5, wet=.6)
        if lit:
            V.glow(k, first, .7)

        def roof(u, v):
            a = u * 2 * np.pi
            sq = 1 / (np.abs(np.cos(a)) ** 4 + np.abs(np.sin(a)) ** 4) ** .25
            w = (.10 + .90 * v ** .85) * sq * (1 + .03 * np.sin(a * 13) * v)
            return np.stack([np.cos(a) * w * 2.05, -.1 + np.sin(a) * w * 1.80, 2.40 + 2.0 * (1 - v) ** 1.15 - .10 * np.abs(np.sin(a * 6)) * v], 1)
        k.sheet(roof, 24, 5, lambda u, v: P["sand_wet"] if v > .82 else ("#D5A661" if int(v * 5) % 2 else "#E0B873"), None, wet=.1, loop=True, flip=(0, 0, 0))
        k.dot((0, -.1, 4.42), (.26, .26, .20), P["wood"], None, seg=8, rings=5)
        for x in (.9, 1.35):  # steps into the water
            k.pipe([((x, 2.6, 1.0), .05), ((x, 3.2, -.4), .05)], WHITE, None, sides=5, n=2)
