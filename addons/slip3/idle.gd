class_name Slip3Idle
extends Node
## Calm-screen frame rate, from Plonk (main.gd MENU_IDLE_FPS): on a screen the game marks calm (a menu, a results
## card), IDLE_FPS frames a second once nobody has touched it for CALM_AFTER seconds; any touch, key or mouse event
## brings the full rate back at once. Off until the game turns it on, so gameplay is never slowed by surprise:
##   Slip3Idle.calm(get_tree(), true)    # entering a menu
##   Slip3Idle.calm(get_tree(), false)   # starting play
## Slip3Idle.awake_fps(tree, n) sets the rate while awake (0 = the display's rate; Plonk's "Smooth motion" uses it).
## Engine.max_fps sleeps between frames on iOS (core/os/os.cpp add_frame_delay); the display link itself stays at
## the rate from display/window/ios/allow_high_refresh_rate. Started by the Save autoload; a no-op while calm is off.

const IDLE_FPS := 30
const CALM_AFTER := 3.0

var calm_on := false
var awake := 0
var _quiet := 0.0
var _idle := false


static func _find(tree: SceneTree) -> Slip3Idle:
	return tree.root.get_node_or_null("Slip3Idle") as Slip3Idle


## Adds the node once (the Save autoload calls this).
static func attach(tree: SceneTree) -> void:
	if _find(tree) != null:
		return
	var n := Slip3Idle.new()
	n.name = "Slip3Idle"
	tree.root.add_child.call_deferred(n)


## true on a calm screen (menus, results), false in play. Turning it off restores the awake rate at once.
static func calm(tree: SceneTree, on: bool) -> void:
	var n := _find(tree)
	if n == null:
		attach(tree)
		n = _find(tree)
	if n != null:
		n.set_calm(on)
	else:  # attach is deferred: apply on the next frame
		(func() -> void:
			var m := _find(tree)
			if m != null:
				m.set_calm(on)).call_deferred()


## Frame cap while awake: 0 = the display's rate.
static func awake_fps(tree: SceneTree, fps: int) -> void:
	var n := _find(tree)
	if n != null:
		n.awake = fps
		if not n._idle:
			Engine.max_fps = fps


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func set_calm(on: bool) -> void:
	calm_on = on
	_quiet = 0.0
	if not on:
		_wake()


## Advances the quiet timer (called every frame; tests call it directly).
func tick(delta: float) -> void:
	if not calm_on or _idle:
		return
	_quiet += delta
	if _quiet >= CALM_AFTER:
		_idle = true
		Engine.max_fps = IDLE_FPS
		if is_inside_tree():
			Slip3Perf.note(get_tree(), "idle on")


## Any input: full rate now, and the quiet timer starts again.
func poke() -> void:
	_quiet = 0.0
	_wake()


func is_idle() -> bool:
	return _idle


func _wake() -> void:
	if _idle:
		_idle = false
		if is_inside_tree():
			Slip3Perf.note(get_tree(), "idle off")
	Engine.max_fps = awake


func _process(delta: float) -> void:
	tick(delta)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouse \
			or event is InputEventKey or event is InputEventJoypadButton:
		poke()
