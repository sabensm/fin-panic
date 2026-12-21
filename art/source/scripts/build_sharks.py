"""The five sharks: round, daft and all teeth, cut from one recipe so they share a rig and a face.

Run: blender -b --factory-startup -P art/source/scripts/build_sharks.py [-- great_white tiger ...]
Writes art/export/shark_<type>.glb: a skinned Body (and Stripes on the tiger, which the game flashes) on one skeleton:
root, head (the snout: tips up to bite), jaw, tongue, pupilL/R (roll to look), lidL/R (blink, scowl), browL/R, fin,
finL/finR, spine1, spine2, tail.

Seen from a high camera, so everything that sells the shark is on top or sticks out: teeth on an underbite that pokes
past the snout, big eyes on top of the head, plump pectorals, a tail that sweeps.
z = 0 is the waterline; the nose is near y = +1.9 (where the game's bite reaches), the tail trails behind.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Matrix, Vector  # noqa: E402

import lib_character as L  # noqa: E402
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402

smooth = L.smooth
EYE, PUPIL, TOOTH, GUM, MOUTH, TONGUE = "#FFFFFF", "#18202C", "#FFFFFF", "#F2697F", "#8E2743", "#FF8FA3"

SPECS = {
    # The classic: slate blue, a bitten fin, a freckled nose.
    "great_white": dict(
        back="#5B86B0", flank="#7FA6C9", belly="#FBF7EA", fin="#4A729B", brow="#2C4766", gill="#3E6388", eye_col=EYE,
        body=[(1.84, .30, .24, -.02), (1.58, .56, .46, -.10), (1.14, .74, .66, -.18), (.58, .84, .78, -.50), (-.08, .82, .78, -.58),
              (-.75, .66, .64, -.48), (-1.38, .42, .44, -.30), (-1.92, .23, .29, -.15), (-2.2, .18, .22, -.10)],
        jaw=.10, eye=(.38, 1.14, .66, .35), dorsal=(1.15, 1.22, .62), pec=(1.30, .82), tail=(1.10, .66), teeth=5, gills=3),
    # Long and lean, lagoon teal, very pleased with its hammer.
    "hammerhead": dict(
        back="#2BA6A4", flank="#5CC7BE", belly="#F7FBEA", fin="#1F8A8D", brow="#125B63", gill="#1B7C80", eye_col=EYE,
        body=[(1.45, .34, .28, -.05), (1.15, .48, .42, -.14), (.62, .62, .62, -.42), (-.05, .66, .66, -.48),
              (-.75, .55, .56, -.41), (-1.38, .36, .40, -.26), (-1.92, .20, .27, -.14), (-2.2, .16, .21, -.10)],
        jaw=.0, eye=None, dorsal=(.95, 1.5, .66), pec=(1.15, .66), tail=(1.30, .64), teeth=0, gills=3),
    # Square-nosed, tangerine, striped like a deckchair.
    "tiger": dict(
        back="#FF9A2E", flank="#FFBC5C", belly="#FFF6DC", fin="#F07F17", brow="#5A2E17", gill="#D96A10", eye_col=EYE,
        body=[(1.80, .46, .26, -.02), (1.54, .68, .46, -.10), (1.10, .78, .64, -.18), (.55, .82, .74, -.46), (-.08, .78, .72, -.54),
              (-.75, .62, .60, -.45), (-1.38, .41, .42, -.29), (-1.92, .23, .28, -.15), (-2.2, .18, .22, -.10)],
        jaw=.09, eye=(.42, 1.10, .62, .35), dorsal=(1.1, 1.05, .6), pec=(1.22, .82), tail=(1.28, .62), teeth=6, gills=0),
    # A barrel with fins, one eyebrow and a nose ring.
    "bull": dict(
        back="#A8485A", flank="#C96C76", belly="#FCEBDD", fin="#8C3549", brow="#4B1A2A", gill="#7E2F42", eye_col=EYE,
        body=[(1.64, .56, .32, -.02), (1.40, .82, .56, -.12), (.98, .98, .78, -.20), (.46, 1.08, .90, -.55), (-.12, 1.04, .90, -.62),
              (-.75, .82, .72, -.52), (-1.34, .50, .47, -.32), (-1.82, .27, .30, -.16), (-2.1, .20, .23, -.11)],
        jaw=.12, eye=(.38, 1.02, .78, .33), dorsal=(1.25, .95, .55), pec=(1.12, .95), tail=(1.0, .70), teeth=5, gills=3),
    # The old one: a great white the size of a bus, scarred and barnacled. The game scales it up.
    "megalodon": dict(
        back="#33506E", flank="#4F7390", belly="#E8EADC", fin="#284159", brow="#16232F", gill="#223A50", eye_col="#FFD24A",
        body=[(1.84, .40, .24, -.02), (1.60, .72, .48, -.12), (1.12, .92, .72, -.22), (.55, 1.02, .86, -.56), (-.08, 1.00, .88, -.64),
              (-.75, .82, .72, -.54), (-1.38, .52, .50, -.34), (-1.92, .28, .32, -.17), (-2.2, .21, .25, -.12)],
        jaw=.14, eye=(.48, 1.08, .70, .29), dorsal=(1.25, 1.15, .55), pec=(1.45, 1.05), tail=(1.30, .80), teeth=6, gills=4),
}

VERT = Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # (along, up, side) -> y, z, x


def spine_w(p):
    """Down the back, each vertebra hands over to the next; the snout belongs to the head."""
    head = smooth(.40, .95, p.y)
    s1 = 1 - smooth(-.65, .10, p.y)
    s2 = 1 - smooth(-1.45, -.75, p.y)
    tl = 1 - smooth(-2.2, -1.75, p.y)
    return {"head": head, "root": (1 - head) * (1 - s1), "spine1": s1 * (1 - s2), "spine2": s2 * (1 - tl), "tail": tl}


def eye(k, at, r, s, c, wide=0.0, fat=1.0):
    """A ping-pong ball of an eye with a rolling pupil, an eyelid tucked behind it and a caterpillar of an eyebrow."""
    side, at = ("L" if s > 0 else "R"), Vector(at)
    k.ball(at, r, c["eye_col"], "head", seg=26, rings=16)
    look = Vector((s * wide, .36, .93)).normalized()
    rot = Vector((0, 0, 1)).rotation_difference(look).to_matrix()
    k.ball(at + look * r * .86, (r * .46, r * .46, r * .17), PUPIL, "pupil" + side, seg=22, rings=8, rot=rot)
    shine = (look + Vector((-.22, .10, .10))).normalized()
    k.ball(at + shine * r * 1.005, (r * .15, r * .15, r * .05), "#FFFFFF", "pupil" + side, seg=12, rings=6, rot=Vector((0, 0, 1)).rotation_difference(shine).to_matrix())
    back = Vector((0, -.80, -.60)).normalized()  # tucked down behind: from the high camera the whole eye shows
    k.ball(at, r * 1.07, c["back"], "lid" + side, seg=26, rings=14, rot=Vector((0, 0, 1)).rotation_difference(back).to_matrix(), keep=lambda d: d.z > -.02)
    t = .070 * fat
    k.tube([(at + Vector((-s * r * .90, -r * 1.10, r * .42)), t * .7), (at + Vector((-s * r * .25, -r * 1.22, r * .60)), t * 1.1), (at + Vector((s * r * .50, -r * 1.14, r * .62)), t), (at + Vector((s * r * 1.05, -r * .92, r * .46)), t * .5)],
           c["brow"], "brow" + side, sides=8, levels=1)


def dorsal(root, high, sweep):
    return [(.02, -.30, root * 1.12, .30), (-.02, -.02, root, .27), (-sweep * .22, high * .34, root * .74, .20), (-sweep * .52, high * .66, root * .50, .145), (-sweep * .84, high * .90, root * .29, .09), (-sweep * .98, high * 1.0, root * .13, .045)]


def build(kind):
    S.reset_scene()
    c = SPECS[kind]
    k = L.Sculpt(seed=5)
    body = L.Loft(c["body"], sides=8)
    front = c["body"][0][0]

    def paint(r, j):
        if j in (0, 1, 2):
            return c["back"]
        if j in (3, 7):
            return c["flank"]
        return MOUTH if r < 2 and kind != "hammerhead" else c["belly"]

    skin = k.loft(body, paint, spine_w)

    root, high, sweep = c["dorsal"]
    top = body.at(-.05)[2]
    k.fin(dorsal(root, high, sweep), Matrix.Translation((0, .0, top)) @ VERT, c["fin"], "fin", levels=2)
    k.fin([(0, -.12, .42, .13), (-.03, .05, .36, .11), (-.12, .22, .20, .07), (-.17, .31, .09, .04)], Matrix.Translation((0, -1.36, body.at(-1.36)[2])) @ VERT, c["fin"], "spine2")
    span, chord = c["pec"]
    for s in (-1, 1):
        hw = body.at(.35)[1]
        # (along, up, side) -> outwards along x, swept back, lying flat and drooping a little.
        at = Matrix.Translation((s * hw * .80, .36, .0)) @ Matrix.Rotation(s * .12, 4, "Y") @ Matrix(((0, s, 0, 0), (1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))
        k.fin([(.06, -.18, chord * 1.08, .26), (.02, .08, chord, .23), (-chord * .16, span * .40, chord * .78, .17), (-chord * .44, span * .74, chord * .54, .12), (-chord * .70, span * .95, chord * .30, .08), (-chord * .80, span * 1.02, chord * .14, .05)],
              at, c["fin"], "finL" if s > 0 else "finR", levels=2)
        hw = body.at(-1.2)[1]
        at = Matrix.Translation((s * hw * .7, -1.12, -.04)) @ Matrix(((0, s, 0, 0), (1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))
        k.fin([(0, -.05, .34, .12), (-.05, .14, .28, .10), (-.16, .34, .15, .06), (-.20, .42, .07, .03)], at, c["fin"], "spine2")
    up, low = c["tail"]
    at = Matrix.Translation((0, -2.2, .07)) @ VERT
    k.fin([(.10, -.10, .44, .20), (-.02, .10, .46, .18), (-.22, up * .46, .40, .14), (-.50, up * .80, .27, .10), (-.70, up * 1.0, .12, .05)], at, c["fin"], "tail", levels=2)
    k.fin([(.10, .10, .42, .20), (-.02, -.08, .42, .17), (-.20, -low * .50, .34, .13), (-.42, -low * .84, .20, .08), (-.54, -low * 1.0, .09, .04)], at, c["fin"], "tail", levels=2)

    if kind == "hammerhead":
        hammer(k, c)
    else:
        jaw(k, c)
        ex, ey, ez, er = c["eye"]
        for s in (-1, 1):
            eye(k, (s * ex, ey, ez), er, s, c, wide=-.10, fat=1.5 if kind == "bull" else 1.0)
            # Nostrils and freckles
            k.band(skin, body, front - .16, 90 - s * 30, 90 - s * 44, .10, c["brow"], "head", steps=6)
            for deg, y in ((62, .50), (48, .60), (66, .68)) if kind == "great_white" else ():
                k.band(skin, body, front - y, 90 - s * (90 - deg) - 3.5, 90 - s * (90 - deg) + 3.5, .075, c["gill"], "head", steps=6)
    if kind == "bull":
        k.ring((0, front + .06, .13), .19, .05, "#FFC83D", "head", seg=22, tube=8, rot=Matrix.Rotation(-.45, 3, "X"))
        k.tube([((-.14, .63, .99), .07), ((0, .60, .98), .08), ((.14, .63, .99), .07)], c["brow"], "head", sides=8)  # joins the brows into one
    for g in range(c["gills"]):
        for s in (1, -1):
            k.band(skin, body, .50 - g * .17, 90 - s * 48, 90 - s * 82, .085, c["gill"], spine_w, bend=-.05, steps=8)
    if kind == "megalodon":
        scars(k, skin, body, c)

    skins = [k.finish("Body")]
    if kind == "tiger":
        t = L.Sculpt(seed=9)
        for i, y in enumerate((.42, .08, -.26, -.62, -.96, -1.30, -1.64)):
            wide = .20 if i % 2 == 0 else .16
            reach = 88 if i % 2 == 0 else 62
            if -.6 < y < .5:  # beside the fin: a stripe down each side
                for s in (1, -1):
                    t.band(skin, body, y, 90 - s * 22, 90 - s * (reach + 6), wide, c["brow"], spine_w, bend=.03, steps=12, lift=.016)
            else:
                t.band(skin, body, y, 90 - reach, 90 + reach, wide, c["brow"], spine_w, bend=.12, steps=20, lift=.016)
        for s in (1, -1):
            t.band(skin, body, .86, 90 - s * 58, 90 - s * 88, .13, c["brow"], spine_w, steps=8, lift=.016)
        skins.append(t.finish("Stripes", ao=0))

    pivot = c["eye"][:3] if c["eye"] else (1.04, 1.52, .36)
    r = c["eye"][3] if c["eye"] else .34
    bones = [("root", None, (0, 0, 0)), ("head", "root", (0, .58, .05)), ("jaw", "root", (0, .70, -.14)), ("tongue", "jaw", (0, front - .55, .0)), ("fin", "root", (0, 0, top - .1)),
             ("finL", "root", (.6, .36, 0)), ("finR", "root", (-.6, .36, 0)),
             ("spine1", "root", (0, -.30, 0)), ("spine2", "spine1", (0, -1.1, 0)), ("tail", "spine2", (0, -2.0, .05))]
    for s, side in ((1, "L"), (-1, "R")):
        p = (s * pivot[0], pivot[1], pivot[2])
        bones += [("pupil" + side, "head", p), ("lid" + side, "head", p), ("brow" + side, "head", (p[0], p[1] - r * 1.15, p[2] + r * .55))]
    export_glb("shark_" + kind, [L.skeleton("Rig", bones, skins)] + skins)


def smile(k, outline, count, lip_z, size, back, gap=None):
    """Teeth round the rim of the jaw, along the curve the rounded jaw really follows."""
    path = [p for p in L.spline([(x, y, 0) for x, y in outline], per=12)]
    path = [p for p in path if p.y > back]
    path.sort(key=lambda p: -math.atan2(p.x, p.y - back + .3))  # left to right round the front
    lens = [0.0]
    for a, b in zip(path, path[1:]):
        lens.append(lens[-1] + (b - a).length)
    for i in range(count):
        if i == gap:
            continue
        d = lens[-1] * (i + .5) / count
        j = next(n for n in range(1, len(lens)) if lens[n] >= d)
        p, q = path[j - 1], path[j]
        t = (d - lens[j - 1]) / max(1e-6, lens[j] - lens[j - 1])
        at, along = p.lerp(q, t), (q - p).normalized()
        out = Vector((-along.y, along.x, 0))
        if out.dot(at - Vector((0, back, 0))) < 0:
            out = -out
        big = size * (1.0 if i % 2 == 0 else .74)
        k.peg(at - out * .055 + Vector((0, 0, lip_z)), out * .42 + Vector((0, 0, 1)), big * .56, big * 1.25, TOOTH, "jaw", seg=12, flat=.7)


def jaw(k, c):
    """The underbite: a soft scoop wider and longer than the snout, gums showing, teeth round the rim, a tongue."""
    lip, st = c["jaw"], c["body"]
    front = st[0][0]
    rim = [(st[0][1] * .62, front + .24), (st[1][1] + lip * .9, front - .02), (st[2][1] + lip * 1.5, st[2][0] + .10), (st[3][1] + lip * .9, st[3][0] + .06), (st[3][1] * .6, st[3][0] - .22)]
    outline = [(x, y) for x, y in reversed(rim)] + [(-x, y) for x, y in rim]
    k.plate(outline, [(-.44, .62, c["belly"]), (-.26, .95, c["belly"]), (-.06, 1.04, GUM), (.07, 1.0, GUM), (.06, .86, GUM), (-.02, .74, MOUTH)], MOUTH, "jaw", levels=2)
    back = st[2][0] - .22
    smile(k, outline, c["teeth"] * 2 - 1, .045, .20, back, gap=3 if c["eye_col"] != EYE else None)
    # The tongue: hidden in the mouth until the game lets it loll out over the teeth.
    x = .16
    k.tube([((x * .4, front - .55, .05), (.13, .05)), ((x * .8, front - .15, .12), (.16, .05)), ((x, front + .16, .19), (.165, .05)), ((x * 1.15, front + .36, .10), (.15, .05)), ((x * 1.2, front + .50, -.04), (.10, .04))],
           TONGUE, "tongue", sides=8, levels=2, up=(1, 0, 0))


def hammer(k, c):
    """The hammer: a plump scalloped cushion with an eye bulging at each end and a little overbite grin below."""
    half = [(0, 1.90), (.30, 1.98), (.62, 1.92), (.94, 1.90), (1.22, 1.72), (1.24, 1.42), (.98, 1.24), (.60, 1.22), (.34, 1.02)]
    outline = half + [(-x, y) for x, y in reversed(half) if x > 0]
    k.plate(outline, [(-.02, .80, c["belly"]), (.06, 1.02, c["belly"]), (.18, 1.05, c["back"]), (.32, .92, c["back"]), (.37, .62, c["back"])], c["back"], "head", levels=2)
    k.ball((0, 1.25, .30), (.36, .52, .20), c["back"], "head", seg=18, rings=10)
    for s in (-1, 1):
        eye(k, (s * 1.04, 1.52, .36), .34, s, c, wide=.05)
        k.ball((s * .56, 1.80, .315), (.055, .035, .03), c["brow"], "head", seg=10, rings=6)
    outline = [(.34, 1.20), (.62, 1.55), (.50, 1.98), (.18, 2.13), (-.18, 2.13), (-.50, 1.98), (-.62, 1.55), (-.34, 1.20)]
    k.plate(outline, [(-.28, .60, c["belly"]), (-.16, .98, c["belly"]), (-.05, 1.0, GUM), (.02, .92, GUM), (-.02, .74, MOUTH)], MOUTH, "jaw", levels=2)
    smile(k, outline, 7, .0, .17, 1.72)
    k.tube([((.05, 1.45, .02), (.10, .04)), ((.10, 1.85, .06), (.12, .045)), ((.12, 2.12, .08), (.12, .045)), ((.13, 2.32, .0), (.075, .035))], TONGUE, "tongue", sides=8, levels=1, up=(1, 0, 0))


def scars(k, skin, body, c):
    """Old wounds and hitchhikers."""
    for i, y in enumerate((.16, -.04, -.24)):
        k.band(skin, body, y, 52, 18, .07, c["flank"], spine_w, bend=.0, steps=10)
    for y, deg, r in ((.72, 128, .10), (.55, 146, .08), (.60, 118, .065), (-.62, 48, .10), (-.78, 62, .075), (-.52, 70, .06), (-1.15, 122, .08)):
        _, hw, top, bot = body.at(y)
        a = math.radians(deg)
        mid = Vector((0, y, (top + bot) * .5))
        d = Vector((math.cos(a) * hw, 0, math.sin(a) * (top - bot) * .5)).normalized()
        hit, _n, _i, _d = skin.ray_cast(mid + d * 3, -d)
        w = spine_w(hit)
        k.tube([(hit - d * .03, r), (hit + d * .06, r * .78), (hit + d * .10, r * .55)], "#E6DDC0", lambda _p, w=w: w, sides=8, levels=1)
        k.ball(hit + d * .098, r * .36, c["brow"], lambda _p, w=w: w, seg=8, rings=6)


want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(SPECS)
for name in want:
    build(name)
