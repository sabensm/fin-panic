#!/bin/zsh
# Records a social clip. One command, debug builds, on the Mac (it needs the GPU):
#   tools/capture/capture.sh <scene> [skin …]
#   SEED=7 tools/capture/capture.sh example
# Plays tools/capture/scenes/<scene>.json through tools/capture/runner.gd at 1080×1920, 60 fps (Movie Maker, so
# the clock, physics and sound are exact) and encodes clip.mp4: H.264 High, AAC 256 kbps, loudness -14 LUFS.
# Takes go to <media>/raw/<scene>/<skin> (media: python3 tools/edit/clipcfg.py media, i.e.
# ~/App Resources/<game>/marketing), never into the repo. Then tools/capture/master.sh or tools/edit/edit.py.
# Env: OUT (take folder), SEED, STOP_TICK, LIMIT (watchdog seconds, default 900), WIN (preview window, default
#      360x640), FRAMES=jpg|png|movie (default jpg), LUFS (default -14), KEEP_FRAMES=1, RUNNER (scene .tscn).
cd "${0:A:h}/../.."
scene=$1; shift
[[ -z $scene ]] && { echo "usage: $0 <scene> [skin …]"; exit 2; }
json=tools/capture/scenes/$scene.json
[[ -f $json ]] || { echo "no scene $json"; exit 2; }
skins=($@)
if (( ! $#skins )); then
  skins=($(python3 -c "import json,sys; s=json.load(open(sys.argv[1])); print(' '.join(s.get('sets') or [s.get('skin', s.get('set','default'))]))" $json))
fi
media=$(python3 tools/edit/clipcfg.py media)
fail=0
ext=jpg
[[ ${FRAMES:-jpg} == png ]] && ext=png
for skin in $skins; do
  if [[ -n ${OUT:-} ]]; then
    dir=$OUT
  else
    dir=$media/raw/$scene/$skin
  fi
  mkdir -p $dir
  SCENE=$scene SKIN=$skin OUT="$dir" FRAMES=${FRAMES:-jpg} perl -e 'alarm shift; exec @ARGV' ${LIMIT:-900} \
    godot --path . --write-movie "$dir/movie.avi" --fixed-fps 60 --disable-vsync ${RUNNER:-res://tools/capture/scene.tscn} \
    --resolution ${WIN:-360x640} > "$dir/godot.log" 2>&1
  code=$?
  grep -E "^SCENE_|^PAYOFF|^SLOWMO|^STEP |SCRIPT ERROR|Parse Error" "$dir/godot.log" > "$dir/log.txt"
  cat "$dir/log.txt"
  if (( code != 0 )) || [[ ! -f "$dir/scene.json" ]]; then
    echo "CAPTURE_FAIL $scene/$skin exit $code (full log: $dir/godot.log)"
    fail=1
    continue
  fi
  start=$(python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["first_movie_frame"]/60)' "$dir/scene.json")
  frames=$(python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["frames"])' "$dir/scene.json")
  dur=$(python3 -c "print($frames/60)")
  fade=$(python3 -c "print(max(0, $dur - 0.06))")
  af="afade=t=in:d=0.04,afade=t=out:st=$fade:d=0.06,loudnorm=I=${LUFS:--14}:TP=-1.5:LRA=11,aresample=48000"
  if [[ ${FRAMES:-jpg} == movie ]]; then
    ffmpeg -y -v error -ss $start -t $dur -i "$dir/movie.avi" \
      -c:v libx264 -preset slow -crf 16 -profile:v high -pix_fmt yuv420p -r 60 -movflags +faststart \
      -af "$af" -c:a aac -b:a 256k "$dir/clip.mp4"
  else
    ffmpeg -y -v error -framerate 60 -i "$dir/%05d.$ext" -ss $start -t $dur -i "$dir/movie.avi" \
      -map 0:v -map 1:a -c:v libx264 -preset slow -crf 16 -profile:v high -pix_fmt yuv420p -r 60 -movflags +faststart \
      -af "$af" -c:a aac -b:a 256k -shortest "$dir/clip.mp4"
  fi
  enc=$?
  if (( enc != 0 )) || [[ ! -f "$dir/clip.mp4" ]]; then
    echo "ENCODE_FAIL $dir"
    fail=1
    continue
  fi
  echo "CLIP $dir/clip.mp4 frames=$frames"
  rm -f "$dir/movie.avi"
  # Masters are cut from clip.mp4; the frames are only needed until this encode is done.
  if [[ ${KEEP_FRAMES:-0} != 1 ]]; then
    rm -f "$dir"/*.$ext(N)
  fi
done
exit $fail
