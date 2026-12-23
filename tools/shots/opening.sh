#!/bin/zsh
# Films a title screen and its opening, with sound, and lays the frames out to step through.
#   tools/shots/opening.sh <beach> [godot flags ...]   ->  tools/out/opening/<beach>.mp4, <beach>_sheet.jpg, <beach>_title.png
# env: SIZE (720x1560; iPad 960x1280), WAIT (s of title before the touch, 1.6), LEN (s filmed, 5), SONG (band),
#      EVERY (s between frames on the sheet, 0.1), NAME (file name), HURRY=1 (a second touch), WEAR, FROM/TO (s round the touch, for the sheet)
# Movie Maker films at the project's own size, so this writes an override.cfg while it runs (Godot reads it at start-up;
# docs.godotengine.org 4.7, ProjectSettings "Overriding", read 2026-12-23). Runs of one size can go side by side.
cd "${0:A:h}/../.."; b=$1; shift; O=$PWD/tools/out/opening; mkdir -p $O; touch tools/out/.gdignore
n=${NAME:-$b}; W=${WAIT:-1.6}; L=${LEN:-5}; T=$O/_$n; rm -rf $T; mkdir -p $T; S=${SIZE:-720x1560}
[[ -n $HURRY ]] && touches=$W,$((W + 0.35)) || touches=$W
printf '[display]\nwindow/size/viewport_width=%d\nwindow/size/viewport_height=%d\n' ${S%x*} ${S#*x} > override.cfg
( sleep 4; rm -f override.cfg ) &
OUT_DIR=$T TOUCH=$touches START=$L EVERY=1 COUNT=1 perl -e 'alarm 300; exec @ARGV' godot --path . --write-movie $T/m.avi --fixed-fps 60 --disable-vsync \
  res://tools/shots/shots.tscn -- --debug-save=fresh --beach=$b --song=${SONG:-band} ${WEAR:+--wear=$WEAR} $@ > $T/log.txt 2>&1
grep -E "SCRIPT ERROR|SHADER ERROR|Parse Error|SHOT" -A3 $T/log.txt | grep -v "WARNING\|cleanup" | head -20
ffmpeg -y -v error -i $T/m.avi -c:v libx264 -preset veryfast -crf 17 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart $O/$n.mp4
from=$((W + ${FROM:--0.1})); to=$((W + ${TO:-2.6})); e=${EVERY:-0.1}
ffmpeg -y -v error -ss $from -t $((to - from)) -i $O/$n.mp4 -vf "fps=1/$e,scale=200:-2,tile=9x3" -frames:v 1 -q:v 3 $O/${n}_sheet.jpg
ffmpeg -y -v error -ss $((W - 0.1)) -i $O/$n.mp4 -frames:v 1 $O/${n}_title.png
rm -rf $T; echo $O/$n.mp4
