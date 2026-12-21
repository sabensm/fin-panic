#!/bin/zsh
# Trims a raw take (clip.mp4 + log.txt PAYOFF lines) into one social master, cut around a payoff.
# The raw clock starts at record_from; a PAYOFF tick is a runner tick.
#   tools/capture/master.sh <raw_dir> <shot> <slug> <min_s> <max_s> <prefer_s> [payoff] [lead_s]
#   tools/capture/master.sh "$(python3 tools/edit/clipcfg.py media)/raw/example/default" A1 first_tap 6 15 9 tap 1.5
# Writes <media>/masters/<PREFIX>_<DATE>_<shot>_<slug>_<secs>s_shorts.mp4 (media and prefix from
# tools/edit/clipcfg.py; DATE defaults to today, DEST overrides the folder). Same encode as capture.sh.
# For text, sound effects, slow motion and covers use tools/edit/edit.py instead.
set -e
raw=$1; shot=$2; slug=$3; min_s=$4; max_s=$5; prefer=$6; payoff=${7:-}; lead=${8:-1.0}
raw=${raw:A}
[[ -f "$raw/clip.mp4" && -f "$raw/scene.json" ]] || { echo "need $raw/clip.mp4 and scene.json"; exit 2; }
cd "${0:A:h}/../.."
date=${DATE:-$(date +%Y%m%d)}
dest=${DEST:-"$(python3 tools/edit/clipcfg.py media)/masters"}
prefix=$(python3 tools/edit/clipcfg.py prefix)
mkdir -p "$dest"
record_from=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["record_from"])' "$raw/scene.json")
raw_dur=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$raw/clip.mp4")
start=$(python3 - "$raw/log.txt" "$record_from" "$payoff" "$lead" "$raw_dur" <<'PY'
import sys
log, record_from, payoff, lead, raw_dur = sys.argv[1:]
record_from = int(record_from)
lead = float(lead)
raw_dur = float(raw_dur)
tick = None
if payoff:
    for line in open(log, errors="replace"):
        parts = line.split()
        if len(parts) >= 3 and parts[0] == "PAYOFF" and parts[2] == payoff:
            tick = int(parts[1])
            break
if tick is None:
    start = 0.0
else:
    start = max(0.0, (tick - record_from) / 60.0 - lead)
if start >= raw_dur - 1.0:
    start = 0.0
print(f"{start:.3f}")
PY
)
dur=$(python3 - "$start" "$raw_dur" "$min_s" "$max_s" "$prefer" <<'PY'
import sys
start, raw, lo, hi, prefer = map(float, sys.argv[1:])
room = max(0.0, raw - start)
want = min(hi, max(lo, prefer))
print(f"{min(want, room):.3f}")
PY
)
tmp="$dest/.${shot}_${slug}.tmp.mp4"
fade=$(python3 -c "print(max(0, $dur - 0.06))")
ffmpeg -y -v error -ss "$start" -t "$dur" -i "$raw/clip.mp4" \
  -c:v libx264 -preset slow -crf 16 -profile:v high -pix_fmt yuv420p -r 60 -movflags +faststart \
  -af "afade=t=in:d=0.04,afade=t=out:st=$fade:d=0.06,loudnorm=I=${LUFS:--14}:TP=-1.5:LRA=11,aresample=48000" \
  -c:a aac -b:a 256k -ac 2 "$tmp"
secs=$(python3 -c "import sys; print(int(round(float(sys.argv[1]))))" "$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$tmp")")
out="$dest/${prefix}_${date}_${shot}_${slug}_${secs}s_shorts.mp4"
mv -f "$tmp" "$out"
echo "MASTER $out start=$start dur=$dur payoff=${payoff:-none}"
