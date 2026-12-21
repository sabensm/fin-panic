#!/bin/zsh
# Puts the third-party SDK binaries the plugins link into place. They are large (Google's ads
# SDKs ~40 MB, RevenueCat ~41 MB), so the template does not carry them; a new game copies them
# once and commits them in its own repo (Golf Gone Far and Sorry Mayor do the same).
#
#   ios/plugins/fetch_sdks.sh ~/Development/sorrymayor     copy from a game that already has them
#
# To take a newer SDK instead: GoogleMobileAds + UserMessagingPlatform (xcframeworks and their
# resource bundles) from Google's iOS SDK zip, RevenueCat.xcframework from RevenueCat's
# purchases-ios release zip (>= 5.87.1). Then rebuild each wrapper with its build.sh.
set -euo pipefail
cd "${0:A:h}"
SRC=${1:?usage: fetch_sdks.sh <path to a game repo that has the SDKs>}
pick() { # first existing path among the arguments
  for p in "$@"; do [[ -e $p ]] && { echo $p; return 0; }; done; return 1
}
ADS=$(pick $SRC/ios/plugins/sorrymayor_ads $SRC/ios/plugins/longball_ads $SRC/ios/plugins/slip3_ads) || { echo "no ads plugin under $SRC/ios/plugins"; exit 1; }
for f in GoogleMobileAds.xcframework UserMessagingPlatform.xcframework GoogleMobileAdsResources.bundle UserMessagingPlatformResources.bundle; do
  rm -rf slip3_ads/$f; cp -R $ADS/$f slip3_ads/$f
done
rm -rf revenuecat/RevenueCat.xcframework; cp -R $SRC/ios/plugins/revenuecat/RevenueCat.xcframework revenuecat/
echo "copied the Google ads SDKs from $ADS and RevenueCat from $SRC/ios/plugins/revenuecat"
echo "next: ./slip3_native/build.sh, ./slip3_ads/build.sh, ./revenuecat/build.sh (needs GODOT_SRC)"
