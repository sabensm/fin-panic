"""Soft low-poly character kit: everything a character build script needs (run inside Blender).

The look (Mike, 2026-12-21): simple chunky shapes like Sneaky Sasquatch, but "low poly shouldn't mean you see
triangles". So a shape is laid out as a coarse cage, rounded with subdivision and shaded smooth; colour is flat and
changes along clean curves; soft shading in the creases is painted into the vertices. No textures.

A `Sculpt` collects pieces into ONE mesh. Every face has a colour and every vertex its bone weights.
`finish()` makes the mesh, `skeleton()` builds the armature and binds meshes to it.
Axes while modelling (Blender): +Y forward, +Z up, +X right. After the +Y-up GLB export that is Godot's -Z forward.
"""
import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import lib_style as S

ZONES = {"A": (1, 0, 0), "B": (0, 1, 0), "C": (0, 0, 1)}  # recolourable parts: the game's shader swaps in real colours


def lerp(a, b, t):
    return a + (b - a) * t


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def rgb(c):
    return ZONES[c] if c in ZONES else S.hex_to_linear(c)[:3]


def spline(pts, closed=True, per=8):
    """The curve subdivision pulls a cage outline to (cubic B-spline), as points."""
    n, out = len(pts), []
    pts = [Vector(p) for p in pts]
    for i in range(n if closed else n - 1):
        p = [pts[(i + k) % n] if closed else pts[min(n - 1, max(0, i + k))] for k in (-1, 0, 1, 2)]
        for s in range(per):
            t = s / per
            out.append((p[0] * (1 - t) ** 3 + p[1] * (3 * t ** 3 - 6 * t * t + 4) + p[2] * (-3 * t ** 3 + 3 * t * t + 3 * t + 1) + p[3] * t ** 3) / 6)
    return out


class Loft:
    """A closed body made of rings along Y. Station = (y, half_width, top_z, bottom_z)."""

    def __init__(self, stations, sides=8):
        self.st = sorted(stations, key=lambda s: -s[0])  # nose first
        self.n = sides

    def angle(self, j):
        return 2.0 * math.pi * (j + 0.5) / self.n

    def at(self, y):
        st = self.st
        if y >= st[0][0]:
            return st[0]
        for a, b in zip(st, st[1:]):
            if y >= b[0]:
                t = (a[0] - y) / (a[0] - b[0])
                return tuple(lerp(p, q, t) for p, q in zip(a, b))
        return st[-1]

    def corner(self, y, j):
        _, hw, top, bot = self.at(y)
        mid, half = (top + bot) * 0.5, (top - bot) * 0.5
        a, k = self.angle(j), 1.0 / math.cos(math.pi / self.n)
        return Vector((math.cos(a) * hw * k, y, mid + math.sin(a) * half * k))


class Sculpt:
    def __init__(self, seed=1):
        self.v, self.w, self.f, self.c = [], [], [], []
        self.rng = random.Random(seed)

    # -- basics
    def add(self, verts, faces, color, weight):
        """color: a colour, or a list with one per face. weight: bone name, or fn(co) -> {bone: w}."""
        base = len(self.v)
        for p in verts:
            p = Vector(p)
            self.v.append(p)
            self.w.append(weight(p) if callable(weight) else {weight: 1.0})
        self.f += [[base + k for k in f] for f in faces]
        self.c += list(color) if isinstance(color, (list, tuple)) else [color] * len(faces)
        return BVHTree.FromPolygons([tuple(p) for p in verts], [list(f) for f in faces])

    def cage(self, verts, faces, color, weight, levels=2):
        """Round a coarse cage off with subdivision; colours stay sharp along the cage's edges."""
        cols = list(color) if isinstance(color, (list, tuple)) else [color] * len(faces)
        names = sorted(set(cols))
        bm = bmesh.new()
        bv = [bm.verts.new(p) for p in verts]
        tag = bm.faces.layers.int.new("tag")
        for f, c in zip(faces, cols):
            bm.faces.new([bv[k] for k in f])[tag] = names.index(c)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new("cage")
        bm.to_mesh(me)
        bm.free()
        ob = bpy.data.objects.new("cage", me)
        bpy.context.scene.collection.objects.link(ob)
        mod = ob.modifiers.new("Round", "SUBSURF")
        mod.levels = mod.render_levels = levels
        dg = bpy.context.evaluated_depsgraph_get()
        out = ob.evaluated_get(dg).to_mesh()
        vs = [v.co.copy() for v in out.vertices]
        fs = [list(p.vertices) for p in out.polygons]
        cs = [names[out.attributes["tag"].data[i].value] for i in range(len(fs))]
        ob.evaluated_get(dg).to_mesh_clear()
        bpy.data.objects.remove(ob)
        return self.add(vs, fs, cs, weight)

    # -- shapes
    def loft(self, loft, color, weight, levels=2):
        """color: fn(ring index, side index) -> colour, or a colour. Side 0.. runs counter-clockwise from +X."""
        n, rings = loft.n, loft.st
        pick = color if callable(color) else (lambda r, j: color)
        verts = [loft.corner(s[0], j) for s in rings for j in range(n)]
        faces, cols = [], []
        for r in range(len(rings) - 1):
            for j in range(n):
                k = (j + 1) % n
                faces.append([r * n + j, r * n + k, (r + 1) * n + k, (r + 1) * n + j])
                cols.append(pick(r, j))
        faces += [list(range(n)), [(len(rings) - 1) * n + j for j in range(n)]]
        cols += [pick(0, n // 4), pick(len(rings) - 2, n // 4)]
        return self.cage(verts, faces, cols, weight, levels)

    def tube(self, pts, color, weight, sides=8, levels=1, crisp=False, up=None):
        """A soft limb through pts: [(position, radius or (across, deep))]. color may be a list, one per stretch.
        crisp keeps the ends square (hems, straps) instead of rounding them off."""
        pts = [(Vector(p), Vector((r, r)) if not hasattr(r, "__len__") else Vector(r)) for p, r in pts]
        cols = list(color) if isinstance(color, (list, tuple)) else [color] * (len(pts) - 1)
        if crisp:
            for end, nxt in ((0, 1), (-1, -2)):
                p, r = pts[end]
                q, s = pts[nxt]
                mid = (p.lerp(q, 0.08), r.lerp(s, 0.08))
                if end == 0:
                    pts.insert(1, mid)
                    cols.insert(0, cols[0])
                else:
                    pts.insert(len(pts) - 1, mid)
                    cols.append(cols[-1])
        verts, faces, fc = [], [], []
        k = 1.0 / math.cos(math.pi / sides) * 1.02
        side = None
        for i, (p, r) in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)][0] - pts[max(i - 1, 0)][0]).normalized()
            ref = Vector(up) if up else (Vector((1, 0, 0)) if abs(d.x) < 0.8 else Vector((0, 1, 0)))
            side = (ref - d * d.dot(ref)).normalized()
            deep = d.cross(side)
            for j in range(sides):
                a = 2 * math.pi * (j + 0.5) / sides
                verts.append(p + side * math.cos(a) * r.x * k + deep * math.sin(a) * r.y * k)
        for i in range(len(pts) - 1):
            for j in range(sides):
                q = (j + 1) % sides
                faces.append([i * sides + j, i * sides + q, (i + 1) * sides + q, (i + 1) * sides + j])
                fc.append(cols[i])
        faces += [list(range(sides)), [(len(pts) - 1) * sides + j for j in range(sides)]]
        fc += [cols[0], cols[-1]]
        return self.cage(verts, faces, fc, weight, levels)

    def ball(self, at, size, color, weight, seg=14, rings=8, rot=None, keep=None):
        """size: radius or (x, y, z) radii. keep(direction) -> bool leaves only part of it (domes, eyelids)."""
        size = Vector(size) if hasattr(size, "__len__") else Vector((size, size, size))
        rot = rot or Matrix.Identity(3)
        dirs = [Vector((0, 0, 1))] + [Vector((math.sin(math.pi * r / rings) * math.cos(2 * math.pi * s / seg), math.sin(math.pi * r / rings) * math.sin(2 * math.pi * s / seg),
                                               math.cos(math.pi * r / rings))) for r in range(1, rings) for s in range(seg)] + [Vector((0, 0, -1))]
        faces = [[0, 1 + s, 1 + (s + 1) % seg] for s in range(seg)]
        for r in range(rings - 2):
            faces += [[1 + r * seg + s, 1 + (r + 1) * seg + s, 1 + (r + 1) * seg + (s + 1) % seg, 1 + r * seg + (s + 1) % seg] for s in range(seg)]
        last = len(dirs) - 1
        faces += [[last, last - seg + (s + 1) % seg, last - seg + s] for s in range(seg)]
        if keep:
            faces = [f for f in faces if all(keep(dirs[i]) for i in f)]
            used = sorted({i for f in faces for i in f})
            to = {i: n for n, i in enumerate(used)}
            dirs, faces = [dirs[i] for i in used], [[to[i] for i in f] for f in faces]
        return self.add([Vector(at) + rot @ Vector((p.x * size.x, p.y * size.y, p.z * size.z)) for p in dirs], faces, color, weight)

    def peg(self, at, axis, r, h, color, weight, seg=8, flat=0.7):
        """A rounded tooth: a soft cone standing at `at` along `axis`, flattened a little front to back."""
        axis = Vector(axis).normalized()
        side = axis.cross(Vector((0, 0, 1)))
        side = side.normalized() if side.length > 0.01 else Vector((1, 0, 0))
        deep = axis.cross(side)
        prof = [(1.0, 0.0), (0.9, 0.35), (0.62, 0.70), (0.30, 0.93)]
        verts = [Vector(at) + axis * h * z + side * math.cos(2 * math.pi * s / seg) * r * q + deep * math.sin(2 * math.pi * s / seg) * r * q * flat
                 for q, z in prof for s in range(seg)] + [Vector(at) + axis * h]
        faces = [[i * seg + s, i * seg + (s + 1) % seg, (i + 1) * seg + (s + 1) % seg, (i + 1) * seg + s] for i in range(3) for s in range(seg)]
        faces += [[3 * seg + s, 3 * seg + (s + 1) % seg, 4 * seg] for s in range(seg)]
        self.add(verts, faces, color, weight)

    def ring(self, at, radius, thick, color, weight, seg=24, tube=8, rot=None, squash=1.0):
        """A torus. radius and thick may be pairs (across, along) / (outwards, along the axis). color may be fn(segment)."""
        rot = rot or Matrix.Identity(3)
        rad = Vector(radius) if hasattr(radius, "__len__") else Vector((radius, radius))
        th = Vector(thick) if hasattr(thick, "__len__") else Vector((thick, thick * squash))
        verts, faces, cols = [], [], []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            for k in range(tube):
                b = 2 * math.pi * (k + 0.5) / tube
                o = math.cos(b) * th.x
                verts.append(Vector(at) + rot @ Vector((math.cos(a) * (rad.x + o), math.sin(a) * (rad.y + o), math.sin(b) * th.y)))
                faces.append([i * tube + k, ((i + 1) % seg) * tube + k, ((i + 1) % seg) * tube + (k + 1) % tube, i * tube + (k + 1) % tube])
                cols.append(color(i) if callable(color) else color)
        self.add(verts, faces, cols, weight)

    def plate(self, outline, layers, color, weight, levels=2):
        """A pillow with any outline (x, y): layers from bottom to top, each (z, grow outward by, colour of the band above it)."""
        n = len(outline)
        cx, cy = sum(p[0] for p in outline) / n, sum(p[1] for p in outline) / n
        verts, faces, cols = [], [], []
        for z, k, _c in layers:
            verts += [Vector((lerp(cx, x, k), lerp(cy, y, k), z)) for x, y in outline]
        for r in range(len(layers) - 1):
            faces += [[r * n + i, r * n + (i + 1) % n, (r + 1) * n + (i + 1) % n, (r + 1) * n + i] for i in range(n)]
            cols += [layers[r][2] or color] * n
        faces += [list(range(n)), [(len(layers) - 1) * n + i for i in range(n)]]
        cols += [layers[0][2] or color, layers[-1][2] or color]
        return self.cage(verts, faces, cols, weight, levels)

    def fin(self, sections, place, color, weight, levels=1, tip=None):
        """A plump fin. sections from root to tip: (along, up, chord, thickness). place: Matrix from (along, up, side)."""
        verts, faces, cols, n = [], [], [], 8
        shape = [(0.5, 0.0), (0.30, 0.40), (-0.05, 0.5), (-0.36, 0.24), (-0.5, 0.0), (-0.36, -0.24), (-0.05, -0.5), (0.30, -0.40)]
        for a, u, chord, thick in sections:
            verts += [place @ Vector((a + x * chord, u, y * thick)) for x, y in shape]
        for r in range(len(sections) - 1):
            faces += [[r * n + j, r * n + (j + 1) % n, (r + 1) * n + (j + 1) % n, (r + 1) * n + j] for j in range(n)]
            cols += [tip if tip and r >= len(sections) - 2 else color] * n
        faces += [list(range(n)), [(len(sections) - 1) * n + j for j in range(n)]]
        cols += [color, tip or color]
        return self.cage(verts, faces, cols, weight, levels)

    def paint(self, skin, points, color, weight, lift=0.012):
        """A mark painted on a surface: points is a grid (rows of (from, towards)); each ray lands on `skin` (from add)."""
        rows, cols_n = len(points), len(points[0])
        verts, ok = [], True
        for row in points:
            for a, b in row:
                a, b = Vector(a), Vector(b)
                d = (b - a).normalized()
                hit, nrm, _i, _d = skin.ray_cast(a + d * 3.0, -d)
                if hit is None:
                    return
                verts.append(hit + d * lift)
        faces = []
        for r in range(rows - 1):
            for c in range(cols_n - 1):
                q = [r * cols_n + c, r * cols_n + c + 1, (r + 1) * cols_n + c + 1, (r + 1) * cols_n + c]
                nrm = (verts[q[2]] - verts[q[0]]).cross(verts[q[3]] - verts[q[1]])
                out = Vector(points[r][c][1]) - Vector(points[r][c][0])
                faces.append(q if nrm.dot(out) > 0 else q[::-1])
        self.add(verts, faces, color, weight)

    def band(self, skin, loft, y, deg0, deg1, width, color, weight, bend=0.0, steps=14, lift=0.012):
        """A tapered stripe round a loft at y, from angle deg0 to deg1 (0 = +X side, 90 = top)."""
        rows = []
        for edge in (1, 0.35, -0.35, -1):
            row = []
            for i in range(steps + 1):
                t = i / steps
                half = width * 0.5 * math.sqrt(max(0.0008, 1.0 - abs(2 * t - 1) ** 2.4))
                yy = y + edge * half - bend * abs(2 * t - 1) ** 2
                a = math.radians(lerp(deg0, deg1, t))
                _, hw, top, bot = loft.at(yy)
                mid = Vector((0, yy, (top + bot) * 0.5))
                row.append((mid, mid + Vector((math.cos(a) * hw, 0, math.sin(a) * (top - bot) * 0.5))))
            rows.append(row)
        self.paint(skin, rows, color, weight, lift)

    # -- output
    def finish(self, name, ao=0.55, around=None, reach=0.45, cool=1.0):
        """ao: how deep the painted-in soft shadow goes. around: other Sculpts that cast it too.
        reach: how far (m) a neighbour still darkens. cool: how blue the shadow goes (1 = as on the characters)."""
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(p) for p in self.v], [], self.f)
        me.validate()
        me.shade_smooth()
        shade = self._occlusion(me, around or [], reach) if ao > 0 else [1.0] * len(me.vertices)
        attr = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        uv = me.uv_layers.new(name="Rest")  # rest position (across, up): the shader draws swimsuit patterns with it
        for poly, col in zip(me.polygons, self.c):
            base, zone = rgb(col), col in ZONES
            for li, vi in zip(poly.loop_indices, poly.vertices):
                k = 1.0 - ao * (1.0 - shade[vi])
                tint = (k, k, k) if zone else (k ** (1 + .12 * cool), k ** (1 + .05 * cool), k ** (1 - .15 * cool))  # creases go a little cool
                attr.data[li].color = (base[0] * tint[0], base[1] * tint[1], base[2] * tint[2], 1.0)
                co = me.vertices[vi].co
                uv.data[li].uv = (co.x, 1.0 - co.z)
        me.color_attributes.active_color = attr
        obj = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(obj)
        for bone in sorted({b for w in self.w for b in w}):
            g = obj.vertex_groups.new(name=bone)
            for i, w in enumerate(self.w):
                if w.get(bone, 0.0) > 0.001:
                    g.add([i], w[bone], "REPLACE")
        me.materials.append(vertex_paint())
        print(f"TRIS {name} {sum(len(p.vertices) - 2 for p in me.polygons)}")
        return obj

    def _occlusion(self, me, around, reach):
        """Soft shadow per vertex: how much of the sky above its surface is blocked close by."""
        verts, faces = [tuple(p) for p in self.v], [list(f) for f in self.f]
        for o in around:
            base = len(verts)
            verts += [tuple(p) for p in o.v]
            faces += [[base + i for i in f] for f in o.f]
        tree = BVHTree.FromPolygons(verts, faces)
        dirs, n = [], 28
        for i in range(n):
            z = (i + 0.5) / n
            a, r = i * 2.39996, math.sqrt(1 - z * z)
            dirs.append(Vector((math.cos(a) * r, math.sin(a) * r, z)))
        out = []
        for v in me.vertices:
            q = Vector((0, 0, 1)).rotation_difference(v.normal)
            lit = total = 0.0
            for d in dirs:
                total += d.z
                _h, _n, _i, dist = tree.ray_cast(v.co + v.normal * 0.02, q @ d, reach)
                lit += d.z * (1.0 if dist is None else dist / reach * 0.8)
            out.append(lit / total)
        # Blur over neighbours so it reads as a gradient, never as facets.
        near = [[] for _ in out]
        for e in me.edges:
            near[e.vertices[0]].append(e.vertices[1])
            near[e.vertices[1]].append(e.vertices[0])
        for _ in range(4):
            out = [(out[i] + sum(out[j] for j in near[i])) / (1 + len(near[i])) for i in range(len(out))]
        return out


def vertex_paint():
    mat = bpy.data.materials.get("character")
    if mat:
        return mat
    mat = bpy.data.materials.new("character")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.8
    att = nodes.new("ShaderNodeVertexColor")
    att.layer_name = "Col"
    mat.node_tree.links.new(att.outputs["Color"], bsdf.inputs["Base Color"])
    mat.use_backface_culling = True
    return mat


def skeleton(name, bones, meshes):
    """bones: [(name, parent or None, pivot)]. Every bone points +Y with no roll; the game turns them by model axes."""
    arm = bpy.data.armatures.new(name)
    rig = bpy.data.objects.new(name, arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for b, parent, at in bones:
        e = arm.edit_bones.new(b)
        e.head = at
        e.tail = Vector(at) + Vector((0, 0.2, 0))
        e.roll = 0.0
        if parent:
            e.parent = arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for m in meshes:
        m.parent = rig
        m.modifiers.new("Rig", "ARMATURE").object = rig
    return rig
