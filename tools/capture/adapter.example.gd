extends Node
## Example clip adapter for tools/capture/runner.gd. Copy it to tools/capture/adapter.gd and teach it your game:
## the runner uses adapter.gd when it exists and this file otherwise, so a new game can record a clip of its
## first screen before writing any of it. Never shipped: the iOS export leaves tools/ out, and the runner
## refuses release builds.
##
## What it does as it stands:
##   build()  puts GameServices.BOOT_MAIN in the capture viewport and waits for it to settle
##   begin()  calls tools/store/hooks.gd prepare(main, scene.id) when that file exists, so the store
##            screenshots and the clips set the game up the same way; then waits for hooks is_ready(main)
##   input()  "tap" {x, y} in the 720×1280 layout (a touch plus the mouse click the phone emulates),
##            "drag" {x, y, to: [x, y], ticks}, "key" {key: "space"}, "call" {method, args} on main
##   state()  main.capture_state() if main has it, else the hooks label: checked by the scene's "expect"
##
## Add your own inputs in input(): {"t": 120, "do": "swing", "power": 0.9} reaches here as ev.

const MODES := ["classic"]
const SCREENS := ["start"]
const HOOKS := "res://tools/store/hooks.gd"

var runner: Node
var vp: SubViewport
var main: Node
var hooks: Object
var scene: Dictionary = {}
var _tick := 0
var _release := {}   # tick -> Array of events to push then (taps let go a tick later)
var _drags: Array = []   # [{from, to, t0, n}]

## Skin ids a scene may name (outfits, worlds, themes). One is enough to start.
func skins() -> Array:
	return ["default"]

func build(r: Node, v: SubViewport) -> void:
	runner = r
	vp = v
	var packed := load(GameServices.BOOT_MAIN) as PackedScene
	if packed == null:
		runner.call("_fail", "can't load %s (GameServices.BOOT_MAIN)" % GameServices.BOOT_MAIN)
		return
	main = packed.instantiate()
	vp.add_child(main)
	if ResourceLoader.exists(HOOKS):
		hooks = (load(HOOKS) as Script).new()
	for i in 10:   # let _ready and the first frames run
		await runner.get_tree().process_frame

func begin(s: Dictionary, _skin: String) -> void:
	scene = s
	if hooks != null and hooks.has_method("prepare"):
		await hooks.callv("prepare", [main, str(scene.id)])
	var n := 0
	while hooks != null and hooks.has_method("is_ready") and not bool(hooks.call("is_ready", main)) and n < 1200:
		await runner.get_tree().process_frame
		n += 1

func input(ev: Dictionary) -> void:
	match str(ev.do):
		"tap":
			var at := _px(Vector2(float(ev.x), float(ev.y)))
			_touch(at, true)
			_later(_tick + 1, [at, false])
		"drag":
			var from := _px(Vector2(float(ev.x), float(ev.y)))
			var to := _px(Vector2(float(ev.to[0]), float(ev.to[1])))
			_touch(from, true)
			_drags.append({"from": from, "to": to, "t0": _tick, "n": maxi(1, int(ev.get("ticks", 12)))})
		"key":
			var k := InputEventKey.new()
			k.keycode = OS.find_keycode_from_string(str(ev.key))
			k.pressed = true
			vp.push_input(k)
			var up := k.duplicate() as InputEventKey
			up.pressed = false
			vp.push_input(up)
		"call":
			if main.has_method(str(ev.method)):
				main.callv(str(ev.method), ev.get("args", []))
			else:
				push_warning("capture: main has no method %s" % ev.method)
		"payoff":
			pass   # printed by the runner
		_:
			push_warning("capture: unknown input %s (add it to tools/capture/adapter.gd)" % ev.do)

func tick(t: int) -> void:
	_tick = t
	for e in _release.get(t, []):
		_touch(e[0], e[1])
	_release.erase(t)
	for d in _drags.duplicate():
		var k: float = float(t - d.t0) / d.n
		var at: Vector2 = d.from.lerp(d.to, clampf(k, 0.0, 1.0))
		var m := InputEventScreenDrag.new()
		m.position = at
		m.relative = (d.to - d.from) / d.n
		vp.push_input(m, true)
		var mm := InputEventMouseMotion.new()
		mm.position = at
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		vp.push_input(mm, true)
		if k >= 1.0:
			_touch(d.to, false)
			_drags.erase(d)

func set_hud(on: bool) -> void:
	if main.has_method("set_hud"):
		main.call("set_hud", on)

func state() -> Dictionary:
	if main.has_method("capture_state"):
		return main.call("capture_state")
	var out := {"tick": _tick}
	if hooks != null and hooks.has_method("label"):
		out["label"] = str(hooks.call("label", main))
	return out

## Scene coordinates are the 720×1280 layout; the viewport is the capture size (1080×1920 by default).
func _px(p: Vector2) -> Vector2:
	return p * Vector2(vp.size) / Vector2(720, 1280)

func _later(t: int, e: Array) -> void:
	if not _release.has(t):
		_release[t] = []
	_release[t].append(e)

## A touch, plus the left click the phone emulates from it, so Control buttons answer too.
func _touch(at: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.position = at
	t.pressed = down
	vp.push_input(t, true)
	var m := InputEventMouseButton.new()
	m.position = at
	m.global_position = at
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = down
	if down:
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
	vp.push_input(m, true)
