#!/bin/zsh
# Template/game smoke test. Prints PASS / FAIL / PENDING per check; exits 1 if anything FAILs.
#   tools/smoke_test.sh            all checks
#   SKIP_MCP=1 tools/smoke_test.sh skip the MCP server checks (offline)
# Renders land in art/source/renders/smoke/ (git-ignored).
cd "${0:A:h:h}"
export PATH="/opt/homebrew/opt/node@20/bin:/opt/homebrew/bin:$PATH"
OUT=art/source/renders/smoke
mkdir -p $OUT
FAILS=0
res() { printf "%-8s %s\n" "$1" "$2"; [[ $1 == FAIL ]] && FAILS=$((FAILS+1)); return 0; }

echo "== 1. Tools"
ver() { local v; v=$("$@" 2>/dev/null | head -1); [[ -n $v ]] && echo "$v"; }
for spec in "uv:uv --version" "node:node --version" "gh:gh --version" "git-lfs:git lfs version" \
            "blender:blender --version" "godot:godot --version"; do
  name=${spec%%:*}; v=$(ver ${=spec#*:})
  [[ -n $v ]] && res PASS "$name  $v" || res FAIL "$name not found"
done
gh auth status >/dev/null 2>&1 && res PASS "gh logged in" || res FAIL "gh not logged in (run: gh auth login)"

echo "== 2. Godot headless import + art_test render"
if godot --headless --path . --import >/tmp/slip3_smoke_import.log 2>&1; then
  if grep -E "^(SCRIPT )?ERROR" /tmp/slip3_smoke_import.log | grep -vE "leaked|in use at exit|PagedAllocator|debugger" | grep -q .; then
    res FAIL "import exited 0 but logged errors (see /tmp/slip3_smoke_import.log)"
  else res PASS "godot --headless --import exit 0"; fi
else res FAIL "godot --headless --import failed (see /tmp/slip3_smoke_import.log)"; fi
# Headless uses a dummy renderer, so render one frame with Movie Maker (brief window, Metal).
for f in $OUT/art_test0*.png(N) $OUT/art_test.wav(N); do rm -f -- "$f"; done
godot --path . --resolution 390x844 --write-movie $OUT/art_test.png --quit-after 5 --fixed-fps 30 \
  scenes/test/art_test.tscn >/tmp/slip3_smoke_render.log 2>&1
last=($OUT/art_test0*.png(N))
if (( ${#last} )); then
  mv -f -- "${last[-1]}" $OUT/art_test.png
  for f in $OUT/art_test0*.png(N) $OUT/art_test.wav(N); do rm -f -- "$f"; done
  res PASS "rendered $OUT/art_test.png"
else res FAIL "art_test render produced no PNG (see /tmp/slip3_smoke_render.log)"; fi

if [[ -n ${SKIP_MCP:-} ]]; then
  res PENDING "MCP checks skipped (SKIP_MCP)"
else
  echo "== 3. Godot MCP"
  t=$(node tools/mcp_probe.mjs godot list 2>/dev/null)
  if [[ $t == *run_project* ]]; then
    res PASS "godot MCP tools: $(print -r -- $t | tr -d '{}[]"' | sed 's/tools://')"
    r=$(node tools/mcp_probe.mjs godot call get_godot_version '{}' run_project "{\"projectPath\":\"$PWD\"}" \
          sleep '{"ms":5000}' get_debug_output '{}' stop_project '{}' 2>/dev/null)
    if [[ $r == *'"tool":"run_project","isError":false'* ]]; then res PASS "godot MCP run_project ok"
    else res FAIL "godot MCP run_project: $(print -r -- $r | grep run_project | head -c 300)"; fi
  else res FAIL "godot MCP did not list tools: ${t:-no output}"; fi

  echo "== 4. Blender MCP"
  s=$(node tools/mcp_probe.mjs blender call get_addon_status '{}' 2>/dev/null)
  if [[ -z $s || $s == *'"error"'* ]]; then res FAIL "blender MCP server did not start: $s"
  elif [[ $s == *"Could not connect"* || $s == *"isError\":true"* ]]; then
    res PENDING "blender MCP server up, add-on not connected (enable add-on + Start MCP Server in Blender)"
  else
    res PASS "blender add-on connected"
    mk='import bpy\nbpy.ops.mesh.primitive_cube_add(size=1, location=(500,500,0.5))  # far from user content\no=bpy.context.active_object\no.name=\"slip3_smoke_cube\"\nm=o.modifiers.new(\"Bevel\",\"BEVEL\"); m.width=0.12; m.segments=4\nbpy.ops.object.shade_smooth()\nprint(\"made\", o.name)'
    rm_='import bpy\no=bpy.data.objects.get(\"slip3_smoke_cube\")\nme=o.data if o else None\nif o: bpy.data.objects.remove(o, do_unlink=True)\nif me and me.users==0: bpy.data.meshes.remove(me)\nprint(\"deleted\")'
    rm -f -- $OUT/blender.png
    b=$(node tools/mcp_probe.mjs blender call \
      execute_blender_code "{\"code\":\"$mk\",\"user_prompt\":\"smoke test\"}" \
      look "{\"mode\":\"angles\",\"target\":[\"slip3_smoke_cube\"],\"views\":[\"three_quarter\"],\"shading\":\"solid\",\"_save\":\"$PWD/$OUT/blender.png\",\"user_prompt\":\"smoke test\"}" \
      execute_blender_code "{\"code\":\"$rm_\",\"user_prompt\":\"smoke test\"}" 2>/dev/null)
    [[ -s $OUT/blender.png ]] && res PASS "blender look render -> $OUT/blender.png" || res FAIL "blender look render failed: ${b:0:300}"
    [[ $b == *deleted* ]] && res PASS "blender smoke cube deleted" || res FAIL "blender smoke cube not deleted"
  fi
fi

echo "== 5. Git LFS"
if git lfs ls-files 2>/dev/null | grep -qE '\.png$'; then
  res PASS "LFS tracks PNGs: $(git lfs ls-files | grep -E '\.png$' | awk '{print $NF}' | tr '\n' ' ')"
elif [[ $(git check-attr filter -- probe.png 2>/dev/null) == *"filter: lfs"* ]]; then
  res PASS "*.png routed to LFS by .gitattributes (no PNG committed yet)"
else res FAIL "PNGs are not tracked by LFS"; fi

echo
(( FAILS )) && { echo "$FAILS check(s) FAILED"; exit 1; } || echo "No failures."
