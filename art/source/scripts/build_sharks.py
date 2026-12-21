"""The five sharks, flat-shaded low-poly, all cut from one recipe so they share a rig and an attitude.

Run: blender -b --factory-startup -P art/source/scripts/build_sharks.py [-- great_white tiger ...]
Writes art/export/shark_<type>.glb: a skinned Body (and Stripes on the tiger, which the game flashes) on one skeleton:
root, head (the snout: tips up to bite), jaw, fin, finL/finR, spine1, spine2, tail.

Seen from a high camera, so everything that sells the shark is on top or sticks out: teeth on an underbite that pokes
past the snout, eyes high on the head with heavy brows, wide pectorals, a tail that sweeps.
z = 0 is the waterline; the nose is near y = +1.9 (where the game's bite reaches), the tail trails behind.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Matrix, Vector  # noqa: E402

import lib_lowpoly as L  # noqa: E402
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402

EYE, PUPIL, TOOTH, GUM, MOUTH, GILL = "#FDFBF2", "#16202B", "#FFFDF3", "#D9586B", "#7E2438", "#2B3442"

SPECS = {
    # Torpedo in slate blue: the classic.
    "great_white": dict(
        back="#54708C", flank="#6F8CA6", belly="#F3F1E6", fin="#435C76", brow="#2F4358", iris=None,
        body=[(1.86, .20, .20, -.02), (1.62, .42, .37, -.08), (1.18, .60, .55, -.16), (.62, .74, .68, -.46), (-.05, .76, .70, -.55),
              (-.75, .62, .58, -.46), (-1.4, .39, .40, -.28), (-1.95, .20, .25, -.13), (-2.2, .15, .19, -.09)],
        jaw=.10, eye=(.42, 1.20, .50, .26), dorsal=(1.05, 1.18, .55), pec=(1.35, .80), tail=(1.15, .62), teeth=6, gills=3),
    # Long and lean, sea-teal, all head and fin.
    "hammerhead": dict(
        back="#2F8F9B", flank="#54AEB3", belly="#EEF5EA", fin="#23727F", brow="#1B5560", iris=None,
        body=[(1.45, .30, .24, -.05), (1.15, .42, .36, -.12), (.62, .56, .54, -.38), (-.05, .60, .58, -.45),
              (-.75, .50, .49, -.38), (-1.4, .32, .35, -.24), (-1.95, .17, .23, -.12), (-2.2, .13, .18, -.08)],
        jaw=.0, eye=None, dorsal=(.85, 1.5, .62), pec=(1.15, .62), tail=(1.35, .60), teeth=0, gills=3),
    # Square-nosed, orange, striped.
    "tiger": dict(
        back="#EE8B2C", flank="#F6A94E", belly="#FFF1D2", fin="#CE6B1C", brow="#4A2A1A", iris=None,
        body=[(1.80, .40, .22, -.02), (1.58, .56, .38, -.08), (1.14, .66, .54, -.16), (.6, .72, .64, -.42), (-.05, .70, .64, -.50),
              (-.75, .57, .54, -.43), (-1.4, .37, .38, -.27), (-1.95, .20, .25, -.13), (-2.2, .15, .19, -.09)],
        jaw=.09, eye=(.48, 1.16, .46, .26), dorsal=(1.0, 1.0, .55), pec=(1.25, .78), tail=(1.35, .55), teeth=7, gills=0),
    # A brick with fins, a unibrow and a nose ring.
    "bull": dict(
        back="#8A4650", flank="#A96468", belly="#F0DFCF", fin="#6E333E", brow="#3F1C25", iris=None,
        body=[(1.66, .46, .26, -.02), (1.44, .68, .46, -.10), (1.02, .86, .66, -.18), (.5, .98, .80, -.52), (-.1, .95, .80, -.60),
              (-.75, .74, .64, -.50), (-1.35, .44, .42, -.30), (-1.85, .23, .27, -.14), (-2.1, .17, .20, -.10)],
        jaw=.12, eye=(.46, 1.12, .58, .24), dorsal=(1.15, .92, .5), pec=(1.2, .92), tail=(1.05, .66), teeth=6, gills=3),
    # The old one: a great white the size of a bus, scarred and barnacled. The game scales it up.
    "megalodon": dict(
        back="#2C4256", flank="#43607A", belly="#D9DDD0", fin="#22344A", brow="#18242F", iris="#F2B632",
        body=[(1.84, .32, .20, -.02), (1.62, .60, .40, -.10), (1.16, .82, .62, -.20), (.58, .94, .78, -.54), (-.05, .94, .80, -.62),
              (-.75, .76, .66, -.52), (-1.4, .47, .45, -.32), (-1.95, .24, .28, -.15), (-2.2, .18, .21, -.10)],
        jaw=.15, eye=(.60, 1.14, .54, .21), dorsal=(1.15, 1.1, .5), pec=(1.5, 1.0), tail=(1.35, .75), teeth=8, gills=4),
}

VERT = Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # (u, v, side) -> y = u, z = v, x = side


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def spine_w(p):
    """Down the back, each vertebra hands over to the next; the snout belongs to the head."""
    head = smooth(.45, .95, p.y)
    s1 = 1 - smooth(-.60, .05, p.y)
    s2 = 1 - smooth(-1.4, -.8, p.y)
    tl = 1 - smooth(-2.15, -1.8, p.y)
    return {"head": head, "root": (1 - head) * (1 - s1), "spine1": s1 * (1 - s2), "spine2": s2 * (1 - tl), "tail": tl}


def tooth(k, at, out, size, bone):
    """A fat little pyramid pointing up and out."""
    at, out = Vector(at), Vector((out[0], out[1], 0)).normalized()
    side = Vector((-out.y, out.x, 0)) * size * .52
    tip = at + out * size * .62 + Vector((0, 0, size * .9))
    k.hull([at + side, at - side, at + side * .8 + out * size * .45, at - side * .8 + out * size * .45,
            at + Vector((0, 0, .02)) - out * size * .2, tip], TOOTH, bone)


def eye(k, at, r, s, c, bone="head", out=.22, brow=True):
    """A googly eye standing proud of the head, a pupil that looks up at the camera, a slab of eyebrow behind."""
    at = Vector(at)
    k.blob(at, (r, r, r * 1.05), c["iris"] or EYE, bone, seg=8, rings=6)
    look = Vector((s * -out * .6, .52, .82)).normalized()
    rot = Vector((0, 0, 1)).rotation_difference(look).to_matrix()
    k.blob(at + look * r * .80, (r * .50, r * .50, r * .3), PUPIL, bone, seg=6, rings=4, rot=rot)
    if brow:
        a = Matrix.Rotation(s * .42, 3, "Z") @ Matrix.Rotation(-.35, 3, "X")
        pts = [(x * r * 1.2, y * r * .30, z * r * .34) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        k.hull([at + Vector((-s * r * .10, -r * .82, r * .56)) + a @ Vector(p) for p in pts], c["brow"], bone)


def fin_curve(root, height, sweep, notch=False):
    """Outline of a shark fin in (along, up): leading edge bows back to a blunt tip, trailing edge is hollow."""
    f, b = root * .5, -root * .5
    pts = [(f, -.18), (f * .62, height * .42), (-sweep * .42, height * .84), (-sweep * .95, height), (-sweep * 1.12, height * .92)]
    if notch:
        pts += [(-sweep * .92, height * .66), (-sweep * .62, height * .60), (-sweep * .98, height * .50)]
    pts += [(-sweep * .78, height * .34), (b * 1.18, height * .10), (b, -.18)]
    return pts


def build(kind):
    S.reset_scene()
    c = SPECS[kind]
    k = L.Sculpt(seed=sum(map(ord, kind)))
    body = L.Loft(c["body"], sides=8)
    front = c["body"][0][0]

    def paint(r, j):
        if j == 1:
            return c["back"]
        if j in (0, 2):
            return c["back"]
        if j in (3, 7):
            return c["flank"]
        return MOUTH if r < 2 and kind != "hammerhead" else c["belly"]

    k.loft(body, paint, spine_w)

    # Fins: a tall dorsal, wide swept pectorals just above the water, small ones further back, an upright tail.
    root, high, sweep = c["dorsal"]
    top = body.at(0.0)[2]
    k.blade(fin_curve(root, high, sweep, notch=kind in ("great_white", "megalodon")), .26, Matrix.Translation((0, .0, top - .02)) @ VERT, c["fin"], "fin",
            centre=(-.08, high * .30))
    k.blade(fin_curve(.42, .34, .24), .12, Matrix.Translation((0, -1.38, body.at(-1.38)[2] - .02)) @ VERT, c["fin"], "spine2", centre=(-.03, .08))
    span, chord = c["pec"]
    for s in (-1, 1):
        hw = body.at(.35)[1]
        at = Matrix.Translation((s * hw * .78, .38, -.02)) @ Matrix.Rotation(s * .10, 4, "Y") @ Matrix.Diagonal((s, 1, 1, 1))
        out = [(0, chord * .5), (span * .42, chord * .26), (span * .86, -chord * .34), (span, -chord * .74), (span * .88, -chord * .86),
               (span * .46, -chord * .52), (.12, -chord * .52)]
        k.blade(out, .20, at, c["fin"], "finL" if s > 0 else "finR", centre=(span * .34, -chord * .06))
        hw = body.at(-1.2)[1]
        at = Matrix.Translation((s * hw * .7, -1.15, -.05)) @ Matrix.Diagonal((s, 1, 1, 1))
        k.blade([(0, .17), (.36, -.12), (.40, -.26), (.05, -.2)], .1, at, c["fin"], "spine2")
    up, low = c["tail"]
    k.blade([(.16, .14), (-.22, up * .52), (-.72, up), (-.86, up * .97), (-.62, up * .45), (-.44, .10), (-.56, -low * .55), (-.74, -low), (-.60, -low * 1.0),
             (-.14, -low * .42), (.16, -.12)], .22, Matrix.Translation((0, -2.2, .05)) @ VERT, c["fin"], "tail", centre=(-.16, .10))

    if kind == "hammerhead":
        hammer(k, c)
    else:
        jaw(k, c, front)
        ex, ey, ez, er = c["eye"]
        for s in (-1, 1):
            eye(k, (s * ex, ey, ez), er, s, c)
            if kind != "megalodon":  # nostrils
                k.band(body, front - .22, .35 if s > 0 else 2.35, .65 if s > 0 else 2.65, .09, GILL, "head", steps=2, lift=.012)
    if kind == "bull":
        # One long angry eyebrow, and a ring through the nose.
        k.hull([(x, y, z) for x in (-.16, .16) for y in (.82, .92) for z in (.72, .83)], c["brow"], "head")
        k.ring((0, front + .10, .10), .17, .05, "#F5C33B", "head", seg=8, tube=4, rot=Matrix.Rotation(-.35, 3, "X"))
    for g in range(c["gills"]):
        for u in (.05, 2.35):
            k.band(body, .62 - g * .15, u, u + .6, .075, GILL if kind != "hammerhead" else c["brow"], spine_w, steps=3, lift=.018)
    if kind == "megalodon":
        scars(k, body, c)

    skins = [k.finish("Body")]
    if kind == "tiger":
        t = L.Sculpt(seed=9)
        for i, y in enumerate((.60, .24, -.32, -.62, -.95, -1.28, -1.62)):
            wide = .19 if i % 2 == 0 else .14
            reach = .9 if i % 2 == 0 else .35
            if y == .24 or y == -.32:  # beside the fin: two half stripes
                t.band(body, y, -.1, 1.25, wide, c["brow"], spine_w, steps=5, bend=.10)
                t.band(body, y, 1.75, 3.1, wide, c["brow"], spine_w, steps=5, bend=.10)
            else:
                t.band(body, y, .7 - reach, 2.3 + reach, wide, c["brow"], spine_w, steps=8, bend=.12)
        skins.append(t.finish("Stripes", fix_normals=False))

    bones = [("root", None, (0, 0, 0)), ("head", "root", (0, .62, .05)), ("jaw", "root", (0, .72, -.12)), ("fin", "root", (0, 0, top - .1)),
             ("finL", "root", (.55, .38, 0)), ("finR", "root", (-.55, .38, 0)),
             ("spine1", "root", (0, -.30, 0)), ("spine2", "spine1", (0, -1.1, 0)), ("tail", "spine2", (0, -2.0, .05))]
    rig = L.skeleton("Rig", bones, skins)
    export_glb("shark_" + kind, [rig] + skins)


def jaw(k, c, front):
    """The underbite: a scoop wider and longer than the snout, gums showing, teeth standing round the rim."""
    lip = c["jaw"]
    st = {s[0]: s for s in c["body"]}
    ys = sorted(st, reverse=True)[:4]
    rim = [(st[y][1] + lip + (.04 if i else .0), y + (.16 if i == 0 else .07 if i == 1 else 0.0)) for i, y in enumerate(ys)]
    outline = [(x, y) for x, y in reversed(rim)] + [(-x, y) for x, y in rim]  # back right, round the nose, back left
    n = len(outline)
    topz, botz = .06, -.34
    verts = [Vector((x, y, topz)) for x, y in outline]
    verts += [Vector((x * .82, y - .08, topz - .02)) for x, y in outline]  # gum line
    verts += [Vector((x * .94, y - .03, -.12)) for x, y in outline]
    verts += [Vector((x * .60, y - .20, botz)) for x, y in outline]
    faces, cols = [], []
    for i in range(n - 1):
        for a, b, col in ((0, n, GUM), (0, 2 * n, c["belly"]), (2 * n, 3 * n, c["belly"])):
            faces.append([a + i, a + i + 1, b + i + 1, b + i])
            cols.append(col)
    faces.append([n + i for i in range(n)])
    cols.append(MOUTH)
    faces.append([3 * n + i for i in range(n)])
    cols.append(c["belly"])
    faces.append([0, n, 2 * n - 1, n - 1])
    faces.append([0, n - 1, 3 * n - 1, 2 * n])
    faces.append([2 * n, 3 * n - 1, 4 * n - 1, 3 * n])
    cols += [MOUTH, c["belly"], c["belly"]]
    k.add(verts, faces, lambda i, _m: cols[i], "jaw")
    # Teeth, evenly along the rim. The Megalodon has lost one.
    path = [Vector((x, y)) for x, y in outline if y > .95]
    lens = [(b - a).length for a, b in zip(path, path[1:])]
    total, count = sum(lens), c["teeth"] * 2 - 1
    for i in range(count):
        if c["iris"] and i == 4:
            continue
        d = total * (i + .5) / count
        for a, b, ln in zip(path, path[1:], lens):
            if d <= ln:
                p = a.lerp(b, d / ln)
                nrm = Vector((-(b - a).y, (b - a).x)).normalized()
                if nrm.dot(p - Vector((0, .8))) < 0:
                    nrm = -nrm
                size = .20 if i % 2 == 0 else .15
                tooth(k, (p.x - nrm.x * .09, p.y - nrm.y * .09, topz - .03), nrm, size, "jaw")
                break
            d -= ln


def hammer(k, c):
    """The hammer: a scalloped plank across the front, an eye bulging at each end, a small worried mouth below."""
    half = [(0, 1.86), (.24, 1.92), (.50, 1.86), (.78, 1.84), (1.04, 1.72), (1.17, 1.52), (1.12, 1.33), (.86, 1.30), (.50, 1.24), (.28, 1.12)]
    outline = half + [(-x, y) for x, y in reversed(half) if x > 0]
    k.slab(outline, .30, .0, c["back"], "head", inset=.13, belly=c["belly"])
    k.hull([(x, y, z) for x in (-.2, .2) for y, z in ((1.75, .28), (1.2, .40), (.95, .40), (1.0, .2))], c["back"], "head")
    for s in (-1, 1):
        eye(k, (s * 1.06, 1.57, .27), .27, s, c, out=-.35)
        k.hull([(s * x, y, z) for x, y in ((.62, 1.70), (.80, 1.68), (.72, 1.62)) for z in (.2, .315)], c["brow"], "head")
    # Mouth: teeth peeking out under the front edge.
    pts = [(x, y, z) for x, y in ((-.52, 1.4), (.52, 1.4), (-.44, 1.98), (.44, 1.98), (-.2, 2.05), (.2, 2.05)) for z in (.02, -.16)]
    k.hull(pts, lambda _i, m: GUM if m.z > .01 else c["belly"], "jaw")
    for i in range(6):
        x = -.36 + i * .144
        tooth(k, (x, 1.98 - abs(x) * .12, .0), (x * .3, 1), .17 if i % 2 else .14, "jaw")


def scars(k, body, c):
    """Old wounds and hitchhikers."""
    for y, u in ((.30, .15), (.08, .1), (-.14, .2)):
        k.band(body, y, u, u + .85, .06, c["flank"], spine_w, steps=3, bend=-.08)
    rng = k.rng
    for y, u, r in ((.9, 2.5, .09), (.74, 2.75, .07), (.8, 2.3, .06), (-.5, .5, .09), (-.62, .75, .06), (-.42, .8, .06), (-1.05, 2.4, .07)):
        p = body.around(y, u, .0)
        k.tube(p, body.around(y, u, .12), r, r * .5, "#CFC8B0", lambda q, w=spine_w(p): w, seg=6)
        k.tube(body.around(y, u, .11), body.around(y, u, .125), r * .4, r * .4, GILL, lambda q, w=spine_w(p): w, seg=5)


want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(SPECS)
for name in want:
    build(name)
