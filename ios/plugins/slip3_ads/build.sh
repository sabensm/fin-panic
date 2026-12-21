#!/bin/zsh
# Builds slip3_ads.{debug,release}.xcframework (device arm64 + simulator arm64)
# (our wrapper only; GoogleMobileAds/UserMessagingPlatform.xcframework are Google's, linked at app build)
# against the Godot source tree that matches the engine version (4.7.2).
set -euo pipefail
cd "${0:A:h}"
GODOT_SRC=${GODOT_SRC:-$HOME/Development/godot-src/godot-4.7.2-stable}
OUT=build; rm -rf $OUT slip3_ads.debug.xcframework slip3_ads.release.xcframework; mkdir -p $OUT
DEFS=(-DAPPLE_EMBEDDED_ENABLED -DIOS_ENABLED -DUNIX_ENABLED -DTHREADS_ENABLED -DNDEBUG -DOVERRIDE_ENABLED -DCOREAUDIO_ENABLED -DGLES3_ENABLED -DMETAL_ENABLED -DVULKAN_ENABLED -DRD_ENABLED -D_LIBCPP_REMOVE_TRANSITIVE_INCLUDES)
for cfg in debug release; do
  extra=(); [[ $cfg == debug ]] && extra=(-DDEBUG_ENABLED)
  for plat in iphoneos iphonesimulator; do
    target=arm64-apple-ios16.0; [[ $plat == iphonesimulator ]] && target=arm64-apple-ios16.0-simulator
    SLICE=ios-arm64; [[ $plat == iphonesimulator ]] && SLICE=ios-arm64_x86_64-simulator
    sdk=$(xcrun --sdk $plat --show-sdk-path)
    mkdir -p $OUT/$cfg/$plat
    xcrun --sdk $plat clang++ -c src/slip3_ads.mm -o $OUT/$cfg/$plat/slip3_ads.o \
      -target $target -isysroot $sdk -std=gnu++17 -fobjc-arc -fno-exceptions -O2 \
      $DEFS ${extra[@]} -I"$GODOT_SRC" -I"$GODOT_SRC/platform/ios" -Isrc \
      -F GoogleMobileAds.xcframework/$SLICE -F UserMessagingPlatform.xcframework/$SLICE
    xcrun --sdk $plat libtool -static -o $OUT/$cfg/$plat/libslip3_ads.a $OUT/$cfg/$plat/slip3_ads.o
  done
  xcodebuild -create-xcframework -library $OUT/$cfg/iphoneos/libslip3_ads.a -library $OUT/$cfg/iphonesimulator/libslip3_ads.a \
    -output slip3_ads.$cfg.xcframework >/dev/null
done
rm -rf $OUT
echo "built: $(ls -d slip3_ads.*.xcframework | tr '\n' ' ')"
