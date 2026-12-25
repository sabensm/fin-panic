"""The logo as pool floats.  PIC=logo (on water) | clear (transparent) ; LAYOUT=stack|line"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from studio import *
from letters import *
from ring import ring, striped
from icons3d import group, made, foam, drops
from shark import shark, sk2, fin


def vinyl(col, name, rad, dark=None):
    """Inflated vinyl whose creases run in square from the welded seam, whatever the letter's shape."""
    m = Mat(name, col, rough=.20, coat=1.0, sss=.10, scale=.12)
    tc = m.n("ShaderNodeTexCoord")
    n = m.n("ShaderNodeSeparateXYZ")
    m.ln(tc.outputs["Normal"], n.inputs[0])
    x, y, z = m.xyz()
    nx, ny, nz = n.outputs
    l = m.math("MAXIMUM", m.math("SQRT", m.math("ADD", m.math("MULTIPLY", nx, nx), m.math("MULTIPLY", ny, ny))), .02)
    k = m.math("MULTIPLY", rad, m.math("SUBTRACT", m.math("DIVIDE", 1.0, l), 1.0))
    c = m.n("ShaderNodeCombineXYZ")  # where this point's crease meets the seam
    m.ln(m.math("ADD", x, m.math("MULTIPLY", nx, k)), c.inputs[0])
    m.ln(m.math("ADD", y, m.math("MULTIPLY", ny, k)), c.inputs[1])
    near = m.math("SUBTRACT", 1.0, m.step(.0, rad * .95, m.math("ABSOLUTE", z)))
    m.bump(m.math("MULTIPLY", m.noise(7.0, 2.0, c.outputs[0]), near), .85, .09)
    return m


def letter(ch, mat, voxel=.022):
    strokes, wide = GLYPHS[ch]
    def body(rad):
        out = []
        for s in strokes:
            pts = [(s[0][0], s[0][1])]
            for a, b in zip(s, s[1:]):  # close points, so corners stay round
                n = max(1, int(math.dist(a, b) / .06))
                pts += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(1, n + 1)]
            out.append(tube("s", [(x, y, 0) for x, y in pts], rad, None, res=10))
            for p in (pts[0], pts[-1]) + tuple(s[1:-1] if len(s) < 8 else ()):
                b = ball("cap", rad, None, (p[0], p[1], 0), n=40)
                b.data.transform(b.matrix_basis)
                b.matrix_basis = Matrix()
                out.append(b)
        return out
    o = melt(body(r), voxel, 14, "letter " + ch, mat)
    o.data.transform(Matrix.Diagonal((1, 1, .92, 1)))
    s = melt(body(r + .035), .026, 6, "weld " + ch, mat)
    s.data.transform(Matrix.Diagonal((1, 1, .055, 1)))
    return [o, s], wide


INSIDE = {"CHOMP": "#8C0F1E", "CHASE": "#B25A00"}


def word(text, mats, gap=.03, wob=(), lift=()):
    x, out = 0.0, []
    for i, ch in enumerate(text):
        if ch in "CO":
            R = RING
            bite = (1.36 * R, 0, 1.16 * R, 100.5, 259.5, 10) if ch == "C" else None
            objs = made(ring, R - r * 1.06, r * 1.06, mats[i], bite, INSIDE[text])
            wide = 2 * R * (.90 if ch == "C" else 1.0)
            g = group(objs, (0, 0, 0))
            at = (x + R, H / 2)
        else:
            objs, wide = letter(ch, mats[i])
            g = group(objs, (0, 0, 0))
            for o in objs:
                o.location = (-wide / 2, -H / 2, 0)
            at = (x + wide / 2, H / 2)
        g.location = (*at, lift[i] if lift else 0)
        g.location.y += wob[i][1] if wob else 0
        g.rotation_euler.z = math.radians(wob[i][0]) if wob else 0
        out.append(g)
        x += wide + gap
    e = bpy.data.objects.new("word", None)
    bpy.context.collection.objects.link(e)
    for g in out:
        g.parent = e
    return e, x - gap


def logo(z=.30, gap=.0):
    red, yel = vinyl("#FF2A20", "red", r), vinyl("#FFCB00", "yellow", r)
    ringA, ringB = striped(n=4, turn=math.pi / 2, name="ra"), striped(n=4, turn=.2, name="rb")
    ringC = striped("#FFCB00", WHITE, 4, math.pi / 2, "rc")
    a, wa = word("CHOMP", [ringA, red, ringB, red, red], gap, ((0, 0), (4, .03), (0, -.03), (-2, .04), (-5, -.02)))
    b, wb = word("CHASE", [ringC, yel, yel, yel, yel], gap, ((0, 0), (3, .0), (-2, .03), (4, -.02), (-4, .02)))
    a.location, b.location = (-wa / 2, .06, z), (-wb / 2 + .16, -H - .02, z)
    return wa, wb


if __name__ == "__main__":
    pic = OPT.get("PIC", "logo")
    start(sky=("#8EDCF7", "#EAFBFF"), strength=.75)
    wa, wb = logo()
    if OPT.get("SHARK"):  # it comes up through the O
        o = next(q for q in bpy.data.objects if q.name.startswith("ring") and q.type == "MESH" and q.matrix_world.translation.x > -9 and q is not None)
        bpy.context.view_layer.update()
        rings = sorted((q for q in bpy.data.objects if q.name.startswith("ring") and q.type == "MESH" and q.matrix_world.translation.y > 0), key=lambda q: q.matrix_world.translation.x)
        at = rings[1].matrix_world.translation
        group(made(shark), (at.x + .02, at.y - .10, .92), (-58, 0, -8), .70)
    if pic == "logo":
        pool(60, col=("#22C9F2", "#0A86E6"), scale=.85, net=.5, seed=2.0)
    sun((34, -30, 0), 3.6, 4)
    softbox((-6, 6, 9), (0, 0, 0), 6, 900)
    camera((0, -4.2, 17), (0, .14 if OPT.get("SHARK") else -.02, 0), 68 if OPT.get("SHARK") else 72)
    shoot("logo_" + pic, 1.0, .66, clear=pic == "clear")
