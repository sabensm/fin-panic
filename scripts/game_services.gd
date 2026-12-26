class_name GameServices
extends RefCounted
## This game's settings for the services kit (addons/slip3). The kit never changes this file: sync.sh leaves it
## alone, so a kit update keeps the game's ids, keys and numbers. Fill in what the game uses; anything left empty
## is simply off (no key = no analytics, no products = no store, no units = test ads only in debug).

# --- Save (addons/slip3/save.gd) -------------------------------------------------------------------------------
## Bump with a migrate() step whenever the shape of `progress` changes.
const SAVE_VERSION := 1
## Sync progress across the player's devices through iCloud key-value storage (needs the iCloud KVS entitlement,
## already in export_presets.cfg).
const CLOUD_SYNC := true


## Progress: everything that syncs between devices. Every key needs a default here.
static func save_defaults() -> Dictionary:
	return {
		"best": 0,  # metres
		"runs": 0,
		"islands_best": 0,
		"sharks_met": [],
		"wardrobe": [],  # cosmetic item ids owned beyond the free ones (scripts/cosmetics.gd)
		"outfit": {},  # slot -> item id worn; "" = nothing. His, plus "who" is swimming and the "beach"
		"outfit_her": {},  # the same for the second swimmer
		"shells": 0,  # to spend (scripts/shop.gd)
		"starter_until": 0,  # when the starter offer ends (unix; 0 = not opened yet; scripts/deals.gd)
		"starter_paid": 0,  # 1 = its shells have been given
		"goals": {},  # the three on the go and how far each kind has got (scripts/goals.gd)
	}


## How each progress key merges when two devices both changed it (default "newest"):
##   sum     counters and wallets: each device's own earnings and spends add up (coins, gems, xp, runs played)
##   max     records: the higher wins (best distance, highest level)
##   min     records where lower is better (fastest time)
##   union   lists that only grow (owned items, seen tips); order kept, nothing removed
##   newest  the last change wins (equipped look, chosen name)
const SAVE_SYNC := {
	"best": "max",
	"runs": "sum",
	"islands_best": "max",
	"sharks_met": "union",
	"wardrobe": "union",
	"outfit": "newest",
	"outfit_her": "newest",
	"shells": "sum",
	"goals": "newest",
	"starter_until": "max",
	"starter_paid": "max",
}


## One step of the progress shape, from version `from` to from + 1. Runs on load for older saves.
static func migrate(progress: Dictionary, from: int) -> Dictionary:
	match from:
		0:
			pass
	return progress


## Settings: this device only. Keys the kit reads: sfx, music, haptics, analytics.
static func settings_defaults() -> Dictionary:
	return {"sfx": true, "music": true, "haptics": true, "analytics": true,
		"song": "random", "song_last": "",  # scripts/songs.gd: the pick, and what played last (random avoids it)
		"feel_turn": 1.0, "feel_sens": 1.0, "feel_glide": 1.0}  # tuning sliders (debug builds)


# --- Analytics (addons/slip3/analytics.gd) ---------------------------------------------------------------------
## PostHog project key (phc_..., public, safe in client code) and host: project "Chomp Chase" (847829, IPs discarded). Empty key = no analytics.
const ANALYTICS_KEY := "phc_pgfmooY9PVvoR49RWKBsBVsLDTRK5D9AbX8zibgouvix"
const ANALYTICS_HOST := "https://us.i.posthog.com"


## Extra properties on every event (cheap: called per event).
static func analytics_props() -> Dictionary:
	return {"best": Save.get_value("best", 0)}


# --- Store (addons/slip3/store.gd) -----------------------------------------------------------------------------
## RevenueCat public SDK key (appl_...), project "Chomp Chase" (proj121937b8, app app1b2fc27465). Empty = no store (debug builds fake one so the UI can be built).
const REVENUECAT_KEY := "appl_TmINGLWOuxUrPAszqxdYkeIkyIL"
const PRODUCT_PREFIX := "com.slip3studios.chompchase."
## Our id -> {name, kind: "once" (non-consumable) | "pack" (consumable), price (debug fake store only),
## no_ads: true if owning it removes interstitials, amount: what a pack holds (for grant_pack)}. End a product's line
## with `# i18n` so its name is translated on the store sheet.
const PRODUCTS := {
	# no_ads comes first: the kit's Settings sells the first product marked no_ads. What each does: scripts/deals.gd.
	&"no_ads": {"name": "Remove Ads", "kind": "once", "price": "$2.99", "no_ads": true},  # i18n
	&"shell_doubler": {"name": "Shell Doubler", "kind": "once", "price": "$2.99"},  # i18n
	&"starter_pack": {"name": "New Swimmer Pack", "kind": "once", "price": "$1.99", "no_ads": true},  # i18n
	# A run earns 25-60 shells with its goals; the whole wardrobe and every beach cost about 9,200.
	&"shells_1": {"name": "Handful of Shells", "kind": "pack", "price": "$0.99", "amount": 250},  # i18n
	&"shells_2": {"name": "Bucket of Shells", "kind": "pack", "price": "$1.99", "amount": 550},  # i18n
	&"shells_3": {"name": "Beach Bag of Shells", "kind": "pack", "price": "$4.99", "amount": 1500},  # i18n
	&"shells_4": {"name": "Boatload of Shells", "kind": "pack", "price": "$9.99", "amount": 3300},  # i18n
	&"shells_5": {"name": "Treasure Chest of Shells", "kind": "pack", "price": "$19.99", "amount": 7500},  # i18n
}
## RevenueCat entitlement that also means "no interstitials" (a bundle that includes Remove Ads).
const NO_ADS_ENTITLEMENT := "no_ads"


## A consumable was bought (once per App Store transaction): give the player what it holds. The kit saves after.
static func grant_pack(id: StringName, amount: int) -> void:
	Save.add("shells", amount)
	Analytics.track(&"shells_bought", {"product": String(id), "amount": amount})


# --- Ads (addons/slip3/ads.gd) ---------------------------------------------------------------------------------
## Placement -> {kind: "rewarded" | "interstitial", unit: the release ad unit id ("" = test unit), daily: cap (0 none)}.
## Debug builds always load Google's test units. The AdMob app id goes in export_presets.cfg
## (plugins_plist/GADApplicationIdentifier) with plugins/Slip3Ads=true.
const AD_UNITS := {
	&"double_shells": {"kind": "rewarded", "unit": "ca-app-pub-8021562128267909/2629010522", "daily": 0},
	&"between_swims": {"kind": "interstitial", "unit": "ca-app-pub-8021562128267909/1232168374", "daily": 0},
}
## Interstitial pacing: none in the first FREE breaks, then at most every EVERY-th break, GAP seconds apart.
const INTER_FREE_BREAKS := 10  # Mike, 2026-12-22: none in a player's first 10 runs ever
const INTER_EVERY := 3
const INTER_GAP_SEC := 120
## true only for `./build.sh device-review` (the App Review screen recording): a release build that loads
## Google's test ads. `./build.sh archive` refuses while it is true.
const REVIEW_DEMO := false

# --- Review prompt (addons/slip3/review.gd) --------------------------------------------------------------------
## Ask for a rating at most this many times a year, this many days apart (Apple adds its own 3-a-year cap).
const REVIEW_MAX_A_YEAR := 3
const REVIEW_GAP_DAYS := 14
## Not on the first day of play.
const REVIEW_FROM_DAY := 1


# --- Screens (addons/slip3/ui/) --------------------------------------------------------------------------------
## Links in Settings and on the store sheet. Empty = the row is left out. Apple needs a privacy policy URL in App
## Store Connect anyway; the same page goes here.
const PRIVACY_URL := "https://slip3studios.com/chomp-chase/privacy/"
const SUPPORT_URL := "https://slip3studios.com/contact/"
## Apple's standard licence is fine for most games; only fill this in if the game has its own terms.
const TERMS_URL := ""
## Colour overrides for the screen kit, by name: ink, paper, accent, good, muted, shade, white
## (defaults in Slip3Ui.DEFAULT_STYLE). Example: {"accent": Color("3a6fd8")}.
const UI_STYLE := {}
## Font names tried in order (system fonts), or one "res://...ttf" path. Empty = Avenir Next on iOS.
## This is the small text; the big faces are in scripts/ui/faces.gd.
const UI_FONTS := ["res://assets/fonts/nunito_black.tres"]
## Panels and lists never grow wider than this (base units), so an iPad gets a centred column.
const UI_COLUMN_MAX := 680.0
## Slip3Ui.fit_ui_scale never shrinks the UI below this on an iPad.
const UI_SCALE_MIN := 0.6


# --- Loading screen (addons/slip3/boot/) -----------------------------------------------------------------------
## The real main scene, loaded on a thread behind the loading screen.
const BOOT_MAIN := "res://scenes/main.tscn"
## The loading screen's colour: keep it equal to export_presets.cfg storyboard/custom_bg_color and project.godot
## boot_splash/bg_color, so the launch screen, Godot's splash and this are one colour.
const BOOT_BG := Color("3fa0ee")
## Launch art (portrait PNG, import it VRAM-compressed so it shows without a decode), drawn cover-cropped. Use the
## same picture for the iOS launch storyboard (export_presets.cfg storyboard/custom_image@2x/@3x): ios/launch/, kept apart so the pack holds it once. Empty = colour.
const BOOT_ART := "res://assets/ui/brand/splash.png"
const BOOT_BAR := Color("ffcf40")
## Seconds the loading screen takes to fade out.
const BOOT_FADE := 0.3
## Shown on the first launch of each app version, when an A12/A13 iPhone compiles every shader (~20-30 s).
const BOOT_FIRST_LAUNCH := "Getting things ready.\nThis only happens once."  # i18n
## One is picked at random on every other launch. Empty = no line. Mark the line `# i18n` so they get translated.
const BOOT_TIPS := []

# --- Languages (addons/slip3/locale.gd) ------------------------------------------------------------------------
## The game's own words go in locale/ (the kit's are in addons/slip3/locale/). Text on a Label or Button is found and
## translated by itself; text kept in a const or a Dictionary needs `# i18n` at the end of its line, so
## `python3 tools/i18n/i18n.py extract` finds it (product names here, tips, headlines). Which languages ship is
## project.godot's translation list (`i18n.py add <lang>` adds one). Read tools/i18n/README.md before adding one.
