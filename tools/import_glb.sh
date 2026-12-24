#!/bin/zsh
# Imports new or changed files, and gives new models the import settings the bible wants (EX-3: no LODs, no tangents).
cd "${0:A:h}/.."
godot --headless --path . --import 2>&1 | grep -E "^ERROR|SCRIPT ERROR" | head
new=(${(f)"$(grep -rlE 'meshes/(ensure_tangents|generate_lods|create_shadow_meshes)=true' art/export --include='*.import' | grep -v placeholder)"})
[[ -z $new ]] || { sed -i '' -e 's/ensure_tangents=true/ensure_tangents=false/' -e 's/generate_lods=true/generate_lods=false/' -e 's/create_shadow_meshes=true/create_shadow_meshes=false/' $new; godot --headless --path . --import > /dev/null 2>&1; echo "set EX-3 on ${#new} new"; }
