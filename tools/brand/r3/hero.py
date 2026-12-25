"""The Tiger for film: the game's own recipe (build_sharks.py) rebuilt fine and smooth, with rounder teeth and a warmer orange. Its stripes are painted by cast.py.
Writes tools/out/hero/shark_tiger.glb; the game's model is not touched.  blender -b --factory-startup -P tools/brand/r3/hero.py"""
import os, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../.."))
sys.path.insert(0, os.path.join(ROOT, "art/source/scripts"))
import numpy as np
import build_sharks as B
import lib_sculpt as C
import export_glb as X

FINE = float(os.environ.get("FINE", .015))  # .015 takes five minutes; FINE=.03 for a quick look
Clay = C.Clay
add, dot, pipe, finish = Clay.add, Clay.dot, Clay.pipe, Clay.finish


def add_(self, f, voxel, color, tris=0, paint=(), weight=None, **kw):
    return add(self, f, FINE, color, 0, paint, weight, **kw)


def tooth(k, at, out, up, w, h, bone, lean=.35):
    """A milk tooth: fat, round-ended, a little longer than wide."""
    w, h = w * (.66 if up < 0 else .60), h * (.92 if up < 0 else .80)
    d = B.Vector(tuple(np.array([0, 0, up]) + out * lean)).normalized()
    R = np.array(C.look_at(d, tuple(out)))
    prof = [(w * .80, -h * .30), (w * .94, -h * .12)]
    for t in np.linspace(0, .999, 22):
        s = np.sin(t * np.pi / 2)
        prof.append((max(.0008, w * (1 - s ** 2.3) ** .50), h * s))
    k.turned(prof, B.TOOTH, bone, seg=36, at=at, rot=R, wet=.95, squash=(1, .66))


Clay.add = add_
Clay.dot = lambda self, at, r, color, weight=None, seg=16, rings=10, **kw: dot(self, at, r, color, weight, seg * 4, rings * 4, **kw)
Clay.pipe = lambda self, pts, color, weight=None, sides=8, n=12, **kw: pipe(self, pts, color, weight, sides * 3, n * 3, **kw)


def finish_(self, name, shade=.55, **kw):
    if name == "Body":  # the recipe's nose has a crease no one sees in the game: relax it
        v, t, n = self.v[0].copy(), self.t[0], self.n[0]
        m = (C.smooth(1.66, 1.84, v[:, 1]) * C.smooth(-.060, -.030, v[:, 2]))[:, None]
        e = np.unique(np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1), axis=0)
        cnt = np.maximum(np.bincount(e.ravel(), minlength=len(v)), 1)[:, None]
        for _ in range(int(60 * (.015 / FINE) ** 2)):
            s = np.zeros_like(v)
            np.add.at(s, e[:, 0], v[e[:, 1]])
            np.add.at(s, e[:, 1], v[e[:, 0]])
            v += (s / cnt - v) * m * .6
        f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        q = np.zeros_like(v)
        for i in range(3):
            np.add.at(q, t[:, i], f)
        q /= np.maximum(np.linalg.norm(q, axis=1), 1e-12)[:, None]
        k = np.clip(m * 4, 0, 1)
        q = n * (1 - k) + q * k
        self.v[0], self.n[0] = v, q / np.maximum(np.linalg.norm(q, axis=1), 1e-12)[:, None]
    return finish(self, name, 0, **kw)


Clay.finish = finish_
B.tooth = tooth
B.SPECS["tiger"]["mouth"].update(n=9, low=6)
B.SPECS["tiger"].update(back="#FF7A14", flank="#FF9424", fin="#F26A0C", mark="#D9570A", belly="#FFF7E4")
X.EXPORT_DIR = os.path.join(ROOT, "tools/out/hero")
B.build("tiger")
