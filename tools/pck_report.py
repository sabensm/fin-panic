#!/usr/bin/env python3
"""What is inside an exported Godot pack, by size.

    python3 tools/pck_report.py build/ios/<Game>.pck [N]

Prints totals by file type and by folder, the baked shader cache split by
shader group, and the N largest files (default 15). Reads pack formats 2-4
(layout from core/io/file_access_pack.cpp, Godot 4.7.2). Encrypted pack
directories are not supported.
"""
import collections
import os
import struct
import sys

MB = 1048576


def read_pack(path):
    with open(path, "rb") as f:
        if f.read(4) != b"GDPC":
            sys.exit(f"{path}: not a Godot pack (an embedded pack is not supported)")
        version, _maj, _min, _pat, flags = struct.unpack("<5I", f.read(20))
        if flags & 1:
            sys.exit(f"{path}: encrypted directory, not supported")
        f.read(8)  # file base
        if version >= 3:
            f.seek(struct.unpack("<Q", f.read(8))[0])
        else:
            f.read(64)
        files = []
        for _ in range(struct.unpack("<I", f.read(4))[0]):
            n = struct.unpack("<I", f.read(4))[0]
            name = f.read(n).rstrip(b"\0").decode()
            _ofs, size = struct.unpack("<QQ", f.read(16))
            f.read(20)  # md5 + flags
            files.append((size, name.replace("res://", "")))
        return files


def kind(name):
    if name.startswith(".godot/imported/"):
        return "imported " + name.rsplit("-", 1)[-1].split(".", 1)[-1]
    return os.path.splitext(name)[1] or name


def folder(name):
    parts = name.split("/")
    return "/".join(parts[:2]) if name.startswith(".godot/") else parts[0]


def top(counter, n):
    return ", ".join(f"{k} {v / MB:.1f}" for k, v in counter.most_common(n))


def main():
    path = sys.argv[1]
    count = int(sys.argv[2]) if len(sys.argv) > 2 else 15
    files = read_pack(path)
    by_kind, by_folder, shaders = collections.Counter(), collections.Counter(), collections.Counter()
    for size, name in files:
        by_kind[kind(name)] += size
        by_folder[folder(name)] += size
        if name.startswith(".godot/shader_cache/"):
            shader, group = name.split("/")[2:4]
            shaders[f"{shader}/{group[:8]}"] += size
    total = sum(s for s, _ in files)
    print(f"{path}: {len(files)} files, {total / MB:.1f} MB")
    print(f"  by type:   {top(by_kind, 10)}")
    print(f"  by folder: {top(by_folder, 8)}")
    if shaders:
        print(f"  shader groups: {top(shaders, 6)}")
    print("  largest:")
    for size, name in sorted(files, reverse=True)[:count]:
        print(f"    {size / MB:6.2f} MB  {name}")


if __name__ == "__main__":
    main()
