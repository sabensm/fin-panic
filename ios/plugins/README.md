# iOS plugins

Shared by every Slip3 game. One copy here; `addons/slip3/sync.sh` copies this folder and the services kit into a game.

| Plugin | Singleton | On by default | What it does |
|---|---|---|---|
| `slip3_native` | `Slip3Native` | yes | one-shot haptics + prepare, other-audio check, share sheet with a LinkPresentation preview, Game Center (sign in, submit, show, load scores), iCloud key-value store (incl. `cloud_keys()` for the save's per-device records), review request, alternate app icons, launch cover, `post_json` (keeps an upload alive when the app goes to the background) |
| `slip3_ads` | `Slip3Ads` | no | AdMob rewarded + interstitial placements, Google's consent form (UMP), App Tracking Transparency, privacy options |
| `revenuecat` | `RevenueCat` | no | RevenueCat Purchases: products, purchase, restore, customer info |

Merged from `longball_native` (Golf Gone Far), `sorrymayor_native`, `plonk_native` and `bonk_native`; ads from `sorrymayor_ads`; RevenueCat from Sorry Mayor (the newest copy, with transaction ids).

## Turning one on
In `export_presets.cfg`: `plugins/Slip3Ads=true`, `plugins/RevenueCat=true`. Ads also need `plugins_plist/GADApplicationIdentifier` (the game's AdMob app id).
The GDScript side (`addons/slip3/`) checks `Engine.has_singleton` and works without any of them (desktop, tools, a game that sells nothing).

## Building
`./build.sh` (the game's) runs `ios/plugins/build_all.sh` before every export: it builds any enabled wrapper that has no xcframework yet. Commit the built `*.debug.xcframework` / `*.release.xcframework` so the next machine doesn't need the Godot source.

After a Godot upgrade: point `GODOT_SRC` at the new source tree, update the version in each `build.sh`, then `ios/plugins/build_all.sh --force`.

## Vendor SDKs (not in the template)
Slip3Ads links Google's `GoogleMobileAds` + `UserMessagingPlatform` xcframeworks (SDK 13.13.0) and their privacy bundles; RevenueCat embeds `RevenueCat.xcframework` (5.87.1). They are large binaries, so the template leaves them out. Copy them from a game that has them:

    ios/plugins/fetch_sdks.sh ~/Development/sorrymayor

To update an SDK, replace the xcframeworks (and Google's privacy bundles) from the vendor's release zip and rebuild the wrapper.

## Not yet run
These were merged on 2026-12-14 in a session with no Mac. Nothing here has been compiled: the first `./build.sh device` builds them, and any compile error lands there.
