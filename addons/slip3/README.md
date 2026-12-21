# Slip3 services kit (`addons/slip3/`)

The parts every Slip3 game rebuilt by hand: saving with iCloud sync, sound, purchases, ads, analytics, the rating
prompt, haptics, a frame log. Generic code lives here and is never edited in a game; everything that belongs to one
game (keys, products, ad units, save fields, caps) lives in that game's `scripts/game_services.gd`.

Version: `VERSION`. A fix lands in the template first, then `addons/slip3/sync.sh <game>` copies it into each game.

## Autoloads (order matters, set in project.godot)
| Name | File | What it does |
|---|---|---|
| `Save` | `save.gd` | `user://save.cfg` written safely (temp file, read back, old copy kept as `.bak`), migrations, settings, device-local values, iCloud sync across the player's devices (`sync_merge.gd`) |
| `Analytics` | `analytics.gd` | PostHog over HTTPS, no SDK; queue kept across launches; debug builds and tools send nothing; USAGE DATA switch (`Analytics.set_enabled`) |
| `Sound` | `sound.gd` | Sfx and Music buses, effects made in code on a worker, music silent while another app plays audio |
| `Store` | `store.gd` | RevenueCat purchases, prices only from the App Store, restore, packs granted once per transaction, ownership kept through resets |
| `Ads` | `ads.gd` | AdMob rewarded + interstitial, daily caps and pacing, the tracking question (ATT) at one fixed early point |
| `Review` | `review.gd` | the App Store rating prompt at chosen moments, with caps (`review_rules.gd`) |

Plain classes (no autoload): `Slip3` (`slip3.gd`: dates, ids, debug flags), `Haptics` (one-shot taps through the
native plugin, never `Input.vibrate_handheld`), `Slip3Merge`, `ReviewRules`, `Slip3Perf`, `Slip3Idle` (`idle.gd`: 30 fps on a calm screen after 3 s without a touch; turn it on per screen with `Slip3Idle.calm(get_tree(), true)`, off in play), `Slip3Locale` (`locale.gd`).

## Using it in a game
- Fill in `scripts/game_services.gd`: save defaults and sync rules, PostHog key, RevenueCat key and products,
  AdMob unit ids, interstitial pacing, review caps. Empty keys are fine: that service just stays off.
- Call `Store.start()` once the first screen is playable, and `Ads.ask_tracking_early()` at one fixed early point
  (before any ad). App Review rejected Plonk when the tracking question only showed before the first ad on day two.
- `Review.note(&"new_best")` at a good moment, `Review.ask_if_idle()` where the game is calm.
- Turn on native plugins in `export_presets.cfg` (`plugins/Slip3Ads=true`, `plugins/RevenueCat=true`); see
  `ios/plugins/README.md`. Without them everything still runs: debug builds fake the store and show a TEST AD card.

## Screens (`ui/`)
Plain classes, no autoloads, all drawn in code with one look (`GameServices.UI_STYLE` / `UI_FONTS` override it).
Prefixed `Slip3` so they never clash with a game's own `UiKit`, `SafeArea` or `ModalSheet`.
| Class | File | What it does |
|---|---|---|
| `Slip3Ui` | `ui/ui.gd` | colours, fonts, theme, buttons, cards, switch rows; `is_tap_release` (close on release: iOS sends a touch and a mouse event, so closing on press let the tap fall through to the button below); `touch_scroll` (drags start on cards and buttons too); `fit_ui_scale` (iPad: UI stays near phone size, centred column up to `UI_COLUMN_MAX`) |
| `Slip3SafeArea` | `ui/safe_area.gd` | MarginContainer that keeps content clear of the notch and home bar; `--fake-notch` on desktop |
| `Slip3Sheet` | `ui/sheet.gd` | modal card over a shade, scrolls when tall, closes on a tap outside or `ui_cancel` |
| `Slip3Settings` | `ui/settings.gd` | sound and feel, the game's own rows (`add_section`), Remove Ads + Restore, privacy (usage data, ad privacy choices, policy link), support, credits from `assets/third_party/LICENSES.md` + Godot's licence, version; debug RESET SAVE |
| `Slip3StoreSheet` | `ui/store_sheet.gd` | every product with its App Store price, Restore, Privacy and Terms links; or `offer(id, headline, points)` for one product's pitch |
| `Slip3ShareCard` | `ui/share_card.gd` | draws any Control into a 1080x1350 PNG (`render`), then the share sheet (`share`); desktop debug opens the PNG |

Try them: `godot --path . res://tools/ui_demo.tscn --resolution 390x844 -- --fake-notch` (and `--resolution 820x1180 -- --fake-ipad`).
Call `Slip3Ui.fit_ui_scale(get_window())` once at start. Fill `PRIVACY_URL`, `SUPPORT_URL` (and `TERMS_URL` if not
Apple's standard terms) in `scripts/game_services.gd` before submitting.

## Loading screen (`boot/`)
The game's main scene is `res://addons/slip3/boot/boot.tscn` (set in project.godot), from Golf Gone Far 1.0.1 and
Sorry, Mayor. Its first frame is the launch colour (`BOOT_BG`, plus `BOOT_ART` when set), then Slip3Native's launch
cover goes, a bar and a tip fade in, and the real main scene (`BOOT_MAIN`) loads on a thread. Main can build a step
per frame and keep the screen up: `Slip3Boot.current.hold()`, `progress(0..1)`, `finish()` (example in `boot.gd`).
- The first launch of each app version says `BOOT_FIRST_LAUNCH` ("This only happens once"): A12/A13 iPhones
  (XS, XR, 11, SE 2) compile every shader on that launch, because Godot 4.7.2 bakes Metal shaders for Apple GPU
  family 7 only (~20-30 s on an iPhone 11, then ~2-3 s).
- `BootClock.mark("step")` times start-up: written to `user://boot.txt` at `finish()`; debug builds also write each
  mark as it happens to `user://boot_live.txt`, so a launch that never finishes still shows where it stopped.
- The export bakes shaders (`shader_baker/enabled`; `build.sh` exports with a GPU for it). Materials made in code are
  baked only if they are in the pack: run `godot --path . res://tools/startup/bake_materials.tscn --resolution 360x780`
  after adding one, and commit `assets/shader_bake/materials.tscn`.
- Phone timing: `./build.sh device-release <UDID>`, then `tools/startup/measure.sh <UDID> build/boot [runs]`.

## Translations (`locale/`, `locale.gd`)
- The kit's own words (Settings, the store sheet, the ad card, the loading line) are translated in
  `addons/slip3/locale/`: `messages.pot` (the English) and one `.po` per language: es, pt_BR, de, fr, ja, ko.
  The game's own words live in the game's `locale/` folder, same layout. Both are listed in project.godot
  (`internationalization/locale/translations`), which is also what tells iOS which languages the app has.
- There is no language picker in the game: it follows the phone, and players change one app's language in iOS
  Settings. `Slip3Locale.languages()` lists what the game ships.
- In code: a `Label` or `Button` whose whole text is a translated line translates itself. Text built from parts
  goes through `tr("Best %d") % best` or `Slip3Locale.t(...)`; plurals through `Slip3Locale.tn(one, many, n)`.
  Numbers through `Slip3UI.fmt_int` (1,234 in English, 1.234 in German).
- Adding, extracting and checking words: `python3 tools/i18n/i18n.py` (read `tools/i18n/README.md`, including how
  to check a language nobody on the team reads). A language the kit lacks gets a game-owned `locale/<lang>_kit.po`.
- Debug: `-- --lang=de` runs in German, `-- --lang=pseudo` stretches and accents every line to show what was missed
  and what will overflow.

## Debug flags (debug builds only)
Read with `Slip3.flag("--name")` / `Slip3.arg("--name")`. Pass after `--`: `godot --path . -- --perf`.
- `--debug-save[=...]`: a tool run; the save is never written. Games read the value to seed a save.
- `--analytics-log`: print every analytics event.
- `--lang=xx` / `--lang=pseudo`: run in that language, or pseudolocalized (see Translations).
- `--perf`: `Slip3Perf` writes fps, worst frame, draw calls and memory to `user://perf.txt` every 30 s.
  On a phone that is Documents: `tools/pull_device_file.sh perf.txt <UDID>` copies it off.

## Checks
`tools/test.sh` parses every script and runs `tests/kit_test.gd` (iCloud merge, review caps, offer slots, dates) and
`tests/ui_test.gd` (iPad scale, safe-area insets, the tap rule, the credits list), `tests/boot_test.gd` (the
first-launch rule, the timing file, a real run of the loading screen handing over to main), `tests/locale_test.gd`
(every kit language file loads, is complete, keeps its placeholders; number separators),
`python3 tools/i18n/i18n.py check` (nothing untranslated or broken in the game's languages),
then any `tools/tests/*.gd` the game adds. Every check prints `FAILS: N`; the script ends with ALL PASS.

## Not done yet
- Written on 2026-12-14 with no Mac and no Godot: nothing here has been compiled or run. The first `tools/test.sh`
  and `./build.sh device` will show any mistakes.
- Golf Gone Far and Sorry, Mayor still use their own copies. Moving a game onto the kit is a separate step per game:
  their own `Save`, `Analytics`, `Ads` autoloads and Sorry, Mayor's `Review` and `Haptics` classes share names with
  the kit, so a game switches over in one go, not file by file.
- GDScript warnings are not yet set to errors in project.godot.
