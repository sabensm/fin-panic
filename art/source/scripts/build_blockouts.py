"""Rough versions of the beaches still to be picked (tools/shots/blockouts.gd): composition, big forms, light. Not in the game.
  blender -b --factory-startup -P art/source/scripts/build_blockouts.py -- crater [...]     -> tools/shots/blockouts/"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402

import build_beaches as B  # noqa: E402
import build_starters as T  # noqa: E402
import lib_props as K  # noqa: E402
import lib_sculpt as C  # noqa: E402
import lib_style as S  # noqa: E402
import lib_vista as V  # noqa: E402
from export_glb import export_glb  # noqa: E402
from lib_sculpt import smooth  # noqa: E402
from lib_vista import mix, spot  # noqa: E402

P, WHITE = S.PALETTE, "#FFFFFF"
OUT = "../../tools/shots/blockouts/"  # from art/export
SEAT = math.pi + .22


def two(a, b, seed, size=9):
    return lambda p, n: mix(a, b, .5 + .5 * V.waves(p[:, 0], p[:, 1], seed, size))


def folds(low, high, seed, z0, z1, a=5.0):
    """Mountain sides: greener below, bare above, with gullies."""
    return lambda p, n: mix(low, high, smooth(z0, z1, p[:, 2] + a * V.waves(p[:, 0], p[:, 2] * .3, seed, 5)))


def town(k, a, b, n, far, seed, cols, tall=(3, 9), step=.28, lit=False):
    r = random.Random(seed)
    for i in range(n):
        d, f, w = a + (b - a) * (i + r.random() * .6) / n, r.uniform(far, far + 9), r.uniform(2.0, 3.6)
        first = len(k.v)
        h = r.uniform(*tall)
        V.block(k, spot(d, f, (f - far) * step - .3), w, w, h, r.choice(cols), r.uniform(-.2, .2), .3, 12)
        if lit:
            first = len(k.v)
            for q in range(int(h / 1.5)):
                o = spot(d, f - w * .5, (f - far) * step + .8 + q * 1.4)
                k.dot((o.x + r.uniform(-.7, .7), o.y, o.z), (.38, .12, .34), "#FFE7A6", None, seg=6, rings=4, wet=0)
            if len(k.v) > first:
                V.glow(k, first)


def lounger(b):
    K.lounger(b.k, *b.on(0, 3.6), SEAT)
    b.pool(.05, 3.7, 1.25, 1.75, .35, .7)


def board(k, at, h, col, stripe, lean=.1):
    x, y, z = at
    f = lambda u, v: np.stack([x + np.cos(u * 2 * np.pi) * .36 * np.sin(np.pi * np.clip(v * .96 + .02, 0, 1)) ** .6 + lean * v * h, y + np.sin(u * 2 * np.pi) * .07 - .1 * v, z - .1 + v * h], 1)
    k.sheet(f, 14, 14, lambda u, v: stripe if .55 < v < .72 else col, None, wet=.6, loop=True, flip=(0, 0, h * .5))


# -- the places ----------------------------------------------------------------------------------------------------------

def crater():
    b = B.Near()
    lounger(b)
    for x, y, h, c, s in ((-3.05, 2.6, 2.3, P["coral"], WHITE), (-3.75, 2.4, 2.6, P["cream"], P["boat_teal"]), (-4.5, 2.6, 2.2, P["boat_teal"], P["cream"])):
        board(b.k, b.on(x, y), h, c, s)
        b.pool(x, y, .5, .8, .6)
    K.palm(b.k, (4.9, .4, .5), 1.45, -2.2, .1, 9, True)
    K.palm(b.k, (6.9, 1.4, .5), 1.2, -1.4, .3, 8, True)
    near = b.done("near")
    k = K.Props()
    V.ridge(k, [(-40, 9), (-30, 9.4), (-22, 11), (-10, 9), (0, 6), (12, 3), (30, 2)], 150, 30, folds("#6FAE8E", "#8DBBA4", 3, 8, 34), 60, 8, 5, .10, 26, .9)
    V.ridge(k, [(-7, 0), (-2, 2.4), (2, 5.8), (5, 9.6), (7, 12.6), (8.8, 14.6), (10.4, 14.0), (12, 11.2), (14, 9.8), (18, 9.2), (22, 9.6), (26, 7.4), (32, 5), (40, 3)], 120, 26, folds("#7FA65A", "#D8AF7C", 7, 4, 16, 9), 110, 16, 9, .22, 7, .62)
    town(k, -24, -6, 15, 74, 2, [WHITE, WHITE, P["cream"], "#FFD9C2", "#CDEBF2"], (5, 13))
    V.ridge(k, [(-40, 1.0), (-20, 1.0), (4, .7), (10, .4), (13, 0)], 66, 7, two(P["sand_top"], P["sand"], 3), 50, 4, 3, 0, 9, .8)
    r = random.Random(2)
    V.blobs(k, [(*spot(d, 80 + r.uniform(-3, 3), 1.2), r.uniform(1.2, 2.0)) for d in np.linspace(-26, 16, 34)], P["leaf"], P["leaf_light"], 4)
    for d in (-21, -16, -11.5, -6.5, 7, 12):
        K.palm(k, tuple(spot(d, 70, .4)), 2.0, r.uniform(-1, 1), r.uniform(0, 3), 7)
    return near, k


def tortoise():
    b = B.Near("#FBEFDD", "#E8CDB0", "#FFF8EC")
    k, on, pool = b.k, b.on, b.pool
    # The seat is a giant tortoise, fast asleep.
    with k.at(on(0, 3.6), SEAT):
        k.add(C.ball((0, .15, .12), (1.12, 1.45, .62)), .06, "#8A7B58", 700, [C.Paint("#6B6148", lambda p: .10 - np.abs(np.sin(p[:, 0] * 3.4) * np.sin(p[:, 1] * 3.0)), 0.0)], None, wet=.2, box_=((-1.6, -1.8, -.6), (1.6, 1.9, 1.2)))
        k.dot((0, -1.62, .30), (.28, .42, .24), "#9A9272", None, seg=14, rings=9, wet=.2)
        for s in (-1, 1):
            k.dot((s * .85, -.95, .02), (.30, .36, .24), "#9A9272", None, wet=.2)
            k.dot((s * .20, -1.82, .40), (.07, .03, .012), P["navy"], None, seg=8, rings=4)
    pool(.05, 3.6, 1.5, 2.0, .3, .75)
    pink = dict(pale="#F3CFBE", stone="#DBAA9C", dark="#A98390")
    for x, y, r, s, f in ((4.0, 1.2, 2.3, 2, 1.25), (6.6, 3.0, 1.6, 7, 1.0), (-4.3, .6, 2.1, 5, 1.05), (-6.6, 2.4, 1.7, 8, 1.1), (-2.7, .9, .9, 4, .9)):
        K.boulder(k, *on(x, y), r, s, 700, f, **pink)
        pool(x, y, r * 1.3, r * 1.5, r * .35)
    K.palm(k, (2.6, -.6, .5), 1.55, 1.6, .2, 9, True)
    K.palm(k, (5.6, -1.2, .5), 1.7, -2.6, .1, 9, True)
    K.palm(k, (-5.4, -1.4, .5), 1.4, 2.2, .3, 9, True)
    near = b.done("near")
    k = K.Props()
    V.ridge(k, [(-40, 8), (-26, 9), (-17, 6.5), (-8, 3.5), (0, 1.5), (6, 0)], 120, 24, two("#3E9A62", "#7CC27A", 3, 7), 60, 9, 5, .16, 12, .8)
    for d, f, r, s, fl in ((9.5, 46, 4.4, 1, 1.3), (13.2, 50, 6.0, 2, 1.25), (17.5, 46, 5.0, 3, 1.4), (6.6, 42, 2.0, 4, 1.0), (-13, 44, 3.4, 5, 1.0), (-17, 40, 4.2, 6, 1.2)):
        p = spot(d, f)
        K.boulder(k, p.x, p.y, -.4, r, s, 700, fl, **pink)
        V.surf(k, p, r * 1.35, r * 1.2, s)
    with_ = [(*spot(d, 52, h), s) for d, h, s in ((11.2, 7.4, 1.5), (13.4, 9.2, 1.8), (15.6, 8.4, 1.6), (-16, 4.8, 1.4))]
    V.blobs(k, with_, P["leaf"], P["leaf_light"], 5)
    for d, z in ((12.4, 8.0), (15.2, 7.6), (-15.4, 4)):
        K.palm(k, tuple(spot(d, 51, z)), 1.7, .8, d, 7)
    return near, k


def towers():
    b = B.Near("#FBE6BE", "#DDB888", "#FFF1D2")
    k, on, pool = b.k, b.on, b.pool
    lounger(b)
    # The bow of a longtail boat, pulled up on the sand.
    def hull(u, v):
        s, a = v, (u - .5) * np.pi
        w = .75 * np.sin(np.pi * (.5 - .5 * s)) ** .7 + .03
        return np.stack([4.9 - 2.5 * s ** 1.1, 1.6 + 2.3 * s * .5 + np.sin(a) * w, .75 + 2.7 * s ** 3.2 - np.cos(a) * .55 * (1 - .5 * s)], 1)
    k.sheet(hull, 12, 20, lambda u, v: P["cream"] if u < .12 or u > .88 else ("#C9764A" if .3 < u < .7 else P["wood_dark"]), None, wet=.4, back=True, flip=(0, 0, 4))
    for i, c in enumerate((P["coral"], P["shell_light"], P["boat_teal"])):  # bands of cloth on the prow: to be done with respect, or left out
        k.dot((2.62 + .04 * i, 2.62, 2.55 - .22 * i), (.16, .16, .12), c, None, seg=10, rings=6)
    pool(4.3, 2.0, 1.2, 2.4, .5)
    near = b.done("near")
    k = K.Props()
    rock, band, G = "#EBD9BC", "#B7A596", ("#3E8E4C", "#7FBE58")
    r = random.Random(5)
    for d, f, w, h, s in ((12.6, 74, 1.0, 2.35, 1), (17.6, 82, 1.3, 1.9, 2), (7.8, 96, .8, 1.45, 3), (-10.2, 86, .9, 2.05, 4), (-15.2, 72, 1.2, 1.55, 5), (-6.2, 120, .7, 1.2, 6), (-20.5, 90, 1.2, 2.4, 7)):
        fields = [V.stack(0, 0, .42 * w, h, s, taper=-.10, soft=.2, lumps=.12), V.stack(.34 * w, .1, .3 * w, h * .72, s + 20, taper=.0, soft=.16), V.stack(-.36 * w, 0, .28 * w, h * .52, s + 40, soft=.14)]
        V.cliff(k, fields, spot(d, f), 10, rock, band, G, 1300, .05, ((-1.4, -1, -.1), (1.4, 1, 2.8)), layers=2.2, tilt=.5, seed=s, cap=.42, band=.72)
        with k.at(spot(d, f), 0, 10):
            V.blobs(k, [(q * .16 * w, r.uniform(-.1, .2), h + r.uniform(-.02, .10), r.uniform(.12, .20)) for q in (-2, -1, 0, 1, 2)] + [(.40 * w, .2, h * .74, .16), (-.38 * w, .1, h * .54, .15)], *G, s)
        V.surf(k, spot(d, f - 3), 6.5 * w, 3, s)
    V.ridge(k, [(-40, 5), (-20, 4), (-5, 2.8), (8, 3.6), (24, 4.4), (40, 3)], 160, 20, two("#A9C7A4", "#C9DBB0", 3), 50, 6, 4, .2, 14, .8)
    return near, k


def loaf():
    b = B.Near("#FBE2C4", "#D9AF8C", "#FFEBD2")
    k, on, pool = b.k, b.on, b.pool
    lounger(b)
    K.umbrella(k, *on(2.9, 1.9), P["boat_teal"], (.10, .05))
    pool(3.0, 1.9, 1.3, 1.5, 1.3)
    K.umbrella(k, *on(-6.6, .4), P["coral"], (-.1, .05))
    pool(-6.5, .4, 1.3, 1.5, 1.3)
    K.beach_ball(k, *on(-2.7, 3.4), .45)
    pool(-2.7, 3.4, .5, .6, .3)
    near = b.done("near")
    k = K.Props()
    rock, band, G = "#C98F7C", "#A87580", ("#3F7F58", "#7DAE58")
    V.ridge(k, [(-40, 9), (-30, 12), (-24, 8), (-18, 11.5), (-13.5, 6), (-8, 9.6), (-3, 5), (3, 7), (9, 4), (20, 6), (30, 5), (40, 7)], 150, 30, two("#7E8FA8", "#A595A8", 3, 14), 80, 9, 5, .14, 20, .75)
    V.cliff(k, [C.trunk([(-.4, .62, .56, 0), (.4, .66, .58, 0), (1.0, .56, .50, 0), (1.45, .38, .36, .03), (1.72, .16, .16, .04)], "z", 2.2, (0, .2)), C.ball((.95, .1, 0), (.75, .6, .62)), C.ball((-.85, .1, -.05), (.7, .5, .42))], spot(12.4, 118), 18, rock, band, G, 2600, .05, ((-1.7, -1, -.1), (1.8, 1, 2.0)), layers=1.6, seed=3, cap=.55, band=.85)
    V.surf(k, spot(12.4, 112), 28, 6)
    town(k, -26, -3, 30, 84, 3, [P["cream"], "#FFD9C2", "#F5B7A0", WHITE], (4, 12), .3, True)
    r = random.Random(2)
    V.blobs(k, [(*spot(d, 80, .8), r.uniform(.9, 1.5)) for d in np.linspace(-26, -2, 24)], "#3F7F58", "#8DB65C", 4)
    V.ridge(k, [(-40, .7), (-10, .7), (0, 0)], 72, 5, two(P["sand_top"], "#F3CDA4", 3), 40, 4, 3, 0, 9, .8)
    return near, k


def steps():
    b = B.Near("#F3E3CC", "#CDB49C", "#FBF0DE")
    k, on, pool = b.k, b.on, b.pool
    lounger(b)
    # A white wall with a blue pot on it, much too near the edge.
    k.add(C.slab([(1.7, 0), (6.8, 0), (6.8, 2.3), (4.6, 2.3), (4.4, 1.55), (1.7, 1.55)], C.frame((0, 1.5, .5), (1, 0, 0), (0, 0, 1)), .42, .16, smooth_n=0), .07, WHITE, 900, [], None, wet=.1, box_=((1, .7, 0), (7.5, 2.4, 3.4)))
    k.turned([(0, 0), (.26, 0), (.36, .34), (.30, .56), (.34, .62), (0, .62)], "#2E6FCB", None, at=(2.15, 1.7, 2.05), wet=.5)
    pinks = [(2.15 + math.cos(i * 1.3) * .28, 1.7 + math.sin(i * 1.3) * .2, 2.85 + .12 * (i % 3), .20) for i in range(8)]
    V.blobs(k, pinks, "#E8447E", "#FF8FB4", 1)
    V.blobs(k, [(5.4 + .5 * math.cos(i * 2.1), 1.3, 2.9 + .55 * math.sin(i * 1.7), .42) for i in range(10)], "#E8447E", "#FF8FB4", 2)
    pool(3.6, 2.2, 1.3, 2.8, .4)
    k.add(C.slab([(-7.5, 0), (-2.4, 0), (-2.4, .9), (-4.6, .9), (-4.6, 1.8), (-7.5, 1.8)], C.frame((0, 1.2, .5), (1, 0, 0), (0, 0, 1)), .5, .16, smooth_n=0), .08, WHITE, 800, [], None, wet=.1, box_=((-8, .3, 0), (-1.8, 2.2, 3)))
    V.blobs(k, [(-6.2 + .5 * math.cos(i * 2.1), 1.1, 2.5 + .4 * math.sin(i * 1.7), .38) for i in range(8)], "#4E9A56", "#8CC56A", 3)
    near = b.done("near")
    k = K.Props()
    for sgn, a in ((1, 7.0), (-1, 9.5)):  # the town pours down both sides, leaving sea between
        prof = lambda d, sgn=sgn, a=a: (12.5 if sgn > 0 else 8.5) * (1 - math.exp(-max(0, sgn * d - a + 2) / 5.5))
        crest = [(sgn * (a - 2 + q), math.degrees(math.atan2(prof(sgn * (a - 2 + q)) * 1.6, 84))) for q in (0, 1.5, 3, 5, 8, 12, 18, 26)]
        V.ridge(k, crest, 70, 26, two("#C99A78", "#E3BE98", 3, 5), 50, 9, 4, .12, 7, .55)
        r = random.Random(4 + sgn)
        for row in range(6):
            for i in range(11 if sgn > 0 else 9):
                d = sgn * (a - .8 + .45 * row + i * 1.62 + r.uniform(-.25, .25))
                f = 69 + row * 4.4
                z = prof(d) * 1.6 * math.sin(min(1, (row * 4.4 + 1) / 26) * math.pi / 2) ** 1.1 - .4
                if z < .3:
                    continue
                w, h = r.uniform(2.5, 3.5), r.uniform(2.3, 3.6)
                V.block(k, spot(d, f, z - .9), w, w, h + .9, WHITE, r.uniform(-.15, .15), .12, 12)
                if r.random() < .22:
                    o = spot(d, f, z + h)
                    k.dot((o.x, o.y, o.z), (w * .46, w * .46, w * .52), "#2E6FCB", None, seg=12, rings=7, wet=.4)
                    k.dot((o.x, o.y, o.z + w * .55), (.16, .16, .22), WHITE, None, seg=6, rings=4)
                else:
                    o = spot(d, f - w * .5 - .05, z + h * .45)
                    k.dot((o.x, o.y, o.z), (.30, .10, .52), "#3B7DD0", None, seg=7, rings=5)
    o = spot(11.6, 97, 15.5)  # the mill
    with k.at(o, 0, 1.9):
        k.turned([(0, 0), (1.3, 0), (1.05, 2.6), (0, 2.6)], WHITE, None, seg=14)
        k.turned([(1.25, 2.5), (.7, 3.2), (0, 3.7)], "#C98F5E", None, seg=14)
        for i in range(6):
            q = i * math.pi / 3 + .2
            k.pipe([((0, 1.35, 2.5), .07), ((math.cos(q) * 2.3, 1.4, 2.5 + math.sin(q) * 2.3), .05)], P["wood"], None, sides=5, n=2)
            k.dot((math.cos(q + .16) * 1.6, 1.42, 2.5 + math.sin(q + .16) * 1.6), (.62, .04, .26), P["cream"], None, seg=8, rings=4, rot=C.v3 and __import__("mathutils").Matrix.Rotation(-q, 3, "Y"))
    V.ridge(k, [(-12, 0), (-8, 2.0), (-4, 3.4), (0, 2.4), (5, 2.8), (9, 0)], 160, 20, two("#8FA6D0", "#A9BADC", 3, 14), 40, 6, 4, .1, 20, .8)
    return near, k


def puffin():
    b = B.Near("#5E6272", "#3F4356", "#727688")
    k, on, pool = b.k, b.on, b.pool
    # A plank across a stone: the swimmer dozes on the low end.
    k.add(C.box((0, 0, 0), (.62, 2.3, .09), .07), .06, P["wood"], 300, [], None, wet=.2, box_=((-.8, -2.5, -.3), (.8, 2.5, .3)))
    m = __import__("mathutils").Matrix.Rotation(SEAT, 3, "Z")
    v = k.v[-1] @ np.array(m).T
    k.v[-1] = v + np.array(on(0, 3.6)) + [0, 0, .42]
    k.n[-1] = k.n[-1] @ np.array(m).T
    K.boulder(k, *on(0, 3.6), .55, 3, 300, .8, "#8A8DA0", "#6C7084", "#4C5064")
    K.boulder(k, *on(-.15, 2.3), .85, 9, 300, 1.1, "#8A8DA0", "#6C7084", "#4C5064")
    pool(0, 3.6, 1.0, 2.6, .3)

    def columns(x0, n, hs, seed):  # basalt organ pipes
        r = random.Random(seed)
        for i in range(n):
            for q in range(3):
                x, y, h = x0 + i * .62 + (q % 2) * .31, 1.6 - q * .54, hs(i) * (1 + .25 * q) + r.uniform(-.15, .2)
                k.turned([(0, h + .55), (.25, h + .53), (.34, h + .42), (.34, .3)], "#6E7388" if (i + q) % 2 else "#5B6075", None, seg=6, at=(x, y, 0), wet=.3)
    columns(2.3, 8, lambda i: .5 + .42 * i, 1)
    columns(-7.0, 7, lambda i: .5 + .40 * (6 - i), 2)
    near = b.done("near")
    k = K.Props()
    snow = lambda p, n: mix("#4E4F7C", "#FFFFFF", smooth(20, 24, p[:, 2] + 9 * V.waves(p[:, 0], p[:, 2] * .3, 4, 4)))
    V.ridge(k, [(-40, 5), (-26, 7), (-18, 5), (-9, 6.0), (-2, 7.6), (3, 10.8), (6.5, 14.8), (8.4, 17.0), (10.2, 17.0), (12.4, 14.2), (16, 10), (21, 7), (28, 5), (40, 4)], 145, 30, snow, 100, 12, 6, .10, 12, .85)
    for d, f, h, s in ((-13.5, 62, 2.3, 1), (-11.0, 66, 1.5, 2), (-16.6, 70, 1.3, 3)):
        V.cliff(k, [V.stack(0, 0, .34, h, s, taper=.62, soft=.08, lumps=.2)], spot(d, f), 6, "#5C5F78", "#474A62", ("#6F8F62", "#9DB56C"), 600, .05, ((-1, -1, -.1), (1, 1, 2.8)), layers=2, seed=s, cap=.75)
        V.surf(k, spot(d, f - 1), 3.2, 1.8, s)
    V.ridge(k, [(-40, 3), (-20, 2.0), (-10, 1.0), (0, 0)], 110, 12, two("#6F8F62", "#9DB56C", 3), 40, 5, 4, .1, 9, .7)
    V.ridge(k, [(4, 0), (12, 1.2), (20, 2.6), (40, 4)], 100, 12, two("#6F8F62", "#9DB56C", 5), 40, 5, 4, .1, 9, .7)
    r = random.Random(3)
    for d in (12.5, 14.8, 17.0):
        K_ = spot(d, 99, 1.6)
        V.block(k, K_, 2.6, 2.6, 2.2, r.choice([P["coral"], WHITE, P["shell_light"]]), 0, 1.0, 12, P["navy"])
    return near, k


def jade():
    b = B.Near("#FFF1DA", "#EBD0A6", "#FFFAEE")
    k, on, pool = b.k, b.on, b.pool
    # A hammock between two palms.
    K.palm(k, (3.5, 1.9, .5), 1.25, 1.5, .1, 8, True)
    K.palm(k, (-3.5, 2.4, .5), 1.15, -1.5, .4, 8, True)

    def cloth(u, v):
        s = u * 2 - 1
        return np.stack([s * 2.3, 3.45 - .25 * s * s + (v - .5) * 1.7 * (1 - .75 * s * s), 1.02 + 1.35 * s * s + .30 * (v - .5) ** 2 * (1 - s * s) * 4], 1)
    k.sheet(cloth, 26, 8, lambda u, v: P["cream"] if int(v * 8) % 2 else P["boat_teal"], None, wet=.1, back=True, flip=(0, 0, 9))
    for s, x, y in ((1, 3.1, 2.1), (-1, -3.0, 2.6)):
        k.pipe([((s * 2.25, 3.2, 2.35), .05), ((x, y, 2.75), .05)], P["cream"], None, sides=6, n=2)
    pool(0, 3.7, 1.0, 2.2, .3, .6)
    pool(3.4, 1.9, .6)
    pool(-3.3, 2.4, .6)
    near = b.done("near")
    k = K.Props()
    V.ridge(k, [(-40, 4), (-24, 7), (-17, 5), (-11, 7.6), (-7.5, 8.0), (-3.0, 9.4), (1.2, 12.4), (3.6, 17.6), (5.0, 18.6), (6.2, 17.4), (7.6, 19.2), (9.0, 15.4), (11.0, 10.4), (13, 8.6), (15, 5), (22, 6.4), (30, 4), (40, 2)], 150, 30,
            folds("#3FA05A", "#4E7F62", 5, 16, 52, 14), 140, 18, 8, .22, 9, 1.05)
    r = random.Random(6)
    V.blobs(k, [(*spot(d, 140, .6), r.uniform(1.6, 3.0)) for d in np.linspace(-26, 24, 38)], "#2F9455", "#7CCB5E", 3)
    for i, (d, f) in enumerate(((7.0, 60), (9.6, 54), (12.6, 48), (16.4, 43), (-8.6, 62), (-11.8, 56), (-15.6, 50))):
        with k.at(spot(d, f), 0, 1.0):
            for x in (-1, 1):
                for y in (-1, 1):
                    k.pipe([((x * 1.1, y * 1.0, -.4), .10), ((x * 1.1, y * 1.0, 1.4), .10)], P["wood_dark"], None, sides=6, n=2)
            k.dot((0, .1, 1.4), (1.9, 1.7, .16), P["wood"], None, seg=14, rings=5)
        V.block(k, spot(d, f, 1.4), 2.5, 2.3, 1.5, "#D9A56C", 0, .1, 14)
        with k.at(spot(d, f, 2.6), 0, 1):
            k.turned([(2.1, 0), (1.9, .18), (.9, 1.45), (.3, 2.2), (0, 2.35)], "#D8B679", None, seg=14)
    for pts in ([(7.0, 61), (9.6, 55), (12.6, 49), (16.4, 44), (24, 38)], [(-8.6, 63), (-11.8, 57), (-15.6, 51), (-24, 42)]):
        k.pipe([(tuple(spot(d + .8, f + 1.4, 1.25)), .20) for d, f in pts], P["wood"], None, sides=6, n=16)
    return near, k


def palace():
    b = B.Near("#FFE3CF", "#E3B49C", "#FFF0E2")
    k, on, pool = b.k, b.on, b.pool
    # A daybed fit for a queen, under a scalloped canopy that stands behind it.
    lounger(b)
    for x in (-3.6, 3.6):  # shell urns of flowers
        k.turned([(0, 0), (.5, 0), (.26, .3), (.24, .9), (.62, 1.3), (.72, 1.42), (0, 1.36)], "#FFE9DF", None, seg=14, at=on(x, 2.4), wet=.4)
        V.blobs(k, [(x + .42 * math.cos(i * 1.26), 2.4 + .4 * math.sin(i * 1.26), 2.1 + .12 * (i % 2), .30) for i in range(5)] + [(x, 2.4, 2.45, .34)], "#F0608E", "#FFB0C4", 2)
        pool(x, 2.4, .8, .9, .6)
    K.palm(k, (5.8, .4, .5), 1.55, -2.0, .1, 10, True)
    K.palm(k, (-5.8, .4, .5), 1.55, 2.0, .1, 10, True)
    near = b.done("near")
    k = K.Props()
    pink, pale, deep = "#FF9FA6", "#FFD0C4", "#E57C92"
    o, U = spot(0, 128), 1.0
    r = random.Random(3)

    def drum(x, y, z, w, h, roof=None, arches=0, seg=30, lit=True):
        """One round tier with a balcony and a row of lit arches."""
        with k.at((o.x + x, o.y + y, z)):
            k.turned([(w, 0), (w * .97, h * .86), (w * 1.05, h * .88), (w * 1.05, h), (w * .9, h), (0, h)], pink, None, seg=seg, wet=.15)
            k.turned([(w * 1.055, h * .87), (w * 1.075, h * .94), (w * 1.055, h * 1.01), (w * .96, h * 1.01)], pale, None, seg=seg, wet=.2)
            if arches:
                first = len(k.v)
                for i in range(arches):
                    a = math.pi * (i + .5) / arches
                    k.dot((math.cos(a) * w * .985, math.sin(a) * w * .985, h * .42), (w * 1.05 / arches * .9, w * .9 / arches, h * .28), "#FFE3A0", None, seg=8, rings=6, wet=0)
                V.glow(k, first)
            if roof:
                k.dot((0, 0, h), (w * .86, w * .86, w * roof), "#FFF3EA", None, seg=22, rings=10, wet=.5, keep=lambda d: d[:, 2] > -.05)
                k.dot((0, 0, h + w * roof), (.35, .35, .8), P["shell_light"], None, seg=8, rings=6, wet=.5)
    # The great gate: one arch as tall as a ship, right through the middle, with the sea shining behind it.
    outer = [(-15, -1), (-15, 15), (-12.6, 21), (-7, 25.4), (0, 27), (7, 25.4), (12.6, 21), (15, 15), (15, -1), (9.4, -1), (9.4, 11), (8.0, 15.4), (4.6, 18.4), (0, 19.5), (-4.6, 18.4), (-8.0, 15.4), (-9.4, 11), (-9.4, -1)]
    k.add(C.slab(outer, C.frame((o.x, o.y + 6, 0), (1, 0, 0), (0, 0, 1)), 4.0, 1.2, smooth_n=0), .75, pink, 1800, [C.Paint(pale, lambda p: np.abs(np.hypot(p[:, 0] - o.x, np.maximum(p[:, 2] - 11, 0)) - 10.4) - .75, 0.0)], None, wet=.15, box_=((o.x - 17, o.y, -2), (o.x + 17, o.y + 12, 29)))
    # A scallop shell fans out on top of it, a pearl in its lap.
    for i in range(9):
        a = math.radians(18 + 18 * i)
        k.pipe([((o.x + math.cos(a) * 1.5, o.y + 6, 26 + math.sin(a) * 1.0), .7), ((o.x + math.cos(a) * 8.5, o.y + 5.6, 26 + math.sin(a) * 9.5), 1.75), ((o.x + math.cos(a) * 10.6, o.y + 5.6, 26 + math.sin(a) * 11.8), 1.2)], pale if i % 2 else "#FFB4B2", None, sides=9, n=6, wet=.3)
    k.dot((o.x, o.y + 9.5, 28.3), (2.7, 2.7, 2.7), "#FFFDF6", None, seg=20, rings=14, wet=.95)
    for s in (-1, 1):  # wings that step down to the sea like a cake
        for x, w, zs in ((21, 6.2, (9, 7, 5)), (31, 5.6, (7, 6)), (40, 4.8, (6,)), (48.5, 4.0, (4,))):
            z = -.5
            for j, h in enumerate(zs):
                drum(s * x, 0, z, w * (1 - .20 * j), h, .62 if j == len(zs) - 1 else None, 7)
                z += h
    # Its lagoons: terraces with palms, and boats at the steps.
    V.ridge(k, [(-40, 1.6), (-26, 1.3), (-8, .8), (-4.6, 0)], 104, 9, two(P["leaf"], P["leaf_light"], 3), 40, 5, 3, .1, 6, .6)
    V.ridge(k, [(4.6, 0), (8, .8), (26, 1.3), (40, 1.6)], 104, 9, two(P["leaf"], P["leaf_light"], 4), 40, 5, 3, .1, 6, .6)
    for d in (-23, -19.5, -16, -12.5, -9.4, 9.4, 12.5, 16, 19.5, 23):
        K.palm(k, tuple(spot(d, 104, .6)), 2.3, r.uniform(-1, 1), r.uniform(0, 3), 7)
    for d, f in ((-7, 70), (8.5, 62)):
        with k.at(spot(d, f), 0, 2.0):
            V.sailboat(k, WHITE, "#FFE3D4", "#FF9FA6")
    return near, k



# -- resorts, after Mike's photos (2026-12-23). Our own buildings: no twin towers joined by an arch, nobody's real hotel ----------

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


def grand():
    """The coral grand hotel: one crescent with its arms round the beach, stepping up to a single domed tower."""
    b = B.Near("#FCE4BE", "#E6B98C", "#FFF1D8")
    k, on, pool = b.k, b.on, b.pool
    lounger(b)
    K.beach_ball(k, *on(2.6, 3.0), .48)
    pool(2.6, 3.0, .52, .62, .35)
    K.towel(k, *on(-2.7, 3.3), -.3, P["coral"], P["cream"])
    pool(-2.65, 3.3, 1.0, 1.5, dark=.5)
    near = b.done("near")
    k = K.Props()
    wall, wall2, trim, sea = "#FF9F87", "#FFB59A", "#FFF0DF", "#22A7A8"
    # The arms, from the outside in: nearer and lower at the ends.
    for s in (-1, 1):
        for i, (d, f, w, h, fl, bays) in enumerate(((20.5, 92, 13, 12.5, 4, 4), (14.4, 103, 14, 20.5, 6, 4), (8.4, 113, 13.5, 28.5, 8, 4), (3.6, 120, 9, 36, 10, 3))):
            o = spot(s * d, f, 1.0)
            wing(k, o, s * math.radians(26 - i * 7), w, 8, h, wall if i % 2 else wall2, trim, fl, bays, seed=i + (s > 0) * 9)
            for q in (-1, 1):
                a = s * math.radians(26 - i * 7)
                cupola(k, o.x + math.cos(a) * q * w * .40, o.y + math.sin(a) * q * w * .40 + 1.5, 1.0 + h, 1.7 + .15 * i, sea)
    # The tower, and the shell it wears.
    o = spot(0, 122, 1.0)
    wing(k, o, 0, 13, 11, 41, wall2, trim, 12, 4, seed=30)
    for q in (-1, 1):
        cupola(k, o.x + q * 5.4, o.y + 4, 42, 1.9, sea)
    k.turned([(5.0, 0), (5.0, 3.2), (5.7, 3.5), (5.7, 4.3)], [trim, wall, trim], None, seg=20, at=(o.x, o.y + 1, 41.5), wet=.2)
    for i in range(12):  # a dome of twelve fat ribs
        a = 6.2832 * i / 12
        k.pipe([((o.x + math.cos(a) * 4.9, o.y + 1 + math.sin(a) * 4.9, 45.6), 1.35), ((o.x + math.cos(a) * 4.5, o.y + 1 + math.sin(a) * 4.5, 48.2), 1.30), ((o.x + math.cos(a) * 2.6, o.y + 1 + math.sin(a) * 2.6, 51.0), .95), ((o.x, o.y + 1, 52.3), .5)], sea if i % 2 else "#45C2BE", None, sides=8, n=6, wet=.4)
    k.dot((o.x, o.y + 1, 54.0), (1.7, 1.7, 1.7), "#FFFDF4", None, seg=16, rings=10, wet=.95)
    # Gardens, falls and a crowd of palms.
    lawn(k, -40, 40, 72, 14, 1.5, 2)
    for d in (-10.5, 10.5):
        falls(k, spot(d, 68, .6), 11, 4, 1.15, 4.2)
    V.blobs(k, [(*spot(d, 88 + (i % 3) * 3, 2.0), 1.9 + .5 * (i % 2)) for i, d in enumerate(np.linspace(-24, 24, 26))], "#2F8F45", "#69BE52", 5)
    grove(k, -25, -15, 9, 60, 84, 7.5, 3, .8)
    grove(k, 15, 25, 9, 60, 84, 7.5, 4, .8)
    grove(k, -8, -2, 5, 74, 84, 6.5, 5, 1.0)
    grove(k, 2, 8, 5, 74, 84, 6.5, 6, 1.0)
    strand(k, 50, 9)
    parasols(k, -22, -5, 5, 53, .5, [P["coral"], P["boat_teal"]], 1.05)
    parasols(k, 5, 22, 5, 53, .5, [P["boat_teal"], P["coral"]], 1.05)
    return near, k


def riviera():
    """Cream hotels with red roofs climbing a green hill, pools, palms, and a slide that ends in the sea."""
    b = B.Near("#FBE6C2", "#E2BE90", "#FFF4DD")
    k, on, pool = b.k, b.on, b.pool
    lounger(b)
    K.umbrella(k, *on(3.9, .9), P["boat_teal"], (.06, .05))
    pool(3.9, .9, 1.2, 1.4, 1.2)
    K.beach_ball(k, *on(-2.7, 3.3), .45)
    pool(-2.7, 3.3, .5, .6, .3)
    near = b.done("near")
    k = K.Props()
    cream, cream2, trim, red = "#FFEBCB", "#FFDDB4", WHITE, "#F0603C"
    V.ridge(k, [(-40, 5), (-26, 7), (-14, 5.5), (-4, 7.5), (8, 6), (20, 8.5), (30, 7), (40, 6)], 140, 34, two("#4E9E68", "#86C46A", 3, 10), 70, 8, 5, .10, 18, .8)
    for i, (d, f, w, dp, h, fl, bays) in enumerate((
            (-15.5, 124, 15, 10, 23, 9, 6), (-9.4, 120, 11, 10, 31, 12, 4), (-4.6, 126, 10, 9, 19, 7, 4), (1.5, 128, 13, 9, 13, 5, 5), (7.2, 122, 11, 10, 21, 8, 4), (13.4, 116, 13, 11, 28, 11, 5), (19.6, 112, 13, 9, 17, 6, 5), (-22, 108, 13, 9, 13, 5, 5), (25, 104, 12, 9, 11, 4, 5),
            (-17.5, 90, 10, 7, 7.5, 3, 4), (-6.2, 94, 11, 7, 7.5, 3, 4), (5.4, 94, 11, 7, 8.5, 3, 4), (21, 86, 9, 7, 7, 3, 3))):
        o = spot(d, f, 2.0)
        wing(k, o, math.radians(d) * .7, w, dp, h, cream if i % 2 else cream2, trim, fl, bays, red, .42, seed=i)
        if h > 20:  # a lantern on the tall ones
            wing(k, (o.x, o.y, 2 + h + dp * .22), math.radians(d) * .7, w * .42, dp * .5, 3.6, cream, trim, 1, 2, red, .60, seed=i)
    lawn(k, -40, 40, 70, 22, 1.7, 2)
    falls(k, spot(-9.5, 66, .6), 13, 3, 1.1, 5)
    # The slide.
    o = spot(13, 74)
    k.turned([(2.1, 0), (1.9, 11.0), (2.5, 11.3), (2.5, 12.0)], [WHITE, WHITE, WHITE], None, seg=14, at=(o.x, o.y, 0), wet=.2)
    k.turned([(2.9, 0), (1.2, 1.9), (0, 2.9)], [P["coral"], P["coral"]], None, seg=14, at=(o.x, o.y, 14.6), wet=.3)
    for q in range(4):
        a = 1.57 * q + .78
        k.pipe([((o.x + math.cos(a) * 1.9, o.y + math.sin(a) * 1.9, 11.8), .18), ((o.x + math.cos(a) * 1.9, o.y + math.sin(a) * 1.9, 15.0), .18)], WHITE, None, sides=5, n=2, wet=.2)
    slide(k, [(o.x + 2, o.y + 1.5, 12.0), (o.x + 6.5, o.y + 5, 10.6), (o.x + 7.5, o.y + 9.5, 9.0), (o.x + 2.5, o.y + 12, 7.6), (o.x - 3.5, o.y + 11.5, 6.2), (o.x - 5.5, o.y + 15, 4.8), (o.x - 1, o.y + 18, 3.4), (o.x + 4, o.y + 20, 2.0), (o.x + 6, o.y + 26, 1.0)], 1.15, "#FFC23A", "#FFE28A")
    slide(k, [(o.x - 2, o.y + 1.5, 12.0), (o.x - 6.5, o.y + 3, 9.8), (o.x - 7.5, o.y + 9, 7.0), (o.x - 9, o.y + 15, 4.0), (o.x - 9, o.y + 22, 1.6)], 1.05, P["boat_teal"], "#7FE0D8")
    grove(k, -25, -13, 9, 62, 84, 7.5, 3, .8)
    grove(k, -6, 6, 10, 70, 84, 7.0, 5, .8)
    grove(k, 17, 26, 7, 60, 82, 7.5, 4, .8)
    strand(k, 50, 9)
    parasols(k, -23, -4, 6, 53, .5, [P["boat_teal"], P["shell_light"]], 1.05)
    return near, k


def cabana():
    """Your own thatched cabana under two enormous green peaks, blue villas in the jungle."""
    b = B.Near("#FFF0D2", "#E4C79C", "#FFF8E6")
    k, on, pool = b.k, b.on, b.pool
    # A deck and the lounger on the sand before it.
    lounger(b)
    x, y, z = on(0, 1.35)
    for i in range(9):
        q = -2.1 + 4.2 * i / 8
        k.band(np.array([(q, .25, z + .10), (q, 1.2, z + .10), (q, 2.35, z + .10)]), np.tile([0, 0, 1.0], (3, 1)), "#D9A871" if i % 2 else "#CC9861", None, .235, .07, sides=6, square=4, wet=.25)
    for q in (-1.95, 1.95):
        for yy in (.35, 2.15):
            k.pipe([((q, yy, z - .2), .15), ((q, yy, 4.15), .13)], "#FFF6E8", None, sides=8, n=3, wet=.2)
        # A curtain, tied back.

        def cloth(u, v, q=q):
            s = 1 if q > 0 else -1
            w = .30 + .55 * np.abs(v - .42) ** 1.1
            return np.stack([q - s * (.10 + u * w), 2.32 + .10 * np.sin(u * 22), z + .15 + v * (4.0 - z)], 1)
        k.sheet(cloth, 18, 10, "#FFE3D6", None, wet=.05, back=True, flip=(q, -9, 2))
        k.pipe([((q + (.05 if q > 0 else -.05), 2.40, z + 2.0), .09), ((q - (.45 if q > 0 else -.45), 2.44, z + 2.0), .09)], P["coral"], None, sides=6, n=2, wet=.1)
    T.thatch(k, Vector((0, 1.25, 3.95)), (2.5, 1.7), 1.15, 3)
    pool(.1, 1.3, 2.9, 1.7, .2, .5)
    for q, yy in ((-3.1, 3.0), (3.2, 2.6)):  # big glossy leaves in pots
        px, py, pz = on(q, yy)
        k.turned([(0, 0), (.36, 0), (.48, .62), (.42, .68), (0, .6)], WHITE, None, seg=14, at=(px, py, pz), wet=.5)
        for i in range(7):
            with k.at((px, py, pz + .6), 6.28 * i / 7 + .3):
                g = 1.5 + .35 * (i % 3)
                k.sheet(lambda u, v: np.stack([.2 + u * g * .75, (v - .5) * 2 * .30 * np.sin(np.pi * (.06 + .9 * np.clip(u, 0, 1))), g * (1.25 * u - .62 * u ** 2.4) - .10 * np.abs(v - .5)], 1), 8, 4, lambda u, v: "#9BE06A" if .25 < v < .75 else "#4FB64C", None, wet=.6, back=True, flip=(1, 0, -5))
        pool(q, yy, .7, .9, .5)
    near = b.done("near")
    k = K.Props()
    leaf, leaf2, rock = "#1F7A44", "#5DB24C", "#6F6470"

    def jungle(seed, cut):
        def f(p, n):
            c = mix(leaf, leaf2, .5 + .6 * V.waves(p[:, 0], p[:, 2] * 1.3, seed, 3.2))
            bare = smooth(cut - .10, cut + .10, (1 - np.abs(n[:, 2])) + .30 * V.waves(p[:, 0] * 1.6, p[:, 2] * .45, seed + 3, 4))
            return c * (1 - bare[:, None]) + mix(rock, "#A8968F", .5 + .6 * V.waves(p[:, 0] * 2, p[:, 2] * .3, seed + 5, 3)) * bare[:, None]
        return f
    V.ridge(k, [(-40, 8), (-28, 7), (-16, 5.5), (-4, 4), (6, 5), (16, 7), (28, 9), (40, 8)], 158, 24, two("#7DB6A6", "#93C9A4", 3, 12), 70, 8, 5, .10, 18, .8)
    V.ridge(k, [(3, 0), (7, 4), (10, 8.5), (12.8, 13.5), (14.6, 15.8), (16.4, 14.4), (19, 9.5), (23, 5.5), (28, 3), (34, 1)], 132, 18, jungle(7, .66), 90, 26, 9, .10, 7, 1.05)
    V.ridge(k, [(-34, 7), (-27, 12), (-21, 18), (-17, 22.4), (-14.6, 24.0), (-12.8, 22.8), (-10.6, 17.5), (-8.6, 11), (-5.5, 5), (-1, 2), (3, 0)], 104, 20, jungle(4, .62), 110, 30, 6, .09, 6, 1.0)
    # The foot of the hills, thick with trees.
    V.ridge(k, [(-40, 3.6), (-20, 3.4), (-8, 2.6), (0, 2.2), (8, 2.8), (16, 4.4), (26, 5.2), (40, 5)], 66, 18, two(leaf, leaf2, 6, 2.6), 70, 9, 7, .16, 5, .7)
    r = random.Random(5)
    V.blobs(k, [(*spot(d, r.uniform(66, 74), r.uniform(.8, 2.4)), r.uniform(1.2, 2.1)) for d in np.linspace(-26, 26, 46)], "#2A8548", "#74C258", 5)
    # The villas: pale blue, white lace, grey roofs.
    for i, (d, f, zz, w) in enumerate(((13.8, 70, 4.0, 6.5), (18.6, 67, 2.8, 6.0), (9.2, 74, 2.6, 5.0))):
        o = spot(d, f, zz)
        wing(k, o, math.radians(d) * .5, w, 5, 3.0, "#BFE6F4", WHITE, 1, 3, "#8C94A8", .55, seed=i)
        with k.at(o, math.radians(d) * .5):
            for q in np.linspace(-.5, .5, 5):
                k.pipe([((q * w * 1.1, 4.3, -3), .14), ((q * w * 1.1, 4.3, 2.5), .12)], WHITE, None, sides=5, n=2, wet=.2)
            k.sheet(lambda u, v: np.stack([(u - .5) * w * 1.3, 2.3 + v * 2.6, 3.3 - .9 * v], 1), 6, 1, "#A3ABBD", None, wet=.2, back=True, flip=(0, 0, -5))
            k.sheet(lambda u, v: np.stack([(u - .5) * w * 1.25, 4.7 + 0 * u, -2.0 + v * 2.2], 1), 15, 1, lambda u, v: WHITE if int(u * 15) % 2 else "#DCEBF5", None, wet=.2, flip=(0, -5, 0))
    strand(k, 48, 12, ("#FFF7E4", "#FFECC8"))
    parasols(k, -24, 24, 15, 52, .5, [WHITE], 1.15, True)
    grove(k, -25, -7, 10, 56, 64, 8.0, 3, .8)
    grove(k, 6, 25, 8, 56, 64, 7.0, 4, .8)
    return near, k

ALL = dict(crater=crater, tortoise=tortoise, towers=towers, loaf=loaf, steps=steps, puffin=puffin, jade=jade, palace=palace, grand=grand, riviera=riviera, cabana=cabana)

if __name__ == "__main__":
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(ALL)
    for n in names:
        S.reset_scene()
        near, k = ALL[n]()
        near.vertex_groups.clear()
        export_glb(OUT + n + "_near", [near])
        land = k.finish("land", shade=.5, cool=1.4, uv="loose", samples=24)
        land.vertex_groups.clear()
        export_glb(OUT + n + "_vista", [land])
        print("BUILT", n)
