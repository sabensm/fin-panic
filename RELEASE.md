# Releasing to the App Store

A checklist, learned from Golf Gone Far, Plonk, Sorry, Mayor and Formation Lab. Go top to bottom.

## Once per game
- [ ] Bundle id registered and an App Store Connect app record made (name, SKU, primary language, category).
- [ ] App Privacy filled in to match what the game sends: PostHog is Usage Data → Product Interaction, not used for
      tracking; AdMob adds Identifiers + Advertising Data, used for tracking; RevenueCat adds Purchases.
- [ ] Privacy policy URL live and matching the App Privacy answers. Support URL live.
- [ ] Age rating questionnaire. If ads show, say so.
- [ ] In-app purchases made in App Store Connect with prices, review screenshot and notes; the RevenueCat project
      has the App Store Connect API key and In-App Purchase key; one sandbox purchase checked on a device.

## Every version
- [ ] `application/short_version` bumped in `export_presets.cfg`.
- [ ] Store art made with `tools/store/` and `python3 tools/store/check_assets.py` says ALL OK.
- [ ] `tools/test.sh` says ALL PASS, then `./build.sh release-check` says OK.
- [ ] `python3 tools/i18n/i18n.py check --release` passes (no new English line left untranslated).
- [ ] Played a Release build on a phone (`./build.sh device-release`), on the oldest phone we support if we have it.
- [ ] Added a material in code since last time? Rerun `tools/startup/bake_materials.tscn` and commit its scene.
      First launch of the new version on an iPhone 11 shows "This only happens once" and reaches the game
      (`tools/startup/measure.sh`).
- [ ] `scripts/game_services.gd` has the real keys, products and ad units, and `REVIEW_DEMO` is false
      (`./build.sh archive` refuses otherwise).
- [ ] `./build.sh archive`, commit the build number, upload.
- [ ] Screenshots and preview video current; listing text checked.
- [ ] On the version page: pick the build, and **attach any new in-app purchases** (a first IAP is reviewed only
      when attached to a version).
- [ ] App Review notes: how to reach the purchases and ads, that there is no login, and when the tracking question
      shows. Record a short video with `./build.sh device-review` (fresh install, test ads) if a flow is hard to find.

## Languages
- A language ships when it is in project.godot's translation list; iOS then lists it under the app. Drop one with
  `python3 tools/i18n/i18n.py remove <lang>` rather than ship it half done.
- Before a language's first release: the back-translation check in `tools/i18n/README.md`, store screenshots made
  with `LOCALE=<lang>` and looked at, and ideally one native speaker playing the first five minutes.
- The home-screen name per language: `application/config/name_localized` in project.godot (leave it empty to keep
  the English name everywhere).
- The App Store listing (name, subtitle, description, keywords, screenshots) is set per language in App Store
  Connect; it is not read from the game.
- The tracking question's text (`NSUserTrackingUsageDescription`) and the photo-saving text come from the plugins'
  plist and stay English for now.

## Tracking question (ATT)
Plonk was rejected (guideline 2.1) because the question only appeared right before the first ad, from day two, so
the reviewer never saw it. Ask at one fixed early point every launch until answered: `Ads.ask_tracking_early()`
once the first screen is up. The purpose string is in `export_presets.cfg`.

## Spam (guideline 4.3(a))
Apple rejects apps that look like a copy of another app or of our own. Before submitting a new game:
- [ ] It does not reuse another of our games' code, art or listing layout in a way a reviewer would notice.
- [ ] Name, icon, screenshots and first minute of play are its own.
- [ ] The listing leads with what is new about it, not with a genre everyone shares.
