"""Islands (bible SH-, CV-9 to CV-11, LT-5 to LT-7, BU-4). Run:
  blender -b --factory-startup -P art/source/scripts/build_islands.py [-- palm beach sandbar lighthouse raft]
Writes art/export/island_<kind>.glb, built at radius RADIUS (the game scales it to the island's own). z = 0 is the
waterline. One mesh, colours in the vertices: crease shadow and the palms' cast shadow are painted in. UV.x says how
loose a point is (0 = still, 1 = it sways; island.gdshader moves it).

The outline is a circle with a wobble. The water shader draws the foam along the same line, so WOBBLE and PHASES must
match OceanView.SHORES.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

import numpy as np  # noqa: E402

import lib_character as L  # noqa: E402
import lib_props as K  # noqa: E402
import lib_sculpt as C  # noqa: E402
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402
from lib_props import beach_ball, bucket, bush, castle, drink, flower, gull, lounger, palm, pennant, rock, starfish, towel, turtle, umbrella  # noqa: E402

P = S.PALETTE
RADIUS, WOBBLE, PHASES = 3.3, .055, (1.4824, .6479, 2.4872)
SUN = Vector((-.396, -.472, .788)).normalized()  # LT-1 in Blender's axes
STILL, WHITE = "still", "#FFFFFF"
SANDBAR, LIGHTHOUSE = (.40, 2.10, 1.00, .070), (2.60, 1.10, .30, .055)  # their phases and wobble
BEACH, BEACH_WOBBLE, BEACH_PHASES = (12.0, 7.0), .04, (0.0, 1.5708, 1.5708)  # half width and depth; no wobble where you start


def outline(r, n, wob=0.0, ph=PHASES):
    """r: radius, or (half width, half depth). The same sum as shore() in water.gdshader."""
    out, (rx, ry) = [], r if isinstance(r, tuple) else (r, r)
    for i in range(n):
        a = 2 * math.pi * i / n
        k = 1 + wob * (math.sin(a * 2 + ph[0]) + .6 * math.sin(a * 3 + ph[1]) + .35 * math.sin(a * 5 + ph[2]))
        k *= math.hypot(rx * math.cos(a), ry * math.sin(a))
        out.append(Vector((math.cos(a) * k, math.sin(a) * k)))
    return out


def build_palm():
    k, r = K.Props(), RADIUS
    ground = L.Sculpt(4)
    # The slope into the water, the beach, and the flat top.
    lay = [(-.8, 1.17, P["sand_wet"]), (-.12, 1.09, P["sand_wet"]), (.14, .98, P["sand"]), (.33, .88, P["sand"]),
           (.54, .70, P["sand"]), (.64, .50, P["sand_top"]), (.70, .22, P["sand_top"])]
    land = ground.plate([tuple(p) for p in outline(r, 16, WOBBLE)], lay, P["sand"], STILL, levels=2)
    high = lambda x, y: land.ray_cast(Vector((x, y, 9)), Vector((0, 0, -1)))[0].z
    lawn = [(p.x - .25, p.y + .50) for p in outline(1.72, 12, .09, (2.9, .3, 1.1))]
    ground.plate(lawn, [(.46, .96, P["grass"]), (.78, 1.0, P["grass"]), (.92, .60, P["grass"])], P["grass"], STILL, levels=2)
    # Palms stand at the back: the swimmer rests in front (CM-4).
    palm(k, (-.75, .45, .55), 1.12, .9, 2.5, 7)
    palm(k, (.80, .95, .55), .82, .7, .6, 6)
    for x, y, s, seed in ((2.10, 1.35, .52, 3), (2.62, .62, .33, 8), (-2.35, -.95, .40, 5)):
        z = high(x, y)
        rock(k, x, y, z, s, seed)
    for x, y in ((-1.45, 1.55), (-.35, 1.95), (.95, 1.80)):
        bush(k, [(x + math.cos(j * 2.1 + x) * .24, y + math.sin(j * 2.1 + x) * .20, .92 + .12 * (j == 2), .34 + .05 * (j % 2)) for j in range(3)])
    for x, y in ((-1.55, .15), (.95, -.18), (-.60, -.62)):
        flower(k, (x, y, high(x, y) + .02), .16)
    # A crab lives at (1.75, -1.35): its own model, so it can move (OceanView.CRABS).
    return joined("island_palm", ground, k)


def build_beach():
    """Where every run starts. You lie on the lounger, then run up the middle to (0, 6.7) and dive in; nothing else goes in
    that lane, and nothing tall in front of the camera (CM-4). Two crabs have the place to themselves."""
    k, ground, pools, laid = K.Props(), L.Sculpt(5), {}, []
    lay = [(-.8, 1.10, P["sand_wet"]), (-.12, 1.045, P["sand_wet"]), (.14, .985, P["sand"]), (.38, .92, P["sand"]), (.60, .78, P["sand"]), (.70, .45, P["sand"])]
    land = ground.plate([tuple(p) for p in outline(BEACH, 18, BEACH_WOBBLE, BEACH_PHASES)], lay, P["sand"], STILL, levels=2)
    high = lambda x, y: land.ray_cast(Vector((x, y, 9)), Vector((0, 0, -1)))[0].z
    on = lambda x, y: (x, y, high(x, y))

    def pool(x, y, wide, long=None, tall=0.0, dark=.8):
        """A soft shadow lying on the sand: dark inside, fading to nothing at its rim. tall slides it away from the sun."""
        long = long or wide
        away, n, base = Vector((.64, .77)), 16, len(ground.v)
        c = Vector((x, y)) + away * tall * .78
        rings = [c + (away * math.cos(2 * math.pi * i / n) * long + Vector((-away.y, away.x)) * math.sin(2 * math.pi * i / n) * wide) * q for q in (.42, .72, 1.0) for i in range(n)]
        ground.add([(p.x, p.y, high(p.x, p.y) + .022) for p in [c] + rings],
                   [[0, 1 + i, 1 + (i + 1) % n] for i in range(n)] + [[1 + q * n + i, 1 + (q + 1) * n + i, 1 + (q + 1) * n + (i + 1) % n, 1 + q * n + (i + 1) % n] for q in (0, 1) for i in range(n)],
                   P["sand"], STILL)
        pools.update({base + i: 0.0 for i in range(1 + 3 * n)})
        laid.append((c, away, long, wide, dark))

    lounger(k, *on(0, 2.2), .22)
    pool(.05, 2.3, 1.25, 1.75, .35, .7)
    pool(-1.1, 1.65, .36, .42, .2)
    umbrella(k, *on(-3.7, 3.7), P["coral"], (-.28, .10))
    pool(-3.95, 3.8, 1.55, 1.6, 2.1)
    towel(k, *on(-2.75, 1.7), .30, P["coral"], P["cream"])
    pool(-2.7, 1.75, 1.0, 1.5, dark=.55)
    castle(k, *on(3.1, 3.5))
    pool(3.1, 3.5, 1.45, 1.75, .5)
    bucket(k, *on(4.75, 3.0))
    pool(4.75, 3.0, .50, .65, .25)
    beach_ball(k, *on(1.95, 1.7), .50)
    pool(1.95, 1.7, .58, .75, .4)
    palm(k, (-7.0, 1.6, .5), 1.2, -1.0, .3, 5)
    pool(-7.0, 1.6, .55)
    pool(-7.9, 1.0, 1.9, 2.0, 3.4, .6)
    for x, y, s, seed in ((-6.2, 4.1, .55, 3),):
        rock(k, *on(x, y), s, seed)
        pool(x, y, s * 1.25, s * 1.45, s * .4)
    # Two crabs live at (-1.9, 4.6) and (1.5, 4.5): their own model (OceanView.CRABS).
    # Where pools overlap, each takes the darkest one there, or the upper one's clear rim would cut into the lower.
    for i in pools:
        for c, away, long, wide, dark in laid:
            d = ground.v[i].xy - c
            q = math.hypot(d.dot(away) / long, d.dot(Vector((-away.y, away.x))) / wide)
            pools[i] = max(pools[i], dark * (1 - L.smooth(.40, 1.0, q)))

    def fix(me):
        """The pools are lit exactly like the sand under them, or their rims would show."""
        normals = [v.normal.copy() for v in me.vertices]
        for i in pools:
            at = ground.v[i]
            near = [(1 / ((me.vertices[q].co - at).length + .01), q) for q in ground.f[land.ray_cast(at + Vector((0, 0, 5)), Vector((0, 0, -1)))[2]]]
            normals[i] = sum((me.vertices[q].normal * w for w, q in near), Vector()).normalized()
        return normals
    return joined("island_beach", ground, k, pools, fix)


def joined(name, ground, k, pools=None, fix=None):
    """ground: the land (lib_character), with the soft shadow of everything that stands on it painted into its vertices
    (LT-5). k: what stands on it (lib_props), its light baked with the land around it. pools: {ground vertex: darkness}, for
    land too coarse to carry its own shadows (see pool). fix: fn(mesh) -> the land's normals."""
    pv, pt = np.vstack(k.v), np.vstack(k.t)
    whole = L.Sculpt(4)
    whole.v = ground.v + [Vector(p) for p in pv]
    whole.w = [{STILL: 1.0}] * len(whole.v)
    whole.f = ground.f + [[int(i) + len(ground.v) for i in t] for t in pt]
    whole.c = ground.c + [P["sand"]] * len(pt)
    ob = whole.finish("land", ao=.66, reach=1.1, cool=3.0)
    cast = BVHTree.FromPolygons(pv.tolist(), pt.tolist())
    rng = random.Random(1)
    rays = [(SUN + Vector([rng.uniform(-.10, .10) for _ in range(3)])).normalized() for _ in range(24)]
    dark = [pools.get(i, 0.0) for i in range(len(ground.v))] if pools else []
    for p in ground.v if not pools else []:
        q = p + Vector((0, 0, .06))
        dark.append(sum(cast.ray_cast(q, d, 9)[0] is not None for d in rays) / len(rays) if p.z > -.1 else 0.0)
    me = ob.data
    normals = fix(me) if fix else [v.normal.copy() for v in me.vertices]
    attr, tris, cols, wet = me.color_attributes["Col"], [], [], []
    soaked = L.rgb(P["sand_wet"])
    for poly in list(me.polygons)[:len(ground.f)]:
        base, corner = L.rgb(whole.c[poly.index]), []
        damp = .52 if all(abs(a - b) < 1e-4 for a, b in zip(base, soaked)) else .05  # only the tide line shines
        if whole.c[poly.index] in (P["shallow"], P["water_pale"]):
            damp = .9
        for li, vi in zip(poly.loop_indices, poly.vertices):
            c = base if pools else attr.data[li].color  # with pools no crease shadow either: they do that job
            s = dark[vi]
            corner.append([c[0] * L.lerp(1, .56, s), c[1] * L.lerp(1, .58, s), c[2] * L.lerp(1, 1.10, s)])
        ids = list(poly.vertices)
        for i in range(1, len(ids) - 1):
            tris.append((ids[0], ids[i], ids[i + 1]))
            cols.append((corner[0], corner[i], corner[i + 1]))
            wet.append(damp)
    n = len(ground.v)
    land = C.Clay()
    land.push(np.array([p[:] for p in ground.v]), np.array([q[:] for q in normals[:n]]), np.array(tris), np.array(cols), np.array(wet)[:, None], STILL)
    bpy.data.objects.remove(ob)
    bare = C.Clay()  # the light bounces off clean sand, not off painted shadow
    bare.absorb(ground)
    lit = k.lit(.60, 1.6, [bare])
    out = C.Clay()
    out.push(land.v[0], land.n[0], land.t[0], land.c[0], land.a[0], STILL)
    loose = k.weights().get("loose", np.zeros(len(pv)))
    out.push(pv, np.vstack(k.n), pt, lit, np.vstack(k.a), lambda _v: {"loose": loose})
    print(f"LAND {len(tris)}")
    return out.finish(name, shade=0, uv="loose")


def cloth(k, at, along, pts, col, loose=.5):
    """Something flat hung on a line: pts (across, down) from the peg point, a soft sheet facing the camera."""
    at, along = Vector(at), Vector(along).normalized()
    out = along.cross(Vector((0, 0, 1)))
    low, first = max(d for _a, d in pts), len(k.v)
    M = Matrix((along, Vector((0, 0, -1)), out)).transposed().to_4x4()
    M.translation = at
    k.add(C.slab(pts, M, .045, .06, bend=lambda u, v: .10 * v + .04 * np.sin(u * 9), smooth_n=0), .04, col, 190, [], None, wet=K.CLOTH, box_=K.near(at - Vector((0, 0, .5)), .8))
    k.sway(first, lambda p: loose * (at.z - p[:, 2]) / low)
    for q in (-1, 1):  # pegs
        k.dot(at + along * q * .09 + Vector((0, 0, .02)), (.035, .035, .075), P["wood"], None, seg=6, rings=4, wet=.2)


def shore_land(ph, wob, top):
    """A round of sand for the game's circle, `top` m high in the middle."""
    ground = L.Sculpt(4)
    lay = [(-.8, 1.17, P["sand_wet"]), (-.12, 1.09, P["sand_wet"]), (.14, .98, P["sand"]), (top * .55, .87, P["sand"]),
           (top * .85, .68, P["sand"]), (top * .96, .46, P["sand"]), (top, .20, P["sand"])]
    land = ground.plate([tuple(p) for p in outline(RADIUS, 16, wob, ph)], lay, P["sand"], STILL, levels=2)
    return ground, lambda x, y: land.ray_cast(Vector((x, y, 9)), Vector((0, 0, -1)))[0].z


def build_sandbar():
    """Low and bare: a tide pool, a parasol, and a turtle that got here first."""
    k = K.Props()
    ground, high = shore_land(SANDBAR[:3], SANDBAR[3], .50)
    on = lambda x, y: (x, y, high(x, y))
    x, y = 1.45, -.25  # the pool
    pool = [(x + p.x, y + p.y) for p in outline((.98, .70), 12, .08, (.8, 2.0, .5))]
    z = high(x, y)
    ground.plate(pool, [(z - .12, 1.22, P["sand_wet"]), (z + .05, 1.15, P["sand_wet"]), (z + .055, 1.0, P["shallow"]), (z + .03, .90, P["shallow"]), (z + .03, .52, P["water_pale"])], P["water_pale"], STILL, levels=1)
    starfish(k, 1.62, -.12, z + .02, .27, .5, P["boat_orange"])
    umbrella(k, *on(-.15, 1.55), P["boat_teal"], (-.35, .05))
    towel(k, *on(-1.80, .10), -.22, P["coral"], P["cream"])
    turtle(k, -1.80, .16, high(-1.80, .10) + .06, -.22)
    drink(k, Vector(on(-.92, .55)) + Vector((0, 0, .20)), .95)
    a, b = Vector(on(1.15, 1.75)), Vector(on(2.45, .95))  # driftwood
    k.pipe([(a + Vector((0, 0, .10)), .10), (a.lerp(b, .3) + Vector((.05, .10, .20)), .18), (a.lerp(b, .7) + Vector((0, .04, .17)), .16), (b + Vector((0, 0, .10)), .08)], P["wood"], None, sides=9, n=12, wet=K.DRY)
    m = a.lerp(b, .45) + Vector((.05, .08, .2))
    for d, r in ((Vector((.22, .42, .24)), .10), (Vector((.34, -.05, .26)), .07)):
        k.pipe([(m, r), (m + d * .6, r * .8), (m + d, r * .45)], P["wood"], None, sides=7, n=5, wet=K.DRY)
        m = m + Vector((.35, -.22, 0))
    for x, y, r, yaw, col in ((-.30, -1.55, .30, .2, P["coral"]), (.35, -2.05, .21, 1.0, P["boat_orange"])):
        starfish(k, *on(x, y), r, yaw, col)
    for x, y, s, seed in ((-2.25, 1.20, .40, 5), (-1.75, 1.70, .26, 2)):
        rock(k, *on(x, y), s, seed)
    return joined("island_sandbar", ground, k)


def build_lighthouse():
    """A fat toy lighthouse on its rock. The gull has the best seat; the keeper does the washing."""
    k = K.Props()
    ground, high = shore_land(LIGHTHOUSE[:3], LIGHTHOUSE[3], .62)
    on = lambda x, y: (x, y, high(x, y))
    X, Y = -.70, .75
    circle = lambda r, n=14: [(X + p.x, Y + p.y) for p in outline(r, n)]
    ground.plate([(X + p.x, Y + p.y) for p in outline(1.72, 11, .08, (1.0, 2.2, .4))], [(.40, 1.0, None), (.74, 1.02, None), (.90, .84, None), (.94, .5, None)], P["rock"], STILL, levels=2)
    bands, z0, h = [P["cream"], P["coral"], P["cream"], P["coral"], P["cream"]], .86, .47
    lay = []
    for i, col in enumerate(bands):
        for q in (0, .5):
            lay.append((z0 + (i + q) * h, L.lerp(1.0, .64, ((i + q) / 5) ** .8), col))
    top = z0 + 5 * h
    k.turned([(L.lerp(1.02, .64, (i / 10) ** .8), z0 + i * h / 2) for i in range(11)], [bands[i // 2] for i in range(10)], None, seg=22, at=(X, Y, 0), wet=.4)
    k.turned([(1.02, z0 - .12), (1.12, z0 - .08), (1.14, z0 + .02), (1.08, z0 + .10), (1.00, z0 + .12)], P["navy"], None, seg=22, at=(X, Y, 0), wet=.5)
    k.turned([(.62, top - .16), (.80, top - .06), (.96, top - .02), (1.0, top + .06), (.96, top + .13), (.86, top + .15), (.3, top + .15)], P["navy"], None, seg=22, at=(X, Y, 0), wet=.5)
    k.turned([(.50, top + .12), (.54, top + .3), (.54, top + .6), (.50, top + .80)], WHITE, None, seg=18, at=(X, Y, 0), wet=.95)
    for i in range(6):
        a = math.pi * 2 * (i + .5) / 6
        d, c = Vector((math.cos(a), math.sin(a), 0)), Vector((X, Y, top))
        k.pipe([(c + d * .58 + Vector((0, 0, .1)), .048), (c + d * .58 + Vector((0, 0, .82)), .048)], P["navy"], None, sides=6, n=2, wet=.5, caps=False)
        k.pipe([(c + d * .90 + Vector((0, 0, .1)), .045), (c + d * .90 + Vector((0, 0, .48)), .045)], P["cream"], None, sides=6, n=2, wet=.4, caps=False)
    rail = [(X + math.cos(a) * .90, Y + math.sin(a) * .90, top + .49) for a in np.linspace(0, 2 * math.pi, 18, endpoint=False)]
    k.band(rail, np.tile([0, 0, 1.0], (18, 1)), P["cream"], None, .055, .055, sides=6, closed=True, wet=.4)
    k.turned(C.curve([(.70, top + .70), (.84, top + .72), (.88, top + .80), (.74, top + .96), (.46, top + 1.17), (.20, top + 1.27), (.001, top + 1.30)], 12), P["coral"], None, seg=22, at=(X, Y, 0), wet=.5)
    k.turned([(.90, top + .74), (.93, top + .78), (.90, top + .83)], P["cream"], None, seg=22, at=(X, Y, 0), wet=.4)
    gull(k, X, Y, top + 1.27, .35, 1.0)
    front = lambda dx, z: Vector((X + dx, Y - math.sqrt(max(0, (1.02 * L.lerp(1, .64, max(0, (z - z0) / (5 * h)) ** .8)) ** 2 - dx * dx)), z))
    lean = Matrix.Rotation(-.10, 3, "X")
    arch = lambda w, tall: [(-w, 0), (w, 0), (w, tall * .55), (w * .72, tall * .86), (0, tall), (-w * .72, tall * .86), (-w, tall * .55)]
    for w, tall, thick, col, out in ((.34, .92, .10, P["cream"], 0), (.24, .80, .10, P["wood_dark"], .05)):  # door in its frame
        M = (lean @ Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))).to_4x4()
        M.translation = front(0, z0 + .02) + Vector((0, -out, 0))
        k.add(C.slab(arch(w, tall), M, thick, .05, smooth_n=40), .04, col, 190, [], None, wet=.4, box_=K.near(front(0, 1.3), .8))
    k.dot(front(.13, 1.24) + Vector((0, -.19, 0)), .045, P["shell"], None, seg=7, rings=5, wet=.8)
    for z in (2.12, 2.88):
        k.dot(front(.05, z), (.20, .07, .24), P["cream"], None, seg=14, rings=6, wet=.4)
        k.dot(front(.05, z) + Vector((0, -.05, 0)), (.135, .06, .175), P["navy"], None, seg=12, rings=6, wet=C.GLASS)
    for i in range(3):  # steps down to the sand
        x, y, z = X + .10 * i, Y - 1.27 - .36 * i, .94 - .12 * i
        k.turned([(.44, z - .30), (.47, z - .12), (.44, z - .03), (.36, z), (.001, z + .01)], P["sand_top"] if i % 2 else P["cream"], None, seg=14, at=(x, y, 0), wet=.1, squash=(1, .62))
    # The washing: a striped bathing suit, odd socks and a towel, between two poles.
    a, b = Vector(on(.85, 1.55)), Vector(on(2.45, .65))
    up, along = Vector((0, 0, 1.75)), (b - a).normalized()
    for p in (a, b):
        k.pipe([(p - Vector((0, 0, .2)), .085), (p + up + Vector((0, 0, .1)), .070)], P["wood"], None, sides=8, n=2, wet=K.DRY)
        k.dot(p + up + Vector((0, 0, .12)), .11, P["wood_dark"], None, seg=9, rings=6, wet=K.DRY)
    line = lambda t: a.lerp(b, t) + up - Vector((0, 0, .22 * math.sin(math.pi * t)))
    k.pipe([(line(i / 6), .040) for i in range(7)], P["cream"], None, sides=6, n=9, wet=K.CLOTH)
    suit = [(-.24, 0), (-.13, 0), (-.10, .22), (.10, .22), (.13, 0), (.24, 0), (.27, .45), (.24, .80), (.07, 1.02), (-.07, 1.02), (-.24, .80), (-.27, .45)]
    cloth(k, line(.50), along, suit, P["boat_teal"])
    for q, col in ((.17, P["coral"]), (.80, P["boat_orange"])):
        cloth(k, line(q), along, [(-.09, 0), (.09, 0), (.09, .38), (.26, .46), (.24, .60), (-.02, .60), (-.09, .48)], col, .6)
    for x, y, s, seed in ((-2.45, .10, .50, 4), (-2.15, 1.55, .62, 7), (.35, 2.30, .42, 3), (2.35, -.75, .36, 9)):
        rock(k, *on(x, y), s, seed)
    for x, y in ((.55, .75), (-2.15, -.75)):
        bush(k, [(x + math.cos(j * 2.1 + x) * .22, y + math.sin(j * 2.1 + x) * .18, high(x, y) + .15 + .10 * (j == 2), .29 + .04 * (j % 2)) for j in range(3)])
    return joined("island_lighthouse", ground, k)


def build_raft():
    """Logs lashed into a round raft, so there's deck wherever the game lets you stand. An awning, a barrel, a passenger."""
    k, rng = K.Props(), random.Random(5)
    deck = .50
    for i in range(9):
        x = (i - 4) * .71
        half = math.sqrt(3.35 ** 2 - x * x) + rng.uniform(-.10, .10)
        K.log(k, (x, -half, .13), (x, half, .13), .378, i, 11, ((P["wood"], P["sand_wet"], P["wood"], P["wood_dark"])[i % 4], P["sand"], P["sand_wet"]), .025)
    for y in (-1.75, 1.75):  # crossbars, tied down with fat rope
        w = math.sqrt(3.2 ** 2 - y * y)
        K.log(k, (-w, y, deck + .07), (w, y, deck + .07), .135, 3, 10, (P["wood_dark"], P["sand"], P["sand_wet"]), .04)
        for i in range(-3, 4, 2):
            for q in (-.075, .075):
                ring = [(i * .71 + q, y + math.cos(a) * .165, deck + .07 + math.sin(a) * .165) for a in np.linspace(-.3, math.pi + .3, 6)]
                k.pipe([(p, .055) for p in ring], P["cream"], None, sides=5, n=6, wet=K.CLOTH, up=(1, 0, 0), caps=False)
    # The awning: striped cloth sagging between four poles, with a scalloped front. From above it's the raft's big shape.
    cx, w, y0, y1, h0, h1 = -.15, 1.45, .45, 2.15, 2.05, 1.35

    def awning(u, v):
        q, hem = np.clip((v - .14) / .80, 0, 1), np.clip((.14 - v) / .14, 0, 1)
        back = np.clip((v - .94) / .06, 0, 1)
        sag = .24 * np.sin(np.pi * u) * np.sin(np.pi * q) + .015 * np.abs(np.sin(u * 8 * np.pi))
        z = deck + h0 + (h1 - h0) * q - sag - hem * (.12 + .11 * np.abs(np.sin(u * 8 * np.pi))) - back * .10
        side = np.clip((np.abs(u * 2 - 1) - .96) / .04, 0, 1)
        return np.stack([cx + (u * 2 - 1) * w, y0 + (y1 - y0) * q - hem * .05, z - side * .07], 1)
    first = len(k.v)
    k.sheet(awning, 24, 7, lambda u, v: P["cream"] if int(u * 8) % 2 else P["coral"], None, wet=K.CLOTH, back=True, flip=(cx, 1.3, -3))
    k.sway(first, lambda p: .45 * np.maximum(0, 1 - np.abs(p[:, 0] - cx) / w) * np.maximum(0, 1 - np.abs(p[:, 1] - 1.3) / .95))
    for x in (cx - w + .02, cx + w - .02):
        for y, h in ((y0 + .02, h0), (y1 - .02, h1)):
            k.pipe([((x, y, deck - .1), .085), ((x, y, deck + h + .10), .072)], P["wood"], None, sides=8, n=2, wet=K.DRY)
            k.dot((x, y, deck + h + .13), .115, P["cream"], None, seg=9, rings=6, wet=.4)
    towel(k, -1.45, -.72, deck, .22, P["boat_teal"], P["cream"], .80)
    x, y = 1.90, .10  # the barrel, with the passenger on it
    with k.at((x, y, deck - .06), .2, .66):
        K.barrel(k, "z")
    gull(k, x, y, deck + .94, -.40, 1.05)
    for x, y, r in ((-2.15, 1.05, .24), (-2.40, .62, .20), (-1.95, .62, .21)):  # ship's stores
        K.nut_(k, (x, y, deck + r * .8), r)
    p = Vector((1.95, 1.45, deck))  # a pennant
    k.pipe([(p, .09), (p + Vector((0, 0, 2.9)), .070)], P["wood"], None, sides=8, n=2, wet=K.DRY)
    k.dot(p + Vector((0, 0, 2.95)), .125, P["cream"], None, seg=9, rings=6, wet=.4)
    pennant(k, p + Vector((.05, 0, 2.70)), 1.05, .66, P["boat_orange"], WHITE)
    return k.finish("island_raft", shade=.60, cool=1.6, uv="loose")


BUILD = {"palm": build_palm, "beach": build_beach, "sandbar": build_sandbar, "lighthouse": build_lighthouse, "raft": build_raft}
if __name__ == "__main__":
    for kind in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else BUILD:
        S.reset_scene()
        ob = BUILD[kind]()
        ob.vertex_groups.clear()
        export_glb("island_" + kind, [ob])
