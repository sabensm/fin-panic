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

import lib_character as L  # noqa: E402
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402

P = S.PALETTE
RADIUS, WOBBLE, PHASES = 3.3, .055, (1.4824, .6479, 2.4872)
SUN = Vector((-.396, -.472, .788)).normalized()  # LT-1 in Blender's axes
STILL = "still"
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


def frond(k, root, yaw, length, width, droop, loose):
    """A scalloped leaf, seen from above: an open shell with a skirt (nobody sees its underside)."""
    turn = Matrix.Rotation(yaw, 3, "Z")
    n, verts, faces, cols = 7, [], [], []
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
    pts, cols, steps = [], [], 7
    for i in range(steps + 1):
        t = i / steps
        p = at.lerp(top, t) + turn @ Vector((-lean * .55 * math.sin(math.pi * t), 0, 0))
        pts.append((p, L.lerp(.32, .18, t) * size * (1.13 if i % 2 else 1.0)))
        cols.append(P["wood"] if i % 2 else P["wood_dark"])
    k.tube(pts, cols[:-1], lambda p: {"loose": give(p), STILL: 1 - give(p)}, sides=7, levels=1)
    rng = random.Random(int(size * 100))
    for i in range(leaves):
        a = 2 * math.pi * i / leaves + rng.uniform(-.12, .12)
        frond(k, top + Vector((0, 0, .03 * (i % 2))), a, 1.95 * size * (1.0 if i % 2 else .9), .98 * size, rng.uniform(.75, 1.05) * size, 1.0)
    for i in range(3):
        a = 2.1 * i + .5
        k.ball(top + Vector((math.cos(a) * .26, math.sin(a) * .26, -.17)), .18 * size, "#7A4A28", lambda _p: {"loose": 1.0}, seg=8, rings=5)


def crab(k, at, yaw):
    """One small sleepy local, facing the camera. Ping-pong eyes, like everybody else here (SH-6)."""
    t = Matrix.Rotation(yaw, 3, "Z")
    at = Vector(at)
    shell, dark = "#FF8F3A", "#E0702A"
    put = lambda v: at + t @ Vector(v)
    k.ball(put((0, 0, .15)), (.30, .23, .17), shell, STILL, seg=12, rings=7, rot=t)
    for s in (-1, 1):
        for i in range(3):
            k.tube([(put((s * .22, -.10 + i * .10, .12)), .045), (put((s * .40, -.13 + i * .13, .16)), .045), (put((s * .47, -.15 + i * .16, .01)), .035)], dark, STILL, sides=5, levels=0)
        k.tube([(put((s * .22, -.14, .15)), .06), (put((s * .38, -.28, .20)), .06)], dark, STILL, sides=6, levels=1)
        k.ball(put((s * .42, -.36, .22)), (.12, .15, .10), shell, STILL, seg=8, rings=6, rot=t)
        k.tube([(put((s * .10, -.10, .26)), .035), (put((s * .11, -.13, .40)), .035)], dark, STILL, sides=5, levels=1)
        k.ball(put((s * .115, -.14, .44)), .095, "#FFFFFF", STILL, seg=9, rings=6)
        k.ball(put((s * .10, -.215, .455)), (.045, .035, .05), "#18202C", STILL, seg=8, rings=6)


def build_palm():
    k, r = L.Sculpt(4), RADIUS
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
        for j in range(3):
            a = j * 2.1 + x
            k.ball((x + math.cos(a) * .22, y + math.sin(a) * .18, .92 + .10 * (j == 2)), .32 + .05 * (j % 2), P["leaf"], STILL, seg=9, rings=6)
    for x, y in ((-1.55, .15), (.95, -.18), (-.60, -.62)):
        k.ball((x, y, high(x, y) + .22), (.11, .11, .06), "#FFFFFF", STILL, seg=6, rings=4)
        k.ball((x, y, high(x, y) + .27), .055, P["shell"], STILL, seg=6, rings=4)
    crab(k, (1.75, -1.35, high(1.75, -1.35)), .35)
    return joined("island_palm", ground, k)


def joined(name, ground, k, pools=None):
    """pools: {ground vertex: darkness}, for land too coarse to carry its own shadows (see pool)."""
    # Join land and what stands on it, then paint the soft cast shadow into the land's vertices (LT-5).
    whole = L.Sculpt(4)
    whole.v, whole.w = ground.v + k.v, ground.w + k.w
    whole.f = ground.f + [[i + len(ground.v) for i in f] for f in k.f]
    whole.c = ground.c + k.c
    ob = whole.finish(name, ao=.66, reach=1.1, cool=3.0)
    cast = BVHTree.FromPolygons([tuple(p) for p in k.v], k.f)
    rng = random.Random(1)
    rays = [(SUN + Vector([rng.uniform(-.10, .10) for _ in range(3)])).normalized() for _ in range(24)]
    dark = [pools.get(i, 0.0) for i in range(len(ground.v))] if pools else []
    for p in ground.v if not pools else []:
        q = p + Vector((0, 0, .06))
        dark.append(sum(cast.ray_cast(q, d, 9)[0] is not None for d in rays) / len(rays) if p.z > -.1 else 0.0)
    attr, uv = ob.data.color_attributes["Col"], ob.data.uv_layers[0]
    for poly in ob.data.polygons:
        for li, vi in zip(poly.loop_indices, poly.vertices):
            c = attr.data[li].color
            if pools and vi < len(dark):
                c = L.rgb(whole.c[poly.index])  # no crease shadow either: the pools do that job
            if vi < len(dark):
                s = dark[vi]
                c = [c[0] * L.lerp(1, .56, s), c[1] * L.lerp(1, .58, s), c[2] * L.lerp(1, 1.10, s), 1.0]
            attr.data[li].color = (c[0], c[1], c[2], 1.0)
            uv.data[li].uv = (whole.w[vi].get("loose", 0.0), 0.0)
    return ob


def rock(k, x, y, z, s, seed):
    k.plate([(x + p.x, y + p.y) for p in outline(s, 8, .10, (seed, seed * 2, seed * 3))],
            [(z - .25, 1.0, None), (z + s * .30, 1.04, None), (z + s * .72, .74, None), (z + s * .86, .34, None)], P["rock"], STILL, levels=1)


def umbrella(k, x, y, z, col, lean):
    """A fat striped parasol. The canopy stirs a little in the wind."""
    n, top = 12, Vector((x + lean[0], y + lean[1], z + 2.1))
    k.tube([((x, y, z - .2), .07), (top + Vector((0, 0, .35)), .07)], P["cream"], STILL, sides=6, levels=0)
    tilt = Vector((lean[0], lean[1], 2.1)).to_track_quat("Z", "Y").to_matrix()
    prof = [(1.42, -.16), (1.46, -.02), (1.12, .24), (.62, .44), (.14, .53)]
    vs = [top + tilt @ Vector((math.cos(2 * math.pi * j / n) * q * (.95 if j % 2 else 1), math.sin(2 * math.pi * j / n) * q * (.95 if j % 2 else 1), h)) for q, h in prof for j in range(n)]
    fs = [[i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j] for i in range(4) for j in range(n)] + [[4 * n + j for j in range(n)]]
    k.cage(vs, fs, [col if (j // 2) % 2 else P["cream"] for _ in range(4) for j in range(n)] + [col], lambda _p: {"loose": .12, STILL: .88}, levels=1)
    k.ball(top + tilt @ Vector((0, 0, .56)), .11, col, STILL, seg=8, rings=5)


def towel(k, x, y, z, yaw, a, b):
    t, rows, cols = Matrix.Rotation(yaw, 3, "Z"), 7, []
    vs, fs = [], []
    for i in range(rows + 1):
        for s, h in ((-1, 0), (-1, .07), (1, .07), (1, 0)):
            vs.append(Vector((x, y, z)) + t @ Vector((s * .62, (i / rows - .5) * 2.4, h)))
    for i in range(rows):
        for q in range(3):
            fs.append([i * 4 + q, i * 4 + q + 1, i * 4 + q + 5, i * 4 + q + 4])
            cols.append(a if i % 2 else b)
    fs += [[0, 1, 2, 3], [rows * 4 + q for q in range(4)]]
    k.cage(vs, fs, cols + [b, b], STILL, levels=1)


def lounger(k, x, y, z, yaw):
    """A fat striped sun lounger, feet end toward the camera, with a coconut drink beside it. The swimmer lies here on the
    title screen: seat height and hinge must match LOUNGE in scripts/view/swimmer_view.gd."""
    t = Matrix.Rotation(yaw, 3, "Z")
    put = lambda dx, dy, dz: Vector((x, y, z)) + t @ Vector((dx, dy, dz))
    path = [(-1.30, .40), (-.98, .42), (-.66, .42), (-.33, .42), (0, .42), (.30, .60), (.60, .79), (.90, .98), (1.20, 1.17), (1.50, 1.35)]
    vs, fs, cols = [], [], []
    for dy, h in path:
        for s, up in ((-1, 0), (-1, .16), (1, .16), (1, 0)):
            vs.append(put(s * .66, dy, h + up))
    for i in range(len(path) - 1):
        for q in range(3):
            fs.append([i * 4 + q, i * 4 + q + 1, i * 4 + q + 5, i * 4 + q + 4])
            cols.append(P["cream"] if i % 2 else P["boat_teal"])
        fs.append([i * 4 + 3, i * 4, i * 4 + 4, i * 4 + 7])
        cols.append(P["cream"])
    e = 4 * (len(path) - 1)
    fs += [[0, 1, 2, 3], [e + q for q in range(4)]]
    k.cage(vs, fs, cols + [P["cream"], P["cream"]], STILL, levels=1)
    for s in (-1, 1):
        k.tube([(put(s * .70, -1.36, .40), .085), (put(s * .70, 0, .42), .085), (put(s * .70, 1.56, 1.36), .085)], P["wood"], STILL, sides=6, levels=0)
        for dy, h in ((-1.05, .42), (.15, .50)):
            k.tube([(put(s * .70, dy, h), .085), (put(s * .74, dy, -.15), .10)], P["wood"], STILL, sides=6, levels=0)
    c = put(-1.12, -.35, .24)
    k.ball(c, .27, P["wood_dark"], STILL, seg=10, rings=6)
    k.ball(c + Vector((0, 0, .13)), .215, P["cream"], STILL, seg=10, rings=6)
    k.tube([(c + Vector((.05, .02, .2)), .04), (c + Vector((.16, .06, .62)), .04)], P["coral"], STILL, sides=5, levels=0)


def castle(k, x, y, z):
    """A proud sandcastle: four round towers, walls and a keep, pale on top so the plan reads from above."""
    wet, pale, t = P["sand_wet"], P["sand_top"], Matrix.Rotation(.3, 3, "Z")
    put = lambda dx, dy, dz=0: Vector((x, y, z)) + t @ Vector((dx, dy, dz))
    d = .74
    for a, b in (((-d, -d), (d, -d)), ((d, -d), (d, d)), ((d, d), (-d, d)), ((-d, d), (-d, -d))):
        k.tube([(put(*a, .16), (.15, .26)), (put(*b, .16), (.15, .26))], wet, STILL, sides=6, levels=0)
    for dx, dy, w, h in ((-d, -d, .34, .62), (d, -d, .34, .62), (d, d, .34, .62), (-d, d, .34, .62), (0, 0, .46, 1.05)):
        c = put(dx, dy)
        k.plate([(c.x + p.x, c.y + p.y) for p in outline(w, 7)], [(z - .1, 1.15, wet), (z + h * .85, .92, wet), (z + h, 1.10, wet), (z + h + .02, .78, pale), (z + h - .02, .4, pale)], pale, STILL, levels=1)
    top = put(0, 0, 1.0)
    k.tube([(top, .05), (top + Vector((0, 0, .95)), .05)], P["cream"], STILL, sides=5, levels=0)
    f = top + Vector((0, 0, .85))
    k.plate([(f.x + a, f.y + b) for a, b in ((0, .24), (0, -.24), (.42, -.18), (.85, 0), (.42, .18))], [(f.z, 1, None), (f.z + .07, 1, None)], P["boat_orange"], STILL, levels=1)


def bucket(k, x, y, z):
    c = P["boat_teal"]
    k.plate([(x + p.x, y + p.y) for p in outline(.36, 10)], [(z - .02, .72, c), (z + .42, .98, P["cream"]), (z + .52, 1.06, c), (z + .53, .84, P["sand_wet"]), (z + .46, .5, None)], P["sand_wet"], STILL, levels=1)


def beach_ball(k, x, y, z, s):
    seg, rings = 12, 8
    pie = [P["coral"], P["cream"], P["boat_teal"], P["cream"], P["shell"], P["cream"]]
    k.ball((x, y, z + s * .92), s, [pie[(f % seg) // 2] for f in range(seg * rings)], STILL, seg=seg, rings=rings, rot=Matrix.Rotation(.7, 3, "X") @ Matrix.Rotation(.4, 3, "Z"))


def build_beach():
    """Where every run starts. You lie on the lounger, then run up the middle to (0, 6.7) and dive in; nothing else goes in
    that lane, and nothing tall in front of the camera (CM-4). Two crabs have the place to themselves."""
    k, ground, pools, laid = L.Sculpt(5), L.Sculpt(5), {}, []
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
    for x, y, yaw in ((-1.9, 4.6, .5), (1.5, 4.5, -.4)):
        crab(k, on(x, y), yaw)
        pool(x, y, .52, .56, .1)
    # Where pools overlap, each takes the darkest one there, or the upper one's clear rim would cut into the lower.
    for i in pools:
        for c, away, long, wide, dark in laid:
            d = ground.v[i].xy - c
            q = math.hypot(d.dot(away) / long, d.dot(Vector((-away.y, away.x))) / wide)
            pools[i] = max(pools[i], dark * (1 - L.smooth(.40, 1.0, q)))
    ob = joined("island_beach", ground, k, pools)
    # The pools are lit exactly like the sand under them, or their rims would show.
    me = ob.data
    normals = [v.normal.copy() for v in me.vertices]
    for i in pools:
        at = ground.v[i]
        near = [(1 / ((me.vertices[q].co - at).length + .01), q) for q in ground.f[land.ray_cast(at + Vector((0, 0, 5)), Vector((0, 0, -1)))[2]]]
        normals[i] = sum((me.vertices[q].normal * w for w, q in near), Vector()).normalized()
    me.normals_split_custom_set_from_vertices([tuple(n) for n in normals])
    return ob


def starfish(k, x, y, z, r, yaw, col):
    pts = [(x + math.cos(yaw + math.pi * i / 5) * r * (.42 if i % 2 else 1), y + math.sin(yaw + math.pi * i / 5) * r * (.42 if i % 2 else 1)) for i in range(10)]
    k.plate(pts, [(z - .02, 1.0, None), (z + .10, 1.0, None), (z + .16, .55, None)], col, STILL, levels=1)


def eyes(k, put, wide, y, z, r):
    """Ping-pong eyes on top (SH-6), looking at the camera."""
    for s in (-1, 1):
        k.ball(put((s * wide, y, z)), r, "#FFFFFF", STILL, seg=9, rings=6)
        k.ball(put((s * wide * .9, y - r * .80, z + r * .15)), (r * .48, r * .38, r * .54), "#18202C", STILL, seg=8, rings=6)


def turtle(k, x, y, z, yaw):
    """A sea turtle on holiday, flat out on its own towel."""
    t = Matrix.Rotation(yaw, 3, "Z")
    put = lambda v: Vector((x, y, z)) + t @ Vector(v)
    skin = P["grass"]
    k.ball(put((0, 0, .16)), (.56, .66, .20), P["sand_top"], STILL, seg=14, rings=6, rot=t)
    k.ball(put((0, .02, .24)), (.60, .70, .36), P["wood_dark"], STILL, seg=16, rings=9, rot=t)
    for dx, dy, r in [(0, .02, .25)] + [(math.sin(a) * .34, .02 + math.cos(a) * .42, .165) for a in (i * math.pi / 3 for i in range(6))]:
        h = .24 + .36 * math.sqrt(max(0, 1 - (dx / .60) ** 2 - ((dy - .02) / .70) ** 2))
        k.ball(put((dx, dy, h - .03)), (r, r, .075), P["wood"], STILL, seg=8, rings=5, rot=t)
    for s in (-1, 1):
        for at, size, turn in (((s * .66, -.42, .13), (.40, .17, .08), s * .55), ((s * .50, .62, .11), (.25, .13, .07), s * -.6)):
            k.ball(put(at), size, skin, STILL, seg=10, rings=6, rot=t @ Matrix.Rotation(turn, 3, "Z"))
    k.tube([(put((0, -.55, .20)), .15), (put((0, -.80, .28)), .15)], skin, STILL, sides=7, levels=1)
    k.ball(put((0, -.95, .32)), (.25, .27, .21), skin, STILL, seg=12, rings=8, rot=t)
    eyes(k, put, .13, -1.02, .51, .115)


def gull(k, x, y, z, yaw, s=1.0):
    """A plump gull that has seen it all."""
    t = Matrix.Rotation(yaw, 3, "Z") * s
    r3 = Matrix.Rotation(yaw, 3, "Z")
    put = lambda v: Vector((x, y, z)) + t @ Vector(v)
    k.ball(put((0, .04, .36)), (.25 * s, .36 * s, .24 * s), "#FFFFFF", STILL, seg=12, rings=8, rot=r3)
    k.ball(put((0, -.22, .64)), (.19 * s, .19 * s, .18 * s), "#FFFFFF", STILL, seg=11, rings=7, rot=r3)
    k.tube([(put((0, -.36, .62)), .07 * s), (put((0, -.58, .57)), .045 * s)], P["boat_orange"], STILL, sides=6, levels=1)
    for q in (-1, 1):
        k.ball(put((q * .22, .12, .42)), (.09 * s, .36 * s, .16 * s), P["rock"], STILL, seg=9, rings=6, rot=r3 @ Matrix.Rotation(q * -.16, 3, "Z"))
        k.tube([(put((q * .09, 0, .18)), .035 * s), (put((q * .10, -.02, 0)), .05 * s)], P["boat_orange"], STILL, sides=5, levels=0)
    eyes(k, put, .095, -.32, .77, .085)


def cloth(k, at, along, pts, col, loose=.5):
    """Something flat hung on a line: pts (across, down) from the peg point, a thin soft sheet facing the camera."""
    at, along = Vector(at), Vector(along).normalized()
    out, n = along.cross(Vector((0, 0, 1))), len(pts)
    vs = [at + along * a + Vector((0, 0, -d)) + out * (q + .10 * d) for q in (-.045, .045) for a, d in pts]
    low = max(d for _a, d in pts)
    fs = [list(range(n)), [n + i for i in range(n)]] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    give = lambda p: loose * min(1, max(0, (at.z - p.z) / low))
    k.cage(vs, fs, col, lambda p: {"loose": give(p), STILL: 1 - give(p)}, levels=1)


def shore_land(ph, wob, top, dry=None):
    """A round of sand for the game's circle, `top` m high in the middle."""
    ground, dry = L.Sculpt(4), dry or P["sand_top"]
    lay = [(-.8, 1.17, P["sand_wet"]), (-.12, 1.09, P["sand_wet"]), (.14, .98, P["sand"]), (top * .55, .87, P["sand"]),
           (top * .85, .68, P["sand"]), (top * .96, .46, dry), (top, .20, dry)]
    land = ground.plate([tuple(p) for p in outline(RADIUS, 16, wob, ph)], lay, P["sand"], STILL, levels=2)
    return ground, lambda x, y: land.ray_cast(Vector((x, y, 9)), Vector((0, 0, -1)))[0].z


def build_sandbar():
    """Low and bare: a tide pool, a parasol, and a turtle that got here first."""
    k = L.Sculpt(4)
    ground, high = shore_land(SANDBAR[:3], SANDBAR[3], .50)
    on = lambda x, y: (x, y, high(x, y))
    x, y = 1.25, -.35  # the pool
    pool = [(x + p.x, y + p.y) for p in outline((.98, .70), 12, .08, (.8, 2.0, .5))]
    z = high(x, y)
    ground.plate(pool, [(z - .12, 1.22, P["sand_wet"]), (z + .05, 1.15, P["sand_wet"]), (z + .055, 1.0, P["shallow"]), (z + .03, .90, P["shallow"]), (z + .03, .52, P["water_pale"])], P["water_pale"], STILL, levels=1)
    starfish(k, 1.42, -.22, z + .02, .27, .5, P["boat_orange"])
    umbrella(k, *on(-.15, 1.55), P["boat_teal"], (-.35, .05))
    towel(k, *on(-1.15, .25), -.30, P["coral"], P["cream"])
    turtle(k, -1.15, .32, high(-1.15, .25) + .06, -.30)
    c = Vector(on(-2.15, -.30)) + Vector((0, 0, .20))  # its drink
    k.ball(c, .25, P["wood_dark"], STILL, seg=10, rings=6)
    k.ball(c + Vector((0, 0, .12)), .20, P["cream"], STILL, seg=10, rings=6)
    k.tube([(c + Vector((.04, .02, .18)), .04), (c + Vector((.15, .06, .58)), .04)], P["coral"], STILL, sides=5, levels=0)
    a, b = Vector(on(1.15, 1.75)), Vector(on(2.45, .95))  # driftwood
    k.tube([(a + Vector((0, 0, .10)), .13), (a.lerp(b, .35) + Vector((.05, .10, .20)), .18), (a.lerp(b, .7) + Vector((0, .04, .17)), .16), (b + Vector((0, 0, .10)), .10)], P["wood"], STILL, sides=7, levels=1)
    m = a.lerp(b, .45) + Vector((.05, .08, .2))
    k.tube([(m, .10), (m + Vector((.22, .38, .22)), .06)], P["wood"], STILL, sides=6, levels=1)
    for x, y, r, yaw, col in ((-.30, -1.55, .30, .2, P["coral"]), (.35, -2.05, .21, 1.0, P["boat_orange"])):
        starfish(k, *on(x, y), r, yaw, col)
    for x, y, s, seed in ((-2.25, 1.20, .40, 5), (-1.75, 1.70, .26, 2)):
        rock(k, *on(x, y), s, seed)
    return joined("island_sandbar", ground, k)


def build_lighthouse():
    """A fat toy lighthouse on its rock. The gull has the best seat; the keeper does the washing."""
    k = L.Sculpt(4)
    ground, high = shore_land(LIGHTHOUSE[:3], LIGHTHOUSE[3], .62)
    on = lambda x, y: (x, y, high(x, y))
    X, Y = -.70, .75
    circle = lambda r, n=14: [(X + p.x, Y + p.y) for p in outline(r, n)]
    ground.plate([(X + p.x, Y + p.y) for p in outline(1.72, 11, .08, (1.0, 2.2, .4))], [(.40, 1.0, None), (.74, 1.02, None), (.90, .84, None), (.94, .5, None)], P["rock"], STILL, levels=2)
    bands, z0, h = [P["cream"], P["coral"], P["cream"], P["coral"], P["cream"]], .86, .56
    lay = []
    for i, col in enumerate(bands):
        for q in (0, .5):
            lay.append((z0 + (i + q) * h, L.lerp(1.0, .64, ((i + q) / 5) ** .8), col))
    top = z0 + 5 * h
    k.plate(circle(1.02), lay + [(top, .64, None)], P["cream"], STILL, levels=1)
    k.plate(circle(.98), [(top - .05, .82, None), (top + .02, 1.0, None), (top + .16, 1.0, None), (top + .20, .8, None)], P["navy"], STILL, levels=1)
    k.plate(circle(.52, 10), [(top + .1, 1.0, None), (top + .4, 1.06, None), (top + .78, 1.0, None)], P["shell_light"], STILL, levels=1)
    for i in range(6):
        a = math.pi * 2 * (i + .5) / 6
        d = Vector((math.cos(a), math.sin(a), 0))
        c = Vector((X, Y, top))
        k.tube([(c + d * .58 + Vector((0, 0, .1)), .05), (c + d * .58 + Vector((0, 0, .82)), .05)], P["navy"], STILL, sides=5, levels=0)
        k.tube([(c + d * .90 + Vector((0, 0, .1)), .05), (c + d * .90 + Vector((0, 0, .48)), .05)], P["cream"], STILL, sides=5, levels=0)
    k.ring((X, Y, top + .48), .90, .06, P["cream"], STILL, seg=20, tube=6)
    k.plate(circle(.86), [(top + .72, .9, None), (top + .78, 1.0, None), (top + .90, .96, None), (top + 1.18, .52, None), (top + 1.34, .16, None)], P["coral"], STILL, levels=1)
    gull(k, X, Y, top + 1.27, .35, 1.0)
    front = lambda dx, z: Vector((X + dx, Y - math.sqrt(max(0, (1.02 * L.lerp(1, .64, max(0, (z - z0) / (5 * h)) ** .8)) ** 2 - dx * dx)), z))
    k.ball(front(0, 1.22), (.27, .10, .44), P["wood_dark"], STILL, seg=12, rings=8)  # door
    k.ball(front(.12, 1.22) + Vector((0, -.09, 0)), .05, P["cream"], STILL, seg=6, rings=4)
    for z in (2.25, 3.20):
        k.ball(front(.05, z), (.17, .08, .20), P["navy"], STILL, seg=10, rings=6)
    for i in range(3):  # steps down to the sand
        x, y = X + .10 * i, Y - 1.25 - .36 * i
        k.plate([(x + p.x, y + p.y) for p in outline((.42, .26), 8)], [(.50, 1.0, None), (.92 - .12 * i, 1.0, None), (.96 - .12 * i, .7, None)], P["sand_top"] if i % 2 else P["cream"], STILL, levels=1)
    # The washing: a striped bathing suit, odd socks and a towel, between two poles.
    a, b = Vector(on(.85, 1.55)), Vector(on(2.45, .65))
    up, along = Vector((0, 0, 1.75)), (b - a).normalized()
    for p in (a, b):
        k.tube([(p - Vector((0, 0, .2)), .08), (p + up + Vector((0, 0, .1)), .07)], P["wood"], STILL, sides=6, levels=0)
        k.ball(p + up + Vector((0, 0, .12)), .11, P["wood_dark"], STILL, seg=7, rings=5)
    line = lambda t: a.lerp(b, t) + up - Vector((0, 0, .22 * math.sin(math.pi * t)))
    k.tube([(line(i / 6), .045) for i in range(7)], P["cream"], STILL, sides=5, levels=0)
    suit = [(-.24, 0), (-.13, 0), (-.10, .22), (.10, .22), (.13, 0), (.24, 0), (.27, .45), (.24, .80), (.07, 1.02), (-.07, 1.02), (-.24, .80), (-.27, .45)]
    cloth(k, line(.50), along, suit, P["boat_teal"])
    for q, col in ((.17, P["coral"]), (.80, P["boat_orange"])):
        cloth(k, line(q), along, [(-.09, 0), (.09, 0), (.09, .38), (.26, .46), (.24, .60), (-.02, .60), (-.09, .48)], col, .6)
    for x, y, s, seed in ((-2.45, .10, .50, 4), (-2.15, 1.55, .62, 7), (.35, 2.30, .42, 3), (2.35, -.75, .36, 9)):
        rock(k, *on(x, y), s, seed)
    for x, y in ((.55, .75), (-2.15, -.75)):
        for j in range(3):
            a = j * 2.1 + x
            k.ball((x + math.cos(a) * .2, y + math.sin(a) * .16, high(x, y) + .14 + .08 * (j == 2)), .27 + .04 * (j % 2), P["leaf"], STILL, seg=9, rings=6)
    return joined("island_lighthouse", ground, k)


def build_raft():
    """Logs lashed into a round raft, so there's deck wherever the game lets you stand. An awning, a barrel, a passenger."""
    k, ground, rng = L.Sculpt(4), L.Sculpt(4), random.Random(5)
    deck = .50
    for i in range(9):
        x = (i - 4) * .71
        half = math.sqrt(3.35 ** 2 - x * x) + rng.uniform(-.10, .10)
        n = max(3, round(half * 2 / .75))
        pts = [(Vector((x, L.lerp(-half, half, j / n), .13)), .375) for j in range(n + 1)]
        ground.tube(pts, P["wood_dark"] if i % 2 else P["wood"], STILL, sides=6, levels=1, crisp=True)
    for y in (-1.75, 1.75):
        w = math.sqrt(3.2 ** 2 - y * y)
        k.tube([(Vector((-w, y, deck + .06)), .13), (Vector((0, y, deck + .06)), .13), (Vector((w, y, deck + .06)), .13)], P["wood_dark"], STILL, sides=6, levels=1)
        for i in range(-3, 4, 2):
            k.ring((i * .71, y, deck + .06), .15, .055, P["cream"], STILL, seg=9, tube=5, rot=Matrix.Rotation(math.pi / 2, 3, "Y"))
    # The awning: striped cloth sloping back, on four poles. From above it's the raft's big shape.
    cx, w, y0, y1, h0, h1 = -.15, 1.45, .45, 2.15, 2.05, 1.35
    cols, rows, vs, fs, fc = 8, 4, [], [], []
    for side in (0, 1):
        for r in range(rows + 1):
            for c in range(cols + 1):
                u, v = c / cols, r / rows
                sag = .22 * math.sin(math.pi * u) * math.sin(math.pi * v) + (.05 if (c % 2 and r in (0, rows)) else 0)
                vs.append(Vector((cx + (u * 2 - 1) * w, L.lerp(y0, y1, v), deck + L.lerp(h0, h1, v) - sag - side * .09)))
    g = (rows + 1) * (cols + 1)
    at = lambda s, r, c: s * g + r * (cols + 1) + c
    for s in (0, 1):
        for r in range(rows):
            for c in range(cols):
                fs.append([at(s, r, c), at(s, r, c + 1), at(s, r + 1, c + 1), at(s, r + 1, c)])
                fc.append(P["cream"] if c % 2 else P["coral"])
    rim = [(0, c) for c in range(cols)] + [(r, cols) for r in range(rows)] + [(rows, c) for c in range(cols, 0, -1)] + [(r, 0) for r in range(rows, 0, -1)]
    for i, (r, c) in enumerate(rim):
        r2, c2 = rim[(i + 1) % len(rim)]
        fs.append([at(0, r, c), at(0, r2, c2), at(1, r2, c2), at(1, r, c)])
        fc.append(P["cream"] if min(c, c2) % 2 else P["coral"])
    give = lambda p: .45 * max(0, 1 - abs(p.x - cx) / w) * max(0, 1 - abs(p.y - 1.3) / .95)
    k.cage(vs, fs, fc, lambda p: {"loose": give(p), STILL: 1 - give(p)}, levels=1)
    for x in (cx - w + .06, cx + w - .06):
        for y, h in ((y0 + .05, h0), (y1 - .05, h1)):
            k.tube([(Vector((x, y, deck - .1)), .08), (Vector((x, y, deck + h + .12)), .07)], P["wood"], STILL, sides=6, levels=0)
            k.ball((x, y, deck + h + .14), .11, P["cream"], STILL, seg=7, rings=5)
    towel(k, -.55, -.75, deck - .03, .25, P["boat_teal"], P["cream"])
    x, y = 1.90, .10  # the barrel, with the passenger on it
    barrel = [(deck - .05, .80, P["wood"]), (deck + .20, .97, P["navy"]), (deck + .32, 1.0, P["wood"]), (deck + .62, 1.0, P["navy"]), (deck + .74, .97, P["wood"]), (deck + .95, .80, P["wood_dark"]), (deck + .93, .5, P["wood_dark"])]
    k.plate([(x + p.x, y + p.y) for p in outline(.50, 11)], barrel, P["wood_dark"], STILL, levels=1)
    gull(k, x, y, deck + .92, -.40, 1.05)
    for x, y, r in ((-2.10, .25, .24), (-2.35, -.20, .20), (-1.88, -.18, .21)):  # ship's stores
        k.ball((x, y, deck + r * .8), r, "#7A4A28", STILL, seg=9, rings=6)
    p = Vector((1.95, 1.45, deck))  # a pennant
    k.tube([(p, .09), (p + Vector((0, 0, 2.9)), .07)], P["wood"], STILL, sides=6, levels=0)
    k.ball(p + Vector((0, 0, 2.95)), .12, P["cream"], STILL, seg=7, rings=5)
    flag = [(0, .32), (0, -.32), (.45, -.24), (.95, 0), (.45, .24)]
    k.plate([(p.x + a + .02, p.y + b) for a, b in flag], [(p.z + 2.62, 1, None), (p.z + 2.72, 1, None)], P["boat_orange"], lambda v: {"loose": min(1, max(0, (v.x - p.x) / .95)), STILL: 1 - min(1, max(0, (v.x - p.x) / .95))}, levels=1)
    return joined("island_raft", ground, k)


BUILD = {"palm": build_palm, "beach": build_beach, "sandbar": build_sandbar, "lighthouse": build_lighthouse, "raft": build_raft}
for kind in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else BUILD:
    S.reset_scene()
    ob = BUILD[kind]()
    ob.vertex_groups.clear()
    export_glb("island_" + kind, [ob])
