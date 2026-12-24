"""Sketches for a showpiece outfit, the shark costume (never in the game): three ideas on his body, arms out, real colours.
  blender -b --factory-startup -P art/source/scripts/build_costume_sketch.py -- a|b|c     -> tools/shots/blockouts/costume_<x>.glb"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import build_swimmer as W  # noqa: E402
import lib_sculpt as C  # noqa: E402
import lib_style as S  # noqa: E402
from build_swimmer import ARM, BODY, HEAD0, HZ, LEG, arm_w, garment, leg_w, legs_of, on_head, side, surface_y, torso_w, z_above, z_below  # noqa: E402
from export_glb import export_glb  # noqa: E402
from lib_sculpt import Paint, ball, blend, both, carve, grow, limb, slab  # noqa: E402

BACK, BELLY, INK, GUM, ZIP = "#5B8FC4", "#FFF9EC", "#18202C", "#E8647C", "#FFB81F"
PEACH = {"A": "#F5AF82", "B": "#E88763", "C": "#F08A78"}


def dressed(k, make, zones):
    first = len(k.v)
    make(k)
    M = np.array([C.rgb(zones[q]) for q in "ABC"])
    for i in range(first, len(k.c)):  # as the game's shader does it: zones blend
        k.c[i] = k.c[i] @ M


def person(k, goggles=True):
    dressed(k, lambda q: q.absorb_(W.skin()), PEACH)
    k.absorb_(W.face())
    if goggles:
        dressed(k, W.eyes_goggles, {"A": "#1F3F66", "B": "#1F3F66", "C": "#CFF3FC"})
    dressed(k, W.face_moustache, {"A": "#6B3F26", "B": "#54301C", "C": "#54301C"})


class Clay(C.Clay):
    def absorb_(self, o):
        at = self.count
        self.v += o.v; self.n += o.n; self.c += o.c; self.a += o.a; self.w += o.w; self.ghosts += o.ghosts
        self.t += [t + at for t in o.t]
        self.fields += o.fields
        self.count += o.count


def fin(at, u, v, size, thick=.05, rim=.09):
    q = [(-.20, -.04), (-.12, .16), (.02, .34), (.17, .47), (.225, .46), (.175, .32), (.18, .14), (.22, -.04)]
    return slab([(x * size, y * size) for x, y in q], C.frame(at, u, v), thick, rim)


def teeth(k, pts, down, r, weight, squash=.6):
    for p, d in zip(pts, down):
        k.turned([(r, -.01), (r * .85, r * .6), (r * .5, r * 1.35), (r * .10, r * 1.9)], "#FFFFFF", weight, seg=8, at=p, rot=C.look_at(d), wet=.9, squash=(1, squash))


def big_eyes(k, x, y, z, r, weight="head"):
    for s in (1, -1):
        k.dot((s * x, y, z), r, "#FFFFFF", weight, seg=16, rings=10, wet=C.GLASS)
        k.dot((s * (x + r * .10), y - r * .72, z + r * .30), (r * .52, r * .36, r * .54), INK, weight, seg=12, rings=6, wet=.4)


def tail(k, z=.52, y=.30, size=1.0):
    f = blend(limb([((0, y - .10, z), .15 * size), ((0, y + .16, z + .02), .10 * size), ((0, y + .34, z + .10), .055 * size)]),
              slab([(-.05, -.02), (.02, .20), (.12, .34), (.17, .33), (.12, .15), (.10, .02), (.13, -.12), (.17, -.24), (.12, -.25), (.02, -.14)], C.frame((0, y + .33, z + .10), (0, 1, 0), (0, 0, 1)), .03, .06), k=.06)
    k.add(f, .022, BACK, 600, [], "hips", wet=.4)


def onesie(k, belly=.17):
    white = lambda p: np.maximum(np.hypot(p[:, 0] / belly, (p[:, 2] - .72) / .36) * belly - belly, p[:, 1] + .06)
    garment(k, BODY, z_above(1.10), .034, BACK, torso_w, 1700, .018, BELLY, (.026, .016), wet=.25, paint=[Paint(BELLY, white, 0.0)])
    legs_of(k, .15, .040, BACK, BELLY, .010, 460, wet=.25, hem_r=(.024, .016))
    for s, sd in ((1, "L"), (-1, "R")):
        garment(k, side(limb(ARM), s), z_below(.600), .030, BACK, arm_w(sd), 420, .018, BELLY, (.022, .015), wet=.25)
        f = slab([(-.07, .06), (.0, .16), (.10, .27), (.145, .26), (.13, .12), (.07, -.03)], C.frame((s * .37, .05, .80), (0, .55, -.83), (s * .55, .75, .35)), .020, .04)
        k.add(f, .018, BACK, 200, [], "fore" + sd, wet=.25, box_=((-1, -.6, .3), (1, .8, 1.4)))


def a(k):
    """Open wide: a cosy onesie whose hood is the shark, and their face is what it is eating."""
    person(k)
    onesie(k)
    opening = lambda p: ball((0, -.44, HZ - .015), (.410, .42, .375))(p)
    snout = blend(grow(HEAD0, .075), ball((0, -.25, HZ + .40), (.33, .38, .15)), k=.12)
    hood = blend(snout, fin((0, .10, HZ + .32), (0, 1, 0), (0, 0, 1), .95), k=.06)
    hood = carve(hood, opening, k=.03)
    k.add(hood, .024, BACK, 2600, [Paint(GUM, lambda p: opening(p) - .035, 0.0), Paint(BELLY, lambda p: p[:, 2] - (HZ - .16) + .55 * np.maximum(0, p[:, 1] + .1), 0.0)], "head", wet=.3, hide=grow(HEAD0, -.004), box_=((-.8, -.9, .9), (.8, .8, 2.5)))
    pts, down = [], []
    for i in range(11):
        q = math.radians(22 + 136 * i / 10)
        x, z = math.cos(q) * .365, HZ - .015 + math.sin(q) * .335
        pts.append((x, -.42 - .15 * math.sin(q) ** 2, z + .015)); down.append((-x * .35, -.12, -1))
    teeth(k, pts, down, .036, "head")
    for i in range(7):
        q = math.radians(-150 + 120 * i / 6)
        x, z = math.cos(q) * .365, HZ - .015 + math.sin(q) * .345
        pts2 = (x, -.375, z)
        teeth(k, [pts2], [(-x * .3, -.10, 1)], .032, "head")
    big_eyes(k, .300, -.20, HZ + .46, .088)
    tail(k)


def b(k):
    """Half eaten: a shark pulled on like a pair of trousers. From above there's a shark swimming with a person sticking out."""
    person(k)
    shell = blend(limb([((0, .02, .84), .335), ((0, .03, .60), .375), ((0, .05, .36), .315)], n=12), k=.1) if False else limb([((0, .00, .86), .345), ((0, .02, .62), .385), ((0, .04, .36), .310)], n=12)
    fish = blend(shell, ball((0, -.24, .80), (.24, .20, .16)), k=.10)
    fish = blend(fish, fin((0, .32, .66), (0, .25, -1), (0, 1, .15), .95), k=.06)
    for s in (1, -1):
        fish = blend(fish, slab([(0, -.10), (.13, -.12), (.32, -.24), (.35, -.20), (.24, .0), (.12, .10), (0, .12)], C.frame((s * .33, .02, .62), (s, .1, 0), (0, 0, 1)), .028, .055), k=.05)
    mouth = ball((0, -.01, 1.04), (.335, .315, .20))
    fish = carve(carve(fish, mouth, k=.03), C.mirror(ball((.155, .0, .06), (.115, .13, .30))), k=.02)
    white = lambda p: np.maximum(p[:, 1] + .13 - .10 * np.cos(p[:, 0] * 5), 0 * p[:, 0] - 9)
    k.add(fish, .024, BACK, 2800, [Paint(BELLY, white, 0.0), Paint(GUM, lambda p: mouth(p) - .030, 0.0)], "hips", wet=.4, box_=((-.9, -.8, 0), (.9, 1.1, 1.4)))
    pts, down = [], []
    for i in range(18):
        q = 6.2832 * i / 18
        pts.append((math.cos(q) * .318, -.01 + math.sin(q) * .300, .955)); down.append((-math.cos(q) * .45, -math.sin(q) * .45, 1))
    teeth(k, pts, down, .042, "hips")
    big_eyes(k, .245, -.285, .80, .080, "hips")
    f = slab([(-.02, -.05), (.10, -.30), (.17, -.32), (.16, -.12), (.10, .0), (.16, .12), (.17, .30), (.10, .28)], C.frame((0, .33, .30), (0, 1, -.3), (1, 0, 0)), .03, .06)
    k.add(blend(limb([((0, .20, .36), .17), ((0, .36, .30), .07)]), f, k=.05), .022, BACK, 500, [], "hips", wet=.4)


def c(k):
    """Blown up: the inflatable kind, all belly, with a tiny face in the window and nothing fitting through a door."""
    person(k)
    blob = blend(ball((0, .02, .78), (.56, .53, .55)), ball((0, .03, 1.46), (.56, .56, .54)), k=.22)
    window = ball((0, -.50, HZ - .02), (.385, .34, .345))
    blob = blend(blob, fin((0, .42, 1.50), (0, 1, .15), (0, -.15, 1), 1.25, .08, .13), k=.09)
    blob = blend(blob, ball((0, -.32, HZ + .44), (.35, .38, .17)), k=.12)
    for s in (1, -1):
        blob = blend(blob, limb([((s * .46, .0, 1.02), .15), ((s * .62, .0, .86), .115), ((s * .70, .0, .78), .07)]), k=.08)
    hole = lambda p: np.minimum(window(p), C.mirror(ball((.155, .0, .10), (.115, .13, .24)))(p))
    white = lambda p: np.maximum(np.hypot(p[:, 0] / .36, (p[:, 2] - .70) / .42) - 1, p[:, 1] + .1) * .3
    seams = lambda p: np.abs(np.abs(p[:, 0]) - .012) - .010
    k.add(carve(blob, hole, k=.03), .030, BACK, 3000, [Paint(BELLY, white, 0.0), Paint(GUM, lambda p: window(p) - .030, 0.0), Paint("#4678AC", lambda p: np.maximum(seams(p), .15 - p[:, 1]), 0.0)], None, wet=.8, box_=((-1, -1, .1), (1, 1.1, 2.6)))
    pts, down = [], []
    for i in range(9):
        q = math.radians(28 + 124 * i / 8)
        x, z = math.cos(q) * .350, HZ - .02 + math.sin(q) * .315
        pts.append((x, -.56 + .09 * abs(math.cos(q)), z + .01)); down.append((-x * .3, -.10, -1))
    teeth(k, pts, down, .045, None)
    big_eyes(k, .33, -.30, HZ + .54, .10, None)
    k.pipe([((.40, -.30, .62), .045), ((.46, -.40, .61), .036), ((.47, -.43, .61), .050)], ZIP, None, sides=8, n=4, wet=.7)
    f = slab([(-.05, -.02), (.02, .20), (.12, .34), (.17, .33), (.12, .15), (.10, .02), (.13, -.12), (.17, -.24), (.12, -.25), (.02, -.14)], C.frame((0, .66, .66), (0, 1, 0), (0, 0, 1)), .06, .09)
    k.add(blend(limb([((0, .42, .60), .20), ((0, .68, .66), .09)]), f, k=.07), .026, BACK, 500, [], None, wet=.8)


for name in sys.argv[sys.argv.index("--") + 1:]:  # a_swim: face down, as the game sees it
    S.reset_scene()
    k = Clay()
    {"a": a, "b": b, "c": c}[name[0]](k)
    for i in range(len(k.v)):
        w = {q: np.broadcast_to(x, (len(k.v[i]),)) for q, x in k.w[i].items()}
        k.v[i], k.n[i] = W.star_pose(k.v[i], k.n[i], w)
        if name.endswith("_swim"):
            k.v[i], k.n[i] = (q @ np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]]).T for q in (k.v[i] - [0, 0, .9], k.n[i]))
        k.w[i] = {"still": np.ones(len(k.v[i]))}
    ob = k.finish("costume", shade=.55, samples=48)
    ob.vertex_groups.clear()
    export_glb("../../tools/shots/blockouts/costume_" + name, [ob])
