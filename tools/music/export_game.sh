#!/bin/zsh
# Puts the rendered songs and the wind-up sound in the game (after render.py a b c), then checks them.
#   tools/music/export_game.sh   ->  assets/audio/music/<song>/*.ogg, assets/audio/windup.wav     KBPS=96
cd "${0:A:h}/../.."; O=tools/out/music; M=assets/audio/music; B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}
a=()
for p in a:band b:surf c:shark; do d=${p%:*}; s=${p#*:}; mkdir -p $M/$s
  for n in isle swim chase sting_caught sting_land sting_perfect sting_pickup; do a+=($O/$d/$n.wav $M/$s/${n#sting_}.ogg); done; done
$B -b --factory-startup -P tools/music/encode.py -- ${KBPS:-96} $a > $O/encode.log 2>&1 || { tail $O/encode.log; exit 1; }
(cd tools/music && python3 - <<'PY'
from conduct import *
x = windup(.65) * .8; save("../out/music/windup.wav", x); print("wind-up peak", round(float(np.abs(x).max()), 2))
for d, s in (("a", "band"), ("b", "surf"), ("c", "shark")):
    for n in ("isle", "swim", "chase"):
        w = load(f"{OUT}/{d}/{n}.wav"); o = load(f"../../assets/audio/music/{s}/{n}.ogg"); a, b = w[0, SR * 20:SR * 21], o[0, SR * 20 - 4000:SR * 21 + 4000]
        lag = int(np.argmax(np.correlate(b, a, "valid"))) - 4000; print(s, n, "shift", lag, "samples; length", o.shape[1] - w.shape[1], "longer; level", round(lufs(o)["I"] - lufs(w)["I"], 2), "dB")
PY
)
ffmpeg -y -v error -i $O/windup.wav -ac 1 -ar 44100 -c:a pcm_s16le assets/audio/windup.wav
du -ch $M/*/*.ogg assets/audio/windup.wav | tail -1
