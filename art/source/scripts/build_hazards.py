"""Jellyfish, ropes and buoys (bible CV-6 to CV-8, SH-, BU-2, BU-3). Run:
  blender -b --factory-startup -P art/source/scripts/build_hazards.py [-- hazard_jelly ...]
Writes art/export/<name>.glb; z = 0 is the waterline. All of them are drawn in batches, so each is one mesh, kept light."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector  # noqa: E402

import lib_character as L  # noqa: E402
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402

P, W, WHITE, INK = S.PALETTE, "still", "#FFFFFF", "#18202C"


def disc(r, n):
    return [(math.cos(2 * math.pi * i / n) * r, math.sin(2 * math.pi * i / n) * r) for i in range(n)]


def jelly(k):
    body, pale = P["sting"], P["sting_light"]
    k.plate(disc(.74, 12), [(.0, .84, body), (.10, 1.0, body), (.28, .97, body), (.50, .70, body), (.60, .30, body)], body, W, levels=1)
    for i in range(9):
        a = 2 * math.pi * i / 9
        k.ball((math.cos(a) * .68, math.sin(a) * .68, .06), (.20, .20, .13), pale, W, seg=7, rings=5)
    for x, y, r in ((-.32, -.22, .11), (.34, -.18, .09)):
        k.ball((x, y, .47), (r, r, .06), pale, W, seg=7, rings=4)
    for i in range(4):
        x = (i - 1.5) * .28
        k.tube([((x, -.45, -.02), .11), ((x * 1.2 + .10, -.82, -.05), .10), ((x * 1.3 - .10, -1.12, -.06), .09), ((x * 1.4 + .08, -1.44, -.08), .06)], pale if i % 2 else body, W, sides=5, levels=1)
    for s in (-1, 1):
        k.ball((s * .22, .26, .52), .21, WHITE, W, seg=11, rings=7)
        k.ball((s * .20, .33, .67), (.10, .10, .07), INK, W, seg=8, rings=5)


def rope_float(k):
    a, b = P["cream"], P["navy"]
    k.plate(disc(.44, 10), [(-.25, .6, a), (-.05, 1.0, a), (.10, 1.02, a), (.24, .92, b), (.38, .62, a), (.43, .30, a)], a, W, levels=1)


def rope_cord(k):
    """One metre along X; the game stretches it."""
    k.add([Vector((x, math.cos(t) * .075, .04 + math.sin(t) * .06)) for x in (-.5, .5) for t in [math.pi * i / 3 for i in range(6)]],
          [[i, i + 6, (i + 1) % 6 + 6, (i + 1) % 6][::-1] for i in range(6)], P["cream"], W)


def gap(k):
    g, s = P["way"], 1.25
    k.plate(disc(.58 * s, 12), [(-.35, .7, g), (-.06, 1.0, g), (.28, 1.0, WHITE), (.50, .80, g), (.98, .38, g), (1.1, .2, g)], g, W, levels=1)
    k.tube([((0, 0, 1.0), .085), ((0, 0, 2.5), .075)], WHITE, W, sides=6, levels=1)
    flag = [(0, .10), (.02, .42), (.45, .36), (.98, .30), (.80, .02), (.98, -.26), (.45, -.24), (.02, -.24)]
    k.plate([(x * s, y * s) for x, y in flag], [(2.32, .96, g), (2.40, 1, g), (2.48, .96, g)], g, W, levels=1)


def lane(col):
    return lambda k: k.ball((0, 0, .04), (.26, .34, .22), P[col], W, seg=10, rings=6)


BUILD = {"hazard_jelly": jelly, "rope_float": rope_float, "rope_cord": rope_cord, "rope_gap": gap, "lane_coral": lane("coral"), "lane_cream": lane("cream")}
for name in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else BUILD:
    S.reset_scene()
    k = L.Sculpt()
    BUILD[name](k)
    ob = k.finish(name, ao=0 if name == "rope_cord" else .55, cool=3.0)
    ob.vertex_groups.clear()
    export_glb(name, [ob])
