class_name SwimBot
extends RefCounted
## A simple autopilot for RunSim: heads for the next island, rests until full, and (when `dodge` is on) sidesteps
## each shark move after its tell. Used by the headless balance test and the title screen's attract mode.

var dodge := true
var skill := 1.0  ## 0..1: how often it reacts to a tell in time
var rng := RandomNumberGenerator.new()
var _react := 0.0
var _dodge_x := 0.0
var _dodge_t := 0.0
var _rest_t := 0.0


func _init(seed_value := 1, dodging := true, skill_level := 1.0) -> void:
	rng.seed = seed_value
	dodge = dodging
	skill = skill_level


func input(sim: RunSim, dt: float) -> Dictionary:
	var out := {"steer_x": sim.pos.x, "dash": false, "sprint": false, "leave": false}
	if sim.mode == RunSim.Mode.REST:
		_rest_t += dt
		out.leave = sim.stamina >= 0.99 and _rest_t > 2.5
		return out
	_rest_t = 0.0
	var isl := sim.next_island()
	var goal_x := float(isl.x) if not isl.is_empty() else 0.0
	# Steer around jellies just ahead.
	for it in sim.items:
		if it.kind == &"jelly" and float(it.y) > sim.pos.y and float(it.y) - sim.pos.y < 6.0 and absf(float(it.x) - sim.pos.x) < 1.6:
			goal_x = float(it.x) + (2.2 if sim.pos.x >= float(it.x) else -2.2)
		if it.kind in [&"coconut", &"tube", &"ink", &"surfboard", &"nut"] and float(it.y) > sim.pos.y and float(it.y) - sim.pos.y < 10.0 and absf(float(it.x) - sim.pos.x) < 4.0:
			goal_x = float(it.x)
	out.steer_x = goal_x
	_dodge_t = maxf(0.0, _dodge_t - dt)
	if dodge and not sim.shark.is_empty():
		var s := sim.shark
		var threat: StringName = s.state
		var p: Vector2 = s.pos
		if threat in [&"gw_lunge", &"bl_charge", &"tg_charge", &"hh_leg", &"hh_pause", &"gw_tell", &"bl_tell", &"tg_face", &"bl_lineup"]:
			if _dodge_t <= 0.0:
				_react = rng.randf()
				var away := 1.0 if sim.pos.x >= p.x else -1.0
				if threat == &"hh_pause" or threat == &"hh_leg":
					away = 1.0 if sim.pos.x >= Vector2(s.aim).x else -1.0
				if absf(sim.pos.x + away * 4.5) > Tune.LANE_HALF - 0.5:
					away = -away
				# Near an island, dodge toward it when the shark leaves that side open.
				if not isl.is_empty() and float(isl.y) - sim.pos.y < 14.0 and signf(goal_x - sim.pos.x) != away \
						and absf(sim.pos.x - p.x) > 2.5:
					away = signf(goal_x - sim.pos.x)
				_dodge_x = sim.pos.x + away * 4.5
				_dodge_t = 0.8
			if _react < skill:
				out.steer_x = _dodge_x
				var close := p.distance_to(sim.pos) < 4.0
				if close and threat in [&"gw_lunge", &"bl_charge", &"tg_charge", &"hh_leg"]:
					out.dash = true
		for it in sim.items:
			if it.kind == &"junk" and (it.flying or float(it.get("wobble", 0.0)) > 0.0):
				var jv := Vector2(it.vx, it.vy)
				var jp := Vector2(it.x, it.y)
				if absf(jp.x - sim.pos.x) < 3.0 and _react < skill:
					out.steer_x = sim.pos.x + (4.0 if sim.pos.x >= jp.x + jv.x * 0.2 else -4.0)
	if sim.meg_ride_window():
		out.dash = true
	return out
