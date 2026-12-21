class_name Haptics
extends RefCounted
## Every vibration goes through here, behind the "haptics" setting. Never call Input.vibrate_handheld on iOS:
## Godot plays a Core Haptics *continuous* event per call, and on an iPhone 11 those got stuck buzzing until the
## app was force-quit (Sorry, Mayor, 2026-12-05). On iOS this is a one-shot tap from Slip3Native.haptic, which has
## no duration and can't stick.
##
##   Haptics.tap("light")            light / medium / heavy / soft / rigid, intensity 0..1
##   Haptics.notify("success")       success / warning / error
##   Haptics.select()                a picker tick
##   Haptics.buzz(80)                a length in ms: under 25 light, under 60 medium, longer a fading heavy rumble
## Bursts are thinned to one tap per GAP_MS and at most MAX_PER_SEC a second.

const GAP_MS := 25
const MAX_PER_SEC := 18
const RUMBLE_MS := 40

static var _next_ok := 0
static var _window_start := 0
static var _in_window := 0


static func tap(kind := "light", intensity := 1.0) -> void:
	if _allowed(0):
		_play(kind, intensity, 20)


static func notify(kind := "success") -> void:
	if _allowed(0):
		_play(kind, 1.0, 40)


static func select() -> void:
	if _allowed(0):
		_play("selection", 1.0, 10)


static func buzz(ms: int, intensity := 1.0) -> void:
	var taps := 3 if ms >= 90 else (2 if ms >= 60 else 1)
	if not _allowed(RUMBLE_MS * (taps - 1)):
		return
	var kind := "heavy" if ms >= 60 else ("medium" if ms >= 25 else "light")
	_play(kind, intensity, ms)
	var tree := Engine.get_main_loop() as SceneTree
	for i in range(1, taps):
		if tree == null:
			break
		tree.create_timer(RUMBLE_MS * i / 1000.0, true, false, true).timeout.connect(
			func() -> void: _play("heavy", intensity * (1.0 - 0.2 * i), RUMBLE_MS))


## Wake the taptic engine before a moment that needs an instant tap (a swing, a countdown).
static func prepare() -> void:
	var n := Slip3.native()
	if n != null and Save.setting("haptics"):
		n.call("prepare_haptics")


## The setting was turned off: stop anything Godot's own engine is still playing.
static func stop() -> void:
	if Engine.has_singleton("AppleEmbedded"):
		Engine.get_singleton("AppleEmbedded").call("stop_haptic_engine")


static func _allowed(extra_ms: int) -> bool:
	if not Save.setting("haptics"):
		return false
	var now := Time.get_ticks_msec()
	if now - _window_start >= 1000:
		_window_start = now
		_in_window = 0
	if now < _next_ok or _in_window >= MAX_PER_SEC:
		return false
	_in_window += 1
	_next_ok = now + GAP_MS + extra_ms
	return true


static func _play(kind: String, intensity: float, ms: int) -> void:
	if not Save.setting("haptics"):
		return
	var n := Slip3.native()
	if n != null:
		n.call("haptic", kind, clampf(intensity, 0.0, 1.0))
	elif OS.get_name() != "iOS":
		Input.vibrate_handheld(clampi(ms, 1, 150), clampf(intensity, 0.0, 1.0))
