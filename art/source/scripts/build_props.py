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
from mathutils import Matrix, Vector  # noqa: E402

import lib_character as L  # noqa: E402
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402

P, W, WHITE, INK = S.PALETTE, "still", "#FFFFFF", "#18202C"
SKIN, HAIR = "#F2B48C", "#7A4A28"
LANE_HALF = 12.0  # Tune.LANE_HALF


def disc(r, n, x=0, y=0):
    ry = r[1] if isinstance(r, tuple) else r
    rx = r[0] if isinstance(r, tuple) else r
    return [(x + math.cos(2 * math.pi * i / n) * rx, y + math.sin(2 * math.pi * i / n) * ry) for i in range(n)]


def boat(stripe):
    """A tubby speedboat with a tubbier captain, who is waving and not looking where he's going."""
    def build(k):
        col, cream = P[stripe], P["cream"]
        side = [(.70, -2.28), (1.00, -1.95), (1.08, -.80), (1.02, .45), (.72, 1.45), (.28, 2.15)]
        hull = side + [(-x, y) for x, y in side[::-1]]
        k.plate(hull, [(-.40, .72, cream), (-.05, .95, col), (.24, 1.0, cream), (.52, 1.03, cream), (.64, .98, cream), (.62, .84, cream), (.34, .78, P["wood"])], P["wood"], W, levels=2)
        nose = [(.86, .55), (.66, 1.30), (.24, 1.86), (-.24, 1.86), (-.66, 1.30), (-.86, .55)]
        k.plate(nose, [(.40, 1.0, cream), (.66, 1.0, cream), (.78, .82, col), (.82, .55, col)], col, W, levels=2)
        k.tube([((-.84, .42, .70), (.07, .16)), ((-.50, .66, .98), (.07, .24)), ((.50, .66, .98), (.07, .24)), ((.84, .42, .70), (.07, .16))], P["water_pale"], W, sides=6, levels=1, up=(0, 1, 0))
        k.ring((0, 1.22, .84), .27, (.10, .08), lambda i: P["coral"] if (i // 3) % 2 else cream, W, seg=18, tube=6)  # life ring
        for y in (-.35, -1.35):
            k.plate([(-.70, y - .24), (.70, y - .24), (.70, y + .24), (-.70, y + .24)], [(.34, 1, None), (.62, 1.02, None), (.70, .86, None)], col, W, levels=2)
        k.plate(disc((.36, .30), 10, 0, -2.38), [(-.20, .7, None), (.30, 1.0, None), (.85, 1.0, None), (1.0, .7, None)], P["navy"], W, levels=1)
        x, y = .18, -.42  # the captain
        k.ball((x, y, .95), (.36, .30, .40), P["cream"], W, seg=12, rings=8)
        for z in (.82, 1.02):
            k.ring((x, y, z), (.355, .295), (.02, .05), P["navy"], W, seg=16, tube=5)
        k.ball((x, y + .04, 1.52), (.33, .32, .31), SKIN, W, seg=13, rings=8)
        k.ball((x, y + .36, 1.46), (.09, .10, .08), SKIN, W, seg=8, rings=6)
        for s in (-1, 1):
            k.ball((x + s * .11, y + .34, 1.36), (.13, .07, .06), HAIR, W, seg=8, rings=5)
            k.ball((x + s * .13, y + .25, 1.66), .105, WHITE, W, seg=9, rings=6)
            k.ball((x + s * .12, y + .33, 1.70), (.05, .04, .055), INK, W, seg=7, rings=5)
        k.plate(disc(.31, 11, x, y - .06), [(1.68, .9, None), (1.76, 1.0, None), (1.90, 1.12, None), (1.98, .8, None)], WHITE, W, levels=1)
        k.ring((x, y - .06, 1.74), .29, (.035, .05), P["navy"], W, seg=16, tube=5)
        k.tube([((x - .30, y, 1.10), .10), ((x - .62, y + .05, 1.38), .09), ((x - .66, y + .02, 1.78), .09)], P["cream"], W, sides=6, levels=1)
        k.ball((x - .66, y + .02, 1.90), .12, SKIN, W, seg=8, rings=6)
        k.tube([((x + .28, y + .08, 1.05), .10), ((x + .34, y + .44, .92), .09)], P["cream"], W, sides=6, levels=1)
        k.ball((x + .34, y + .50, .92), .11, SKIN, W, seg=8, rings=6)
    return build


def barrel(k):
    ys = [(-.78, .47), (-.45, .60), (0, .66), (.45, .60), (.78, .47)]
    k.tube([((0, y, 0), r) for y, r in ys], P["wood"], W, sides=10, levels=1, crisp=True)
    turn = Matrix.Rotation(math.pi / 2, 3, "X")
    for y, r in ((-.56, .565), (-.22, .65), (.22, .65), (.56, .565)):
        k.ring((0, y, 0), r * .985, (.05, .075), P["navy"], W, seg=20, tube=6, rot=turn)
    k.ball((.10, 0, .66), (.12, .12, .07), P["cream"], W, seg=8, rings=5)


def log(k):
    k.tube([((-1.35, 0, 0), .42), ((-.5, .05, .02), .47), ((.4, -.04, 0), .44), ((1.35, 0, 0), .40)], P["wood"], W, sides=8, levels=1, crisp=True)
    for s, r in ((-1, .33), (1, .31)):
        k.ball((s * 1.36, 0, 0), (.05, r, r), P["sand"], W, seg=10, rings=6)
        k.ball((s * 1.39, 0, 0), (.04, r * .5, r * .5), P["wood"], W, seg=8, rings=5)
    k.tube([((.45, .1, .28), .16), ((.66, .42, .55), .13)], P["wood"], W, sides=6, levels=1)
    k.ball((.68, .45, .58), (.10, .10, .08), P["sand"], W, seg=7, rings=5)
    for a, y in ((.5, .66), (1.7, .60)):
        k.ball((.68 + math.cos(a) * .24, .45 + math.sin(a) * .22, .64), (.24, .12, .05), P["leaf_light"], W, seg=9, rings=5, rot=Matrix.Rotation(a, 3, "Z"))
    for x, y in ((-.7, .12), (-.35, -.10), (-.05, .14)):
        k.ball((x, y, .43), (.13, .10, .05), P["wood_dark"], W, seg=7, rings=4)


def seaweed(k):
    """A slick of it, all combed one way by the sea. Built 2.6 m in radius."""
    rng, r = random.Random(7), 2.6
    for i in range(30):
        a, d = i * 2.39996, math.sqrt((i + .5) / 30) * r * .78
        x, y = math.cos(a) * d, math.sin(a) * d
        yaw, n = .5 + rng.uniform(-.45, .45), rng.uniform(1.1, 1.7)
        ahead = Vector((math.cos(yaw), math.sin(yaw), 0))
        across = Vector((-ahead.y, ahead.x, 0))
        c = Vector((x, y, rng.uniform(.03, .14)))
        amp = rng.choice((-1, 1)) * rng.uniform(.16, .26)
        pts = [(c + ahead * n * (t - .5) + across * amp * math.sin(t * 5.2), (w, .05)) for t, w in ((0, .10), (.3, .20), (.65, .19), (1, .06))]
        start = c - ahead * n * .5
        give = lambda p, s=start, h=ahead, n=n: {"loose": min(1.0, max(0.0, (p - s).dot(h) / n)), W: 1.0}
        k.tube(pts, P["seaweed"] if i % 3 else P["floor_1"], give, sides=6, levels=1, up=across)
        if i % 3 == 0:
            for t in (-.25, .1, .4):
                k.ball(c + ahead * n * t + across * (amp * math.sin((t + .5) * 5.2) + .16), .10, P["seaweed"], W, seg=7, rings=5)


def best_line(k):
    """A gold garland right across the course, with a pennant at each end (CV-4)."""
    n, wide = 26, LANE_HALF + .9
    for i in range(n):
        x0, x1 = L.lerp(-wide, wide, i / n), L.lerp(-wide, wide, (i + 1) / n)
        g = .06
        k.plate([(x0 + g, -.24), (x1 - g, -.24), (x1 - g, .24), (x0 + g, .24)], [(-.06, .94, None), (.06, 1, None), (.15, .86, None)], P["cream"] if i % 2 else P["best"], W, levels=1)
    for s in (-1, 1):
        x = s * wide
        k.plate(disc(.50, 11, x, 0), [(-.3, .7, None), (.0, 1.0, None), (.28, .9, None), (.46, .4, None)], P["best"], W, levels=1)
        k.tube([((x, 0, .3), .09), ((x, 0, 2.5), .07)], P["cream"], W, sides=6, levels=0)
        k.ball((x, 0, 2.55), .13, P["cream"], W, seg=8, rings=5)
        k.plate([(x - s * a, y) for a, y in ((0, .48), (0, -.48), (.6, -.34), (1.35, 0), (.6, .34))][::s], [(2.24, 1, None), (2.36, 1, None)], P["best"], W, levels=1)


def reef(k):
    rng = random.Random(3)
    cols = [P["floor_1"], P["floor_2"], P["floor_3"], P["floor_4"]]
    for i in range(6):
        a, d, s = i * 1.13, .45 + .22 * i, rng.uniform(.40, .85)
        k.ball((math.cos(a) * d, math.sin(a) * d, s * .25), (s, s * .85, s * .6), cols[i % 4], W, seg=11, rings=7)


def kelp(k):
    for i in range(7):
        a = i * 2.4
        p = Vector((math.cos(a), math.sin(a), 0)) * (.25 + .13 * i)
        k.tube([(p, (.16, .06)), (p + Vector((.30, .25, .5)), (.21, .06)), (p + Vector((.10, .75, .9)), (.18, .05)), (p + Vector((.45, 1.2, 1.1)), (.05, .04))], P["floor_1"] if i % 2 else P["floor_3"], W, sides=5, levels=1)


def anchor(k):
    """Somebody's. Half buried."""
    c = P["floor_3"]
    k.tube([((0, -1.1, .15), .15), ((0, 1.0, .25), .14)], c, W, sides=6, levels=1)
    k.tube([((-.55, .62, .24), .13), ((.55, .62, .24), .13)], c, W, sides=6, levels=1)
    k.tube([((-1.05, -.45, .15), .08), ((-.75, -.95, .15), .16), ((0, -1.2, .15), .18), ((.75, -.95, .15), .16), ((1.05, -.45, .15), .08)], c, W, sides=6, levels=1, up=(0, 0, 1))
    k.ring((0, 1.25, .25), .26, .09, c, W, seg=14, tube=6)
    k.ball((.55, -1.0, 0), (.75, .5, .28), P["floor_4"], W, seg=12, rings=6)


def star(k):
    pts = [(math.cos(math.pi * i / 5) * (.42 if i % 2 else 1.0), math.sin(math.pi * i / 5) * (.42 if i % 2 else 1.0)) for i in range(10)]
    k.plate(pts, [(0, 1, None), (.12, 1, None), (.24, .55, None)], P["floor_2"], W, levels=1)
    for x, y, r in ((1.3, .9, .28), (1.0, 1.35, .20), (-1.2, -.8, .24)):
        k.ball((x, y, .05), (r, r * .85, r * .5), P["floor_4"], W, seg=9, rings=5)


BUILD = {"hazard_boat_navy": boat("navy"), "hazard_boat_orange": boat("boat_orange"), "hazard_boat_teal": boat("boat_teal"),
         "hazard_barrel": barrel, "hazard_log": log, "hazard_seaweed": seaweed, "best_line": best_line,
         "floor_reef": reef, "floor_kelp": kelp, "floor_anchor": anchor, "floor_star": star}
for name in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else BUILD:
    S.reset_scene()
    k = L.Sculpt()
    BUILD[name](k)
    ob = k.finish(name, ao=.30 if name.startswith("floor") else .55, cool=3.0)
    if name == "hazard_seaweed":
        uv = ob.data.uv_layers[0]
        for poly in ob.data.polygons:
            for li, vi in zip(poly.loop_indices, poly.vertices):
                uv.data[li].uv = (k.w[vi].get("loose", 0.0), 0.0)
    ob.vertex_groups.clear()
    export_glb(name, [ob])
