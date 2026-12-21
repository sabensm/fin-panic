"""The swimmer and the wardrobe: a round, goofy bather whose skin, suit, hat, eyewear, face, arms and feet all swap.

Run: blender -b --factory-startup -P art/source/scripts/build_swimmer.py [-- item ...]
Writes art/export/swimmer.glb (Skin + Face on the rig, and the loose props Tube and Board) and one GLB per wardrobe
piece in art/export/cosmetics/<slot>_<id>.glb: a mesh called Item on the same rig, so the game can hang it on the
swimmer's own skeleton. Pieces are painted in zones A, B, C; scripts/cosmetics.gd gives each look its colours and print.

To add a piece: write a function in ITEMS that adds shapes to a Sculpt, run this, add a line to scripts/cosmetics.gd.
Stands at the origin, 1.9 m tall, faces the camera (-Y here, +Z in Godot).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Matrix, Vector  # noqa: E402

import lib_character as L  # noqa: E402
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402

smooth, lerp = L.smooth, L.lerp
HZ = 1.45  # middle of the head
EYE = 0.142  # eye spacing
ROT_X = Matrix.Rotation(math.pi / 2, 3, "X")  # lays a ring flat against the face

BONES = [("root", None, (0, 0, 0)), ("hips", "root", (0, 0, .56)), ("chest", "hips", (0, 0, .76)), ("head", "chest", (0, 0, 1.08)),
         ("mouth", "head", (0, -.36, HZ - .235))]
for s, side in ((1, "L"), (-1, "R")):
    BONES += [("arm" + side, "chest", (s * .25, 0, .99)), ("fore" + side, "arm" + side, (s * .36, 0, .77)),
              ("thigh" + side, "hips", (s * .145, 0, .52)), ("shin" + side, "thigh" + side, (s * .165, 0, .29)), ("foot" + side, "shin" + side, (s * .17, .02, .09)),
              ("pupil" + side, "head", (s * EYE, -.40, HZ + .05)), ("lid" + side, "head", (s * EYE, -.36, HZ + .20)), ("brow" + side, "head", (s * EYE, -.37, HZ + .25))]


# -- the body's outline, so clothes can follow it
TORSO = [(.40, .17, .15, 0), (.47, .245, .215, -.005), (.58, .295, .275, -.02), (.70, .30, .285, -.025), (.84, .265, .23, -.01), (.96, .235, .175, 0), (1.05, .19, .14, 0), (1.12, .13, .12, 0)]
HEAD = [(-.40, .18, .17), (-.33, .315, .295), (-.20, .405, .375), (-.05, .425, .39), (.10, .41, .38), (.22, .36, .335), (.31, .275, .255), (.365, .18, .168), (.39, .08, .075)]


def prof(table, z):
    if z <= table[0][0]:
        return table[0][1:]
    for a, b in zip(table, table[1:]):
        if z <= b[0]:
            t = (z - a[0]) / (b[0] - a[0])
            return tuple(lerp(p, q, t) for p, q in zip(a[1:], b[1:]))
    return table[-1][1:]


def torso_w(p):
    t = smooth(.62, .88, p.z)
    return {"chest": t, "hips": 1 - t}


def arm_w(side):
    def w(p):
        t = smooth(.85, .69, p.z)
        return {"fore" + side: t, "arm" + side: 1 - t}
    return w


def leg_w(side):
    def w(p):
        t, f = smooth(.36, .22, p.z), smooth(.13, .06, p.z)
        return {"foot" + side: f, "shin" + side: t * (1 - f), "thigh" + side: (1 - t) * (1 - f)}
    return w


def torso(k, z0, z1, grow, color, crisp=True, steps=6, levels=2):
    zs = [lerp(z0, z1, i / steps) for i in range(steps + 1)]
    pts = []
    for z in zs:
        rx, ry, y = prof(TORSO, z)
        pts.append(((0, y, z), (rx + grow, ry + grow)))
    return k.tube(pts, color, torso_w, sides=8, levels=levels, crisp=crisp, up=(1, 0, 0))


ARM = [((.215, 0, 1.0), .09), ((.27, 0, .95), .088), ((.32, 0, .85), .076), ((.36, 0, .77), .070), ((.395, -.005, .68), .066), ((.42, -.01, .59), .062)]
LEG = [((.135, 0, .56), .145), ((.147, 0, .46), .130), ((.158, 0, .37), .104), ((.165, 0, .29), .092), ((.169, .01, .20), .082), ((.17, .02, .10), .076)]


def limb(k, table, s, a, b, grow, color, weight, crisp=True, levels=1):
    """Part of an arm or a leg, from station a to b (floats), fattened by grow."""
    pts, n = [], max(2, int(round((b - a) * 1.5)) + 1)
    for i in range(n):
        u = lerp(a, b, i / (n - 1))
        j = min(int(u), len(table) - 2)
        p, q = table[j], table[j + 1]
        t = u - j
        c = Vector(p[0]).lerp(Vector(q[0]), t)
        pts.append(((c.x * s, c.y, c.z), lerp(p[1], q[1], t) + grow))
    k.tube(pts, color, weight, sides=8, levels=levels, crisp=crisp, up=(1, 0, 0))


def dome(k, z0, grow, color, top=.42, crisp=True, levels=2, sides=12):
    """Something pulled over the top of the head from z0 up."""
    rows = []
    for i in range(8):  # an even curve over the crown, so the outline is round from every side
        z = lerp(z0, .385, 1 - (1 - i / 7) ** 1.6)
        rows.append(((0, 0, HZ + z), (prof(HEAD, z)[0] + grow, prof(HEAD, z)[1] + grow)))
    rows += [((0, 0, HZ + top), (.075, .07)), ((0, 0, HZ + top + .004), (.012, .012))]
    if crisp:
        rows.insert(1, ((0, 0, HZ + z0 + .006), rows[0][1]))
    k.tube(rows, color, "head", sides=sides, levels=levels, up=(1, 0, 0))


def hoop(k, z, grow, height, thick, color, seg=28, tilt=0.0):
    rx, ry = prof(HEAD, z)
    k.ring((0, 0, HZ + z), (rx + grow, ry + grow), (thick, height), color, "head", seg=seg, tube=8, rot=Matrix.Rotation(tilt, 3, "X"))


# -- skin and face
def skin():
    k = L.Sculpt(seed=1)
    k.tube([((0, y, z), (rx, ry)) for z, rx, ry, y in TORSO], "A", torso_w, sides=8, levels=2, up=(1, 0, 0))
    k.tube([((0, 0, HZ + z), (rx, ry)) for z, rx, ry in HEAD], "A", "head", sides=8, levels=2, up=(1, 0, 0))
    k.ball((0, -.43, HZ - .085), (.088, .085, .075), "B", "head", seg=22, rings=14)
    for s, side in ((1, "L"), (-1, "R")):
        limb(k, ARM, s, 0, 5, 0, "A", arm_w(side), crisp=False)
        fore = "fore" + side
        # A mitten hand: palm, a run of round fingertips, a thumb.
        k.ball((s * .435, -.012, .505), (.062, .088, .092), "A", fore, seg=12, rings=8)
        for i, dy in enumerate((-.055, -.012, .031)):
            k.ball((s * .440, dy, .425 + abs(i - 1) * .012), (.036, .030, .045), "A", fore, seg=8, rings=6)
        k.tube([((s * .425, -.07, .53), .034), ((s * .420, -.125, .50), .033), ((s * .418, -.145, .455), .028)], "A", fore, sides=6)
        limb(k, LEG, s, 0, 5, 0, "A", leg_w(side), crisp=False)
        # Big happy feet with five toes.
        foot = "foot" + side
        k.tube([((s * .17, .085, .055), (.066, .055)), ((s * .172, .02, .066), (.082, .066)), ((s * .180, -.12, .055), (.103, .052)), ((s * .186, -.225, .044), (.108, .042))],
               "A", foot, sides=8, levels=1, up=(1, 0, 0))
        for i in range(5):
            r = .046 - i * .0055
            k.ball((s * (.108 + i * .044), -.268 + abs(i - 1) * .012, .04), (r * .9, r * 1.1, r), "A", foot, seg=8, rings=6)
        k.ball((s * .425, .03, HZ - .02), (.045, .078, .098), "A", "head", seg=12, rings=8)
        k.ball((s * .452, .012, HZ - .02), (.028, .045, .062), "B", "head", seg=10, rings=6)
        # Cheeks
        k.ball((s * .275, -.268, HZ - .165), (.072, .032, .052), "C", "head", seg=18, rings=8, rot=Matrix.Rotation(s * .75, 3, "Z"))
        # Eyelids: rolled up out of sight, pulled down by their bone to blink.
        k.ball((s * EYE, -.33, HZ + .05), (.138, .088, .160), "A", "lid" + side, seg=14, rings=10)
    return k


def face():
    k = L.Sculpt(seed=2)
    for s, side in ((1, "L"), (-1, "R")):
        k.ball((s * EYE, -.325, HZ + .05), (.130, .085, .152), "#FFFFFF", "head", seg=26, rings=16)
        k.ball((s * EYE, -.400, HZ + .05), (.060, .022, .070), "#1B2433", "pupil" + side, seg=22, rings=8)
        k.ball((s * EYE - .020, -.420, HZ + .080), (.021, .009, .023), "#FFFFFF", "pupil" + side, seg=12, rings=6)
        k.tube([((s * (EYE - .085), -.375, HZ + .245), .016), ((s * EYE, -.375, HZ + .275), .026), ((s * (EYE + .095), -.33, HZ + .250), .015)], "#5A3524", "brow" + side, sides=6)
    # Mouth: squashed to a smile line at rest, stretched open to yell.
    k.ball((0, -.335, HZ - .235), (.115, .045, .085), "#6E1F33", "mouth", seg=16, rings=10)
    k.ball((0, -.358, HZ - .275), (.066, .030, .036), "#F0788A", "mouth", seg=12, rings=6)
    k.tube([((-.075, -.352, HZ - .178), (.018, .020)), ((0, -.372, HZ - .172), (.022, .020)), ((.075, -.352, HZ - .178), (.018, .020))], "#FFFFFF", "mouth", sides=6)
    return k


# -- wardrobe
def suit_onepiece(k):
    torso(k, .405, 1.005, .020, "A", steps=7)
    torso(k, .980, 1.025, .038, "C", steps=2, levels=1)
    for s, side in ((1, "L"), (-1, "R")):
        limb(k, LEG, s, .05, 1.9, .020, "A", leg_w(side))
        limb(k, LEG, s, 1.75, 2.1, .030, "C", leg_w(side))
        k.tube([((s * .125, -.155, .97), (.040, .016)), ((s * .13, -.135, 1.07), (.040, .016)), ((s * .13, 0, 1.115), (.040, .016)), ((s * .13, .135, 1.07), (.040, .016)), ((s * .125, .155, .97), (.040, .016))],
               "C", "chest", sides=6, up=(1, 0, 0))
    for z in (.93, .84):
        k.ball((0, prof(TORSO, z)[2] - prof(TORSO, z)[1] - .02, z), (.022, .014, .022), "C", torso_w, seg=10, rings=6)


def suit_trunks(k):
    torso(k, .405, .63, .024, "A", steps=4)
    torso(k, .605, .665, .034, "B", steps=2, levels=1)
    for s, side in ((1, "L"), (-1, "R")):
        limb(k, LEG, s, .05, 2.35, .034, "A", leg_w(side))
        limb(k, LEG, s, 2.2, 2.5, .043, "B", leg_w(side))
        k.tube([((s * .012, -.335, .635), .012), ((s * .055, -.352, .600), .012), ((s * .045, -.350, .545), .012)], "C", "hips", sides=6)
    k.ball((0, -.338, .637), (.022, .016, .018), "C", "hips", seg=8, rings=6)


def suit_wet(k):
    torso(k, .405, 1.06, .020, "A", steps=7)
    k.tube([((0, 0, 1.03), (.205, .165)), ((0, 0, 1.10), (.175, .155))], "B", "chest", sides=8, levels=1, crisp=True, up=(1, 0, 0))
    k.tube([((0, -.225, 1.0), (.014, .02)), ((0, -.262, .84), (.014, .02)), ((0, -.337, .70), (.014, .02)), ((0, -.330, .58), (.014, .02))], "C", torso_w, sides=6, up=(1, 0, 0))
    for s, side in ((1, "L"), (-1, "R")):
        limb(k, ARM, s, 0, 2.4, .018, "B", arm_w(side))
        limb(k, ARM, s, 2.3, 2.55, .026, "C", arm_w(side))
        limb(k, LEG, s, .05, 2.6, .020, "A", leg_w(side))
        limb(k, LEG, s, 2.5, 2.75, .028, "C", leg_w(side))


def suit_mankini(k):
    """The daft one: a tiny brief held up by two very optimistic straps."""
    torso(k, .405, .56, .020, "A", steps=3)
    for s in (1, -1):
        pts = []
        for z, x in ((.53, .05), (.66, .085), (.80, .115), (.92, .135), (1.04, .145)):
            rx, ry, y = prof(TORSO, z)
            pts.append(((s * x, y - ry * math.sqrt(max(0, 1 - (x / rx) ** 2)) - .012, z), (.034, .014)))
        back = []
        for z, x in ((1.04, .145), (.92, .12), (.80, .08), (.66, .045), (.53, .02)):
            rx, ry, y = prof(TORSO, z)
            back.append(((s * x, y + ry * math.sqrt(max(0, 1 - (x / rx) ** 2)) + .012, z), (.034, .014)))
        k.tube(pts + [((s * .148, 0, 1.105), (.034, .014))] + back, "A", torso_w, sides=6, up=(1, 0, 0))


def hat_racer(k):
    dome(k, .175, .038, "A")
    hoop(k, .175, .036, .024, .016, "C", tilt=0)


def hat_petal(k):
    dome(k, .175, .036, "A")
    hoop(k, .175, .036, .030, .022, "C")
    spots = [(a, .255) for a in range(20, 380, 60)] + [(a, .345) for a in range(50, 410, 90)] + [(0, .405)]
    for i, (deg, z) in enumerate(spots):
        a = math.radians(deg)
        rx, ry = prof(HEAD, z)
        at = Vector((math.cos(a) * (rx + .03), math.sin(a) * (ry + .03), HZ + z)) if z < .4 else Vector((0, 0, HZ + .425))
        up = Vector((math.cos(a) * (1.1 if z < .3 else .7), math.sin(a) * (1.1 if z < .3 else .7), .8)) if z < .4 else Vector((0, 0, 1))
        rot = Vector((0, 0, 1)).rotation_difference(up.normalized()).to_matrix()
        for p in range(5):
            b = 2 * math.pi * p / 5
            k.ball(at + rot @ Vector((math.cos(b) * .052, math.sin(b) * .052, .004)), (.044, .044, .022), "B", "head", seg=8, rings=5, rot=rot)
        k.ball(at + rot @ Vector((0, 0, .016)), (.030, .030, .022), "C", "head", seg=8, rings=5, rot=rot)


def hat_shark(k):
    """The enemy, worn as a hat."""
    dome(k, .17, .042, "A")
    k.fin([(.02, .30, .36, .13), (.05, .42, .31, .12), (.10, .56, .21, .09), (.155, .665, .11, .06), (.18, .70, .05, .03)],
          Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, HZ), (0, 0, 0, 1))), "A", "head")
    hoop(k, .170, .036, .034, .022, "B")
    for i in range(13):
        a = math.pi * (1.0 + (i + .5) / 13)
        rx, ry = prof(HEAD, .155)
        k.peg((math.cos(a) * (rx + .045), math.sin(a) * (ry + .045), HZ + .160), (math.cos(a) * .25, math.sin(a) * .25, -1), .034, .075, "B", "head", seg=6)
    for s in (1, -1):
        k.ball((s * .245, -.215, HZ + .315), (.064, .064, .070), "B", "head", seg=12, rings=8)
        k.ball((s * .262, -.262, HZ + .330), (.030, .026, .034), "C", "head", seg=10, rings=6)
        k.fin([(0, 0, .20, .07), (-.03, .10, .16, .06), (-.07, .20, .08, .035)], Matrix.Translation((s * .40, .04, HZ + .20)) @ Matrix.Rotation(s * 1.25, 4, "Y") @ Matrix(((0, 0, 1, 0), (-1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1))), "A", "head")


def hat_duck(k):
    """A rubber duck that will not get off."""
    z = HZ + .43
    k.plate([(0, -.22), (.13, -.17), (.19, 0), (.155, .16), (0, .24), (-.155, .16), (-.19, 0), (-.13, -.17)], [(z - .06, .55, "A"), (z + .0, 1.0, "A"), (z + .10, 1.0, "A"), (z + .17, .55, "A")], "A", "head")
    k.tube([((0, .17, z + .10), (.09, .05)), ((0, .26, z + .17), (.06, .035)), ((0, .30, z + .22), (.03, .02))], "A", "head", sides=8, up=(1, 0, 0))
    k.ball((0, -.13, z + .24), (.115, .115, .11), "A", "head", seg=16, rings=10)
    k.ball((0, -.255, z + .215), (.062, .062, .020), "B", "head", seg=12, rings=6)
    k.ball((0, -.245, z + .190), (.048, .050, .016), "B", "head", seg=12, rings=6)
    for s in (1, -1):
        k.ball((s * .06, -.215, z + .285), (.020, .016, .024), "C", "head", seg=8, rings=6)
        k.ball((s * .175, .03, z + .075), (.035, .11, .065), "A", "head", seg=12, rings=8)


def hat_bucket(k):
    k.tube([((0, 0, HZ + .16), (.50, .47)), ((0, 0, HZ + .175), (.52, .49)), ((0, 0, HZ + .22), (.445, .415)), ((0, 0, HZ + .25), (.405, .375)), ((0, 0, HZ + .40), (.33, .305)), ((0, 0, HZ + .455), (.29, .27)), ((0, 0, HZ + .465), (.10, .09))],
           ["A", "A", "A", "B", "A", "A"], "head", sides=10, levels=2, up=(1, 0, 0))


def hat_tuft(k):
    """No hat: three brave hairs."""
    for x, lean, h in ((-.05, -.10, .13), (0, .02, .19), (.05, .12, .14)):
        k.tube([((x, 0, HZ + .375), .017), ((x + lean * .3, .01, HZ + .375 + h * .6), .015), ((x + lean, -.02, HZ + .375 + h), .012), ((x + lean * 1.6, -.06, HZ + .36 + h * .85), .008)], "A", "head", sides=6)


def strap(k, z=.05, color="B", height=.030):
    """Round the back of the head from one lens to the other, so nothing crosses the eyes."""
    rx, ry = prof(HEAD, z)
    pts = []
    for i in range(17):
        a = math.radians(L.lerp(-52, 232, i / 16))
        pts.append(((math.cos(a) * (rx + .012), math.sin(a) * (ry + .012), HZ + z), (height, .016)))
    k.tube(pts, color, "head", sides=6, levels=1, up=(0, 0, 1))


def eyes_goggles(k):
    strap(k)
    for s in (1, -1):
        k.ring((s * EYE, -.372, HZ + .05), (.133, .153), (.030, .036), "A", "head", seg=32, tube=10, rot=ROT_X)
    k.tube([((-.03, -.405, HZ + .06), .016), ((.03, -.405, HZ + .06), .016)], "A", "head", sides=6)


def eyes_mask(k):
    """A diver's mask, with a snorkel up the side."""
    strap(k, height=.045)
    outline = [(0, .165), (.17, .185), (.285, .12), (.30, -.02), (.22, -.105), (.09, -.10), (0, -.045), (-.09, -.10), (-.22, -.105), (-.30, -.02), (-.285, .12), (-.17, .185)]
    pts = L.spline([(x, y, 0) for x, y in outline], per=3)
    n, tube, verts, faces = len(pts), 8, [], []
    for i, p in enumerate(pts):
        d = (pts[(i + 1) % n] - pts[i - 1]).normalized()
        o = Vector((d.y, -d.x, 0))
        for j in range(tube):
            b = 2 * math.pi * (j + .5) / tube
            q = p + o * math.cos(b) * .030
            bow = (q.x / .3) ** 2 * .085  # follows the curve of the face
            verts.append((q.x, -.440 + bow - math.sin(b) * .050, HZ + .055 + q.y))
            faces.append([i * tube + j, ((i + 1) % n) * tube + j, ((i + 1) % n) * tube + (j + 1) % tube, i * tube + (j + 1) % tube])
    k.add(verts, faces, "A", "head")
    k.tube([((.06, -.40, HZ - .245), .026), ((.22, -.40, HZ - .27), .030), ((.40, -.26, HZ - .20), .032), ((.475, -.05, HZ + .0), .034), ((.485, .0, HZ + .25), .034), ((.47, .02, HZ + .52), .034)], ["C", "A", "A", "A", "A"], "head", sides=8, levels=2)
    k.tube([((.4725, .02, HZ + .47), .043), ((.468, .021, HZ + .56), .043)], "C", "head", sides=8, crisp=True)


def eyes_stars(k):
    """Film-star shades. They have never been in water before."""
    for s in (1, -1):
        out = []
        for i in range(10):
            r = .245 if i % 2 == 0 else .092
            a = math.pi / 2 + i * math.pi / 5
            out.append((math.cos(a) * r, math.sin(a) * r))
        rot = Matrix.Translation((s * .165, -.425, HZ + .05)) @ Matrix.Rotation(s * .28, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "X")
        for grow, z0, z1, col in ((1.0, -.03, .018, "A"), (.70, .0, .030, "B")):
            verts = [rot @ Vector((x * grow, y * grow, z)) for z in (z0, z1) for x, y in out]
            faces = [[i, (i + 1) % 10, 10 + (i + 1) % 10, 10 + i] for i in range(10)] + [list(range(10)), [10 + i for i in range(10)]]
            k.cage(verts, faces, col, "head", levels=1)
        k.tube([((s * .30, -.39, HZ + .07), .024), ((s * .42, -.26, HZ + .07), .024), ((s * .462, -.10, HZ + .06), .024), ((s * .465, .06, HZ + .05), .024)], "A", "head", sides=6)
    k.tube([((-.05, -.43, HZ + .07), .018), ((.05, -.43, HZ + .07), .018)], "A", "head", sides=6)


def face_moustache(k):
    for s in (1, -1):
        k.tube([((0, -.418, HZ - .162), (.034, .036)), ((s * .075, -.415, HZ - .178), (.048, .040)), ((s * .165, -.375, HZ - .180), (.038, .034)), ((s * .225, -.335, HZ - .145), (.022, .022)), ((s * .245, -.32, HZ - .100), (.009, .010))],
               "A", "head", sides=8, levels=2, up=(0, 0, 1))


def face_beard(k):
    """A sea captain's beard, from ear to ear."""
    for i in range(11):
        a = math.pi * (1.0 + (i + .5) / 11)
        rx, ry = prof(HEAD, -.26)
        low = abs(math.sin(a))
        k.ball((math.cos(a) * (rx + .01), math.sin(a) * (ry + .005), HZ - .20 - low * .115), (.082, .075, .085 + low * .035), "A", "head", seg=10, rings=7)
    face_moustache(k)


def arms_floaties(k):
    for s, side in ((1, "L"), (-1, "R")):
        d = (Vector((s * .32, 0, .85)) - Vector((s * .27, 0, .95))).normalized()
        rot = Vector((0, 0, 1)).rotation_difference(d).to_matrix()
        for t, c in ((-.032, "A"), (.040, "B")):
            k.ring(Vector((s * .298, 0, .893)) + d * t, .098, (.054, .046), c, "arm" + side, seg=18, tube=8, rot=rot)


def feet_flippers(k):
    for s, side in ((1, "L"), (-1, "R")):
        foot = "foot" + side
        x = s * .18
        k.tube([((x, .10, .06), (.080, .070)), ((x, .0, .075), (.102, .085)), ((x, -.13, .066), (.122, .070)), ((x, -.24, .05), (.130, .045))], "A", foot, sides=8, levels=1, crisp=True, up=(1, 0, 0))
        k.plate([(x - .10, -.16), (x - .185, -.62), (x - .09, -.67), (x, -.635), (x + .09, -.67), (x + .185, -.62), (x + .10, -.16)], [(.018, 1.0, "A"), (.045, 1.0, "A"), (.060, .9, "A")], "A", foot, levels=2)
        for dx in (-.075, 0, .075):
            k.tube([((x + dx * .8, -.20, .062), .014), ((x + dx * 1.35, -.56, .055), .011)], "B", foot, sides=6)


ITEMS = {f.__name__: f for f in (suit_onepiece, suit_trunks, suit_wet, suit_mankini, hat_racer, hat_petal, hat_shark, hat_duck, hat_bucket, hat_tuft,
                                 eyes_goggles, eyes_mask, eyes_stars, face_moustache, face_beard, arms_floaties, feet_flippers)}


def build_body():
    S.reset_scene()
    sk, fc = skin(), face()
    meshes = [sk.finish("Skin", around=[fc]), fc.finish("Face", ao=.25)]
    tube = L.Sculpt()
    tube.ring((0, 0, 0), .47, .185, lambda i: "A" if (i // 4) % 2 else "B", "none", seg=32, tube=12)
    board = L.Sculpt()
    half = [(.0, 1.58), (.20, 1.36), (.36, .85), (.43, .1), (.38, -.7), (.24, -1.18)]
    outline = half + [(-x, y) for x, y in reversed(half) if x > 0]
    board.plate(outline, [(-.075, .86, "B"), (-.03, 1.0, "B"), (.03, 1.0, "A"), (.065, .88, "A")], "A", "none", levels=2)
    board.tube([((0, 1.22, .045), (.030, .030)), ((0, .4, .060), (.032, .030)), ((0, -.98, .048), (.030, .030))], "B", "none", sides=6, up=(1, 0, 0))
    for y0 in (.52, .74):
        board.tube([((-.32, y0 - .13, .040), (.040, .028)), ((0, y0 + .06, .055), (.045, .028)), ((.32, y0 - .13, .040), (.040, .028))], "C", "none", sides=6, up=(0, 1, 0))
    props = [tube.finish("Tube", ao=.3), board.finish("Board", ao=.3)]
    for p in props:
        p.vertex_groups.clear()
    export_glb("swimmer", [L.skeleton("Rig", BONES, meshes)] + meshes + props)


def build_item(name):
    S.reset_scene()
    k = L.Sculpt()
    ITEMS[name](k)
    item = k.finish("Item", ao=.45, around=[skin()])
    export_glb("cosmetics/" + name, [L.skeleton("Rig", BONES, [item]), item])


want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["body"] + list(ITEMS)
for name in want:
    build_body() if name == "body" else build_item(name)
