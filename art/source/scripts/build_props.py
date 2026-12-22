"""Boats, floating junk, seaweed, the best line and what lies on the sea floor (bible CV-4, CV-8, CV-10 to CV-14, BU-2 to
BU-5). Run:
  blender -b --factory-startup -P art/source/scripts/build_props.py [-- hazard_barrel ...]
Writes art/export/<name>.glb; z = 0 is the waterline (the floor itself for floor_*). Forward is +Y here, -Z in the game.
Seaweed is drawn with the island shader: UV.x = how loose a point is, so it sways."""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import lib_props as K  # noqa: E402
import lib_sculpt as C  # noqa: E402
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402
from lib_sculpt import Paint, ball, blend, limb, smooth  # noqa: E402

P, WHITE, INK = S.PALETTE, "#FFFFFF", "#18202C"
SKIN, HAIR = "#F2B48C", "#7A4A28"
LANE_HALF = 12.0  # Tune.LANE_HALF


def boat(stripe):
    """A tubby speedboat with a tubbier captain, who is waving and not looking where he's going."""
    def build(k):
        col, cream = P[stripe], P["cream"]
        half = C.pchip([-2.30, -2.05, -1.2, 0, .9, 1.55, 2.0, 2.28], np.array([[.72], [.96], [1.08], [1.06], [.90], [.62], [.30], [.0]]))
        sheer = lambda y: .56 + .26 * smooth(.2, 2.2, y)  # the rail climbs to the bow

        def rail(u):  # once round the outline, evenly: starboard forward, port back, square-ish stern
            t = np.asarray(u) % 1.0
            y = np.interp(t, [0, .06, .25, .44, .5, .56, .75, .94, 1], [-2.30, -2.05, 0, 1.9, 2.28, 1.9, 0, -2.05, -2.30])
            side = np.where(t < .5, 1, -1)
            x = half(y)[:, 0] * side
            edge = np.clip(np.minimum(t, 1 - t) / .06, 0, 1)
            return x * np.where(y < -2.05, edge ** .35, 1), y

        # v goes from under the water, up the side, over the fat rail and down inside to the floor
        vs = np.array([0, 2 / 12, 4 / 12, 5 / 12, 7 / 12, 8 / 12, 9 / 12, 10 / 12, 1])
        wide = np.array([.55, .84, .95, 1.0, 1.02, 1.0, .91, .85, .80])
        high = np.array([-.42, -.14, .20, .46, .88, 1.10, 1.08, .92, .30])  # as a share of the rail's height

        def hull(u, v):
            x, y = rail(u)
            w, h = np.interp(v, vs, wide), np.interp(v, vs, high)
            top = sheer(y)
            z = np.where(h < 0, h, h * top)
            return np.stack([x * w, y * (1 - (1 - w) * .62) - .02, z], 1)
        k.sheet(hull, 30, 12, lambda u, v: (cream if v < 2 / 12 else col if v < 4 / 12 else WHITE if v < .58 else cream if v < .83 else P["wood"]), None, wet=.75, loop=True, flip=(0, 0, .1))

        def floor(u, v):
            x, y = rail(u)
            return np.stack([x * .80 * v, (y * .876 - .02) * v, np.full(len(v), .20) + .06 * v * (sheer(y) * .30 > .2)], 1)
        k.sheet(floor, 18, 1, P["wood"], None, wet=.3, loop=True, flip=(0, 0, -5))

        def deck(u, v):  # the domed foredeck, with a stripe down the middle
            y = .62 + 1.52 * u
            s = v * 2 - 1
            w = np.maximum(half(y)[:, 0] * .93, .03)
            return np.stack([s * w, y, sheer(y) * 1.05 + .17 * (1 - s * s) * (1 - .5 * u) - .02], 1)
        k.sheet(deck, 6, 10, lambda u, v: col if .30 < v < .70 else WHITE, None, wet=.8, flip=(0, 1, -5))
        k.band([(-.93, .62, .62), (-.6, .60, .78), (0, .58, .84), (.6, .60, .78), (.93, .62, .62)], np.tile([0, -.3, 1.0], (5, 1)), cream, None, .05, .06, sides=6, wet=.5)

        def glass(u, v):  # a wraparound windscreen
            a = (u - .5) * 2.5
            r = .84 - .10 * v
            return np.stack([np.sin(a) * r, .10 + np.cos(a) * r * .86 - .22 * v, .72 + .42 * v - .12 * (np.abs(u - .5) * 2) ** 3 * v], 1)
        k.sheet(glass, 10, 1, P["water_pale"], None, wet=.95, back=True, flip=(0, .1, .8))
        k.pipe([(tuple(glass(np.array([u]), np.array([1.0]))[0]), .040) for u in np.linspace(0, 1, 9)], cream, None, sides=5, n=10, wet=.6)

        def ring(u, v):  # life ring on the foredeck
            a, b = u * 2 * np.pi, v * 2 * np.pi
            q = .27 + .095 * np.cos(b)
            return np.stack([np.cos(a) * q, 1.28 + np.sin(a) * q, .985 - .10 * np.sin(a) * .5 + .075 * np.sin(b)], 1)
        k.sheet(ring, 16, 6, lambda u, v: P["coral"] if int(u * 8) % 2 else WHITE, None, wet=.6, loop=True)
        for y in (-.42, -1.42):  # quilted benches
            for z, wy, h, c_ in ((.42, .26, .13, cream), (.56, .25, .085, col)):
                line = [(x, y, z) for x in np.linspace(-.80, .80, 2)]
                k.band(line, np.tile([0, 0, 1.0], (2, 1)), c_, None, wy, h, sides=12, wet=.4, square=3)
        with k.at((0, -2.40, 0)):  # outboard motor
            k.turned(C.curve([(.001, .30), (.27, .33), (.33, .55), (.32, .86), (.24, 1.02), (.001, 1.06)], 8), P["navy"], None, seg=12, wet=.85, squash=(1, .86))
            k.turned([(.335, .56), (.35, .60), (.35, .68), (.335, .72)], cream, None, seg=12, wet=.6, squash=(1, .86))
            k.pipe([((0, -.02, .40), .13), ((0, -.04, -.35), .10)], P["navy"], None, sides=7, n=2, wet=.8)
        captain(k, .16, -.46)
    return build


def captain(k, x, y):
    """Round, sunburnt and delighted, one arm up. Same family as the swimmer: ping-pong eyes, moustache, no neck."""
    with k.at((x, y, 0)):
        tum = C.curve([(.24, .46), (.38, .62), (.415, .80), (.375, .99), (.29, 1.16), (.15, 1.28), (.001, 1.32)], 14)
        k.turned(tum, [P["navy"] if i % 4 >= 2 else P["cream"] for i in range(len(tum) - 1)], None, seg=12, wet=.12, squash=(1, .88))
        k.dot((0, .06, 1.48), (.335, .32, .32), SKIN, None, seg=14, rings=9, wet=.45)
        k.dot((0, .40, 1.47), (.095, .10, .085), "#F09A78", None, seg=9, rings=6, wet=.5)
        for s in (-1, 1):
            k.pipe([((s * .02, .39, 1.385), .055), ((s * .15, .37, 1.355), .070), ((s * .26, .31, 1.39), .025)], HAIR, None, sides=7, n=6, wet=.25)
            k.dot((s * .325, .03, 1.48), (.06, .075, .085), SKIN, None, seg=7, rings=5, wet=.45)
        K.eyes(k, [(-.125, .27, 1.64), (.125, .27, 1.64)], .115, (0, .55, .80))
        # The cap: white, fat and a size too small.
        k.turned(C.curve([(.29, 1.70), (.30, 1.78), (.37, 1.86), (.33, 1.95), (.16, 1.985), (.001, 1.99)], 7), WHITE, None, seg=14, at=(0, -.07, 0), wet=.2)
        k.turned([(.295, 1.695), (.318, 1.72), (.318, 1.77), (.30, 1.80)], P["navy"], None, seg=14, at=(0, -.07, 0), wet=.3)
        k.dot((0, .20, 1.735), (.22, .15, .035), P["navy"], None, seg=12, rings=5, wet=.8)
        k.pipe([((-.28, 0, 1.12), .115), ((-.58, .04, 1.32), .100), ((-.66, .02, 1.72), .092)], P["cream"], None, sides=7, n=6, wet=.12)
        k.pipe([((.26, .06, 1.08), .115), ((.44, .28, .96), .100), ((.36, .50, .96), .090)], P["cream"], None, sides=7, n=5, wet=.12)
        for at, r in (((-.665, .02, 1.88), (.115, .085, .13)), ((.33, .56, .97), (.10, .10, .09))):
            k.dot(at, r, SKIN, None, seg=9, rings=6, wet=.45)
        k.pipe([((-.60, .03, 1.86), .045), ((-.52, .04, 1.92), .040)], SKIN, None, sides=6, n=2, wet=.45)

        def wheel(u, v):
            a, b = u * 2 * np.pi, v * 2 * np.pi
            q = .22 + .038 * np.cos(b)
            return np.stack([.10 + np.cos(a) * q, .62 - .30 * np.sin(a) * q + .034 * np.sin(b), .90 + np.sin(a) * q], 1)
        k.sheet(wheel, 10, 4, INK, None, wet=.6, loop=True)


def barrel(k):
    K.barrel(k)


def log(k):
    """A fat driftwood log with a sprig still hopefully growing on it."""
    K.log(k, (-1.40, 0, 0), (1.40, .02, 0), .44, 4, 14, (P["wood"], P["sand"], P["sand_wet"]), .06)
    K.log(k, (.45, .10, .24), (.72, .48, .62), .145, 2, 9, (P["wood"], P["sand"], P["sand_wet"]), .02)
    for a, y in ((.4, .27), (1.9, .24), (3.4, .20)):
        at = Vector((.72 + math.cos(a) * .17, .50 + math.sin(a) * .17, .70))
        k.dot(at, (y, .115, .045), P["leaf_light"], None, seg=9, rings=5, rot=Matrix.Rotation(a, 3, "Z") @ Matrix.Rotation(-.35, 3, "Y"), wet=K.WAXY)
    for x, a, r in ((-.75, .25, .14), (-.18, -.30, .11), (-.98, -.55, .09)):  # knots
        n = Vector((0, math.sin(a), math.cos(a)))
        k.dot(Vector((x, 0, 0)) + n * .435, (r * 1.35, r, .035), P["wood_dark"], None, seg=10, rings=5, rot=C.look_at(n, (0, 1, 0)), wet=.3)
        k.dot(Vector((x, 0, 0)) + n * .465, (r * .62, r * .45, .022), P["wood"], None, seg=8, rings=4, rot=C.look_at(n, (0, 1, 0)), wet=.3)


def seaweed(k):
    """A slick of ribbons, all combed one way by the sea, with a few floats. Built 2.6 m in radius."""
    rng, r = random.Random(7), 2.6
    for i in range(24):
        a, d = i * 2.39996, math.sqrt((i + .5) / 24) * r * .78
        yaw, n = .5 + rng.uniform(-.40, .40), rng.uniform(1.2, 1.9)
        ahead = np.array([math.cos(yaw), math.sin(yaw), 0])
        across = np.array([-ahead[1], ahead[0], 0])
        c = np.array([math.cos(a) * d, math.sin(a) * d, rng.uniform(.02, .15)])
        amp, ph, m = rng.choice((-1, 1)) * rng.uniform(.14, .24), rng.uniform(0, 2), 10
        t = np.linspace(0, 1, m)
        pts = c + ahead * (n * (t - .5))[:, None] + across * (amp * np.sin(t * 5.4 + ph))[:, None] + np.array([0, 0, .035]) * np.sin(t * 9)[:, None]
        wide = (.05 + .20 * np.sin(np.pi * np.clip(t * .92 + .04, 0, 1)) ** .8)
        first = len(k.v)
        k.band(pts, np.tile([0, 0, 1.0], (m, 1)), P["seaweed"] if i % 3 else "#2E9484", None, list(wide), .05, sides=6, wet=.7)
        k.sway(first, lambda p, s=c - ahead * n * .5: (p - s) @ ahead / n)
        if i % 3 == 0:
            for q in (3, 6):
                k.dot(pts[q] + across * (wide[q] + .03) + [0, 0, .03], .105, "#2E9484", None, seg=7, rings=5, wet=.9)


def best_line(k):
    """A gold garland right across the course, with a pennant at each end (CV-4)."""
    n, wide = 24, LANE_HALF + .9
    for i in range(n):  # fat beads, turn about
        x = C.lerp(-wide, wide, (i + .5) / n)
        gold = i % 2 == 0
        w, r = (.40, .235) if gold else (.36, .185)
        k.turned([(r * .55, -w), (r * .92, -w * .82), (r, 0), (r * .92, w * .82), (r * .55, w)], P["best"] if gold else P["cream"], None, seg=9, at=(x, 0, .03), rot=C.look_at((1, 0, 0)), wet=.8)
    for s in (-1, 1):
        x = s * wide
        prof = C.curve([(.001, -.30), (.40, -.24), (.54, .02), (.44, .30), (.24, .50), (.14, .62), (.001, .66)], 12)
        k.turned(prof, [WHITE if .10 < (p[1] + q[1]) / 2 < .30 else P["best"] for p, q in zip(prof, prof[1:])], None, seg=14, at=(x, 0, 0), wet=.8)
        k.pipe([((x, 0, .5), .080), ((x, 0, 2.5), .070)], P["cream"], None, sides=7, n=2, wet=.4)
        k.dot((x, 0, 2.55), .14, P["best"], None, seg=9, rings=6, wet=.8)

        def flag(u, v, s=s, x=x):
            q = v * 2 - 1
            return np.stack([x - s * (.05 + u * 1.35), q * .48 * (1 - .75 * u) + .05 * np.sin(u * 6), 2.30 + .08 * np.sin(u * 7) * np.minimum(u * 2, 1)], 1)
        k.sheet(flag, 10, 4, lambda u, v: WHITE if .2 < u < .4 else P["best"], None, wet=K.CLOTH, back=True, flip=(x, 0, -3))


# -- the sea floor: soft, quiet shapes in the water's own colours (CV-12) -----------------------------------------------------

def reef(k):
    """Brain corals and pebbles, in a huddle."""
    rng = random.Random(3)
    cols = [P["floor_1"], P["floor_2"], P["floor_3"], P["floor_4"]]
    for i in range(5):
        a, d, s = i * 1.32, .42 + .24 * i, rng.uniform(.45, .88)
        folds = 5 + i % 3

        def f(u, v, s=s, folds=folds, i=i):
            b, q = u * 2 * np.pi, v * np.pi * .56
            r = s * (1 + (.045 * np.cos(b * folds + 2.2 * np.sin(q * 3 + i)) * np.sin(q) if i % 2 == 0 else 0))
            return np.stack([np.cos(b) * np.sin(q) * r, np.sin(b) * np.sin(q) * r * .88, np.cos(q) * r * .62 + s * .05], 1)
        with k.at((math.cos(a) * d, math.sin(a) * d, 0), i):
            k.sheet(f, 14, 5, cols[i % 4], None, wet=.1, loop=True, flip=(0, 0, 0))


def kelp(k):
    """Broad ribbons leaning with the current."""
    for i in range(7):
        a = i * 2.4
        p = np.array([math.cos(a), math.sin(a), 0]) * (.25 + .13 * i)
        path = C.curve([p, p + [.16, .35, .30], p + [.02, .90, .50], p + [.22, 1.50, .55]], 9)
        m = len(path)
        t = np.linspace(0, 1, m)
        k.band(path, np.tile([0, -.3, 1.0], (m, 1)), P["floor_1"] if i % 2 else P["floor_3"], None, list((.06 + .17 * np.sin(np.pi * np.clip(t * .9 + .08, 0, 1)))), .05, sides=6, wet=.1)


def anchor(k):
    """Somebody's. Half buried."""
    c = P["floor_3"]
    k.pipe([((0, -1.12, .17), .17), ((0, 1.0, .26), .14)], c, None, sides=8, n=2, wet=.1)
    k.pipe([((-.58, .62, .25), .12), ((.58, .62, .25), .12)], c, None, sides=7, n=2, wet=.1)
    for s in (-1, 1):
        k.dot((s * .62, .62, .25), .16, c, None, seg=8, rings=5, wet=.1)
        k.pipe([((s * 1.18, -.30, .16), .03), ((s * .98, -.62, .16), .25), ((s * .84, -.84, .16), .16)], c, None, sides=7, n=6, wet=.1, flat=.5)
    k.pipe([((-1.0, -.60, .16), .12), ((-.68, -1.02, .16), .15), ((0, -1.24, .16), .19), ((.68, -1.02, .16), .15), ((1.0, -.60, .16), .12)], c, None, sides=7, n=10, wet=.1)

    def eye(u, v):
        a, b = u * 2 * np.pi, v * 2 * np.pi
        q = .25 + .085 * np.cos(b)
        return np.stack([np.cos(a) * q, 1.26 + np.sin(a) * q, .26 + .085 * np.sin(b)], 1)
    k.sheet(eye, 14, 5, c, None, wet=.1, loop=True)
    k.dot((.55, -1.02, 0), (.78, .5, .30), P["floor_4"], None, seg=14, rings=6, wet=.1)


def star(k):
    K.starfish(k, 0, 0, 0, 1.0, .2, P["floor_2"])
    for x, y, r in ((1.3, .9, .28), (1.0, 1.35, .20), (-1.2, -.8, .24)):
        k.dot((x, y, .05), (r, r * .85, r * .5), P["floor_4"], None, seg=9, rings=5, wet=.1)


BUILD = {"hazard_boat_navy": boat("navy"), "hazard_boat_orange": boat("boat_orange"), "hazard_boat_teal": boat("boat_teal"),
         "hazard_barrel": barrel, "hazard_log": log, "hazard_seaweed": seaweed, "best_line": best_line,
         "floor_reef": reef, "floor_kelp": kelp, "floor_anchor": anchor, "floor_star": star}
for name in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else BUILD:
    S.reset_scene()
    k = K.Props()
    BUILD[name](k)
    ob = k.finish(name, shade=.30 if name.startswith("floor") else .55, cool=1.6, uv="loose" if name == "hazard_seaweed" else "rest")
    ob.vertex_groups.clear()
    export_glb(name, [ob])
