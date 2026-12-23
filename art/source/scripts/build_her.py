"""The second swimmer: her face, hair (either swimmer may wear it) and swimwear. Run:
  blender -b --factory-startup -P art/source/scripts/build_her.py -- hair_pony suit_bikini ...
Writes art/export/cosmetics/<item>.glb. Her body in its three shapes, and suits cut to them: build_bodies.py.
She has his body and bones, so every pose, hat and pair of goggles fits. <hair>_hat = the same hair under a hat.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import build_swimmer as B  # noqa: E402
import lib_sculpt as C  # noqa: E402
from build_swimmer import ARM, BODY, CLOTH, EYE, HEAD0, HZ, garment, on_head, surface_y, torso_w, z_above, z_below  # noqa: E402
from lib_sculpt import Paint, ball, blend, both, carve, grow, limb, smooth  # noqa: E402


# -- face -------------------------------------------------------------------------------------------------------------------
def body(extra):
    """Her skin and face: a smaller button nose, three fat lashes a side, and finer brows as their own mesh (they take her hair's colour)."""
    B.HEAD = blend(blend(B.FACE, ball((0, -.424, HZ - .085), (.074, .064, .062)), k=.045), C.mirror(B.ear(1)), k=.035)
    B.NOSE = ball((0, -.424, HZ - .085), (.074, .064, .062))
    sk, k, br = B.skin(), C.Clay(), C.Clay()
    for s, sd in ((1, "L"), (-1, "R")):
        k.dot((s * EYE, -.325, HZ + .05), (.130, .085, .152), "#FFFFFF", "head", seg=22, rings=12, wet=C.GLASS)
        k.dot((s * EYE, -.402, HZ + .05), (.064, .022, .076), "#1B2433", "pupil" + sd, seg=18, rings=6, wet=.3)
        k.dot((s * EYE - .022, -.4215, HZ + .084), (.0235, .008, .026), "#FFFFFF", "pupil" + sd, seg=10, rings=4, wet=0)
        k.dot((s * EYE + .024, -.4225, HZ + .022), (.0105, .006, .0115), "#FFFFFF", "pupil" + sd, seg=8, rings=4, wet=0)
        br.pipe([((s * (EYE - .066), -.342, HZ + .252), .009), ((s * (EYE - .01), -.342, HZ + .284), .0155), ((s * (EYE + .056), -.318, HZ + .280), .0135), ((s * (EYE + .098), -.292, HZ + .254), .006)],
               "A", "brow" + sd, sides=8, n=8, wet=.15)
        for a, far in ((12, .062), (38, .070), (62, .060)):  # lashes, at the outer top of each eye
            r = math.radians(a)
            x, z = math.cos(r), math.sin(r)
            p = lambda q, dy: (s * (EYE + x * (.122 + q)), -.335 + dy, HZ + .05 + z * (.143 + q))
            k.pipe([(p(0, 0), .0135), (p(far * .55, -.022), .0105), (p(far, -.022 + .004), .004)], "#1B2433", "head", sides=7, n=6, wet=.3)
    k.dot((0, -.335, HZ - .235), (.112, .052, .088), "#6E1F33", "mouth", seg=18, rings=10, wet=.3)
    k.dot((0, -.360, HZ - .278), (.066, .032, .036), "#F0788A", "mouth", seg=14, rings=8, wet=.8)
    k.pipe([((-.068, -.356, HZ - .180), .017), ((0, -.379, HZ - .174), .021), ((.068, -.356, HZ - .180), .017)], "#FFFFFF", "mouth", sides=8, n=6, wet=.8)
    extra(k)
    return [("Skin", sk, dict(around=[k], shade=.62)), ("Face", k, dict(around=[sk], shade=.30)), ("Brows", br, dict(around=[sk], shade=.30))]


def on_face(x, z, out=.004):
    y = surface_y(B.HEAD, x, z)
    return (x, y - out, z)


def freckles(k):
    for s in (1, -1):
        for x, z, r in ((.205, -.095, .0125), (.250, -.130, .0145), (.292, -.092, .0115), (.225, -.165, .011)):
            k.dot(on_face(s * x, HZ + z, 0), (r, .006, r), "#C4663F", "head", seg=8, rings=4, wet=.3)


def her():
    return body(freckles)


# -- hair --------------------------------------------------------------------------------------------------------------------
def hairline(front=.300, side_=.120, back=-.275):
    """Negative above the hair's edge: high on the forehead, over the ears, down to the nape."""
    g = C.pchip([-.45, -.36, -.22, -.08, .04, .14, .26, .45], [front, front, front - .035, side_ + .05, side_ - .03, -.12, back + .02, back])
    return lambda p: HZ + g(p[:, 1])[:, 0] - p[:, 2]


def locks(f, n, deep, twist=0.0):
    """Comb lines running from the crown."""
    return lambda p: f(p) + deep * (.5 + .5 * np.cos(np.arctan2(p[:, 0], p[:, 1] - .10) * n + p[:, 2] * twist)) ** 5 * smooth(.02, .12, np.hypot(p[:, 0], p[:, 1] - .10))


def hair_pony(k):
    """Swept back into a big ponytail that lies down her back in the water."""
    cap = both(grow(HEAD0, .048), hairline(.305, .125), k=.05)
    fringe = limb([((.05, -.335, HZ + .335), .060), ((-.10, -.375, HZ + .285), .062), ((-.235, -.315, HZ + .225), .048), ((-.330, -.215, HZ + .150), .020)], flat=.9)
    k.add(blend(locks(cap, 13, .014), fringe, k=.05), .0225, "A", 1500, [], "head", wet=.34, hide=grow(HEAD0, -.012))
    tail = blend(limb([((0, .315, HZ + .325), .075), ((0, .45, HZ + .370), .118), ((.01, .610, HZ + .245), .158), ((.025, .665, HZ + .030), .150), ((.02, .600, HZ - .175), .105), ((-.02, .505, HZ - .285), .052), ((-.06, .44, HZ - .300), .014)]),
                 limb([((.05, .50, HZ + .33), .07), ((.135, .60, HZ + .17), .085), ((.140, .62, HZ - .03), .066), ((.10, .55, HZ - .17), .018)]), k=.05)
    comb = lambda p: tail(p) + .013 * (.5 + .5 * np.cos(p[:, 0] * 62 + p[:, 2] * 5)) ** 4
    k.add(comb, .0255, "A", 1300, [], "head", wet=.34)
    d = C.look_at((0, .75, .42))
    k.add(C.ring((0, .345, HZ + .338), .088, .044, d), .020, "B", 420, [], "head", wet=CLOTH)


def hair_pony_hat(k):
    """The same hair with a hat on: the tail comes out low, under the brim."""
    k.add(both(grow(HEAD0, .030), lambda p: np.maximum(hairline(.300, .02)(p), B.CAP_LINE(p) * -1 - .03), k=.02), .0225, "A", 700, [], "head", wet=.34, hide=grow(HEAD0, -.012))
    tail = limb([((0, .36, HZ - .10), .070), ((0, .50, HZ - .10), .115), ((.01, .60, HZ - .22), .135), ((.02, .57, HZ - .40), .105), ((-.02, .49, HZ - .52), .050), ((-.05, .43, HZ - .54), .014)])
    k.add(lambda p: tail(p) + .013 * (.5 + .5 * np.cos(p[:, 0] * 62 + p[:, 2] * 5)) ** 4, .0255, "A", 1000, [], "head", wet=.34)
    k.add(C.ring((0, .405, HZ - .095), .082, .042, C.look_at((0, .95, -.05))), .020, "B", 420, [], "head", wet=CLOTH)


def under_hat(f):
    """Only what shows below a cap."""
    return both(f, lambda p: -B.CAP_LINE(p) - .012, k=.03)


def hair_curls(k, hat=False):
    """A great soft cloud of curls, held back by a band."""
    rng = np.random.default_rng(4)
    spots = []
    for i in range(46):  # evenly round the skull
        z = 1 - 2 * (i + .5) / 46
        a = i * 2.39996
        d = np.array([math.cos(a) * math.sqrt(1 - z * z), math.sin(a) * math.sqrt(1 - z * z), z])
        p = np.array([0, .085, HZ + .125]) + d * np.array([.455, .395, .375]) * (.92 if hat else 1)
        if p[1] < .125 - .17 * min(max((p[2] - HZ) / .42, 0), 1) or p[2] < HZ - .20 or (abs(p[0]) > .30 and p[1] < -.06 and p[2] < HZ + .10):
            continue
        spots.append(ball(p, .118 + .022 * rng.random()))
    base = both(grow(HEAD0, .06), hairline(.290, .10, -.24), k=.05)
    f = blend(base, *spots, k=.075)
    if hat:
        k.add(under_hat(f), .0285, "A", 1600, [], "head", wet=.06, hide=grow(HEAD0, -.012))
        return
    k.add(f, .0285, "A", 2400, [], "head", wet=.06, hide=grow(HEAD0, -.012))
    a = np.radians(np.linspace(-14, 194, 38))  # the band, ear to ear over the top
    pts = np.stack([np.cos(a) * .47, .150 - .30 * np.clip(np.sin(a), 0, 1) ** .7, HZ + .06 + np.sin(a) * .44], 1)
    pts = C.settle(grow(HEAD0, .066), pts, 8, .06)
    k.band(pts, C.gradient(HEAD0, pts), "B", "head", .062, .022, sides=8, square=3, wet=CLOTH)
    for s in (1, -1):  # knotted on top, a little off centre
        c = pts[14] + np.array([0, .045, -.02])
        k.pipe([((c[0], c[1] - .07, c[2] + .05), .030), ((c[0] + s * .075, c[1] - .085, c[2] + .115), .046), ((c[0] + s * .125, c[1] - .075, c[2] + .150), .020)], "B", "head", sides=8, n=8, wet=CLOTH, flat=.7)
    k.dot((c[0], c[1] - .085, c[2] + .062), (.042, .036, .040), "B", "head", seg=10, rings=7, wet=CLOTH)


def hair_curls_hat(k):
    hair_curls(k, True)


def hair_waves(k, hat=False):
    """A silver-screen set: waves rolled round the ears, one curl on the forehead, a flower."""
    cap = both(grow(HEAD0, .062), hairline(.290, .06, -.250), k=.05)
    parts = [cap]
    for s in (1, -1):  # three rolls down each side, over the ears
        for y, z, r in ((-.175, .150, .092), (-.060, .015, .110), (.030, -.135, .108)):
            q = on_head(math.degrees(math.atan2(y, .36)), z, 0)[0]
            parts.append(limb([((s * (q[0] + .010), q[1] - .055, HZ + z + .055), r * .72), ((s * (q[0] + .038), q[1] + .02, HZ + z), r), ((s * (q[0] - .02), q[1] + .13, HZ + z - .03), r * .82)], n=10))
    for i in range(5):  # and round the nape
        a = math.radians(90 + (i - 2) * 31)
        parts.append(ball((math.cos(a) * .40, math.sin(a) * .37, HZ - .215), (.112, .105, .098)))
    if not hat:
        parts.append(limb([((.06, -.300, HZ + .375), .070), ((-.115, -.350, HZ + .325), .080), ((-.255, -.285, HZ + .262), .072)]))
    f = blend(*parts, k=.040)
    wave = lambda p: f(p) + .012 * (.5 + .5 * np.sin((p[:, 2] - .30 * p[:, 1]) * 52)) ** 3 * smooth(-.05, .10, p[:, 1])
    if hat:
        k.add(under_hat(wave), .0255, "A", 1700, [], "head", wet=.34, hide=grow(HEAD0, -.012))
        return
    k.add(wave, .0255, "A", 2400, [], "head", wet=.34, hide=grow(HEAD0, -.012))
    k.pipe([((.115, -.352, HZ + .315), .030), ((.145, -.392, HZ + .262), .029), ((.105, -.408, HZ + .222), .024), ((.066, -.404, HZ + .240), .018), ((.080, -.402, HZ + .268), .010)], "A", "head", sides=8, n=14, wet=.34)
    at = np.array([.400, -.285, HZ + .235])
    B.flower(k, at, np.array([.42, -.80, .42]) / np.linalg.norm([.42, -.80, .42]), .090)


def hair_waves_hat(k):
    hair_waves(k, True)


# -- swimwear ----------------------------------------------------------------------------------------------------------------
def straps(k, front, top, back, wide=.021):
    """Two straps from the front (x, z), over the shoulder at x = top, down to the back (x, z)."""
    for s in (1, -1):
        pts = []
        for t in np.linspace(0, 1, 9):
            x, z = C.lerp(front[0], top, t), C.lerp(front[1], 1.03, t)
            pts.append((s * x, surface_y(BODY, s * x, z), z))
        for t in np.linspace(1, 0, 9):
            x, z = C.lerp(back[0], top, t), C.lerp(back[1], 1.03, t)
            pts.append((s * x, surface_y(BODY, s * x, z, True), z))
        pts = C.settle(grow(BODY, .010), np.array(pts), 5, .06)
        k.band(pts, C.gradient(BODY, pts), "C", torso_w, wide, .011, square=3, wet=CLOTH)


def seat(p):
    """The lower edge of a suit: cut above the legs in front, right under the seat behind (the game sees her from behind)."""
    x, b = np.abs(p[:, 0]), smooth(-.06, .10, p[:, 1])
    return .30 + C.lerp(.225 * smooth(.035, .27, x), .125 * smooth(.050, .29, x), b)


def brief(k, top, color="A"):
    """The bottom half, up to `top`."""
    region = lambda p: np.maximum(seat(p) - p[:, 2], p[:, 2] - top)
    over = blend(BODY, C.mirror(limb(B.LEG[:3])), k=.05)  # over the tops of the thighs, or they poke through at the leg
    garment(k, over, region, .022, color, torso_w, 1100, .018, "C", (.019, .013))


def top_line(p, side_=.905, dip=.018, up=.955):
    """The upper edge of a top: a soft sweetheart in front, level round the back."""
    front = smooth(.02, -.10, p[:, 1])
    return side_ + front * ((up - side_) * np.exp(-((np.abs(p[:, 0]) - .095) / .062) ** 2) - dip * np.exp(-(p[:, 0] / .040) ** 2))


def bow(k, z, out=.022, size=1.0, color="C"):
    y = surface_y(BODY, 0, z) - out
    for s in (1, -1):
        k.pipe([((0, y - .006, z), .012 * size), ((s * .045 * size, y - .022, z + .022 * size), .026 * size), ((s * .082 * size, y - .012, z + .010 * size), .020 * size), ((s * .050 * size, y - .010, z - .016 * size), .016 * size), ((0, y - .004, z), .010 * size)], color, torso_w, sides=7, n=10, wet=CLOTH)
    k.dot((0, y - .016, z), (.021 * size, .017 * size, .021 * size), color, torso_w, seg=10, rings=6, wet=CLOTH)


def suit_racer(k):
    """A sporty one-piece with a proper racing back."""
    arms = C.mirror(ball((.300, 0, 1.015), (.135, .30, .150)))
    neck = lambda p: np.sqrt((p[:, 0] / .108) ** 2 + ((p[:, 2] - 1.12) / np.where(p[:, 1] < 0, .185, .120)) ** 2) * .108 - .108
    keyhole = lambda p: np.where(p[:, 1] > 0, (np.linalg.norm((p - [0, 0, .845]) / [.085, 9, .070], axis=1) - 1) * .07, 1.0)
    region = lambda p: np.maximum.reduce([-neck(p), -arms(p), -keyhole(p), seat(p) - p[:, 2]])
    side_ = lambda p: .215 - np.abs(p[:, 0]) - .16 * np.abs(p[:, 2] - .74)
    garment(k, BODY, region, .020, "A", torso_w, 1900, .0175, "C", (.018, .013), wet=.4, paint=[Paint("B", side_, 0.0)])


def suit_bikini(k):
    """The answer to the Optimist: polka dots, high-waisted, with bows."""
    region = lambda p: np.maximum(p[:, 2] - top_line(p), (.800 + .010 * np.cos(p[:, 0] * 9)) - p[:, 2])
    garment(k, BODY, region, .024, "A", torso_w, 1000, .0165, "C", (.017, .013))
    straps(k, (.100, .945), .150, (.085, .895))
    brief(k, .690)
    bow(k, .872, .030, 1.0)
    bow(k, .668, .026, .8)


def suit_dress(k):
    """A swim dress with a pleated skirt that has its own opinions."""
    region = lambda p: np.maximum(p[:, 2] - top_line(p, .930, .010, .975), .60 - p[:, 2])
    garment(k, BODY, region, .022, "A", torso_w, 1100, .018, "C", (.018, .013))
    straps(k, (.112, .960), .160, (.100, .920), .030)
    garment(k, BODY, lambda p: p[:, 2] - .60, .020, "B", torso_w, 700, .02)  # bloomers
    B.legs_of(k, .385, .034, "B", "C", .012, 260, hem_r=(.017, .012))
    g = C.pchip([.0, .25, .6, 1.0], [[.345, .333], [.392, .378], [.448, .432], [.500, .482]])

    def skirt(u, v):
        v = np.maximum(v, 0)
        a = u * 2 * np.pi
        r = g(v)
        fold = 1 + .050 * np.cos(a * 9) * v ** 1.2
        return np.stack([np.cos(a) * r[:, 0] * fold, np.sin(a) * r[:, 1] * fold - .020 * (1 - v), .705 - (.255 + .045 * np.sin(a)) * v - .010 * np.cos(a * 9) * v], 1)
    k.sheet(skirt, 72, 5, lambda u, v: "C" if v > .79 else "A", torso_w, wet=CLOTH, loop=True, back=True, flip=(0, 0, .55))
    a = np.linspace(0, 2 * np.pi, 44, endpoint=False)
    pts = C.settle(grow(BODY, .026), np.stack([np.cos(a) * .33, np.sin(a) * .32 - .02, np.full(44, .712)], 1), 5, .05)
    pts[:, 2] = .712
    k.band(pts, C.gradient(BODY, pts), "B", torso_w, .030, .014, sides=6, closed=True, wet=CLOTH)
    bow(k, .712, .045, 1.05, "B")


def stripe(k, f, z, mid, wide, out, weight):
    """A band sewn round a field at height z (mid = its middle there): exact edges, where paint on thinned cloth goes ragged."""
    a = np.linspace(0, 2 * np.pi, 40, endpoint=False)
    pts = []
    for q in a:
        lo, hi, d = 0.0, .6, np.array([math.cos(q), math.sin(q), 0])
        for _ in range(24):
            m = (lo + hi) / 2
            lo, hi = (m, hi) if f((np.array([mid[0], mid[1], z]) + d * m)[None])[0] < 0 else (lo, m)
        pts.append(np.array([mid[0], mid[1], z]) + d * lo)
    pts = np.array(pts)
    n = C.gradient(f, pts)
    k.band(pts + n * out, n, "B", weight, wide, .010, sides=6, closed=True, square=3, wet=CLOTH)


def suit_rash(k):
    """A long-sleeved surf top and shorts."""
    garment(k, BODY, lambda p: np.maximum(p[:, 2] - 1.095, .640 + .06 * p[:, 1] - p[:, 2]), .026, "A", torso_w, 1600, .017, "C", (.022, .014))
    stripe(k, BODY, .815, (0, 0), .046, .026, torso_w)
    for s, sd in ((1, "L"), (-1, "R")):
        garment(k, B.side(limb(ARM), s), z_below(.665), .021, "A", B.arm_w(sd), 520, .017, "C", (.016, .012))
        at = [C.lerp(ARM[2][0][i], ARM[3][0][i], .2) for i in (0, 1)]
        stripe(k, B.side(limb(ARM), s), .798, (s * at[0], at[1]), .028, .021, B.arm_w(sd))
    garment(k, BODY, z_above(.660, .06), .020, "B", torso_w, 700, .02)
    B.legs_of(k, .375, .032, "B", "C", .010, 260, hem_r=(.017, .012))


PARTS = {f.__name__: f for f in (hair_pony, hair_pony_hat, hair_curls, hair_curls_hat, hair_waves, hair_waves_hat,
                                 suit_racer, suit_bikini, suit_dress, suit_rash)}
B.ITEMS.update(PARTS)

if __name__ == "__main__":
    for name in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else PARTS:
        B.build_item(name)
