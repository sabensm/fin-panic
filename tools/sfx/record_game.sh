#!/bin/zsh
# Records the real game with its own effects: each run once with a song (filmed) and once with music off (to measure).
#   tools/sfx/record_game.sh [demo tiger bull meg]   ->  tools/out/sfx/game/<run>.mp4, <run>_off.wav, <run>_log.json
# Then python3 tools/sfx/check_game.py
cd "${0:A:h}/../.."; O=$PWD/tools/out/sfx/game; mkdir -p $O; touch tools/out/.gdignore
one() { n=$1; scene=$2; song=$3; frames=$4; D=$O/_${n}_$song; rm -rf $D; mkdir -p $D
  SCENE=$scene OUT="$D" FRAMES=$frames perl -e 'alarm 550; exec @ARGV' godot --path . --write-movie "$D/movie.avi" --fixed-fps 60 --disable-vsync \
    res://tools/capture/scene.tscn --resolution 360x640 -- --debug-save=fresh --song=$song ${@:5} > "$D/godot.log" 2>&1
  grep -E "SCRIPT ERROR|Parse Error|SCENE_FAIL" "$D/godot.log"
  S=($(python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["first_movie_frame"]/60, m["frames"]/60)' "$D/scene.json")) || { tail -5 $D/godot.log; return 1 }
  w=$O/${n}_$song.wav; ffmpeg -y -v error -ss $S[1] -t $S[2] -i "$D/movie.avi" -vn -ar 44100 -ac 2 -c:a pcm_f32le $w
  if [[ $frames == jpg ]]; then ffmpeg -y -v error -framerate 60 -i "$D/%05d.jpg" -i $w -vf scale=720:1280 -c:v libx264 -preset medium -crf 23 -pix_fmt yuv420p -c:a aac -b:a 256k -shortest -movflags +faststart $O/$n.mp4
  else cp $D/music_log.json $O/${n}_log.json; fi
  rm -rf $D; echo done $n $song }
runs=($@); (( $#runs )) || runs=(demo tiger bull meg)
for r in $runs; do
  case $r in demo) s=sfx_demo; f=(); m=band;; tiger) s=sfx_short; f=(--shark=tiger); m=shark;; bull) s=sfx_short; f=(--shark=bull); m=surf;; meg) s=sfx_short; f=(--meg); m=band;; esac
  one $r $s off movie $f & one $r $s $m jpg $f &
done; wait
