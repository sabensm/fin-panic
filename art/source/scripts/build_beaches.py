"""The title screens' beaches (scripts/beaches.gd; bible SH-, CV-, LT-5 to LT-7). Run:
  blender -b --factory-startup -P art/source/scripts/build_beaches.py [-- home cape ...] [near|vista]
Writes art/export/beaches/<id>_near.glb and <id>_vista.glb.

near: the sand you start from, also there at the start of a swim. Every beach has the same outline (BEACH, WOBBLE, PHASES
must match OceanView.SHORES and BEACH_HALF: the water shader draws the foam along it) and leaves the lane from the seat to
the water clear. Its middle is 8 m behind the shore's middle: Blender (x, y) = world (x, 8 - y).
vista: what's behind it, at world size and place: Blender (x, y) = world (x, -y). See lib_vista.py. Parts that move
are objects of their own (Postcard.LIFE).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import build_hazards as H  # noqa: E402
import build_islands as I  # noqa: E402
import lib_character as L  # noqa: E402
import lib_props as K  # noqa: E402
import lib_resort as R  # noqa: E402
import lib_sculpt as C  # noqa: E402
import lib_style as S  # noqa: E402
import lib_vista as V  # noqa: E402
from export_glb import export_glb  # noqa: E402
from lib_sculpt import smooth  # noqa: E402
from lib_vista import mix, spot  # noqa: E402

P, WHITE = S.PALETTE, "#FFFFFF"
BEACH, WOBBLE, PHASES = (12.0, 7.0), .04, (0.0, 1.5708, 1.5708)  # half width and depth; no wobble where you start
AWAY = Vector((.97, .22)).normalized()  # shadows fall between the title's sun and the swim's


class Near:
    """The sand and what stands on it. x to the left of the picture, y towards the water (8 = the middle of the shore)."""
    def __init__(self, dry="sand", wet="sand_wet", top="sand_top"):
        self.k, self.ground, self.pools, self.laid = K.Props(), L.Sculpt(5), {}, []
        d, w, t = (P.get(q, q) for q in (dry, wet, top))
        self.dry, self.wet = d, w
        lay = [(-.8, 1.10, w), (-.12, 1.045, w), (.14, .985, d), (.38, .92, d), (.60, .78, d), (.70, .45, t if top != "sand_top" else d)]
        self.land = self.ground.plate([tuple(p) for p in I.outline(BEACH, 18, WOBBLE, PHASES)], lay, d, I.STILL, levels=2)

    def high(self, x, y):
        return self.land.ray_cast(Vector((x, y, 9)), Vector((0, 0, -1)))[0].z

    def on(self, x, y):
        return x, y, self.high(x, y)

    def pool(self, x, y, wide, long=None, tall=0.0, dark=.8):
        """A soft shadow lying on the sand: dark inside, fading to nothing at its rim. tall slides it away from the sun."""
        long, away, n, g = long or wide, AWAY, 16, self.ground
        base, c = len(g.v), Vector((x, y)) + AWAY * tall * .78
        rings = [c + (away * math.cos(2 * math.pi * i / n) * long + Vector((-away.y, away.x)) * math.sin(2 * math.pi * i / n) * wide) * q for q in (.42, .72, 1.0) for i in range(n)]
        g.add([(p.x, p.y, self.high(p.x, p.y) + .022) for p in [c] + rings],
              [[0, 1 + i, 1 + (i + 1) % n] for i in range(n)] + [[1 + q * n + i, 1 + (q + 1) * n + i, 1 + (q + 1) * n + (i + 1) % n, 1 + q * n + (i + 1) % n] for q in (0, 1) for i in range(n)],
              self.dry, I.STILL)
        self.pools.update({base + i: 0.0 for i in range(1 + 3 * n)})
        self.laid.append((c, away, long, wide, dark))

    def done(self, name):
        g, pools = self.ground, self.pools
        # Where pools overlap, each takes the darkest one there, or the upper one's clear rim would cut into the lower.
        for i in pools:
            for c, away, long, wide, dark in self.laid:
                d = g.v[i].xy - c
                q = math.hypot(d.dot(away) / long, d.dot(Vector((-away.y, away.x))) / wide)
                pools[i] = max(pools[i], dark * (1 - L.smooth(.40, 1.0, q)))

        def fix(me):
            """The pools are lit exactly like the sand under them, or their rims would show."""
            normals = [v.normal.copy() for v in me.vertices]
            for i in pools:
                at = g.v[i]
                near = [(1 / ((me.vertices[q].co - at).length + .01), q) for q in g.f[self.land.ray_cast(at + Vector((0, 0, 5)), Vector((0, 0, -1)))[2]]]
                normals[i] = sum((me.vertices[q].normal * w for w, q in near), Vector()).normalized()
            return normals
        return I.joined(name, g, self.k, pools, fix, self.wet)


def part(name, make, shade=.5, cool=1.2):
    k = K.Props()
    make(k)
    return k.finish(name, shade=shade, cool=cool, uv="loose", samples=48)


def other_hand(make):
    """The mirror image."""
    def f(k):
        make(k)
        for i in range(len(k.v)):
            k.v[i], k.n[i] = k.v[i] * [-1, 1, 1], k.n[i] * [-1, 1, 1]
            k.t[i], k.c[i], k.a[i] = k.t[i][:, ::-1], k.c[i][:, ::-1], k.a[i][:, ::-1]
    return f


# -- Lazy Crab Bay: where everybody starts --------------------------------------------------------------------------------

def home_near():
    """A striped lounger, a proud sandcastle, a palm leaning in from the left."""
    b = Near()
    k, on, pool = b.k, b.on, b.pool
    K.lounger(k, *on(0, 3.6), math.pi + .22)
    pool(.05, 3.7, 1.25, 1.75, .35, .7)
    pool(1.1, 4.15, .36, .42, .2)
    K.umbrella(k, *on(-7.0, 2.6), P["coral"], (.22, .10))
    pool(-6.9, 2.6, 1.5, 1.6, 1.6)
    K.towel(k, *on(-3.6, 3.7), -.30, P["boat_teal"], P["cream"])
    pool(-3.55, 3.7, 1.0, 1.5, dark=.5)
    K.castle(k, *on(-5.2, 4.9))
    pool(-5.2, 4.9, 1.35, 1.6, .5)
    K.bucket(k, *on(2.55, 3.7))
    pool(2.55, 3.7, .50, .60, .25)
    K.beach_ball(k, *on(2.5, 1.0), .55)
    pool(2.5, 1.0, .58, .70, .4)
    K.palm(k, (5.7, .4, .5), 1.40, -2.2, .1, 9, True)
    pool(5.6, .6, .7)
    for x, y, s, seed in ((6.4, 1.6, .55, 3), (-8.8, 3.6, .7, 5)):
        K.rock(k, *on(x, y), s, seed)
        pool(x, y, s * 1.25, s * 1.45, s * .4)
    return b.done("near")


ROCKS = "#F6C88C", "#DC9A62"  # pale and warm sandstone: CV-9, one step darker


def home_vista():
    """Across the bay: a green headland that ends in a sea arch, far blue hills, a row of striped huts."""
    k = K.Props()

    def far(p, n):
        return mix("#7FB3B8", "#8CC7A0", smooth(2, 14, p[:, 2]) * .8)
    V.ridge(k, [(-34, 5), (-26, 7.0), (-20, 5.2), (-14, 6.6), (-9, 4.4), (-3, 3.4), (3, 2.2), (9, 2.4), (20, 2)], 150, 20, far, 60, 7, 4, .06, 30, 1.0)

    G = ("#2F9440", P["leaf_light"])
    # The headland: a run of buttresses, higher and higher to the right. One unit is 10 m.
    runs = [(1.05, 0, .42, .80, 1), (.62, .10, .46, 1.22, 2), (.10, 0, .50, 1.66, 3), (-.45, .14, .55, 2.0, 4), (-1.05, .0, .60, 2.3, 5), (-1.75, .1, .70, 2.4, 6), (.35, .42, .30, .42, 7), (-.75, .55, .34, .62, 8), (-1.5, .60, .36, .5, 9)]
    head = V.cliff(k, [V.stack(x, y, r, h, q, soft=.20) for x, y, r, h, q in runs], spot(24.2, 80), 10.5, *ROCKS, G, 3600, .045, ((-2.7, -1, -.15), (1.9, 1.4, 2.8)), layers=4.2, tilt=.12, turn=math.radians(-20))
    rng = random.Random(3)
    trees = []
    for x, y, r, h, q in runs:
        for i in range(4 if h > .7 else 2):
            a, d = rng.uniform(0, 6.28), rng.uniform(.1, .55) * r
            s = rng.uniform(.10, .19)
            trees.append((x + math.cos(a) * d, y + math.sin(a) * d * .6, h + s * .30, s))
    with k.at(spot(24.2, 80), math.radians(-20), 10.5):
        V.blobs(k, trees, P["leaf"], P["leaf_light"], 5)
    # The arch: the headland's last leg, standing in the sea.
    legs = [C.limb([((-.95, 0, -.3), .36), ((-.88, 0, .5), .33), ((-.52, 0, 1.02), .29), ((0, 0, 1.18), .26), ((.42, 0, .98), .25), ((.62, 0, .5), .22), ((.66, 0, -.3), .27)]),
            V.stack(-1.02, .05, .44, 1.22, 11, soft=.2), C.ball((.72, .15, -.05), (.42, .42, .20))]
    V.cliff(k, legs, spot(9.6, 78), 8.4, *ROCKS, G, 1500, .045, ((-1.8, -.9, -.15), (1.6, 1.0, 1.8)), layers=5.2, tilt=.12, seed=4)
    with k.at(spot(9.6, 78), 0, 8.4):
        V.blobs(k, [(-1.10, 0, 1.30, .17), (-.85, .05, 1.30, .13), (-1.28, .05, 1.2, .12), (-.1, 0, 1.46, .08)], P["leaf"], P["leaf_light"], 2)
    V.surf(k, spot(9.8, 76), 9.5, 4.0)
    V.surf(k, spot(19.5, 74), 11, 3.4, 2)
    # The far sand and its huts.
    with k.at((0, 0, 0)):
        def sand(p, n):
            return mix(P["sand_top"], P["sand"], .5 + .5 * V.waves(p[:, 0], p[:, 1], 3, 6))

        def dune(p, n):
            return mix(P["grass"], P["leaf_light"], .5 + .5 * V.waves(p[:, 0], p[:, 1], 6, 4))
        V.ridge(k, [(-40, 1.6), (-24, 1.5), (-12, 1.2), (-5, .9), (-1.5, 0)], 52, 9, sand, 40, 4, 7, .0, 9, .8)
        lawn = V.ridge(k, [(-40, 5.2), (-28, 5.0), (-20, 3.6), (-14, 3.0), (-9, 1.9), (-5, 0)], 62, 10, dune, 44, 8, 3, .10, 7, .7)
    huts = [(-18.6, "coral"), (-15.6, "boat_teal"), (-12.6, "shell_light"), (-9.8, "boat_orange"), (-7.2, "water_deep")]
    for i, (d, col) in enumerate(huts):
        V.hut(k, spot(d, 57 + i * .6, .75), math.radians(d) * .5, 2.15, P[col], P["cream"])
    rng = random.Random(8)
    V.blobs(k, [(*spot(d, 66, 1.4 + s * .4), s) for d, s in ((-20, 1.9), (-17.2, 1.5), (-14.2, 1.7), (-11.1, 1.3), (-8.4, 1.1), (-6.0, .9))], P["leaf"], P["leaf_light"], 6)
    land = k.finish("land", shade=.5, cool=1.4, uv="loose", samples=64)
    return [land, part("sail", lambda k: V.sailboat(k, WHITE, WHITE, P["coral"])), part("sail2", lambda k: V.sailboat(k, P["navy"], P["cream"], P["boat_orange"])),
            part("bird", V.seabird, .2), part("crab", other_hand(H.crab_raised)), part("nip", other_hand(H.crab_nip))]


# -- Waddle Cove: penguins, granite and a mountain with a cloth on it -----------------------------------------------------
# After Boulders Beach and Table Mountain, both natural landmarks. The mountain is squeezed, stretched and moved into view.

def cape_near():
    """A flat granite slab to lie on with a round one behind it, and boulders the size of cars where the locals sit."""
    b = Near("#F7E1BA", "#DDBB92", "#F7E1BA")
    k, on, pool = b.k, b.on, b.pool
    # The seat: hips at the height of the lounger's.
    f = C.blend(C.trunk([(-1.45, .62, .30, -.4), (-1.0, 1.05, .47, -.4), (0, 1.30, .50, -.4), (.8, 1.45, .52, -.4), (1.5, 1.2, .4, -.4)], "y", 2.6, (.25, .3)),
                C.ball((1.45, .55, .0), (.95, 1.05, .62)), C.ball((-1.35, 1.05, .1), (.80, .85, .75)), k=.12)  # wide and lopsided: from above it's a heap of rock
    with k.at(on(0, 3.6), math.pi + .22):
        k.add(f, .06, "#CDBBA9", 900, [C.Paint("#EADDCB", lambda p: .40 - p[:, 2], .30), C.Paint("#A08F8E", lambda p: p[:, 2] - .10, .12)], None, wet=.16, box_=((-2.4, -1.8, -.5), (2.6, 2.2, 1.1)))
        K.boulder(k, .25, 2.0, -.05, 1.42, 4, 620, .90)
    pool(.05, 3.0, 2.1, 2.7, .3, .75)
    for x, y, r, seed, flat in ((3.35, 2.0, 1.45, 2, 1.0), (5.3, 3.6, 1.05, 7, .9), (-3.5, 1.5, 1.60, 5, 1.05), (-5.6, 3.2, 1.25, 8, .95), (6.6, .8, 1.9, 9, 1.0), (-7.4, .6, 2.0, 3, 1.0)):
        K.boulder(k, *on(x, y), r, seed, 640 if r > 1.3 else 420, flat)
        pool(x, y, r * 1.35, r * 1.55, r * .35)
    for x, y, s, seed in ((2.15, 1.1, .50, 1), (4.7, 1.9, .62, 2), (-2.0, .8, .52, 3), (-4.9, 2.2, .55, 4)):
        K.heath(k, *on(x, y), s, seed)
        pool(x, y, s * 1.3, s * 1.4, .2, .6)
    for x, y, s, yaw in ((2.35, 1.55, 1.05, .5), (1.95, .9, 1.25, -.4), (-1.75, 1.0, 1.15, .3), (-2.2, 1.35, .9, -.6)):
        K.protea(k, on(x, y), s, yaw)
    return b.done("near")


def cape_vista():
    k = K.Props()
    rock, bands, G = "#E8C7A9", "#B99CA6", ("#4F9468", "#86BB74")
    size, far = 22.5, 165
    with_ = dict(voxel=.042, layers=5.5, tilt=.05, cap=.66, wet=False, join=.05)
    # The table: seven buttresses, all cut off at one height.
    row = [(1.62, .10, .34, 1.72), (1.14, -.04, .36, 1.77), (.62, .06, .38, 1.78), (.10, -.06, .37, 1.785), (-.42, .05, .38, 1.78), (-.92, -.05, .36, 1.77), (-1.38, .10, .33, 1.70)]
    V.cliff(k, [V.stack(x, y, r, h, i + 3, taper=.10, soft=.07, lumps=.10) for i, (x, y, r, h) in enumerate(row)] + [C.ball((.1, -.35, 1.0), (1.7, .5, .755))], spot(-1.5, far), size, rock, bands, G, 3400, box_=((-2.2, -1.1, .15), (2.5, .8, 2.1)), seed=2, **with_)
    # The sharp one to its left, and the one like a sugar loaf with a knob on top to its right.
    V.cliff(k, [V.stack(0, 0, .80, 1.52, 21, taper=.95, soft=.03, lumps=.08), V.stack(-.42, .1, .5, .92, 22, taper=.6, soft=.1)], spot(-16.4, far - 6), size, rock, bands, G, 1300, box_=((-1.3, -1.1, .1), (1.2, 1.1, 1.7)), seed=5, **with_)
    V.cliff(k, [V.stack(0, 0, .72, 1.02, 31, taper=.72, soft=.10, lumps=.05), V.stack(.0, 0, .20, 1.22, 32, taper=.25, soft=.10)], spot(15.4, far - 25), size * .86, rock, bands, G, 1100, box_=((-1.1, -1, .1), (1.1, 1, 1.6)), seed=8, **with_)

    def skirt(p, n):
        t = .5 + .5 * V.waves(p[:, 0], p[:, 1], 4, 12)
        return mix(mix("#4F9463", "#86BD6E", t), "#D8B49A", smooth(.55, .95, V.waves(p[:, 0], p[:, 2], 6, 5)) * .5)
    V.ridge(k, [(-38, 4), (-27, 5.8), (-20, 6.6), (-14, 5.0), (-8, 5.6), (-2, 4.6), (4, 5.4), (10, 4.3), (16, 5.8), (22, 3.6), (30, 2), (40, 1)], 118, 34, skirt, 76, 10, 3, .16, 11, .9)
    rng = random.Random(4)
    V.blobs(k, [(*spot(d, 117, rng.uniform(.6, 1.0)), rng.uniform(1.0, 1.9)) for d in np.linspace(-24, 22, 34) + np.array([rng.uniform(-.5, .5) for _ in range(34)])], "#3F8A58", "#74B567", 3, 7, 4)
    # A white town along the water.
    for i in range(46):
        d = -23 + i * 1.0 + rng.uniform(-.4, .4)
        f = rng.uniform(119, 126)
        w = rng.uniform(1.7, 3.0)
        V.block(k, spot(d, f, -.2 + (f - 119) * .28), w, w, rng.uniform(1.6, 3.6), rng.choice([WHITE, WHITE, P["cream"], "#FFD9C2", "#CDEBF2"]), rng.uniform(-.2, .2), .5, 12, rng.choice([P["coral"], P["cream"], "#E58A72"]))
    # Whalebacks out in the bay.
    for d, f, r, seed, flat in ((-13.5, 27, 2.0, 11, .8), (-17.5, 34, 3.2, 12, .9), (-9.6, 42, 1.7, 13, .8), (10.5, 30, 1.7, 14, .8), (14.6, 38, 3.4, 15, .9), (19, 30, 2.9, 16, 1.0)):
        p = spot(d, f)
        K.boulder(k, p.x, p.y, -.25, r, seed, 420, flat)
        V.surf(k, p, r * 1.32, r * 1.2, seed)
    land = k.finish("land", shade=.5, cool=1.4, uv="loose", samples=64)

    def cloth(k):
        """The tablecloth: cloud lying along the flat top and hanging over its edge in soft folds."""
        r = random.Random(12)
        fields = [C.limb([((-1.62, .05, 1.76), .10), ((0, .10, 1.80), .15), ((1.72, .05, 1.76), .10)], n=6, flat=.7)]
        fields += [C.ball((-1.55 + 3.2 * i / 10, .05, 1.86 + r.uniform(-.02, .03)), (r.uniform(.20, .28), .26, r.uniform(.09, .15))) for i in range(11)]
        for i in range(17):  # its hem, lower where the gullies are
            x = -1.55 + 3.2 * i / 16
            low = .10 + .13 * (.5 + .5 * math.sin(i * 1.45)) + r.uniform(0, .05)
            fields.append(C.ball((x, .44, 1.80 - low * .5), (.155, .13, .09 + low * .5)))
        with k.at(spot(-1.5, far), 0, size):
            k.add(C.blend(*fields, k=.055), .040, WHITE, 2400, [C.Paint("#E3E4F6", lambda p: p[:, 2] - 1.60 + .1 * np.sin(p[:, 0] * 9), .30)], None, wet=0, box_=((-1.9, -.5, 1.2), (2.0, .9, 2.1)))

    def drape(k):
        """The towel as they lie on it, hanging over the slab's end within reach of a beak."""
        path = C.curve([(1.0, .60), (.4, .565), (-.4, .56), (-1.05, .545), (-1.42, .42), (-1.56, .12), (-1.60, -.22)], 30)

        def f(u, v):
            s = u * 2 - 1
            q = np.clip(v, 0, 1) * (len(path) - 1)
            y, z = np.interp(q, range(len(path)), path[:, 0]), np.interp(q, range(len(path)), path[:, 1])
            return np.stack([s * .66 * (1 - .02 * np.cos(v * 40)), y, z + .035 - .05 * np.clip((np.abs(s) - .9) / .1, 0, 1) - .06 * s * s], 1)
        with k.at((0, -4.4, .63), math.pi + .22):
            k.sheet(f, 8, 26, lambda u, v: P["cream"] if int(v * 13) % 2 else P["coral"], None, wet=.1, back=.02, flip=(0, 0, -3))
    return [land, part("cloth", cloth, .22, .6), part("drape", drape), part("penguin", K.penguin), part("thief", lambda k: K.penguin(k, True)), part("sail", lambda k: V.sailboat(k, WHITE, WHITE, P["boat_teal"])),
            part("towel", lambda k: K.towel(k, 0, 0, 0, 0, P["coral"], P["cream"], 1.0, True)), part("bird", V.seabird, .2)]


# -- Cabana Cove: your own thatched cabana under two enormous green peaks ---------------------------------------------------
# After Mike's photos of a Caribbean resort (2026-12-23). The cabana, villas and palms are ours; the peaks take the idea of steep
# volcanic plugs over a small bay, not the outline of any real pair.

ROOF_AT, ROOF_HALF, ROOF_TALL = (0, 1.25, 3.60), (2.65, 1.75), 1.20  # GAG: the iguana sleeps on its front slope (gags.gd)


def cabana_near():
    b = Near("#FFF0D2", "#E4C79C", "#FFF8E6")
    k, on, pool = b.k, b.on, b.pool
    R.daybed(k, *on(0, 3.6), math.pi + .22)
    pool(.05, 3.7, 1.55, 1.85, .35, .75)
    pool(1.55, 3.95, .42, .50, .2)
    _x, _y, z = on(0, 1.35)
    for i in range(9):  # the deck
        q = -2.1 + 4.2 * i / 8
        k.band(np.array([(q, .05, z + .10), (q, 1.2, z + .10), (q, 2.40, z + .10)]), np.tile([0, 0, 1.0], (3, 1)), P["sand_wet"] if i % 2 else P["wood"], None, .235, .07, sides=6, square=4, wet=.25)
    first = len(k.v)
    for q in (-1.95, 1.95):
        s = 1 if q > 0 else -1
        for yy in (.35, 2.15):
            k.pipe([((q, yy, z - .2), .15), ((q, yy, 3.85), .13)], P["cream"], None, sides=8, n=3, wet=.2)

        def cloth(u, v, q=q, s=s):  # a curtain, tied back
            w = .30 + .55 * np.abs(v - .42) ** 1.1
            return np.stack([q - s * (.10 + u * w), 2.32 + .10 * np.sin(u * 22), z + .15 + v * (3.70 - z)], 1)
        n = len(k.v)
        k.sheet(cloth, 18, 10, "#FFEBDD", None, wet=.05, back=True, flip=(q, -9, 2))
        k.sway(n, lambda p: np.clip((z + 2.0 - p[:, 2]) / 2, 0, 1) * .12)
        k.pipe([((q + s * .05, 2.40, z + 2.0), .09), ((q - s * .45, 2.44, z + 2.0), .09)], P["coral"], None, sides=6, n=2, wet=.1)
    k.pipe([((-2.1, 2.15, 3.77), .11), ((2.1, 2.15, 3.77), .11)], P["wood"], None, sides=7, n=2, wet=.1)
    R.thatch(k, Vector(ROOF_AT), ROOF_HALF, ROOF_TALL, 4)
    pool(.1, 1.3, 2.9, 1.8, .2, .55)
    for x, y, g, seed in ((-3.15, 2.9, 1.25, 3), (3.35, 2.5, 1.35, 6)):
        R.big_leaf(k, on(x, y), g, seed)
        pool(x, y, .75, .95, .5)
    rng = random.Random(4)
    for x, y in ((-2.55, 1.9), (2.60, 1.6)):  # flowers round the posts
        bx, by, bz = on(x, y)
        V.blobs(k, [(bx + rng.uniform(-.4, .4), by + rng.uniform(-.3, .3), bz + rng.uniform(.12, .3), rng.uniform(.20, .32)) for _ in range(5)], P["leaf"], P["leaf_light"], 3)
        for _ in range(11):
            k.dot((bx + rng.uniform(-.55, .55), by + rng.uniform(.0, .5), bz + rng.uniform(.30, .62)), rng.uniform(.07, .10), P["coral"], None, seg=7, rings=4, wet=.2)
        pool(x, y, .7, .8, .2, .6)
    for x, y, r in ((-5.6, 1.6, .75), (6.0, 1.4, .8)):
        K.rock(k, *on(x, y), r, int(r * 100))
        pool(x, y, r * 1.25, r * 1.45, r * .4)
    return b.done("near")


def cabana_vista():
    k = K.Props()
    rock, bands, G = "#A79CA6", "#83788C", ("#2C8B4A", P["leaf_light"])
    V.ridge(k, [(-40, 8), (-28, 7), (-16, 5.5), (-4, 4), (6, 5), (16, 7), (28, 9), (40, 8)], 158, 24, R.two("#7DB6A6", "#93C9A4", 3, 12), 60, 7, 5, .10, 18, .8)
    kw = dict(voxel=.045, layers=2.6, tilt=1.6, wet=False, join=.16, band=-.25)
    # The great one, leaning a little over the bay, and its smaller brother across the water.
    V.cliff(k, [V.stack(0, 0, .82, 2.32, 41, taper=.80, soft=.14, lumps=.10), V.stack(-.62, .10, .70, 1.62, 42, taper=.70, soft=.16, lumps=.10), V.stack(.60, .12, .52, 1.02, 43, taper=.62, soft=.16), V.stack(-1.35, .1, .75, 1.10, 44, taper=.6, soft=.18), V.stack(.10, .52, .46, 1.12, 45, taper=.75, soft=.12)],
            spot(-14.6, 122), 22.5, rock, bands, G, 3100, box_=((-2.4, -1.1, .05), (1.5, 1.3, 2.6)), cap=.27, seed=3, **kw)
    V.cliff(k, [V.stack(0, 0, .72, 1.84, 51, taper=.80, soft=.13, lumps=.10), V.stack(.60, .10, .62, 1.12, 52, taper=.66, soft=.16), V.stack(-.52, .12, .42, .74, 53, taper=.6, soft=.14)],
            spot(14.8, 140), 21, rock, bands, G, 1900, box_=((-1.3, -1, .05), (1.6, 1.2, 2.1)), cap=.27, seed=7, **kw)
    # The foot of the hills, thick with trees, and the villas among them.
    hill = V.ridge(k, [(-40, 5.0), (-24, 5.4), (-17, 5.0), (-9, 3.2), (0, 2.4), (7, 3.4), (13, 6.4), (18, 7.4), (26, 7.0), (40, 6)], 66, 20, R.two(G[0], P["leaf"], 6, 2.6), 66, 8, 7, .12, 5, .7)
    r = random.Random(5)
    V.blobs(k, [(*spot(d, 69 + (i % 3) * 4.5, max(.6, hill(d) * (.25 + .27 * (i % 3)))), r.uniform(1.3, 2.2)) for i, d in enumerate(np.linspace(-25, 25, 40))], G[0], P["leaf_light"], 5)
    for d, f, z, w, col, roof in ((14.0, 63, 5.6, 6.6, "#A6DDF3", P["coral"]), (18.6, 61, 3.4, 6.0, P["cream"], P["boat_teal"]), (5.2, 64, 2.6, 5.0, P["cream"], P["coral"]), (-16.8, 63, 3.8, 6.4, "#A6DDF3", P["coral"])):
        R.villa(k, spot(d, f, z), math.radians(d) * .5, w, col, roof)
        V.blobs(k, [(*spot(d + q, f - 3.2, z - 2.2 + r.uniform(-.4, .4)), r.uniform(.9, 1.4)) for q in (-4, -2.4, 2.4, 4)], G[0], P["leaf_light"], int(w * 7), 7, 4)
        V.blobs(k, [(*spot(d + q, f - 3.9, z - 1.7), .55) for q in (-2.9, 2.9)], P["coral"], "#FFB9A6", 3, 7, 4)
    R.strand(k, 48, 12, ("#FFF7E4", "#FFECC8"))
    R.parasols(k, -24, 24, 10, 52, .5, [WHITE], 1.15, True)
    R.grove(k, -24, -7, 7, 55, 60, 7.4, 3, .8)
    R.grove(k, 6, 12, 2, 55, 59, 6.0, 4, .8)
    R.grove(k, 20, 27, 3, 55, 59, 6.5, 8, .8)
    land = k.finish("land", shade=.5, cool=1.4, uv="loose", samples=64)
    return [land, part("iguana", K.iguana), part("lids", K.iguana_lids), part("tail", K.iguana_tail), part("sail", lambda k: V.sailboat(k, WHITE, WHITE, P["boat_teal"])),
            part("sail2", lambda k: V.sailboat(k, P["navy"], P["cream"], P["boat_orange"])), part("bird", V.seabird, .2)]


BUILD = {"home": (home_near, home_vista), "cape": (cape_near, cape_vista), "cabana": (cabana_near, cabana_vista)}
if __name__ == "__main__":
    import build_resorts  # five more; it uses Near and part from here
    BUILD.update(build_resorts.BUILD)
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    want = [a for a in args if a in BUILD] or list(BUILD)
    for name in want:
        for i, half in enumerate(("near", "vista")):
            if half not in args and ("near" in args or "vista" in args):
                continue
            S.reset_scene()
            made = BUILD[name][i]()
            made = made if isinstance(made, list) else [made]
            for ob in made:
                ob.vertex_groups.clear()
            export_glb(f"beaches/{name}_{half}", made)
