"""The five sharks. One rig, one kit, five different animals.

Run: blender -b --factory-startup -P art/source/scripts/build_sharks.py [-- great_white tiger ...]
Writes art/export/shark_<type>.glb: a skinned Body (and Stripes on the tiger, which the game flashes) on one skeleton:
root, head (the snout: thrown back to bite), jaw, tongue, pupilL/R (roll to look), lidL/R (blink, scowl), fin,
finL/finR, spine1, spine2, tail.

They are proper sharks, drawn for a high camera (Mike, 2026-12-22): natural proportions, small eyes on the sides of the head, nothing
bent round so that a face shows. From above a shark is its outline and its back, so that is where each one differs:

  great_white  a pointed torpedo, widest behind the gills, sickle fins, a bite out of its dorsal
  hammerhead   a slim body behind a scalloped wing with an eye at each tip, the tallest dorsal in the sea
  tiger        a blunt square snout, bars down the back, an endless top tail lobe
  bull         short, broad and heavy, a blunt nose, wide triangular fins
  megalodon    the giant: vast shoulders, a torn dorsal, claw scars, barnacles, a tooth missing

A dark back ends in a soft wavy edge over paler flanks, which draws a light outline from above; most have dark fin tips. The humour is in
the mouth, drawn like a cartoon shark's: the snout juts past it, the grin climbs the cheeks, the big teeth hang from the upper lip, and
the chin is tucked in behind, never an underbite. The tail is rolled over a little so that its crescent shows.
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

# body: (y, half width, top, bottom) from nose to tail. pec, dorsal, tail: outlines. eye: (y, height, radius), always on the side of the head.
# mouth: the lip's height in front and at the corner, how far back it runs, upper teeth (how many, how long), lower teeth.
SPECS = {
    "great_white": dict(
        back="#5B86B0", flank="#7FA6C9", belly="#FBF7EA", fin="#4A729B", mark="#3E6388", eye_col="#FFFFFF",
        body=[(2.08, .07, .09, -.01), (1.88, .20, .20, -.05), (1.50, .37, .35, -.10), (1.05, .53, .49, -.18), (.50, .65, .60, -.42), (-.08, .65, .62, -.50),
              (-.78, .50, .52, -.42), (-1.40, .32, .38, -.28), (-1.95, .17, .26, -.13), (-2.45, .11, .18, -.06)], round=2.15, nose=.12,
        chin=[(.2, -.45), (.7, -.43), (1.1, -.36), (1.6, -.25)], mouth=dict(front=-.085, corner=.10, back=.70, n=13, h=.19, low=8),
        dorsal=[(.56, -.30), (.34, .16), (.02, .66), (-.30, 1.02), (-.52, 1.12), (-.56, 1.00), (-.44, .52), (-.46, .12), (-.60, -.30)], dorsal_at=-.05, dorsal_fat=.12,
        pec=[(-.30, .44), (.22, .40), (.70, .16), (1.12, -.26), (1.44, -.80), (1.46, -.98), (1.34, -.96), (.98, -.56), (.58, -.28), (.25, -.24), (-.30, -.34)], pec_at=(.46, .22, -.06), pec_fat=.10,
        tail=[(.50, .13), (.05, .18), (-.26, .52), (-.58, .96), (-.88, 1.22), (-1.02, 1.20), (-.84, .72), (-.60, .26), (-.55, -.04), (-.70, -.46), (-.88, -.86), (-.78, -.94), (-.50, -.72), (-.20, -.38), (.05, -.15), (.50, -.11)], roll=.50,
        eye=(1.34, .13, .115)),
    "hammerhead": dict(
        back="#2BA6A4", flank="#5CC7BE", belly="#F7FBEA", fin="#1F8A8D", mark="#1B7C80", eye_col="#FFFFFF",
        body=[(1.72, .24, .19, -.04), (1.35, .30, .28, -.08), (.95, .38, .40, -.16), (.50, .47, .52, -.36), (-.05, .48, .55, -.41),
              (-.78, .39, .47, -.35), (-1.40, .26, .35, -.24), (-1.95, .145, .24, -.12), (-2.50, .10, .17, -.06)], round=2.05, nose=.3,
        chin=[(.2, -.40), (.7, -.38), (1.1, -.33), (1.5, -.26)], mouth=dict(front=-.085, corner=.06, back=.70, n=8, h=.13, low=6),
        dorsal=[(.46, -.30), (.30, .20), (.10, .75), (-.16, 1.22), (-.48, 1.56), (-.68, 1.66), (-.68, 1.50), (-.46, 1.05), (-.36, .60), (-.38, .10), (-.46, -.30)], dorsal_at=.02, dorsal_fat=.12,
        pec=[(-.25, .36), (.22, .30), (.60, .08), (.92, -.28), (1.10, -.64), (1.08, -.76), (.96, -.72), (.66, -.40), (.42, -.24), (.22, -.22), (-.25, -.30)], pec_at=(.33, .10, -.06), pec_fat=.095,
        tail=[(.50, .12), (.05, .16), (-.36, .60), (-.82, 1.12), (-1.20, 1.42), (-1.34, 1.38), (-1.04, .84), (-.70, .32), (-.56, .02), (-.62, -.28), (-.68, -.54), (-.56, -.60), (-.30, -.40), (.05, -.13), (.50, -.11)], roll=.50,
        eye=(1.63, .15, .165)),
    "tiger": dict(
        back="#FF9A2E", flank="#FFBC5C", belly="#FFF6DC", fin="#F07F17", mark="#C95F0C", stripe="#5A2E17", eye_col="#FFFFFF",
        body=[(1.98, .36, .20, -.04), (1.76, .47, .33, -.08), (1.32, .57, .47, -.15), (.80, .63, .57, -.34), (.16, .61, .59, -.45),
              (-.52, .46, .50, -.38), (-1.15, .30, .39, -.28), (-1.75, .175, .27, -.15), (-2.45, .11, .18, -.06)], round=2.45, nose=.30,
        chin=[(.2, -.46), (.7, -.44), (1.1, -.37), (1.6, -.27)], mouth=dict(front=-.085, corner=.10, back=.68, n=12, h=.15, low=8),
        dorsal=[(.52, -.30), (.36, .16), (.08, .58), (-.22, .88), (-.44, .96), (-.50, .84), (-.42, .44), (-.46, .08), (-.56, -.30)], dorsal_at=-.08, dorsal_fat=.12,
        pec=[(-.30, .40), (.22, .36), (.68, .14), (1.04, -.22), (1.28, -.62), (1.28, -.78), (1.14, -.76), (.80, -.46), (.50, -.28), (.24, -.24), (-.30, -.34)], pec_at=(.43, .22, -.06), pec_fat=.105,
        tail=[(.55, .12), (.05, .18), (-.40, .58), (-.95, 1.08), (-1.48, 1.44), (-1.74, 1.50), (-1.66, 1.32), (-1.20, .82), (-.78, .32), (-.58, .02), (-.62, -.26), (-.68, -.50), (-.56, -.56), (-.30, -.38), (.05, -.13), (.55, -.11)], roll=.56,
        eye=(1.44, .14, .120)),
    "bull": dict(
        back="#A8485A", flank="#C96C76", belly="#FCEBDD", fin="#8C3549", mark="#7E2F42", eye_col="#FFFFFF",
        body=[(1.86, .34, .22, -.04), (1.62, .52, .40, -.09), (1.18, .70, .60, -.18), (.60, .85, .76, -.44), (-.04, .86, .79, -.56),
              (-.70, .67, .65, -.48), (-1.26, .41, .46, -.33), (-1.74, .22, .29, -.16), (-2.18, .145, .21, -.08)], round=2.2, nose=.34,
        chin=[(.1, -.57), (.6, -.54), (1.0, -.46), (1.6, -.32)], mouth=dict(front=-.09, corner=.12, back=.68, n=11, h=.19, low=8),
        dorsal=[(.66, -.30), (.44, .18), (.12, .64), (-.18, .92), (-.38, .98), (-.45, .84), (-.42, .42), (-.50, .08), (-.64, -.30)], dorsal_at=-.12, dorsal_fat=.15,
        pec=[(-.35, .50), (.20, .46), (.64, .22), (.98, -.14), (1.18, -.54), (1.16, -.70), (1.02, -.68), (.68, -.42), (.24, -.32), (-.35, -.40)], pec_at=(.63, .20, -.08), pec_fat=.13,
        tail=[(.45, .15), (.05, .21), (-.28, .52), (-.60, .88), (-.88, 1.06), (-1.00, 1.00), (-.80, .58), (-.58, .20), (-.54, -.06), (-.64, -.38), (-.72, -.64), (-.60, -.70), (-.36, -.54), (.05, -.18), (.45, -.14)], roll=.50,
        eye=(1.42, .17, .095)),
    "megalodon": dict(
        back="#33506E", flank="#4F7390", belly="#E8EADC", fin="#284159", mark="#223A50", eye_col="#FFD24A",
        body=[(1.96, .38, .25, -.04), (1.70, .62, .43, -.10), (1.24, .86, .64, -.20), (.62, 1.02, .82, -.50), (-.04, 1.00, .84, -.60),
              (-.75, .76, .70, -.51), (-1.40, .47, .50, -.34), (-1.95, .26, .32, -.17), (-2.42, .17, .23, -.08)], round=2.25, nose=.40,
        chin=[(.1, -.60), (.6, -.60), (1.0, -.52), (1.7, -.36)], mouth=dict(front=-.10, corner=.14, back=.60, n=13, h=.27, low=10),
        dorsal=[(.72, -.30), (.44, .22), (.06, .76), (-.30, 1.10), (-.54, 1.18), (-.62, 1.00), (-.50, .50), (-.56, .10), (-.70, -.30)], dorsal_at=-.16, dorsal_fat=.16,
        pec=[(-.35, .56), (.24, .52), (.80, .24), (1.24, -.22), (1.54, -.76), (1.54, -.94), (1.38, -.92), (.96, -.58), (.54, -.36), (.24, -.34), (-.35, -.46)], pec_at=(.75, .18, -.08), pec_fat=.14,
        tail=[(.50, .17), (.05, .24), (-.32, .64), (-.70, 1.08), (-1.02, 1.30), (-1.18, 1.26), (-.94, .74), (-.68, .26), (-.62, -.06), (-.78, -.52), (-.96, -.90), (-.84, -.98), (-.52, -.78), (-.20, -.44), (.05, -.20), (.50, -.16)], roll=.50,
        eye=(1.46, .19, .115)),
}


def side(f, s):
    return f if s > 0 else (lambda p: f(p * np.array([-1, 1, 1])))


def eye(k, c, s, at, out):
    """A small eye where a shark has one, on the side of the head, half sunk in, under a heavy lid that gives it its mood.
    out: straight out of the head there. The lid rests tucked into the head and rolls down over the eye (SharkView)."""
    sd = "L" if s > 0 else "R"
    r = c["eye"][2]
    k.dot(at, r, c["eye_col"], "head", seg=16, rings=10, wet=C.GLASS)
    look = np.array((Vector(tuple(out)) + Vector((0, .55, .28))).normalized())
    k.dot(at + look * r * .84, (r * .58, r * .58, r * .24), PUPIL, "pupil" + sd, seg=16, rings=6, rot=C.look_at(look, (0, 0, 1)), wet=.3)
    g = np.array((Vector(tuple(look)) + Vector((0, .16, .34))).normalized())
    k.dot(at + g * r * 1.06, (r * .20, r * .20, r * .08), "#FFFFFF", "pupil" + sd, seg=8, rings=4, rot=C.look_at(g), wet=0)
    tuck = Vector((-s * .62, -.10, .78)).normalized()
    k.dot(at, r * 1.16, c["fin"], "lid" + sd, seg=18, rings=12, rot=C.look_at(tuck), keep=lambda d: d[:, 2] > -.02, ghost=True, wet=SKIN_WET)


def mouth_line(f, lip, cy, back):
    """The upper lip, from the right corner round the front to the left: where the head, cut at the height lip(y), ends.
    Rays from (0, cy); the corners stop at y = back."""
    out = []
    for a in np.radians(np.linspace(0, 150, 101)):
        d = np.array([math.sin(a), math.cos(a)])
        lo, hi = 0.0, 3.0
        for _ in range(26):
            m = (lo + hi) / 2
            x, y = d[0] * m, cy + d[1] * m
            if f(np.array([[x, y, float(lip(y)) + .01]]))[0] < 0:
                lo = m
            else:
                hi = m
        x, y = d[0] * lo, cy + d[1] * lo
        if y < back:
            break
        out.append((x, y, float(lip(y))))
    half = np.array(out)
    return np.vstack([(half * [-1, 1, 1])[:0:-1], half])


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

    # -- the body: every fin grows out of it
    head = core
    if kind == "hammerhead":
        # the wing: three soft scallops along the front, tips swept back a little
        half = [(0, 1.90), (.17, 1.97), (.36, 1.99), (.52, 1.93), (.74, 1.97), (1.06, 1.93), (1.30, 1.78), (1.38, 1.60), (1.28, 1.44), (.96, 1.42), (.64, 1.30), (.38, 1.02)]
        wing = slab(half + [(-x, y) for x, y in reversed(half) if x > 0], Matrix.Translation((0, 0, .10)), .165, .26, taper=lambda u, v: 1.0 - .22 * smooth(.2, 1.3, np.abs(u)), bend=lambda u, v: .05 * np.cos(u * 2.2))
        head = blend(core, wing, k=.22)
    ey, ez, er = c["eye"]
    lo, hi = 0.0, 3.0  # the side of the head at the eye
    for _ in range(28):
        m = (lo + hi) / 2
        lo, hi = (m, hi) if head(np.array([[m, ey, ez]]))[0] < 0 else (lo, m)
    out = C.gradient(head, np.array([[lo, ey, ez]]))[0]
    ex = lo - er * .30
    ez = ez - er * .10
    # A ridge over each eye, running forward and down: the only frown a shark needs.
    ridge = C.mirror(limb([((ex - er * .45, ey - er * 2.4, ez + er * .90), er * .40), ((ex + er * .10, ey - er * .2, ez + er * 1.00), er * .52), ((ex - er * .95, ey + er * 1.9, ez + er * .55), er * .30)]))
    dy = c["dorsal_at"]
    top = core.at(dy)[1]
    tall = max(v for _, v in c["dorsal"])
    fin = slab(c["dorsal"], C.frame((0, dy, top), (0, 1, 0), (0, 0, 1)), c["dorsal_fat"], c["dorsal_fat"] * 2.0, taper=lambda u, v: 1 - .42 * np.clip(v / tall, 0, 1))
    if kind == "great_white":
        fin = carve(fin, ball((0, dy - .50, top + .62), (.4, .12, .11)), k=.03)
    if kind == "megalodon":
        fin = carve(carve(fin, ball((0, dy - .58, top + .74), (.4, .17, .13)), k=.03), ball((0, dy + .02, top + .92), (.4, .12, .12)), k=.03)
    px, py, pz = c["pec"][-1][0], 0, 0
    ax, ay, az = c["pec_at"]
    span = max(u for u, _ in c["pec"])
    pec = slab(c["pec"], C.frame((ax, ay, az), (1, 0, 0), (0, 1, 0)), c["pec_fat"], c["pec_fat"] * 2.0, taper=lambda u, v: 1 - .36 * np.clip(u / span, 0, 1), bend=lambda u, v: -.11 * np.clip(u / span, 0, 1) ** 2)
    small = np.array([(-.12, .20), (.16, .16), (.36, -.04), (.46, -.26), (.36, -.32), (.16, -.20), (-.12, -.20)]) * (1.0 if kind != "bull" else .92)
    hw = core.at(-1.12)[0]
    pelvic = slab(small, C.frame((hw * .72, -1.10, -.08), (1, 0, 0), (0, 1, 0)), .085, .15)
    second = slab([(.20, -.12), (.08, .10), (-.12, .30), (-.24, .32), (-.22, .14), (-.26, -.12)], C.frame((0, -1.42, core.at(-1.42)[1]), (0, 1, 0), (0, 0, 1)), .080, .13)
    ty = st[-1][0] if st[-1][0] < st[0][0] else st[0][0]
    ty = min(s[0] for s in st) + .20
    tail = slab(c["tail"], C.frame((0, ty, .07), (0, 1, 0), (math.sin(c["roll"]), 0, math.cos(c["roll"]))), .135 if kind != "bull" else .16, .25, taper=lambda u, v: 1 - .36 * np.clip(np.abs(v) / 1.2, 0, 1))
    mo = c["mouth"]
    lip = lambda y: mo["front"] + (mo["corner"] - mo["front"]) * (1 - smooth(mo["back"] - .05, 1.30, np.asarray(y, float)))  # the grin climbs the cheeks
    line = mouth_line(core, lip, 1.05 if kind != "hammerhead" else 1.0, mo["back"])
    plan = C.flat2(np.vstack([line[:, :2], [[line[-1, 0], .30], [line[0, 0], .30]]]))
    uncut = blend(head, ridge, k=.10) if kind != "hammerhead" else head
    wide = lambda y: np.interp(y, line[len(line) // 2:, 1][::-1], line[len(line) // 2:, 0][::-1])  # half the mouth's width
    hole = lambda p: np.maximum(np.maximum(p[:, 2] - lip(p[:, 1]), mo["back"] - p[:, 1]), np.abs(p[:, 0]) - wide(p[:, 1]) - .10)
    whole = blend(carve(uncut, hole, k=.05), C.mirror(pec), C.mirror(pelvic), second, k=.17)
    whole = blend(blend(whole, tail, k=.16), fin, k=.13)

    def weigh(p):
        x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        hd = smooth(.40, .95, y)
        f = (1 - hd) * smooth(.02, .26, z - np.interp(y, [s[0] for s in sorted(st)], [s[2] for s in sorted(st)]) - (.10 if kind == "bull" else 0)) * smooth(-1.15, -.95, y)
        w_at = np.interp(y, [s[0] for s in sorted(st)], [s[1] for s in sorted(st)])
        pc = (1 - hd) * smooth(-.02, .34, x - w_at) * smooth(-1.0, -.72, y) * (1 - f)
        rest = (1 - hd) * (1 - f) * (1 - pc)
        s1, s2, tl = 1 - smooth(-.65, .10, y), 1 - smooth(-1.45, -.75, y), 1 - smooth(ty - .05, ty + .42, y)
        return {"head": hd, "fin": f, "finL": pc * (p[:, 0] > 0), "finR": pc * (p[:, 0] < 0), "root": rest * (1 - s1), "spine1": rest * s1 * (1 - s2), "spine2": rest * s2 * (1 - tl), "tail": rest * tl}

    under = lambda p: p[:, 2] - (-.10 + (lip(p[:, 1]) + .20) * smooth(.2, .8, p[:, 1]) + .035 * np.sin(p[:, 1] * 5.2) * (1 - smooth(.6, 1.0, p[:, 1])) + .14 * (1 - smooth(-2.1, -.9, p[:, 1])))
    belly = lambda p: np.maximum(under(p), -np.minimum(pec(np.abs(p) * [1, 0, 0] + p * [0, 1, 1]) - .10, tail(p) - .06))  # the fins stay dark
    roof = lambda p: np.maximum(np.maximum(plan(p[:, 0], p[:, 1]) + .13, p[:, 2] - lip(p[:, 1]) - .16), hole(p) - .05)
    gums = lambda p: np.maximum(np.maximum(plan(p[:, 0], p[:, 1]) + .035, p[:, 2] - lip(p[:, 1]) - .035), mo["back"] + .05 - p[:, 1])
    tips = blend(fin, C.mirror(pec), tail, second, C.mirror(pelvic), k=.05)
    spine = lambda p: np.abs(p[:, 0]) - .30 * np.interp(p[:, 1], [q[0] for q in sorted(st)], [q[1] for q in sorted(st)]) - .02
    # Read from above, a shark is its outline and its back: darker down the spine, and dark tips to the fins.
    tip_x = ax + span * .80
    ends = lambda p: tip_x + .10 * np.sin(p[:, 1] * 7) - np.abs(p[:, 0])
    ys = sorted(st)

    def cape(p):  # the dark back ends in a soft wavy edge, high enough on the side to draw a pale outline from above
        y = p[:, 1]
        top_, bot_ = (np.interp(y, [q[0] for q in ys], [q[i] for q in ys]) for i in (2, 3))
        up = np.interp(y, [-2.4, -1.6, -.4, .5, 1.1, 1.7], [.16, .56, .68, .64, .42, .12])
        edge = (top_ + bot_) / 2 + (top_ - bot_) / 2 * up + .045 * np.sin(y * 5.2 + 1)
        d = np.maximum(p[:, 2] - edge, .03 - tips(p))
        return np.maximum(d, y - 1.02) if kind == "hammerhead" else d
    layers = [Paint(c["mark"], lambda p: np.where(p[:, 2] > 0, spine(p), 1.0), .34, .50), Paint(c["flank"], cape, 0.0) if kind != "tiger" else Paint(c["flank"], lambda p: p[:, 2] - (.26 + .10 * smooth(.3, 1.4, p[:, 1])), .50, .8),
              Paint(c["fin"], lambda p: tips(p) + .02 - .30 * smooth(0, .3, core(p)), .16, 1.0),
              Paint(c["mark"], ends, 0.0),
              Paint(c["belly"], belly, 0.0)]
    if kind == "hammerhead":
        layers[2] = Paint(c["belly"], lambda p: np.where(p[:, 1] > 1.0, p[:, 2] - .02, belly(p)), 0.0)
    layers.append(Paint(GUM, gums, 0.0, wet=.9))
    layers.append(Paint(MOUTH, roof, 0.0))
    k.add(whole, .027, c["back"], 8600, layers, weigh, wet=SKIN_WET, box_=((-2.5, -4.25, -1.15), (2.5, 2.3, 2.4)))

    for g in range(5 if kind != "tiger" else 4):  # gills, high enough to show from above
        for s in (1, -1):
            y0, long, zc = .74 - g * .105, .15 + .012 * g, .5 * core.at(.5)[1] + .02
            q = np.array([[s * (core.at(y0)[0] + .1), y0, zc]])
            for _ in range(12):  # straight in from the side
                q[:, 0] -= s * np.clip(whole(q), -.1, .1) * .9
            mid_ = [(-.040 * (1 - (2 * t - 1) ** 2), long * (2 * t - 1)) for t in np.linspace(0, 1, 9)]
            fat = [.021 * math.sqrt(max(0, 1 - (2 * t - 1) ** 4)) for t in np.linspace(0, 1, 9)]
            o = [(u - w, v) for (u, v), w in zip(mid_, fat)] + [(u + w, v) for (u, v), w in list(zip(mid_, fat))[-2:0:-1]]
            k.decal(whole, q[0], C.gradient(whole, q)[0], o, c["mark"], weigh, lift=.009, rings=2, up=(0, 0, 1))

    # -- the jaw: smaller than the mouth it closes, so from above it is the snout you see (never an underbite)
    f0 = line[len(line) // 2, 1] - .05
    chin = lambda y: float(np.interp(y, *zip(*c["chin"])))
    jy = [-.35, .42, mo["back"], (mo["back"] + f0) / 2, f0 - .22, f0]
    # .07 inside the lip, and inside the body behind the corner
    jw = [float(wide(max(y, mo["back"] + .02))) - (.07 if y > mo["back"] - .01 else .16) for y in jy[:-1]]
    jw.append(max(jw[-1] * .86, .30))
    outer = trunk([(y, w, .55, chin(y)) for y, w in zip(jy, jw)], "y", 2.3, caps=(.05, min(.42, jw[-1])))
    wall = .125
    inner = trunk([(y - (.13 if y == f0 else 0), w - wall, .70, chin(y) + .15) for y, w in zip(jy, jw)], "y", 2.3, caps=(.05, min(.38, jw[-1] * .9)))
    rim_z = lambda y: lip(y) - .035
    bowl = carve(both(outer, lambda p: p[:, 2] - rim_z(p[:, 1]), k=.09), inner, k=.08)
    gum = lambda p: rim_z(p[:, 1]) - (.06 + mo["h"] * .62) - p[:, 2]
    dark = lambda p: np.maximum(inner(p) - .012, p[:, 2] - rim_z(p[:, 1]) + .055)
    k.add(bowl, .026, c["belly"], 2500, [Paint(GUM, gum, 0.0, wet=.9), Paint(MOUTH, dark, 0.0, wet=.6)], "jaw", wet=SKIN_WET)

    # -- teeth: the big ones hang from the upper lip, the little ones below only show when it opens
    def along(n, inset):  # n places evenly along the mouth, from corner to corner: point, outward, 0 front .. 1 corner, spacing
        step = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
        gap = step[-1] / n
        for i in range(n):
            q = step[-1] * (.035 + .93 * (i + .5) / n)  # the very corners stay bare
            at = np.array([np.interp(q, step, line[:, j]) for j in range(3)])
            a, b = (np.array([np.interp(q + d, step, line[:, j]) for j in range(2)]) for d in (-.05, .05))
            out = np.array([-(b - a)[1], (b - a)[0], 0]) / np.linalg.norm(b - a)
            yield i, at - out * inset, out, abs(q / step[-1] * 2 - 1), gap
    for i, at, out, far, gap in along(mo["n"], .035):
        w, h = gap * (.47 - .10 * far ** 3), mo["h"] * (1.0 - .62 * far ** 2)
        if kind == "great_white":
            h *= 1.0 if i % 2 == 0 else .78
        if kind == "megalodon" and i == 8:
            continue  # lost it on a boat
        tooth(k, at + [0, 0, .035], out, -1, w, h, "head", lean=.42)
    for i, at, out, far, gap in along(mo["low"], .07 + wall * .5):
        at[2] = rim_z(at[1]) - .02
        tooth(k, at, out, 1, gap * .36, mo["h"] * .55 * (1 - .4 * far), "jaw", lean=.05)

    k.dot((0, (mo["back"] + f0) / 2 - .06, chin(1.0) + .215), (jw[3] * .50, (f0 - mo["back"]) * .34, .10), TONGUE, "jaw", seg=16, rings=8, wet=.95)  # the bed of it
    # -- the tongue: in the mouth until the game lets it loll out of the corner, like a dog's from a car window
    q = int(len(line) * .74)
    side_ = line[q]
    root_ = np.array([.05, .74, chin(.74) + .24])
    w = min(.17, side_[0] * .30)
    n_ = np.array([side_[0], side_[1] - .75, 0]) / np.linalg.norm([side_[0], side_[1] - .75])
    k.pipe([(tuple(root_), w * .8), (tuple((root_ + side_) / 2 + [0, 0, -.02]), w), (tuple(side_ + [0, 0, -.075]), w * 1.02), (tuple(side_ + n_ * .34 + [0, 0, -.06]), w * 1.12), (tuple(side_ + n_ * .66 + [0, 0, -.14]), w * .86)],
           TONGUE, "tongue", sides=10, n=12, flat=.34, wet=.95)

    # -- the face
    for s in (1, -1):
        eye(k, c, s, np.array([s * ex, ey, ez]), out * [s, 1, 1])
        # Nostrils: two short slits near the tip.
        spot = {"great_white": (.10, 1.80), "tiger": (.24, 1.82), "bull": (.23, 1.70), "megalodon": (.26, 1.78), "hammerhead": (.86, 1.86)}[kind]
        size = {"bull": 1.2, "megalodon": 1.5, "tiger": 1.1}.get(kind, .9)
        on = C.settle(whole, np.array([[s * spot[0], spot[1], .5]]), 12, .2)[0]
        turn = .75 * s
        o = [(u * math.cos(turn) - v * math.sin(turn), u * math.sin(turn) + v * math.cos(turn)) for u, v in [(math.cos(q) * .050 * size, math.sin(q) * .019 * size) for q in np.linspace(0, 2 * math.pi, 14, endpoint=False)]]
        k.decal(whole, on, C.gradient(whole, on[None])[0], o, c["mark"], "head", lift=.008)
    if kind == "megalodon":
        old_age(k, whole, weigh, c)

    def ajar(v, n, w):  # baked with the mouth a little open, so the gums don't go black
        v = v.copy()
        for bone, by in (("head", .10), ("jaw", -.12), ("tongue", -.05)):
            v[:, 2] += w.get(bone, 0) * by
        for sd in "LR":
            for b in ("pupil", "lid"):
                v[:, 2] += w.get(b + sd, 0) * .10
        return v, n
    skins = [k.finish("Body", shade=.55, pose=ajar)]

    if kind == "tiger":
        t = C.Clay()

        def stripes(p):
            x, y, z = p[:, 0], p[:, 1], p[:, 2]
            best = np.full(len(p), 1.0)
            for i, y0 in enumerate((.27, -.03, -.33, -.63, -.93, -1.23, -1.53, -1.83)):
                reach = (.74 if i % 2 == 0 else .52) * (1 - .30 * smooth(.6, 1.8, -y0))
                a = np.arctan2(np.abs(x), z + .05)  # 0 on the ridge, pi/2 at the waterline
                wide = .078 * (1 - smooth(.15, reach * 2.0, a) * .96) * (1.0 if i % 2 == 0 else .82)
                d = np.abs(y - y0 + .13 * a + .02 * np.sin(a * 9 + i)) - wide
                if -.5 < y0 < .5:
                    d = np.maximum(d, .30 - a)  # beside the fin
                best = np.minimum(best, np.maximum(d, (a - reach * 1.9) * .3))
            return np.maximum(np.maximum(best, .02 - C.mirror(pec)(p)), np.maximum(.05 - second(p), .05 - fin(p)))
        t.shell(grow(whole, .012), stripes, .021, c["stripe"], 3000, weight=weigh, wet=SKIN_WET)
        skins.append(t.finish("Stripes", shade=0))

    bones = [("root", None, (0, 0, 0)), ("head", "root", (0, .58, .05)), ("jaw", "root", (0, .70, -.14)), ("tongue", "jaw", tuple(root_)), ("fin", "root", (0, 0, top - .1)),
             ("finL", "root", (ax, ay, 0)), ("finR", "root", (-ax, ay, 0)), ("spine1", "root", (0, -.30, 0)), ("spine2", "spine1", (0, -1.1, 0)), ("tail", "spine2", (0, ty + .2, .05))]
    for s, sd in ((1, "L"), (-1, "R")):
        p = (s * ex, ey, ez)
        bones += [("pupil" + sd, "head", p), ("lid" + sd, "head", p)]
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
