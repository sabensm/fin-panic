#!/bin/sh
# Runs Godot headless with a kill timer, because a SceneTree script that hits a script error never quits.
#   tools/run_headless.sh <secs> <godot args...>     e.g. tools/run_headless.sh 60 --path . --script tools/parse_all.gd
# Exits with Godot's exit code (124 when the timer killed it).
S=$1; shift
godot --headless "$@" 2>&1 & PID=$!
# The timer's sleep must not hold our stdout: killing the subshell leaves the sleep running, and a caller reading
# this script's output through $(...) (tools/test.sh) would wait the full timeout after Godot quit.
( sleep "$S" >/dev/null 2>&1; kill $PID 2>/dev/null && echo "TIMEOUT after ${S}s" ) & K=$!
wait $PID; RC=$?
kill $K 2>/dev/null
[ $RC -eq 143 ] && RC=124
exit $RC
