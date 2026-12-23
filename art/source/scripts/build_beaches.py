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


BUILD = {"home": (home_near, home_vista)}
if __name__ == "__main__":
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
