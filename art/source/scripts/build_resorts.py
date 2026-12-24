"""Five more title beaches (build_beaches.py builds them: -- cats lagoon riviera harbour grand). After Mike's photos (2026-12-23) and
the world's favourite coasts: ideas only, every building here is ours, no names, no landmarks, no two towers joined by an arch.
World places in scripts/view/gags.gd and scripts/beaches.gd are Blender's (x, 8 - y) for the sand, (x, -y) for the backdrop."""
import math
import random

import numpy as np
from mathutils import Matrix, Vector

import build_beaches as B
import lib_actors as A
import lib_props as K
import lib_resort as R
import lib_sculpt as C
import lib_style as S
import lib_vista as V
from lib_resort import two
from lib_vista import mix, spot

P, WHITE = S.PALETTE, "#FFFFFF"
SEAT = math.pi + .22
R.THRIFTY = True


def lounger(b, swaps=None, drink=True):
    first = len(b.k.v)
    K.lounger(b.k, *b.on(0, 3.6), SEAT, drink)
    if swaps:
        R.recolour(b.k, first, swaps)
    b.pool(.05, 3.7, 1.25, 1.75, .35, .7)
    if drink:
        b.pool(1.1, 4.15, .36, .42, .2)


def rocks(b, spots):
    for x, y, r in spots:
        K.rock(b.k, *b.on(x, y), r, int(r * 100))
        b.pool(x, y, r * 1.25, r * 1.45, r * .4)


def scene(k, name="land"):
    return k.finish(name, shade=.5, cool=1.4, uv="loose", samples=64)


# -- Nine Cats Bay: a white village tumbling down its cliffs, and everybody who lives there ---------------------------------

BLUE, PINKS, WARM = "#2E6FCB", ("#E8447E", "#FF8FB4"), "#FFF9F0"


def bougainvillea(k, spots, seed):
    V.blobs(k, spots, *PINKS, seed, 7, 5)


def cats_near():
    b = B.Near("#F3E3CC", "#CDB49C", "#FBF0DE")
    k, on, pool = b.k, b.on, b.pool
    lounger(b, {"boat_teal": BLUE}, True)
    kw = dict(wet=.1)
    # Two white garden walls with soft edges, stepping up away from the sea. The cats sit on them (scripts/beaches.gd: life).
    k.add(C.slab([(1.75, -.3), (7.6, -.3), (7.6, 2.55), (4.2, 2.55), (4.2, 1.45), (1.75, 1.45)], C.frame((0, 1.4, .5), (1, 0, 0), (0, 0, 1)), .42, .15, smooth_n=0), .07, WARM, 800, [], None, box_=((1, .6, -.2), (8.2, 2.3, 3.5)), **kw)
    k.add(C.slab([(-7.6, -.3), (-2.15, -.3), (-2.15, .85), (-4.3, .85), (-4.3, 1.9), (-7.6, 1.9)], C.frame((0, 1.4, .5), (1, 0, 0), (0, 0, 1)), .42, .15, smooth_n=0), .07, WARM, 800, [], None, box_=((-8.2, .6, -.2), (-1.5, 2.3, 3)), **kw)
    pool(4.4, 2.0, 1.2, 3.0, .3, .6)
    pool(-4.6, 2.0, 1.2, 2.8, .3, .6)
    for x, y, z, s in ((4.75, 1.4, 3.05, 1.0), (-3.95, 1.4, 1.34, .8)):  # blue pots, spilling over
        k.turned([(0, 0), (.26, 0), (.36, .34), (.30, .56), (.34, .62), (0, .60)], BLUE, None, at=(x, y, z), seg=16, wet=.5)
        r = random.Random(int(z * 10))
        bougainvillea(k, [(x + math.cos(i * 1.3) * .34 * s, y + math.sin(i * 1.3) * .22, z + .72 + .16 * (i % 3), .24 * s) for i in range(9)], 1)
        for i in range(12):
            k.dot((x + r.uniform(-.55, .55), y + r.uniform(.1, .4), z + r.uniform(.6, 1.2)), .07, "#FFC1D6", None, seg=6, rings=4, wet=.2)
    r = random.Random(6)
    bougainvillea(k, [(6.3 + r.uniform(-1.2, 1.2), 1.9 + r.uniform(-.1, .25), 2.95 - abs(r.gauss(0, .55)), r.uniform(.30, .46)) for i in range(16)], 2)
    bougainvillea(k, [(-6.2 + r.uniform(-1.2, 1.2), 1.9 + r.uniform(-.1, .25), 2.3 - abs(r.gauss(0, .5)), r.uniform(.28, .42)) for i in range(13)], 3)
    rocks(b, ((5.4, 3.4, .5), (-5.6, 3.3, .6)))
    return b.done("near")


def cats_vista():
    k = K.Props()
    r = random.Random(4)
    ys = "#D9A98A", "#EBCBA9"
    for sgn, a, high in ((1, 6.4, 12.5), (-1, 9.0, 9.0)):  # the town pours down both sides, leaving sea between
        prof = lambda d, sgn=sgn, a=a, high=high: high * (1 - math.exp(-max(0, sgn * d - a + 2) / 5.5)) * 1.6
        V.ridge(k, [(sgn * (a - 2 + q), math.degrees(math.atan2(prof(sgn * (a - 2 + q)), 96))) for q in (0, 1.5, 3, 5, 8, 12, 18, 26)], 70, 26, two(*ys, 3, 5), 50, 9, 4, .12, 7, .55)
        for row in range(6):
            for i in range(11 if sgn > 0 else 9):
                d = sgn * (a - .8 + .45 * row + i * 1.62 + r.uniform(-.25, .25))
                f = 69 + row * 4.4
                z = prof(d) * math.sin(min(1, (row * 4.4 + 1) / 26) * math.pi / 2) ** 1.1 - .4
                if z < .3 or abs(d) > 27:
                    continue
                w, h = r.uniform(2.5, 3.5), r.uniform(2.3, 3.6)
                kind = r.random()
                V.block(k, spot(d, f, z - .9), w, w, h + .9, r.choice([WHITE, WHITE, WARM, "#FFEBDD"]), r.uniform(-.15, .15), 0, 10)
                o = spot(d, f, z + h)
                if kind < .20:  # a blue dome with a white knob
                    k.turned([(w * .47, 0), (w * .47, w * .10), (w * .44, w * .28), (w * .30, w * .47), (0, w * .55)], [WHITE, BLUE, BLUE, BLUE], None, seg=10, at=(o.x, o.y, o.z), wet=.4)
                    k.dot((o.x, o.y, o.z + w * .60), (.18, .18, .26), WHITE, None, seg=6, rings=4)
                elif kind < .34:  # a roof with somebody's washing or parasol on it
                    k.turned([(1.0, 1.2), (.1, 1.75), (0, 1.75)], r.choice([P["coral"], BLUE, P["cream"]]), None, seg=8, at=(o.x, o.y, o.z), wet=.1)
                    k.pipe([((o.x, o.y, o.z), .06), ((o.x, o.y, o.z + 1.6), .06)], WHITE, None, sides=4, n=2)
                n = spot(d, f - w * .5 - .06, z + h * .42)
                k.dot((n.x, n.y, n.z), (.32, .10, .58), BLUE if kind < .7 else P["wood"], None, seg=7, rings=5)
                if kind > .82:
                    bougainvillea(k, [(n.x + .9 + .25 * q, n.y + .2, n.z + .8 - .55 * q, .55) for q in range(2)], 2)
    # The mill on the ridge.
    o = spot(11.8, 97, 17.0)
    with k.at(o, 0, 2.3):
        k.turned([(1.45, -2), (1.3, 0), (1.05, 2.6), (0, 2.6)], WHITE, None, seg=14)
        k.turned([(1.28, 2.5), (.72, 3.2), (0, 3.7)], "#C98F5E", None, seg=14)
        k.dot((0, 1.12, 1.1), (.26, .10, .5), BLUE, None, seg=7, rings=5)
    # A little chapel on its own rock, out in the bay.
    q = spot(-3.6, 60)
    K.boulder(k, q.x, q.y, -.3, 3.3, 5, 500, .55, "#EBCBA9", "#D9A98A", "#A98574")
    V.surf(k, q, 4.6, 3.6, 4)
    with k.at((q.x, q.y, 1.35)):
        V.block(k, (0, 0, 0), 2.3, 1.9, 1.7, WHITE, 0, .1, 12)
        k.turned([(.86, 1.65), (.86, 1.95), (.78, 2.35), (.5, 2.72), (0, 2.88)], [WHITE, BLUE, BLUE, BLUE], None, seg=14, wet=.4)
        V.block(k, (-1.35, .2, 0), .55, .55, 2.7, WHITE, 0, .2, 10)
        k.dot((0, .98, .75), (.30, .08, .55), BLUE, None, seg=8, rings=5)
    V.ridge(k, [(-14, 0), (-9, 2.0), (-4, 3.4), (0, 2.4), (5, 2.8), (9, 0)], 160, 20, two("#8FA6D0", "#A9BADC", 3, 14), 40, 6, 4, .1, 20, .8)
    land = scene(k)

    def sails(k):
        for i in range(8):
            q = i * math.pi / 4
            w = Vector((math.cos(q), 0, math.sin(q)))
            k.pipe([((0, 0, 0), .16), (tuple(w * 5.0), .10)], P["wood"], None, sides=5, n=2)
            k.sheet(lambda u, v, w=w: np.array(w)[None] * (1.6 + 3.1 * u)[:, None] + np.array((-w.z, 0, w.x))[None] * ((.1 + 1.55 * v) * (.55 + .45 * u))[:, None] + np.array((0, .12, 0))[None], 3, 2, P["cream"], None, wet=.1, back=True, flip=(0, -9, 0))
        k.dot((0, .1, 0), .42, P["wood_dark"], None, seg=8, rings=5)
    out = [land, B.part("mill", sails), B.part("gull", A.hover_gull), B.part("fish", A.fish), B.part("sail", lambda k: V.sailboat(k, BLUE, WHITE, P["coral"])), B.part("bird", V.seabird, .2)]
    for name, cols in A.CATS.items():
        out += [B.part(name, A.cat(*cols)), B.part(name + "_run", A.cat(*cols, run=True))]
    return out


# -- Hammock Lagoon: villas on stilts at sunset, and an octopus with a straw ------------------------------------------------

def lagoon_near():
    b = B.Near("#FFEEDA", "#E8C6A4", "#FFF7EC")
    k, on, pool = b.k, b.on, b.pool
    K.palm(k, (3.5, 1.9, .5), 1.25, 1.5, .1, 8, True)
    K.palm(k, (-3.6, 2.2, .5), 1.18, -1.5, .4, 8, True)

    def cloth(u, v):
        s = u * 2 - 1
        return np.stack([s * 2.3, 3.45 - .25 * s * s + (v - .5) * 1.7 * (1 - .75 * s * s), 1.02 + 1.35 * s * s + .30 * (v - .5) ** 2 * (1 - s * s) * 4], 1)
    k.sheet(cloth, 26, 10, lambda u, v: P["cream"] if int(v * 10) % 2 else P["coral"], None, wet=.1, back=.03, flip=(0, 0, 9))
    for i in range(1, 26):  # its fringe
        u = i / 26
        p = cloth(np.array([u]), np.array([1.0]))[0]
        k.pipe([(tuple(p), .035), ((p[0], p[1] + .03, p[2] - .22), .022)], P["cream"], None, sides=5, n=2, wet=.1)
    for s, x, y in ((1, 3.1, 2.1), (-1, -3.1, 2.4)):
        for v in (0, .5, 1):
            p = cloth(np.array([(1 + s) / 2]), np.array([v]))[0]
            k.pipe([(tuple(p), .032), ((x, y, 2.85), .045)], P["cream"], None, sides=5, n=2)
        k.pipe([((x + s * .25 - .22, y - .1, 2.80), .07), ((x + s * .25, y + .17, 2.86), .07), ((x + s * .25 + .22, y - .1, 2.92), .07)], P["cream"], None, sides=6, n=8)
    pool(0, 3.7, 1.0, 2.2, .3, .65)
    for x, y in ((3.4, 1.9), (-3.4, 2.2)):
        pool(x, y, .75, .85, .3)
    x, y, z = on(-1.75, 4.15)  # a tree-trunk table: top at TABLE in gags.gd
    k.turned([(.50, -.1), (.43, .10), (.41, .45), (.47, .62), (.45, .66), (0, .66)], [P["wood_dark"], P["wood_dark"], P["wood_dark"], P["wood_dark"], "#D9A56C"], None, seg=18, at=(x, y, z), wet=.2)
    pool(-1.75, 4.15, .62, .72, .3)
    for x, y, c, a in ((2.35, 4.3, P["coral"], .3), (-2.7, 5.0, P["shell_light"], 1.2)):
        K.starfish(k, *on(x, y), .30, a, c)
        pool(x, y, .34, .36, .05, .5)
    rocks(b, ((5.6, 2.9, .6), (-5.6, 3.0, .7)))
    return b.done("near")


def lagoon_vista():
    k = K.Props()
    rock, bands, G = "#8E7F9E", "#6E6488", ("#2E8A62", "#74BE66")
    kw = dict(voxel=.045, layers=2.2, tilt=1.2, wet=False, join=.16, band=-.35)
    # One old volcano with a broken crown, a long green skirt, and the reef's islets either side.
    V.cliff(k, [V.stack(-.28, 0, .92, 2.05, 61, taper=.82, soft=.13, lumps=.12), V.stack(.36, .05, .80, 1.72, 62, taper=.80, soft=.13, lumps=.12), V.stack(1.15, .1, .85, 1.02, 63, taper=.66, soft=.16), V.stack(-1.2, .1, .90, 1.12, 64, taper=.66, soft=.16), V.stack(.1, .5, .62, 1.05, 65, taper=.7, soft=.14)],
            spot(4.5, 150), 24, rock, bands, G, 3000, box_=((-2.4, -1.2, .05), (2.3, 1.4, 2.4)), cap=.30, seed=4, **kw)
    V.ridge(k, [(-40, 0), (-30, 1.6), (-19, 2.6), (-11, 3.6), (-3, 5.2), (8, 5.6), (17, 3.8), (25, 2.2), (36, 0)], 122, 24, two("#2C7F60", "#63B06A", 6, 6), 70, 8, 8, .16, 9, .8)
    r = random.Random(6)
    V.blobs(k, [(*spot(d, 119, .6), r.uniform(1.3, 2.4)) for d in np.linspace(-26, 26, 44)], "#2A7A58", "#77C063", 3, 7, 5)
    R.strand(k, 110, 9, ("#FFEBD6", "#FFD9BC"))
    R.grove(k, -24, 24, 12, 112, 116, 8.5, 9, .6)
    rows = ([(6.2, 66), (9.4, 57), (13.2, 48), (18.6, 41)], [(-6.4, 68), (-9.8, 59), (-13.8, 50), (-19.4, 43)])
    for row in rows:
        for i, (d, f) in enumerate(row):
            R.water_villa(k, spot(d, f), math.radians(d) * .4 + (.12 if i % 2 else -.10), 1.22)
        s = 1 if row[0][0] > 0 else -1
        path = [tuple(spot(d + s * 2.2, f + 4.5, 1.15)) for d, f in [(row[0][0] - s * 3.6, row[0][1] + 12)] + row + [(s * 27, 36)]]
        k.pipe([(p, .32) for p in path], P["wood"], None, sides=6, n=22, flat=.4)
        c = C.curve([(*p, 0) for p in path], 22)
        for i in range(0, 22, 2):
            x, y, z = c[i][:3]
            k.pipe([((x, y, -.6), .10), ((x, y, z + .95), .08)], P["wood_dark"], None, sides=5, n=2)
        first = len(k.v)
        for i in range(0, 22, 2):
            x, y, z = c[i][:3]
            k.dot((x, y, z + 1.1), .17, "#FFE7A6", None, seg=7, rings=5)
        V.glow(k, first, .9)
    for d, f, w in ((-3.0, 40, 5.5), (10.5, 33, 5.0), (-13, 30, 4.4)):  # pale sand showing through
        k.sheet(lambda u, v, d=d, f=f, w=w: np.stack([spot(d, f).x + np.cos(u * 6.2832) * w * v * (1 + .12 * np.sin(u * 19)), spot(d, f).y + np.sin(u * 6.2832) * w * .42 * v * (1 + .1 * np.sin(u * 12)), np.full(len(u), .03)], 1), 24, 1, "#8FE6DC", None, wet=.9, loop=True, flip=(0, 0, -9))
    return [scene(k), B.part("octo", A.octopus), B.part("drink", lambda k: K.drink(k, (0, 0, 0))), B.part("sail", lambda k: V.sailboat(k, P["wood"], "#FFE3C4", P["coral"])), B.part("bird", V.seabird, .2)]


# -- Red Roof Riviera: cream hotels climbing a hill, and a slide with somebody at the top -----------------------------------

SLIDE = [(-4.55, -1.6, 4.05), (-4.05, -.4, 3.55), (-3.35, .7, 2.75), (-2.65, 1.8, 1.95), (-2.10, 2.8, 1.42), (-1.85, 3.7, 1.25)]  # CHUTE in gags.gd
RED = "#F0603C"


def riviera_near():
    b = B.Near("#FBE6C2", "#E2BE90", "#FFF4DD")
    k, on, pool = b.k, b.on, b.pool
    lounger(b)
    K.umbrella(k, *on(3.4, 1.1), RED, (.08, .06))
    pool(3.4, 1.1, 1.3, 1.5, 1.4)
    K.towel(k, *on(3.1, 3.4), .25, P["shell_light"], P["cream"])
    pool(3.15, 3.4, 1.0, 1.5, dark=.5)
    K.beach_ball(k, *on(2.0, 1.9), .42)
    pool(2.0, 1.9, .46, .55, .3)
    # The end of the hotel's great slide.
    R.slide(k, SLIDE, .74, "#FFC23A", "#FFE28A")
    for q in ((-5.35, -2.6), (-3.75, -2.6), (-5.35, -1.2)):
        k.pipe([((*q, .2), .15), ((*q, 5.9), .12)], WHITE, None, sides=8, n=2, wet=.3)
    k.add(C.box((-4.55, -2.0, 3.35), (1.05, .95, .10), .09), .07, P["boat_teal"], 160, [], None, wet=.4, box_=K.near((-4.55, -2.0, 3.35), 1.4))
    k.sheet(lambda u, v: np.stack([-4.55 + np.cos(u * 6.2832) * 1.62 * v, -1.95 + np.sin(u * 6.2832) * 1.50 * v, 6.75 - 1.05 * v ** 1.25 - .10 * np.abs(np.sin(u * 25.13)) * v], 1), 32, 4, lambda u, v: WHITE if int(u * 16) % 2 else RED, None, wet=.12, loop=True, back=.03, flip=(0, 0, 0))
    k.dot((-4.55, -1.95, 6.85), .16, P["shell_light"], None, seg=9, rings=6, wet=.6)
    pool(-2.2, 2.9, .8, 1.4, .5, .6)
    pool(-4.3, -.8, 1.3, 1.9, .6, .6)
    rocks(b, ((6.3, 1.4, .8), (-6.4, 1.8, .7)))
    return b.done("near")


def riviera_vista():
    k = K.Props()
    cream, cream2, trim = "#FFEBCB", "#FFDDB4", WHITE
    V.ridge(k, [(-40, 5), (-26, 7), (-14, 5.5), (-4, 7.5), (8, 6), (20, 8.5), (30, 7), (40, 6)], 140, 34, two("#4E9E68", "#86C46A", 3, 10), 70, 8, 5, .10, 18, .8)
    r = random.Random(12)
    V.blobs(k, [(*spot(d, 137, 2.0 + r.uniform(0, 2)), r.uniform(1.8, 3.0)) for d in np.linspace(-26, 26, 30)], "#2F8F55", "#7CC864", 3, 7, 4)
    for i, (d, f, w, dp, h, fl, bays) in enumerate((
            (-15.5, 124, 15, 10, 23, 9, 6), (-9.4, 120, 11, 10, 31, 12, 4), (-4.6, 126, 10, 9, 19, 7, 4), (1.5, 128, 13, 9, 13, 5, 5), (7.2, 122, 11, 10, 21, 8, 4), (13.4, 116, 13, 11, 28, 11, 5), (19.6, 112, 13, 9, 17, 6, 5), (-22, 108, 13, 9, 13, 5, 5), (25, 104, 12, 9, 11, 4, 5),
            (-17.5, 90, 10, 7, 7.5, 3, 4), (-6.2, 94, 11, 7, 7.5, 3, 4), (5.4, 94, 11, 7, 8.5, 3, 4), (21, 86, 9, 7, 7, 3, 3))):
        o = spot(d, f, 2.0)
        R.wing(k, o, math.radians(d) * .7, w, dp, h, cream if i % 2 else cream2, trim, fl, bays, RED, .42, seed=i)
        if h > 20:  # a lantern on the tall ones
            R.wing(k, (o.x, o.y, 2 + h + dp * .22), math.radians(d) * .7, w * .42, dp * .5, 3.6, cream, trim, 1, 2, RED, .60, seed=i)
        if f < 100:  # flowers under the garden wings
            V.blobs(k, [(*spot(d + q, f - 5, 2.0), r.uniform(.8, 1.3)) for q in np.linspace(-3.2, 3.2, 7)], "#2F8F45", "#7CCB5E", i, 7, 4)
            V.blobs(k, [(*spot(d + q, f - 6, 1.9), .6) for q in (-2.6, -.6, 1.5)], PINKS[0], PINKS[1], i, 6, 4)
    R.lawn(k, -40, 40, 70, 22, 1.7, 2)
    R.falls(k, spot(-9.5, 66, .6), 13, 3, 1.1, 5)
    # The far slide, down from its tower into the sea.
    o = spot(11.6, 74)
    k.turned([(2.1, 0), (1.9, 11.0), (2.5, 11.3), (2.5, 12.0)], [WHITE, WHITE, WHITE], None, seg=14, at=(o.x, o.y, 0), wet=.2)
    k.turned([(2.9, 0), (1.2, 1.9), (0, 2.9)], [RED, RED], None, seg=14, at=(o.x, o.y, 14.6), wet=.3)
    for q in range(4):
        a = 1.57 * q + .78
        k.pipe([((o.x + math.cos(a) * 1.9, o.y + math.sin(a) * 1.9, 11.8), .18), ((o.x + math.cos(a) * 1.9, o.y + math.sin(a) * 1.9, 15.0), .18)], WHITE, None, sides=5, n=2, wet=.2)
    R.slide(k, [(o.x + 2, o.y + 1.5, 12.0), (o.x + 6.5, o.y + 5, 10.6), (o.x + 7.5, o.y + 9.5, 9.0), (o.x + 2.5, o.y + 12, 7.6), (o.x - 3.5, o.y + 11.5, 6.2), (o.x - 5.5, o.y + 15, 4.8), (o.x - 1, o.y + 18, 3.4), (o.x + 4, o.y + 20, 2.0), (o.x + 6, o.y + 26, 1.0)], 1.15, P["boat_teal"], "#7FE0D8")
    R.grove(k, -25, -13, 9, 62, 84, 7.5, 3, .8)
    R.grove(k, -6, 6, 9, 70, 84, 7.0, 5, .8)
    R.grove(k, 17, 26, 7, 60, 82, 7.5, 4, .8)
    R.strand(k, 50, 9)
    R.parasols(k, -23, 8, 9, 53, .5, [RED, P["shell_light"]], 1.05)
    return [scene(k), B.part("pig", A.pig), B.part("sail", lambda k: V.sailboat(k, WHITE, WHITE, RED)), B.part("sail2", lambda k: V.sailboat(k, P["navy"], P["cream"], P["boat_orange"])), B.part("bird", V.seabird, .2)]


# -- Golden Harbour: big white yachts, a painted town, lights coming on, and a captain who has been for a swim --------------

def harbour_near():
    b = B.Near("#F9DFBA", "#D9B088", "#FFEFD6")
    k, on, pool = b.k, b.on, b.pool
    lounger(b, {"boat_teal": "navy"})
    _x, _y, z = on(0, 1.2)
    for i in range(24):  # a boardwalk right across, two steps behind the lounger
        x = -5.75 + .5 * i
        k.band(np.array([(x, .0, z + .13), (x, .85, z + .13), (x, 1.70, z + .13)]), np.tile([0, 0, 1.0], (3, 1)), P["wood"] if i % 2 else "#CC9058", None, .235, .07, sides=6, square=4, wet=.25)
    pool(0, 1.7, 1.0, 5.6, .1, .5)
    posts = [(-5.4, 1.5), (-2.75, 1.5), (2.75, 1.5), (5.4, 1.5)]
    for x, y in posts:
        k.turned([(.20, 0), (.17, .1), (.16, .95), (.24, 1.02), (.24, 1.16), (.12, 1.28), (0, 1.30)], [WHITE, WHITE, WHITE, P["navy"], P["navy"], P["navy"]], None, seg=14, at=(x, y, z + .1), wet=.4)
    for a, c in ((posts[0], posts[1]), (posts[2], posts[3])):  # fat rope between them
        k.pipe([((a[0], a[1], z + 1.02), .065), (((a[0] + c[0]) / 2, a[1] + .05, z + .62), .065), ((c[0], c[1], z + 1.02), .065)], lambda t: P["cream"] if int(t * 28) % 2 else P["sand"], None, sides=7, n=29, wet=.1)
    # Lamp posts with a string of lights across the top.
    for s in (-1, 1):
        x = s * 3.35
        k.pipe([((x, .6, z), .12), ((x, .6, z + .5), .085), ((x, .6, 4.55), .070)], P["navy"], None, sides=8, n=5, wet=.4)
        k.dot((x, .6, 4.72), .21, "#FFE7A6", None, seg=12, rings=8, wet=.6)
        k.turned([(.25, 0), (.10, .14), (0, .22)], P["navy"], None, seg=12, at=(x, .6, 4.86), wet=.4)
        pool(x, .6, .45, .6, .5)
    R.bulbs(k, (-3.35, .6, 4.50), (3.35, .6, 4.50), .30, 9, .085)
    for s in (-1, 1):
        R.bulbs(k, (s * 3.35, .6, 4.50), (s * 8.4, .9, 4.35), .45, 6, .085)
    # A lemon tree in a pot, and a lifebuoy on the rope.
    for x, y in ((4.05, 2.7),):
        px, py, pz = on(x, y)
        k.turned([(.32, 0), (.46, .50), (.50, .62), (.42, .64), (0, .58)], ["#D98A5E", "#D98A5E", "#E8A074", P["wood_dark"]], None, seg=16, at=(px, py, pz), wet=.2)
        k.pipe([((px, py, pz + .5), .075), ((px + .05, py, pz + 1.3), .06)], P["wood"], None, sides=6, n=3)
        r = random.Random(3)
        V.blobs(k, [(px + math.cos(i * 2.4) * .42 * (i > 0), py + math.sin(i * 2.4) * .36 * (i > 0), pz + 1.65 + .13 * (i % 4), .44) for i in range(9)], P["leaf"], P["leaf_light"], 4)
        for i in range(10):
            a = i * 2.4
            k.dot((px + math.cos(a) * .72, py + .25 + abs(math.sin(a)) * .45, pz + r.uniform(1.35, 2.15)), (.105, .105, .13), P["shell_light"], None, seg=8, rings=6, wet=.5)
        pool(x, y, .8, .95, .6)
    bx, by, bz = on(1.95, 2.0)
    for i in range(8):
        a0, a1 = 6.2832 * i / 8, 6.2832 * (i + 1) / 8
        k.pipe([((bx + math.cos(a) * .40, by + .25 * math.sin(a), bz + .50 + math.sin(a) * .40), .125) for a in np.linspace(a0, a1, 4)], P["coral"] if i % 2 else WHITE, None, sides=9, n=5, wet=.5, caps=False)
    pool(1.95, 2.0, .30, .60, .2)
    return b.done("near")


def harbour_vista():
    k = K.Props()
    r = random.Random(9)
    V.ridge(k, [(-40, 9), (-30, 11), (-20, 9.5), (-11, 6.4), (-4, 4.6), (3, 5.4), (10, 8.4), (17, 12.5), (25, 14), (40, 12)], 134, 36, two("#6F9A66", "#C9B27E", 5, 12), 76, 9, 5, .16, 14, .75)
    # The painted town, terrace over terrace.
    paint = ["#FFD9A8", "#FFC08E", "#F7A58A", "#FFE9C9", "#FFB9A6", "#F9CF8A", P["cream"]]
    up = lambda d: 3.0 + 9.5 * C.smooth(2, 22, abs(d + 1)) + (3.5 if d > 0 else 0) * C.smooth(6, 20, d)
    for row in range(5):
        for i in range(17):
            d = -25 + 50 * i / 16 + r.uniform(-.7, .7) + (row % 2) * 1.4
            f, z = 96 + row * 7.5, .4 + up(d) * row / 4.2
            w, h = r.uniform(5.0, 7.2), r.uniform(5.2, 8.4) * (1.0 if row else .85)
            fl = 3 if h > 6.2 else 2
            if row == 0:
                R.wing(k, spot(d, f, z), math.radians(d) * .6, w, 5, h, r.choice(paint), WHITE, fl, 2, r.choice([RED, "#E58A5E", "#D9744E"]), .34, R.EVENING, seed=row * 20 + i)
            else:  # the ones behind only show their tops
                o = spot(d, f, z)
                V.block(k, o, w, 5, h, r.choice(paint), math.radians(d) * .6, .9, 10, r.choice([RED, "#E58A5E", "#D9744E"]))
                for q in (-.27, 0, .27):
                    n = spot(d + math.degrees(q * w / f), f - 2.75, z + h * .56)
                    k.sheet(lambda u, v, n=n: np.stack([n.x + (u - .5) * .95, n.y + u * 0, n.z + (v - .5) * 1.7], 1), 1, 1, R.EVENING[0], None, wet=.4, flip=(n.x, n.y - 5, n.z))
    for i in range(22):  # cypresses
        d = r.uniform(-25, 25)
        f = r.choice([101, 109, 117])
        o = spot(d, f, .4 + up(d) * (f - 96) / 7.5 / 4.2)
        k.dot((o.x, o.y, o.z + 4.4), (.95, .95, 4.6), "#3C7A58", None, seg=7, rings=5, wet=.1)
    # The opera on the point: ours, with a green lantern and a flag.
    o = spot(2.2, 90, .8)
    R.wing(k, o, .05, 17, 8, 8.5, "#FFE9C9", WHITE, 3, 7, None, .3, R.EVENING, seed=3)
    R.wing(k, (o.x, o.y, o.z + 8.5), .05, 8, 6, 4.6, "#FFE9C9", WHITE, 1, 4, None, .3, R.EVENING, seed=4)
    R.cupola(k, o.x, o.y, o.z + 13.1, 3.0, "#5FB59B")
    for s in (-1, 1):
        R.cupola(k, o.x + s * 7.2, o.y + 1.5, o.z + 8.6, 1.5, "#5FB59B")
    # The quay, its palms and its lamps.
    V.ridge(k, [(-40, 1.0), (0, .95), (40, 1.0)], 82, 5, two("#EBD3B0", "#D9BE9C", 3, 6), 40, 4, 3, 0, 9, .25)
    R.grove(k, -25, 25, 13, 85, 87, 7.0, 7, 1.0)
    first = len(k.v)
    for d in np.linspace(-25, 25, 21):
        o = spot(d, 82.6, 3.1)
        k.dot((o.x, o.y, o.z), .34, "#FFE7A6", None, seg=7, rings=5)
    V.glow(k, first, .9)
    for d in np.linspace(-25, 25, 21):
        o = spot(d, 82.6, 0)
        k.pipe([((o.x, o.y, .5), .10), ((o.x, o.y, 3.0), .08)], P["navy"], None, sides=4, n=2)
    # The boats: three great ones, and a forest of masts behind.
    R.yacht(k, spot(-10.2, 63, -.1), math.pi - .12, 15, WHITE, "navy", 3, False)
    R.yacht(k, spot(9.4, 68, -.1), .15, 17, WHITE, P["boat_teal"], 3, False)
    R.yacht(k, spot(20.5, 52, -.1), math.pi + .15, 11, "#35507A", P["shell_light"], 2, False)
    for i in range(17):
        d = -23 + 46 * i / 16 + r.uniform(-.7, .7)
        o = spot(d, 74 + r.uniform(-2, 2))
        s = r.uniform(1.5, 2.3)
        with k.at(o, math.pi / 2 + r.uniform(-.2, .2), s):
            k.sheet(lambda u, v: np.stack([(u * 2 - 1) * 1.3, np.cos(v * np.pi) * .5 * np.sqrt(np.clip(1 - np.abs(u * 2 - 1) ** 2.6, 0, 1)), .5 - np.sin(v * np.pi) * .6], 1), 6, 4, r.choice([WHITE, WHITE, P["navy"], P["boat_teal"]]), None, wet=.6, flip=(0, 0, .4))
            k.pipe([((0, 0, .3), .045), ((0, 0, 4.2), .028)], WHITE, None, sides=4, n=2)
    return [scene(k), B.part("dog", A.dog), B.part("tail", A.dog_tail), B.part("drops", A.drops, .1), B.part("sail", lambda k: V.sailboat(k, WHITE, "#FFE9CF", P["navy"])), B.part("bird", V.seabird, .2)]


# -- Coral Grand: the grandest hotel in the world, and its flamingos --------------------------------------------------------

ROSE, ROSE2 = "#E5607E", "#FFF0DF"  # domes striped like parasols: nobody else's


def rose_dome(k, x, y, z, r, seg=16):
    prof = [(r * .86, 0), (r * .86, r * .55), (r * 1.06, r * .62), (r * 1.06, r * .80), (r * 1.0, r * .84), (r * 1.02, r * 1.10), (r * .86, r * 1.50), (r * .55, r * 1.82), (r * .18, r * 2.02), (0, r * 2.04)]
    path = np.array(prof)

    def f(u, v):
        q = v * (len(path) - 1)
        rr, h = (np.interp(q, range(len(path)), path[:, i]) for i in (0, 1))
        a = u * 6.2832
        return np.stack([x + np.cos(a) * rr, y + np.sin(a) * rr, z + h], 1)
    k.sheet(f, seg, 7, lambda u, v: WHITE if v < .44 else (ROSE if int(u * seg / 2 + .01) % 2 else ROSE2), None, wet=.4, loop=True, flip=(x, y, z + r))
    k.pipe([((x, y, z + r * 1.95), r * .10), ((x, y, z + r * 2.7), r * .03)], P["shell_light"], None, sides=4, n=2, wet=.5)


def grand_near():
    b = B.Near("#FCE4BE", "#E6B98C", "#FFF1D8")
    k, on, pool = b.k, b.on, b.pool
    first = len(k.v)
    R.daybed(k, *on(0, 3.6), SEAT)
    R.recolour(k, first, {"coral": ROSE, "boat_teal": P["shell_light"], "wood": WHITE, "wood_dark": P["cream"]})
    pool(.05, 3.7, 1.55, 1.85, .35, .75)
    pool(1.55, 3.95, .42, .50, .2)
    # A rose carpet from the bed to the hotel, between white balustrades with urns.
    _x, _y, z = on(0, 0)

    def rug(u, v):
        return np.stack([(u - .5) * 2.3, 2.3 - 6.6 * v, np.interp(v, [0, .5, 1], [z + .04, z + .05, z + .02]) + .02 * np.sin(v * 22)], 1)
    k.sheet(rug, 10, 12, lambda u, v: P["shell_light"] if u < .1 or u > .9 else ROSE, None, wet=.08, flip=(0, 0, -5))
    for s in (-1, 1):
        for i in range(8):
            x, y = s * (2.0 + .52 * i), .7 - .10 * i
            k.turned([(.10, 0), (.17, .22), (.08, .46), (.13, .58), (.13, .64)], WHITE, None, seg=9, at=(x, y, z), wet=.3)
        k.pipe([((s * 1.8, .74, z + .70), .13), ((s * 5.8, -.04, z + .70), .13)], WHITE, None, sides=8, n=3, wet=.3)
        pool(s * 3.8, .4, .55, 2.0, .3, .5)
        x, y = s * 1.75, .75
        k.turned([(.30, 0), (.30, .80), (.36, .84), (.36, .96), (.12, 1.02), (.14, 1.12), (.40, 1.36), (.46, 1.56), (.40, 1.58), (0, 1.50)], WHITE, None, seg=16, at=(x, y, z - .05), wet=.35)
        V.blobs(k, [(x + math.cos(i * 1.26) * .27 * (i < 5), y + math.sin(i * 1.26) * .24 * (i < 5), z + (1.66 if i < 5 else 1.90), .27) for i in range(6)], "#E8447E", "#FF9DBB", 2)
        pool(x, y, .5, .65, .5)
    K.umbrella(k, *on(3.6, 2.2), ROSE, (.10, .06))
    pool(3.6, 2.2, 1.3, 1.5, 1.4)
    rocks(b, ((6.4, 2.0, .7),))
    return b.done("near")


def grand_vista():
    k = K.Props()
    wall, wall2, trim = "#FF9F87", "#FFB59A", "#FFF0DF"
    for s in (-1, 1):  # one crescent with its arms round the beach, stepping up to a single tower
        for i, (d, f, w, h, fl, bays) in enumerate(((20.5, 92, 13, 12.5, 4, 4), (14.4, 103, 14, 20.5, 6, 4), (8.4, 113, 13.5, 28.5, 8, 4), (3.6, 120, 9, 36, 10, 3))):
            o, a = spot(s * d, f, 1.0), s * math.radians(26 - i * 7)
            R.wing(k, o, a, w, 8, h, wall if i % 2 else wall2, trim, fl, bays, seed=i + (s > 0) * 9)
            for q in (-1, 1):
                rose_dome(k, o.x + math.cos(a) * q * w * .40, o.y + math.sin(a) * q * w * .40 + 1.5, 1.0 + h, 1.75 + .15 * i, 10)
            for q in (-.5, 0, .5):  # awnings along the garden
                c = Vector((o.x + math.cos(a) * q * w * .62, o.y + math.sin(a) * q * w * .62, 0)) + Vector((-math.sin(a), math.cos(a), 0)) * 4.0
                with k.at((c.x, c.y, 4.6), a):
                    k.sheet(lambda u, v: np.stack([(u - .5) * w * .26, v * 1.7, -1.1 * v ** 1.4], 1), 6, 1, lambda u, v: ROSE if int(u * 6) % 2 else WHITE, None, wet=.1, back=True, flip=(0, 0, -9))
    o = spot(0, 122, 1.0)
    R.wing(k, o, 0, 13, 11, 37, wall2, trim, 12, 4, seed=30)
    for q in (-1, 1):
        rose_dome(k, o.x + q * 5.4, o.y + 4, 38, 1.9, 10)
    k.turned([(5.0, 0), (5.0, 2.4), (5.6, 2.7), (5.6, 3.4)], [trim, wall, trim], None, seg=20, at=(o.x, o.y + 1, 37.5), wet=.2)
    rose_dome(k, o.x, o.y + 1, 39.4, 4.3, 20)
    # Its crown jewel: a great scallop shell over the tower's door side.
    with k.at((o.x, o.y + 6.1, 30.0)):
        for i in range(9):
            a = math.pi * (.06 + .88 * i / 8)
            L = 5.2 * (.80 + .20 * math.sin(a))
            k.pipe([((0, .1, 0), .30), ((math.cos(a) * L * .55, .45, math.sin(a) * L * .55), .62), ((math.cos(a) * L, .25, math.sin(a) * L), .78)], P["cream"] if i % 2 else "#FFD3C2", None, sides=7, n=6, wet=.5, flat=.6, up=(0, 1, 0))
        k.dot((0, .8, .2), .85, "#FFFDF4", None, seg=14, rings=9, wet=.95)
    R.lawn(k, -40, 40, 72, 14, 1.5, 2)
    for d in (-10.5, 10.5):
        R.falls(k, spot(d, 68, .6), 11, 4, 1.15, 4.2)
    r = random.Random(2)
    V.blobs(k, [(*spot(d, 88 + (i % 3) * 3, 2.0), 1.9 + .5 * (i % 2)) for i, d in enumerate(np.linspace(-24, 24, 26))], "#2F8F45", "#69BE52", 5)
    V.blobs(k, [(*spot(d, 74 + (i % 2) * 2, 1.5), r.uniform(.6, .9)) for i, d in enumerate(np.linspace(-23, 23, 30))], PINKS[0], PINKS[1], 5, 7, 4)
    R.grove(k, -25, -15, 8, 60, 84, 7.5, 3, .8)
    R.grove(k, 15, 25, 8, 60, 84, 7.5, 4, .8)
    R.grove(k, -8, -2, 4, 74, 84, 6.5, 5, 1.0)
    R.grove(k, 2, 8, 4, 74, 84, 6.5, 6, 1.0)
    R.strand(k, 50, 9)
    R.parasols(k, -22, 22, 12, 53, .5, [ROSE, P["cream"]], 1.05)
    return [scene(k), B.part("flamingo", A.flamingo), B.part("sail", lambda k: V.sailboat(k, WHITE, WHITE, ROSE)), B.part("sail2", lambda k: V.sailboat(k, P["cream"], "#FFD3C2", WHITE)), B.part("bird", V.seabird, .2)]


BUILD = {"cats": (cats_near, cats_vista), "lagoon": (lagoon_near, lagoon_vista), "riviera": (riviera_near, riviera_vista), "harbour": (harbour_near, harbour_vista), "grand": (grand_near, grand_vista)}
