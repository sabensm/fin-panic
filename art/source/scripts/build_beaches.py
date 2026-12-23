"""Starter beaches bought with shells: Tiki Bar and Snow Day. Run:
  blender -b --factory-startup -P art/source/scripts/build_beaches.py -- tiki | snow
Writes art/export/beach_<name>.glb. Same shoreline, lounger and empty lane to the sea as build_beach(), so the opening and
the rules don't change: these are looks only.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import build_islands as I  # noqa: E402
import lib_character as L  # noqa: E402
import lib_props as K  # noqa: E402
import lib_sculpt as C  # noqa: E402
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402
from lib_sculpt import Paint, ball, blend  # noqa: E402

P, WHITE, STILL = S.PALETTE, "#FFFFFF", I.STILL
SNOW, SNOW_LOW, SNOW_WET, ICE, PINE, PINE_DARK = "#F1F6FA", "#E4EEF6", "#BFD9EA", "#A9DDF0", "#2F8F6B", "#247558"  # Snow Day only; bible CV-17


class Beach:
    """The sand and its soft shadows, as build_beach() makes them."""
    def __init__(self, dry, low, wet):
        self.k, self.ground, self.pools, self.laid = K.Props(), L.Sculpt(5), {}, []
        lay = [(-.8, 1.10, wet), (-.12, 1.045, wet), (.14, .985, low), (.38, .92, dry), (.60, .78, dry), (.70, .45, dry)]
        self.dry = dry
        self.land = self.ground.plate([tuple(p) for p in I.outline(I.BEACH, 18, I.BEACH_WOBBLE, I.BEACH_PHASES)], lay, dry, STILL, levels=2)

    def on(self, x, y):
        return (x, y, self.land.ray_cast(Vector((x, y, 9)), Vector((0, 0, -1)))[0].z)

    def pool(self, x, y, wide, long=None, tall=0.0, dark=.8):
        long, g = long or wide, self.ground
        away, n, base = Vector((.64, .77)), 12, len(g.v)
        c = Vector((x, y)) + away * tall * .78
        rings = [c + (away * math.cos(2 * math.pi * i / n) * long + Vector((-away.y, away.x)) * math.sin(2 * math.pi * i / n) * wide) * q for q in (.42, .72, 1.0) for i in range(n)]
        pts = [c] + rings
        if any(abs(p.x) > 11 or (p.x / 11.2) ** 2 + (p.y / 6.4) ** 2 > 1 for p in pts):
            print("POOL off the sand, skipped", x, y)
            return
        g.add([(p.x, p.y, self.on(p.x, p.y)[2] + .022) for p in pts],
              [[0, 1 + i, 1 + (i + 1) % n] for i in range(n)] + [[1 + q * n + i, 1 + (q + 1) * n + i, 1 + (q + 1) * n + (i + 1) % n, 1 + q * n + (i + 1) % n] for q in (0, 1) for i in range(n)],
              self.dry, STILL)
        self.pools.update({base + i: 0.0 for i in range(1 + 3 * n)})
        self.laid.append((c, away, long, wide, dark))

    def finish(self, name):
        g = self.ground
        for i in self.pools:
            for c, away, long, wide, dark in self.laid:
                d = g.v[i].xy - c
                q = math.hypot(d.dot(away) / long, d.dot(Vector((-away.y, away.x))) / wide)
                self.pools[i] = max(self.pools[i], dark * (1 - L.smooth(.40, 1.0, q)))

        def fix(me):
            normals = [v.normal.copy() for v in me.vertices]
            for i in self.pools:
                at = g.v[i]
                near = [(1 / ((me.vertices[q].co - at).length + .01), q) for q in g.f[self.land.ray_cast(at + Vector((0, 0, 5)), Vector((0, 0, -1)))[2]]]
                normals[i] = sum((me.vertices[q].normal * w for w, q in near), Vector()).normalized()
            return normals
        return I.joined(name, g, self.k, self.pools, fix)


# -- Tiki Bar ----------------------------------------------------------------------------------------------------------------
def thatch(k, at, half, tall, rows=3):
    """A shaggy straw roof: skirts of thatch, each lapping over the one below."""
    first = len(k.v)
    with k.at(at):
        for r in range(rows):
            t0, t1 = r / rows, (r + 1.28) / rows

            def f(u, v, t0=t0, t1=t1, r=r):
                a = u * 2 * np.pi
                t = C.lerp(max(t0 - .04, .02), t1, v)
                sq = 1 / (np.abs(np.cos(a)) ** 5 + np.abs(np.sin(a)) ** 5) ** .2  # a square with soft corners
                shag = 1 + .035 * np.sin(a * 19 + r * 2) * v ** 2
                w = (.10 + .90 * t ** .92) * sq * shag
                z = tall * (1 - t) + .10 * (1 - v) * (r > 0) + .075 * np.sin(v * np.pi) - .05 * np.abs(np.sin(a * 9.5 + r)) * v ** 3
                return np.stack([np.cos(a) * w * half[0], np.sin(a) * w * half[1], z], 1)
            k.sheet(f, 32, 3, lambda u, v: P["sand_wet"] if v < .27 else (P["sand_top"] if v > .74 else P["sand"]), None, wet=K.DRY, loop=True, back=False, flip=(0, 0, -2))
        k.dot((0, 0, tall + .02), (.34, .30, .17), P["wood"], None, seg=10, rings=6, wet=K.DRY)
    k.sway(first, lambda p: np.clip((at[2] + .25 - p[:, 2]) / .5, 0, 1) * .10)


def cane(k, a, b, r, joints=3):
    """Bamboo: pale, with a dark ring at each joint."""
    a, b = Vector(a), Vector(b)
    pts = [(r, 0)]
    far = (b - a).length
    cols = []
    for i in range(joints):
        z0, z1 = far * i / joints, far * (i + 1) / joints
        pts += [(r * .97, z1 - .07), (r * 1.18, z1 - .035), (r, z1)]
        cols += [P["sand"], P["wood"], P["wood"]]
    k.turned(pts, cols, None, seg=6, at=a, rot=C.look_at(b - a, (0, 1, 0)), wet=.4)


def stool(k, x, y, z, col):
    with k.at((x, y, z)):
        for i in range(3):
            a = 2.1 * i + .4
            k.pipe([((math.cos(a) * .15, math.sin(a) * .15, .62), .050), ((math.cos(a) * .30, math.sin(a) * .30, -.08), .055)], P["wood_dark"], None, sides=6, n=2, wet=K.DRY, caps=False)
        k.turned([(.001, .58), (.30, .60), (.34, .68), (.31, .76), (.18, .79), (.001, .79)], [P["wood"], P["wood"], col, col, col], None, seg=12, wet=K.CLOTH)


def torch(k, x, y, z, tall=1.9):
    cane(k, (x, y, z - .1), (x, y, z + tall), .075, 3)
    with k.at((x, y, z + tall)):
        k.turned([(.06, -.05), (.17, .10), (.20, .26), (.15, .28), (.001, .26)], P["wood_dark"], None, seg=10, wet=K.DRY)
        first = len(k.v)
        k.turned(C.curve([(.001, .20), (.135, .32), (.115, .48), (.045, .64), (.001, .74)], 7), P["boat_orange"], None, seg=9, wet=.9)
        k.turned(C.curve([(.150, .26), (.158, .32), (.10, .38), (.001, .40)], 6), P["shell_light"], None, seg=9, wet=.9)
        k.sway(first, lambda p: np.clip((p[:, 2] - .2) * 1.6, 0, 1))


def surfboard(k, x, y, z, col, stripe, lean, tall=2.0):
    """Stood in the sand."""
    out = [(0, 1.0), (.17, .86), (.27, .50), (.30, 0), (.25, -.6), (.15, -.9), (0, -.96), (-.15, -.9), (-.25, -.6), (-.30, 0), (-.27, .50), (-.17, .86)]
    M = C.frame((x, y, z + tall * .43), (1, 0, 0), (lean, .42, 1))
    up, out_ = np.array(M)[:3, 1], np.array(M)[:3, 2]
    line = np.array([np.array(M)[:3, 3] + up * q * tall * .5 for q in np.linspace(-.80, .90, 9)])
    for q in (-1,):
        k.band(line + out_ * q * .052, np.tile(out_ * q, (9, 1)), stripe, None, .055, .016, sides=5, wet=K.SHINY)
    k.add(C.slab([(a * tall * .52, b * tall * .5) for a, b in out], M, .060, .10), .05, col, 130, [], None, wet=K.SHINY, box_=K.near((x, y, z + tall * .45), tall * .75))


def build_tiki():
    b = Beach(P["sand"], P["sand"], P["sand_wet"])
    k, on, pool = b.k, b.on, b.pool
    K.lounger(k, *on(0, 2.2), .22)
    pool(.05, 2.3, 1.25, 1.75, .35, .7)
    pool(-1.1, 1.65, .36, .42, .2)
    # The bar, to the right: a bamboo counter under half a roof, a gull in charge.
    x, y, z = on(2.95, 3.95)
    turn, size = .30, .88
    with k.at((x, y, z), -turn, size):
        def front(u, v):  # thirteen canes side by side, as one fluted wall
            t = C.lerp(-1.32, 1.32, u)
            out = 1 + .085 * np.abs(np.sin(u * np.pi * 13)) ** .6 + .03 * (np.abs(v - .5) < .12)
            return np.stack([np.sin(t) * 1.62 * out, -np.cos(t) * .95 * out + .35, 1.02 * v - .10], 1)
        k.sheet(front, 39, 4, lambda u, v: P["wood"] if .30 < v < .70 and abs(v - .5) < .13 else P["sand"], None, wet=.4, flip=(0, 1.2, .5))
        top = np.array([(p.x * 1.02, p.y - .04, 1.06) for p in (Vector((math.sin(t) * 1.62, -math.cos(t) * .95 + .35, 0)) for t in np.linspace(-1.34, 1.34, 20))])
        k.band(top, np.tile([0, 0, 1.0], (20, 1)), P["wood"], None, .33, .075, sides=6, square=4, wet=.55)
        for i, (qx, qy) in enumerate(((-.92, -.38), (-.62, -.50))):
            K.nut_(k, (qx, qy, 1.29), .17)
        for qx in (-1.62, 1.62):
            for qy in (.30, 1.75):
                cane(k, (qx, qy, -.15), (qx, qy, 2.45), .10, 2)
    M = Matrix.Rotation(-turn, 3, "Z")
    roof = Vector((x, y, z)) + M @ Vector((0, 1.32, 2.28)) * size
    thatch(k, roof, (1.82, 1.18), .92)
    g = Vector((x, y, z)) + M @ Vector((.05, .36, .62)) * size
    K.gull(k, *g, .25, 1.0)
    pool(x - .15, y - .35, 1.55, 1.5, .3, .75)
    pool(x + .7, y - .1, 1.5, 1.3, .3, .6)
    for sx, sy, col in ((1.45, 3.05, P["coral"]), (2.25, 2.55, P["boat_teal"])):
        stool(k, *on(sx, sy), col)
        pool(sx, sy, .42, .55, .3)
    torch(k, *on(-2.05, 4.75), 1.75)
    pool(-2.05, 4.75, .30, .45, .3)
    for sx, sy, col, stripe, lean in ((-3.55, 3.55, P["coral"], P["cream"], -.10), (-2.85, 3.80, P["boat_teal"], P["cream"], .05)):
        surfboard(k, *on(sx, sy), col, stripe, lean)
        pool(sx, sy + .1, .55, .75, .5)
    K.towel(k, *on(-2.45, 1.55), .30, P["boat_teal"], P["cream"], .92)
    pool(-2.4, 1.6, .95, 1.35, dark=.5)
    K.palm(k, (-7.0, 1.6, .5), 1.2, -1.0, .3, 5, 0)
    pool(-7.0, 1.6, .55)
    for fx, fy in ((1.25, 1.35),):
        q = on(fx, fy)
        K.flower(k, (q[0], q[1], q[2] + .03), .17)
    return b.finish("beach_tiki")


# -- Snow Day ----------------------------------------------------------------------------------------------------------------
def pine(k, x, y, z, s, seed=0):
    """Three fat skirts of needles, each with snow on its shoulders."""
    k.turned([(.17 * s, -.1), (.14 * s, .45 * s)], P["wood_dark"], None, seg=8, at=(x, y, z), wet=K.DRY)
    first = len(k.v)
    for i, (r, h, z0) in enumerate(((.98, 1.02, .32), (.76, .92, .92), (.52, .86, 1.50))):
        def f(u, v, r=r, h=h, z0=z0, i=i):
            v = np.maximum(v, 0)  # sheet() looks a hair past the edge
            a = u * 2 * np.pi + seed + i * .5
            wob = 1 + .085 * np.cos(a * 7) * v ** 1.5
            q = np.sin(np.clip(v, 0, .86) / .86 * np.pi * .5) ** 1.15 * (1 - np.clip((v - .86) / .14, 0, 1) * .16)
            zz = z0 + h * (1 - np.clip(v / .86, 0, 1) ** 1.25) - .06 * np.cos(a * 7) * v ** 2 - np.clip((v - .86) / .14, 0, 1) * .10
            return np.stack([np.cos(a) * r * q * wob * s + x, np.sin(a) * r * q * wob * s + y, zz * s + z], 1)
        k.sheet(f, 21, 4, lambda u, v: SNOW if v < .27 + .15 * math.cos(u * 14 * math.pi) else (PINE if v < .84 else PINE_DARK), None, wet=.12, loop=True, back=False, flip=(x, y, z - 3))
    k.sway(first, lambda p: np.clip((p[:, 2] - z - s) / (2 * s), 0, 1) * .25)


def penguin(k, x, y, z, yaw, s=1.0, look=(0, -.55, .70), scarf=None):
    """Round, upright and unimpressed."""
    with k.at((x, y, z), yaw, s):
        b = blend(ball((0, .02, .40), (.31, .28, .40)), ball((0, -.01, .82), (.245, .235, .225)), k=.16)
        front = lambda p: np.maximum(np.minimum(np.linalg.norm((p - [0, -.22, .36]) / [.235, .30, .335], axis=1) - 1, 9) * .2, p[:, 1])
        cheeks = lambda p: np.minimum(np.linalg.norm((p - [.095, -.20, .80]) / [.125, .16, .135], axis=1), np.linalg.norm((p - [-.095, -.20, .80]) / [.125, .16, .135], axis=1)) * .13 - .13
        k.add(b, .038, P["navy"], 290, [Paint(WHITE, lambda p: np.minimum(front(p), cheeks(p)), 0.0)], None, wet=.55)
        for q in (-1, 1):
            k.pipe([((q * .265, .02, .62), .060), ((q * .385, .00, .44), .085), ((q * .445, -.02, .24), .040)], P["navy"], None, sides=5, n=2, wet=.55, flat=.55, up=(1, 0, 0))
            k.dot((q * .135, -.15, .035), (.120, .175, .050), P["boat_orange"], None, seg=8, rings=4, wet=.5)
        k.pipe([((0, -.215, .785), .058), ((0, -.310, .765), .040), ((0, -.365, .745), .014)], P["boat_orange"], None, sides=6, n=4, wet=.5)
        d = np.array(look, float) / np.linalg.norm(look)
        for q in (-1, 1):  # as K.eyes, with fewer triangles: they're small
            c = np.array([q * .095, -.165, .945])
            k.dot(c, .082, WHITE, None, seg=8, rings=5, wet=C.GLASS)
            k.dot(c + d * .069, (.041, .041, .018), K.INK, None, seg=8, rings=3, rot=C.look_at(d), wet=.3)
        if scarf:
            a = np.linspace(0, 2 * np.pi, 16, endpoint=False)
            pts = np.stack([np.cos(a) * .255, np.sin(a) * .245, np.full(16, .665)], 1)
            k.band(pts, np.stack([np.cos(a), np.sin(a), 0 * a], 1), [scarf if i // 2 % 2 else P["cream"] for i in range(16)], None, .062, .048, sides=6, closed=True, wet=K.CLOTH)
            k.pipe([((.15, -.235, .64), .050), ((.19, -.300, .48), .062), ((.18, -.315, .34), .058)], scarf, None, sides=7, n=5, wet=K.CLOTH, flat=.5, up=(0, 1, 0))


def snowman(k, x, y, z, yaw):
    """Built by somebody who came for a swim: snorkel, stick arms and a rubber ring."""
    with k.at((x, y, z), yaw):
        k.add(blend(ball((0, 0, .50), (.70, .68, .60)), ball((0, 0, 1.30), (.50, .49, .46)), ball((0, 0, 1.96), (.375, .37, .355)), k=.10), .065, SNOW, 400, [], None, wet=.12)

        def ring_(u, v):
            a, q = u * 2 * np.pi, v * 2 * np.pi
            r = .66 + .165 * np.cos(q)
            return np.stack([np.cos(a) * r, np.sin(a) * r, .98 + .150 * np.sin(q)], 1)
        k.sheet(ring_, 24, 5, lambda u, v: P["cream"] if int(u * 8) % 2 else P["coral"], None, wet=.8, loop=True)
        for q in (-1, 1):
            k.dot((q * .135, -.325, 2.04), (.052, .030, .060), "#18202C", None, seg=9, rings=6, wet=.6)
            k.pipe([((q * .42, 0, 1.42), .040), ((q * .78, -.05, 1.68), .034), ((q * 1.04, -.06, 1.98), .022)], P["wood_dark"], None, sides=6, n=5, wet=K.DRY)
            k.pipe([((q * .86, -.05, 1.76), .024), ((q * 1.05, -.10, 1.74), .014)], P["wood_dark"], None, sides=4, n=2, wet=K.DRY)
        k.pipe([((0, -.34, 1.93), .068), ((.02, -.52, 1.92), .045), ((.03, -.68, 1.90), .012)], P["boat_orange"], None, sides=7, n=3, wet=.3)
        for i in range(5):
            a = (i - 2) * .30
            k.dot((math.sin(a) * .235, -.335 + .03 * abs(i - 2), 1.80 + .022 * (i - 2) ** 2), (.026, .018, .026), "#18202C", None, seg=5, rings=3, wet=.5)
        # The mask, pushed up on its head, and the snorkel.
        a = np.linspace(0, 2 * np.pi, 16, endpoint=False)
        pts = np.stack([np.cos(a) * .365, np.sin(a) * .355, np.full(16, 2.14) - .03 * np.sin(a)], 1)
        k.band(pts, np.stack([np.cos(a), np.sin(a), .35 + 0 * a], 1), P["navy"], None, .045, .022, sides=6, closed=True, wet=.6)
        k.pipe([((.375, -.10, 1.84), .040), ((.47, -.05, 2.00), .042), ((.475, .0, 2.52), .042)], lambda t: P["coral"] if t > .84 else P["boat_teal"], None, sides=7, n=6, wet=.8)


def igloo(k, x, y, z, s, yaw):
    """Fat blocks of snow, with the door left open."""
    with k.at((x, y, z), yaw, s):
        dome = ball((0, 0, -.05), (1.25, 1.25, 1.15))

        def seams(p):
            h = np.clip((p[:, 2] + .05) / 1.15, 0, .999)
            row = np.arcsin(h) / (np.pi / 2) * 4.0
            i = np.floor(row)
            n = np.array([14, 12, 9, 5])[np.clip(i, 0, 3).astype(int)]
            col = (np.arctan2(p[:, 1], p[:, 0]) / (2 * np.pi) + i * .037) * n
            dr = np.abs(row - np.round(row)) * .45
            dc = np.abs(col - np.round(col)) / n * 2 * np.pi * np.hypot(p[:, 0], p[:, 1])
            return np.minimum(dr, dc)
        body = blend(lambda p: dome(p) + .035 * (1 - C.smooth(.0, .075, seams(p))), C.limb([((0, -.95, .12), .62), ((0, -1.52, .12), .60)], n=2), k=.06)
        hole = C.limb([((0, -1.0, .10), .40), ((0, -2.4, .10), .40)], n=2)
        k.add(C.both(C.carve(body, hole, k=.05), lambda p: -.12 - p[:, 2]), .062, SNOW, 780, [Paint(ICE, lambda p: .045 - seams(p) + .5 * (p[:, 1] < -1.05), .05, .75), Paint(P["navy"], lambda p: hole(p) - .02 + .9 * (p[:, 1] < -1.60), .06, .75)], None, wet=.18)


def sled(k, x, y, z, yaw):
    with k.at((x, y, z), yaw):
        for q in (-1, 1):
            k.pipe([((q * .36, -.95, .07), .050), ((q * .36, .75, .07), .050), ((q * .36, 1.12, .20), .050), ((q * .36, 1.16, .48), .046)], P["wood_dark"], None, sides=5, n=5, wet=.4)
        for i in range(3):
            q = (i - 1) * .25
            pts = np.array([(q, -.95, .26), (q, 0, .26), (q, .80, .27), (q, 1.10, .46)])
            pts = C.curve(pts, 6)
            k.band(pts, np.cross(np.gradient(pts, axis=0), [-1.0, 0, 0]), P["coral"], None, .110, .042, sides=6, square=3.5, wet=.55)
        k.pipe([((-.42, .90, .33), .045), ((.42, .90, .33), .045)], P["wood"], None, sides=6, n=2, wet=.3)


def drift(k, x, y, z, r, h):
    k.add(ball((x, y, z - .05), (r, r * .78, h)), .10, SNOW, 110, [], None, wet=.10, box_=K.near((x, y, z), r * 1.4))


def build_snow():
    b = Beach(SNOW_LOW, SNOW_LOW, SNOW_WET)
    k, on, pool = b.k, b.on, b.pool
    K.lounger(k, *on(0, 2.2), .22, False)  # too cold for a coconut
    pool(.05, 2.3, 1.25, 1.75, .35, .55)
    igloo(k, *on(3.75, 4.55), .95, -.50)
    pool(3.75, 4.35, 1.5, 1.5, .2, .6)
    # The audience.
    for px, py, yaw, s, scarf in ((1.50, 2.70, -.95, .92, None), (2.20, 3.30, -.80, 1.05, P["coral"]), (1.50, 4.10, -.45, .72, None)):
        penguin(k, *on(px, py), yaw, s, scarf=scarf)
        pool(px, py, .36 * s, .50 * s, .35 * s, .65)
    snowman(k, *on(-2.55, 3.85), .28)
    pool(-2.5, 3.9, .85, 1.15, .7, .6)
    sled(k, *on(-2.55, 1.35), .35)
    pool(-2.5, 1.4, .62, 1.30, dark=.5)
    for px, py, s in ((-5.9, 2.7, 1.35), (6.5, 2.4, 1.45)):
        pine(k, *on(px, py), s, px)
        pool(px + .2, py + .2, s * .95, s * 1.1, .5, .6)
    for px, py, r, h in ((-4.6, 4.25, .75, .34),):
        drift(k, *on(px, py), r, h)
        pool(px + .1, py + .1, r * .95, r * 1.05, .1, .4)
    return b.finish("beach_snow")


BUILD = {"tiki": build_tiki, "snow": build_snow}
if __name__ == "__main__":
    for name in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else BUILD:
        S.reset_scene()
        ob = BUILD[name]()
        ob.vertex_groups.clear()
        print("TRIS", name, len(ob.data.polygons))
        export_glb("beach_" + name, [ob])
