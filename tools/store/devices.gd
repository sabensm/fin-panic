class_name StoreDevices
extends RefCounted
## App Store sizes and the maths every store tool shares (pure, so tools/tests/store_test.gd can pin it).
## Screens are captured at a device's exact pixel size with its safe-area insets, so they match a real phone.

## px: Apple's required pixel size. pt: the device in points. top/bottom: safe-area insets in points.
const DEVICES := {
	"iphone69": {"px": Vector2i(1320, 2868), "pt": Vector2(440, 956), "top": 62.0, "bottom": 34.0, "slot": "iphone-6.9"},
	"iphone63": {"px": Vector2i(1206, 2622), "pt": Vector2(402, 874), "top": 62.0, "bottom": 34.0, "slot": "iphone-6.3"},
	"ipad13": {"px": Vector2i(2064, 2752), "pt": Vector2(1032, 1376), "top": 24.0, "bottom": 20.0, "slot": "ipad-13"},
	# App preview videos: Apple's accepted preview sizes for those screens.
	"vid_iphone": {"px": Vector2i(886, 1920), "pt": Vector2(443, 960), "top": 62.0, "bottom": 34.0, "slot": "iphone"},
	"vid_ipad": {"px": Vector2i(1200, 1600), "pt": Vector2(1032, 1376), "top": 24.0, "bottom": 20.0, "slot": "ipad"},
}

## Listing art (App Store product page header, search result, universal): size and the safe box that every crop
## keeps (text and the hero go inside it).
const ART := {
	"header": {"px": Vector2i(3840, 1646), "safe": Rect2(1097, 493, 1646, 661)},
	"search": {"px": Vector2i(3840, 2560), "safe": Rect2(836, 765, 2168, 1030)},
	"universal": {"px": Vector2i(5244, 2950), "safe": Rect2(1921, 660, 1402, 962)},
}

const FPS := 30.0


static func device(id: String) -> Dictionary:
	return DEVICES.get(id, DEVICES["iphone69"])


## The size the game's viewport takes on a screen of `px` pixels: canvas_items + expand keeps the base viewport
## whole and grows the other axis (a tall phone gets taller, an iPad wider).
static func view_size(px: Vector2i, base: Vector2) -> Vector2:
	var k := minf(px.x / base.x, px.y / base.y)
	return Vector2(px) / k


## Safe-area insets (left, top, right, bottom) in viewport units, for Slip3SafeArea.pinned_insets.
static func insets(id: String, view: Vector2) -> Vector4:
	var d := device(id)
	var k := view.y / (d["pt"] as Vector2).y
	return Vector4(0.0, float(d["top"]) * k, 0.0, float(d["bottom"]) * k)


## Seconds into a Movie Maker recording for frame `frame` of a take that started at `first_movie_frame`.
static func movie_time(first_movie_frame: int, frame: int) -> float:
	return (first_movie_frame + frame) / FPS


## The largest rect of aspect `content` that fits in `box`, centred.
static func fit(content: Vector2, box: Rect2) -> Rect2:
	var k := minf(box.size.x / content.x, box.size.y / content.y)
	var s := content * k
	return Rect2(box.position + (box.size - s) * 0.5, s)


## Base viewport size from the project (720 x 1280 in the template).
static func base_view() -> Vector2:
	return Vector2(
		float(ProjectSettings.get_setting("display/window/size/viewport_width", 720)),
		float(ProjectSettings.get_setting("display/window/size/viewport_height", 1280)))


## A JSON file under res:// (or an absolute path) as a Dictionary, {} when missing or broken.
static func load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	return v if v is Dictionary else {}


## Settings come from the environment (DEV=ipad13 tools/store/run.sh ...), so one scene serves every job.
static func env(key: String, fallback := "") -> String:
	var v := OS.get_environment(key)
	return v if v != "" else fallback


## The store language (LOCALE=de, pt_BR, ja...), "" for English. Every tool runs the game in it and writes under
## out/<locale>/ (English stays in out/), so check_assets.py and contact.py work on one language's folder.
static func locale() -> String:
	var l := env("LOCALE")
	return "" if l == "en" else l


## Switches the game's language for a capture. Always sets it: left alone, Godot follows the Mac's own language,
## and an English run on a German Mac would come out German.
static func apply_locale() -> void:
	TranslationServer.set_locale(locale() if locale() != "" else "en")


## Where output goes: res://tools/store/out, or res://tools/store/out/<locale> for another language.
static func out_root() -> String:
	return "res://tools/store/out" + ("/" + locale() if locale() != "" else "")


## A text from shots.json or reel.json in the store language. A plain string is the same in every language;
## {"en": "ONE TAP", "de": "EIN TIPPER", "pt_BR": "UM TOQUE"} picks the language, then its base ("pt" for
## pt_BR), then English.
static func text(v: Variant) -> String:
	if not v is Dictionary:
		return str(v) if v != null else ""
	var d: Dictionary = v
	var l := locale()
	if l != "" and d.has(l):
		return str(d[l])
	if l != "" and d.has(l.get_slice("_", 0)):
		return str(d[l.get_slice("_", 0)])
	return str(d.get("en", ""))
