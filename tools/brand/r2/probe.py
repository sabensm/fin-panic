import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from studio import *
start()
import glob
for f in OPT["F"].split(","):
    old = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, f))
    for o in [q for q in bpy.data.objects if q not in old]:
        print("OBJ", f.split("/")[-1], o.name, o.type, [round(v, 2) for v in o.dimensions], len(o.data.vertices) if o.type == "MESH" else "", [a.name for a in o.data.color_attributes] if o.type == "MESH" else [b.name + str([round(c, 2) for c in b.head_local]) for b in o.data.bones] if o.type == "ARMATURE" else "")
