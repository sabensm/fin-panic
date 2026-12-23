#!/bin/zsh
# Films a title screen and its opening, with sound, and lays the frames out to step through.
#   tools/shots/opening.sh <beach> [godot flags ...]   ->  tools/out/opening/<beach>.mp4, <beach>_sheet.jpg
# env: SIZE (default 720x1560; iPad 1024x1366), WAIT (s of title before the touch, 2.5), LEN (s filmed, 6), SONG (band),
#      EVERY (s between frames on the sheet, 0.1), NAME (file name), HURRY=1 (a second touch), WEAR, FROM/TO (s round the touch on the sheet)
cd "${0:A:h}/../.."; b=$1; shift; O=$PWD/tools/out/opening; mkdir -p $O; touch tools/out/.gdignore
n=${NAME:-$b}; W=${WAIT:-2.5}; L=${LEN:-6}; T=$O/_$n; rm -rf $T; mkdir -p $T
[[ -n $HURRY ]] && touches=$W,$((W + 0.35)) || touches=$W
OUT_DIR=$T TOUCH=$touches START=$L EVERY=1 COUNT=1 perl -e 'alarm 300; exec @ARGV' godot --path . --write-movie $T/m.avi --fixed-fps 60 --disable-vsync \
  res://tools/shots/shots.tscn --resolution ${SIZE:-720x1560} -- --debug-save=fresh --beach=$b --song=${SONG:-band} ${WEAR:+--wear=$WEAR} $@ > $T/log.txt 2>&1
grep -E "SCRIPT ERROR|SHADER ERROR|Parse Error|^ERROR|SHOT" -A3 $T/log.txt | head -20
ffmpeg -y -v error -i $T/m.avi -c:v libx264 -preset medium -crf 18 -pix_fmt yuv420p -vf "scale=trunc(iw/2)*2:trunc(ih/2)*2" -c:a aac -b:a 192k -movflags +faststart $O/$n.mp4
from=$((W + ${FROM:--0.1})); to=$((W + ${TO:-2.6})); e=${EVERY:-0.1}
ffmpeg -y -v error -ss $from -t $((to - from)) -i $O/$n.mp4 -vf "fps=1/$e,scale=230:-2,tile=9x3" -frames:v 1 -q:v 3 $O/${n}_sheet.jpg
ffmpeg -y -v error -ss $((W - 0.3)) -i $O/$n.mp4 -frames:v 1 $O/${n}_title.png
rm -rf $T; echo $O/$n.mp4
