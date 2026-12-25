"""Round two icons:  ... icons3d.py -- PIC=mark|owner|bullseye"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from studio import *
from ring import ring, striped
from shark import shark, lights, eye, sk2, skin, tooth, fin
import random

C_BITE = (1.94, .0, 1.66, 100.5, 259.5, 10)


def group(objs, at=(0, 0, 0), rot=(0, 0, 0), k=1.0):
    e = bpy.data.objects.new("group", None)
    bpy.context.collection.objects.link(e)
    for o in objs:
        if o.parent is None and o is not e:
            o.parent = e
    e.location, e.rotation_euler, e.scale = at, [math.radians(r) for r in rot], (k, k, k)
    return e


def made(f, *a, **k):
    old = set(bpy.data.objects)
    f(*a, **k)
    return [o for o in bpy.data.objects if o not in old]


def drops(n, near, far, seed=3, z=0.0, up=.0, size=(.03, .09)):
    """Fat beads of water."""
    w = Mat("drop", "#EAFBFF", rough=.03, coat=1.0)
    w.p.inputs["Transmission Weight"].default_value = .65
    w.p.inputs["IOR"].default_value = 1.33
    r = random.Random(seed)
    for _ in range(n):
        a, d = r.random() * math.tau, near + (far - near) * r.random() ** 1.5
        s = size[0] + (size[1] - size[0]) * r.random() ** 2
        ball("drop", s, w, (d * math.cos(a), d * math.sin(a), z + up * r.random()), (1, 1, .8), 32)


def foam(R, r, n, z=0.0, seed=1, flat=.45, ry=1.0):
    """A collar of fat bubbles, melted together."""
    rnd = random.Random(seed)
    m = Mat("foam", "#FFFFFF", rough=.35, coat=.5, sss=.3, scale=.2, radius=(.6, .9, 1))
    bs = []
    for i in range(n):
        a = (i + rnd.random() * .5) / n * math.tau
        s = r * (.45 + .95 * rnd.random() ** 1.6)
        d = R + (rnd.random() - .4) * r * 2.2
        bs.append(ball("b", s, None, (d * math.cos(a), d * ry * math.sin(a), z), (1, 1, flat), 24))
    for b in bs:
        b.data.transform(b.matrix_basis)
        b.matrix_basis = Matrix()
    return melt(bs, r * .10, 5, "foam", m)


def mark():
    pool(col=("#27CDF3", "#0B93EA"), scale=1.0, net=.6, seed=3.3)
    g = made(ring, 1.0, .44, striped(n=4, turn=math.pi / 2), C_BITE)
    group(g, (.10, 0, .24), (0, 0, 0))
    sun((36, -30, 0), 4.2, 4)
    softbox((-4, 5, 7), (0, 0, 0), 5, 520)
    camera((0, -2.6, 9), (0, .0, 0), 92)


def owner():
    pool(400, col=("#1FD0F2", "#0A86E6"), scale=.62, net=.42, z=-1.42, seed=1.0, wave=.5)
    group(made(shark), (0, .05, .22), (0, 0, -20), 1.20)
    g = made(ring, 1.68, .44, striped(n=5, turn=.4), (2.30, 0, .66, 98, 262, 4))
    group(g, (0, .05, -1.12), (0, 0, -62))
    lights()
    camera((0, -8.6, 5.4), (.06, .05, .56), 68)


def lounger():
    # who is having such a nice time in there
    torus("tube", .40, .155, striped(YELLOW, "#FFFDF8", 5, .3, "tube"), 160, 64).location.z = .10
    hot = Mat("peach", "#F9B58B", rough=.4, coat=.25, sss=.3, scale=.06)
    suit = Mat("suit", "#FF3D8B", rough=.35, coat=.4, sss=.1)
    straw = Mat("straw", "#FFE39A", rough=.55, coat=.2)
    band = Mat("band", RED, rough=.4)
    ball("body", .24, suit, (0, -.04, .12), (.92, 1.2, .7), 48)
    for s in (-1, 1):
        tube("arm", [(s * .17, .13, .20), (s * .36, .20, .32), (s * .55, .10, .26)], [.065, .06, .062], hot, res=10)
        tube("leg", [(s * .10, -.22, .18), (s * .15, -.42, .30), (s * .19, -.66, .22)], [.085, .075, .07], hot, res=10)
        ball("foot", .085, hot, (s * .20, -.70, .24), (1, .8, 1.4), 32)
        ball("hand", .08, hot, (s * .57, .08, .27), (1, 1, .9), 32)
    limbs = [q for q in bpy.data.objects if q.name.split(".")[0] in ("arm", "leg", "foot", "hand")]
    bpy.context.view_layer.update()
    for q in limbs:
        q.data.transform(q.matrix_world)
        q.matrix_world = Matrix()
    melt(limbs, .012, 12, "limbs", hot)
    torus("brim", .16, .10, straw, 96, 32, .22).location = (0, .24, .40)
    ball("crown", .15, straw, (0, .24, .42), (1, 1, .85), 48)
    torus("band", .148, .022, band, 96, 16, 1.4).location = (0, .24, .435)


def maw():
    # the head, straight down its throat: rings from the gullet out over the lips and down into the sea
    def rim(a):
        return 1.0 + .16 * max(0, math.sin(a)) ** 6
    def f(u, v):
        a = u * math.tau
        k = rim(a)
        prof = [(.10, -2.0), (.55, -1.7), (.92, -.9), (1.02, -.1), (1.10, .34), (1.28, .52), (1.50, .44), (1.68, .12), (1.78, -.4), (1.80, -.9)]
        q = v * (len(prof) - 1)
        i = min(int(q), len(prof) - 2)
        g = q - i
        p = [prof[max(0, min(len(prof) - 1, i + j))] for j in (-1, 0, 1, 2)]
        cr = lambda c: .5 * (2 * p[1][c] + (p[2][c] - p[0][c]) * g + (2 * p[0][c] - 5 * p[1][c] + 4 * p[2][c] - p[3][c]) * g * g + (3 * p[1][c] - p[0][c] - 3 * p[2][c] + p[3][c]) * g ** 3)
        r, z = cr(0), cr(1)
        r *= 1 + (k - 1) * min(1, max(0, (r - .9) / .8)) * 1.5
        return (r * math.cos(a) * 1.04, r * math.sin(a), z)
    m = Mat("head", BLUE, rough=.24, coat=1.0, sss=.1, scale=.2, radius=(.4, .6, 1))
    x, y, z = m.xyz()
    rad = m.math("SQRT", m.math("ADD", m.math("MULTIPLY", x, x), m.math("MULTIPLY", y, y)))
    body = m.mix(m.step(-.012, .012, m.math("SUBTRACT", y, m.math("ADD", .15, m.math("MULTIPLY", m.math("ABSOLUTE", x), -.46)))), BELLY, BLUE)
    lip = m.mix(m.step(1.25, 1.265, rad), BELLY, body)
    c = m.mix(m.step(1.10, 1.115, rad), GUM, lip)
    c = m.mix(m.step(.72, 1.02, rad), "#4A0420", c)
    m.color(c)
    grid("head", f, 256, 200, m)
    ivory = Mat("tooth", "#FFFFFF", rough=.10, coat=1.0, sss=.22, scale=.10, radius=(1, .9, .7))
    for n, R, z0, h, lean, off in ((17, 1.07, .24, .50, .72, 0), (15, 1.0, .06, .34, .9, .5)):
        for i in range(n):
            a = (i + off) / n * math.tau + math.pi / 2
            o = Vector((math.cos(a), math.sin(a), 0))
            tooth(o * R + Vector((0, 0, z0)), (-o * lean + Vector((0, 0, .72))).normalized(), Vector((0, 0, 1)), .34 if off == 0 else .27, h, ivory)
    for s in (-1, 1):
        eye((s * 1.30, 1.20, .50), .40, (-s * .42, -.62, .85), None)
        lid = ball("lid", .435, sk2(), (s * 1.33, 1.28, .45))
    foam(1.90, .10, 130, -.02, 5, .6)
    foam(2.04, .15, 46, -.05, 8, .5)
    hole = Mat("gullet", "#4A0420", rough=.5, coat=.5)
    gx, gy, gz = hole.xyz()
    hole.color(hole.mix(hole.step(.25, 1.05, hole.math("SQRT", hole.math("ADD", hole.math("MULTIPLY", gx, gx), hole.math("MULTIPLY", gy, gy)))), "#8E1238", "#2A0212"))
    ball("gullet", 1.0, hole, (0, 0, .03), (1.07, 1.07, .05))
    tg = Mat("tongue", "#FF5F88", rough=.2, coat=1.0, sss=.3, scale=.15)
    ball("tongue", 1.0, tg, (0, -.34, -.10), (.62, .74, .32))
    drops(16, 2.2, 2.9, 4, .05)
    group(made(lounger), (0, -.02, .16), (0, 0, 8), 1.0)


def bullseye():
    pool(60, col=("#22C9F2", "#0A7FE2"), scale=.55, net=.45, seed=6.0)
    maw()
    sun((30, -30, 0), 3.8, 4)
    softbox((-4, 5, 7), (0, 0, 0), 5, 520)
    softbox((4, -5, 6), (0, 0, 0), 4, 160)
    camera((0, -1.6, 12), (0, .02, 0), 100)


if __name__ == "__main__":
    pic = OPT.get("PIC", "mark")
    start(sky=("#8EDCF7", "#EAFBFF"), strength=.6)
    globals()[pic]()
    shoot(pic)
