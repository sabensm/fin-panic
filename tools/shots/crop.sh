#!/bin/zsh
# The picture part of a title shot, enlarged.  tools/shots/crop.sh <name> [x y w h of 600x1300] -> tools/out/title/<name>_crop.png
cd "${0:A:h}/../.."; x=${2:-0} y=${3:-380} w=${4:-600} h=${5:-460}
ffmpeg -y -v error -i tools/out/title/$1.png -vf "crop=$w:$h:$x:$y,scale=1400:-2:flags=lanczos" tools/out/title/$1_crop.png
