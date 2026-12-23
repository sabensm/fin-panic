"""Things more than one model uses: palms, parasols, gulls, coconuts, barrels... (bible SH-, CV-9 to CV-14).
Everything is an exact surface or sculpted clay (lib_sculpt.py). `at` = where it stands; loose = how freely it sways."""
import math
import random

import numpy as np
from mathutils import Matrix, Vector

import lib_character as L
import lib_sculpt as C
import lib_style as S
from lib_sculpt import Paint, ball, blend, limb, smooth

P, WHITE, INK = S.PALETTE, "#FFFFFF", "#18202C"
CLOTH, DRY, WAXY, SHINY = .10, .16, .34, .72  # how wet it looks


def near(c, r):
    """Where to look for a small part (Clay.add's box_)."""
    c = np.array(c[:], float)
    return tuple(c - r), tuple(c + r)


class Props(C.Clay):
    """Clay that can also stand a part somewhere: `with k.at(position, yaw, size):` moves whatever is made inside."""
    def __init__(self):
        super().__init__()
        self.place = []

    def at(self, where, yaw=0.0, size=1.0, tilt=None):
        k = self

        class Here:
            def __enter__(self):
                self.first = len(k.v)

            def __exit__(self, *_e):
                R = np.array((tilt if tilt is not None else Matrix.Identity(3)) @ Matrix.Rotation(yaw, 3, "Z"))
                for i in range(self.first, len(k.v)):
                    k.v[i] = k.v[i] @ R.T * size + np.array(where[:], float)
                    k.n[i] = k.n[i] @ R.T
        return Here()

    def sway(self, first, fn):
        """How loose the parts made since `first` are: fn(points) -> 0..1."""
        for i in range(first, len(self.v)):
            self.w[i] = {"loose": np.clip(fn(self.v[i]), 0, 1), "still": np.ones(len(self.v[i]))}


def eyes(k, spots, r, look, pupil=.50):
    look = np.array(look, float) / np.linalg.norm(look)
    for at in spots:
        at = np.array(at, float)
        k.dot(at, r, WHITE, None, seg=12, rings=7, wet=C.GLASS)
        k.dot(at + look * r * .84, (r * pupil, r * pupil, r * .22), INK, None, seg=10, rings=4, rot=C.look_at(look), wet=.3)
        g = look + [-.24, .14, .10]
        g /= np.linalg.norm(g)
        k.dot(at + g * r * 1.03, (r * .17, r * .17, r * .07), WHITE, None, seg=5, rings=3, rot=C.look_at(g), wet=0)


# -- plants ---------------------------------------------------------------------------------------------------------------

def frond(k, length, width, droop, lobes=5, under=False):
    """A palm leaf along +X: soft fat scallops, folded along a pale rib, its rim turned down."""
    def f(u, v):
        s = v * 2 - 1
        edge, roll = np.clip(np.abs(s) / .86, 0, 1), np.clip((np.abs(s) - .86) / .14, 0, 1)
        scallop = np.abs(np.sin(np.pi * lobes * np.clip(u, 0, 1)))
        half = width * .5 * np.sin(np.pi * np.clip(u * .86 + .10, 0, 1)) ** .6 * (.80 + .22 * scallop) * np.sqrt(np.clip((1.0 - u) * 9, 0, 1))
        x = length * (u + .07 * edge * np.sin(np.pi * u))
        z = .34 * np.sin(u * 2.3) - droop * u ** 2.1 - .22 * edge ** 1.7 * width * .8 - .09 * roll + .03 * scallop * edge
        return np.stack([x, np.sign(s) * half * (edge - .06 * roll), z], 1)
    k.sheet(f, lobes * 3, 7, lambda u, v: P["leaf_rib"] if .43 < v < .57 else P["leaf_light"] if .2 < v < .8 else P["leaf"], None, wet=WAXY, flip=(length * .4, 0, -4), back=.03 if under else False)
    if under:  # the sun shines through it
        k.c[-1] = k.c[-1] * .35 + np.array(C.rgb(P["leaf_rib"])) * .75


def palm(k, at, size, lean, yaw, leaves, under=False, nuts=3):
    """under: seen from below too (the title screens)."""
    at = Vector(at)
    turn = Matrix.Rotation(yaw, 3, "Z")
    tall = 3.0 * size
    top = at + turn @ Vector((lean, 0, tall))
    first = len(k.v)
    n = 6  # rings of old leaf bases: each segment flares out over the one below
    c = C.curve([(*(at.lerp(top, t) + turn @ Vector((-lean * .55 * math.sin(math.pi * t), 0, 0))), C.lerp(.33, .19, t) * size) for t in np.linspace(0, 1, 7)], n * 3 + 1)
    c[:, 3] *= np.where(np.arange(len(c)) % 3 == 2, 1.14, np.where(np.arange(len(c)) % 3 == 0, .93, 1.02))
    c[0, 3] *= 1.35
    k.pipe([(p[:3], p[3]) for p in c], lambda t: P["wood"] if int(t * n * 1.08) % 2 else P["wood_dark"], None, sides=9, n=len(c), wet=DRY, caps=False)
    k.sway(first, lambda p: np.clip((p[:, 2] - at.z) / tall, 0, 1) ** 2)
    first = len(k.v)
    rng = random.Random(int(size * 100))
    for i in range(leaves):
        a = 2 * math.pi * i / leaves + rng.uniform(-.10, .10)
        with k.at(top + Vector((0, 0, .05 * (i % 2))), a):
            frond(k, 1.95 * size * (1.06 if i % 2 else .92), .92 * size, rng.uniform(.80, 1.10) * size, under=under)
    k.dot(top + Vector((0, 0, .30 * size)), (.17 * size, .17 * size, .20 * size), P["leaf_light"], None, seg=9, rings=6, wet=WAXY)
    for i in range(nuts):
        a = 2.1 * i + .5
        nut_(k, top + Vector((math.cos(a) * .27, math.sin(a) * .27, -.17)), .19 * size)
    k.sway(first, lambda p: np.ones(len(p)))


def nut_(k, at, r):
    k.dot(at, (r, r, r * 1.06), "#7A4A28", None, seg=10, rings=7, wet=WAXY)


def bush(k, spots, color="leaf"):
    """A soft cloud of leaves, sunlit on top. spots: (x, y, z, radius)."""
    f = blend(*[ball(q[:3], (q[3], q[3], q[3] * .92)) for q in spots], k=.12)
    top = max(q[2] + q[3] for q in spots)
    k.add(f, .075, P[color], 60 * len(spots) + 40, [Paint(P["leaf_light"], lambda p: top - .20 - p[:, 2], .42)], None, wet=WAXY, box_=near(spots[0][:3], 1.3))


def flower(k, at, r=.15):
    def f(u, v):
        a = u * 2 * np.pi
        q = r * v * (.72 + .28 * np.abs(np.cos(a * 2.5)))
        return np.stack([np.cos(a) * q, np.sin(a) * q, .05 * np.sin(v * np.pi * .8)], 1)
    with k.at(at):
        k.sheet(f, 20, 3, WHITE, None, wet=CLOTH, loop=True, flip=(0, 0, -2))
        k.dot((0, 0, .045), (r * .32, r * .32, r * .25), P["shell"], None, seg=8, rings=4, wet=.3)


def rock(k, x, y, z, s, seed):
    """A boulder worn round by the sea: two or three pebbles run together, flat on top."""
    r = random.Random(seed)
    a = r.uniform(0, 6.28)
    f = blend(ball((x, y, z + s * .12), (s * 1.02, s * .90, s * .74), Matrix.Rotation(a, 3, "Z")),
              ball((x + math.cos(a) * s * .55, y + math.sin(a) * s * .50, z + s * .02), (s * .66, s * .60, s * .50)), k=s * .25)
    k.add(f, max(.045, s * .10), P["rock"], int(150 + 190 * s), [Paint("#C4CDD9", lambda p: z + s * .42 - p[:, 2], s * .5)], None, wet=DRY, box_=near((x, y, z), s * 2.2))


# -- beach things ---------------------------------------------------------------------------------------------------------

def umbrella(k, x, y, z, col, lean):
    """A fat striped parasol: eight cloth panels pulled tight between the ribs, with a scalloped edge that stirs a little."""
    top = Vector((x + lean[0], y + lean[1], z + 2.1))
    k.pipe([((x, y, z - .2), .075), (tuple(top + Vector((0, 0, .42))), .070)], P["cream"], None, sides=8, n=2, wet=.5)
    tilt = Vector((lean[0], lean[1], 2.1)).to_track_quat("Z", "Y").to_matrix()

    def canopy(u, v):
        a, puff = u * 2 * np.pi, np.abs(np.sin(u * 8 * np.pi))
        s, hem = np.clip(v / .82, 0, 1), np.clip((v - .82) / .18, 0, 1)
        r = 1.50 * np.sin(s * np.pi * .47) * (1 - .055 * (1 - puff) * s) + .015 * hem
        h = .62 * np.cos(s * np.pi * .47) + .075 * puff * np.sin(s * np.pi) - .02 - hem * (.10 + .13 * puff)
        return np.stack([np.cos(a) * r, np.sin(a) * r, h], 1)
    first = len(k.v)
    with k.at(top, 0, 1, tilt):
        k.sheet(canopy, 32, 6, lambda u, v: col if int(u * 8) % 2 else P["cream"], None, wet=CLOTH, loop=True, flip=(0, 0, -3))
        k.turned([(.001, .58), (.12, .59), (.13, .65), (.07, .72), (.055, .78), (.001, .82)], col, None, seg=9, wet=.6)
    k.sway(first, lambda p: np.full(len(p), .12))


def towel(k, x, y, z, yaw, a, b, size=1.0, both=False):
    """A thick beach towel, a little rumpled."""
    def f(u, v):
        s, t = u * 2 - 1, v * 2 - 1
        rim = np.maximum(np.clip((np.abs(s) - .90) / .10, 0, 1), np.clip((np.abs(t) - .95) / .05, 0, 1))
        h = .085 + .016 * np.sin(t * 7 + s * 1.5) - .06 * rim ** 2
        return np.stack([s * .64 * (1 - .02 * np.cos(t * 9)), t * 1.24, h], 1)
    with k.at((x, y, z), yaw, size):
        k.sheet(f, 6, 18, lambda u, v: b if v < .055 or v > .945 or int((v - .055) / .89 * 7) % 2 else a, None, wet=CLOTH, flip=(0, 0, -3), back=.03 if both else False)


def drink(k, at, size=1.0):
    """Half a coconut with a straw in it."""
    with k.at(at, 0, size):
        k.turned(C.curve([(.001, -.24), (.17, -.20), (.27, -.05), (.275, .10), (.262, .15)], 6), "#7A4A28", None, seg=12, wet=DRY)
        k.turned([(.262, .15), (.245, .172), (.205, .165)], WHITE, None, seg=12, wet=.4)
        k.turned([(.205, .165), (.17, .08), (.001, .07)], P["cream"], None, seg=12, wet=.8)
        k.pipe([((.05, .02, .08), .036), ((.10, .04, .40), .036), ((.13, .05, .50), .036), ((.27, .08, .56), .036)], lambda t: P["coral"] if int(t * 9) % 2 else WHITE, None, sides=6, n=10, wet=.6)


def lounger(k, x, y, z, yaw, refreshed=True):
    """A fat striped sun lounger, its back up so you can see who's in it, with a coconut drink beside it. The swimmer lies here on the
    title screen: seat height and hinge must match `seat` in scripts/beaches.gd."""
    with k.at((x, y, z), yaw):
        path = C.curve([(0, -1.34, .47), (0, -1.0, .50), (0, -.45, .50), (0, -.10, .505), (0, .16, .66), (0, .55, 1.12), (0, 1.02, 1.74)], 200)
        far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
        path = np.stack([np.interp(np.linspace(0, far[-1], 23), far, path[:, i]) for i in range(3)], 1)  # even stripes
        d = np.gradient(path, axis=0)
        up = np.cross(d, [-1.0, 0, 0])
        k.band(path, up, [P["cream"] if i // 2 % 2 else P["boat_teal"] for i in range(22)], None, .64, .088, sides=10, wet=CLOTH, square=3.2)
        pillow = C.slab([(-.44, -.17), (.44, -.17), (.44, .17), (-.44, .17)], C.frame((0, .80, 1.60), (1, 0, 0), (0, .60, .80)), .095, .16, smooth_n=48)
        k.add(pillow, .05, P["coral"], 150, [], None, wet=CLOTH, box_=near((0, .80, 1.60), .6))
        for s in (-1, 1):
            k.pipe([((s * .73, -1.40, .41), .080), ((s * .73, -.08, .42), .080), ((s * .73, .42, .88), .080), ((s * .73, 1.10, 1.76), .080)], P["wood"], None, sides=7, n=7, wet=DRY)
            for dy, h, out in ((-1.08, .40, -.10), (.12, .46, .05)):
                k.pipe([((s * .73, dy, h), .080), ((s * .77, dy + out, -.12), .095)], P["wood_dark"], None, sides=7, n=2, wet=DRY, caps=False)
        if refreshed:
            drink(k, (-1.14, -.35, .22))


def castle(k, x, y, z):
    """A proud sandcastle: bucket towers with battlements, walls, a keep, a door and a flag."""
    wet, pale, d = P["sand_wet"], P["sand_top"], .76

    def tower(cx, cy, w, h, n):
        k.turned([(w * 1.12, -.12), (w * .97, h * .45), (w * .93, h * .78), (w * 1.12, h * .88), (w * 1.12, h), (w * .98, h + .015), (.001, h + .015)],
                 [wet, wet, wet, wet, pale, pale], None, seg=11, at=(cx, cy, 0), wet=.05)
        for i in range(n):  # battlements
            a = 2 * math.pi * (i + .5) / n
            k.dot((cx + math.cos(a) * w * .93, cy + math.sin(a) * w * .93, h + .03), (w * .24, w * .27, .115), pale, None, seg=6, rings=4, rot=Matrix.Rotation(a, 3, "Z"), wet=.05, keep=lambda d: d[:, 2] > -.6)
    with k.at((x, y, z), .3):
        for a, b in (((-d, -d), (d, -d)), ((d, -d), (d, d)), ((d, d), (-d, d)), ((-d, d), (-d, -d))):
            t = np.linspace(0, 1, 9)[:, None]
            pts = np.hstack([np.array(a) * (1 - t) + np.array(b) * t, np.full((9, 1), .17)])
            pts[:, 2] += .035 * (np.arange(9) % 2)
            k.band(pts, np.tile([0, 0, 1.0], (9, 1)), wet, None, .15, .26, sides=6, wet=.05, square=3)
        for cx, cy in ((-d, -d), (d, -d), (d, d), (-d, d)):
            tower(cx, cy, .33, .62, 5)
        tower(0, 0, .47, 1.08, 6)
        k.dot((0, -d - .15, .17), (.17, .05, .22), P["wood_dark"], None, seg=12, rings=7, wet=.05)  # the gate
        k.dot((0, -.44, .52), (.09, .05, .13), P["wood_dark"], None, seg=10, rings=6, wet=.05)
        for cx in (-.40, .40):  # pebbles pressed in
            k.dot((cx, -d - .14, .26), (.075, .04, .065), P["coral"], None, seg=8, rings=5, wet=.6)
        k.pipe([((0, 0, .95), .045), ((0, 0, 2.02), .040)], P["cream"], None, sides=7, n=2, wet=.4)
        pennant(k, (0, 0, 1.86), .82, .46, P["boat_orange"])


def pennant(k, at, long, wide, col, stripe=None):
    """A flag lying nearly flat on the wind, so it shows from above."""
    def f(u, v):
        s = v * 2 - 1
        return np.stack([u * long, s * wide * .5 * (1 - .72 * u) + .05 * np.sin(u * 6), .07 * np.sin(u * 7) * np.minimum(u * 2, 1) - .08 * u], 1)
    first = len(k.v)
    with k.at(at):
        k.sheet(f, 10, 4, lambda u, v: stripe if stripe and .25 < u < .45 else col, None, wet=CLOTH, back=True, flip=(0, 0, -3))
    k.sway(first, lambda p: np.clip((p[:, 0] - at[0]) / long, 0, 1) * .8)


def bucket(k, x, y, z):
    c = P["boat_teal"]
    with k.at((x, y, z), .5):
        k.turned([(.25, -.03), (.275, .06), (.30, .15), (.315, .20), (.345, .32), (.355, .38), (.41, .40), (.425, .435), (.40, .47), (.355, .46)], [c, c, WHITE, WHITE, c, c, c, c, c], None, seg=14, wet=.7)
        k.turned([(.355, .46), (.25, .52), (.10, .57), (.001, .58)], P["sand_top"], None, seg=14, wet=.05)
        k.pipe([((-.40, 0, .43), .028), ((-.36, -.24, .50), .028), ((0, -.46, .52), .032), ((.36, -.24, .50), .028), ((.40, 0, .43), .028)], WHITE, None, sides=5, n=8, wet=.5)
    # A spade, dropped beside it.
    with k.at((x + .62, y - .28, z + .07), -.5):
        k.pipe([((0, -.10, .04), .045), ((0, .38, .06), .045)], P["coral"], None, sides=7, n=2, wet=.7)
        k.pipe([((-.13, .40, .06), .045), ((.13, .40, .06), .045)], P["coral"], None, sides=7, n=2, wet=.7)
        k.add(C.slab([(-.17, .12), (.17, .12), (.17, -.16), (0, -.30), (-.17, -.16)], C.frame((0, -.22, .02), (1, 0, 0), (0, 1, 0)), .045, .07, bend=lambda u, v: u * u * 1.6), .035, P["coral"], 110, [], None, wet=.7, box_=near((0, -.25, .05), .4))


def beach_ball(k, x, y, z, s):
    pie = [P["coral"], WHITE, P["boat_teal"], WHITE, P["shell"], WHITE]

    def f(u, v):
        a, b = u * 2 * np.pi, v * np.pi
        return np.stack([np.cos(a) * np.sin(b), np.sin(a) * np.sin(b), np.cos(b)], 1) * s
    with k.at((x, y, z + s * .94), 0, 1, Matrix.Rotation(.62, 3, "X") @ Matrix.Rotation(.45, 3, "Y")):
        k.sheet(f, 18, 9, lambda u, v: WHITE if v < .11 or v > .89 else pie[int(u * 6)], None, wet=.8, loop=True, flip=(0, 0, 0))


def starfish(k, x, y, z, r, yaw, col):
    """Plump arms, a pale row of dots along each, dead happy."""
    def f(u, v):
        a = u * 2 * np.pi
        arm = (.5 + .5 * np.cos(a * 5)) ** 1.25
        R = r * (.42 + .62 * arm)
        s = np.sin(np.clip(v, 0, 1) * np.pi * .56)
        return np.stack([np.sin(a) * R * s, np.cos(a) * R * s, r * (.14 + .34 * np.cos(v * np.pi * .56) * (1 - .25 * v))], 1)
    with k.at((x, y, z), yaw):
        k.sheet(f, 30, 5, col, None, wet=.3, loop=True, flip=(0, 0, -.5))
        for i in range(5):
            a = i * 2 * math.pi / 5
            for q, w in ((.30, .075), (.55, .06)):
                p = f(np.array([i / 5]), np.array([math.asin(q / 1.04) / (math.pi * .56)]))[0]
                k.dot(p, (r * w, r * w, r * .035), P["cream"] if col != P["floor_2"] else P["floor_4"], None, seg=6, rings=3, wet=.3)


# -- animals --------------------------------------------------------------------------------------------------------------

def turtle(k, x, y, z, yaw):
    """A sea turtle on holiday, flat out on its own towel, very pleased about it."""
    skin, belly = P["grass"], P["sand_top"]
    dome = ball((0, .04, .17), (.61, .72, .44))
    plates = [(0, .06)] + [(math.sin(a) * .40, .06 + math.cos(a) * .47) for a in (i * math.pi / 3 for i in range(6))]
    rim = [(math.sin(a) * .74, .06 + math.cos(a) * .86) for a in (math.pi / 6 + i * math.pi / 3 for i in range(6))]
    pts = np.array(plates + rim)

    def seam(p):  # how far from the nearest line between two plates
        d = np.sort(np.linalg.norm(p[:, None, :2] - pts[None], axis=2), axis=1)
        return d[:, 1] - d[:, 0]
    shell = lambda p: np.maximum(dome(p) + .022 * (1 - smooth(.0, .09, seam(p))), .06 - p[:, 2])
    with k.at((x, y, z), yaw):
        k.add(shell, .036, P["sand_wet"], 900, [Paint(P["wood_dark"], lambda p: np.maximum(.055 - seam(p), .17 - p[:, 2]), 0.0)], None, wet=.55)
        k.turned([(.48, .02), (.62, .05), (.665, .11), (.64, .17), (.56, .19)], belly, None, seg=22, at=(0, .04, 0), wet=.4, squash=(1, 1.17))
        for s in (-1, 1):
            k.pipe([((s * .42, -.40, .13), .13), ((s * .70, -.56, .11), .17), ((s * .98, -.52, .08), .13), ((s * 1.12, -.38, .06), .06)], skin, None, sides=8, n=9, wet=.5, flat=.42)
            k.pipe([((s * .36, .58, .12), .10), ((s * .52, .78, .09), .12), ((s * .60, .94, .07), .06)], skin, None, sides=7, n=6, wet=.5, flat=.5)
        k.pipe([((0, .74, .12), .07), ((0, .90, .08), .02)], skin, None, sides=6, n=3, wet=.5)
        head = blend(limb([((0, -.50, .20), .15), ((0, -.72, .28), .15), ((0, -.84, .32), .16)]), ball((0, -.98, .33), (.27, .27, .22)), k=.10)
        k.add(head, .045, skin, 330, [Paint(belly, lambda p: np.maximum(p[:, 2] - .245, p[:, 1] + .70), 0.0)], None, wet=.55)
        k.pipe([((-.12, -1.205, .33), .014), ((0, -1.262, .295), .017), ((.12, -1.205, .33), .014)], P["leaf"], None, sides=5, n=6, wet=.2)
        eyes(k, [(-.135, -1.04, .53), (.135, -1.04, .53)], .118, (0, -.50, .78))


def gull(k, x, y, z, yaw, s=1.0):
    """A plump gull that has seen it all."""
    first = len(k.v)
    with k.at((x, y, z), yaw, s):
        body = blend(ball((0, .06, .33), (.26, .37, .25)), limb([((0, -.12, .42), .17), ((0, -.22, .60), .165)]), ball((0, -.24, .67), (.195, .20, .18)), k=.13)
        k.add(body, .042, WHITE, 300, [], None, wet=.3)
        for q in (-1, 1):  # wings folded flat down its sides, navy at the tips
            def wing(u, v, q=q):
                a = u * 2 * np.pi
                r = np.sin(np.pi * np.clip(v, 0, 1) ** .72) ** .75
                return np.stack([q * (.235 + .065 * r * np.cos(a) - .13 * v), -.16 + .78 * v, .40 + .135 * r * np.sin(a) - .02 * v], 1)
            k.sheet(wing, 8, 7, lambda u, v: P["navy"] if v > .76 else P["rock"], None, wet=.3, loop=True, flip=(q * .19, .2, .40))
            k.pipe([((q * .09, .02, .14), .032), ((q * .10, -.02, .02), .030), ((q * .12, -.13, .015), .042)], P["boat_orange"], None, sides=6, n=4, wet=.4)
        k.pipe([((0, .36, .34), .11), ((0, .56, .33), .07)], WHITE, None, sides=7, n=2, wet=.3, flat=.45)
        k.pipe([((0, -.38, .65), .066), ((0, -.52, .635), .056), ((0, -.61, .585), .028)], P["boat_orange"], None, sides=8, n=6, wet=.5)
        eyes(k, [(-.098, -.33, .80), (.098, -.33, .80)], .090, (0, -.66, .60))
    k.sway(first, lambda p: np.zeros(len(p)))


PENGUIN = "#2B3448", "#FFFDF6", "#FF9FB0"  # coat, front, the pink patch over the eye


def penguin(k, back=False):
    """A round little African penguin, 1 m tall, facing -Y, very sure of itself. back: flippers flung back, leaning in."""
    coat, front, pink = PENGUIN
    R = Matrix.Rotation(-.30 if back else 0, 3, "X")
    first = len(k.v)
    body = blend(ball((0, .02, .42), (.285, .265, .40)), ball((0, -.02, .60), (.215, .205, .26)), ball((0, -.045, .845), (.205, .20, .185)), ball((0, .24, .13), (.10, .16, .06)), k=.07)
    shirt = lambda p: ball((0, -.34, .37), (.235, .30, .36))(p)
    band = lambda p: np.maximum(np.maximum(np.abs(np.hypot(p[:, 0] / .185, (p[:, 2] - .33) / .27) - 1) * .185 - .021, p[:, 1] + .05), .20 - p[:, 2])  # the black horseshoe on its front
    cheek = lambda p: np.maximum(np.abs(np.hypot(p[:, 0], (p[:, 2] - .79) / .95) - .165) - .030, p[:, 1] + .03)
    k.add(body, .024, coat, 1150, [Paint(front, shirt, 0.0), Paint(coat, band, 0.0), Paint(front, cheek, 0.0)], None, wet=.6, box_=near((0, 0, .5), .75))
    for s in (-1, 1):
        if back:
            k.pipe([((s * .20, .02, .60), .07), ((s * .36, .20, .60), .085), ((s * .46, .40, .66), .03)], coat, None, sides=8, n=7, wet=.6, flat=.4)
        else:
            k.pipe([((s * .22, .02, .62), .06), ((s * .33, .02, .44), .085), ((s * .40, -.02, .24), .03)], coat, None, sides=8, n=7, wet=.6, flat=.45, up=(1, 0, .4))
        k.dot((s * .13, -.09, .035), (.105, .15, .045), "#3A3240", None, seg=10, rings=5, wet=.5)
        k.dot((s * .105, -.175, .935), (.075, .05, .04), pink, None, seg=9, rings=5, wet=.4, rot=Matrix.Rotation(s * .5, 3, "Y"))
    k.pipe([((0, -.20, .815), .062), ((0, -.31, .80), .050), ((0, -.40, .765), .022)], "#3A3240", None, sides=8, n=6, wet=.75)
    eyes(k, [(-.098, -.185, .90), (.098, -.185, .90)], .072, (0, -.80, .25), .55)
    if back:
        M = np.array(R)
        for i in range(first, len(k.v)):
            k.v[i], k.n[i] = (k.v[i] - [0, 0, .1]) @ M.T + [0, 0, .1], k.n[i] @ M.T


IGUANA = "#6CC24A", "#3C9440", "#E9F2A8", "#FF9A3D"
IGUANA_EYES, IGUANA_EYE = [(-.125, -.70, .475), (.125, -.70, .475)], .098


def iguana(k):
    """A fat iguana lying flat with its legs all over the place, 1.1 m without the tail, facing -Y. Its belly is at z = 0."""
    skin, dark, belly, frill = IGUANA
    body = blend(limb([((0, .46, .17), .13), ((0, .15, .22), .225), ((0, -.20, .23), .225), ((0, -.50, .27), .15)], n=16), ball((0, -.70, .32), (.185, .20, .145)), ball((0, -.90, .29), (.135, .15, .095)), k=.07)
    under = lambda p: p[:, 2] - .135 - .06 * C.smooth(-.45, -.75, p[:, 1])
    saddle = lambda p: np.maximum(np.abs(np.mod(p[:, 1] + .60, .24) - .12) - .045, .245 - p[:, 2] + .35 * np.abs(p[:, 0]))
    k.add(body, .028, skin, 1000, [Paint(dark, lambda p: np.maximum(saddle(p), -.46 - p[:, 1]), 0.0), Paint(belly, under, 0.0)], None, wet=.5, box_=((-.5, -1.2, -.1), (.5, .8, .7)))
    for i in range(9):  # the frill down its back
        y = -.52 + .118 * i
        h = .15 - .006 * abs(i - 2) ** 1.5
        top = .40 + .045 * math.sin(i / 8 * math.pi) - (.10 if i > 7 else 0)
        k.pipe([((0, y, top - .05), .050), ((0, y + .05, top + h), .014)], frill, None, sides=6, n=3, wet=.4, flat=.6, up=(1, 0, 0))
    k.pipe([((0, -.66, .20), .10), ((0, -.60, .09), .085), ((0, -.54, .02), .03)], frill, None, sides=8, n=5, wet=.4, flat=.35, up=(1, 0, 0))  # and under its chin
    for s in (-1, 1):
        for y, fwd, r in ((-.33, -.20, .062), (.30, .16, .078)):
            foot = (s * .62, y + fwd * 1.1, .05)
            k.pipe([((s * .15, y, .20), r * 1.1), ((s * .42, y - fwd * .25, .25), r), (foot, r * .72)], skin, None, sides=8, n=8, wet=.5)
            for j in (-1, 0, 1):
                k.pipe([(foot, r * .6), ((foot[0] + s * .13 * math.cos(j * .6), foot[1] - .10 * s * math.sin(j * .6) * s + math.copysign(.03, fwd), .03), .022)], dark, None, sides=5, n=2, wet=.5)
        k.dot((s * .165, -.72, .27), (.03, .055, .055), dark, None, seg=9, rings=5, wet=.4)
        k.dot((s * .045, -1.035, .325), (.016, .012, .016), dark, None, seg=6, rings=4, wet=.4)
    k.pipe([((-.12, -.93, .275), .013), ((-.07, -1.02, .255), .015), ((0, -1.045, .262), .015), ((.07, -1.02, .255), .015), ((.12, -.93, .275), .013)], "#22602C", None, sides=5, n=9, wet=.3)
    eyes(k, IGUANA_EYES, IGUANA_EYE, (0, -.85, .22), .52)


def iguana_lids(k):
    """Fast asleep: goes over its eyes."""
    for at in IGUANA_EYES:
        k.dot(at, IGUANA_EYE * 1.20, IGUANA[1], None, seg=12, rings=8, wet=.4, keep=lambda d: d[:, 2] * .80 - d[:, 1] * .20 > -.32)


def iguana_tail(k):
    """Hinged at its own origin, along +Y."""
    skin, dark, _belly, _frill = IGUANA
    k.pipe([((0, -.05, 0), .125), ((.02, .30, -.03), .098), ((.10, .65, -.06), .066), ((.28, .98, -.05), .036), ((.48, 1.18, -.02), .012)], lambda t: dark if int(t * 11) % 2 else skin, None, sides=9, n=23, wet=.5)


def boulder(k, x, y, z, r, seed, tris=700, flat=1.0, pale="#EADDCB", stone="#CDBBA9", dark="#A08F8E"):
    """A granite whaleback: huge, round, darker where the tide gets to it."""
    g = random.Random(seed)
    rx, ry, rz = r * g.uniform(.95, 1.15), r * g.uniform(.85, 1.05), r * g.uniform(.80, .95) * flat
    a = g.uniform(0, 3.14)
    main = blend(ball((x, y, z + rz * .28), (rx, ry, rz), Matrix.Rotation(a, 3, "Z")),
                 ball((x + math.cos(a) * r * .55, y + math.sin(a) * r * .35, z), (r * .75, r * .7, rz * .72)), k=r * .22)
    k.add(main, max(.05, r * .062), stone, tris, [Paint(pale, lambda p: z + rz * .62 - p[:, 2] + .10 * r * np.sin(p[:, 0] / r * 3 + seed), r * .55),
                                               Paint(dark, lambda p: p[:, 2] - z - r * .10 - .04 * r * np.sin(p[:, 0] / r * 6 + p[:, 1] / r * 4), r * .10)], None, wet=DRY, box_=near((x, y, z), r * 1.9))
    return main


def heath(k, x, y, z, s, seed, dark="#6E9A6A", light="#A7C983"):
    """A cushion of Cape heath: tight silver-green tufts."""
    g = random.Random(seed)
    for i in range(6):
        a = i * 1.05 + g.uniform(-.2, .2)
        d = 0 if i == 5 else s * .55
        r = s * g.uniform(.42, .56)
        h = z + r * .35 + (s * .28 if i == 5 else 0)
        k.dot((x + math.cos(a) * d, y + math.sin(a) * d, h), (r, r, r * .88), dark, None, seg=9, rings=6, wet=DRY)
        t = k.t[-1] - (k.count - len(k.v[-1]))
        up = smooth(-.1, .8, (k.v[-1][:, 2] - h) / r)[:, None]
        k.c[-1] = (np.array(C.rgb(dark)) * (1 - up) + np.array(C.rgb(light)) * up)[t]


def protea(k, at, s=1.0, yaw=0.0, lean=.3):
    """The big pink bloom of the Cape: a bowl of pointed petals round a pale dome."""
    pinks = "#FF86A2", "#FFB3BF", "#FFE9DC"
    at = Vector(at)
    top = at + Vector((math.sin(yaw) * lean * s, math.cos(yaw) * lean * s, .95 * s))
    k.pipe([(tuple(at), .05 * s), (tuple(at.lerp(top, .5) + Vector((0, 0, .08 * s))), .045 * s), (tuple(top), .06 * s)], "#7C9A5A", None, sides=6, n=5, wet=.2)
    for i in range(5):
        a = i * 1.257 + yaw
        with k.at(at.lerp(top, .25 + .14 * i), a, s):
            k.dot((.20, 0, .05), (.20, .085, .03), P["leaf_light"], None, seg=9, rings=4, wet=WAXY, rot=Matrix.Rotation(-.55, 3, "Y"))
    with k.at(top, yaw, s, Matrix.Rotation(-.5, 3, "X").to_3x3() if False else None):
        for ring_, (n, r, up, long, col) in enumerate(((10, .20, .15, .23, pinks[0]), (9, .15, .20, .22, pinks[1]))):
            for i in range(n):
                a = 2 * math.pi * (i + .5 * ring_) / n
                k.dot((math.cos(a) * r, math.sin(a) * r, up), (.045, .085, long), col, None, seg=8, rings=5, wet=.25, rot=Matrix.Rotation(a, 3, "Z") @ Matrix.Rotation(.50 - .2 * ring_, 3, "Y"))
        k.dot((0, 0, .20), (.145, .145, .17), pinks[2], None, seg=11, rings=7, wet=.1)


# -- wood -----------------------------------------------------------------------------------------------------------------

def barrel(k, along="y"):
    """Staves with a bulge, two pairs of fat hoops, sunk lids. Lies along Y, or stands (along z) on z = 0."""
    n, L_, R = 12, .80, .64

    def f(u, v):
        t = (v * 2 - 1) * 1.0
        a = u * 2 * np.pi
        groove = 1 - .035 * np.abs(np.cos(a * n / 2)) ** 14
        r = R * (1 - .27 * t * t) * groove
        return np.stack([np.cos(a) * r, t * L_, np.sin(a) * r], 1)
    first = len(k.v)
    k.sheet(f, n * 2, 6, lambda u, v: P["wood"] if int(u * n) % 2 else "#AA6E40", None, wet=.45, loop=True, flip=(0, 0, 0))
    turn = Matrix.Rotation(-math.pi / 2, 3, "X")
    for y in (-.60, -.27, .27, .60):
        r = R * (1 - .27 * (y / L_) ** 2)
        w = .07
        k.turned([(r - .03, y - w), (r + .035, y - w * .8), (r + .05, y), (r + .035, y + w * .8), (r - .03, y + w)], P["navy"], None, seg=n + 6, rot=turn, wet=.75)
    for s in (-1, 1):
        e = R * .73
        k.turned([(e, L_ * s), (e - .05, (L_ + .03) * s), (e - .09, (L_ - .01) * s), (e - .10, (L_ - .06) * s), (.001, (L_ - .06) * s)][::1 if s > 0 else -1], [P["wood"], P["wood"], P["wood_dark"], P["wood_dark"]][::1 if s > 0 else -1], None, seg=16, rot=turn, wet=.3)
    k.dot((.12, 0, R - .005), (.11, .11, .055), P["cream"], None, seg=9, rings=5, wet=.4)
    if along == "z":
        M = np.array(Matrix.Rotation(math.pi / 2, 3, "X"))
        for i in range(first, len(k.v)):
            k.v[i] = k.v[i] @ M.T + [0, 0, L_]
            k.n[i] = k.n[i] @ M.T


def log(k, a, b, r, seed=0, seg=12, colors=None, rough=.05):
    """A log from a to b: bark that swells and dips, pale sawn ends with a ring."""
    a, b = Vector(a), Vector(b)
    bark, face, ringc = colors or (P["wood"], P["sand_wet"], P["wood"])
    rng, d, far = random.Random(seed), (b - a).normalized(), (b - a).length
    rot = C.look_at(d, (0, 0, 1) if abs(d.z) < .9 else (0, 1, 0))
    m = max(3, int(far / .55))
    prof = [(r * .86, 0), (r * .97, .045)] + [(r * (1 + rng.uniform(-rough, rough)), far * (i + .5) / m) for i in range(m)] + [(r * .97, far - .045), (r * .86, far)]
    k.turned(prof, bark, None, seg=seg, at=a, rot=rot, wet=.30)
    for s, z in ((-1, 0), (1, far)):
        disc = [(r * .86, z), (r * .80, z + s * .02), (r * .52, z + s * .03), (r * .38, z + s * .03), (.001, z + s * .03)]
        col = [face, face, ringc, face]
        k.turned(disc[::s], col[::s], None, seg=seg, at=a, rot=rot, wet=.1)
