extends Node3D
## Fin Panic: flow and input. Title (resting on the beach) -> swim -> caught -> results -> swim again.
## The rules are in RunSim (scripts/sim), the drawing in OceanView, the overlay in Hud.
##
## Controls (brief): drag anywhere to steer (the swimmer follows the thumb's sideways movement), a quick flick up to
## dash, a swipe up to leave an island. "Hold" dash mode (Pause menu) sprints while the thumb is pushed up instead.
## Desktop: arrow keys steer, space dashes, up leaves an island. Debug: -- --autoplay lets the bot swim.

enum State { TITLE, PLAY, PAUSE, OVER }

const STEP := 1.0 / 60.0
const FLICK_PX := 70.0  ## upward travel within FLICK_WINDOW that counts as a flick (720-wide units)
const FLICK_WINDOW := 0.16
const SWIPE_PX := 60.0
const HOLD_PX := 80.0

var sim: RunSim
var view: OceanView
var hud: Hud
var state := State.TITLE
var bot: SwimBot
var autoplay := false

var _acc := 0.0
var _finger := -1
var _anchor := Vector2.ZERO
var _samples: Array[Vector2] = []  ## (time, y)
var _flicked := false
var _flick_min_y := 0.0
var _press_y := 0.0
var _want_dash := false
var _want_leave := false
var _sprint := false
var _key_steer := 0.0
var _over_t := -1.0
var _was_best := 0.0
var _log_hitches := Slip3.flag("--perf")
var _built := 0
var _recent: Array = []
var _caught_by: StringName = &""


func _ready() -> void:
	Slip3Ui.fit_ui_scale(get_window())
	Feel.register_all()
	autoplay = Slip3.flag("--autoplay")
	view = OceanView.new()
	add_child(view)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	hud.dash_mode = str(Save.setting("dash")) if Save.setting("dash") != null else "flick"
	hud.first_run = int(Save.get_value("runs", 0)) < 2
	hud.retry_pressed.connect(_on_retry)
	hud.pause_pressed.connect(func() -> void: _set_paused(true))
	hud.resume_pressed.connect(func() -> void: _set_paused(false))
	hud.quit_pressed.connect(func() -> void: _new_run(true))
	hud.dash_mode_changed.connect(func(m: String) -> void: Save.set_setting("dash", m))
	_new_run(true)


func _new_run(title: bool) -> void:
	_was_best = float(Save.get_value("best", 0))
	sim = RunSim.new(randi(), _was_best)
	# Debug: -- --shark=tiger makes every shark that type; -- --meg starts the Megalodon wave early.
	if Slip3.arg("--shark") != "":
		sim.force_type = StringName(Slip3.arg("--shark"))
		sim.next_type = sim.force_type
	sim.no_sharks = Slip3.flag("--noshark")
	if Slip3.flag("--meg"):
		sim.meg_next = 60.0
		sim.meg_chance = 1.0
	# Debug: -- --far=600 swims a shark-free autopilot that far before the run shows (to look at later water).
	if Slip3.arg("--far") != "":
		var far := float(Slip3.arg("--far"))
		var keep := sim.no_sharks
		sim.no_sharks = true
		var fb := SwimBot.new(3, true, 1.0)
		var guard := 0
		while sim.dist < far and guard < 60 * 600:
			sim.step(1.0 / 60.0, fb.input(sim, 1.0 / 60.0))
			sim.events.clear()
			guard += 1
		sim.no_sharks = keep
		title = false
	view.title_mode = title
	view.set_sim(sim)
	hud.reset(sim, view, title)
	state = State.TITLE if title else State.PLAY
	_over_t = -1.0
	_finger = -1
	_acc = 0.0
	bot = SwimBot.new(randi(), not Slip3.flag("--lazy"), 0.85) if autoplay else null
	if not title or autoplay:
		_want_leave = true


func _on_retry() -> void:
	hud.hide_over()
	Save.add("runs", 1)
	_new_run(false)


func _set_paused(on: bool) -> void:
	if on and state == State.PLAY:
		state = State.PAUSE
		hud.set_paused(true)
	elif not on and state == State.PAUSE:
		state = State.PLAY
		hud.set_paused(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if state == State.PLAY and sim.mode == RunSim.Mode.SWIM:
			_set_paused(true)


# --- Input -----------------------------------------------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if state == State.PAUSE or state == State.OVER:
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed and _finger == -1:
			_finger = t.index
			_anchor = t.position
			_press_y = t.position.y
			_flick_min_y = t.position.y
			_flicked = false
			_samples = [Vector2(_now(), t.position.y)]
		elif not t.pressed and t.index == _finger:
			_finger = -1
			_sprint = false
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		if d.index != _finger:
			return
		_steer_by(d.relative.x)
		var now := _now()
		_samples.append(Vector2(now, d.position.y))
		while _samples.size() > 2 and now - _samples[0].x > FLICK_WINDOW:
			_samples.remove_at(0)
		var up := _samples[0].y - d.position.y
		if sim.mode == RunSim.Mode.REST:
			if _press_y - d.position.y > SWIPE_PX:
				_want_leave = true
				_press_y = -9999.0
			return
		if hud.dash_mode == "flick":
			if d.position.y > _flick_min_y + 24.0:
				_flicked = false  # moved back down: a new flick can fire
			_flick_min_y = minf(_flick_min_y, d.position.y) if not _flicked else _flick_min_y
			if not _flicked and up > FLICK_PX:
				_want_dash = true
				_flicked = true
				_flick_min_y = d.position.y
		else:
			_anchor.y = maxf(_anchor.y, d.position.y)
			_sprint = _anchor.y - d.position.y > HOLD_PX
	elif e is InputEventKey and e.pressed and not e.echo:
		var k := (e as InputEventKey).keycode
		if k == KEY_SPACE:
			_want_dash = true
		elif k == KEY_UP or k == KEY_W:
			_want_leave = true
		elif k == KEY_ESCAPE or k == KEY_P:
			_set_paused(true)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## The swimmer follows the thumb's sideways movement, about one-to-one with the water under it.
func _steer_by(px: float) -> void:
	var a := view.screen_of(Vector2(sim.pos.x - 1.0, sim.pos.y))
	var b := view.screen_of(Vector2(sim.pos.x + 1.0, sim.pos.y))
	var px_per_m := maxf(10.0, (b.x - a.x) * 0.5)
	sim.target_x = clampf(sim.target_x + px / px_per_m * Tune.STEER_GAIN, -Tune.LANE_HALF, Tune.LANE_HALF)


# --- Frame -----------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if _log_hitches:
		_note_hitch(dt)
	if state == State.PAUSE:
		return
	_key_steer = Input.get_axis(&"ui_left", &"ui_right")
	if _key_steer != 0.0:
		sim.target_x = clampf(sim.target_x + _key_steer * 14.0 * dt, -Tune.LANE_HALF, Tune.LANE_HALF)
	if state == State.TITLE and _want_leave:
		state = State.PLAY
		view.title_mode = false
		hud.show_title = false
		hud.reset(sim, view, false)
		Save.add("runs", 1)
	_acc = minf(_acc + dt, STEP * 6.0)
	while _acc >= STEP:
		_acc -= STEP
		var input := {"steer_x": sim.target_x, "dash": _want_dash, "sprint": _sprint, "leave": _want_leave and state == State.PLAY}
		if bot and state == State.PLAY:
			input = bot.input(sim, STEP)
			sim.target_x = float(input.steer_x)
		_want_dash = false
		if state == State.PLAY:
			_want_leave = false
		sim.step(STEP, input)
		for ev in sim.events:
			_on_event(ev)
		sim.events.clear()
	if state == State.PLAY and sim.mode == RunSim.Mode.CAUGHT:
		_over_t = maxf(_over_t, 0.0) + dt
		if _over_t > 1.6:
			_finish_run()
	if state == State.OVER and autoplay and _over_t > 0.0:
		_over_t += dt
		if _over_t > 4.0:
			_on_retry()


## Debug (--perf): every frame over 30 ms goes in the frame log with what had just happened, and whether the graphics
## driver was building pipelines (docs.godotengine.org 4.7, Performance monitors, read 2026-12-21).
func _note_hitch(dt: float) -> void:
	var built := 0
	for m in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE,
			Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		built += int(Performance.get_monitor(m))
	if dt > 0.030:
		Slip3Perf.note(get_tree(), "hitch %.0f ms, script %.0f ms, pipelines +%d, state %d, %.0f m, after %s" % [dt * 1000.0,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, built - _built, state, sim.dist, _recent])
	_built = built


func _on_event(e: Dictionary) -> void:
	if _log_hitches:
		_recent = (_recent + [String(e.kind)]).slice(-3)
	view.on_event(e)
	hud.on_event(e)
	Feel.on_event(e)
	match e.kind:
		&"caught":
			_caught_by = e.type
		&"shark_appear":
			Save.add_item("sharks_met", String(e.type))


func _finish_run() -> void:
	state = State.OVER
	var new_best := sim.dist > _was_best and sim.dist > 0.0
	if new_best:
		Save.set_value("best", int(sim.dist))
	if sim.islands_reached > int(Save.get_value("islands_best", 0)):
		Save.set_value("islands_best", sim.islands_reached)
	Save.flush()
	hud.first_run = int(Save.get_value("runs", 0)) < 2
	hud.show_over(_caught_by, new_best and _was_best > 0.0, maxf(_was_best, sim.dist))
	_over_t = 0.01 if autoplay else -1.0
