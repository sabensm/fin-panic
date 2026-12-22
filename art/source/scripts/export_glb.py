"""GLB export with the project's fixed conventions (EX- rules in the bible).

+Y up, metres, modifiers and transforms applied, origin at bottom-centre (set by the build script).
Output always goes to art/export/. Never hand-edit the GLB; change the build script and re-run.
"""
import os
import bpy

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
EXPORT_DIR = os.path.join(ROOT, "art", "export")


def export_glb(name, objects=None):
    """Export `objects` (default: all mesh objects) to art/export/<name>.glb and return the path."""
    os.makedirs(os.path.dirname(os.path.join(EXPORT_DIR, name)), exist_ok=True)  # name may hold a subfolder
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects or [o for o in bpy.context.scene.objects if o.type == "MESH"]:
        obj.select_set(True)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    path = os.path.join(EXPORT_DIR, f"{name}.glb")
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_extras=False,
        # The active colours with their alpha (how wet a part is). The default, MATERIAL, drops alpha on opaque materials:
        # io_scene_gltf2/blender/exp/primitive_extract.py in Blender 5.3 ("add_alpha"), read 2026-12-22.
        export_vertex_color="ACTIVE",
    )
    print(f"EXPORTED {path}")
    return path
