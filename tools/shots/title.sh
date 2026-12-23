#!/bin/zsh
# One quick picture of a title screen.   tools/shots/title.sh <beach> [godot flags]  ->  tools/out/title/<name>.png
# env: BUILD=1 rebuilds the beach first (BUILD=near|vista: only that half), SIZE (600x1300; iPad 900x1200; taller windows than the Mac's screen get squashed), START (s, 1.2), NAME, NOHUD=1, SHOP=hat
cd "${0:A:h}/../.."; b=$1; shift; n=${NAME:-$b}; T=$PWD/tools/out/title/_$n; mkdir -p $T
if [[ -n $BUILD ]]; then
  blender -b --factory-startup -P art/source/scripts/build_beaches.py -- $b ${BUILD/1/} 2>&1 | grep -E "^TRIS|Error|Traceback|line " | grep -v "/numpy/"
  tools/import_glb.sh 
fi
OUT_DIR=$T COUNT=1 START=${START:-1.2} perl -e 'alarm 60; exec @ARGV' godot --path . --resolution ${SIZE:-600x1300} res://tools/shots/shots.tscn -- --debug-save=fresh --beach=$b $@ > $T/log.txt 2>&1
grep -E "SCRIPT ERROR|SHADER ERROR|Parse Error|SHOT" -A3 $T/log.txt | grep -v "WARNING\|cleanup" | head -20
mv $T/shot_00.png tools/out/title/$n.png; rm -rf $T
