#!/bin/zsh
# Conducts, measures and draws every direction (after render.py). SKIP=1 leaves the rendering out.
cd "${0:A:h}"; O=../out/music
(( $# )) || set -- a b c
for d in $@; do ( [[ -n $SKIP ]] || python3 render.py $d >/dev/null; python3 conduct.py $d && python3 look.py $d | grep -E "isle|chase" && python3 check.py $d
  ffmpeg -y -v error -i $O/show/piece_$d.wav -lavfi "showspectrumpic=s=1400x330:mode=combined:color=viridis:scale=log:fscale=log:start=40:stop=16000:legend=0:drange=70" $O/look/p$d.png ) & done; wait
ffmpeg -y -v error -i $O/look/pa.png -i $O/look/pb.png -i $O/look/pc.png -filter_complex vstack=3 $O/look/pieces.png
