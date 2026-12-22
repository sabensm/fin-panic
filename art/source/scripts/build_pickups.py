"""Things to pick up (bible CV-4, SH-4, BU-2). Run:
  blender -b --factory-startup -P art/source/scripts/build_pickups.py [-- shell coconut ...]
Writes art/export/pickup_<name>.glb; z = 0 is the waterline. Each reads as itself from straight above."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector  # noqa: E402

import lib_character as L  # noqa: E402
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402

P, W, WHITE = S.PALETTE, "still", "#FFFFFF"
HUSK, HUSK_LIGHT, MILK = "#7A4A28", "#935C34", "#DDF6F2"


def shell(k):
    gold, light, s = P["shell"], P["shell_light"], 1.3
    lip = [(-.20, -.42), (-.24, -.30)]
    for i in range(6):
        a = math.radians(158 - i * 27)
        lip.append((math.cos(a) * .61, -.30 + math.sin(a) * .92))
    lip = [(x * s, y * s) for x, y in lip + [(.24, -.30), (.20, -.42)]]
    k.plate(lip, [(-.15, .85, gold), (.0, 1.0, gold), (.13, .92, gold), (.20, .5, gold)], gold, W, levels=1)
    for i in range(5):
        a = math.radians(146 - i * 28)
        d = Vector((math.cos(a) * .60, math.sin(a) * .88, 0)) * s
        o = Vector((0, -.32 * s, 0))
        k.tube([(o + Vector((0, 0, .16)) + d * .10, .065), (o + Vector((0, 0, .23)) + d * .55, .11), (o + Vector((0, 0, .11)) + d, .13)], light, W, sides=6, levels=1)
    k.ball((0, -.36 * s, .13), (.26, .17, .15), light, W, seg=12, rings=7)


def half(k, s):
    """Cut in half, so from above it is a white disc in a brown rim."""
    prof = [(-.35, .25), (-.12, .50), (.16, .60), (.22, .56), (.18, .46), (.02, .36), (-.02, .12)]
    col, seg = [HUSK, HUSK, HUSK_LIGHT, WHITE, WHITE, MILK], 14
    verts = [Vector((math.cos(2 * math.pi * j / seg) * r * s, math.sin(2 * math.pi * j / seg) * r * s, z * s)) for z, r in prof for j in range(seg)]
    faces, cols = [], []
    for q in range(len(prof) - 1):
        for j in range(seg):
            n = (j + 1) % seg
            faces.append([q * seg + j, q * seg + n, (q + 1) * seg + n, (q + 1) * seg + j])
            cols.append(col[q])
    faces += [list(range(seg))[::-1], [(len(prof) - 1) * seg + j for j in range(seg)]]
    k.cage(verts, faces, cols + [HUSK, MILK], W, levels=1)


def coconut(k):
    """The full drink: straw, paper umbrella, and the gold ring that means "take it"."""
    s, coral = 1.3, "#FF8F6B"
    half(k, s)
    k.tube([((.13, -.07, .0), .07), ((.36, .13, .72), .07), ((.70, .30, .90), .065)], coral, W, sides=6, levels=1)
    at, n = Vector((-.34, .21, .68)), 8
    k.tube([(at + Vector((0, 0, -.6)), .035), (at, .035)], P["cream"], W, sides=5, levels=0)
    ring = [at + Vector((math.cos(2 * math.pi * j / n) * .50, math.sin(2 * math.pi * j / n) * .50, -.14)) for j in range(n)]
    for up in (1, -1):  # a lid and its underside: one-sided faces
        vs = ring + [at + Vector((0, 0, .14 if up > 0 else .06))]
        k.add(vs, [[j, (j + 1) % n, n][::up] for j in range(n)], [coral if j % 2 else WHITE for j in range(n)], W)
    ring(k)


def ring(k):
    """Every full pickup sits in one, and nothing else does (CV-4)."""
    k.ring((0, 0, .02), 1.26, (.15, .12), P["ring"], W, seg=32, tube=8)


def ink(k):
    """A small squid who has had enough of today. Navy: purple means sting (CV-13)."""
    c, pale, INK = P["ink"], P["floor_4"], "#18202C"
    k.tube([((0, 1.02, .16), .07), ((0, .72, .20), .30), ((0, .28, .22), .42), ((0, -.10, .20), .36)], c, W, sides=9, levels=1)
    for s in (-1, 1):
        k.ball((s * .40, .66, .18), (.30, .20, .07), c, W, seg=10, rings=6)
        k.ball((s * .22, -.22, .46), .20, WHITE, W, seg=11, rings=7)
        k.ball((s * .20, -.31, .58), (.10, .08, .09), INK, W, seg=8, rings=5)
    for x, y, q in ((-.14, .55, .08), (.12, .38, .10), (-.08, .18, .07)):
        k.ball((x, y, .60 if y < .5 else .52), (q, q, .04), pale, W, seg=7, rings=4)
    for i in range(6):
        x = (i - 2.5) * .15
        k.tube([((x, -.28, .10), .10), ((x * 1.7 + .05, -.58, .06), .09), ((x * 2.0 - .06, -.82, .05), .08), ((x * 2.5 + .05, -1.02, .06), .06)], c, W, sides=5, levels=1)
    ring(k)


BUILD = {"ring": ring, "ink": ink, "shell": shell, "nut": lambda k: half(k, .72), "coconut": coconut}
for name in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else BUILD:
    S.reset_scene()
    k = L.Sculpt()
    BUILD[name](k)
    ob = k.finish("pickup_" + name, ao=.55, cool=3.0)
    ob.vertex_groups.clear()
    export_glb("pickup_" + name, [ob])
