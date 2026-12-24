"""The three body types, Swift, Classic and Mighty (Mighty = the body everything is modelled on). Run:
  blender -b --factory-startup -P art/source/scripts/build_bodies.py -- her him__swift suit_trunks__m_swift ...
Writes art/export/bodies/<him|her>_<shape>.glb and art/export/cosmetics/<suit>__<m|f>_<shape>.glb; no arguments = all of them.
One reshaping (`Shape.move`) is applied to the skin and to every suit alike, measured from the Mighty body: cloth keeps its
thickness, so the whole wardrobe fits every body and nothing is modelled twice. Bones, head, hands and feet stay where they
are, so every pose, hat and pair of goggles still works. The game makes slimmer bodies a little taller with a smaller head
(Cosmetics.BUILDS). A new suit: add it to SUITS here, for whoever may wear it.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import build_her as H  # noqa: E402
import build_swimmer as B  # noqa: E402
import lib_character as L  # noqa: E402
import lib_sculpt as C  # noqa: E402
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402

# Sizes as a share of today's body. Torso by height: half width, front, back. Limbs by height: thickness.
TORSO_Z = [.47, .56, .64, .72, .80, .88, .95, 1.01, 1.08]
ARM_Z = [.47, .56, .645, .73, .815, .905, .99]
LEG_Z = [.06, .14, .205, .30, .42, .52]
SHAPES = {
    "m_swift": dict(
        torso=[(.70, .66, .74), (.68, .55, .70), (.655, .48, .66), (.67, .48, .67), (.79, .62, .77), (.92, .80, .88), (1.0, .90, .94), (1.0, .93, .95), (.95, .95, .95)],
        arm=[1, .92, .86, .84, .96, 1.06, 1.0], leg=[1, .92, 1.0, .76, .80, .68], inset=.018),
    "m_classic": dict(
        torso=[(.85, .80, .85), (.83, .74, .83), (.77, .69, .80), (.75, .68, .80), (.82, .75, .84), (.94, .87, .91), (.99, .92, .94), (.99, .94, .95), (.96, .96, .96)],
        arm=[1, .94, .90, .89, .95, 1.0, .98], leg=[1, .94, .97, .83, .85, .80], inset=.008),
    "f_swift": dict(
        torso=[(.80, .68, .82), (.78, .57, .79), (.66, .48, .66), (.53, .46, .60), (.60, .60, .65), (.78, .79, .75), (.86, .85, .81), (.86, .86, .86), (.88, .88, .88)],
        arm=[.93, .82, .75, .73, .76, .81, .82], leg=[.93, .82, .87, .71, .77, .71], inset=.010),
    "f_classic": dict(
        torso=[(.90, .82, .91), (.89, .75, .88), (.80, .68, .79), (.70, .66, .74), (.73, .74, .76), (.86, .87, .84), (.92, .91, .88), (.92, .92, .92), (.93, .93, .93)],
        arm=[.96, .90, .85, .84, .85, .89, .89], leg=[.97, .90, .92, .83, .87, .84], inset=.005),
}


def _grid():
    """How far today's body reaches from its middle, by height and direction."""
    zs, an = np.linspace(.47, 1.10, 43), np.linspace(-np.pi, np.pi, 97)
    Z, A = np.meshgrid(zs, an, indexing="ij")
    lo, hi = np.zeros(Z.size), np.full(Z.size, .8)
    for _ in range(22):
        m = (lo + hi) / 2
        ins = B.BODY(np.stack([np.cos(A.ravel()) * m, np.sin(A.ravel()) * m, Z.ravel()], 1)) < 0
        lo, hi = np.where(ins, m, lo), np.where(ins, hi, m)
    return zs, an, lo.reshape(Z.shape)


class Shape:
    def __init__(self, spec):
        self.zs, self.an, self.big = _grid()
        self.torso = C.pchip(TORSO_Z, spec["torso"])
        self.arm = C.pchip(ARM_Z, [[x] for x in spec["arm"]])
        self.leg = C.pchip(LEG_Z, [[x] for x in spec["leg"]])
        self.inset = spec["inset"]

    def _torso(self, p):
        r, a, z = np.hypot(p[:, 0], p[:, 1]), np.arctan2(p[:, 1], p[:, 0]), np.clip(p[:, 2], self.zs[0], self.zs[-1])
        i = np.clip((z - self.zs[0]) / (self.zs[1] - self.zs[0]), 0, len(self.zs) - 1.001)
        j = np.clip((a - self.an[0]) / (self.an[1] - self.an[0]), 0, len(self.an) - 1.001)
        i0, j0 = i.astype(int), j.astype(int)
        u, w = i - i0, j - j0
        R = (self.big[i0, j0] * (1 - u) + self.big[i0 + 1, j0] * u) * (1 - w) + (self.big[i0, j0 + 1] * (1 - u) + self.big[i0 + 1, j0 + 1] * u) * w
        s = self.torso(np.clip(z, TORSO_Z[0], TORSO_Z[-1]))
        c2, s2 = np.cos(a) ** 2, np.sin(a) ** 2
        k = s[:, 0] * c2 + np.where(p[:, 1] < 0, s[:, 1], s[:, 2]) * s2
        out = p.copy()
        step = R * (1 - k) * np.minimum(r / R, 1)
        out[:, 0] -= np.cos(a) * step
        out[:, 1] -= np.sin(a) * step
        return out

    def _limb(self, p, path, scale, keys, s, inset=0.0):
        zs = [q[0][2] for q in path][::-1]
        ax = C.pchip(zs, [[q[0][0], q[0][1], q[1]] for q in path][::-1])
        z = np.clip(p[:, 2], zs[0], zs[-1])
        m = ax(z)
        R = m[:, 2]
        d = np.stack([p[:, 0] - s * m[:, 0], p[:, 1] - m[:, 1]], 1)
        r = np.hypot(d[:, 0], d[:, 1])
        k = scale(np.clip(p[:, 2], keys[0], keys[-1]))[:, 0]
        out = p.copy()
        out[:, :2] -= d * (R * (1 - k) / np.maximum(r, R))[:, None]
        out[:, 0] -= s * inset * C.smooth(.10, .50, p[:, 2])
        return out

    def move(self, p, w):
        q = p * (1 - np.clip(sum(w.values()), 0, 1))[:, None]
        q = q + self._torso(p) * w["torso"][:, None]
        for s, sd in ((1, "L"), (-1, "R")):
            q = q + self._limb(p, B.ARM, self.arm, ARM_Z, s) * w["arm" + sd][:, None]
            q = q + self._limb(p, B.LEG, self.leg, LEG_Z, s, self.inset) * w["leg" + sd][:, None]
        return q

    def apply(self, clay):
        """Reshape a Clay in place: points by `move`, normals by how it bends the space round them."""
        v, n, all_ = np.vstack(clay.v), np.vstack(clay.n), clay.weights()
        g = lambda *b: np.clip(sum(all_.get(x, np.zeros(len(v))) for x in b), 0, 1)
        w = {"torso": g("hips", "chest")}
        for sd in "LR":
            w["arm" + sd], w["leg" + sd] = g("arm" + sd, "fore" + sd), g("thigh" + sd, "shin" + sd, "foot" + sd)
        e = 1.5e-3
        J = np.stack([(self.move(v + d, w) - self.move(v - d, w)) / (2 * e) for d in np.eye(3) * e], 2)
        n = np.einsum("ikj,ik->ij", np.linalg.inv(J), n)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        v, at = self.move(v, w), 0
        for i, part in enumerate(clay.v):
            clay.v[i], clay.n[i] = v[at:at + len(part)], n[at:at + len(part)]
            at += len(part)
        return clay


SUITS = {"m": ["suit_onepiece", "suit_trunks", "suit_wet", "suit_mankini", "suit_rash", "suit_shark"],
         "f": ["suit_onepiece", "suit_wet", "suit_racer", "suit_bikini", "suit_dress", "suit_rash", "suit_shark"]}


def build(job):
    part, _, shape = job.partition("__")
    S.reset_scene()
    fit = Shape(SHAPES[("m_" if part == "him" else "f_") + shape if part in ("him", "her") else shape]) if shape else None
    if part in ("him", "her"):
        if part == "him":
            sk, fc = B.skin(), B.face()
            parts = [("Skin", sk, dict(around=[fc], shade=.62)), ("Face", fc, dict(around=[sk], shade=.30))]
        else:
            parts = H.her()
        if fit:
            fit.apply(parts[0][1])
        meshes = [k.finish(n, pose=B.star_pose, **how) for n, k, how in parts]
        out = "bodies/%s_%s" % (part, shape or "mighty")
    else:
        clay = C.Clay()
        B.ITEMS[part](clay)
        meshes = [fit.apply(clay).finish("Item", shade=.55, around=[fit.apply(B.skin())], pose=B.star_pose)]
        out = "cosmetics/" + job
    print("TRIS", job, sum(len(m.data.polygons) for m in meshes))
    export_glb(out, [L.skeleton("Rig", B.BONES, meshes)] + meshes)


JOBS = ["him__swift", "him__classic", "her", "her__swift", "her__classic"] + [f"{s}__{x}_{b}" for x in SUITS for s in SUITS[x] for b in ("swift", "classic")]
if __name__ == "__main__":
    for job in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else JOBS:
        build(job)
