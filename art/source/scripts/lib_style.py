"""Shared helpers for asset build scripts (run inside Blender).

Style values (palette hex, bevel widths, roughness) belong to docs/art/ART_BIBLE.md.
PALETTE is a copy of the bible's CV- colours: change the bible first, then this.
"""
import bpy

# The bible's palette (docs/art/ART_BIBLE.md §4, v1), Lagoon.
PALETTE = {
    "water": "#42C4F5", "water_pale": "#7AE3F2", "water_deep": "#2EB3F0",  # CV-1
    "shallow": "#75E0D1", "shallow_sand": "#EDEDBD",  # CV-2
    "shell": "#FFB81F", "shell_light": "#FFDF7A", "ring": "#FFC52E", "best": "#FFD23F",  # CV-4 gold: take it
    "strike": "#FF2A1F", "strike_early": "#FF7514", "strike_rail": "#FFF2D9",  # CV-5 about to hit you
    "sting": "#C65BE0", "sting_light": "#F0B8FA",  # CV-6
    "way": "#1FB86A",  # CV-7 the way through
    "cream": "#FFF6E6", "navy": "#1F3F66", "net": "#8A5A35",  # CV-8
    "sand": "#F7DCA0", "sand_top": "#FBE9C2", "sand_wet": "#E9BE7C", "sand_shadow": "#C4AEB4",  # CV-9
    "leaf": "#3FA845", "leaf_light": "#5CC252", "leaf_rib": "#9BE06A", "grass": "#7CCB4E", "seaweed": "#1F7A6B",  # CV-10
    "wood": "#B97B48", "wood_dark": "#9A6238", "rock": "#A9B4C4",  # CV-11
    "floor_1": "#5DBFC6", "floor_2": "#7CCDC2", "floor_3": "#55AFC8", "floor_4": "#90D6E0",  # CV-12
    "ink": "#3B3F8F",  # CV-13
    "coral": "#FF8F6B",  # as in the locked Lagoon frame: straw, umbrellas, lane floats
    "boat_orange": "#FF8F3A", "boat_teal": "#2BA6A4",  # CV-14
    "placeholder_light": "#BFBFBF", "placeholder_mid": "#808080", "placeholder_dark": "#404040",  # the template's test cube
}


def hex_to_linear(hex_str):
    """'#RRGGBB' (sRGB) -> linear RGBA tuple for Blender materials."""
    h = hex_str.lstrip("#")
    srgb = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb]
    return (*lin, 1.0)


def reset_scene():
    """Empty the scene so every build starts from nothing (idempotent builds)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.scene.unit_settings.scale_length = 1.0


def material(name, hex_str, roughness=0.7, metallic=0.0):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_to_linear(hex_str)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def bevelled_box(name, size=(1.0, 1.0, 1.0), bevel=0.12, segments=4):
    """Box resting on the ground (z=0) with origin at bottom-centre."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, size[2] / 2))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = bevel
    mod.segments = segments
    mod.limit_method = "ANGLE"
    bpy.ops.object.shade_smooth()
    origin_bottom_centre(obj)
    return obj


def origin_bottom_centre(obj):
    """Move the origin to the bottom-centre of the bounding box, then put the object at the world origin."""
    import mathutils
    corners = [obj.matrix_world @ mathutils.Vector(c) for c in obj.bound_box]
    cx = sum(c.x for c in corners) / 8
    cy = sum(c.y for c in corners) / 8
    minz = min(c.z for c in corners)
    bpy.context.scene.cursor.location = (cx, cy, minz)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    obj.location = (0, 0, 0)
    bpy.context.scene.cursor.location = (0, 0, 0)


def tri_count(obj):
    """Triangles after modifiers, for budget checks (BU-)."""
    dg = bpy.context.evaluated_depsgraph_get()
    mesh = obj.evaluated_get(dg).to_mesh()
    mesh.calc_loop_triangles()
    n = len(mesh.loop_triangles)
    obj.evaluated_get(dg).to_mesh_clear()
    return n
