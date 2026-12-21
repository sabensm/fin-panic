#!/bin/zsh
# Print the Mobile renderer's 3D scene shader group hashes for this engine version, for the GROUPS table in
# tools/strip_fp32_shaders.py. Run after a Godot upgrade. Group 0 is FP32, group 2 is FP16.
# Opens the game window for a moment: the renderer only hashes its shaders with a real Metal device.
cd "$(dirname "$0")/.."
echo "Godot $(godot --version)"
godot --path . --verbose --quit-after 10 2>&1 | grep -E "SceneForwardMobileShaderRD' \(group (0|2)\)"
