#!/bin/zsh
# Godot -> Xcode build loop. Name, bundle id and team come from export_presets.cfg.
#   ./build.sh device [UDID]   Debug build, install & launch on a paired iPhone
#   ./build.sh device-release [UDID]   Release build on a phone: what the App Store ships (start-up timing)
#   ./build.sh device-review [UDID]    Release build with Google's test ads, fresh install (App Review recording)
#   ./build.sh release-check   Export the release build and prove debug/ and tools/ are not in it
#   ./build.sh sim [UDID]      Debug build, install & launch on the booted Simulator
#   ./build.sh archive         Release archive + App Store IPA (sets a fresh build number)
#   ./build.sh xcode           Export Debug and open the generated Xcode project
set -euo pipefail
cd "${0:A:h}"
MODE=${1:-device}
preset() { grep -m1 "^$1=" export_presets.cfg | cut -d'"' -f2; }
NAME=$(basename "$(preset export_path)" .xcodeproj)
BUNDLE=$(preset application/bundle_identifier)
TEAM=$(preset application/app_store_team_id)
PROJ=build/ios/$NAME.xcodeproj
DD=build/dd
quiet() { grep -v -E "ld: warning|DVTDeveloperAccountManager|boot_splash|project_settings.cpp" || true; }

export_project() {
  mkdir -p build/ios; touch build/.gdignore
  ios/plugins/build_all.sh   # builds any enabled plugin wrapper that isn't built yet
  godot --headless --import >/dev/null 2>&1 || true
  # Godot 4.7.2's export cache (.godot/exported) goes stale two ways:
  # - A resource's binary conversion is keyed on the .tres alone, so a data script's changed Packed*Array defaults
  #   would ship old values (Sorry Mayor, 2026-12-06): drop the cache when a data script is newer.
  # - The shader baker's list only grows, so shaders that have since changed still ship (4.3 MB on 2026-12-24): a
  #   release export always starts empty (about 6 minutes); a debug one keeps the leftovers and the time. Don't clear
  #   just the shader_baker folder: it only bakes for scenes that are exported again, so the pack would lose shaders
  #   it needs (editor/export/shader_baker_export_plugin.cpp, _end_customize_resources, read 2026-12-24).
  if [[ $1 == --export-release ]] || { [ -d .godot/exported ] &&
      [ -n "$(find scripts/data -name '*.gd' -newer .godot/exported 2>/dev/null)" ]; }; then
    rm -rf .godot/exported
  fi
  # Not headless: the shader baker (export_presets.cfg shader_baker/enabled) needs a GPU to compile Metal shaders.
  godot "$1" iOS "$PROJ" 2>&1 | { grep -E "^ERROR" || true; } | quiet
  # The baker bakes the 3D shaders in FP16 and FP32; iOS only loads FP16 (docs/SIZE_PLAN.md #1).
  python3 tools/strip_fp32_shaders.py build/ios/$NAME.pck
  add_alt_icons
}

# Alternate app icons (Slip3Native.set_app_icon): each ios/alt_icons/<Name>.png (1024², no alpha) becomes an
# appiconset in the exported asset catalog, and the build setting lists them so actool writes CFBundleAlternateIcons.
add_alt_icons() {
  local xc=build/ios/$NAME/Images.xcassets names=()
  for png in ios/alt_icons/*.png(N); do
    local n=${png:t:r}
    mkdir -p $xc/$n.appiconset
    cp $png $xc/$n.appiconset/$n.png
    printf '{"images":[{"filename":"%s.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}' $n > $xc/$n.appiconset/Contents.json
    names+=$n
  done
  (( ${#names} )) || return 0
  sed -i '' -e '/ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES/d' \
    -e "s/^\([[:space:]]*\)ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;/&\\
\1ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES = \"${names[*]}\";/" $PROJ/project.pbxproj
}

install_and_launch() {  # $1 UDID, $2 Debug|Release
  for i in 1 2 3; do
    xcrun devicectl device install app --device "$1" $DD/Build/Products/$2-iphoneos/$NAME.app >/dev/null 2>&1 && break
    echo "install retry $i (is the phone unlocked?)"; sleep 3
  done
  [[ -n ${NO_LAUNCH:-} ]] && { echo "Installed; not launched."; return 0; }
  xcrun devicectl device process launch --terminate-existing --device "$1" $BUNDLE
}

case $MODE in
  device)
    UDID=${2:-${GAME_DEVICE:-00008150-000044980287801C}}  # default: iPhone 17 Pro
    export_project --export-debug
    xcodebuild -project $PROJ -scheme $NAME -configuration Debug -destination "id=$UDID" \
      -derivedDataPath $DD -allowProvisioningUpdates build -quiet 2>&1 | quiet
    install_and_launch "$UDID" Debug ;;
  device-release)
    UDID=${2:-${GAME_DEVICE:-00008150-000044980287801C}}
    export_project --export-release
    xcodebuild -project $PROJ -scheme $NAME -configuration Release -destination "id=$UDID" \
      -derivedDataPath $DD -allowProvisioningUpdates CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="Apple Development" \
      DEVELOPMENT_TEAM=$TEAM build -quiet 2>&1 | quiet
    install_and_launch "$UDID" Release ;;
  device-review)
    # For the App Review screen recording: a Release build with Google's test ads (GameServices.REVIEW_DEMO, on for
    # this export only), installed fresh (the save is wiped) so the tracking question shows again. Not launched:
    # start the screen recording, then open the app.
    UDID=${2:-${GAME_DEVICE:-00008150-000044980287801C}}
    sed -i '' 's/^const REVIEW_DEMO := false$/const REVIEW_DEMO := true/' scripts/game_services.gd
    xcrun devicectl device uninstall app --device "$UDID" $BUNDLE >/dev/null 2>&1 || true
    NO_LAUNCH=1 "$0" device-release "$UDID" && rc=0 || rc=$?  # set -e must not skip the switch-back
    sed -i '' 's/^const REVIEW_DEMO := true$/const REVIEW_DEMO := false/' scripts/game_services.gd
    exit $rc ;;
  sim)
    UDID=${2:-$(xcrun simctl list devices booted | grep -oE '[0-9A-F-]{36}' | head -1)}
    export_project --export-debug
    xcodebuild -project $PROJ -scheme $NAME -configuration Debug -destination "platform=iOS Simulator,id=$UDID" \
      -derivedDataPath $DD build -quiet 2>&1 | quiet
    xcrun simctl install "$UDID" $DD/Build/Products/Debug-iphonesimulator/$NAME.app
    xcrun simctl launch "$UDID" $BUNDLE ;;
  archive)
    grep -q '^const REVIEW_DEMO := false$' scripts/game_services.gd || { echo "FAIL: GameServices.REVIEW_DEMO is on"; exit 1; }
    # Real ads and purchases only: no empty keys or units, and not Google's sample AdMob app.
    if grep -qE '^const REVENUECAT_KEY := ""|"unit": ""' scripts/game_services.gd || grep -q 'GADApplicationIdentifier="ca-app-pub-3940256099942544' export_presets.cfg; then
      echo "FAIL: fill in the RevenueCat key and ad units (scripts/game_services.gd) and the AdMob app id (export_presets.cfg)"; exit 1
    fi
    BUILD_NUM=$(date +%Y%m%d%H%M)
    sed -i '' "s/^application\/version=.*/application\/version=\"$BUILD_NUM\"/" export_presets.cfg
    # Keep config/version = the App Store version (analytics app_version and anything keyed on it read this).
    if grep -q '^config/version=' project.godot; then
      sed -i '' "s/^config\/version=.*/config\/version=\"$(preset application/short_version)\"/" project.godot
    else
      sed -i '' "s/^config\/name=.*/&\\
config\/version=\"$(preset application/short_version)\"/" project.godot
    fi
    export_project --export-release
    rm -rf build/$NAME.xcarchive build/ipa
    xcodebuild -project $PROJ -scheme $NAME -configuration Release -destination 'generic/platform=iOS' \
      -archivePath build/$NAME.xcarchive -allowProvisioningUpdates \
      CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="Apple Development" DEVELOPMENT_TEAM=$TEAM archive -quiet 2>&1 | quiet
    cat > build/ExportOptions.plist <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>teamID</key><string>$TEAM</string>
  <key>signingStyle</key><string>automatic</string>
  <key>destination</key><string>export</string>
</dict></plist>
PL
    xcodebuild -exportArchive -archivePath build/$NAME.xcarchive -exportPath build/ipa \
      -exportOptionsPlist build/ExportOptions.plist -allowProvisioningUpdates -quiet 2>&1 | quiet
    echo "Build $BUILD_NUM -> build/$NAME.xcarchive (Organizer) / build/ipa/$NAME.ipa" ;;
  xcode)
    export_project --export-debug
    open $PROJ ;;
  release-check)
    # The export filter (export_presets.cfg exclude_filter) must keep debug/ and tools/ out of what ships.
    export_project --export-release
    PCK=$(ls build/ios/*.pck | head -1)
    if strings "$PCK" | grep -qE "res://(debug|tools)/"; then echo "FAIL: debug/ or tools/ found in $PCK"; exit 1; fi
    echo "OK: $PCK has no debug/ or tools/ ($(du -h "$PCK" | cut -f1))" ;;
  *) echo "usage: ./build.sh device|device-release|device-review|sim|archive|xcode|release-check"; exit 1 ;;
esac
