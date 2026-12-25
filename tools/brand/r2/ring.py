"""The mark: a swim ring with a mouthful gone. It is the C of Chomp and of Chase."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from studio import *


def striped(a=RED, b=WHITE, n=4, turn=0.0, name="stripe"):
    """Inflatable vinyl: wide stripes round a ring, a puckered seam, thick clear gloss."""
    m = Mat(name, a, rough=.22, coat=1.0, sss=.12, bevel=.02, scale=.15)
    x, y, z = m.xyz()
    ang = m.math("ARCTAN2", y, x)
    w = m.math("SINE", m.math("ADD", m.math("MULTIPLY", ang, n), turn))
    m.color(m.mix(m.step(-.03, .03, w), a, b))
    pucker(m, z, ang, m.math("SQRT", m.math("ADD", m.math("MULTIPLY", x, x), m.math("MULTIPLY", y, y))))
    return m


def pucker(m, z, ang, rad):
    """Creases that run in from the welded seams at the outside and inside of the ring."""
    c = m.n("ShaderNodeCombineXYZ")
    m.ln(m.math("MULTIPLY", ang, 9.0), c.inputs[0])
    m.ln(m.math("MULTIPLY", z, .8), c.inputs[1])
    near = m.math("SUBTRACT", 1.0, m.step(.0, .42, m.math("ABSOLUTE", z)))
    h = m.math("MULTIPLY", m.noise(2.6, 2.0, c.outputs[0]), near)
    m.bump(h, .55, .10)


def ring(R=1.0, r=.42, mat=None, bite=(1.52, .0, .72, 95, 265, 5), inside="#8C0F1E", cut_mat=None):
    o = torus("ring", R, r, mat or striped())
    # the welded seam
    for q in (R + r, R - r):
        s = torus("seam", q + (.012 if q > R else -.012), .030, None, 256, 16, .35)
        s.data.materials.append(o.data.materials[0])
        if bite:
            b = prism("b", bite_shape(*bite[:3], *bite[3:]) + [(4, -3), (4, 3)], -2, 2)
            cut(s, b)
    if bite:
        flesh = cut_mat or Mat("flesh", inside, rough=.5, coat=.3, bevel=.02)
        b = prism("b", bite_shape(*bite[:3], *bite[3:]) + [(4, -3), (4, 3)], -2, 2, flesh)
        cut(o, b)
        for p in o.data.polygons:
            p.use_smooth = p.material_index == 0
    return o


if __name__ == "__main__":
    start(strength=.7)
    pool(col=("#27CDF3", "#0B9AEE"), scale=1.25, net=.6)
    o = ring()
    o.location.z = .22
    for c in [q for q in bpy.data.objects if q.name.startswith("seam")]:
        c.location.z = .22
    sun((38, -28, 0), 3.6, 5)
    softbox((-4, 5, 7), (0, 0, 0), 5, 420)
    camera((0, -3.2, 9), (.06, -.02, 0), 100)
    shoot("ring")
