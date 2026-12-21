#!/bin/zsh
# Cold-launch timing on a phone: kills the app, launches it, waits, pulls Documents/boot.txt (written by BootClock).
#   ./build.sh device-release <UDID>              first: a Release build is what the App Store runs
#   tools/startup/measure.sh <UDID> <out-dir> [runs=3] [wait=25]
# Retries the launch while the phone is locked. Each run's boot.txt -> <out>/boot_<n>.txt, with the Mac's
# launch time prepended so the gap before the engine starts shows too. Run it twice after an install: the first
# launch of a version on an A12/A13 phone (iPhone XS/XR/11/SE 2) compiles every shader, later ones don't.
set -uo pipefail
cd "${0:A:h:h:h}"
UDID=$1; OUT=$2; RUNS=${3:-3}; WAIT=${4:-25}
BUNDLE=$(grep -m1 "^application/bundle_identifier=" export_presets.cfg | cut -d'"' -f2)
[[ $BUNDLE == *"{{"* ]] && { echo "bundle id is still a placeholder: run new-game.sh first"; exit 1; }
mkdir -p "$OUT"
for n in $(seq 1 $RUNS); do
  until t0=$(python3 -c 'import time;print("%.3f"%time.time())') && \
        xcrun devicectl device process launch --terminate-existing --device "$UDID" "$BUNDLE" >/dev/null 2>&1; do
    sleep 5
  done
  sleep "$WAIT"
  if ! xcrun devicectl device copy from --device "$UDID" --domain-type appDataContainer \
      --domain-identifier "$BUNDLE" --source Documents/boot.txt --destination "$OUT/boot_$n.txt" >/dev/null 2>&1; then
    echo "== run $n: no boot.txt (still loading? try a longer wait)"; continue
  fi
  python3 - "$OUT/boot_$n.txt" "$t0" <<'PY'
import sys,re
p,t0=sys.argv[1],float(sys.argv[2]); s=open(p).read()
m=re.search(r"unix=([\d.]+)",s)
if m: open(p,"w").write("mac launch -> playable (wall clock): %.0f ms\n"%((float(m.group(1))-t0)*1000)+s)
PY
  echo "== run $n"; cat "$OUT/boot_$n.txt"
done
