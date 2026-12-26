extends Node3D
## Fin Panic: flow and input. Title (sunbathing on the beach) -> the opening (up and into the sea) -> swim -> caught -> results -> swim again.
## The rules are in RunSim (scripts/sim), the drawing in OceanView, the overlay in Hud.
##
## Controls: one thumb, held down to swim the way it points (Thumb). Touch the water to leave an island. A perfect dodge
## plays in slow motion for a moment.
## Desktop: arrow keys swim that way, space swims hard, up leaves an island. Debug: -- --autoplay lets the bot swim.

enum State { TITLE, OPENING, PLAY, PAUSE, OVER, SHOP }

const STEP := 1.0 / 60.0
const LAND_WAIT := 0.35  ## s on an island before a touch can push off again (a panicky tap mustn't)
const CAUGHT_WAIT := Finale.BURP + 0.1  ## s from the bite to the results: they come up on the burp
const SKIP_FROM := 0.35  ## s after the bite before a fresh touch skips that wait
const HURRY_FROM := 0.25  ## s into the opening before another touch hurries it (a double tap mustn't)
const SLOW := 0.25  ## speed of the game at a perfect dodge
const SLOW_HOLD := 0.16  ## s (real time) it stays there
const SLOW_EASE := 0.22  ## s to come back up to speed

var sim: RunSim
var view: OceanView
var hud: Hud
var state := State.TITLE
var bot: SwimBot
var autoplay := false

var _acc := 0.0
var _finger := -1
var _thumb := Thumb.new()
var _rest_t := 0.0
var _slow_t := 99.0  ## s since the last perfect dodge
var _pace := 1.0  ## game speed this frame (Engine.time_scale, so the view and HUD slow down too)
var _want_leave := false
var _paused_from := State.PLAY
var _key_steer := 0.0
var _over_t := -1.0
var _was_best := 0.0
var _calm := false  ## a screen where 30 fps will do once nobody touches it (saves battery)
var _log_hitches := Slip3.flag("--perf")
var _built := 0
var _recent: Array = []
var _caught_by: StringName = &""
var goals: Goals
var shop: Wardrobe
var tunes: Tunes
var feel: Feel
var _banked := 0  ## shells of this run already in the wallet
var _swim_t0 := 0.0  ## the sim's clock when this swim began (it also runs on the title)
var _bonus := 0  ## shells this run's goals paid (already in the wallet)
var _earned := 0  ## what the results say this run made
var _new_best := false
var _leaving := false  ## between the results and the next swim: an ad or the starter offer may be up
var _asked := false  ## the tracking question has had its turn this launch
var _counts := true  ## false in debug runs that start far out: they earn nothing


func _ready() -> void:
	Faces.install()
	Slip3Ui.fit_ui_scale(get_window())
	feel = Feel.new()
	add_child(feel)
	autoplay = Slip3.flag("--autoplay")
	tunes = Tunes.new()
	add_child(tunes)
	view = OceanView.new()
	add_child(view)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	_apply_settings()
	hud.first_run = int(Save.get_value("runs", 0)) < 2
	hud.retry_pressed.connect(_on_retry)
	hud.pause_pressed.connect(func() -> void: _set_paused(true))
	hud.resume_pressed.connect(func() -> void: _set_paused(false))
	hud.quit_pressed.connect(func() -> void:
		_record_run()
		_new_run(true))
	hud.feel_changed.connect(_apply_settings)
	hud.song_changed.connect(func() -> void: tunes.choose())
	hud.shop_pressed.connect(_open_shop)
	hud.double_pressed.connect(_double_shells)
	shop = Wardrobe.new()
	layer.add_child(shop)
	shop.closed.connect(_close_shop)
	shop.shells_pressed.connect(func() -> void: _open_shells())
	shop.try_on.connect(func(outfit: Dictionary, slot: StringName) -> void:
		view.wear(outfit)
		view.show_slot(slot, outfit))
	goals = Goals.new(Save.get_value("goals", {}), float(Save.get_value("best", 0)))
	Store.changed.connect(_on_store)
	_new_run(true)
	_start_services()


# --- Shop and ads ------------------------------------------------------------------------------------------------

## Once the title is up: the App Store's prices, then Apple's tracking question and the ads. The question comes at the same early
## point every launch until it's answered (RELEASE.md, "Tracking question"); if they've already dived in, after that run instead.
func _start_services() -> void:
	while Slip3Boot.current != null:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	Store.start()
	Deals.settle()
	if state in [State.TITLE, State.SHOP]:
		await _ask_tracking()


func _ask_tracking() -> void:
	if _asked or autoplay:
		return
	_asked = true
	await Ads.ask_tracking_early()


func _on_store() -> void:
	Deals.settle()
	hud.refresh_shop()


## The shell shop, or only the starter pack. Returns once it's closed.
func _open_shells(starter := false) -> void:
	var s := ShellShop.new()
	hud.get_parent().add_child(s)
	if starter:
		s.pitch()
	s.open()
	await s.closed


## An ad they asked for pays the run's shells a second time.
func _double_shells() -> void:
	if _leaving or state != State.OVER:
		return
	_leaving = true
	var paid: bool = await Ads.show_rewarded(&"double_shells")
	_leaving = false
	if paid:
		Save.add("shells", _earned)
		Save.flush()
		hud.doubled()
		Feel.play(&"bank")


## Between the results and the next swim: the starter offer when it's due, else an ad when one is due (never in the first 10
## runs, never right after a new best; pacing in GameServices). A natural break, as AdMob asks of interstitials
## (support.google.com/admob/answer/6066980, read 2026-12-26).
func _between_swims() -> void:
	await _ask_tracking()
	var slot := Deals.starter_slot()
	if slot != ReviewRules.SLOT_NONE:
		Deals.note_shown(slot)
		await _open_shells(true)
	await Ads.break_moment(slot == ReviewRules.SLOT_NONE and not _new_best)


## The tuning sliders, from the saved settings.
func _apply_settings() -> void:
	_thumb.sens = float(Save.setting("feel_sens"))
	if sim:
		sim.feel_turn = float(Save.setting("feel_turn"))
		sim.feel_glide = float(Save.setting("feel_glide"))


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
		sim.shells = 0
		title = false
	_banked = 0
	_bonus = 0
	_swim_t0 = 0.0
	_counts = Slip3.arg("--far") == ""
	goals.start_run()
	_apply_settings()
	feel.reset()
	view.title_mode = title
	view.set_sim(sim)
	hud.modulate.a = 1.0
	hud.reset(sim, view, title)
	hud.show_goals(goals.active)
	state = State.TITLE if title else State.PLAY
	tunes.set_paused(false)
	if title:
		tunes.home()
	else:
		tunes.again()
	_over_t = -1.0
	_finger = -1
	_thumb.lift()
	_rest_t = 0.0
	_set_pace(1.0)
	_slow_t = 99.0
	_acc = 0.0
	bot = SwimBot.new(randi(), not Slip3.flag("--lazy"), 0.85) if autoplay else null
	_want_leave = autoplay  # otherwise the swim starts when the thumb goes down


func _on_retry() -> void:
	if _leaving:
		return
	if state == State.OVER and not autoplay:
		_leaving = true
		await _between_swims()
		_leaving = false
	hud.hide_over()
	Save.add("runs", 1)
	_new_run(false)


func _open_shop() -> void:
	if _leaving:
		return
	if state == State.OVER:
		hud.hide_over()
		_new_run(true)
	if state != State.TITLE:
		return
	state = State.SHOP
	_finger = -1
	_thumb.lift()
	hud.visible = false
	view.shop_mode = true
	shop.open()


func _close_shop() -> void:
	view.shop_mode = false
	view.wear(Cosmetics.outfit())
	view.show_slot(&"", {})
	hud.visible = true
	hud.refresh_shop()
	state = State.TITLE


func _set_paused(on: bool) -> void:
	if on and state in [State.PLAY, State.TITLE]:
		_paused_from = state
		state = State.PAUSE
		_set_pace(1.0)
		_finger = -1
		_thumb.lift()
		hud.set_paused(true, _paused_from == State.TITLE)
		tunes.set_paused(true)
		feel.set_paused(true)
	elif not on and state == State.PAUSE:
		state = _paused_from
		hud.set_paused(false)
		tunes.set_paused(false)
		feel.set_paused(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if state == State.PLAY and sim.mode == RunSim.Mode.SWIM:
			_set_paused(true)
		if sim and state in [State.PLAY, State.PAUSE]:
			_bank()  # iOS may end the app while it's away


# --- Input -----------------------------------------------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if state in [State.PAUSE, State.OVER, State.SHOP]:
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed and _finger == -1:
			_finger = t.index
			_thumb.press(t.position)
			if sim.mode == RunSim.Mode.CAUGHT and _over_t > SKIP_FROM:
				_over_t = CAUGHT_WAIT
				view.skip_finale()
				tunes.skip_gulp()
			if state == State.OPENING and view.opening_t > HURRY_FROM:
				view.hurry = true
			if sim.mode == RunSim.Mode.REST and _rest_t > LAND_WAIT:
				_want_leave = true
		elif not t.pressed and t.index == _finger:
			_finger = -1
			_thumb.lift()
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		if d.index != _finger:
			return
		_thumb.move(d.position)
	elif e is InputEventKey and e.pressed and not e.echo:
		var k := (e as InputEventKey).keycode
		if k in [KEY_SPACE, KEY_UP, KEY_W] and sim.mode == RunSim.Mode.REST:
			_want_leave = true
		elif k == KEY_ESCAPE or k == KEY_P:
			_set_paused(true)


## What the player is asking for this frame.
func _swim_input() -> Dictionary:
	var out := {"swim": true, "effort": _thumb.effort(), "leave": _want_leave and state == State.PLAY}
	var hard := Input.is_key_pressed(KEY_SPACE)
	if hard:
		out.effort = 1.0
	var keys := Vector2(_key_steer, Input.get_axis(&"ui_down", &"ui_up"))
	out.swim = _thumb.down or hard or keys != Vector2.ZERO
	out.aim = _thumb.aim() if _thumb.down else atan2(keys.x, keys.y)
	return out


func _set_pace(k: float) -> void:
	_pace = k
	Engine.time_scale = k


# --- Frame -----------------------------------------------------------------------------------------------------

func _process(scaled_dt: float) -> void:
	var dt := scaled_dt / _pace  # real time: only the steps below slow down
	if _log_hitches:
		_note_hitch(dt)
	tunes.step(dt)
	_set_calm(_is_still())
	if state == State.PAUSE:
		return
	_key_steer = Input.get_axis(&"ui_left", &"ui_right")
	_rest_t = _rest_t + dt if sim.mode == RunSim.Mode.REST else 0.0
	hud.show_thumb(_thumb, state == State.PLAY and sim.mode == RunSim.Mode.SWIM)
	if state == State.TITLE and _want_leave:
		state = State.OPENING
		view.title_mode = false
		view.play_opening()
		tunes.opening()
	if state == State.OPENING:
		hud.modulate.a = move_toward(hud.modulate.a, 0.0, dt / 0.2)
		if view.opening_done():
			state = State.PLAY
			_want_leave = true
			hud.reset(sim, view, false)
			_swim_t0 = sim.t
			Save.add("runs", 1)
	elif state == State.PLAY and sim.mode == RunSim.Mode.CAUGHT:  # nothing over the ending
		hud.modulate.a = move_toward(hud.modulate.a, 0.0, dt / 0.12)
	elif hud.modulate.a < 1.0:
		hud.modulate.a = move_toward(hud.modulate.a, 1.0, dt / 0.25)
	# A frame that's within a hair of 1/60 s is one step, not sometimes none and sometimes two (that shows as judder).
	_acc = minf(_acc + (STEP if absf(dt - STEP) < 0.003 else dt), STEP * 6.0)
	_slow_t += dt
	_set_pace(lerpf(SLOW, 1.0, smoothstep(SLOW_HOLD, SLOW_HOLD + SLOW_EASE, _slow_t)) if state == State.PLAY else 1.0)
	while _acc >= STEP * 0.999:
		_acc = maxf(0.0, _acc - STEP)
		var input := _swim_input()
		if bot and state == State.PLAY:
			input = bot.input(sim, STEP * _pace)
			input.leave = input.leave or _want_leave
		if state == State.PLAY:
			_want_leave = false
		sim.step(STEP * _pace, input)
		for ev in sim.events:
			_on_event(ev)
		sim.events.clear()
		if state == State.PLAY and _counts:
			_pay(goals.on_run(sim))
	feel.step(dt, sim, state == State.PLAY)
	if state == State.PLAY and sim.mode == RunSim.Mode.CAUGHT:
		_over_t = maxf(_over_t, 0.0) + dt
		if _over_t >= CAUGHT_WAIT:
			_finish_run()
	if state == State.OVER:
		view.frame_finale(hud.over_band())
	if state == State.OVER and autoplay and _over_t > 0.0:
		_over_t += dt
		if _over_t > 4.0:
			_on_retry()


## Nothing here needs 60 fps: the title, the wardrobe, the pause card, the results, a rest on an island. Never a swim or
## the opening, and never a bot's run (recordings).
func _is_still() -> bool:
	if autoplay:
		return false
	return state in [State.TITLE, State.SHOP, State.PAUSE, State.OVER] or (state == State.PLAY and sim.mode == RunSim.Mode.REST)


## The kit drops a calm screen to 30 fps after 3 s without a touch; a touch brings 60 back at once (addons/slip3/idle.gd).
func _set_calm(on: bool) -> void:
	if on != _calm:
		_calm = on
		Slip3Idle.calm(get_tree(), on)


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
	tunes.on_event(e)
	if _counts:
		_pay(goals.on_event(e))
	match e.kind:
		&"perfect":
			_slow_t = 0.0
		&"caught":
			_caught_by = e.type
		&"island":
			hud.show_goals(goals.active)
		&"shark_appear":
			Save.add_item("sharks_met", String(e.type))


## Finished goals pay at once.
func _pay(done: Array[Dictionary]) -> void:
	for g in done:
		var pay := int(g.pay) * Deals.mult()
		_bonus += pay
		Save.add("shells", pay)
		hud.goal_done(g)
		if not autoplay:
			Analytics.track(&"goal_done", {"goal": String(g.id), "need": int(g.need), "pay": pay})


## Puts what this run has earned so far in the wallet and saves, so nothing is lost if the app goes away.
func _bank() -> void:
	if _counts and sim.shells > _banked:
		Save.add("shells", (sim.shells - _banked) * Deals.mult())
		_banked = sim.shells
	Save.set_value("goals", goals.to_dict())
	Save.flush()


## The run is over, by a shark or by going back to the beach: records, shells, and new goals for the finished ones.
## Returns how the goals stood.
func _record_run() -> Array[Dictionary]:
	if sim.dist > float(Save.get_value("best", 0)):
		Save.set_value("best", int(sim.dist))
	if sim.islands_reached > int(Save.get_value("islands_best", 0)):
		Save.set_value("islands_best", sim.islands_reached)
	var stood := goals.end_run(float(Save.get_value("best", 0)))
	_bank()
	_track_run()
	return stood


## Analytics: one event per swim, never a bot's or a debug run that started far out. Seconds include resting on islands.
## The privacy policy (slip3studios.com/chomp-chase/privacy/) lists every kind of event: a new kind needs a line there.
func _track_run() -> void:
	if autoplay or not _counts:
		return
	var caught := sim.mode == RunSim.Mode.CAUGHT
	Analytics.track(&"run_end", {"run": int(Save.get_value("runs", 0)), "distance": int(sim.dist),
		"seconds": roundi(sim.t - _swim_t0), "how": "caught" if caught else "quit",
		"shark": String(_caught_by) if caught else "", "shells": sim.shells * Deals.mult(), "goal_shells": _bonus,
		"new_best": sim.dist > _was_best and sim.dist > 0.0, "islands": sim.islands_reached, "perfects": sim.perfects})


func _finish_run() -> void:
	state = State.OVER
	hud.modulate.a = 1.0
	var new_best := sim.dist > _was_best and sim.dist > 0.0
	var stood := _record_run()
	hud.first_run = int(Save.get_value("runs", 0)) < 2
	_new_best = new_best and _was_best > 0.0
	_earned = sim.shells * Deals.mult() + _bonus if _counts else 0
	Deals.note_run(int(Save.get_value("runs", 0)), _new_best)
	hud.show_over(_caught_by, _new_best, maxf(_was_best, sim.dist), _earned, stood)
	hud.offer_double(_earned >= Deals.DOUBLE_FROM and Ads.can_reward(&"double_shells") and (Ads.has_sdk() or OS.is_debug_build()))
	if _earned > 0:
		Feel.play(&"bank")
	_over_t = 0.01 if autoplay else -1.0
