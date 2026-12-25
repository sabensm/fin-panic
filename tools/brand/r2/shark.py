"""The hero shark: a glossy toy made only for the brand. Faces -Y, Z up, head about 2.4 wide."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from studio import *
from ring import ring, striped

UP = lambda x: -.10 + .34 * abs(x) ** 1.8      # the smile: upper and lower edge, seen from the front
LO = lambda x, k=1.0: UP(1.0) - (UP(1.0) + .70 * k) * (1 - abs(x) ** 2.1) ** .72 if abs(x) < 1 else UP(1.0)


def head_point(u, v):
    a, b = u * math.tau, (max(v, 1e-4) * .9999) * math.pi
    d = Vector((math.sin(b) * math.cos(a), math.sin(b) * math.sin(a), -math.cos(b)))
    p = Vector((d.x * 1.22, d.y * 1.35, d.z * (1.18 if d.z > 0 else 1.22)))
    if d.y < 0:  # the snout: a blunt cone pushed forward and up
        k = math.exp(-((d.x / .55) ** 2 + ((d.z - .16) / .40) ** 2))
        p.y -= .62 * k
        p.z += .10 * k
    p.x *= 1 - .16 * max(0, d.z) ** 1.5           # narrower crown
    if d.z < 0:
        p.x *= 1 + .06 * math.sin(math.pi * -d.z)  # cheeks
    return p


def surface(o):
    """(x, z) -> the point on the front of the head, and its normal."""
    def at(x, z):
        ok, p, n, _ = o.ray_cast(Vector((x, -6, z)), Vector((0, 1, 0)))
        return (p, n) if ok else (Vector((x, 0, z)), Vector((0, -1, 0)))
    return at


def tooth(at, down, out, w, h, mat, lean=0.0):
    """Fat, round-tipped, slightly curved: its root sits in the gum."""
    side = down.cross(out).normalized()
    out = side.cross(down).normalized()
    def f(u, v):
        a = u * math.tau
        t = v * 1.22 - .22  # a rounded root above the lip, so it is never hollow
        prof = (max(0, 1 - t ** 2.1) ** .62) if t > 0 else max(0, 1 - (t / .22) ** 2) ** .5
        x, y = w / 2 * prof * math.cos(a), w * .34 * prof * math.sin(a)
        return Vector(at) + side * x + out * (y - .10 * h * t * t) + down * (h * t)
    return grid("tooth", f, 40, 28, mat)


def skin(top=BLUE, belly=BELLY, low=DEEP):
    m = Mat("skin", top, rough=.24, coat=1.0, sss=.10, bevel=.035, scale=.2, radius=(.4, .6, 1.0))
    x, y, z = m.xyz()
    ax = m.math("ABSOLUTE", x)
    line = m.math("ADD", m.math("MULTIPLY", m.math("POWER", ax, 1.8), .40), .06)
    k = m.step(-.012, .012, m.math("SUBTRACT", z, line))
    shade = m.mix(m.step(.1, 1.2, z), "#22A2FF", top)
    m.color(m.mix(k, belly, shade))
    return m


def eye(at, r, look, lid=None, turn=0.0, tilt=28):
    white = Mat("white", "#FFFFFF", rough=.08, coat=1.0, sss=.05)
    ball("eye", r, white, at)
    look = Vector(look).normalized()
    blk = Mat("pupil", "#07142E", rough=.05, coat=1.0)
    p = ball("pupil", r * .60, blk, Vector(at) + look * r * .52, (1, 1, 1))
    p.rotation_euler = look.to_track_quat("Z", "Y").to_euler()
    p.scale = (1, 1, .86)
    gl = bpy.data.materials.new("glint")
    gl.use_nodes = True
    gl.node_tree.nodes.clear()
    e, o = gl.node_tree.nodes.new("ShaderNodeEmission"), gl.node_tree.nodes.new("ShaderNodeOutputMaterial")
    e.inputs[1].default_value = 1.6
    gl.node_tree.links.new(e.outputs[0], o.inputs[0])
    side = look.cross(Vector((0, 0, 1))).normalized()
    up = side.cross(look)
    for s, q, dx, dy in ((.17, .95, -.20, .26), (.08, 1.0, .20, -.16)):
        g = ball("glint", r * s, gl, Vector(at) + (look * .985 + side * dx + up * dy).normalized() * r * 1.03, (1, 1, .35))
        g.rotation_euler = look.to_track_quat("Z", "Y").to_euler()
    if lid:  # a hood over the top of the eye, slanted in to the nose
        def f(u, v):
            a, b = u * math.pi, v * math.pi
            return (r * 1.09 * math.cos(b), -r * 1.09 * math.sin(b) * math.cos(a), r * 1.09 * math.sin(b) * math.sin(a))
        h = grid("lid", lambda u, v: f(u * (1 - tilt / 180) + tilt / 180, v), 48, 48, lid, wrap_u=False)
        s = h.modifiers.new("s", "SOLIDIFY")
        s.thickness, s.offset = r * .10, 1
        apply(h)
        for q in h.data.polygons:
            q.use_smooth = True
        h.location = at
        h.rotation_euler = (0, math.radians(turn), math.atan2(look.x, -look.y))


def fin(at, h, w, mat, th=.17):
    """The dorsal fin: swept back along +Y, seen a little from the front."""
    def f(u, v):
        t = v
        a = u * math.tau
        c = w * (1 - t) ** .75 * (1 - .10 * t) + .02
        lean = .80 * h * t ** 1.7
        end = max(0.0, 1 - t ** 6) ** .5
        return (th * (1 - .72 * t) * end * math.sin(a), lean + c * .5 * end * math.cos(a), h * t)
    o = grid("fin", f, 96, 64, mat)
    o.location = at
    return o


def shark(open_=1.0, eyes=True, lids=True, tongue=True, teeth=(9, 8)):
    parts = []
    sk = skin()
    h = grid("head", head_point, 256, 129, sk)
    at = surface(h)
    bpy.context.view_layer.update()
    N = 48
    xs = [-.985 + 1.97 * i / N for i in range(N + 1)]
    up, lo = [(x, UP(x)) for x in xs], [(x, LO(x, open_)) for x in xs]
    up3 = [at(x, z) for x, z in up]
    lo3 = [at(x, z) for x, z in lo]
    # the mouth: the smile pushed back into the head
    inner = Mat("throat", THROAT, rough=.35, coat=.7, bevel=.03)
    y = inner.xyz()[1]
    inner.color(inner.mix(inner.step(-1.2, .1, y), "#A3123C", "#3A0418"))
    pts = up + lo[::-1][1:-1]
    c = prism("mouth", pts, -.15, 3.4, inner)
    c.data.transform(Matrix.Rotation(math.radians(90), 4, "X"))
    for q in c.data.polygons:
        q.use_smooth = False
    cut(h, c)
    for p in h.data.polygons:
        p.use_smooth = True
    # gums follow the edge just inside the lips
    gum = Mat("gum", GUM, rough=.16, coat=1.0, sss=.25, scale=.12)
    def line(ps, dz):
        return [p + Vector((0, .13, dz)) for p, n in ps]
    ends = lambda n, r: [r * (.35 + .65 * min(1, 8 * min(i, n - 1 - i) / n)) for i in range(n)]
    tube("gum", line(up3, -.015), ends(N + 1, .072), gum, res=12)
    tube("gum", line(lo3, .015), ends(N + 1, .072), gum, res=12)
    ivory = Mat("tooth", "#FFFFFF", rough=.10, coat=1.0, sss=.22, scale=.10, radius=(1, .9, .7))
    for row, n, k, base in ((up3, teeth[0], -1, 1.0), (lo3, teeth[1], 1, .80)):
        span = .80 if k < 0 else .66
        # even steps along the curve
        ls = [0]
        for a, b in zip(row, row[1:]):
            ls.append(ls[-1] + (b[0] - a[0]).length)
        for i in range(n):
            f = .5 + span * ((i + .5) / n - .5)
            s = f * ls[-1]
            j = max(q for q in range(len(ls)) if ls[q] <= s)
            j = min(j, len(row) - 2)
            g = (s - ls[j]) / max(1e-6, ls[j + 1] - ls[j])
            p = row[j][0].lerp(row[j + 1][0], g)
            nn = row[j][1].lerp(row[j + 1][1], g).normalized()
            tang = (row[j + 1][0] - row[j][0]).normalized()
            mid = 1 - abs(2 * f - 1)
            size = base * (.52 + .48 * mid ** .7)
            down = Vector((-(p.x) * .16, 0, k)).normalized()
            down = (down - tang * down.dot(tang) * .75).normalized()
            tooth(p + Vector((0, .085, -.030 * k)), down, Vector((nn.x, nn.y, 0)).normalized(), .315 * size ** .5 * (.92 if k > 0 else 1), .40 * size * (1 if k < 0 else .8), ivory)
    if tongue:
        tg = Mat("tongue", "#FF6F92", rough=.18, coat=1.0, sss=.3, scale=.15)
        def tf(u, v):
            a, b = u * math.tau, max(v, 1e-4) * .9999 * math.pi
            px, py, pz = math.sin(b) * math.cos(a), math.sin(b) * math.sin(a), -math.cos(b)
            return (px * .52, py * .80, pz * .24 - .10 * math.exp(-(px / .22) ** 2) * (pz > 0) * pz)
        t = grid("tongue", tf, 96, 49, tg)
        t.location = (0, -.42, -.60 * open_)
        t.rotation_euler.x = math.radians(-10)
    nos = Mat("nostril", "#0A3F9C", rough=.4)
    for s in (-1, 1):
        p, n = at(s * .20, .40)
        q = ball("nostril", .062, nos, p, (1.0, .45, 1.35))
        q.rotation_euler = (0, math.radians(s * 24), 0)
        if eyes:
            eye((s * .72, -.80, .66), .40, (-s * .10, -1, .10), sk2() if lids else None, turn=s * 14, tilt=52)
    fin((0, .15, .92), 1.12, 1.25, sk2(), .22)
    return h


_sk2 = None


def sk2():
    global _sk2
    if _sk2 is None or _sk2.name not in bpy.data.materials:
        _sk2 = Mat("blue", BLUE, rough=.24, coat=1.0, sss=.10, scale=.2, radius=(.4, .6, 1.0)).m
    return _sk2


def lights():
    softbox((-4.5, -5, 6.5), (0, 0, 0), 4.5, 1250)
    softbox((5.5, -3, 3), (0, 0, .2), 3, 420, "#DDF3FF", 5)
    softbox((0, 5.5, 4.5), (0, 0, .6), 6, 900, "#BFEBFF", 2.5)


if __name__ == "__main__":
    start(sky=("#8EDCF7", "#EAFBFF"), strength=.55)
    shark()
    lights()
    camera((0, -9.5, 2.3), (0, -.2, .15), 85)
    shoot("shark", clear=OPT.get("CLEAR") == "1")
