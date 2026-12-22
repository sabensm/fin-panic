#!/bin/zsh
# Films the demo run once and records the game's real music under it, effects muted, for each song. Same run every time.
#   tools/sfx/record_beds.sh        ->  tools/out/sfx/bed/{take.mp4,music_log.json,off.wav,band.wav,surf.wav,shark.wav}
cd "${0:A:h}/../.."; B=$PWD/tools/out/sfx/bed; NOFX=1; mkdir -p $B; touch tools/out/.gdignore  # or Godot imports every take and sample in there
one() { D=$B/_${3:-$1}; rm -rf $D; mkdir -p $D
  SCENE=sfx_demo NOSFX=$NOFX OUT="$D" FRAMES=$2 perl -e 'alarm 900; exec @ARGV' godot --path . --write-movie "$D/movie.avi" --fixed-fps 60 --disable-vsync \
    res://tools/capture/scene.tscn --resolution 360x640 -- --debug-save=fresh --song=$1 > "$D/godot.log" 2>&1
  grep -E "^SCENE_|SCRIPT ERROR|Parse Error" "$D/godot.log"
  S=($(python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["first_movie_frame"]/60, m["frames"]/60)' "$D/scene.json")) || return 1
  ffmpeg -y -v error -ss $S[1] -t $S[2] -i "$D/movie.avi" -vn -ar 44100 -ac 2 -c:a pcm_f32le "$B/${3:-$1}.wav"
  [[ $2 == jpg ]] && ffmpeg -y -v error -framerate 60 -i "$D/%05d.jpg" -vf scale=720:1280 -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart $B/take.mp4 && cp $D/music_log.json $B/
  cmp $B/music_log.json $D/music_log.json 2>/dev/null; rm -rf $D }
# TODAY=1: the game as it is now, its own effects on, for comparison -> bed/today.wav
if [[ -n $TODAY ]]; then NOFX=; one band movie today; exit; fi
one off jpg & one band movie & wait; one surf movie & one shark movie & wait; echo DONE
