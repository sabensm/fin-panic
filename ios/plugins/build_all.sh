#!/bin/zsh
# Builds the wrapper of every plugin enabled in export_presets.cfg whose xcframework is missing.
#   ios/plugins/build_all.sh          only what's missing (../../build.sh runs this before each export)
#   ios/plugins/build_all.sh --force  rebuild every enabled plugin (after a Godot upgrade)
# Needs a Mac with Xcode and the Godot source tree that matches the engine (GODOT_SRC, see each build.sh).
# Slip3Ads and RevenueCat also need the vendor SDKs first: ios/plugins/fetch_sdks.sh <a game that has them>.
set -euo pipefail
cd "${0:A:h}"
FORCE=0; [[ ${1:-} == --force ]] && FORCE=1
PRESETS=../../export_presets.cfg
for gdip in */*.gdip; do
  dir=${gdip:h}
  name=$(grep -m1 '^name=' $gdip | cut -d'"' -f2)
  bin=$(grep -m1 '^binary=' $gdip | cut -d'"' -f2); bin=${bin%.xcframework}
  grep -q "^plugins/$name=true" $PRESETS || continue
  if (( FORCE )) || [[ ! -d $dir/$bin.debug.xcframework || ! -d $dir/$bin.release.xcframework ]]; then
    echo "plugin $name: building $dir"
    $dir/build.sh
  fi
done
