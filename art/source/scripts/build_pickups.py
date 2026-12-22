"""Things to pick up (bible CV-4, SH-4, BU-2). Run:
  blender -b --factory-startup -P art/source/scripts/build_pickups.py [-- shell coconut ...]
Writes art/export/pickup_<name>.glb; z = 0 is the waterline. Each reads as itself from straight above.
Shells come up to 64 at a time, so every triangle in one counts 64 times."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
from mathutils import Matrix  # noqa: E402

import lib_sculpt as C  # noqa: E402
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402
from lib_sculpt import Paint, ball, blend, both, carve, grow, limb, slab, smooth  # noqa: E402

P, WHITE, INK = S.PALETTE, "#FFFFFF", "#18202C"
HUSK, HUSK_LIGHT, MILK = "#7A4A28", "#935C34", "#DDF6F2"


def fan(k, ribs, wide=.98, long=1.22, short=.34, high=.27, deep=.055, stripes=True):
    """A scallop: a domed fan of fat ribs spreading from a hinge, its edge rolled under."""
    def f(u, v):
        t = u * 2 - 1
        wave = np.cos(2 * np.pi * (ribs * u - .5))
        R = long * (1 - short * t * t) * (1 + .035 * wave)
        s = np.clip(v / .84, 0, 1)  # the last part of v is the rolled edge
        roll = np.clip((v - .84) / .16, 0, 1) * np.pi * .62
        rho = .10 + (R - .10) * s + np.sin(roll) * .055
        top = (.10 + high * np.sin(np.pi * np.clip(s * .80 + .17, 0, 1)) + deep * wave * C.smooth(0, .5, s)) * (1 - .42 * t * t)
        z = top - (1 - np.cos(roll)) * .13 * (1 - .85 * np.abs(t) ** 6)
        a = t * wide * (1 + 0 * v)
        return np.stack([np.sin(a) * rho, -.66 + np.cos(a) * rho, z], 1)
    n = ribs * 6
    light = lambda u, v: P["shell_light"] if stripes and 1 <= int(u * n) % 6 <= 4 else P["shell"]
    k.sheet(f, n, 9, light, None, wet=.85)
    for s in (1, -1):  # the sides close down to the water, and the two little ears
        k.dot((s * .20, -.555, .085), (.185, .095, .080), P["shell"], None, seg=8, rings=4, rot=Matrix.Rotation(s * .20, 3, "Z"), wet=.85)
    k.dot((0, -.555, .14), (.155, .125, .115), P["shell_light"] if stripes else P["shell"], None, seg=10, rings=5, wet=.85)


def shell(k):
    fan(k, 5)


def half(s):
    """A coconut cut in half, so from above it is a white bowl in a hairy brown rim."""
    out = C.lathe([(0, -.36 * s), (.30 * s, -.32 * s), (.52 * s, -.12 * s), (.60 * s, .12 * s), (.585 * s, .215 * s), (.50 * s, .225 * s), (.43 * s, .13 * s), (.28 * s, .02 * s), (0, -.02 * s)], n=44)
    return out


def nut(k, s=.72, tris=300):
    f = half(s)
    r = lambda p: np.hypot(p[:, 0], p[:, 1])
    white = lambda p: np.maximum(r(p) - .555 * s, -p[:, 2] - .035 * s)
    k.add(f, .042 * max(s, .8), HUSK, tris, [Paint(HUSK_LIGHT, lambda p: .06 * s - p[:, 2], .20 * s), Paint(WHITE, white, 0.0, wet=.6)], None, wet=.2)
    k.turned([(.375 * s, .098 * s), (.20 * s, .100 * s), (.001, .102 * s)], MILK, None, seg=11, wet=.98)


def coconut(k):
    """The full drink: straw, paper umbrella, and the gold ring that means "take it"."""
    s = 1.3
    nut(k, s, 540)
    k.pipe([((.13, -.07, .05), .062), ((.33, .10, .60), .062), ((.40, .16, .76), .062), ((.66, .28, .90), .060)], lambda t: P["coral"] if int(t * 9) % 2 == 0 else WHITE, None, sides=7, n=10, wet=.6)
    at, n = np.array([-.32, .20, .74]), 8
    k.pipe([(tuple(at + [.10, -.06, -.62]), .026), (tuple(at + [0, 0, .06]), .026)], P["wood"], None, sides=5, n=2, wet=.1)
    v, t, c = [], [], []  # the parasol: eight panels sagging between their ribs
    lean = np.array(C.look_at((-.16, .10, 1)))
    for up in (1, -1):
        base = len(v)
        v.append(at + lean @ [0, 0, .10 if up > 0 else .06])
        for r_, z_ in ((.27, .045), (.53, -.09)):
            for j in range(n * 2):
                a, dip = math.pi * j / n, (.93 if j % 2 else 1.0)
                v.append(at + lean @ [math.cos(a) * r_ * dip, math.sin(a) * r_ * dip, z_ - (.0 if up > 0 else .03) - (.012 if j % 2 else 0)])
        for j in range(n * 2):
            q, col = (j + 1) % (n * 2), P["coral"] if ((j + 1) // 2) % 2 else WHITE
            for tri in ((0, 1 + j, 1 + q), (1 + j, 1 + n * 2 + j, 1 + n * 2 + q), (1 + j, 1 + n * 2 + q, 1 + q)):
                t.append([base + i for i in (tri if up > 0 else tri[::-1])])
                c.append([C.rgb(col)] * 3)
    v, t = np.array(v), np.array(t)
    nn = np.zeros_like(v)
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    for i in range(3):
        np.add.at(nn, t[:, i], fn)
    k.push(v, nn / np.linalg.norm(nn, axis=1, keepdims=True), t, np.array(c), .15, None)
    ring(k)


def ring(k):
    """Every full pickup sits in one, and nothing else does (CV-4)."""
    a = np.radians(np.arange(0, 360, 360 / 30))
    k.band(np.stack([np.cos(a) * 1.26, np.sin(a) * 1.26, 0 * a + .02], 1), np.stack([0 * a, 0 * a, 0 * a + 1], 1), P["ring"], None, .145, .115, sides=8, closed=True, wet=.9)


def ink(k):
    """A small squid who has had enough of today. Navy: purple means sting (CV-13)."""
    c, pale = P["ink"], P["floor_4"]
    body = limb([((0, .98, .16), .09), ((0, .74, .20), .27), ((0, .32, .22), .40), ((0, -.08, .20), .37), ((0, -.26, .16), .30)], n=16)
    fins = C.mirror(slab([(.0, .98), (.30, .95), (.60, .72), (.56, .56), (.24, .48), (0, .50)], C.frame((0, 0, .16), (1, 0, 0), (0, 1, 0)), .07, .11))
    f = blend(body, fins, k=.10)
    arms = []
    for i in range(6):
        x = (i - 2.5) * .15
        arms.append(limb([((x, -.24, .10), .10), ((x * 1.6 + .04, -.56, .07), .085), ((x * 1.9 - .05, -.80, .06), .075), ((x * 2.4 + .05, -1.00, .08), .070)], n=8))
    f = blend(blend(f, *arms, k=.03), body, k=.05)
    k.add(f, .040, c, 1000, [Paint(pale, lambda p: p[:, 1] + .92, .22, .8)], None, wet=.8, hide=lambda p: p[:, 2] + .10)
    for x, y, r in ((-.15, .58, .075), (.13, .42, .10), (-.09, .20, .065)):
        q = C.settle(f, np.array([[x, y, .9]]), 12, .2)[0]
        k.decal(f, q, C.gradient(f, q[None])[0], [(math.cos(t) * r, math.sin(t) * r) for t in np.linspace(0, 2 * math.pi, 14, endpoint=False)], "#6A70C8", None, wet=.8, rings=1, lift=.010)
    for s in (-1, 1):
        k.dot((s * .205, -.16, .50), .195, WHITE, None, seg=14, rings=8, wet=C.GLASS)
        k.dot((s * .195, -.225, .650), (.095, .085, .060), INK, None, seg=10, rings=5, wet=.3)
        k.dot((s * .195 - .030, -.215, .705), (.030, .030, .014), WHITE, None, seg=6, rings=3, wet=0)
        k.pipe([((s * .34, -.05, .690), .022), ((s * .20, -.03, .735), .036), ((s * .06, -.09, .705), .024)], "#23265E", None, sides=5, n=4, wet=.2)
    ring(k)


# Directions tried on 2026-12-22 (docs/art/ART_DECISIONS.md); B and C are kept so they can be built again.
def shell_b(k):
    """B, cockle: rounder, many fine grooves, one colour."""
    fan(k, 9, 1.15, 1.14, .24, .36, .028, False)


def shell_c(k):
    """C, turban: a spiral."""
    pts = []
    for i in range(30):
        a, q = i * .46, i / 29
        pts.append(((math.cos(a) * .40 * q ** .8, math.sin(a) * .40 * q ** .8, .44 - .36 * q), .07 + .17 * q))
    f = limb(pts, n=60)
    k.add(f, .034, P["shell_light"], 900, [Paint(P["shell"], lambda p: np.sin(np.arctan2(p[:, 1], p[:, 0]) * 5) * .05, 0.0)], None, wet=.85, hide=lambda p: p[:, 2] + .035)


BUILD = {"ring": ring, "ink": ink, "shell": shell, "nut": nut, "coconut": coconut}
TRIED = {"shell_b": shell_b, "shell_c": shell_c}
if __name__ == "__main__":
    for name in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else BUILD:
        S.reset_scene()
        k = C.Clay()
        (BUILD | TRIED)[name](k)
        ob = k.finish("pickup_" + name, shade=.5)
        ob.vertex_groups.clear()
        export_glb("pickup_" + name, [ob])
