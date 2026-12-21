class_name Slip3
extends RefCounted
## Shared helpers for the services kit (addons/slip3). The kit's version is in VERSION; sync.sh copies the kit into
## a game. Nothing here is game specific: each game's numbers, ids and keys live in res://scripts/game_services.gd.

const VERSION_PATH := "res://addons/slip3/VERSION"

static var _singletons := {}


## The kit version this game carries ("1.0.0").
static func version() -> String:
	return FileAccess.get_file_as_string(VERSION_PATH).strip_edges() if FileAccess.file_exists(VERSION_PATH) else "?"


## An iOS plugin singleton, or null (desktop, tools, a plugin left off in export_presets.cfg).
static func plugin(name: String) -> Object:
	if not _singletons.has(name):
		_singletons[name] = Engine.get_singleton(name) if Engine.has_singleton(name) else null
	return _singletons[name]


## Slip3Native: haptics, share, Game Center, iCloud, review, icons (ios/plugins/slip3_native).
static func native() -> Object:
	return plugin("Slip3Native")


## A run that must never send, write or ask anything: a tool (res://tools/..., a movie capture) or a throwaway save.
static func tool_run() -> bool:
	for a: String in OS.get_cmdline_args():
		var p := a.trim_prefix("res://")
		if p.begins_with("tools/") or p.begins_with("addons/slip3/tests/") or a.begins_with("--write-movie"):
			return true
	return flag("--debug-save")


## Debug arguments after `--` on the command line (`godot --path . -- --autoplay --debug-save=fresh`, or the
## launch arguments of a device build): flag("--autoplay") is true for "--autoplay" or "--autoplay=<anything>".
## Release builds ignore them, so a debug switch can never reach a player.
static func flag(name: String) -> bool:
	if not OS.is_debug_build():
		return false
	for a: String in OS.get_cmdline_user_args():
		if a == name or a.begins_with(name + "="):
			return true
	return false


## The value of "--name=value" ("" for a bare "--name"), or `fallback` when it is absent (and in release builds).
static func arg(name: String, fallback := "") -> String:
	if not OS.is_debug_build():
		return fallback
	for a: String in OS.get_cmdline_user_args():
		if a == name:
			return ""
		if a.begins_with(name + "="):
			return a.substr(name.length() + 1)
	return fallback


## Unix seconds / milliseconds from the system clock.
static func now() -> int:
	return int(Time.get_unix_time_from_system())


static func now_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


## Local calendar date "YYYY-MM-DD" (daily caps, streaks).
static func today() -> String:
	return Time.get_date_string_from_system(false)


## Whole days from date a to date b ("YYYY-MM-DD"), b later = positive.
static func days_between(a: String, b: String) -> int:
	if a.is_empty() or b.is_empty():
		return 0
	var ta: int = Time.get_unix_time_from_datetime_string(a + "T12:00:00")
	var tb: int = Time.get_unix_time_from_datetime_string(b + "T12:00:00")
	return roundi((tb - ta) / 86400.0)


## Random UUID v4 (install ids, device ids, event ids).
static func uuid4() -> String:
	var b := Crypto.new().generate_random_bytes(16)
	b[6] = (b[6] & 0x0F) | 0x40
	b[8] = (b[8] & 0x3F) | 0x80
	return _fmt_uuid(b)


## Time-ordered UUID v7 (analytics sessions: PostHog wants v7 there).
static func uuid7() -> String:
	var b := Crypto.new().generate_random_bytes(16)
	var ms := now_ms()
	for i in 6:
		b[i] = (ms >> (8 * (5 - i))) & 0xFF
	b[6] = (b[6] & 0x0F) | 0x70
	b[8] = (b[8] & 0x3F) | 0x80
	return _fmt_uuid(b)


static func _fmt_uuid(b: PackedByteArray) -> String:
	var h := b.hex_encode()
	return "%s-%s-%s-%s-%s" % [h.substr(0, 8), h.substr(8, 4), h.substr(12, 4), h.substr(16, 4), h.substr(20, 12)]
