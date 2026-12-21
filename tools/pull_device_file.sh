#!/bin/zsh
# Copies a file out of the game's Documents folder on a phone (user:// on iOS): perf.txt, boot.txt, screenshots.
#   tools/pull_device_file.sh [file] [UDID] [out dir]     defaults: perf.txt, $GAME_DEVICE, build/device/
set -euo pipefail
cd "${0:A:h:h}"
FILE=${1:-perf.txt}
UDID=${2:-${GAME_DEVICE:-00008150-000044980287801C}}
OUT=${3:-build/device}
BUNDLE=$(grep -m1 "^application/bundle_identifier=" export_presets.cfg | cut -d'"' -f2)
mkdir -p "$OUT"
xcrun devicectl device copy from --device "$UDID" --domain-type appDataContainer --domain-identifier "$BUNDLE" \
  --source "Documents/$FILE" --destination "$OUT/$FILE" >/dev/null
echo "$OUT/$FILE"
