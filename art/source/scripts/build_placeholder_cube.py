"""Placeholder rounded cube for scenes/test/art_test.tscn. Replace once the bible exists.

Run: blender -b --factory-startup -P art/source/scripts/build_placeholder_cube.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402

S.reset_scene()
cube = S.bevelled_box("placeholder_cube", size=(1.0, 1.0, 1.0), bevel=0.15, segments=4)
cube.data.materials.append(S.material("placeholder_mid", S.PALETTE["placeholder_mid"], roughness=0.7))
print(f"TRIS placeholder_cube {S.tri_count(cube)}")
export_glb("placeholder_cube", [cube])
