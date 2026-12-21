#!/bin/zsh
# Builds revenuecat_godot.{debug,release}.xcframework (device arm64 + simulator arm64)
# (our wrapper only; RevenueCat.xcframework is RevenueCat's SDK 5.87.1, embedded at app build:
#  ios-arm64 + arm64 simulator slices of RevenueCat.xcframework.zip from github.com/RevenueCat/purchases-ios releases)
# against the Godot source tree that matches the engine version (4.7.2).
set -euo pipefail
cd "${0:A:h}"
GODOT_SRC=${GODOT_SRC:-$HOME/Development/godot-src/godot-4.7.2-stable}
OUT=build; rm -rf $OUT revenuecat_godot.debug.xcframework revenuecat_godot.release.xcframework; mkdir -p $OUT
DEFS=(-DAPPLE_EMBEDDED_ENABLED -DIOS_ENABLED -DUNIX_ENABLED -DTHREADS_ENABLED -DNDEBUG -DOVERRIDE_ENABLED -DCOREAUDIO_ENABLED -DGLES3_ENABLED -DMETAL_ENABLED -DVULKAN_ENABLED -DRD_ENABLED -D_LIBCPP_REMOVE_TRANSITIVE_INCLUDES)
for cfg in debug release; do
  extra=(); [[ $cfg == debug ]] && extra=(-DDEBUG_ENABLED)
  for plat in iphoneos iphonesimulator; do
    target=arm64-apple-ios16.0; [[ $plat == iphonesimulator ]] && target=arm64-apple-ios16.0-simulator
    SLICE=ios-arm64; [[ $plat == iphonesimulator ]] && SLICE=ios-arm64-simulator
    sdk=$(xcrun --sdk $plat --show-sdk-path)
    mkdir -p $OUT/$cfg/$plat
    xcrun --sdk $plat clang++ -c src/revenuecat_godot.mm -o $OUT/$cfg/$plat/revenuecat_godot.o \
      -target $target -isysroot $sdk -std=gnu++17 -fobjc-arc -fno-exceptions -O2 \
      $DEFS ${extra[@]} -I"$GODOT_SRC" -I"$GODOT_SRC/platform/ios" -Isrc \
      -F RevenueCat.xcframework/$SLICE
    xcrun --sdk $plat libtool -static -o $OUT/$cfg/$plat/librevenuecat_godot.a $OUT/$cfg/$plat/revenuecat_godot.o
  done
  xcodebuild -create-xcframework -library $OUT/$cfg/iphoneos/librevenuecat_godot.a -library $OUT/$cfg/iphonesimulator/librevenuecat_godot.a \
    -output revenuecat_godot.$cfg.xcframework >/dev/null
done
rm -rf $OUT
echo "built: $(ls -d revenuecat_godot.*.xcframework | tr '\n' ' ')"
