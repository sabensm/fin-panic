"""Round three's cast: the game's own shark and swimmer, smoothed, posed and lit for film, and an open sea for them.
Numbers in poses are the game's: degrees about the model's axes as Godot has them (x right, y up, z back)."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../r2"))
from studio import *
import studio
AX = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))  # Godot axes -> Blender axes


def paint(name, zones=None, pattern=0, size=.2, flesh=False, coat=1.1):
    m = Mat(name, WHITE, rough=.3, coat=.6)
    at = m.n("ShaderNodeVertexColor", layer_name="Color")
    c, wet = at.outputs["Color"], at.outputs["Alpha"]
    if zones:
        a, b, d = [lin(z) for z in zones]
        s = m.n("ShaderNodeSeparateColor")
        m.ln(c, s.inputs[0])
        if pattern:
            u = m.n("ShaderNodeSeparateXYZ")
            m.ln(m.n("ShaderNodeUVMap").outputs[0], u.inputs[0])
            y = m.math("SUBTRACT", 1.0, u.outputs[1])
            if pattern == 1:
                k = m.math("SINE", m.math("MULTIPLY", m.math("ADD", y, .02), math.tau / size))
            else:
                k = m.math("SUBTRACT", size * .5, m.math("ABSOLUTE", u.outputs[0]))
            a = m.mix(m.step(-.02 if pattern == 1 else -.003, .02 if pattern == 1 else .003, k), a, b)
        def part(col, k):
            v = m.n("ShaderNodeVectorMath", operation="SCALE")
            if isinstance(col, bpy.types.NodeSocket):
                m.ln(col, v.inputs[0])
            else:
                v.inputs[0].default_value = col[:3]
            m.ln(k, v.inputs["Scale"])
            return v.outputs[0]
        def add(p, q):
            v = m.n("ShaderNodeVectorMath", operation="ADD")
            m.ln(p, v.inputs[0]); m.ln(q, v.inputs[1])
            return v.outputs[0]
        c = add(add(part(a, s.outputs[0]), part(b, s.outputs[1])), part(d, s.outputs[2]))
    g = m.n("ShaderNodeHueSaturation")
    g.inputs["Saturation"].default_value = 1.12
    m.ln(c, g.inputs["Color"])
    m.color(g.outputs[0])
    m.ln(m.math("SUBTRACT", .62, m.math("MULTIPLY", wet, .5)), m.p.inputs["Roughness"])
    m.ln(m.math("MULTIPLY", wet, coat), m.p.inputs["Coat Weight"])
    if flesh:
        m.p.inputs["Subsurface Weight"].default_value = .25
        m.p.inputs["Subsurface Radius"].default_value = (1, .35, .2)
        m.p.inputs["Subsurface Scale"].default_value = .05
    return m


class Actor:
    def __init__(self, glb, mat, keep=None):
        self.rig, self.parts = None, []
        self.add(glb, mat, keep)

    def add(self, glb, mat, keep=None):
        old = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "art/export", glb + ".glb"))
        new = [o for o in bpy.data.objects if o not in old]
        rig = next(o for o in new if o.type == "ARMATURE")
        for o in new:
            if o.type != "MESH":
                continue
            base = o.name.split(".")[0]
            if base == "Icosphere" or (keep and base not in keep):
                bpy.data.objects.remove(o)
                continue
            o.data.materials.clear()
            o.data.materials.append((mat[base] if isinstance(mat, dict) else mat).m)
            # split edges carry hard colour borders: weld the skin, keep the colours on corners
            w = o.modifiers.new("smooth", "SUBSURF")
            w.levels = w.render_levels = 1
            w.boundary_smooth = "PRESERVE_CORNERS"
            if self.rig:
                for q in o.modifiers:
                    if q.type == "ARMATURE":
                        q.object = self.rig
                o.parent = self.rig
            self.parts.append(o)
        if self.rig:
            bpy.data.objects.remove(rig)
        else:
            self.rig = rig
            for b in rig.pose.bones:
                b.rotation_mode = "QUATERNION"

    def turn(self, bone, deg):
        b = self.rig.pose.bones[bone]
        q = AX @ Euler([math.radians(d) for d in deg], "YXZ").to_matrix() @ AX.inverted()
        r = b.bone.matrix_local.to_3x3()
        b.rotation_quaternion = (r.inverted() @ q @ r).to_quaternion()

    def shift(self, bone, by):
        b = self.rig.pose.bones[bone]
        b.location = b.bone.matrix_local.to_3x3().inverted() @ (AX @ Vector(by))

    def stretch(self, bone, by):
        b = self.rig.pose.bones[bone]
        v = b.bone.matrix_local.to_3x3().inverted() @ (AX @ Vector(by))
        b.scale = [max(.001, abs(c)) for c in v]

    def place(self, at, rot=(0, 0, 0), k=1.0):
        e = bpy.data.objects.new("stage", None)
        bpy.context.collection.objects.link(e)
        self.rig.parent = e
        e.location, e.rotation_euler, e.scale = at, [math.radians(r) for r in rot], (k, k, k)
        return e


def rest_pose(o):
    """Remember where every point was before posing, and which points are bare skin (not lids), for tiger_paint."""
    me = o.data
    at, bare = me.attributes.new("rest", "FLOAT_VECTOR", "POINT"), me.attributes.new("bare", "FLOAT", "POINT")
    at.data.foreach_set("vector", [c for v in me.vertices for c in v.co])
    lids = {g.index for g in o.vertex_groups if g.name.startswith("lid")}
    bare.data.foreach_set("value", [0.0 if any(g.group in lids for g in v.groups) else 1.0 for v in me.vertices])


def tiger_paint(ink="#4A1A0E"):
    """The film Tiger's skin: its vertex colours, with stripes drawn over the orange only, sharp at any size."""
    m = paint("shark", coat=.32)
    m.p.inputs["Specular IOR Level"].default_value = .22  # else the sky whites out its back
    M = m.math
    s = m.n("ShaderNodeSeparateXYZ")
    m.ln(m.n("ShaderNodeAttribute", attribute_name="rest").outputs["Vector"], s.inputs[0])
    x, y, z = M("ABSOLUTE", s.outputs[0]), s.outputs[1], s.outputs[2]
    a = M("ARCTAN2", x, M("ADD", z, .05))
    best = None
    # bows over the brow and back: (y, how far down the side, half width); past the fin they start beside it
    for i, (y0, reach, fat) in enumerate(((1.50, .62, .050), (1.24, .84, .060), (.98, 1.05, .064), (.70, 1.25, .066), (.40, 1.15, .066), (.08, 1.3, .066), (-.24, 1.15, .064),
                                          (-.56, 1.4, .062), (-.88, 1.2, .060), (-1.2, 1.5, .056), (-1.5, 1.4, .05), (-1.8, 1.4, .045))):
        k = M("DIVIDE", a, reach)
        wide = M("SUBTRACT", M("MULTIPLY", M("SQRT", M("MAXIMUM", 0.0, M("SUBTRACT", 1.0, M("MULTIPLY", k, k)))), fat), .004)
        d = M("SUBTRACT", M("ABSOLUTE", M("SUBTRACT", M("SUBTRACT", y, y0), M("MULTIPLY", M("MULTIPLY", a, a), .16))), wide)
        if -.6 < y0 < .5:
            d = M("MAXIMUM", d, M("SUBTRACT", .34, a))
        best = d if best is None else M("MINIMUM", best, d)
    for z0, x0, fat in ((.225, .23, .040), (.095, .30, .034)):  # whisker marks, coming in from the cheeks
        q = M("SUBTRACT", x, x0)
        f = M("MINIMUM", 1.0, M("MAXIMUM", 0.0, M("DIVIDE", q, .462 - x0)))  # a teardrop: sharp inside, round by the eye
        wide = M("SUBTRACT", M("MULTIPLY", M("MULTIPLY", M("POWER", f, .8), M("SQRT", M("SUBTRACT", 1.0, M("POWER", f, 5.0)))), fat * 1.15), .004)
        d = M("SUBTRACT", M("ABSOLUTE", M("SUBTRACT", M("SUBTRACT", z, z0), M("MULTIPLY", q, .18))), wide)
        best = M("MINIMUM", best, M("MAXIMUM", d, M("SUBTRACT", 1.45, y)))
    best = M("MAXIMUM", best, M("SUBTRACT", x, .72))  # none on the fins
    k = m.math("SUBTRACT", 1.0, m.step(-.003, .003, best))
    c = m.n("ShaderNodeSeparateColor")
    at = m.n("ShaderNodeVertexColor", layer_name="Color")
    m.ln(at.outputs["Color"], c.inputs[0])
    k = M("MULTIPLY", k, M("MULTIPLY", M("GREATER_THAN", c.outputs[0], .45), M("LESS_THAN", c.outputs[2], .16)))
    k = M("MULTIPLY", k, m.n("ShaderNodeAttribute", attribute_name="bare").outputs["Fac"])
    old = m.p.inputs["Base Color"].links[0].from_socket
    # the upper lip: one clean edge just above the painted one
    lip = M("MULTIPLY", M("SUBTRACT", 1.0, m.step(.040, .046, z)), M("MULTIPLY", M("GREATER_THAN", z, -.02), m.step(1.34, 1.38, y)))
    lip = M("MULTIPLY", lip, M("MULTIPLY", M("GREATER_THAN", c.outputs[0], .45), m.n("ShaderNodeAttribute", attribute_name="bare").outputs["Fac"]))
    m.color(m.mix(lip, m.mix(k, old, ink), "#FFF7E4"))
    return m


def shark(kind="great_white", open_=1.0, scowl=.5, gaze=(0, .6), lick=0.0, tilt=44, jaw=38, fins=0, look=0):
    fine = os.path.join(ROOT, "tools/out/hero/shark_" + kind)  # hero.py
    film = os.path.exists(fine + ".glb")
    a = Actor(fine if film else "shark_" + kind, tiger_paint() if film else paint("shark", coat=.7), ["Body"] if film else None)
    if film:
        for o in a.parts:
            rest_pose(o)
            o.modifiers.remove(o.modifiers["smooth"])
    t = open_ * tilt
    a.turn("head", (t, 0, 0))
    a.turn("jaw", (-open_ * jaw, 0, 0))
    for side, s in (("L", 1), ("R", -1)):
        a.turn("pupil" + side, (-t * .55 + look, s * gaze[1] * 16 - gaze[0] * 14, 0))
        a.turn("lid" + side, (-34 * scowl, 0, s * 14 * scowl))
        a.turn("fin" + side, (0, 0, s * fins))
    a.stretch("tongue", [.3 + lick * .7] * 3)
    return a


def swimmer(her=False, yell=1.0, eyes=(0, 0), hat=True, walrus=False, goggles=True):
    a = Actor("swimmer", paint("skin", ("#F6B58A", "#EA9468", "#EE7F66"), flesh=True), ["Skin"])
    face = paint("face")
    old = a.rig
    a.add("swimmer", face, ["Face"])
    if her:
        a.add("cosmetics/hair_pony_hat" if hat else "cosmetics/hair_pony", paint("hair", ("#7A3E1D",) * 3))
    a.add("cosmetics/suit_onepiece" if not her else "cosmetics/suit_racer", paint("suit", ("#FFC21F", "#FFF6E0", "#FFF6E0"), 1, .21))
    if hat:
        a.add("cosmetics/hat_racer", paint("cap", ("#F2412E", "#FFF6E0", "#D2301F"), 4, .15))
    if goggles:
        a.add("cosmetics/eyes_goggles", paint("gog", ("#27406B", "#1C2D4D", "#1C2D4D")))
    if walrus:
        a.add("cosmetics/face_moustache", paint("tache", ("#6B3D24",) * 3))
    for side, s in (("L", 1), ("R", -1)):
        a.shift("pupil" + side, (eyes[0] * .045 - s * .012, eyes[1] * .05, 0))
        a.stretch("lid" + side, (.02, .02, .02))
        a.shift("brow" + side, (0, .035, 0))
        a.turn("brow" + side, (0, 0, -s * 18))
    a.stretch("mouth", (.75 + yell * .35, .22 + yell * .9, 1 + .25 * max(0, yell - 1)))
    return a


def sea(height, x=(-30, 30), y=(-14, 40), n=(520, 460), foam=None, name="sea", deep="#0757B8", mid="#0C93DE", thin="#35DCE6"):
    """Open water from height(X, Y); foam(X, Y, Z) 0..1 whitens it. Colour runs from deep troughs to glowing thin crests."""
    import numpy as np
    # finer rows near the camera
    u = np.linspace(0, 1, n[1]); Yv = y[0] + (y[1] - y[0]) * u ** 1.6
    Xv = np.linspace(-1, 1, n[0]); Xv = np.sign(Xv) * np.abs(Xv) ** 1.5 * max(-x[0], x[1])
    X, Y = np.meshgrid(Xv, Yv)
    Z = height(X, Y)
    F = np.clip(foam(X, Y, Z), 0, 1) if foam else np.zeros_like(Z)
    Z = Z + F * .06
    me = bpy.data.meshes.new(name)
    a, b = n
    i = np.arange(a * (b - 1)).reshape(b - 1, a)[:, :-1].ravel()
    me.from_pydata(np.stack([X, Y, Z], -1).reshape(-1, 3).tolist(), [], np.stack([i, i + 1, i + a + 1, i + a], 1).tolist())
    c = me.attributes.new("foam", "FLOAT", "POINT")
    c.data.foreach_set("value", F.ravel().astype("f"))
    m = Mat("sea", mid, rough=.07, coat=.5, coat_rough=.03)
    m.p.inputs["Specular IOR Level"].default_value = .5
    z = m.xyz()[2]
    k1, k2 = m.step(-.7, .5, z), m.step(.3, 3.0, z)
    col = m.mix(k2, m.mix(k1, deep, mid), thin)
    fa = m.n("ShaderNodeAttribute", attribute_name="foam")
    v = m.n("ShaderNodeTexVoronoi", feature="SMOOTH_F1")
    v.inputs["Scale"].default_value = 2.6
    warp = m.n("ShaderNodeTexCoord").outputs["Object"]
    m.ln(warp, v.inputs["Vector"])
    f = m.step(.42, .50, m.math("ADD", fa.outputs["Fac"], m.math("MULTIPLY", m.math("SUBTRACT", v.outputs[0], .45), .75)))
    m.color(m.mix(f, col, "#FFFFFF"))
    m.ln(m.math("ADD", .07, m.math("MULTIPLY", f, .5)), m.p.inputs["Roughness"])
    m.bump(m.math("ADD", m.noise(1.1, 2.0), m.math("MULTIPLY", m.noise(4.0, 2.0), .22)), .35, .22)
    return obj(name, me, m)


_foam = None


def bubbles(pts, name="foam", voxel=.05):
    """White water: balls [(x, y, z, r)] melted into one soft cloud."""
    global _foam
    if _foam is None or _foam.name not in bpy.data.materials:
        _foam = Mat("froth", "#FFFFFF", rough=.4, coat=.3, sss=.35, scale=.25, radius=(.6, .9, 1)).m
    bs = []
    for x, y, z, r in pts:
        b = ball("b", r, None, n=20)
        b.data.transform(Matrix.Translation((x, y, z)))
        bs.append(b)
    return melt(bs, voxel, 4, name, _foam)


def spray(pts):
    w = Mat("drop", "#F2FCFF", rough=.04, coat=1.0)
    w.p.inputs["Transmission Weight"].default_value = .45
    w.p.inputs["IOR"].default_value = 1.33
    for x, y, z, r in pts:
        ball("drop", r, w, (x, y, z), (1, 1, 1.12), 24)


def crown(R, at, rx, ry, n, high, out=.5, thick=.15, a0=0.0, a1=360.0, base=1.0):
    """A splash: a low lumpy collar of froth lying on the water, with tapering tongues thrown up and out of it.
    Returns balls for bubbles()."""
    pts = []
    for i in range(n * 9):
        a = math.radians(a0 + (a1 - a0) * R.random())
        k = 1 + (R.random() - .5) * .26
        r = thick * base * (.45 + .75 * R.random() ** 2)
        pts.append((at[0] + math.cos(a) * rx * k, at[1] + math.sin(a) * ry * k, at[2] + r * .15, r))
    for i in range(n):
        a = math.radians(a0 + (a1 - a0) * (i + .2 + .6 * R.random()) / n)
        h, o = high * (.45 + .75 * R.random()), out * (.7 + .6 * R.random())
        w = thick * (.55 + .5 * R.random())
        side = (R.random() - .5) * .35
        m = 26
        for q in range(m):
            t = q / (m - 1)
            g = o * t * 1.0
            z = h * (1.75 * t - .80 * t * t)
            r = w * (.42 + .58 * (1 - t) ** 1.6 + .30 * math.exp(-((t - 1) / .13) ** 2))  # a neck, then a round bead
            pts.append((at[0] + math.cos(a + side * t) * (rx + g), at[1] + math.sin(a + side * t) * (ry + g), at[2] + z, r))
        e = R.random()  # the drop that has just let go
        pts.append((at[0] + math.cos(a + side) * (rx + o * 1.22), at[1] + math.sin(a + side) * (ry + o * 1.22), at[2] + h * (1.02 + .12 * e), w * (.45 + .25 * e)))
    return pts
