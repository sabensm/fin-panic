#!/usr/bin/env python3
"""Drop the FP32 copy of the baked 3D shaders from an exported iOS pack.

    python3 tools/strip_fp32_shaders.py build/ios/<Game>.pck

Why: Godot 4.7.2's shader baker always bakes the Mobile renderer's 3D scene
shader twice, once with FP16 and once with FP32 maths
(editor/export/shader_baker_export_plugin.cpp:137-139). On iOS the Metal
driver always reports half-float support
(drivers/metal/rendering_device_driver_metal.cpp:2676), so the renderer only
ever loads the FP16 group (servers/rendering/renderer_rd/forward_mobile/
scene_shader_forward_mobile.cpp:583). The FP32 group is dead weight: 19.5 MB
in Golf Gone Far, 15.4 MB in Sorry, Mayor (docs/SIZE_PLAN.md).

Each group sits in its own folder, .godot/shader_cache/
SceneForwardMobileShaderRD/<group sha256>/. The hash depends on the engine
version and the renderer's shader code, so GROUPS lists it per engine
version; tools/shader_groups.sh prints the hashes for a new version. If the
pack's engine version is not listed, or the FP16 group is missing, the pack
is left as it is. A wrong table can only skip the strip, never remove FP16.

The rewrite keeps the header, the order of files, the 16-byte alignment and
every directory entry byte for byte (layout from editor/export/
editor_export_platform.cpp save_pack and core/io/file_access_pack.cpp); only
offsets change. Encrypted or sparse packs are left alone.
"""
import os
import struct
import sys

SHADER = ".godot/shader_cache/SceneForwardMobileShaderRD/"
# Engine version -> (FP32 group = 0, FP16 group = 2), from tools/shader_groups.sh.
GROUPS = {
    (4, 7, 2): (
        "3a441e0e52cde4e514a0e1d5c3e7c54615f3251481be32b9bd2d26226f6c8bbb",
        "e1770e5c33fe81774bb96a2af05f6b63f1683492a46b2f4172770fd703f44f60",
    ),
}
PAD = 16


def pad_to(n, align):
    return (align - n % align) % align


def main():
    path = sys.argv[1]
    with open(path, "rb") as f:
        data = f.read()
    if data[:4] != b"GDPC":
        sys.exit(f"strip_fp32_shaders: {path} is not a Godot pack")
    version, major, minor, patch, flags = struct.unpack_from("<5I", data, 4)
    file_base, dir_offset = struct.unpack_from("<QQ", data, 24)
    if version < 3 or flags != 2:  # 2 = PACK_REL_FILEBASE only: not encrypted, not sparse
        print(f"strip_fp32_shaders: pack format {version}, flags {flags}: left as is")
        return
    groups = GROUPS.get((major, minor, patch))
    if groups is None:
        print(f"strip_fp32_shaders: no shader groups listed for Godot {major}.{minor}.{patch}: "
              "left as is (run tools/shader_groups.sh and add them to GROUPS)")
        return
    fp32, fp16 = (SHADER + g + "/" for g in groups)

    entries = []  # (path, raw entry bytes, offset-field position within raw, offset, size)
    pos = dir_offset
    count = struct.unpack_from("<I", data, pos)[0]
    pos += 4
    for _ in range(count):
        start = pos
        n = struct.unpack_from("<I", data, pos)[0]
        name = data[pos + 4:pos + 4 + n].rstrip(b"\0").decode().replace("res://", "")
        pos += 4 + n
        ofs, size = struct.unpack_from("<QQ", data, pos)
        pos += 16 + 16 + 4  # offset, size, md5, flags
        entries.append((name, data[start:pos], 4 + n, ofs, size))

    drop = [e for e in entries if e[0].startswith(fp32)]
    if not drop:
        print("strip_fp32_shaders: no FP32 scene shaders in the pack: nothing to do")
        return
    if not any(e[0].startswith(fp16) for e in entries):
        print("strip_fp32_shaders: FP16 scene shaders missing, so the group table may be wrong: left as is")
        return

    out = bytearray(data[:file_base])
    keep = []
    for name, raw, at, ofs, size in entries:
        if name.startswith(fp32):
            continue
        rel = len(out) - file_base
        out += data[file_base + ofs:file_base + ofs + size]
        out += b"\0" * pad_to(len(out), PAD)
        raw = bytearray(raw)
        struct.pack_into("<Q", raw, at, rel)
        keep.append(bytes(raw))
    out += b"\0" * pad_to(len(out), PAD)
    struct.pack_into("<Q", out, 32, len(out))  # directory offset
    out += struct.pack("<I", len(keep))
    for raw in keep:
        out += raw

    tmp = path + ".tmp"
    with open(tmp, "wb") as f:
        f.write(out)
    os.replace(tmp, path)
    saved = sum(e[4] for e in drop)
    print(f"strip_fp32_shaders: removed {len(drop)} FP32 shader files, {saved / 1048576:.1f} MB "
          f"({len(data) / 1048576:.1f} -> {len(out) / 1048576:.1f} MB)")


if __name__ == "__main__":
    main()
