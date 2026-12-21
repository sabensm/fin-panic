#!/bin/zsh
# Runs one store job in a window (it needs the GPU) with a watchdog: a script error leaves Godot idling.
#   tools/store/run.sh [scene] [seconds]         default scene res://tools/store/grab.tscn, 300 s
# Settings pass through the environment: DEV=ipad13 SHOT=title tools/store/run.sh
# MOVIE=tools/store/out/takes/vid_iphone/play.avi records sound too (Movie Maker), for preview takes.
cd "${0:A:h}/../.."
scene=${1:-res://tools/store/grab.tscn}; limit=${2:-300}
log=${TMPDIR:-/tmp}/store-$$.log
movie=(); [[ -n $MOVIE ]] && { mkdir -p ${MOVIE:h}; movie=(--write-movie $MOVIE) }
godot --path . $movie --fixed-fps 30 "$scene" --resolution ${RES:-300x600} > $log 2>&1 &
pid=$!
( sleep $limit; kill $pid 2>/dev/null ) &
dog=$!
wait $pid; code=$?
kill $dog 2>/dev/null
grep -E "SAVED|TAKE_DONE|STUDIO_DONE|REEL_DONE|SCRIPT ERROR|Parse Error|^ERROR|at: |WARN_STORE" $log | grep -v "Godot Engine" | head -40
exit $code
