"""The look-dev stage: any model in the game's own light, inside Blender. It copies light.gdshaderinc node by node (three
lights LT-1 to LT-3, wetness, warm skin), with the swim and rest cameras (CM-1) over Lagoon water and sand.
  blender --factory-startup -P art/source/scripts/build_lookdev.py -- swimmer,shark_great_white,pickup_shell       (opens it)
  blender -b --factory-startup -P art/source/scripts/build_lookdev.py -- <models> OUT=/tmp/x.png CAM=game|rest|close CLAY=1
Or, in a Blender that is already open: exec(open(path).read(), {"MODELS": ["pickup_shell"], "__file__": path}).
Nothing here is exported. If light.gdshaderinc changes, change `light()` to match and compare with tools/shots/models.tscn."""
import math
import os
import sys

import bpy
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib_style as S  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
opt = dict(a.split("=", 1) for a in args if "=" in a)
models = globals().get("MODELS") or next((a.split(",") for a in args if "=" not in a), ["shark_great_white", "swimmer", "pickup_shell"])
hexes = lambda *h: [S.hex_to_linear("#" + q)[:3] for q in h]
WEAR = ["suit_onepiece", "hat_racer", "eyes_goggles", "face_moustache"]  # the starter outfit: zone colours, print, print size
ZONES = {"Skin": (hexes("f6b58a", "ea9468", "ee7f66"), 0, 0, 1.0), "suit_onepiece": (hexes("ffc21f", "fff6e0", "fff6e0"), 1, .21, 0.0),
         "hat_racer": (hexes("f2412e", "fff6e0", "d2301f"), 4, .15, 0.0), "eyes_goggles": (hexes("27406b", "1c2d4d", "1c2d4d"), 0, 0, 0.0),
         "face_moustache": (hexes("6b3d24", "6b3d24", "6b3d24"), 0, 0, 0.0)}
axes = lambda x, y, z: Vector((x, -z, y))  # the game's axes -> Blender's


class Nodes:
    """Shader maths written as formulas."""
    def __init__(self, tree):
        self.t = tree

    def make(self, kind, op, *inputs):
        n = self.t.nodes.new(kind)
        if op:
            n.operation = op
        for sock, x in zip(n.inputs, inputs):
            if isinstance(x, bpy.types.NodeSocket):
                self.t.links.new(x, sock)
            elif sock.type == "VECTOR" and not hasattr(x, "__len__"):
                sock.default_value = (x, x, x)
            else:
                sock.default_value = x
        return n

    def m(self, op, *q):
        return self.make("ShaderNodeMath", op, *q).outputs[0]

    def v(self, op, *q):
        n = self.make("ShaderNodeVectorMath", op, *q)
        return n.outputs["Value"] if op == "DOT_PRODUCT" else n.outputs["Vector"]

    def by(self, vec, k):  # vector times number
        n = self.t.nodes.new("ShaderNodeVectorMath")
        n.operation = "SCALE"
        for sock, x in ((n.inputs[0], vec), (n.inputs["Scale"], k)):
            if isinstance(x, bpy.types.NodeSocket):
                self.t.links.new(x, sock)
            else:
                sock.default_value = x
        return n.outputs["Vector"]

    def step(self, a, b, x):  # GLSL smoothstep; a and b may be sockets
        k = self.m("DIVIDE", self.m("SUBTRACT", x, a), self.m("SUBTRACT", b, a))
        k = self.m("MINIMUM", self.m("MAXIMUM", k, 0.0), 1.0)
        return self.m("MULTIPLY", self.m("MULTIPLY", k, k), self.m("SUBTRACT", 3.0, self.m("MULTIPLY", 2.0, k)))


def light(name, zones=None, pattern=0, size=0.0, flesh=0.0, flat=None, gloss=.22, clay=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = True
    t = mat.node_tree
    t.nodes.clear()
    q = Nodes(t)
    geo = t.nodes.new("ShaderNodeNewGeometry")
    n, v = geo.outputs["Normal"], geo.outputs["Incoming"]
    paint = t.nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Color" if flat is None else ""
    c, a = paint.outputs["Color"], paint.outputs["Alpha"]
    wet = q.m("MULTIPLY", a, 1.0)
    if flat is not None:
        c, wet = flat, .05
    elif clay:
        c = (.52, .47, .42)
    elif zones:
        rgb = q.make("ShaderNodeSeparateXYZ", None, c)
        r, g, b = rgb.outputs
        first = zones[0]
        if pattern:
            uv = q.make("ShaderNodeSeparateXYZ", None, t.nodes.new("ShaderNodeUVMap").outputs[0]).outputs
            # the importer turns V over once more, so 1 - V is what the shader sees
            y = q.m("SUBTRACT", 1.0, uv[1])
            on = q.m("GREATER_THAN", q.m("SINE", q.m("MULTIPLY", q.m("ADD", y, .02), math.tau / size)), 0.0) if pattern == 1 else q.m("LESS_THAN", q.m("ABSOLUTE", uv[0]), size / 2)
            first = q.v("ADD", q.by(zones[0], q.m("SUBTRACT", 1.0, on)), q.by(zones[1], on))
        c = q.v("ADD", q.v("ADD", q.by(first, r), q.by(zones[1], g)), q.by(zones[2], b))
        shut = q.m("SUBTRACT", 1.0, q.m("MINIMUM", q.m("ADD", q.m("ADD", r, g), b), 1.0))
        tint = (1.42, .92, .74) if flesh else (.84, .95, 1.16)
        c = q.v("MULTIPLY", c, q.v("ADD", (1, 1, 1), q.by(tuple(x - 1 for x in tint), shut)))
    l, rim = axes(-.396, .788, .472).normalized(), axes(.35, .30, -.89).normalized()  # LT-1, LT-3
    sun = q.step(-.40, .82, q.v("DOT_PRODUCT", n, l))
    up = q.m("ADD", q.m("MULTIPLY", q.v("DOT_PRODUCT", n, (0, 0, 1)), .5), .5)
    sea, sky = Vector((.24, .40, .62)), Vector((.38, .47, .68))  # LT-2
    fill = q.v("ADD", sea, q.by(sky - sea, up))
    if flesh:
        fill = q.v("MULTIPLY", fill, (1.34, .98, .80))
    lit = q.v("ADD", fill, q.by((.64, .55, .35), sun))
    if flesh:
        lit = q.v("ADD", lit, q.by((.34, 0, 0), q.m("MULTIPLY", sun, q.m("SUBTRACT", 1.0, sun))))
    face = q.m("MAXIMUM", q.v("DOT_PRODUCT", n, v), 0.0)
    back = q.m("MULTIPLY", q.m("POWER", q.m("SUBTRACT", 1.0, face), 1.6), q.step(-.05, .65, q.v("DOT_PRODUCT", n, rim)))
    back = q.m("MULTIPLY", back, q.m("ADD", .72, q.m("MULTIPLY", wet, .56)))
    h = q.m("MAXIMUM", q.v("DOT_PRODUCT", n, q.v("NORMALIZE", q.v("ADD", l, v))), 0.0)
    glint = q.m("MULTIPLY", q.m("MULTIPLY", q.step(q.m("SUBTRACT", .984, q.m("MULTIPLY", wet, .012)), q.m("ADD", .990, q.m("MULTIPLY", wet, .004)), h), wet), .62)
    shine = q.m("MULTIPLY", q.m("ADD", glint, q.m("MULTIPLY", q.m("MULTIPLY", q.m("POWER", h, 20.0), wet), .20)), q.m("MULTIPLY", sun, gloss * 4.5))
    out = q.v("MULTIPLY", c, lit)
    out = q.v("ADD", out, q.by(q.v("MULTIPLY", q.v("ADD", q.by(c, .6), (.4, .4, .4)), (.80, .95, 1.0)), back))
    out = q.v("ADD", out, q.by(q.v("ADD", q.by(c, .55), (.45, .45, .45)), shine))
    glow = t.nodes.new("ShaderNodeEmission")
    t.links.new(out, glow.inputs[0])
    end = t.nodes.new("ShaderNodeOutputMaterial")
    t.links.new(glow.outputs[0], end.inputs[0])
    return mat


def bring(name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "art/export", name + ".glb"))
    return [o for o in bpy.data.objects if o not in before]


def stage(models, clay=False):
    S.reset_scene()
    scene = bpy.context.scene
    scene.view_settings.view_transform, scene.view_settings.look = "Standard", "None"  # LT-9: linear, no film curve
    world = bpy.data.worlds.new("sky")
    world.use_nodes = True
    next(n for n in world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = S.hex_to_linear("#7FD6EA")
    scene.world = world
    span = 4.2
    for i, name in enumerate(models):
        x = (i - (len(models) - 1) / 2) * span
        parts = [(o, name) for o in bring(name)]
        if name == "swimmer":
            for w in WEAR:
                parts += [(o, w) for o in bring("cosmetics/" + w)]
        for o, src in parts:
            if o.parent is None:
                o.location.x += x
            if o.type != "MESH":
                o.hide_render = True
                continue
            kind = o.name.split(".")[0]
            if kind in ("Tube", "Board") or kind.startswith("Icosphere"):
                o.hide_render = o.hide_viewport = True
                continue
            z = ZONES.get(src if src in WEAR else kind)
            o.data.materials.clear()
            o.data.materials.append(light("light " + src + kind, z[0], z[1], z[2], z[3], clay=clay) if z else light("light " + src + kind, clay=clay))
    for title, where, size, col in (("Water", (0, 0, -.30), 60, S.PALETTE["water"]), ("Sand", (0, 24, -.28), 30, S.PALETTE["sand"])):
        bpy.ops.mesh.primitive_plane_add(size=size, location=where)
        o = bpy.context.object
        o.name = title
        mat = bpy.data.materials.new(title)
        mat.use_nodes = True
        t = mat.node_tree
        t.nodes.clear()
        glow, end = t.nodes.new("ShaderNodeEmission"), t.nodes.new("ShaderNodeOutputMaterial")
        glow.inputs[0].default_value = S.hex_to_linear(col)
        t.links.new(glow.outputs[0], end.inputs[0])
        o.data.materials.append(mat)
    wide = max(1, len(models)) * span
    for title, at, look, ortho in (("game", (0, -11, 26), (0, 3.5, 0), 0), ("rest", (0, -6.5, 9.5), (0, .5, 0), 0), ("close", (0, -14.5, 26), (0, .3, .5), wide)):
        cam = bpy.data.cameras.new(title)
        ob = bpy.data.objects.new(title, cam)
        scene.collection.objects.link(ob)
        ob.location = at
        ob.rotation_euler = (Vector(look) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        cam.sensor_fit, cam.angle = "HORIZONTAL", math.radians(40)  # CM-1, keep width
        if ortho:
            cam.type, cam.ortho_scale = "ORTHO", ortho
    scene.camera = bpy.data.objects[opt.get("CAM", "close")]
    portrait = opt.get("CAM", "close") != "close"
    scene.render.resolution_x, scene.render.resolution_y = (720, 1560) if portrait else (1500, 640)
    return scene


scene = stage(models, "CLAY" in opt)
if "OUT" in opt:
    scene.render.filepath = os.path.abspath(opt["OUT"])
    bpy.ops.render.render(write_still=True)
