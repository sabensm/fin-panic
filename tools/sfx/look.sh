#!/bin/zsh
# Pictures of the reels (time across, 100 Hz - 12 kHz up):  tools/sfx/look.sh a b c  -> tools/out/sfx/look/*.png
cd "${0:A:h}/../out/sfx"; mkdir -p look
for d in $@; do ffmpeg -y -v error -i show/${d}_reel.wav -ac 1 -lavfi "showspectrumpic=s=1900x420:mode=combined:color=viridis:scale=log:fscale=log:start=100:stop=12000:legend=0:drange=70" look/$d.png; done
