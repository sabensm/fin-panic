"""The five sharks. One rig, one kit, five different animals.

Run: blender -b --factory-startup -P art/source/scripts/build_sharks.py [-- great_white tiger ...]
Writes art/export/shark_<type>.glb: a skinned Body (and Stripes on the tiger, which the game flashes) on one skeleton:
root, head (the snout: tips up to bite), jaw, tongue, pupilL/R (roll to look), lidL/R (blink, scowl), browL/R, fin,
finL/finR, spine1, spine2, tail.

  great_white  the star: a pointed torpedo, sickle fins, a grin with too many teeth, a bite out of its fin
  hammerhead   the show-off: a thin body behind a head as wide as a sofa, an eye at each end, the tallest fin in the sea
  tiger        the cool cat: a big square muzzle with fangs over the lip, heavy eyelids, a skinny back and an endless tail
  bull         the bouncer: a barrel on stubby fins, beady eyes under one eyebrow, tusks, a ring in its nose
  megalodon    the grandad: mostly mouth, tiny amber eyes under bushy grey brows, scars, barnacles, a tooth missing

Seen from a high camera, so what sells a shark is on top or sticks out: the head's outline, eyes on top, teeth past the
snout, plump fins. The tail is rolled over a little so that its crescent shows from above.
z = 0 is the waterline; the nose is near y = +1.9 (where the game's bite reaches), the tail trails behind.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import lib_character as L  # noqa: E402  (skeleton)
import lib_sculpt as C  # noqa: E402
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402
from lib_sculpt import Paint, ball, blend, both, carve, grow, limb, slab, smooth, trunk  # noqa: E402

PUPIL, TOOTH, GUM, MOUTH, TONGUE = "#18202C", "#FFFDF4", "#F2697F", "#7A1F38", "#FF8FA3"
SKIN_WET = .58

SPECS = {
    "great_white": dict(
        back="#5B86B0", flank="#7FA6C9", belly="#FBF7EA", fin="#4A729B", brow="#2C4766", mark="#3E6388", eye_col="#FFFFFF",
        body=[(2.02, .13, .13, -.03), (1.84, .28, .27, -.06), (1.48, .50, .48, -.12), (1.02, .71, .67, -.20), (.50, .86, .80, -.48), (-.10, .84, .82, -.58),
              (-.78, .65, .66, -.48), (-1.40, .40, .44, -.30), (-1.95, .205, .27, -.13), (-2.40, .14, .20, -.06)], round=2.0, nose=.16,
        jaw=[(.20, .74, -.50), (.70, .86, -.52), (1.10, .83, -.46), (1.50, .66, -.38), (1.86, .43, -.28), (2.20, .24, -.18)], jaw_cap=.30, lip=.05,
        dorsal=[(.60, -.30), (.34, .22), (-.02, .78), (-.36, 1.14), (-.52, 1.17), (-.55, .98), (-.47, .48), (-.52, .10), (-.60, -.30)], dorsal_at=-.05, dorsal_fat=.155,
        pec=[(-.30, .46), (.30, .38), (.80, .10), (1.18, -.34), (1.36, -.72), (1.28, -.86), (1.08, -.78), (.68, -.44), (.30, -.32), (-.30, -.42)], pec_at=(.62, .26, -.06), pec_fat=.125,
        tail=[(.50, .15), (.05, .20), (-.30, .56), (-.62, .98), (-.86, 1.16), (-.96, 1.08), (-.80, .62), (-.62, .22), (-.60, -.06), (-.72, -.44), (-.84, -.78), (-.72, -.90), (-.50, -.74), (-.22, -.42), (.05, -.15), (.50, -.13)], roll=.62,
        eye=(.315, 1.13, .655, .315), look=(-.02, .42, .90)),
    "hammerhead": dict(
        back="#2BA6A4", flank="#5CC7BE", belly="#F7FBEA", fin="#1F8A8D", brow="#125B63", mark="#1B7C80", eye_col="#FFFFFF",
        body=[(1.80, .24, .26, -.02), (1.45, .34, .34, -.06), (1.05, .43, .46, -.16), (.55, .54, .60, -.40), (-.05, .56, .64, -.46),
              (-.78, .46, .54, -.40), (-1.40, .30, .38, -.26), (-1.95, .165, .25, -.12), (-2.45, .12, .20, -.06)], round=2.0, nose=.3,
        jaw=[(.60, .36, -.42), (1.00, .44, -.42), (1.40, .46, -.38), (1.80, .42, -.32), (2.18, .32, -.24)], jaw_cap=.34, lip=-.02,
        dorsal=[(.46, -.30), (.30, .20), (.10, .75), (-.16, 1.22), (-.48, 1.55), (-.66, 1.62), (-.66, 1.46), (-.46, 1.05), (-.36, .60), (-.38, .10), (-.46, -.30)], dorsal_at=.02, dorsal_fat=.14,
        pec=[(-.25, .36), (.24, .30), (.64, .08), (.94, -.26), (1.06, -.54), (.96, -.64), (.80, -.56), (.52, -.32), (.24, -.24), (-.25, -.32)], pec_at=(.42, .10, -.06), pec_fat=.115,
        tail=[(.50, .13), (.05, .18), (-.36, .62), (-.80, 1.12), (-1.14, 1.36), (-1.24, 1.26), (-1.00, .82), (-.70, .34), (-.58, .02), (-.62, -.28), (-.66, -.52), (-.52, -.58), (-.30, -.42), (.05, -.13), (.50, -.12)], roll=.62,
        eye=(1.24, 1.60, .27, .325), look=(.10, .34, .94)),
    "tiger": dict(
        back="#FF9A2E", flank="#FFBC5C", belly="#FFF6DC", fin="#F07F17", brow="#5A2E17", mark="#C95F0C", eye_col="#FFFFFF",
        body=[(1.92, .50, .30, -.04), (1.62, .68, .46, -.10), (1.20, .80, .62, -.18), (.70, .82, .70, -.40), (.10, .72, .70, -.52),
              (-.55, .53, .60, -.44), (-1.15, .36, .46, -.31), (-1.75, .215, .30, -.16), (-2.40, .13, .20, -.06)], round=2.7, nose=.34,
        jaw=[(.30, .70, -.46), (.80, .84, -.50), (1.25, .85, -.44), (1.62, .74, -.36), (2.00, .56, -.26)], jaw_cap=.36, lip=.0,
        dorsal=[(.52, -.30), (.36, .18), (.08, .62), (-.22, .92), (-.42, .98), (-.50, .84), (-.44, .44), (-.50, .08), (-.56, -.30)], dorsal_at=-.08, dorsal_fat=.15,
        pec=[(-.30, .42), (.28, .36), (.72, .16), (1.04, -.16), (1.18, -.46), (1.08, -.60), (.88, -.56), (.56, -.36), (.26, -.28), (-.30, -.38)], pec_at=(.56, .26, -.06), pec_fat=.13,
        tail=[(.55, .13), (.05, .20), (-.40, .60), (-.95, 1.10), (-1.45, 1.42), (-1.66, 1.44), (-1.62, 1.28), (-1.20, .84), (-.80, .34), (-.60, .02), (-.62, -.26), (-.66, -.46), (-.52, -.52), (-.30, -.38), (.05, -.13), (.55, -.12)], roll=.70,
        eye=(.43, 1.10, .60, .325), look=(-.02, .40, .91)),
    "bull": dict(
        back="#A8485A", flank="#C96C76", belly="#FCEBDD", fin="#8C3549", brow="#4B1A2A", mark="#7E2F42", eye_col="#FFFFFF",
        body=[(1.66, .54, .34, -.04), (1.40, .80, .58, -.12), (.98, 1.00, .82, -.22), (.46, 1.13, .98, -.56), (-.12, 1.12, 1.00, -.66),
              (-.72, .90, .82, -.56), (-1.26, .52, .54, -.36), (-1.72, .27, .32, -.17), (-2.10, .19, .24, -.09)], round=2.2, nose=.34,
        jaw=[(.15, .98, -.58), (.60, 1.14, -.60), (1.00, 1.12, -.54), (1.40, .98, -.44), (1.86, .70, -.32)], jaw_cap=.46, lip=.08,
        dorsal=[(.62, -.30), (.42, .16), (.12, .56), (-.16, .78), (-.38, .80), (-.44, .64), (-.44, .34), (-.52, .06), (-.62, -.30)], dorsal_at=-.18, dorsal_fat=.20,
        pec=[(-.35, .44), (.22, .42), (.58, .26), (.82, -.02), (.90, -.32), (.78, -.48), (.56, -.46), (.24, -.36), (-.35, -.42)], pec_at=(.86, .10, -.10), pec_fat=.165,
        tail=[(.45, .17), (.05, .24), (-.26, .50), (-.52, .78), (-.74, .88), (-.84, .78), (-.72, .46), (-.56, .14), (-.54, -.08), (-.62, -.36), (-.66, -.58), (-.52, -.66), (-.32, -.52), (.05, -.20), (.45, -.17)], roll=.62,
        eye=(.235, 1.06, .815, .235), look=(-.04, .46, .88)),
    "megalodon": dict(
        back="#33506E", flank="#4F7390", belly="#E8EADC", fin="#284159", brow="#C9D2DA", mark="#223A50", eye_col="#FFD24A",
        body=[(1.80, .62, .30, -.06), (1.52, .92, .52, -.14), (1.10, 1.16, .74, -.24), (.55, 1.22, .90, -.58), (-.05, 1.10, .92, -.68),
              (-.72, .84, .76, -.58), (-1.36, .52, .52, -.36), (-1.92, .28, .32, -.17), (-2.35, .20, .25, -.09)], round=2.35, nose=.40,
        jaw=[(.05, 1.02, -.62), (.55, 1.28, -.68), (1.00, 1.34, -.62), (1.45, 1.20, -.52), (2.05, .80, -.38)], jaw_cap=.58, lip=.10,
        dorsal=[(.66, -.30), (.40, .20), (.06, .72), (-.28, 1.06), (-.50, 1.10), (-.58, .90), (-.50, .44), (-.58, .08), (-.68, -.30)], dorsal_at=-.22, dorsal_fat=.19,
        pec=[(-.35, .52), (.28, .46), (.80, .20), (1.16, -.22), (1.32, -.64), (1.18, -.80), (.92, -.70), (.58, -.44), (.24, -.36), (-.35, -.48)], pec_at=(.88, .10, -.10), pec_fat=.165,
        tail=[(.50, .19), (.05, .26), (-.32, .64), (-.66, 1.02), (-.94, 1.18), (-1.06, 1.06), (-.88, .62), (-.66, .22), (-.64, -.08), (-.76, -.48), (-.86, -.78), (-.72, -.90), (-.48, -.74), (-.20, -.44), (.05, -.20), (.50, -.18)], roll=.62,
        eye=(.50, 1.05, .815, .235), look=(-.02, .46, .88)),
}


def side(f, s):
    return f if s > 0 else (lambda p: f(p * np.array([-1, 1, 1])))


def eye(k, c, s, kind):
    """A ping-pong ball with a rolling pupil; its lid is tucked away behind it, the brow sits on top."""
    sd = "L" if s > 0 else "R"
    x, y, z, r = c["eye"]
    at = np.array([s * x, y, z])
    k.dot(at, r, c["eye_col"], "head", seg=22, rings=14, wet=C.GLASS)
    lx, ly, lz = c["look"]
    look = np.array(Vector((s * lx, ly, lz)).normalized())
    rot = C.look_at(look, (0, -1, 0))
    big = {"bull": .50, "megalodon": .44, "tiger": .50}.get(kind, .52)
    k.dot(at + look * r * .86, (r * big, r * big, r * .19), PUPIL, "pupil" + sd, seg=20, rings=7, rot=rot, wet=.3)
    for d, q in (((-.24, .14, .10), .165), ((.20, -.16, .06), .075)):
        g = np.array((Vector(look) + Vector(d)).normalized())
        k.dot(at + g * r * 1.015, (r * q, r * q, r * .06), "#FFFFFF", "pupil" + sd, seg=10, rings=4, rot=C.look_at(g), wet=0)
    back = Vector((0, -.80, -.60)).normalized()
    k.dot(at, r * 1.075, c["back"], "lid" + sd, seg=20, rings=14, rot=C.look_at(back), keep=lambda d: d[:, 2] > -.02, ghost=True, wet=SKIN_WET)

    def b(px, py, pz, t):  # a point of the brow, in eye radii
        return (at + np.array([s * px, py, pz]) * r, t)
    if kind == "great_white":
        pts = [b(-.80, -1.02, .62, .040), b(-.20, -1.12, .86, .066), b(.45, -1.06, .86, .062), b(.95, -.84, .62, .030)]
    elif kind == "hammerhead":  # thin, plucked, very pleased with itself
        pts = [b(-.80, -.98, .60, .026), b(-.25, -1.18, .92, .042), b(.40, -1.12, .96, .038), b(1.02, -.72, .66, .016)]
    elif kind == "tiger":
        pts = [b(-.95, -.96, .56, .050), b(-.25, -1.10, .80, .074), b(.45, -1.06, .80, .066), b(1.05, -.86, .56, .034)]
    elif kind == "bull":  # two halves of one eyebrow
        pts = [b(-.98, -1.00, .72, .100), b(-.30, -1.08, .92, .112), b(.60, -1.02, .86, .100), b(1.40, -.86, .46, .048)]
    else:
        pts = [b(-1.10, -.80, .62, .085), b(-.30, -1.00, 1.0, .140), b(.60, -.98, 1.02, .140), b(1.55, -.80, .60, .070)]
        for q in (-.55, .15, .85):  # bushy: three fat tufts swept outwards
            k.pipe([b(q - .1, -.90, 1.0, .085), b(q + .22, -1.32, 1.28, .070), b(q + .62, -1.66, 1.22, .034)], c["brow"], "brow" + sd, sides=8, n=5, wet=.15)
    k.pipe(pts, c["brow"], "brow" + sd, sides=8, n=9, wet=.2)


def rim_point(f, cy, ang, z):
    """Where a ray from (0, cy) at `ang` degrees from straight ahead leaves the field, at height z. Returns point, outward."""
    a = math.radians(ang)
    d = np.array([math.sin(a), math.cos(a), 0])
    lo, hi = 0.0, 3.0
    for _ in range(28):
        m = (lo + hi) / 2
        if f((np.array([0, cy, z]) + d * m)[None])[0] < 0:
            lo = m
        else:
            hi = m
    p = np.array([0, cy, z]) + d * lo
    n = C.gradient(f, p[None])[0] * np.array([1, 1, 0])
    return p, n / max(np.linalg.norm(n), 1e-6)


def tooth(k, at, out, up, w, h, bone, lean=.35):
    """A plump triangle with a round tip, wide along the gum and flat across it."""
    d = Vector(tuple(np.array([0, 0, up]) + out * lean)).normalized()
    R = np.array(C.look_at(d, tuple(out)))  # local x lies along the gum
    k.turned([(w * .92, -h * .22), (w, 0), (w * .84, h * .30), (w * .56, h * .62), (w * .27, h * .88), (.001, h * .985)], TOOTH, bone, seg=8, at=at, rot=R, wet=.95, squash=(1, .62))


def build(kind):
    S.reset_scene()
    c = SPECS[kind]
    k = C.Clay()
    st = c["body"]
    core = trunk(st, "y", c["round"], caps=(.12, c["nose"]))
    front = st[-1][0] if st[-1][0] > st[0][0] else st[0][0]
    ex, ey, ez, er = c["eye"]

    # -- the body: every fin grows out of it
    head = core
    if kind == "hammerhead":
        half = [(0, 1.98), (.26, 2.03), (.52, 1.97), (.80, 1.99), (1.10, 1.95), (1.36, 1.78), (1.42, 1.54), (1.28, 1.34), (.95, 1.30), (.62, 1.20), (.36, .98)]
        wing = slab(half + [(-x, y) for x, y in reversed(half) if x > 0], Matrix.Translation((0, 0, .15)), .205, .26, taper=lambda u, v: 1.0 - .16 * smooth(.3, 1.2, np.abs(u)), bend=lambda u, v: .05 * np.cos(u * 2.2))
        head = blend(core, wing, k=.26)
    if kind == "tiger":  # a muzzle: two soft cheeks under the nose
        head = blend(core, C.mirror(ball((.34, 1.74, .10), (.36, .32, .23))), k=.14)
    if kind == "bull":  # the hump, and nostrils you could park in
        head = blend(core, ball((0, -.05, .86), (.62, .80, .34)), C.mirror(ball((.22, 1.60, .30), (.20, .20, .14))), k=.16)
    if kind == "megalodon":
        head = blend(core, C.mirror(ball((.52, .92, .70), (.38, .34, .24))), k=.18)  # heavy brow bones
    socket = C.mirror(ball((ex, ey - er * .20, ez - er * .22), er * (1.06 if kind != "megalodon" else .98)))
    dy = c["dorsal_at"]
    top = core.at(dy)[1]
    tall = max(v for _, v in c["dorsal"])
    fin = slab(c["dorsal"], C.frame((0, dy, top), (0, 1, 0), (0, 0, 1)), c["dorsal_fat"], c["dorsal_fat"] * 2.0, taper=lambda u, v: 1 - .52 * np.clip(v / tall, 0, 1))
    if kind == "great_white":
        fin = carve(fin, ball((0, dy - .52, top + .66), (.4, .15, .13)), k=.03)
    if kind == "megalodon":
        fin = carve(carve(fin, ball((0, dy - .58, top + .74), (.4, .17, .13)), k=.03), ball((0, dy + .02, top + .92), (.4, .12, .12)), k=.03)
    px, py, pz = c["pec"][-1][0], 0, 0
    ax, ay, az = c["pec_at"]
    span = max(u for u, _ in c["pec"])
    pec = slab(c["pec"], C.frame((ax, ay, az), (1, 0, 0), (0, 1, 0)), c["pec_fat"], c["pec_fat"] * 2.0, taper=lambda u, v: 1 - .45 * np.clip(u / span, 0, 1), bend=lambda u, v: -.11 * np.clip(u / span, 0, 1) ** 2)
    small = np.array([(-.12, .20), (.16, .16), (.36, -.04), (.46, -.26), (.36, -.32), (.16, -.20), (-.12, -.20)]) * (1.0 if kind != "bull" else .92)
    hw = core.at(-1.12)[0]
    pelvic = slab(small, C.frame((hw * .72, -1.10, -.08), (1, 0, 0), (0, 1, 0)), .085, .15)
    second = slab([(.20, -.12), (.08, .10), (-.12, .30), (-.24, .32), (-.22, .14), (-.26, -.12)], C.frame((0, -1.42, core.at(-1.42)[1]), (0, 1, 0), (0, 0, 1)), .080, .13)
    ty = st[-1][0] if st[-1][0] < st[0][0] else st[0][0]
    ty = min(s[0] for s in st) + .20
    tail = slab(c["tail"], C.frame((0, ty, .07), (0, 1, 0), (math.sin(c["roll"]), 0, math.cos(c["roll"]))), .135 if kind != "bull" else .16, .25, taper=lambda u, v: 1 - .45 * np.clip(np.abs(v) / 1.2, 0, 1))
    whole = blend(blend(head, socket, k=.10), C.mirror(pec), C.mirror(pelvic), second, k=.17)
    whole = blend(blend(whole, tail, k=.20), fin, k=.16)

    def weigh(p):
        x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        hd = smooth(.40, .95, y)
        f = (1 - hd) * smooth(.02, .26, z - np.interp(y, [s[0] for s in sorted(st)], [s[2] for s in sorted(st)]) - (.10 if kind == "bull" else 0)) * smooth(-1.15, -.95, y)
        w_at = np.interp(y, [s[0] for s in sorted(st)], [s[1] for s in sorted(st)])
        pc = (1 - hd) * smooth(-.02, .34, x - w_at) * smooth(-1.0, -.72, y) * (1 - f)
        rest = (1 - hd) * (1 - f) * (1 - pc)
        s1, s2, tl = 1 - smooth(-.65, .10, y), 1 - smooth(-1.45, -.75, y), 1 - smooth(ty - .05, ty + .42, y)
        return {"head": hd, "fin": f, "finL": pc * (p[:, 0] > 0), "finR": pc * (p[:, 0] < 0), "root": rest * (1 - s1), "spine1": rest * s1 * (1 - s2), "spine2": rest * s2 * (1 - tl), "tail": rest * tl}

    lip = c["lip"]
    under = lambda p: p[:, 2] - (-.10 + .35 * smooth(.2, 1.3, p[:, 1]) * (0 if kind == "hammerhead" else 1) + .035 * np.sin(p[:, 1] * 5.2) * (1 - smooth(.6, 1.0, p[:, 1])) + .14 * (1 - smooth(-2.1, -.9, p[:, 1])))
    belly = lambda p: np.maximum(under(p), -np.minimum(pec(np.abs(p) * [1, 0, 0] + p * [0, 1, 1]) - .10, tail(p) - .06))  # the fins stay dark
    roof = lambda p: np.maximum(np.maximum(p[:, 2] - (max(lip, 0) + .035 if kind != "hammerhead" else -.05), .66 - p[:, 1]), .05 - C.mirror(pec)(p))
    tips = blend(fin, C.mirror(pec), tail, second, C.mirror(pelvic), k=.05)
    layers = [Paint(c["flank"], lambda p: p[:, 2] - (.30 + .10 * smooth(.3, 1.4, p[:, 1])), .55, .75),
              Paint(c["fin"], lambda p: tips(p) + .02 - .30 * smooth(0, .3, core(p)), .16, 1.0),
              Paint(c["belly"], belly, 0.0)]
    if kind == "hammerhead":
        layers[2] = Paint(c["belly"], lambda p: np.where(p[:, 1] > 1.0, p[:, 2] - .10, belly(p)), 0.0)
    layers.append(Paint(MOUTH, roof, 0.0))
    if kind != "hammerhead":
        layers.append(Paint(c["mark"], lambda p: np.linalg.norm((p - [0, front - .05, .25]) / [.6, .34, .3], axis=1) - 1, .5, .35))  # a warmer nose
    k.add(whole, .043, c["back"], {"hammerhead": 7600}.get(kind, 7000), layers, weigh, wet=SKIN_WET)

    for g in range({"tiger": 0, "megalodon": 4}.get(kind, 3)):  # gills
        for s in (1, -1):
            y0, long, zc = .47 - g * .16, .17 - .012 * g, {"bull": .46, "megalodon": .42}.get(kind, .36)
            q = np.array([[s * (core.at(y0)[0] + .1), y0, zc]])
            for _ in range(12):  # straight in from the side
                q[:, 0] -= s * np.clip(whole(q), -.1, .1) * .9
            mid_ = [(-.045 * (1 - (2 * t - 1) ** 2), long * (2 * t - 1)) for t in np.linspace(0, 1, 9)]
            fat = [.030 * math.sqrt(max(0, 1 - (2 * t - 1) ** 4)) for t in np.linspace(0, 1, 9)]
            o = [(u - w, v) for (u, v), w in zip(mid_, fat)] + [(u + w, v) for (u, v), w in list(zip(mid_, fat))[-2:0:-1]]
            k.decal(whole, q[0], C.gradient(whole, q)[0], o, c["mark"], weigh, lift=.009, rings=2, up=(0, 0, 1))

    # -- the jaw: a scoop the snout rests in, gums round the rim
    jy = [q[0] for q in c["jaw"]]
    outer = trunk([(y, w, .55, b) for y, w, b in c["jaw"]], "y", 2.3, caps=(.05, c["jaw_cap"]))
    wall = .150 if kind in ("bull", "megalodon") else .135
    inner = trunk([(y - (.14 if y == max(jy) else 0), w - wall, .70, b + .16) for y, w, b in c["jaw"]], "y", 2.3, caps=(.05, c["jaw_cap"] * .92))
    rim_z = lambda y: lip + (.05 * smooth(1.2, 2.0, y) if kind != "hammerhead" else 0 * y)
    scoop = both(outer, lambda p: p[:, 2] - rim_z(p[:, 1]), k=.11)
    bowl = carve(scoop, inner, k=.10)
    gum = lambda p: rim_z(p[:, 1]) - .135 - p[:, 2]
    dark = lambda p: np.maximum(inner(p) - .012, p[:, 2] - rim_z(p[:, 1]) + .055)
    k.add(bowl, .034, c["belly"], 2300, [Paint(GUM, gum, 0.0, wet=.9), Paint(MOUTH, dark, 0.0, wet=.6)], "jaw", wet=SKIN_WET)

    # -- teeth
    mid = {"hammerhead": 1.55}.get(kind, 1.05)
    rows = {"great_white": [(a, .105, .235 if i % 2 == 0 else .165) for i, a in enumerate(range(-88, 89, 16))],
            "hammerhead": [(-52, .062, .11), (-30, .066, .12), (-10.5, .092, .19), (10.5, .092, .19), (30, .066, .12), (52, .062, .11)],
            "tiger": [(a, .078, .13) for a in range(-80, 81, 20)],
            "bull": [(-84, .08, .13), (-64, .085, .14), (-42, .150, .40), (-20, .085, .14), (0, .085, .14), (20, .085, .14), (42, .150, .40), (64, .085, .14), (84, .08, .13)],
            "megalodon": [(-92, .13, .24), (-70, .15, .32), (-48, .16, .36), (-25, .15, .30), (-3, .15, .33), (43, .16, .20), (67, .15, .32), (90, .13, .24)]}[kind]
    for a, w, h in rows:
        p, out = rim_point(outer, mid, a, lip - .10)
        p = p - out * wall * .52
        p[2] = rim_z(p[1:2])[0] - .015
        tooth(k, p, out, 1, w, h, "jaw", lean=.42 if kind != "bull" or h < .3 else .62)
    if kind == "tiger":  # fangs hang over the lip
        for s in (1, -1):
            tooth(k, np.array([s * .43, 1.93, .02]), np.array([s * .30, .95, 0]), -1, .100, .30, "head", lean=.75)

    # -- the tongue: in the mouth until the game lets it loll out over the teeth
    f0 = max(jy)
    x, w = (.10, .115) if kind == "hammerhead" else (.17, .17)
    k.pipe([((x * .4, f0 - .85, lip - .12), w * .8), ((x * .8, f0 - .42, lip + .02), w), ((x, f0 - .04, lip + .13), w * 1.02), ((x * 1.15, f0 + .16, lip + .05), w * .95), ((x * 1.2, f0 + .30, lip - .10), w * .62)],
           TONGUE, "tongue", sides=10, n=12, flat=.34, wet=.95)

    # -- the face
    for s in (1, -1):
        eye(k, c, s, kind)
        spot = {"great_white": (.13, 1.80, .10), "tiger": (.20, 1.86, .34), "bull": (.20, 1.70, .36), "megalodon": (.26, 1.66, .38), "hammerhead": (.70, 1.86, .33)}[kind]
        size = {"bull": 1.5, "megalodon": 1.5, "tiger": 1.25}.get(kind, 1.0)
        o = [(math.cos(q) * .055 * size + .012 * s, math.sin(q) * .036 * size) for q in np.linspace(0, 2 * math.pi, 14, endpoint=False)]
        on = np.array([s * spot[0], spot[1], spot[2] + .25])
        k.decal(whole, C.settle(whole, on[None], 8, .2)[0], (s * .1, .35, .93), o, c["brow"] if kind != "megalodon" else "#16232F", "head", lift=.008)
        if kind == "great_white":  # freckles
            for fx, fy in ((.30, 1.52), (.42, 1.42), (.36, 1.62)):
                q = C.settle(whole, np.array([[s * fx, fy, .7]]), 10, .2)[0]
                k.decal(whole, q, C.gradient(whole, q[None])[0], [(math.cos(t) * .036, math.sin(t) * .036) for t in np.linspace(0, 2 * math.pi, 10, endpoint=False)], c["mark"], "head", lift=.008)
        if kind == "tiger":  # whisker spots
            for fx, fy in ((.44, 1.86), (.58, 1.74), (.56, 1.92)):
                q = C.settle(whole, np.array([[s * fx, fy, .45]]), 10, .2)[0]
                k.decal(whole, q, C.gradient(whole, q[None])[0], [(math.cos(t) * .030, math.sin(t) * .030) for t in np.linspace(0, 2 * math.pi, 9, endpoint=False)], c["brow"], "head", lift=.008)
    if kind == "bull":  # steel, because gold means "take it" out here (CV-4)
        R = np.array(Matrix.Rotation(-.55, 3, "X"))
        ph = np.radians(np.arange(0, 360, 18))
        k.band(np.array([0, 1.83, .20]) + np.stack([np.cos(ph) * .185, np.sin(ph) * .185, 0 * ph], 1) @ R.T, np.stack([np.cos(ph), np.sin(ph), 0 * ph], 1) @ R.T, "#DDE4EC", "head", .052, .052, sides=8, closed=True, wet=.98)
        k.pipe([((-.12, ey - er * 1.02, ez + er * .80), .105), ((0, ey - er * 1.08, ez + er * .74), .098), ((.12, ey - er * 1.02, ez + er * .80), .105)], c["brow"], "head", sides=8, n=4, wet=.2)
    if kind == "megalodon":
        old_age(k, whole, weigh, c)

    def ajar(v, n, w):  # baked with the mouth a little open, so the gums don't go black
        v = v.copy()
        for bone, by in (("head", .10), ("jaw", -.12), ("tongue", -.05)):
            v[:, 2] += w.get(bone, 0) * by
        for sd in "LR":
            for b in ("pupil", "lid", "brow"):
                v[:, 2] += w.get(b + sd, 0) * .10
        return v, n
    skins = [k.finish("Body", shade=.55, pose=ajar)]

    if kind == "tiger":
        t = C.Clay()

        def stripes(p):
            x, y, z = p[:, 0], p[:, 1], p[:, 2]
            best = np.full(len(p), 1.0)
            for i, y0 in enumerate((.58, .24, -.10, -.44, -.78, -1.12, -1.46, -1.80)):
                reach = (.74 if i % 2 == 0 else .52) * (1 - .30 * smooth(-.6, -1.8 * -1, -y0))
                a = np.arctan2(np.abs(x), z + .05)  # 0 on the ridge, pi/2 at the waterline
                wide = .078 * (1 - smooth(.15, reach * 2.0, a) * .96) * (1.0 if i % 2 == 0 else .82)
                d = np.abs(y - y0 + .13 * a + .02 * np.sin(a * 9 + i)) - wide
                if -.5 < y0 < .5:
                    d = np.maximum(d, .30 - a)  # beside the fin
                best = np.minimum(best, np.maximum(d, (a - reach * 1.9) * .3))
            return np.maximum(np.maximum(best, .02 - C.mirror(pec)(p)), .05 - second(p))
        t.shell(grow(whole, .012), stripes, .034, c["brow"], 2600, weight=weigh, wet=SKIN_WET)
        skins.append(t.finish("Stripes", shade=0))

    bones = [("root", None, (0, 0, 0)), ("head", "root", (0, .58, .05)), ("jaw", "root", (0, .70, -.14)), ("tongue", "jaw", (0, f0 - .80, lip - .08)), ("fin", "root", (0, 0, top - .1)),
             ("finL", "root", (ax, ay, 0)), ("finR", "root", (-ax, ay, 0)), ("spine1", "root", (0, -.30, 0)), ("spine2", "spine1", (0, -1.1, 0)), ("tail", "spine2", (0, ty + .2, .05))]
    for s, sd in ((1, "L"), (-1, "R")):
        p = (s * ex, ey, ez)
        bones += [("pupil" + sd, "head", p), ("lid" + sd, "head", p), ("brow" + sd, "head", (p[0], ey - er * 1.05, ez + er * .7))]
    export_glb("shark_" + kind, [L.skeleton("Rig", bones, skins)] + skins)


def old_age(k, whole, weigh, c):
    """Scars that healed pale, and passengers."""
    def on(x, y):
        q = C.settle(whole, np.array([[x, y, 1.3]]), 14, .2)[0]
        return q, C.gradient(whole, q[None])[0]
    for i in range(3):  # three claw marks on one shoulder
        q, n = on(-.80 + .03 * i, .22 - i * .17)
        out = [(u, .036 * math.sin(math.pi * (u + .24) / .48) + .05 * u) for u in np.linspace(-.24, .24, 9)]
        out += [(u, -.030 * math.sin(math.pi * (u + .24) / .48) + .05 * u) for u in np.linspace(.18, -.18, 7)]
        k.decal(whole, q, n, out, c["flank"], weigh, lift=.010)
    for x, y, r in ((.66, .22, .115), (.80, .06, .085), (.58, .02, .070), (.42, -.86, .10), (.30, -1.00, .070), (-.40, -1.02, .085)):
        q, n = on(x, y)
        k.turned([(r * 1.15, -.03), (r * 1.02, r * .25), (r * .78, r * .75), (r * .56, r * .92), (r * .40, r * .80), (.001, r * .55)], ["#E6DDC0"] * 4 + ["#B9A98C"], weigh, seg=9, at=q, rot=C.look_at(n), wet=.2)


if __name__ == "__main__":
    for name in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(SPECS):
        build(name)
