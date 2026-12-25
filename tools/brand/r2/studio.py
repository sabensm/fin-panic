"""The photo studio for the Chomp Chase brand art: materials, light, water and camera for Cycles. Metres are arbitrary; Z is up.
Every picture is a script:  blender -b --factory-startup -P tools/brand/r2/<picture>.py -- [RES=1024] [SPP=96] [OUT=name]"""
import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix, Euler
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../.."))
OPT = dict(a.split("=", 1) for a in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) if "=" in a)
NIGHT = OPT.get("NIGHT") == "1"
RES, SPP = int(OPT.get("RES", 512)), int(OPT.get("SPP", 48))

CORAL, RED, YELLOW, WHITE = "#FF4B3A", "#F5291F", "#FFC41A", "#FFFDF8"
BLUE, DEEP, AQUA, NAVY = "#0A8CF0", "#0C55C4", "#25C8F0", "#0E2A5C"
PINK, GUM, THROAT, BELLY = "#FF8FA8", "#F0557A", "#5A0A24", "#F3FAFF"


def lin(h, a=1.0):
    v = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in v) + (a,)


def start(sky=("#BFEFFF", "#3AA7F0"), strength=.55):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    try:
        p = bpy.context.preferences.addons["cycles"].preferences
        p.compute_device_type = "METAL"
        p.get_devices()
        for d in p.devices:
            d.use = True
        s.cycles.device = "GPU"
    except Exception as e:
        print("CPU", e)
    s.cycles.samples, s.cycles.use_denoising = SPP, True
    s.cycles.max_bounces = 8
    s.render.resolution_x = s.render.resolution_y = RES
    s.view_settings.view_transform = "Khronos PBR Neutral"
    s.view_settings.exposure = 0.0 if NIGHT else -.42
    w = bpy.data.worlds.new("w")
    s.world = w
    if NIGHT:
        sky, strength = ("#0B2A6B", "#2A6BD8"), strength * .6
    w.use_nodes = True
    t = w.node_tree
    bg = next(n for n in t.nodes if n.type == "BACKGROUND")
    tc, sep, ramp = t.nodes.new("ShaderNodeTexCoord"), t.nodes.new("ShaderNodeSeparateXYZ"), t.nodes.new("ShaderNodeValToRGB")
    t.links.new(tc.outputs["Generated"], sep.inputs[0])
    t.links.new(sep.outputs[2], ramp.inputs[0])
    ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[1].color = lin(sky[0]), lin(sky[1])
    t.links.new(ramp.outputs[0], bg.inputs[0])
    bg.inputs[1].default_value = strength
    return s


def softbox(at, to, size, power, col="#FFFFFF", size_y=None, spread=None):
    d = bpy.data.lights.new("box", "AREA")
    d.shape, d.size, d.size_y = "RECTANGLE", size, size_y or size
    d.energy, d.color = power, lin(col)[:3]
    if spread:
        d.spread = math.radians(spread)
    o = bpy.data.objects.new("box", d)
    bpy.context.collection.objects.link(o)
    o.location = at
    o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    return o


def sun(rot, power=3.0, angle=4, col="#FFF3DC"):
    d = bpy.data.lights.new("sun", "SUN")
    d.energy, d.angle, d.color = power * (.62 if NIGHT else 1), math.radians(angle), lin(col)[:3]
    o = bpy.data.objects.new("sun", d)
    bpy.context.collection.objects.link(o)
    o.rotation_euler = Euler([math.radians(r) for r in rot])
    return o


def camera(at, to, lens=70, ortho=None, roll=0.0, shift=(0, 0)):
    c = bpy.data.cameras.new("cam")
    o = bpy.data.objects.new("cam", c)
    bpy.context.collection.objects.link(o)
    o.location = at
    q = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y")
    o.rotation_euler = (q.to_matrix() @ Matrix.Rotation(math.radians(roll), 3, "Z")).to_euler()
    c.lens, c.shift_x, c.shift_y = lens, *shift
    if ortho:
        c.type, c.ortho_scale = "ORTHO", ortho
    bpy.context.scene.camera = o
    return o


class Mat:
    """A Principled material with small helpers for procedural colour."""
    def __init__(self, name, col=WHITE, rough=.25, coat=1.0, sss=.0, sss_col=None, bevel=0.0, **kw):
        self.m = bpy.data.materials.new(name)
        self.m.use_nodes = True
        self.t = self.m.node_tree
        self.p = next(n for n in self.t.nodes if n.type == "BSDF_PRINCIPLED")
        i = self.p.inputs
        i["Base Color"].default_value = lin(col)
        i["Roughness"].default_value = rough
        i["Coat Weight"].default_value = coat
        i["Coat Roughness"].default_value = kw.get("coat_rough", .04)
        if sss:
            i["Subsurface Weight"].default_value = sss
            i["Subsurface Radius"].default_value = kw.get("radius", (1.0, .35, .25))
            i["Subsurface Scale"].default_value = kw.get("scale", .12)
        if bevel:
            b = self.n("ShaderNodeBevel")
            b.samples = 8
            b.inputs["Radius"].default_value = bevel
            self.ln(b.outputs[0], i["Normal"])
            self.ln(b.outputs[0], i["Coat Normal"])
            self.bev = b

    def n(self, kind, **kw):
        x = self.t.nodes.new(kind)
        for k, v in kw.items():
            setattr(x, k, v)
        return x

    def ln(self, a, b):
        self.t.links.new(a, b)

    def math(self, op, a, b=0.0, c=None):
        x = self.n("ShaderNodeMath", operation=op)
        for s, v in zip(x.inputs, (a, b, c)):
            if v is None:
                continue
            if isinstance(v, bpy.types.NodeSocket):
                self.ln(v, s)
            else:
                s.default_value = v
        return x.outputs[0]

    def xyz(self, kind="Object"):
        s = self.n("ShaderNodeSeparateXYZ")
        self.ln(self.n("ShaderNodeTexCoord").outputs[kind], s.inputs[0])
        return s.outputs

    def step(self, a, b, x):
        r = self.n("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        self.ln(x, r.inputs["Value"])
        r.inputs["From Min"].default_value, r.inputs["From Max"].default_value = a, b
        return r.outputs[0]

    def mix(self, k, a, b):
        x = self.n("ShaderNodeMix", data_type="RGBA")
        cs = [s for s in x.inputs if s.type == "RGBA"]
        for s, v in ((x.inputs[0], k), (cs[0], a), (cs[1], b)):
            if isinstance(v, bpy.types.NodeSocket):
                self.ln(v, s)
            else:
                s.default_value = lin(v) if isinstance(v, str) else v
        return next(s for s in x.outputs if s.type == "RGBA")

    def color(self, s):
        self.ln(s, self.p.inputs["Base Color"])

    def noise(self, scale, detail=2.0, vec=None, dist=0.0):
        x = self.n("ShaderNodeTexNoise")
        x.inputs["Scale"].default_value, x.inputs["Detail"].default_value, x.inputs["Distortion"].default_value = scale, detail, dist
        self.ln(vec or self.n("ShaderNodeTexCoord").outputs["Object"], x.inputs["Vector"])
        return x.outputs[0]

    def bump(self, h, strength=.3, dist=.05):
        b = self.n("ShaderNodeBump")
        b.inputs["Strength"].default_value, b.inputs["Distance"].default_value = strength, dist
        self.ln(h, b.inputs["Height"])
        if hasattr(self, "bev"):
            self.ln(self.bev.outputs[0], b.inputs["Normal"])
        self.ln(b.outputs[0], self.p.inputs["Normal"])
        self.ln(b.outputs[0], self.p.inputs["Coat Normal"])


def obj(name, me, mat=None, smooth=True):
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    if mat:
        me.materials.append(mat.m if isinstance(mat, Mat) else mat)
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    return o


def grid(name, f, nu, nv, mat=None, wrap_u=True, wrap_v=False):
    """A surface from f(u, v) -> xyz, u and v in 0..1."""
    vs = [f(i / (nu if wrap_u else nu - 1), j / (nv if wrap_v else nv - 1)) for j in range(nv) for i in range(nu)]
    fs = [(j * nu + i, j * nu + (i + 1) % nu, ((j + 1) % nv) * nu + (i + 1) % nu, ((j + 1) % nv) * nu + i)
          for j in range(nv if wrap_v else nv - 1) for i in range(nu if wrap_u else nu - 1)]
    me = bpy.data.meshes.new(name)
    me.from_pydata(vs, [], fs)
    me.update()
    return obj(name, me, mat)


def torus(name, R, r, mat=None, nu=256, nv=96, flat=1.0):
    return grid(name, lambda u, v: ((R + r * math.cos(v * math.tau)) * math.cos(u * math.tau), (R + r * math.cos(v * math.tau)) * math.sin(u * math.tau), flat * r * math.sin(v * math.tau)), nu, nv, mat, True, True)


def ball(name, r, mat=None, at=(0, 0, 0), scale=(1, 1, 1), n=96):
    o = grid(name, lambda u, v: (r * math.sin(max(v, 1e-4) * math.pi * .9999) * math.cos(u * math.tau), r * math.sin(max(v, 1e-4) * math.pi * .9999) * math.sin(u * math.tau), -r * math.cos(v * math.pi)), n, n // 2 + 1, mat)
    o.location, o.scale = at, scale
    return o


def tube(name, pts, r, mat=None, closed=False, res=24, flat=1.0):
    """A round pipe through points; r = number or list."""
    c = bpy.data.curves.new(name, "CURVE")
    c.dimensions, c.bevel_depth, c.bevel_resolution, c.use_fill_caps = "3D", 1.0, res, True
    c.resolution_u = 1
    s = c.splines.new("POLY")
    s.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        s.points[i].co = (*p, 1)
        s.points[i].radius = r[i] if hasattr(r, "__len__") else r
    s.use_cyclic_u = closed
    o = bpy.data.objects.new(name, c)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o)
    bpy.data.objects.remove(o)
    return obj(name, me, mat)


def prism(name, pts, z0, z1, mat=None):
    """A flat outline pushed through z0..z1."""
    bm = bmesh.new()
    lo = [bm.verts.new((x, y, z0)) for x, y in pts]
    hi = [bm.verts.new((x, y, z1)) for x, y in pts]
    n = len(pts)
    bm.faces.new(lo[::-1])
    bm.faces.new(hi)
    for i in range(n):
        bm.faces.new((lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    return obj(name, me, mat, False)


def apply(o):
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    o.modifiers.clear()
    o.data = me
    return o


def cut(o, cutter, op="DIFFERENCE", keep=False):
    m = o.modifiers.new("b", "BOOLEAN")
    m.object, m.operation, m.solver = cutter, op, "EXACT"
    try:
        m.material_mode = "TRANSFER"
    except Exception:
        pass
    apply(o)
    if not keep:
        bpy.data.objects.remove(cutter)
    return o


def melt(objs, voxel, smooth=6, name="melt", mat=None, sub=0):
    """Weld shapes into one soft skin."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    r = o.modifiers.new("r", "REMESH")
    r.mode, r.voxel_size, r.use_smooth_shade = "VOXEL", voxel, True
    if smooth:
        s = o.modifiers.new("s", "SMOOTH")
        s.factor, s.iterations = .5, smooth
    if sub:
        o.modifiers.new("u", "SUBSURF").render_levels = sub
    apply(o)
    o.name = name
    o.data.materials.clear()
    if mat:
        o.data.materials.append(mat.m if isinstance(mat, Mat) else mat)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def bite_shape(cx, cy, R, a0, a1, n, depth=None, steps=14):
    """The outline of a mouthful: an arc from a0 to a1 (degrees) made of n tooth scoops."""
    out, depth = [], depth or (.12 if n > 7 else .18)
    for k in range(n):
        for i in range(steps):
            f = i / steps
            a = math.radians(a0 + (a1 - a0) * (k + f) / n)
            r = R * (1 - depth) + R * depth * math.sin(math.pi * f) ** .62
            out.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return out


def pool(size=40, col=(AQUA, "#0A8FE8"), scale=.55, net=.55, z=0.0, wave=.35, seed=0.0, gloss=.0, thin=.07):
    if NIGHT:
        col = ("#0B4FB8", "#04205E")
    """Sunlit water from above: a bright caustic net over two blues, wet and rippled."""
    m = Mat("pool", AQUA, rough=.32, coat=gloss, coat_rough=.06)
    m.p.inputs["Specular IOR Level"].default_value = .22
    tc = m.n("ShaderNodeTexCoord").outputs["Object"]
    mp = m.n("ShaderNodeMapping")
    mp.inputs["Location"].default_value = (seed, seed * .7, 0)
    m.ln(tc, mp.inputs[0])
    big = m.noise(.16 * scale / .55, 1.0, mp.outputs[0])
    warp = m.n("ShaderNodeTexNoise")
    warp.inputs["Scale"].default_value = scale * 1.4
    m.ln(mp.outputs[0], warp.inputs["Vector"])
    add = m.n("ShaderNodeVectorMath", operation="MULTIPLY_ADD")
    m.ln(warp.outputs["Color"], add.inputs[0])
    add.inputs[1].default_value = (1.3, 1.3, 0)
    m.ln(mp.outputs[0], add.inputs[2])
    v = m.n("ShaderNodeTexVoronoi", feature="DISTANCE_TO_EDGE")
    v.inputs["Scale"].default_value = scale
    m.ln(add.outputs[0], v.inputs["Vector"])
    line = m.math("SUBTRACT", 1.0, m.step(0.0, thin, v.outputs[0]))
    line = m.math("MULTIPLY", m.math("POWER", line, 1.25), net)
    base = m.mix(m.step(.36, .64, big), col[0], col[1])
    m.color(m.mix(line, base, "#39C6FF" if NIGHT else "#D8FBFF"))
    m.bump(m.noise(scale * 1.7, 1.5, mp.outputs[0]), wave, .25)
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, z))
    o = bpy.context.object
    o.data.materials.append(m.m)
    return o


def shoot(name, w=1.0, h=1.0, clear=False):
    s = bpy.context.scene
    s.render.resolution_x, s.render.resolution_y = int(RES * w), int(RES * h)
    s.render.film_transparent = clear
    s.render.image_settings.color_mode = "RGBA" if clear else "RGB"
    s.render.filepath = os.path.join(ROOT, "tools/out/r2", OPT.get("OUT", name) + ".png")
    bpy.ops.render.render(write_still=True)
    print("SAVED", s.render.filepath)
