"""Flat-shaded low-poly character kit: everything a character build script needs (run inside Blender).

A `Sculpt` collects hard-edged pieces (lofted bodies, blade fins, blobs, slabs, decals). Every face carries its own
colour and every vertex its bone weights, so a whole character becomes ONE mesh with ONE vertex-coloured material:
one draw call, no textures. `finish()` turns it into a mesh, `skeleton()` builds the armature and binds meshes to it.

Axes while modelling (Blender): +Y forward, +Z up, +X right. After the +Y-up GLB export that is Godot's -Z forward.
"""
import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector

import lib_style as S

JITTER = 0.035  # each facet's brightness wobbles by this much: the hand-cut look, even where normals agree


def lerp(a, b, t):
    return a + (b - a) * t


class Loft:
    """A closed body made of rings along Y. Station = (y, half_width, top_z, bottom_z)."""

    def __init__(self, stations, sides=8):
        self.st = sorted(stations, key=lambda s: -s[0])  # nose first
        self.n = sides

    def angle(self, j):
        return 2.0 * math.pi * (j + 0.5) / self.n - math.pi / self.n * (0 if self.n % 4 == 0 else 1)

    def at(self, y):
        st = self.st
        if y >= st[0][0]:
            return st[0]
        for a, b in zip(st, st[1:]):
            if y >= b[0]:
                t = (a[0] - y) / (a[0] - b[0])
                return tuple(lerp(p, q, t) for p, q in zip(a, b))
        return st[-1]

    def corner(self, y, j, lift=0.0):
        """Corner j of the ring at y, pushed out by `lift`."""
        _, hw, top, bot = self.at(y)
        mid, half = (top + bot) * 0.5, (top - bot) * 0.5
        a = self.angle(j)
        k = 1.0 / math.cos(math.pi / self.n)  # corners reach out so the flats touch the given size
        return Vector((math.cos(a) * hw * k * 0.98 + math.cos(a) * lift, y,
                       mid + math.sin(a) * half * k * 0.98 + math.sin(a) * lift))

    def around(self, y, u, lift=0.0):
        """A point part-way (float u) round the ring, on the flat between two corners."""
        j = math.floor(u)
        return self.corner(y, j, lift).lerp(self.corner(y, j + 1, lift), u - j)


class Sculpt:
    def __init__(self, seed=1):
        self.v, self.w = [], []  # positions, {bone: weight}
        self.f, self.c = [], []  # faces, hex colours
        self.rng = random.Random(seed)

    # -- basics
    def add(self, verts, faces, color, weight):
        """color: hex or fn(face index, centre). weight: bone name, or fn(co) -> {bone: w}."""
        base = len(self.v)
        for p in verts:
            p = Vector(p)
            self.v.append(p)
            self.w.append(weight(p) if callable(weight) else {weight: 1.0})
        for i, f in enumerate(faces):
            mid = sum((Vector(verts[k]) for k in f), Vector()) / len(f)
            self.f.append([base + k for k in f])
            self.c.append(color(i, mid) if callable(color) else color)

    def hull(self, pts, color, weight):
        """The convex shape round some points: the quickest way to a clean faceted chunk."""
        bm = bmesh.new()
        for p in pts:
            bm.verts.new(p)
        res = bmesh.ops.convex_hull(bm, input=bm.verts)
        loose = [g for g in res["geom_interior"] + res["geom_unused"] if isinstance(g, bmesh.types.BMVert)]
        bmesh.ops.delete(bm, geom=list(set(loose)), context="VERTS")
        bmesh.ops.dissolve_limit(bm, angle_limit=0.02, verts=bm.verts, edges=bm.edges)
        bm.verts.index_update()
        self.add([v.co.copy() for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces], color, weight)
        bm.free()

    # -- shapes
    def loft(self, loft, color, weight):
        """color: fn(ring index, side index) -> hex, or a hex. Side 0.. runs counter-clockwise from +X."""
        n, rings = loft.n, loft.st
        verts = [loft.corner(s[0], j) for s in rings for j in range(n)]
        faces, cols = [], []
        pick = color if callable(color) else (lambda r, j: color)
        for r in range(len(rings) - 1):
            for j in range(n):
                k = (j + 1) % n
                faces.append([r * n + j, r * n + k, (r + 1) * n + k, (r + 1) * n + j])
                cols.append(pick(r, j))
        faces.append(list(range(n)))
        cols.append(pick(0, n // 4))
        faces.append([(len(rings) - 1) * n + j for j in range(n)])
        cols.append(pick(len(rings) - 2, n // 4))
        self.add(verts, faces, lambda i, _m: cols[i], weight)

    def blade(self, outline, thick, place, color, weight, centre=None, edge=0.0):
        """A fin: a flat outline (2D) with a raised middle on both sides, so light catches its facets.
        place: Matrix taking (u, v, side) to the model."""
        n = len(outline)
        c = centre or (sum(p[0] for p in outline) / n, sum(p[1] for p in outline) / n)
        verts = [place @ Vector((p[0], p[1], 0.0)) for p in outline]
        verts += [place @ Vector((c[0], c[1], thick * 0.5)), place @ Vector((c[0], c[1], -thick * 0.5))]
        faces = [[i, (i + 1) % n, n] for i in range(n)] + [[(i + 1) % n, i, n + 1] for i in range(n)]
        self.add(verts, faces, color, weight)

    def blob(self, at, size, color, weight, seg=8, rings=5, rot=None):
        """Low-poly ball. size: radius or (x, y, z) radii."""
        size = Vector(size) if hasattr(size, "__len__") else Vector((size, size, size))
        rot = rot or Matrix.Identity(3)
        pts = [Vector((0, 0, 1)), Vector((0, 0, -1))]
        for r in range(1, rings):
            t = math.pi * r / rings
            for s in range(seg):
                a = 2 * math.pi * (s + 0.5 * (r % 2)) / seg
                pts.append(Vector((math.sin(t) * math.cos(a), math.sin(t) * math.sin(a), math.cos(t))))
        self.hull([Vector(at) + rot @ Vector((p.x * size.x, p.y * size.y, p.z * size.z)) for p in pts], color, weight)

    def tube(self, a, b, ra, rb, color, weight, seg=6, squash=1.0, cap=0.0):
        """A tapered limb from a to b. cap > 0 rounds the ends by that much."""
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        side = d.orthogonal().normalized() if abs(d.x) > 0.9 else (Vector((1, 0, 0)) - d * d.x).normalized()
        up = d.cross(side)
        pts = []
        for p, r, s in ((a, ra, -1), (b, rb, 1)):
            for q, k in ((p, 1.0), (p + d * s * cap * r, 0.62)) if cap else ((p, 1.0),):
                for i in range(seg):
                    t = 2 * math.pi * (i + 0.5) / seg
                    pts.append(q + side * math.cos(t) * r * k + up * math.sin(t) * r * k * squash)
        self.hull(pts, color, weight)

    def slab(self, outline, top, bottom, color, weight, inset=0.12, belly=None):
        """A plate seen from above (outline in X, Y, any shape) with a bevelled top and bottom edge."""
        n = len(outline)
        cx, cy = sum(p[0] for p in outline) / n, sum(p[1] for p in outline) / n
        mid = (top + bottom) * 0.5

        def ring(z, k):
            return [Vector((lerp(x, cx * 0 + x * 0.9, k), lerp(y, cy, k), z)) for x, y in outline]

        verts = ring(bottom, inset * 1.6) + ring(mid, 0.0) + ring(top, inset)
        verts += [Vector((0, cy, top)), Vector((0, cy, bottom))]
        faces = []
        for r in (0, 1):
            faces += [[r * n + i, r * n + (i + 1) % n, (r + 1) * n + (i + 1) % n, (r + 1) * n + i] for i in range(n)]
        faces += [[2 * n + i, 2 * n + (i + 1) % n, 3 * n] for i in range(n)]
        faces += [[(i + 1) % n, i, 3 * n + 1] for i in range(n)]
        belly = belly or color
        self.add(verts, faces, lambda i, m: belly if m.z < mid - 0.001 else color, weight)

    def ring(self, at, radius, thick, color, weight, seg=12, tube=6, rot=None, squash=1.0):
        """A torus. color may be fn(segment) for stripes."""
        rot = rot or Matrix.Identity(3)
        verts, faces, cols = [], [], []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            for k in range(tube):
                b = 2 * math.pi * (k + 0.5) / tube
                r = radius + math.cos(b) * thick
                verts.append(Vector(at) + rot @ Vector((math.cos(a) * r, math.sin(a) * r, math.sin(b) * thick * squash)))
                faces.append([i * tube + k, ((i + 1) % seg) * tube + k, ((i + 1) % seg) * tube + (k + 1) % tube, i * tube + (k + 1) % tube])
                cols.append(color(i) if callable(color) else color)
        self.add(verts, faces, lambda i, _m: cols[i], weight)

    def band(self, loft, y, u0, u1, width, color, weight, lift=0.02, steps=None, bend=0.0, pointed=True):
        """A painted mark lying on a loft: round it from corner-position u0 to u1, `width` long at its widest."""
        us = [u0] + [k for k in range(math.floor(u0) + 1, math.ceil(u1))] + [u1]
        if steps:
            us = [lerp(u0, u1, i / steps) for i in range(steps + 1)]
        top, low = [], []
        for u in us:
            t = (u - u0) / (u1 - u0)
            half = width * 0.5 * (max(0.0, 1.0 - abs(2 * t - 1) ** 2.2) if pointed else 1.0)
            yy = y - bend * abs(2 * t - 1)
            top.append(loft.around(yy + half, u, lift))
            low.append(loft.around(yy - half, u, lift))
        n = len(us)
        faces = [[i, i + 1, n + i + 1, n + i] for i in range(n - 1)]
        self.add(top + low, faces, color, weight)
        # Marks are open sheets: they must face outward whatever the winding.
        for f in range(len(self.f) - (n - 1), len(self.f)):
            pts = [self.v[k] for k in self.f[f]]
            nrm = (pts[1] - pts[0]).cross(pts[2] - pts[0]) + (pts[2] - pts[0]).cross(pts[3] - pts[0])
            mid = sum(pts, Vector()) / 4
            _, _, t_z, b_z = loft.at(mid.y)
            if nrm.dot(mid - Vector((0, mid.y, (t_z + b_z) * 0.5))) < 0:
                self.f[f].reverse()

    # -- output
    def finish(self, name, fix_normals=True):
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(p) for p in self.v], [], self.f)
        me.validate()
        attr = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        for poly, hex_col in zip(me.polygons, self.c):
            k = 1.0 + self.rng.uniform(-JITTER, JITTER) * 2.0
            col = S.hex_to_linear(hex_col)
            for li in poly.loop_indices:
                attr.data[li].color = (min(1.0, col[0] * k), min(1.0, col[1] * k), min(1.0, col[2] * k), 1.0)
        me.color_attributes.active_color = attr
        obj = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(obj)
        for bone in sorted({b for w in self.w for b in w}):
            g = obj.vertex_groups.new(name=bone)
            for i, w in enumerate(self.w):
                if w.get(bone, 0.0) > 0.001:
                    g.add([i], w[bone], "REPLACE")
        bm = bmesh.new()
        bm.from_mesh(me)
        if fix_normals:
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="SHORT_EDGE")
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < 1e-7], context="FACES_ONLY")
        for f in bm.faces:
            f.smooth = False
        bm.to_mesh(me)
        bm.free()
        me.materials.append(vertex_paint())
        print(f"TRIS {name} {len(me.polygons)}")
        return obj


def vertex_paint():
    """The one material every character shares: matte, colour from the vertices."""
    mat = bpy.data.materials.get("lowpoly_paint")
    if mat:
        return mat
    mat = bpy.data.materials.new("lowpoly_paint")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.9
    bsdf.inputs["Metallic"].default_value = 0.0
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
