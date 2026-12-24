"""The swimmer and the wardrobe: a round, goofy bather whose skin, suit, hat, eyewear, face, arms and feet all swap.

Run: blender -b --factory-startup -P art/source/scripts/build_swimmer.py [-- body item ...]
Writes art/export/swimmer.glb (Skin + Face on the rig, and the loose props Tube and Board) and one GLB per wardrobe
piece in art/export/cosmetics/<slot>_<id>.glb: a mesh called Item on the same rig, so the game can hang it on the
swimmer's own skeleton. Pieces are painted in zones A, B, C; scripts/cosmetics.gd gives each look its colours and print.

Built like a vinyl toy: head, torso, arms (shoulder to fingertips) and legs (hip to toes) are each one seamless skin.
Shoulders and hips are balls centred on their bones, so an arm can windmill through a full crawl stroke and never pinch.
Clothes are the body itself, a little bigger, cut along a line: they fit by construction.

To add a piece: write a function in ITEMS that adds shapes to a Clay, run this, add a line to scripts/cosmetics.gd.
Stands at the origin, 1.9 m tall, faces the camera (-Y here, +Z in Godot).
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
from lib_sculpt import Paint, ball, blend, both, box, carve, grow, limb, moved, plane, ring, slab, smooth, trunk  # noqa: E402

HZ = 1.45  # middle of the head
EYE = 0.142  # eye spacing
WET, SATIN, CLOTH = .85, .5, .12  # how much a piece shines (vertex alpha)

BONES = [("root", None, (0, 0, 0)), ("hips", "root", (0, 0, .56)), ("chest", "hips", (0, 0, .76)), ("head", "chest", (0, 0, 1.08)),
         ("mouth", "head", (0, -.36, HZ - .235))]
for s, side in ((1, "L"), (-1, "R")):
    BONES += [("arm" + side, "chest", (s * .25, 0, .99)), ("fore" + side, "arm" + side, (s * .36, 0, .77)),
              ("thigh" + side, "hips", (s * .145, 0, .52)), ("shin" + side, "thigh" + side, (s * .165, 0, .29)), ("foot" + side, "shin" + side, (s * .17, .02, .09)),
              ("pupil" + side, "head", (s * EYE, -.40, HZ + .05)), ("lid" + side, "head", (s * EYE, -.36, HZ + .20)), ("brow" + side, "head", (s * EYE, -.37, HZ + .25))]


# -- the body, as fields -------------------------------------------------------------------------------------------------
TORSO = trunk([(.345, .19, .17, .0), (.45, .268, .245, .0), (.58, .312, .300, -.020), (.70, .312, .305, -.030), (.84, .272, .250, -.016),
               (.96, .232, .190, 0), (1.05, .165, .140, 0), (1.18, .125, .118, 0)], axis="z", round_=2.12, caps=(.10, .02))
BODY = blend(TORSO, limb([((-.19, .0, .985), .088), ((.19, .0, .985), .088)]), C.mirror(ball((.115, .165, .50), (.135, .125, .125))), k=.09)
BODY_BARE = carve(BODY, ball((0, -.348, .655), (.022, .035, .026)), k=.03)  # with its belly button

HEAD0 = C.lathe([(0, HZ - .425), (.155, HZ - .412), (.300, HZ - .350), (.398, HZ - .240), (.432, HZ - .100), (.424, HZ + .045), (.385, HZ + .190), (.312, HZ + .305), (.200, HZ + .385), (.085, HZ + .418), (0, HZ + .422)], n=80, squash=(1, .925))


def ear(p_side):
    return carve(ball((.432, .035, HZ - .03), (.050, .078, .098), Matrix.Rotation(-.30, 3, "Z")), ball((.470, .005, HZ - .025), (.034, .040, .058)), k=.03)


NOSE = ball((0, -.440, HZ - .085), (.094, .082, .078))
FACE = blend(HEAD0, C.mirror(ball((.255, -.265, HZ - .165), (.120, .100, .095))), k=.12)  # apple cheeks
HEAD = blend(blend(FACE, NOSE, k=.045), C.mirror(ear(1)), k=.035)

ARM = [((.25, 0, .99), .096), ((.293, 0, .905), .084), ((.338, 0, .815), .073), ((.375, -.002, .73), .071), ((.405, -.006, .645), .062), ((.424, -.010, .575), .054)]
LEG = [((.145, 0, .52), .142), ((.151, 0, .42), .122), ((.160, .000, .30), .092), ((.166, .012, .205), .083), ((.170, .018, .115), .064)]


def hand():
    """A cartoon mitt: soft palm, three fingers and a thumb, all one skin."""
    palm = blend(ball((.436, -.014, .505), (.050, .078, .076)), limb([((.424, -.01, .575), .052), ((.434, -.012, .52), .058)]), k=.04)
    f = palm
    for dy, dz, r in ((-.066, .012, .031), (-.012, -.010, .034), (.043, .010, .031)):
        f = blend(f, limb([((.438, -.012 + (dy + .012) * .7, .475), r * 1.08), ((.450, dy * 1.05, .432 + dz), r), ((.438, dy * 1.12, .392 + dz), r * .94)], n=6), k=.028)
    return blend(f, limb([((.430, -.055, .530), .036), ((.424, -.112, .505), .033), ((.415, -.140, .462), .030)], n=6), k=.040)


def foot():
    """Big happy feet: a wedge with a heel, an arch and five toes that belong to it."""
    f = blend(ball((.171, .060, .062), (.066, .070, .062)), limb([((.170, .015, .115), .064), ((.174, -.075, .078), .066), ((.182, -.175, .055), .052)]), k=.05)
    f = blend(f, ball((.186, -.168, .050), (.108, .098, .048)), k=.05)
    for i, r in enumerate((.053, .042, .038, .034, .029)):
        x = (.112, .164, .206, .244, .275)[i]
        y = (-.290, -.300, -.284, -.258, -.226)[i]
        f = blend(f, ball((x, y, r * .96), (r * .92, r * 1.25, r * .98)), k=.011)
    return both(f, lambda p: -p[:, 2] - .001, k=.03)


ARM1 = blend(limb(ARM), hand(), k=.03)
LEG1 = blend(limb(LEG), foot(), k=.045)


def side(f, s):
    return f if s > 0 else (lambda p: f(p * np.array([-1, 1, 1])))


# -- who moves with what ---------------------------------------------------------------------------------------------------
def torso_w(p):
    t = smooth(.62, .88, p[:, 2])
    return {"chest": t, "hips": 1 - t}


def arm_w(sd):
    def w(p):
        t = smooth(-.86, -.67, -p[:, 2])
        return {"fore" + sd: t, "arm" + sd: 1 - t}
    return w


def leg_w(sd):
    def w(p):
        t, f = smooth(-.38, -.20, -p[:, 2]), smooth(-.155, -.055, -p[:, 2] - np.maximum(0, -p[:, 1] - .05) * -.6)
        return {"foot" + sd: f, "shin" + sd: t * (1 - f), "thigh" + sd: (1 - t) * (1 - f)}
    return w


def star_pose(v, n, w):
    """Arms out, legs apart: how the body is held while its soft light is baked, so no armpit goes black."""
    v, n = v.copy(), n.copy()
    for s, sd in ((1, "L"), (-1, "R")):
        for bones, at, deg in ((("arm", "fore"), (s * .25, 0, .99), 62), (("thigh", "shin", "foot"), (s * .145, 0, .52), 14)):
            k = sum(w.get(b + sd, np.zeros(len(v))) for b in bones)[:, None]
            R = np.array(Matrix.Rotation(math.radians(-s * deg), 3, "Y"))
            v = v + ((v - at) @ R.T + at - v) * k
            n = n * (1 - k) + (n @ R.T) * k
    head = w.get("head", np.zeros(len(v)))[:, None]
    for b in ("mouth", "pupilL", "pupilR", "lidL", "lidR", "browL", "browR"):
        head = head + w.get(b, np.zeros(len(v)))[:, None]
    return v + head * np.array([0, 0, .06]), n


def spot(at, r):
    at = np.array(at, float)
    r = np.broadcast_to(np.array(r, float), (3,))
    return lambda p: (np.linalg.norm((p - at) / r, axis=1) - 1) * r.min()


# -- skin and face -----------------------------------------------------------------------------------------------------------
def skin():
    k = C.Clay()
    k.add(BODY_BARE, .032, "A", 850, [Paint("B", spot((0, -.33, .655), (.05, .09, .05)), .05, .35)], torso_w)
    warm = [Paint("B", lambda p: NOSE(p) + .004, .055, .92),
            Paint("B", lambda p: C.mirror(ball((.462, .008, HZ - .025), (.034, .040, .058)))(p), .03, .75),
            Paint("C", C.mirror(spot((.285, -.300, HZ - .165), (.098, .11, .080))), .085, .80)]
    k.add(HEAD, .024, "A", 2350, warm, "head")
    for s, sd in ((1, "L"), (-1, "R")):
        k.add(side(ARM1, s), .0125, "A", 1250, [
            Paint("B", spot((s * .445, -.012, .385), (.09, .14, .045)), .06, .42),
            Paint("B", spot((s * .355, .07, .765), (.07, .045, .06)), .06, .35)], arm_w(sd))
        k.add(side(LEG1, s), .0125, "A", 1350, [
            Paint("B", spot((s * .195, -.285, .035), (.15, .055, .06)), .06, .45),
            Paint("B", spot((s * .160, -.09, .30), (.06, .04, .055)), .06, .38),
            Paint("B", spot((s * .171, .12, .05), (.07, .05, .06)), .06, .35)], leg_w(sd))
        # Eyelids: rolled up out of sight, pulled down by their bone to blink.
        k.dot((s * EYE, -.33, HZ + .05), (.137, .089, .158), "A", "lid" + sd, seg=16, rings=10, ghost=True)
    return k


def face():
    k = C.Clay()
    for s, sd in ((1, "L"), (-1, "R")):
        k.dot((s * EYE, -.325, HZ + .05), (.130, .085, .152), "#FFFFFF", "head", seg=22, rings=12, wet=C.GLASS)
        k.dot((s * EYE, -.402, HZ + .05), (.064, .022, .076), "#1B2433", "pupil" + sd, seg=18, rings=6, wet=.3)
        k.dot((s * EYE - .022, -.4215, HZ + .084), (.0235, .008, .026), "#FFFFFF", "pupil" + sd, seg=10, rings=4, wet=0)
        k.dot((s * EYE + .024, -.4225, HZ + .022), (.0105, .006, .0115), "#FFFFFF", "pupil" + sd, seg=8, rings=4, wet=0)
        k.pipe([((s * (EYE - .078), -.338, HZ + .246), .0135), ((s * (EYE - .02), -.342, HZ + .272), .0245), ((s * (EYE + .05), -.322, HZ + .273), .0215), ((s * (EYE + .102), -.290, HZ + .248), .009)],
               "#5A3524", "brow" + sd, sides=8, n=8, wet=.15)
    # Mouth: squashed to a smile line at rest, stretched open to yell.
    k.dot((0, -.335, HZ - .235), (.118, .052, .088), "#6E1F33", "mouth", seg=18, rings=10, wet=.3)
    k.dot((0, -.360, HZ - .278), (.070, .032, .036), "#F0788A", "mouth", seg=14, rings=8, wet=.8)
    k.pipe([((-.072, -.356, HZ - .180), .017), ((0, -.379, HZ - .174), .021), ((.072, -.356, HZ - .180), .017)], "#FFFFFF", "mouth", sides=8, n=6, wet=.8)
    return k


# -- wardrobe ----------------------------------------------------------------------------------------------------------------
def z_below(z, tilt=0.0, bow=0.0):
    """Negative above the line z (so `both(body, z_below(z))` keeps what is over it)."""
    return lambda p: z + tilt * p[:, 1] + bow * p[:, 0] ** 2 - p[:, 2]


def z_above(z, tilt=0.0, bow=0.0):
    return lambda p: p[:, 2] - (z + tilt * p[:, 1] + bow * p[:, 0] ** 2)


def garment(k, base, region, thick, color, weight, tris, voxel=.02, hem=None, hem_r=(.017, .012), wet=CLOTH, paint=()):
    """Cloth on the body: `base` grown by `thick` where region < 0. hem: colour of the rolled edge, hem_r: its half width and thickness."""
    k.shell(grow(base, thick), region, voxel, color, tris, paint, weight, wet, hem, hem_r)


def legs_of(k, z, thick, color, hem=None, flare=0.0, tris=300, wet=CLOTH, hem_r=(.017, .012)):
    """The legs of a suit, down to z."""
    for s, sd in ((1, "L"), (-1, "R")):
        loose = grow(side(limb(LEG), s), lambda p: flare * smooth(-.52, -z, -p[:, 2]))
        first = len(k.t)
        garment(k, loose, z_below(z), thick, color, leg_w(sd), tris, .02, hem, hem_r, wet)
        v = np.vstack(k.v)
        for i in range(first, len(k.t)):  # the tops of the legs are inside the seat: leave them out
            keep = v[k.t[i]][:, :, 2].min(1) < .60
            k.t[i], k.c[i], k.a[i], k.ghosts[i] = k.t[i][keep], k.c[i][keep], k.a[i][keep], k.ghosts[i][keep]


def suit_onepiece(k):
    neck = lambda p: np.sqrt((p[:, 0] / .118) ** 2 + ((p[:, 2] - 1.12) / np.where(p[:, 1] < 0, .190, .165)) ** 2) * .118 - .118
    arms = C.mirror(ball((.292, 0, 1.005), (.112, .30, .128)))
    region = lambda p: np.maximum(-neck(p), -arms(p))
    garment(k, BODY, region, .020, "A", torso_w, 1200, .018, "C", (.019, .013))
    legs_of(k, .345, .020, "A", "C")
    for z in (.875, .795):
        y = surface_y(BODY, 0, z) - .021
        k.dot((0, y, z), (.024, .013, .024), "C", torso_w, seg=12, rings=8, wet=.8)


def surface_y(f, x, z, back=False):
    """Where the front (or back) of a field is at (x, z)."""
    a, b = (0.0, .7) if back else (0.0, -.7)
    for _ in range(26):
        m = (a + b) / 2
        if f(np.array([[x, m, z]]))[0] < 0:
            a = m
        else:
            b = m
    return a


def suit_trunks(k):
    garment(k, BODY, z_above(.640, .10), .026, "A", torso_w, 800, .02, "B", (.026, .014))
    legs_of(k, .285, .034, "A", "B", .012, 340, hem_r=(.019, .013))
    y = surface_y(BODY, 0, .625) - .034
    for s in (1, -1):  # the bow
        k.pipe([((0, y - .004, .612), .011), ((s * .038, y - .018, .640), .012), ((s * .070, y - .010, .618), .012), ((s * .040, y - .014, .598), .011), ((0, y - .006, .610), .010)], "C", "hips", sides=6, n=10, wet=.2)
        k.pipe([((s * .004, y - .010, .606), .010), ((s * .026, y - .020, .565), .010), ((s * .036, y - .016, .522), .012)], "C", "hips", sides=6, n=5, wet=.2)
    k.dot((0, y - .014, .611), (.018, .014, .016), "C", "hips", seg=10, rings=6, wet=.2)


def suit_wet(k):
    panel = lambda p: .205 - np.abs(p[:, 0]) - .10 * np.abs(p[:, 2] - .74)  # contrast side panels
    garment(k, BODY, z_above(1.105), .022, "A", torso_w, 1500, .018, "B", (.026, .014), wet=.45,
            paint=[Paint("B", panel, 0.0)])
    over = grow(BODY, .024)
    line = np.array([(0, surface_y(BODY, 0, z) - .024, z) for z in np.linspace(.575, 1.03, 12)])
    k.band(line, C.gradient(over, line), "C", torso_w, .015, .008, sides=6, wet=.7)
    y = surface_y(BODY, 0, 1.0) - .030
    k.dot((0, y, .985), (.020, .012, .030), "C", "chest", seg=10, rings=6, wet=.8)
    legs_of(k, .235, .022, "A", "C", 0, 400, wet=.45)
    for s, sd in ((1, "L"), (-1, "R")):
        base = side(limb(ARM), s)
        garment(k, base, z_below(.800), .020, "B", arm_w(sd), 300, .018, "C", (.015, .011), wet=.45)


def suit_mankini(k):
    """The daft one: a tiny brief held up by two very optimistic straps."""
    garment(k, BODY, lambda p: p[:, 2] - (.555 + .9 * np.maximum(0, p[:, 0] ** 2 - .01)), .018, "A", torso_w, 600, .02, "B", (.014, .010), wet=.5)
    for s in (1, -1):
        pts = []
        for front in (True, False):
            for t in np.linspace(0, 1, 13)[:: 1 if front else -1][0 if front else 1:]:
                x, z = s * (C.lerp(.055, .150, t ** .8) if front else C.lerp(.012, .150, t)), C.lerp(.545, 1.0, t)
                pts.append((x, surface_y(BODY, x, z, not front) * (1.0 if t < 1 else 0), z if t < 1 else 1.075))
        pts = C.settle(grow(BODY, .006), np.array(pts), 4, .06)
        k.band(pts, C.gradient(BODY, pts), "A", torso_w, .027, .011, square=3, wet=.5)


CAP_LINE = lambda p: (HZ + .150 - .46 * p[:, 1] - .30 * np.maximum(0, p[:, 1]) ** 2) - p[:, 2]  # high over the brows, low at the nape


def dome(k, region, thick, color, tris=760, hem="C", hem_r=(.021, .015), wet=WET, voxel=.024, paint=(), base=HEAD0):
    garment(k, base, region, thick, color, "head", tris, voxel, hem, hem_r, wet, paint)


def hat_racer(k):
    dome(k, CAP_LINE, .022, "A")


def on_head(az, z, out=0.0):
    """A point on the head: az degrees round (-90 = the face), z above its middle. Returns point, normal."""
    a = math.radians(az)
    lo, hi = 0.0, .8
    for _ in range(26):
        m = (lo + hi) / 2
        if HEAD0(np.array([[math.cos(a) * m, math.sin(a) * m, HZ + z]]))[0] < 0:
            lo = m
        else:
            hi = m
    p = np.array([math.cos(a) * lo, math.sin(a) * lo, HZ + z])
    n = C.gradient(HEAD0, p[None])[0]
    return p + n * out, n


def hat_petal(k):
    dome(k, CAP_LINE, .022, "A")
    spots = [(a, .20) for a in range(-30, 270, 60) if a < 230] + [(a, .385) for a in range(-60, 300, 120)]
    for az, z in spots:
        flower(k, *on_head(az, z, .026), .058)
    flower(k, np.array([0, .02, HZ + .442]), np.array([0, 0, 1.0]), .062)


def flower(k, at, n, r):
    R = np.array(C.look_at(n))

    def petals(u, v):
        a = u * 2 * np.pi
        q = r * v * (1.0 + .34 * np.cos(5 * a))
        return at + np.stack([np.cos(a) * q, np.sin(a) * q, .016 * np.cos(v * np.pi * .62) + .004], 1) @ R.T
    k.sheet(petals, 20, 3, "B", "head", wet=.3, loop=True, flip=tuple(at - n))
    k.dot(at + n * .018, (r * .36, r * .36, r * .24), "C", "head", seg=9, rings=5, rot=R, wet=.4)


def hat_shark(k):
    """The enemy, worn as a hat."""
    fin = slab([(-.17, .28), (-.10, .46), (.03, .62), (.17, .735), (.225, .725), (.180, .60), (.185, .46), (.21, .28)],
               C.frame((0, .0, HZ), (0, 1, 0), (0, 0, 1)), .050, .085)
    line = lambda p: HZ + .165 - .30 * p[:, 1] - p[:, 2]
    top = blend(both(grow(HEAD0, .036), line, k=.04), fin, k=.07)
    for s in (1, -1):
        side_fin = slab([(0, -.09), (.10, -.07), (.21, .03), (.225, .075), (.12, .07), (0, .09)], C.frame((s * .365, .06, HZ + .14), (s, .15, .10), (0, 1, 0)), .026, .05)
        top = blend(top, side_fin, k=.05)
    k.add(top, .023, "A", 2300, [Paint("B", lambda p: -(line(p) + .040), 0.0)], "head", wet=.7, hide=grow(HEAD0, -.004))
    for i in range(13):
        az = 180 + 180 * (i + .5) / 13
        p, _n = on_head(az, .165 - .30 * on_head(az, .2)[0][1] * 1.0 - .0, .030)
        a = math.radians(az)
        k.turned([(.036, 0), (.031, .022), (.019, .050), (.004, .070)], "B", "head", seg=8, at=p, rot=C.look_at((math.cos(a) * .22, math.sin(a) * .22, -1)), wet=.9, squash=(1, .7))
    for s in (1, -1):
        p = np.array([s * .205, -.215, HZ + .395])
        k.dot(p, .066, "B", "head", seg=16, rings=10, wet=C.GLASS)
        k.dot(p + np.array([s * .006, -.050, .022]), (.034, .024, .036), "C", "head", seg=12, rings=6, rot=C.look_at((0, -.2, 1)), wet=.4)


def hat_duck(k):
    """A rubber duck that will not get off."""
    z = HZ + .405
    body = blend(ball((0, .02, z + .095), (.180, .225, .115)), limb([((0, .17, z + .11), .095), ((0, .255, z + .185), .050), ((0, .285, z + .235), .018)]), k=.07)
    body = blend(body, C.mirror(ball((.150, .035, z + .125), (.050, .120, .070), Matrix.Rotation(-.12, 3, "Z"))), k=.025)
    body = blend(body, ball((0, -.125, z + .265), (.118, .116, .112)), k=.045)
    body = blend(body, limb([((0, -.10, z + .375), .018), ((.004, -.075, z + .402), .013), ((0, -.045, z + .400), .006)]), k=.02)
    k.add(body, .021, "A", 1700, [], "head", wet=WET)
    beak = blend(ball((0, -.250, z + .255), (.068, .066, .019), Matrix.Rotation(-.16, 3, "X")), ball((0, -.238, z + .230), (.050, .050, .015), Matrix.Rotation(.18, 3, "X")), k=.010)
    k.add(beak, .012, "B", 300, [], "head", wet=.7)
    for s in (1, -1):
        k.dot((s * .066, -.203, z + .305), (.021, .017, .026), "C", "head", seg=10, rings=6, wet=C.GLASS)


def hat_bucket(k):
    """Soft cotton: a band, a drooping brim with a coloured edge, a button on top."""
    b = HZ + .228  # clear of the brows and the goggles
    prof = [(.385, b + .005), (.470, b - .022), (.540, b - .058), (.562, b - .056), (.560, b - .034), (.525, b - .002), (.470, b + .030), (.425, b + .055),
            (.415, b + .068), (.402, b + .128), (.392, b + .140), (.372, b + .200), (.345, b + .262), (.322, b + .292), (.285, b + .312), (.15, b + .322), (.001, b + .324)]
    cols = ["A", "A", "C", "C", "C", "A", "A", "A", "B", "A", "A", "A", "A", "A", "A", "A"]
    k.turned(prof, cols, "head", seg=30, wet=CLOTH, squash=(1, .95))
    k.dot((0, 0, b + .328), (.034, .034, .018), "B", "head", seg=9, rings=5, wet=.3)


def hat_tuft(k):
    """No hat: three brave hairs."""
    for x, lean, h in ((-.045, -.11, .15), (0, .025, .215), (.045, .125, .16)):
        k.pipe([((x, 0, HZ + .385), .0185), ((x + lean * .25, .01, HZ + .40 + h * .55), .0165), ((x + lean, -.02, HZ + .40 + h), .012), ((x + lean * 1.65, -.06, HZ + .39 + h * .82), .005)], "A", "head", sides=8, n=12, wet=.25)


def strap(k, z=.045, color="B", height=.030):
    """Round the back of the head from one lens to the other, over the ears, so nothing crosses the eyes."""
    a = np.radians(np.linspace(-40, 220, 40))
    up = smooth(-40, 5, 90 - np.abs(np.degrees(a) - 90))
    pts = np.stack([np.cos(a) * .42, np.sin(a) * .39, HZ + z + .070 * up], 1)
    f = grow(HEAD0, lambda p: .010 + .026 * smooth(-.02, .06, CAP_LINE(p) * -1))  # lies over the cap at the back
    pts = C.settle(f, pts, 6, .05)
    k.band(pts, C.gradient(HEAD0, pts), color, "head", height, .013, sides=8, square=3.2, wet=.45)


def eyes_goggles(k):
    strap(k)
    R = Matrix.Rotation(math.pi / 2, 3, "X")
    f = None
    for s in (1, -1):
        yaw = Matrix.Rotation(s * .16, 3, "Z") @ R
        g = ring((s * EYE, -.366, HZ + .05), (.134, .155), .031, yaw, 1.32)
        lug = limb([((s * (EYE + .118), -.352, HZ + .052), .034), ((s * (EYE + .188), -.262, HZ + .040), .024)], flat=1.0)
        g = blend(g, lug, k=.04)
        f = g if f is None else blend(f, g, k=.02)
    f = blend(f, limb([((-.035, -.402, HZ + .075), .019), ((0, -.412, HZ + .083), .018), ((.035, -.402, HZ + .075), .019)]), k=.03)
    k.add(f, .012, "A", 1150, [], "head", wet=WET)


def eyes_mask(k):
    """A diver's mask, with a snorkel up the side."""
    strap(k, height=.046)
    line = [(0, .165), (.17, .188), (.290, .125), (.305, -.02), (.225, -.108), (.095, -.098), (0, -.035), (-.095, -.098), (-.225, -.108), (-.305, -.02), (-.290, .125), (-.17, .188)]
    pts = C.curve(line, 48, closed=True)
    p3 = np.array([(x, -.434 + (x / .3) ** 2 * .092, HZ + .055 + y) for x, y in pts])

    def frame_(p):
        best = np.full(len(p), 1e9)
        for a, b in zip(p3, np.roll(p3, -1, 0)):
            d = b - a
            t = np.clip(((p - a) @ d) / (d @ d), 0, 1)
            q = p - a - t[:, None] * d
            q[:, 1] *= .62  # deep, like a skirt
            best = np.minimum(best, np.linalg.norm(q, axis=1))
        return best - .031
    k.add(frame_, .0185, "A", 1700, [], "head", wet=WET, box_=((-.6, -.7, 1.1), (.6, 0, 1.9)))
    k.pipe([((.055, -.405, HZ - .245), .024), ((.13, -.425, HZ - .262), .027), ((.25, -.390, HZ - .262), .030), ((.40, -.265, HZ - .20), .032), ((.482, -.06, HZ - .02), .033), ((.492, .0, HZ + .22), .033), ((.478, .02, HZ + .52), .033)],
           lambda t: "C" if t < .13 or t > .91 else "A", "head", sides=10, n=30, wet=WET)
    k.dot((.478, .02, HZ + .545), (.040, .040, .030), "C", "head", seg=12, rings=6, wet=WET)


def eyes_stars(k):
    """Film-star shades. They have never been in water before."""
    f, holes = None, None
    for s in (1, -1):
        out = [(math.cos(math.pi / 2 + i * math.pi / 5) * (.238 if i % 2 == 0 else .125), math.sin(math.pi / 2 + i * math.pi / 5) * (.238 if i % 2 == 0 else .125)) for i in range(10)]
        M = Matrix.Translation((s * .166, -.420, HZ + .05)) @ Matrix.Rotation(s * .28, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "X")
        g = grow(slab(out, M, .012, .014, smooth_n=0), .018)
        f = g if f is None else blend(f, g, k=.02)
        inner = C.flat2(np.array(out) * .66)
        inv = np.linalg.inv(np.array(M))
        h = lambda p, inv=inv, inner=inner: inner(*(p @ inv[:3, :3].T + inv[:3, 3])[:, :2].T) - .012
        holes = h if holes is None else (lambda p, a=holes, b=h: np.minimum(a(p), b(p)))
        k.pipe([((s * .325, -.375, HZ + .085), .021), ((s * .425, -.24, HZ + .075), .022), ((s * .458, -.08, HZ + .060), .022), ((s * .462, .07, HZ + .035), .020)], "A", "head", sides=8, n=9, wet=WET)
    front = lambda p: np.maximum(holes(p), p[:, 1] + .36)
    k.add(f, .0165, "A", 2100, [Paint("B", front, 0.0, wet=C.GLASS)], "head", wet=WET)


def whiskers(parts, grooves, k=.05):
    """Hair as clay: fat locks melted together, with a few comb lines."""
    f = blend(*parts, k=k)
    for g in grooves:
        f = carve(f, g, k=.018)
    return f


def moustache():
    parts, lines = [], []
    for s in (1, -1):
        parts.append(limb([((s * .018, -.424, HZ - .165), .040), ((s * .085, -.422, HZ - .192), .052), ((s * .165, -.388, HZ - .196), .043), ((s * .232, -.342, HZ - .158), .026), ((s * .258, -.318, HZ - .108), .013), ((s * .240, -.316, HZ - .078), .006)], n=26))
        for a, b in ((.018, .0), (-.020, .006)):
            lines.append(limb([((s * .035, -.476 + b, HZ - .172 + a), .005), ((s * .10, -.480 + b, HZ - .200 + a), .009), ((s * .175, -.438, HZ - .203 + a * .8), .007), ((s * .235, -.375, HZ - .160 + a * .4), .003)], n=14))
    return whiskers(parts, lines, .022)


def face_moustache(k):
    k.add(moustache(), .009, "A", 900, [], "head", wet=.28)


def face_beard(k):
    """A sea captain's beard, from ear to ear."""
    parts, lines = [], []
    n = 9
    for i in range(n):
        a = math.pi * (1.0 + (i + .5) / n)
        low = abs(math.sin(a))
        p, _q = on_head(math.degrees(a), -.215, 0)
        parts.append(limb([((p[0] * 1.0, p[1] * 1.0, HZ - .155 - low * .06), .070), ((p[0] * 1.03, p[1] * 1.05, HZ - .27 - low * .10), .080), ((p[0] * .93, p[1] * .98, HZ - .355 - low * .135), .040)], n=10))
    f = blend(*parts, k=.035)
    k.add(carve(f, ball((0, -.36, HZ - .215), (.150, .20, .085)), k=.04), .0235, "A", 2300, [], "head", wet=.2, hide=grow(HEAD0, -.01))
    face_moustache(k)


def arms_floaties(k):
    for s, sd in ((1, "L"), (-1, "R")):
        d = (Vector((s * .338, 0, .815)) - Vector((s * .293, 0, .905))).normalized()
        rot = Vector((0, 0, 1)).rotation_difference(d).to_matrix()
        at = np.array([s * .307, 0, .877])
        dd = np.array(d)
        f = blend(ring(at - dd * .036, .104, .050, rot), ring(at + dd * .040, .102, .048, rot), k=.012)
        f = blend(f, limb([(at + np.array([s * .13, -.02, .035]) - dd * .02, .016), (at + np.array([s * .172, -.03, .05]) - dd * .02, .014)], n=2), k=.015)
        k.add(f, .020, "A", 900, [Paint("B", lambda p, at=at, dd=dd: -((p - at) @ dd - .002), 0.0)], "arm" + sd, wet=WET)


def feet_flippers(k):
    for s, sd in ((1, "L"), (-1, "R")):
        x = .182
        out = [(-.085, .02), (-.100, -.16), (-.150, -.40), (-.188, -.615), (-.135, -.655), (-.06, -.640), (0, -.672), (.06, -.640), (.135, -.655), (.188, -.615), (.150, -.40), (.100, -.16), (.085, .02)]
        blade = slab(out, Matrix.Translation((x, 0, .040)), .018, .03)
        w = lambda p, sd=sd: {"foot" + sd: np.ones(len(p))}
        for dx in (-.085, 0, .085):
            k.pipe([((s * (x + dx * .60), -.16, .064), .020), ((s * (x + dx * 1.35), -.40, .056), .016), ((s * (x + dx * 1.75), -.59, .050), .010)], "B", w, sides=6, n=6, wet=.7)
        shoe = both(grow(LEG1, .021), lambda p: np.maximum(p[:, 2] - (.105 - .20 * p[:, 1]), -.205 - p[:, 1]), k=.02)
        f = blend(shoe, blade, k=.05)
        k.add(side(f, s), .0185, "A", 950, [Paint("B", side(lambda p: np.maximum(-(p[:, 2] - (.105 - .20 * p[:, 1]) + .022), p[:, 1] * 0 - 1), s), 0.0)], w, wet=.7, hide=grow(side(LEG1, s), -.004))


def shark_fin(at, u, v, size, thick=.05, rim=.09):
    q = [(-.20, -.04), (-.12, .16), (.02, .34), (.17, .47), (.225, .46), (.175, .32), (.18, .14), (.22, -.04)]
    return slab([(x * size, y * size) for x, y in q], C.frame(at, u, v), thick, rim)


def suit_shark(k):
    """Open Wide, Mike's pick of three: a cosy shark onesie. Its hood (hat_hood) is up unless they wear a hat. A blue, B cream, C gum."""
    white = lambda p: np.maximum((np.hypot(p[:, 0] / .175, (p[:, 2] - .72) / .36) - 1) * .175, p[:, 1] + .06)
    garment(k, BODY, z_above(1.10), .034, "A", torso_w, 2300, .016, "B", (.030, .020), wet=.25, paint=[Paint("B", white, 0.0)])
    legs_of(k, .15, .040, "A", "B", .010, 460, wet=.25, hem_r=(.024, .016))
    for s, sd in ((1, "L"), (-1, "R")):
        garment(k, side(limb(ARM), s), z_below(.600), .030, "A", arm_w(sd), 420, .018, "B", (.022, .015), wet=.25)
        f = slab([(-.07, .06), (.0, .16), (.10, .27), (.145, .26), (.13, .12), (.07, -.03)], C.frame((s * .37, .05, .80), (0, .55, -.83), (s * .55, .75, .35)), .020, .04)
        k.add(f, .018, "A", 200, [], "fore" + sd, wet=.25, box_=((-1, -.6, .3), (1, .8, 1.4)))
    tail = blend(limb([((0, .20, .52), .15), ((0, .46, .54), .10), ((0, .64, .62), .055)]),
                 slab([(-.05, -.02), (.02, .20), (.12, .34), (.17, .33), (.12, .15), (.10, .02), (.13, -.12), (.17, -.24), (.12, -.25), (.02, -.14)],
                      C.frame((0, .63, .62), (0, 1, 0), (0, 0, 1)), .03, .06), k=.06)
    k.add(tail, .022, "A", 600, [], "hips", wet=.25)


def hat_hood(k):
    """The hood of suit_shark: a shark with its mouth wide open, and their face in it. Painted in the suit's colours; black = pupils."""
    opening = ball((0, -.44, HZ - .015), (.410, .42, .375))
    f = blend(grow(HEAD0, .075), ball((0, -.25, HZ + .40), (.33, .38, .15)), k=.12)
    f = carve(blend(f, shark_fin((0, .10, HZ + .32), (0, 1, 0), (0, 0, 1), .95), k=.06), opening, k=.03)
    jaw = lambda p: p[:, 2] - (HZ - .16) + .55 * np.maximum(0, p[:, 1] + .1)
    k.add(f, .022, "A", 3000, [Paint("B", jaw, 0.0), Paint("C", lambda p: opening(p) - .035, 0.0)], "head", wet=.3, hide=grow(HEAD0, -.004), box_=((-.8, -.9, .9), (.8, .8, 2.5)))

    def tooth(at, d, r):
        k.turned([(r, -.01), (r * .85, r * .6), (r * .5, r * 1.35), (r * .10, r * 1.9)], "B", "head", seg=8, at=at, rot=C.look_at(d), wet=.9, squash=(1, .6))
    for i in range(11):
        q = math.radians(22 + 136 * i / 10)
        x = math.cos(q) * .365
        tooth((x, -.42 - .15 * math.sin(q) ** 2, HZ + math.sin(q) * .335), (-x * .35, -.12, -1), .036)
    for i in range(7):
        q = math.radians(-150 + 120 * i / 6)
        x = math.cos(q) * .365
        tooth((x, -.375, HZ - .015 + math.sin(q) * .345), (-x * .3, -.10, 1), .032)
    for s in (1, -1):
        k.dot((s * .300, -.20, HZ + .46), .088, "B", "head", seg=16, rings=10, wet=C.GLASS)
        k.dot((s * .309, -.263, HZ + .486), (.046, .032, .048), "#000000", "head", seg=12, rings=6, wet=.4)


ITEMS = {f.__name__: f for f in (suit_shark, hat_hood, suit_onepiece, suit_trunks, suit_wet, suit_mankini, hat_racer, hat_petal, hat_shark, hat_duck, hat_bucket, hat_tuft,
                                 eyes_goggles, eyes_mask, eyes_stars, face_moustache, face_beard, arms_floaties, feet_flippers)}


# -- the loose props -----------------------------------------------------------------------------------------------------------
def tube():
    k = C.Clay()

    def ring_(u, v):
        a, b = u * 2 * np.pi, v * 2 * np.pi
        q = .47 + .185 * np.cos(b)
        return np.stack([np.cos(a) * q, np.sin(a) * q, .185 * np.sin(b)], 1)
    k.sheet(ring_, 32, 13, lambda u, v: "B" if abs((u * 360 + 45) % 90 - 45) < 22.5 else "A", None, wet=WET, loop=True)  # four wide bands
    for i in range(4):  # the grab line, held at each band
        a0 = math.radians(45 + 90 * i)
        pts = []
        for j in range(7):
            a = a0 + math.radians(90) * j / 6
            r = .66 + .045 * math.sin(math.pi * j / 6)
            pts.append(((math.cos(a) * r, math.sin(a) * r, .02), .017))
        k.pipe(pts, "C", None, sides=5, n=9, wet=.2)
    return k


def board():
    k = C.Clay()
    half = [(.0, 1.60), (.13, 1.47), (.26, 1.20), (.375, .75), (.43, .1), (.40, -.55), (.30, -1.02), (.19, -1.20), (0, -1.16)]
    out = half + [(-x, y) for x, y in reversed(half[1:-1])]
    rocker = lambda u, v: .055 * np.clip((v - .7) / .9, 0, 1) ** 2
    f = slab(out, Matrix.Identity(4), .068, .115, bend=rocker)
    edge = C.flat2(C.curve(out, 72, closed=True))
    stripe = lambda p: np.abs(p[:, 0]) - .034
    chev = lambda p: np.abs((p[:, 1] - .62 + .40 * np.abs(p[:, 0]))) - .052
    chev2 = lambda p: np.abs((p[:, 1] - .84 + .40 * np.abs(p[:, 0]))) - .052
    top = lambda q: (lambda p: np.maximum(q(p), .0 - p[:, 2]))
    k.add(f, .050, "A", 1000, [Paint("B", top(stripe), 0.0), Paint("C", top(chev), 0.0), Paint("C", top(chev2), 0.0),
                               Paint("B", lambda p: np.minimum(p[:, 2] - .004, -(edge(p[:, 0], p[:, 1]) + .040)), 0.0)], None, wet=WET, box_=((-.7, -1.5, -.3), (.7, 1.9, .4)))
    for s in (0, 1, -1):  # three fins under the tail
        k.add(slab([(-.10, 0), (.06, 0), (.0, -.14), (-.07, -.19), (-.12, -.17)], C.frame((s * .17, -.92 + abs(s) * .14, -.05), (0, 1, 0), (0, 0, 1)), .016, .03), .022, "C", 150, [], None, wet=.6)
    return k


def build_body():
    S.reset_scene()
    sk, fc = skin(), face()
    meshes = [sk.finish("Skin", around=[fc], pose=star_pose, shade=.62), fc.finish("Face", around=[sk], pose=star_pose, shade=.30)]
    props = [tube().finish("Tube", shade=.5), board().finish("Board", shade=.5)]
    for p in props:
        p.vertex_groups.clear()
    export_glb("swimmer", [L.skeleton("Rig", BONES, meshes)] + meshes + props)


def build_item(name):
    S.reset_scene()
    k = C.Clay()
    ITEMS[name](k)
    item = k.finish("Item", shade=.55, around=[skin()], pose=star_pose)
    export_glb("cosmetics/" + name, [L.skeleton("Rig", BONES, [item]), item])


if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["body"] + list(ITEMS)
    for name in want:
        build_body() if name == "body" else build_item(name)
