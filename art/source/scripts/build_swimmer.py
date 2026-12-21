"""The swimmer: an old-timey bather with a big head, goggles, moustache and mitts, flat-shaded low-poly.

Run: blender -b --factory-startup -P art/source/scripts/build_swimmer.py
Writes art/export/swimmer.glb: a skinned Swimmer (stands at the origin, faces the camera, 2.0 m tall) plus three loose
props the game shows on their own: Cap (what the shark spits out), Tube (worn), Board (surfed).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Matrix, Vector  # noqa: E402

import lib_lowpoly as L  # noqa: E402
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402

SKIN, SKIN_DK = "#E39A66", "#CC7F4E"
SUIT, TRIM = "#FFC61A", "#FFF6E0"
CAP, CAP_DK = "#F0402F", "#C92F24"
NAVY, LENS, HAIR = "#20304A", "#E4F6FA", "#6B3A22"
ORANGE, WOOD = "#FF6B35", "#E8590C"

S.reset_scene()


def stack(k, rings, sides, color, weight):
    """A body piled up along Z. rings: (z, half width, half depth, y offset); color per ring gap."""
    verts, faces, cols = [], [], []
    for z, hw, hd, y in rings:
        for j in range(sides):
            a = 2 * math.pi * (j + 0.5) / sides
            verts.append((math.cos(a) * hw * 1.06, y + math.sin(a) * hd * 1.06, z))
    for r in range(len(rings) - 1):
        for j in range(sides):
            q = (j + 1) % sides
            faces.append([r * sides + j, r * sides + q, (r + 1) * sides + q, (r + 1) * sides + j])
            cols.append(color[r])
    faces.append(list(range(sides)))
    cols.append(color[0])
    faces.append([(len(rings) - 1) * sides + j for j in range(sides)])
    cols.append(color[-1])
    k.add(verts, faces, lambda i, _m: cols[i], weight)


def torso_w(p):
    t = min(1.0, max(0.0, (p.z - 0.86) / 0.2))
    return {"chest": t, "hips": 1.0 - t}


def cap_shape(k, at, bone):
    """A rubber swim cap: a faceted dome, a fat rolled rim and a white racing stripe."""
    x, y, z = at
    dome = [(z + 0.0, 0.325, 0.325, y), (z + 0.13, 0.31, 0.31, y), (z + 0.25, 0.22, 0.22, y + 0.01), (z + 0.31, 0.09, 0.09, y + 0.01)]
    stack(k, dome, 8, [CAP, CAP, CAP], bone)
    stack(k, [(z - 0.035, 0.32, 0.32, y), (z, 0.35, 0.35, y), (z + 0.04, 0.33, 0.33, y)], 8, [CAP_DK, CAP_DK], bone)
    side = [(-0.352, 0.0), (-0.335, 0.135), (-0.235, 0.265), (-0.09, 0.332), (0.11, 0.332), (0.255, 0.265), (0.335, 0.135), (0.352, 0.0)]
    n = len(side)
    verts = [(sx * 0.075, y + a, z + b) for sx in (-1, 1) for a, b in side]
    k.add(verts, [[i, i + 1, n + i + 1, n + i] for i in range(n - 1)] + [list(range(n)), list(range(n, 2 * n))], TRIM, bone)


man = L.Sculpt(seed=7)
# Torso: a pear in a striped bathing suit, bare shoulders.
stack(man, [(0.70, 0.22, 0.16, 0), (0.80, 0.29, 0.215, 0), (0.92, 0.315, 0.235, -0.01), (1.03, 0.315, 0.225, -0.01),
            (1.14, 0.31, 0.205, 0), (1.25, 0.31, 0.185, 0)], 8, [SUIT, SUIT, TRIM, SUIT, TRIM], torso_w)
stack(man, [(1.25, 0.31, 0.185, 0), (1.34, 0.27, 0.155, 0.0), (1.40, 0.12, 0.11, 0)], 8, [SKIN, SKIN], "chest")
for s in (-1, 1):
    man.hull([(s * x, y, z) for x in (0.13, 0.215) for y, z in ((-0.20, 1.2), (0.20, 1.2), (-0.15, 1.375), (0.15, 1.375))], SUIT, "chest")
    side = "L" if s > 0 else "R"
    # Arms: chunky, ending in mitts like paddles.
    sh, el, wr = (s * 0.335, 0, 1.24), (s * 0.44, 0, 0.98), (s * 0.49, -0.01, 0.74)
    man.blob(sh, (0.115, 0.115, 0.115), SKIN, "arm" + side, seg=6, rings=4)
    man.tube(sh, el, 0.105, 0.088, SKIN, "arm" + side, cap=0.3)
    man.tube(el, wr, 0.09, 0.08, SKIN, "fore" + side, cap=0.4)
    man.hull([(s * (0.50 + a), b, c) for a, b, c in ((-0.07, -0.085, 0.70), (-0.07, 0.085, 0.70), (0.06, -0.085, 0.70), (0.06, 0.085, 0.70),
             (-0.075, -0.115, 0.60), (-0.075, 0.115, 0.60), (0.06, -0.115, 0.60), (0.06, 0.115, 0.60),
             (-0.05, -0.07, 0.50), (-0.05, 0.07, 0.50), (0.045, -0.07, 0.50), (0.045, 0.07, 0.50))], SKIN, "fore" + side)
    man.hull([(s * (0.50 + a), b, c) for a, b, c in ((-0.05, -0.08, 0.69), (0.03, -0.08, 0.69), (-0.05, -0.17, 0.62), (0.03, -0.17, 0.62),
             (-0.04, -0.15, 0.56), (0.02, -0.15, 0.56), (0, -0.08, 0.58))], SKIN_DK, "fore" + side)
    # Legs: suit to mid-thigh with a white cuff, then knees and big flat feet.
    hip, kn, an = (s * 0.145, 0, 0.78), (s * 0.165, 0, 0.44), (s * 0.17, 0.02, 0.12)
    man.tube(hip, (s * 0.16, 0, 0.56), 0.155, 0.145, SUIT, "thigh" + side, cap=0.2)
    man.tube((s * 0.16, 0, 0.585), (s * 0.162, 0, 0.525), 0.158, 0.156, TRIM, "thigh" + side)
    man.tube((s * 0.16, 0, 0.58), kn, 0.112, 0.1, SKIN, "thigh" + side, cap=0.3)
    man.tube(kn, an, 0.1, 0.078, SKIN, "shin" + side, cap=0.3)
    man.hull([(s * 0.17 + a, b, c) for a, b, c in ((-0.075, 0.1, 0.0), (0.075, 0.1, 0.0), (-0.11, -0.2, 0.0), (0.11, -0.2, 0.0), (-0.09, -0.27, 0.0), (0.09, -0.27, 0.0),
             (-0.06, 0.09, 0.12), (0.06, 0.09, 0.12), (-0.06, -0.05, 0.13), (0.06, -0.05, 0.13), (-0.1, -0.2, 0.07), (0.1, -0.2, 0.07), (-0.08, -0.26, 0.05), (0.08, -0.26, 0.05))],
             SKIN, "foot" + side)

# Head: a big soft block with ears, a proper nose and a moustache.
hz = 1.70
man.tube((0, 0, 1.34), (0, 0, 1.46), 0.12, 0.12, SKIN_DK, "head", seg=6)
stack(man, [(hz - 0.33, 0.17, 0.17, -0.01), (hz - 0.25, 0.27, 0.265, -0.01), (hz - 0.03, 0.315, 0.305, 0), (hz + 0.14, 0.3, 0.295, 0), (hz + 0.24, 0.2, 0.2, 0)],
      8, [SKIN_DK, SKIN, SKIN, SKIN], "head")
for s in (-1, 1):
    man.blob((s * 0.325, 0.02, hz - 0.06), (0.05, 0.075, 0.095), SKIN_DK, "head", seg=6, rings=4)
    # Goggles: thick navy cups, pale lenses, worried little pupils.
    man.tube((s * 0.135, -0.25, hz - 0.005), (s * 0.14, -0.365, hz - 0.005), 0.145, 0.135, NAVY, "head", seg=8)
    man.tube((s * 0.14, -0.35, hz - 0.005), (s * 0.14, -0.385, hz - 0.005), 0.112, 0.104, LENS, "head", seg=8)
    man.tube((s * 0.115, -0.38, hz + 0.0), (s * 0.115, -0.397, hz + 0.0), 0.048, 0.044, NAVY, "head", seg=6)
    # Moustache: two swept wedges.
    man.hull([(s * a, b, hz + c) for a, b, c in ((0.0, -0.3, -0.15), (0.0, -0.37, -0.155), (0.0, -0.3, -0.195), (0.0, -0.36, -0.195),
             (0.1, -0.28, -0.155), (0.1, -0.35, -0.16), (0.1, -0.28, -0.222), (0.1, -0.34, -0.222), (0.215, -0.25, -0.125), (0.215, -0.28, -0.13))], HAIR, "head")
man.hull([(a, b, hz + c) for a, b, c in ((-0.04, -0.29, 0.0), (0.04, -0.29, 0.0), (-0.075, -0.29, -0.13), (0.075, -0.29, -0.13),
         (-0.06, -0.42, -0.12), (0.06, -0.42, -0.12), (-0.055, -0.43, -0.07), (0.055, -0.43, -0.07))], SKIN_DK, "head")
stack(man, [(hz - 0.045, 0.325, 0.318, 0), (hz + 0.045, 0.33, 0.322, 0)], 8, [NAVY], "head")
cap_shape(man, (0, 0, hz + 0.085), "head")
swimmer = man.finish("Swimmer")

cap = L.Sculpt(seed=3)
cap_shape(cap, (0, 0, 0.0), "none")
cap = cap.finish("Cap")

tube = L.Sculpt(seed=4)
tube.ring((0, 0, 0), 0.52, 0.19, lambda i: TRIM if i % 3 == 0 else ORANGE, "none", seg=12, tube=6)
tube = tube.finish("Tube")

board = L.Sculpt(seed=5)
half = [(0.0, 1.5), (0.2, 1.28), (0.36, 0.8), (0.42, 0.1), (0.37, -0.7), (0.24, -1.15)]
outline = half + [(-x, y) for x, y in reversed(half) if x > 0]
board.slab(outline, 0.07, -0.05, TRIM, "none", inset=0.07, belly=ORANGE)
board.hull([(x, y, z) for x in (-0.045, 0.045) for y in (-1.02, 1.28) for z in (0.0, 0.085)], WOOD, "none")
for y0 in (0.62, 0.84):
    board.hull([(x * 0.33, y0 + dy + (0.0 if x else 0.12), z) for x in (-1, 0, 1) for dy in (0, 0.1) for z in (0.0, 0.082)], ORANGE, "none")
board.blade([(0.05, -0.85), (-0.05, -1.2), (-0.3, -1.25)], 0.05, Matrix(((0, 0, 1, 0), (0, 1, 0, 0), (1, 0, 0, -0.03), (0, 0, 0, 1))), WOOD, "none")
board = board.finish("Board")

for o in (cap, tube, board):
    o.vertex_groups.clear()

bones = [("root", None, (0, 0, 0)), ("hips", "root", (0, 0, 0.82)), ("chest", "hips", (0, 0, 0.98)), ("head", "chest", (0, 0, 1.38))]
for s, side in ((1, "L"), (-1, "R")):
    bones += [("arm" + side, "chest", (s * 0.335, 0, 1.24)), ("fore" + side, "arm" + side, (s * 0.45, 0, 0.98)),
              ("thigh" + side, "hips", (s * 0.145, 0, 0.76)), ("shin" + side, "thigh" + side, (s * 0.165, 0, 0.44)),
              ("foot" + side, "shin" + side, (s * 0.17, 0.02, 0.1))]
rig = L.skeleton("Rig", bones, [swimmer])
export_glb("swimmer", [rig, swimmer, cap, tube, board])
