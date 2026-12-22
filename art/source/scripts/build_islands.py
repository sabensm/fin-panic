"""Islands (bible SH-, CV-9 to CV-11, LT-5 to LT-7, BU-4). Run:
  blender -b --factory-startup -P art/source/scripts/build_islands.py [-- palm]
Writes art/export/island_<kind>.glb, built at radius RADIUS (the game scales it to the island's own). z = 0 is the
waterline. One mesh, colours in the vertices: crease shadow and the palms' cast shadow are painted in, and alpha says how
loose a point is (1 = still, less = it sways; island.gdshader moves it).

The outline is a circle with a wobble. The water shader draws the foam along the same line, so WOBBLE and PHASES must
match OceanView.SHORE_WOBBLE.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

import lib_character as L  # noqa: E402
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402

P = S.PALETTE
RADIUS, WOBBLE, PHASES = 3.3, .055, (1.4824, .6479, 2.4872)
SUN = Vector((-.396, -.472, .788)).normalized()  # LT-1 in Blender's axes
STILL = "still"


def outline(r, n, wob=0.0, ph=PHASES):
    out = []
    for i in range(n):
        a = 2 * math.pi * i / n
        k = 1 + wob * (math.sin(a * 2 + ph[0]) + .6 * math.sin(a * 3 + ph[1]) + .35 * math.sin(a * 5 + ph[2]))
        out.append(Vector((math.cos(a) * r * k, math.sin(a) * r * k)))
    return out


def frond(k, root, yaw, length, width, droop, loose):
    """A scalloped leaf, seen from above: an open shell with a skirt (nobody sees its underside)."""
    turn = Matrix.Rotation(yaw, 3, "Z")
    n, verts, faces, cols = 8, [], [], []
    for s in range(n):
        t = s / (n - 1)
        half = width * .5 * max(.10, math.sin(math.pi * (t * .86 + .13)) ** .8) * (1.2 if s % 2 else .70)
        sweep = .15 if s % 2 else -.02
        z = .30 * math.sin(t * 2.2) - droop * t * t
        for f, dz in ((-1, -.20), (-1, -.12), (-.5, -.02), (0, .06), (.5, -.02), (1, -.12), (1, -.20)):
            verts.append(Vector(root) + turn @ Vector((length * t + sweep * abs(f), half * f * (.93 if dz < -.15 else 1), z + dz)))
    for s in range(n - 1):
        for q in range(6):
            a, b = s * 7 + q, (s + 1) * 7 + q
            faces.append([a, b, b + 1, a + 1])
            cols.append(P["leaf_light"] if q in (2, 3) else P["leaf"])
    k.cage(verts, faces, cols, lambda _p: {"loose": loose, STILL: 1 - loose}, levels=1)


def palm(k, at, size, lean, yaw, leaves):
    at = Vector(at)
    turn = Matrix.Rotation(yaw, 3, "Z")
    tall = 3.0 * size
    top = at + turn @ Vector((lean, 0, tall))
    give = lambda p: min(1.0, max(0.0, (p.z - at.z) / tall)) ** 2
    pts, cols, steps = [], [], 9
    for i in range(steps + 1):
        t = i / steps
        p = at.lerp(top, t) + turn @ Vector((-lean * .55 * math.sin(math.pi * t), 0, 0))
        pts.append((p, L.lerp(.32, .18, t) * size * (1.13 if i % 2 else 1.0)))
        cols.append(P["wood"] if i % 2 else P["wood_dark"])
    k.tube(pts, cols[:-1], lambda p: {"loose": give(p), STILL: 1 - give(p)}, sides=8, levels=1)
    rng = random.Random(int(size * 100))
    for i in range(leaves):
        a = 2 * math.pi * i / leaves + rng.uniform(-.12, .12)
        frond(k, top + Vector((0, 0, .03 * (i % 2))), a, 1.95 * size * (1.0 if i % 2 else .9), .98 * size, rng.uniform(.75, 1.05) * size, 1.0)
    for i in range(3):
        a = 2.1 * i + .5
        k.ball(top + Vector((math.cos(a) * .26, math.sin(a) * .26, -.17)), .18 * size, "#7A4A28", lambda _p: {"loose": 1.0}, seg=10, rings=6)


def crab(k, at, yaw):
    """One small sleepy local, facing the camera. Ping-pong eyes, like everybody else here (SH-6)."""
    t = Matrix.Rotation(yaw, 3, "Z")
    at = Vector(at)
    shell, dark = "#FF8F3A", "#E0702A"
    put = lambda v: at + t @ Vector(v)
    k.ball(put((0, 0, .15)), (.30, .23, .17), shell, STILL, seg=14, rings=8, rot=t)
    for s in (-1, 1):
        for i in range(3):
            k.tube([(put((s * .22, -.10 + i * .10, .12)), .045), (put((s * .40, -.13 + i * .13, .16)), .045), (put((s * .47, -.15 + i * .16, .01)), .035)], dark, STILL, sides=5, levels=1)
        k.tube([(put((s * .22, -.14, .15)), .06), (put((s * .38, -.28, .20)), .06)], dark, STILL, sides=6, levels=1)
        k.ball(put((s * .42, -.36, .22)), (.12, .15, .10), shell, STILL, seg=10, rings=7, rot=t)
        k.tube([(put((s * .10, -.10, .26)), .035), (put((s * .11, -.13, .40)), .035)], dark, STILL, sides=5, levels=1)
        k.ball(put((s * .115, -.14, .44)), .095, "#FFFFFF", STILL, seg=12, rings=8)
        k.ball(put((s * .10, -.215, .455)), (.045, .035, .05), "#18202C", STILL, seg=8, rings=6)


def build_palm():
    k, r = L.Sculpt(4), RADIUS
    ground = L.Sculpt(4)
    # The slope into the water, the beach, and the flat top.
    lay = [(-1.0, 1.18, P["sand_wet"]), (-.45, 1.14, P["sand_wet"]), (-.12, 1.09, P["sand_wet"]), (.14, .98, P["sand"]), (.33, .88, P["sand"]),
           (.50, .74, P["sand"]), (.62, .56, P["sand_top"]), (.69, .36, P["sand_top"]), (.70, .15, P["sand_top"])]
    land = ground.plate([tuple(p) for p in outline(r, 18, WOBBLE)], lay, P["sand"], STILL, levels=2)
    high = lambda x, y: land.ray_cast(Vector((x, y, 9)), Vector((0, 0, -1)))[0].z
    lawn = [(p.x - .25, p.y + .50) for p in outline(1.72, 12, .09, (2.9, .3, 1.1))]
    ground.plate(lawn, [(.46, .94, P["grass"]), (.74, 1.0, P["grass"]), (.88, .84, P["grass"]), (.92, .45, P["grass"])], P["grass"], STILL, levels=2)
    # Palms stand at the back: the swimmer rests in front (CM-4).
    palm(k, (-.75, .45, .55), 1.12, .9, 2.5, 7)
    palm(k, (.80, .95, .55), .82, .7, .6, 6)
    for x, y, s, seed in ((2.10, 1.35, .52, 3), (2.62, .62, .33, 8), (-2.35, -.95, .40, 5)):
        z = high(x, y)
        k.plate([(x + p.x, y + p.y) for p in outline(s, 8, .10, (seed, seed * 2, seed * 3))],
                [(z - .25, 1.0, None), (z + s * .30, 1.04, None), (z + s * .72, .74, None), (z + s * .86, .34, None)], P["rock"], STILL, levels=2 if s > .5 else 1)
    for x, y in ((-1.45, 1.55), (-.35, 1.95), (.95, 1.80)):
        for j in range(3):
            a = j * 2.1 + x
            k.ball((x + math.cos(a) * .22, y + math.sin(a) * .18, .92 + .10 * (j == 2)), .32 + .05 * (j % 2), P["leaf"], STILL, seg=11, rings=7)
    for x, y in ((-1.55, .15), (.95, -.18), (-.60, -.62)):
        k.ball((x, y, high(x, y) + .22), (.11, .11, .06), "#FFFFFF", STILL, seg=8, rings=5)
        k.ball((x, y, high(x, y) + .27), .055, P["shell"], STILL, seg=7, rings=4)
    crab(k, (1.75, -1.35, high(1.75, -1.35)), .35)
    # Join land and what stands on it, then paint the soft cast shadow into the land's vertices (LT-5).
    whole = L.Sculpt(4)
    whole.v, whole.w = ground.v + k.v, ground.w + k.w
    whole.f = ground.f + [[i + len(ground.v) for i in f] for f in k.f]
    whole.c = ground.c + k.c
    ob = whole.finish("island_palm", ao=.66, reach=1.1, cool=3.0)
    cast = BVHTree.FromPolygons([tuple(p) for p in k.v], k.f)
    rng = random.Random(1)
    rays = [(SUN + Vector([rng.uniform(-.10, .10) for _ in range(3)])).normalized() for _ in range(24)]
    dark = []
    for p in ground.v:
        q = p + Vector((0, 0, .06))
        dark.append(sum(cast.ray_cast(q, d, 9)[0] is not None for d in rays) / len(rays) if p.z > -.1 else 0.0)
    attr = ob.data.color_attributes["Col"]
    for poly in ob.data.polygons:
        for li, vi in zip(poly.loop_indices, poly.vertices):
            c = attr.data[li].color
            if vi < len(dark):
                s = dark[vi]
                c = [c[0] * L.lerp(1, .56, s), c[1] * L.lerp(1, .58, s), c[2] * L.lerp(1, 1.10, s), 1.0]
            attr.data[li].color = (c[0], c[1], c[2], 1.0 - whole.w[vi].get("loose", 0.0))
    return ob


BUILD = {"palm": build_palm}
for kind in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else BUILD:
    S.reset_scene()
    ob = BUILD[kind]()
    ob.vertex_groups.clear()
    export_glb("island_" + kind, [ob])
