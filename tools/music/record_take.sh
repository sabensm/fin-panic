#!/bin/zsh
# Records the demo run with the game's own sounds only (no music, no loudness change, so the mix can be judged):
#   tools/music/record_take.sh             the game without music, for tools/music/conduct.py
#   SONG=surf tools/music/record_take.sh   the game playing that song (sfx.wav then holds everything you'd hear)
#   ->  tools/out/music/take/{take.mp4,sfx.wav,music_log.json}
cd "${0:A:h}/../.."
D=$PWD/tools/out/music/${SONG:+game_}${SONG:-take}; rm -rf "$D"; mkdir -p "$D"
SCENE=${SCENE:-music_demo} OUT="$D" FRAMES=jpg perl -e 'alarm 1500; exec @ARGV' godot --path . --write-movie "$D/movie.avi" \
  --fixed-fps 60 --disable-vsync res://tools/capture/scene.tscn --resolution 360x640 -- --debug-save=fresh --song=${SONG:-off} > "$D/godot.log" 2>&1
grep -E "^SCENE_|SCRIPT ERROR|Parse Error" "$D/godot.log"
S=$(python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["first_movie_frame"]/60, m["frames"]/60)' "$D/scene.json") || exit 1
ffmpeg -y -v error -framerate 60 -i "$D/%05d.jpg" -vf scale=720:1280 -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart "$D/take.mp4"
ffmpeg -y -v error -ss ${S% *} -t ${S#* } -i "$D/movie.avi" -vn -ar 44100 -ac 2 -c:a pcm_f32le "$D/sfx.wav"
rm -f "$D"/*.jpg "$D/movie.avi"
echo "TAKE $D/take.mp4 ${S#* } s"
