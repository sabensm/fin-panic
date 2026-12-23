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
        k.dot((0, 0, tall + .02), (.34, .30, .17), P["wood"], None, seg=10, rings=6, wet=K.DRY)
    k.sway(first, lambda p: np.clip((at[2] + .25 - p[:, 2]) / .5, 0, 1) * .10)


GLASS, GLASS2 = "#4FA9BC", "#8FD6DC"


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
        k.pipe([((x * 1.03, y * 1.03, h), .035 * h ** .7 + .22) for x, y in lip[1:-1]], trim, None, sides=6, n=len(lip), wet=.2)
        if roof:  # hipped, with eaves
            def hip(u, v):
                a = u * 2 * np.pi + np.pi / 4
                x, y = (np.abs(g) ** .28 * np.sign(g) for g in (np.cos(a), np.sin(a)))
                t = 1 - v
                return np.stack([x * (w * .5 * 1.08 * t + max(w - d, 0) * .5 * v), y * d * .5 * 1.12 * t, h + .1 + d * rise * v], 1)
            k.sheet(hip, 24, 3, roof, None, wet=.25, loop=True, flip=(0, 0, h - 3))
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
    for i in range(leaves):
        a, L, up = 6.28 * i / leaves + r.uniform(-.2, .2), tall_ * r.uniform(.42, .54), r.uniform(.15, .55)

        def f(u, v, a=a, L=L, up=up):
            q, s = np.clip(u, 0, 1), v * 2 - 1
            w = L * .19 * np.sin(np.pi * (.10 + .88 * q)) ** .8
            out = L * q * (1 - .12 * q)
            zz = tall_ + L * (up * q - (up + .62) * q ** 2.2) - np.abs(s) * w * .55
            return np.stack([tx + np.cos(a) * out - np.sin(a) * s * w, ty + np.sin(a) * out + np.cos(a) * s * w, z + zz], 1)
        k.sheet(f, 5, 2, lambda u, v, i=i: light if (i + int(v * 2)) % 2 else dark, None, wet=.35, back=True, flip=(tx, ty, z - 9))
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
