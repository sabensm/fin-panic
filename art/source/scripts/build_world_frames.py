"""World props for the three kickoff style frames (throwaway shapes until Mike picks a look).

Run: blender -b --factory-startup -P art/source/scripts/build_world_frames.py -- <out dir> [lagoon|toy|postcard ...]
Writes <out dir>/<style>_<prop>.glb outside the repo; tools/shots/style_frames.gd loads them at run time.
Same kit as the characters (lib_character): coarse cages rounded off, flat colour, painted crease shadow, no textures.
z = 0 is the waterline.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import lib_character as L  # noqa: E402
import lib_style as S  # noqa: E402

W = "root"
WHITE, INK = "#FFFFFF", "#18202C"

LOOKS = {
    # Clear, sunny, natural: scalloped leaves, soft slopes.
    "lagoon": dict(sand="#F7DCA0", sand2="#FBE9C2", wet="#E9BE7C", grass="#7CCB4E", leaf=("#3FA845", "#5CC252"), rib="#9BE06A", trunk=("#B97B48", "#9A6238"),
                   rock="#A9B4C4", bush="#3E9E4C", shade="#C4AEB4", shell=("#FFB81F", "#FFDF7A"), jelly=("#C65BE0", "#F0B8FA"), buoy=("#FF8F6B", "#FFF6E6"), row=("#FFF6E6", "#1F3F66")),
    # Bath toys: everything blown up like an inflatable.
    "toy": dict(sand="#FFD27A", sand2="#FFE09A", wet="#F2B45C", grass="#59D66B", leaf=("#22B463", "#2ECC71"), rib="#7BEB9B", trunk=("#FF9F5A", "#F07F3C"),
                rock="#B8A6E8", bush="#22B463", shade="#EDB257", shell=("#FFC21F", "#FFE98F"), jelly=("#FF5FB4", "#FFC2E4"), buoy=("#FF5470", "#FFFFFF"), row=("#FFFFFF", "#FF9A1F")),
    # A printed seaside poster: few colours, clean cut shapes, stepped sand.
    "postcard": dict(sand="#F7D9A0", sand2="#FBEBCB", wet="#E8A66B", grass="#5E9C76", leaf=("#1F6F5C", "#3C8F6E"), rib="#1F6F5C", trunk=("#C4704A", "#C4704A"),
                     rock="#2F5D73", bush="#1F6F5C", shade="#E5B97C", shell=("#E8920C", "#FFD36B"), jelly=("#B0479A", "#E9A6CF"), buoy=("#E4573D", "#FFF7E4"), row=("#FFF7E4", "#2F5D73")),
}


def outline(r, n, wob, seed):
    rng = random.Random(seed)
    ph = [rng.uniform(0, 6.28) for _ in range(3)]
    out = []
    for i in range(n):
        a = 2 * math.pi * i / n
        k = 1 + wob * (math.sin(a * 2 + ph[0]) + .6 * math.sin(a * 3 + ph[1]) + .35 * math.sin(a * 5 + ph[2]))
        out.append((math.cos(a) * r * k, math.sin(a) * r * k))
    return out


def frond(k, style, c, root, yaw, length, width, droop, i):
    """One palm leaf from `root`, seen from above. Every look has its own cut."""
    turn = Matrix.Rotation(yaw, 3, "Z")
    if style == "toy":
        pts = []
        for s in range(6):
            t = s / 5
            pts.append((Vector(root) + turn @ Vector((length * t, 0, .38 * math.sin(t * 2.4) - droop * t * t)), (width * (.42 + .62 * math.sin(math.pi * min(1, t * .9 + .12))) * .62, .20)))
        k.tube(pts, c["leaf"][i % 2], W, sides=8, levels=2, up=(-math.sin(yaw), math.cos(yaw), 0))
        return
    n = 9
    verts, faces, cols = [], [], []
    for s in range(n):
        t = s / (n - 1)
        half = width * .5 * max(.10, math.sin(math.pi * (t * .86 + .13)) ** .8)
        sweep = 0.0
        if style == "lagoon":
            half *= 1.18 if s % 2 else .68
            sweep = .16 if s % 2 else -.02
        z = .30 * math.sin(t * 2.2) - droop * t * t
        for f, dz in ((-1, -.13), (-.5, -.02), (0, .06), (.5, -.02), (1, -.13)):
            verts.append(Vector(root) + turn @ Vector((length * t + sweep * abs(f), half * f, z + dz)))
        for f, dz in ((-1, -.17), (-.5, -.08), (0, -.03), (.5, -.08), (1, -.17)):
            verts.append(Vector(root) + turn @ Vector((length * t + sweep * abs(f), half * f * .96, z + dz)))
    m = 10
    lo, hi = c["leaf"]
    for s in range(n - 1):
        a, b = s * m, (s + 1) * m
        for q in range(4):
            faces.append([a + q, a + q + 1, b + q + 1, b + q])
            cols.append((lo if q < 2 else hi) if style == "postcard" else (hi if q in (1, 2) else lo))
            faces.append([a + 5 + q, b + 5 + q, b + 6 + q, a + 6 + q])
            cols.append(lo)
        faces += [[a, b, b + 5, a + 5], [a + 4, a + 9, b + 9, b + 4]]
        cols += [lo, lo]
    e = (n - 1) * m
    faces += [[5, 6, 1, 0], [6, 7, 2, 1], [7, 8, 3, 2], [8, 9, 4, 3]] + [[e + q, e + q + 1, e + q + 6, e + q + 5] for q in range(4)]
    cols += [lo] * 8
    k.cage(verts, faces, cols, W, levels=1)


def palm(k, style, c, at, size, lean, yaw, ground):
    top = Vector(at) + Matrix.Rotation(yaw, 3, "Z") @ Vector((lean, 0, 3.0 * size))
    steps = 9 if style != "postcard" else 5
    pts, cols = [], []
    for i in range(steps + 1):
        t = i / steps
        p = Vector(at).lerp(top, t) + Matrix.Rotation(yaw, 3, "Z") @ Vector((-lean * .55 * math.sin(math.pi * t), 0, 0))
        r = L.lerp(.30, .17, t) * size * (1.35 if style == "toy" else 1.0) * (1.0 + (.12 if i % 2 and style != "postcard" else 0))
        pts.append((p, r))
        cols.append(c["trunk"][i % 2])
    k.tube(pts, cols[:-1], W, sides=8, levels=1)
    n = {"lagoon": 8, "toy": 7, "postcard": 7}[style]
    rng = random.Random(int(size * 100) + int(yaw * 10))
    ll, ww = {"lagoon": (1.95, .92), "toy": (1.6, .95), "postcard": (2.05, .80)}[style]
    leaves = L.Sculpt(3)
    for i in range(n):
        a = 2 * math.pi * i / n + rng.uniform(-.12, .12)
        d = rng.uniform(.75, 1.1) * size
        for to in (k, leaves):
            frond(to, style, c, top + Vector((0, 0, .02 * (i % 2))), a, ll * size * (1.0 if i % 2 else .9), ww * size, d, i)
    for i in range(3):
        a = 2.1 * i + .5
        k.ball(top + Vector((math.cos(a) * .24, math.sin(a) * .24, -.16)) * 1.0, .17 * size, "#7A4A28", W, seg=12, rings=8)
    if style == "toy":
        k.ball(top + Vector((0, 0, .12)), .2 * size, c["rib"], W)
    # The crown's shadow, laid on the ground as one flat tint: slid along the sun and pressed onto the sand.
    sun = Vector((-0.396, -0.472, 0.788))
    if style == "postcard":
        sun = Vector((-0.62, -0.45, 0.55))
    vs, ok = [], []
    for p in leaves.v:
        q = p - sun * ((p.z - .6) / sun.z)
        hit = ground.ray_cast(Vector((q.x, q.y, 9)), Vector((0, 0, -1)))[0]
        ok.append(hit is not None and hit.z > .02)
        vs.append((hit if hit else q) + Vector((0, 0, .025)))
    fs = []
    for f in leaves.f:
        if all(ok[i] for i in f):
            nrm = sum(((vs[f[i]] - vs[f[0]]).cross(vs[f[(i + 1) % len(f)]] - vs[f[0]]) for i in range(1, len(f) - 1)), Vector())
            if nrm.z > 1e-7:
                fs.append(f)
    return vs, fs


def island(style, c, r, seed, palms, extras):
    k = L.Sculpt(seed)
    pts = outline(r, 14, .055, seed)
    if style == "toy":
        lay = [(-.9, 1.10, c["wet"]), (-.5, 1.12, c["wet"]), (-.1, 1.10, c["sand"]), (.45, 1.04, c["sand"]), (.85, .85, c["sand2"]), (1.0, .5, c["sand2"])]
    elif style == "postcard":
        lay = [(-2.4, 1.20, c["wet"]), (-.2, 1.08, c["wet"]), (.10, 1.06, c["wet"]), (.16, .92, c["sand"]), (.42, .90, c["sand"]), (.47, .70, c["sand2"]), (.60, .68, c["sand2"]), (.63, .40, c["sand2"])]
    else:
        lay = [(-1.2, 1.20, c["wet"]), (-.6, 1.17, c["wet"]), (-.14, 1.10, c["wet"]), (.14, .98, c["sand"]), (.46, .80, c["sand"]), (.66, .52, c["sand2"]), (.70, .3, c["sand2"])]
    ground = k.plate(pts, lay, c["sand"], W, levels=3)
    if extras:
        g = [(x * .55 - .25 * r / 3, y * .50 + .35) for x, y in outline(r, 11, .10, seed + 5)]
        top = {"toy": 1.15, "postcard": .74, "lagoon": .88}[style]
        k.plate(g, [(top - .45, .92, c["grass"]), (top - .16, 1.0, c["grass"]), (top, .82, c["grass"]), (top + .03, .45, c["grass"])], c["grass"], W, levels=2)
    shadows = [palm(k, style, c, p[0], p[1], p[2], p[3], ground) for p in palms]
    rng = random.Random(seed)
    if extras:
        for at, s in (((r * .66, r * .42), .52), ((r * .82, r * .18), .34), ((-r * .72, -r * .30), .40)):
            z = ground.ray_cast(Vector((at[0], at[1], 9)), Vector((0, 0, -1)))[0].z
            k.plate([(at[0] + x * 1.0, at[1] + y) for x, y in outline(s, 8, .10, rng.randint(0, 99))],
                    [(z - .25, 1.0, c["rock"]), (z + s * .35, 1.0, c["rock"]), (z + s * .75, .72, c["rock"]), (z + s * .85, .35, c["rock"])], c["rock"], W, levels=2)
        for bx, by in ((-r * .42, r * .52), (-r * .10, r * .62), (r * .22, r * .55)):
            for j in range(4):
                a = j * 1.7 + bx
                k.ball((bx + math.cos(a) * .24, by + math.sin(a) * .2, .95 + .10 * (j == 3)), .30 + .05 * (j % 2), c["bush"], W, seg=14, rings=9)
            k.ball((bx + .08, by - .22, 1.22), .12, WHITE, W, seg=10, rings=6)
            k.ball((bx + .08, by - .22, 1.29), .05, c["shell"][0], W, seg=8, rings=5)
    for vs, fs in shadows:
        k.add(vs, fs, c["shade"], W)
    return k


def shell(c):
    k = L.Sculpt()
    lip = [(-.20, -.42), (-.24, -.30)]
    for i in range(6):
        a = math.radians(158 - i * 27)
        lip.append((math.cos(a) * (.62 if i % 2 == 0 else .60), -.30 + math.sin(a) * .92))
    lip += [(.24, -.30), (.20, -.42)]
    k.plate(lip, [(-.12, .85, c["shell"][0]), (.0, 1.0, c["shell"][0]), (.10, .92, c["shell"][0]), (.16, .5, c["shell"][0])], c["shell"][0], W)
    for i in range(5):
        a = math.radians(146 - i * 28)
        d = Vector((math.cos(a) * .60, math.sin(a) * .88, 0))
        k.tube([(Vector((0, -.32, .12)) + d * .10, .05), (Vector((0, -.32, .17)) + d * .55, .085), (Vector((0, -.32, .08)) + d * 1.0, .10)], c["shell"][1], W, sides=6, levels=1)
    k.ball((0, -.36, .10), (.20, .13, .12), c["shell"][1], W)
    return k


def jelly(c):
    k = L.Sculpt()
    body, pale = c["jelly"]
    prof = [(.0, .62), (.10, .74), (.28, .72), (.50, .52), (.60, .22)]
    seg = 16
    verts = [Vector((math.cos(2 * math.pi * s / seg) * r, math.sin(2 * math.pi * s / seg) * r, z)) for z, r in prof for s in range(seg)]
    faces, cols = [], []
    for q in range(len(prof) - 1):
        for s in range(seg):
            faces.append([q * seg + s, q * seg + (s + 1) % seg, (q + 1) * seg + (s + 1) % seg, (q + 1) * seg + s])
            cols.append(body)
    faces += [list(range(seg))[::-1], [(len(prof) - 1) * seg + s for s in range(seg)]]
    cols += [body, body]
    k.cage(verts, faces, cols, W, levels=1)
    for i in range(9):
        a = 2 * math.pi * i / 9
        k.ball((math.cos(a) * .68, math.sin(a) * .68, .06), (.19, .19, .13), pale, W, seg=10, rings=7)
    for x, y, r in ((-.30, -.22, .10), (.34, -.16, .08), (.02, -.40, .07)):
        k.ball((x, y, .50 - .10 * (y < -.3)), (r, r, .05), pale, W, seg=10, rings=6)
    for i in range(5):
        x = (i - 2) * .22
        k.tube([((x, -.45, -.02), .10), ((x * 1.2 + .10, -.80, -.05), .09), ((x * 1.3 - .10, -1.10, -.06), .08), ((x * 1.4 + .08, -1.42 + .12 * abs(i - 2), -.08), .05)], pale if i % 2 else body, W, sides=6, levels=1)
    for s in (-1, 1):
        k.ball((s * .22, .26, .52), .20, WHITE, W, seg=16, rings=10)
        k.ball((s * .20, .33, .66), (.10, .10, .07), INK, W, seg=12, rings=8)
    return k


def coconut(c, straw):
    """Cut in half so it reads from above: a white disc in a brown rim."""
    k = L.Sculpt()
    s = 1.0 if straw else .72
    prof = [(-.35, .25), (-.12, .50), (.16, .60), (.22, .56), (.18, .46), (.02, .36), (-.02, .12)]
    col = ["#7A4A28", "#7A4A28", "#935C34", WHITE, WHITE, "#DDF6F2"]
    seg = 14
    verts = [Vector((math.cos(2 * math.pi * j / seg) * r * s, math.sin(2 * math.pi * j / seg) * r * s, z * s)) for z, r in prof for j in range(seg)]
    faces, cols = [], []
    for q in range(len(prof) - 1):
        for j in range(seg):
            faces.append([q * seg + j, q * seg + (j + 1) % seg, (q + 1) * seg + (j + 1) % seg, (q + 1) * seg + j])
            cols.append(col[q])
    faces += [list(range(seg))[::-1], [(len(prof) - 1) * seg + j for j in range(seg)]]
    cols += ["#7A4A28", "#DDF6F2"]
    k.cage(verts, faces, cols, W, levels=1)
    if straw:
        k.tube([((.10, -.05, .0), .05), ((.28, .10, .55), .05), ((.52, .22, .70), .05)], c["buoy"][0], W, sides=6, levels=1)
        at, n = Vector((-.26, .16, .52)), 8
        ring = [at + Vector((math.cos(2 * math.pi * j / n) * .36, math.sin(2 * math.pi * j / n) * .36, -.10)) for j in range(n)]
        tip = at + Vector((0, 0, .10))
        vs = ring + [tip, at + Vector((0, 0, -.06))]
        k.add(vs, [[j, (j + 1) % n, n] for j in range(n)], [c["buoy"][0] if j % 2 else WHITE for j in range(n)], W)
    return k


def halo(c):
    """The gold ring every pickup sits in."""
    k = L.Sculpt()
    k.ring((0, 0, .02), .98, (.12, .10), "#FFC52E", W, seg=36, tube=10)
    return k


def buoy(c, gap):
    k = L.Sculpt()
    if gap:
        g = "#1FB86A"
        k.plate(outline(.56, 12, 0, 1), [(-.30, .7, g), (-.05, 1.0, g), (.22, 1.0, WHITE), (.40, .80, g), (.78, .38, g), (.88, .2, g)], g, W, levels=2)
        k.tube([((0, 0, .8), .07), ((0, 0, 2.0), .06)], WHITE, W, sides=6)
        k.plate([(0, .10), (.02, .42), (.45, .36), (.98, .30), (.80, .02), (.98, -.26), (.45, -.24), (.02, -.24)], [(1.86, .96, g), (1.92, 1, g), (1.98, .96, g)], g, W, levels=2)
    else:
        a, b = c["row"]
        k.plate(outline(.42, 12, 0, 1), [(-.25, .6, a), (-.05, 1.0, a), (.10, 1.02, a), (.24, .92, b), (.38, .62, a), (.43, .30, a)], a, W, levels=2)
    return k


def lane(c, i):
    k = L.Sculpt()
    k.ball((0, 0, .02), (.24, .32, .20), c["buoy"][i], W, seg=12, rings=8)
    return k


def reef(c, seed):
    """Lumps and weeds on the sea floor (z = 0 is the floor here)."""
    k = L.Sculpt(seed)
    rng = random.Random(seed)
    cols = ["#5DBFC6", "#7CCDC2", "#55AFC8", "#A9C9BE"]  # quiet: the sea floor never competes with a pickup
    for i in range(6):
        a, d = rng.uniform(0, 6.28), rng.uniform(.2, 1.7)
        s = rng.uniform(.3, .75)
        k.ball((math.cos(a) * d, math.sin(a) * d, s * .3), (s, s * .9, s * .7), cols[i % 4], W, seg=16, rings=10)
    for i in range(7):
        a, d = rng.uniform(0, 6.28), rng.uniform(1.2, 2.2)
        p = Vector((math.cos(a) * d, math.sin(a) * d, 0))
        k.tube([(p, .10), (p + Vector((.15, .2, .5)), .13), (p + Vector((-.05, .5, 1.0)), .04)], "#3FA79C", W, sides=6, levels=1)
    return k


def foam_puffs(r, seed):
    """Shaving-cream foam round a toy island."""
    k = L.Sculpt()
    rng = random.Random(seed)
    pts = outline(r * 1.13, 44, .055, seed)
    for i, (x, y) in enumerate(pts):
        s = rng.uniform(.24, .42)
        k.ball((x, y, .02), (s, s, s * .6), WHITE, W, seg=12, rings=8)
    return k


def save(k, path):
    big = "island" in path or "beach" in path
    ob = k.finish(os.path.basename(path), ao=.66 if big else .55, reach=1.1 if big else .45, cool=3.0)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path + ".glb", export_format="GLB", use_selection=True, export_yup=True, export_apply=True)
    bpy.data.objects.remove(ob)


args = sys.argv[sys.argv.index("--") + 1:]
for style in args[1:] or LOOKS:
    S.reset_scene()
    c, out = LOOKS[style], os.path.join(args[0], style + "_")
    save(island(style, c, 3.3, 4, [((-.75, .25, .5), 1.12, .9, 2.5), ((.75, .75, .5), .82, .7, .6)], True), out + "island")
    save(island(style, c, 5.0, 9, [], False), out + "beach")
    save(shell(c), out + "shell")
    save(jelly(c), out + "jelly")
    save(coconut(c, True), out + "coconut")
    save(coconut(c, False), out + "nut")
    save(halo(c), out + "halo")
    save(buoy(c, True), out + "gap")
    save(buoy(c, False), out + "row")
    save(lane(c, 0), out + "lane0")
    save(lane(c, 1), out + "lane1")
    if style == "lagoon":
        save(reef(c, 3), out + "reef0")
        save(reef(c, 8), out + "reef1")
    if style == "toy":
        save(foam_puffs(3.3, 4), out + "puffs")
