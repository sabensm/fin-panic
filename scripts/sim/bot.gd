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
	goal_x = _water_goal(sim, goal_x)
	out.steer_x = goal_x
	if sim.net_t > 0.0 and sim.stamina > 0.2:
		out.dash = true
	# Boats: slip behind one coming at you (steer toward where it came from), or dash if it's almost on you.
	for it in sim.items:
		if it.kind == &"boat" and it.state in [&"tell", &"go"]:
			var dy := float(it.y) - sim.pos.y
			if dy < -1.5 or dy > 15.0:
				continue
			var dir := float(it.dir)
			var ahead_of_me := (sim.pos.x - float(it.x)) * dir  # > 0: it hasn't reached my line yet
			if ahead_of_me > -Tune.BOAT_LEN and _react < skill + 0.2:
				out.steer_x = clampf(float(it.x) - dir * 3.0, -Tune.LANE_HALF, Tune.LANE_HALF) if it.state == &"go" \
					else clampf(sim.pos.x - dir * 6.0, -Tune.LANE_HALF, Tune.LANE_HALF)
				if dy < 3.0 and ahead_of_me < 6.0 and ahead_of_me > 0.0 and sim.stamina > 0.15:
					out.dash = true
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


## Lines up with a buoy-line gap (skipping the one with a net when it notices), keeps to the middle of a channel,
## and steers round whirlpools.
func _water_goal(sim: RunSim, goal_x: float) -> float:
	var best_rope := {}
	for it in sim.items:
		if it.kind == &"rope" and float(it.y) > sim.pos.y - 0.3 and float(it.y) - sim.pos.y < 16.0:
			if best_rope.is_empty() or float(it.y) < float(best_rope.y):
				best_rope = it
	if not best_rope.is_empty():
		var best_gap := 0.0
		var best_d := 999.0
		for g: Array in best_rope.gaps:
			var gx := float(g[0])
			var d := absf(gx - sim.pos.x)
			# A net behind this gap? A careful swimmer sees it.
			for n in sim.items:
				if n.kind == &"net" and not n.torn and absf(float(n.x) - gx) < 1.0 and absf(float(n.y) - float(best_rope.y)) < 4.0 \
						and rng.randf() < skill:
					d += 30.0
			if d < best_d:
				best_d = d
				best_gap = gx
		return best_gap
	for it in sim.items:
		if it.kind == &"wall" and sim.pos.y > float(it.y) - 1.0 and sim.pos.y < float(it.y) + float(it.len):
			# In a channel: aim away from a net ahead in it.
			var cx := float(it.x) + (Tune.CHANNEL_HALF if sim.pos.x > float(it.x) else -Tune.CHANNEL_HALF)
			for n in sim.items:
				if n.kind == &"net" and not n.torn and float(n.y) > sim.pos.y and float(n.y) - sim.pos.y < 10.0 and absf(float(n.x) - cx) < Tune.CHANNEL_HALF:
					return cx + (Tune.CHANNEL_HALF * 0.6 if float(n.x) < cx else -Tune.CHANNEL_HALF * 0.6)
			return cx
		if it.kind == &"whirl":
			var c := Vector2(it.x, it.y)
			var r := float(it.r) + 1.2
			if c.y - sim.pos.y < r + 6.0 and sim.pos.y - c.y < r and absf(sim.pos.x - c.x) < r:
				var side := 1.0 if sim.pos.x >= c.x else -1.0
				if absf(c.x + side * r) > Tune.LANE_HALF - 0.5:
					side = -side
				return c.x + side * r
	return goal_x
