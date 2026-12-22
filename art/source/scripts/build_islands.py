"""Islands (bible SH-, CV-9 to CV-11, LT-5 to LT-7, BU-4). Run:
  blender -b --factory-startup -P art/source/scripts/build_islands.py [-- palm beach]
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


BUILD = {"palm": build_palm, "beach": build_beach}
for kind in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else BUILD:
    S.reset_scene()
    ob = BUILD[kind]()
    ob.vertex_groups.clear()
    export_glb("island_" + kind, [ob])
