class_name RunSim
extends RefCounted
## One Fin Panic run, as pure rules: no nodes, no drawing, no timing of its own. main.gd calls step() every
## frame with the player's input; the view reads the state and drains `events` for sounds and effects.
## Space: x = sideways, y = distance swum. Seeded, so a run can be replayed from (seed, inputs).

enum Mode { REST, SWIM, CAUGHT }

var rng := RandomNumberGenerator.new()
var t := 0.0
var mode: Mode = Mode.REST
var pos := Vector2(0.0, -1.0)
var vel := Vector2.ZERO
var target_x := 0.0
var stamina := 1.0
var dist := 0.0  ## the score: furthest y reached
var best := 0.0  ## the best before this run (the gold line)
var passed_best := false
var islands_reached := 0

var heading := 0.0  ## rad off straight ahead, right is +: the way they face is the way they swim
var turning := 0.0  ## rad/s, for the view (banking)
var speed := 0.0  ## m/s through the water, before anything slows them
var effort := 0.0  ## 0 easy stroke .. 1 flat out
var swimming := false  ## stroking; false = gliding, then floating
var winded := false  ## ran out of stamina and not over it yet
var feel_turn := 1.0  ## tuning sliders (Settings, debug builds)
var feel_glide := 1.0
var perfects := 0  ## perfect dodges this run
var shells := 0  ## picked up or earned this run
var nonstop := 0.0  ## the furthest swum this run without stopping at an island
var sprinting := false
var stun_t := 0.0
var surf_t := 0.0
var ride_t := 0.0
var safe_t := 0.0  ## after an inner tube pops: a moment nobody can bite
var has_tube := false
var tangled := false
var on_current := 0.0  ## push this frame (for the view)
var net_t := 0.0  ## caught in a net: time left before you wriggle out (swimming hard tears free sooner)
var net_id := -1
var pressed := false  ## pressed against a buoy line this frame (the shark closes in)
var kick := Vector2.ZERO  ## a shove that fades: a boat hit, a whirlpool spin-out
var daze_t := 0.0  ## knocked out by a boat: can't swim
var spin_t := 0.0  ## spinning out of a whirlpool (for the view)
var water_push := Vector2.ZERO  ## rips, wakes and whirlpools on you this frame (for the view)

var islands: Array[Dictionary] = []
var rest_island: Dictionary = {}
var items: Array[Dictionary] = []  ## pickups, jellies, seaweed, currents, junk
var sharks: Array[Dictionary] = []  ## the active shark and any swimming off
var shark: Dictionary = {}  ## the active one, or empty
var next_type: StringName = &"great_white"
var last_type: StringName = &""
var breather := 0.0
var meg: Dictionary = {}  ## the Megalodon event, or empty
var meg_next := 0.0
var sharks_met: Array[StringName] = []
var force_type: StringName = &""  ## debug: every shark is this type
var meg_chance := Tune.MEG_CHANCE
var no_sharks := false  ## debug

var events: Array[Dictionary] = []

var _shell_rng := RandomNumberGenerator.new()  ## its own, so shells never change the course a seed gives
var _rest_dist := 0.0  ## dist at the last island
var _meg_came := false
var _next_id := 1
var _gen_y := 0.0  ## y of the last island generated
var _gen_x := 0.0
var _ink_spot := Vector2.ZERO
var _ink_t := 0.0
var _pushed := false
var _course := 0.0  ## the heading the shark goes by: yours, following slowly
var _slow := 1.0  ## seaweed, stings and nets, eased in


func _init(seed_value: int = 0, best_before: float = 0.0) -> void:
	rng.seed = seed_value if seed_value != 0 else randi()
	_shell_rng.seed = hash([rng.seed, "shells"])
	best = best_before
	var beach := {"id": _id(), "x": 0.0, "y": -6.0, "r": 5.0, "kind": &"beach", "visited": true}
	islands.append(beach)
	rest_island = beach
	pos = Vector2(0.0, beach.y + beach.r - 0.3)
	_gen_y = beach.y
	_gen_x = 0.0
	meg_next = Tune.MEG_FROM + rng.randf_range(0.0, Tune.MEG_FIRST)
	_generate_to(pos.y + 220.0)
	next_type = _pick_shark()


## input: how the thumb asks to swim. {swim: bool (false = glide), effort: 0..1, leave: bool} and one of
## aim: float (rad off straight ahead, the player) or steer_x: float (the x to swim to, the bots).
func step(dt: float, input: Dictionary) -> void:
	t += dt
	target_x = clampf(float(input.get("steer_x", pos.x)), -Tune.LANE_HALF, Tune.LANE_HALF)
	match mode:
		Mode.REST:
			_step_rest(dt, input)
		Mode.SWIM:
			_step_swim(dt, input)
		Mode.CAUGHT:
			pass
	_step_course(dt)
	_step_sharks(dt)
	_step_items(dt)
	_step_perfect()
	_step_meg(dt)
	_generate_to(pos.y + 220.0)
	_prune()


func speed_now() -> float:
	return vel.y


func is_tired() -> bool:
	return winded


# --- Swimmer ---------------------------------------------------------------------------------------------------

func _step_rest(dt: float, input: Dictionary) -> void:
	vel = Vector2.ZERO
	stamina = minf(1.0, stamina + dt / Tune.REST_REFILL)
	stun_t = 0.0
	daze_t = 0.0
	speed = 0.0
	heading = 0.0
	_course = 0.0
	turning = 0.0
	effort = 0.0
	swimming = false
	winded = false
	_slow = 1.0
	if input.get("leave", false):
		var isl := rest_island
		var dx := clampf(pos.x - float(isl.x), -float(isl.r) * 0.6, float(isl.r) * 0.6)
		var r := float(isl.r)
		pos = Vector2(float(isl.x) + dx, float(isl.y) + sqrt(maxf(r * r - dx * dx, 0.0)) + 0.7)
		target_x = pos.x
		mode = Mode.SWIM
		speed = Tune.SWIM_SPEED  # a good push off the sand
		breather = Tune.breather_at(pos.y) if shark.is_empty() else 0.0
		if isl.kind == &"beach":
			breather = Tune.FIRST_BREATHER
		_emit(&"push_off", {"x": pos.x, "y": pos.y})


func _step_swim(dt: float, input: Dictionary) -> void:
	stun_t = maxf(0.0, stun_t - dt)
	surf_t = maxf(0.0, surf_t - dt)
	ride_t = maxf(0.0, ride_t - dt)
	safe_t = maxf(0.0, safe_t - dt)
	spin_t = maxf(0.0, spin_t - dt)
	daze_t = maxf(0.0, daze_t - dt)
	var free := surf_t > 0.0 or ride_t > 0.0
	swimming = (bool(input.get("swim", true)) or free) and daze_t <= 0.0
	var push := clampf(float(input.get("effort", 0.0)), 0.0, 1.0) if daze_t <= 0.0 else 0.0
	if push > Tune.SPRINT_FROM and winded and not _pushed:
		_emit(&"too_tired", {"x": pos.x, "y": pos.y})
	_pushed = push > Tune.SPRINT_FROM
	effort = push if swimming and not winded and not free else 0.0
	if effort > Tune.SPRINT_FROM and not sprinting:
		_emit(&"sprint", {"x": pos.x, "y": pos.y})
	sprinting = effort > (Tune.SPRINT_FROM * 0.6 if sprinting else Tune.SPRINT_FROM)
	if net_t > 0.0:
		net_t -= dt * (1.0 + 4.0 * effort)
		if net_t <= 0.0:
			_free_net()
	if not free:
		if swimming:
			stamina = maxf(0.0, stamina - dt / Tune.STAMINA_SECONDS * lerpf(1.0, Tune.SPRINT_DRAIN, effort))
		elif daze_t <= 0.0:
			stamina = minf(1.0, stamina + dt / Tune.FLOAT_REFILL)
		if stamina <= 0.0 and not winded:
			winded = true
			_emit(&"tired", {})
	if stamina >= Tune.WINDED_UNTIL:
		winded = false
	_step_heading(dt, input)
	_step_speed(dt)
	on_current = _current_push(pos) if surf_t <= 0.0 else 0.0
	vel = Vector2(sin(heading), cos(heading)) * speed * _slow + Vector2(0.0, on_current)
	if vel.y < 0.0:  # the tide holds you if you go too far back
		vel.y *= 1.0 - clampf((dist - pos.y - Tune.BACK_FROM) / (Tune.BACK_MAX - Tune.BACK_FROM), 0.0, 1.0)
	water_push = _water_push(pos, true) if surf_t <= 0.0 and ride_t <= 0.0 and net_t <= 0.0 else Vector2.ZERO
	kick = kick.move_toward(Vector2.ZERO, 14.0 * dt)
	var old := pos
	pos += (vel + water_push + kick) * dt
	pos.x = clampf(pos.x, -Tune.LANE_HALF, Tune.LANE_HALF)
	_ropes(old)
	_nets_and_whirls()
	if pos.y > dist:
		dist = pos.y
	nonstop = maxf(nonstop, dist - _rest_dist)
	if best > 0.0 and not passed_best and dist > best:
		passed_best = true
		_emit(&"new_best", {"y": best})
	# Islands
	for isl in islands:
		if isl == rest_island and vel.dot(Vector2(isl.x, isl.y) - pos) <= 0.0:  # just pushed off (turning back lands again)
			continue
		var r := float(isl.r) + Tune.SWIMMER_RADIUS
		if pos.distance_squared_to(Vector2(isl.x, isl.y)) < r * r:
			_reach_island(isl)
			return
	if not rest_island.is_empty() and pos.distance_to(Vector2(rest_island.x, rest_island.y)) > float(rest_island.r) + 3.0:
		rest_island = {}


func _reach_island(isl: Dictionary) -> void:
	mode = Mode.REST
	rest_island = isl
	vel = Vector2.ZERO
	var c := Vector2(isl.x, isl.y)
	pos = c + (pos - c).normalized() * (float(isl.r) - 0.2)
	surf_t = 0.0
	ride_t = 0.0
	_rest_dist = dist
	var fresh: bool = not isl.visited
	if fresh:
		isl.visited = true
		islands_reached += 1
	_emit(&"island", {"id": isl.id, "count": islands_reached, "new": fresh})
	if not shark.is_empty():
		_go(shark, &"sulk")
		_emit(&"shark_gives_up", {"type": shark.type})
		shark = {}
	next_type = _pick_shark()
	_emit(&"next_shark", {"type": next_type})


## The body comes round to where the thumb points, and swims the way it faces.
func _step_heading(dt: float, input: Dictionary) -> void:
	var aim := heading
	if daze_t > 0.0:
		pass
	elif input.has("steer_x"):
		aim = atan2(target_x - pos.x, Tune.STEER_LOOK)
		aim = clampf(aim, -Tune.MAX_AIM, Tune.MAX_AIM)
	elif input.has("aim") and swimming:
		aim = float(input.aim)
	if ride_t > 0.0:  # a wave only goes one way
		aim = clampf(wrapf(aim, -PI, PI), -0.9, 0.9)
	if absf(pos.x) > Tune.LANE_HALF - 0.8 and sin(aim) * pos.x > 0.0:  # along the buoys, not into them
		aim = 0.0 if cos(aim) + 0.3 * cos(heading) >= 0.0 else PI
	var sluggish := (0.5 if stun_t > 0.0 else 1.0) * (0.6 if tangled else 1.0)
	var top := Tune.TURN_RATE * feel_turn * sluggish
	var off := wrapf(aim - heading, -PI, PI)
	if absf(off) > 2.7 and off * turning < 0.0:  # nearly a U-turn: keep turning the way they started
		off -= signf(off) * TAU
	turning = clampf(off * Tune.TURN_FOLLOW * feel_turn, -top, top)
	heading = wrapf(heading + turning * dt, -PI, PI)


func _step_speed(dt: float) -> void:
	var want := Tune.SWIM_SPEED * lerpf(1.0, Tune.SPRINT_MULT, effort)
	if winded:
		want = Tune.SWIM_SPEED * Tune.TIRED_SPEED_MULT
	if surf_t > 0.0:
		want = Tune.SWIM_SPEED * Tune.SURF_MULT
	if ride_t > 0.0:
		want = Tune.SWIM_SPEED * Tune.MEG_RIDE_MULT
	if swimming:
		speed = move_toward(speed, want, (Tune.SWIM_ACCEL if want > speed else Tune.EASE_OFF) * dt)
	else:
		speed *= exp(-Tune.GLIDE_DRAG / feel_glide * dt)
	tangled = _in_seaweed(pos) and surf_t <= 0.0 and ride_t <= 0.0
	var slow := (Tune.SEAWEED_MULT if tangled else 1.0) * (Tune.STUN_MULT if stun_t > 0.0 else 1.0) * (Tune.NET_MULT if net_t > 0.0 else 1.0)
	_slow = move_toward(_slow, slow, 7.0 * dt)


# --- Perfect dodge ---------------------------------------------------------------------------------------------

## Seconds until the shark's current move would reach you (99 = nothing is coming). Counts your own speed: a lunge from
## behind takes longer to catch a swimmer, a charge from ahead gets there sooner.
func strike_eta() -> float:
	if shark.is_empty() or mode != Mode.SWIM:
		return 99.0
	var st := float(shark.st)
	var at := _mouth(shark)
	var reach := Tune.BITE_RADIUS
	var speed := 0.0
	var windup := 0.0
	var j := _junk_coming()
	if not j.is_empty():
		at = Vector2(j.x, j.y)
		reach = float(j.r) + Tune.SWIMMER_RADIUS
		speed = Tune.BL_JUNK_SPEED
		windup = 0.0 if j.flying else Tune.BL_LINEUP - st
	match shark.state if j.is_empty() else &"junk":
		&"junk":
			pass
		&"gw_tell", &"gw_lunge":
			speed = Tune.GW_LUNGE_SPEED
			windup = Tune.GW_TELL - st if shark.state == &"gw_tell" else 0.0
		&"bl_tell", &"bl_charge":
			speed = Tune.BL_CHARGE_SPEED
			windup = Tune.GW_TELL - st if shark.state == &"bl_tell" else 0.0
		&"hh_pause", &"hh_leg":
			speed = Tune.HH_SPEED
			windup = Tune.HH_PAUSE - st if shark.state == &"hh_pause" else 0.0
		&"tg_face", &"tg_charge":
			speed = Tune.TG_CHARGE_SPEED
			windup = Tune.TG_FACE - st if shark.state == &"tg_face" else 0.0
		_:
			return 99.0
	var d := pos - at
	var closing := speed * Tune.shark_mult(pos.y) - vel.dot(d.normalized())
	return maxf(0.0, windup) + maxf(0.0, d.length() - reach) / maxf(4.0, closing)


## The junk the bull is lining up or has thrown, while it can still hit you (it flies on after the bull has recovered).
func _junk_coming() -> Dictionary:
	if shark.type != &"bull":
		return {}
	var j := _item(int(shark.junk))
	if j.is_empty() or j.hit or not (j.flying or shark.state == &"bl_lineup"):
		return {}
	return j


## A strike that goes by close enough to feel is a perfect dodge. It's aimed where you were going, so a near miss means
## you turned (or stopped) late. One reward per special move, paid as it passes.
func _step_perfect() -> void:
	if shark.is_empty() or mode != Mode.SWIM or shark.get("paid", false):
		return
	var j := _junk_coming()
	var at := _mouth(shark)
	var going := Vector2(shark.head)
	var reach := _reach(shark)
	if not j.is_empty():
		if not j.flying:
			return
		at = Vector2(j.x, j.y)
		going = Vector2(j.vx, j.vy)
		reach = float(j.r) + Tune.SWIMMER_RADIUS
	elif not shark.state in [&"gw_lunge", &"bl_charge", &"hh_leg", &"tg_charge"]:
		shark.near = 99.0
		shark.coming = false
		return
	var off := pos - at
	shark.near = minf(float(shark.get("near", 99.0)), off.length() - reach)
	if off.dot(going) > 0.0:
		shark.coming = true
		return
	if not shark.get("coming", false):
		return
	shark.coming = false
	if float(shark.near) > Tune.PERFECT_MARGIN or safe_t > 0.0:
		return
	perfects += 1
	shells += Tune.PERFECT_SHELLS
	stamina = minf(1.0, stamina + Tune.PERFECT_STAMINA)
	shark.stalk = minf(9.0, float(shark.stalk) + Tune.PERFECT_GAIN)
	shark.paid = true
	_emit(&"perfect", {"x": pos.x, "y": pos.y, "type": shark.type, "count": perfects})
	if shark.state == &"hh_leg":  # one clean slip and the hammerhead loses its rhythm
		_miss(shark)


# --- Sharks ----------------------------------------------------------------------------------------------------

## Where a strike leaving `from` in `wait` seconds at `strike` m/s should aim to meet you if you just carry on. It only
## allows for part of your sideways speed, so an honest swerve gets clear.
func _lead(from: Vector2, strike: float, wait := 0.0) -> Vector2:
	var going := _going()
	var start := from + vel * wait  # it keeps pace with you until it goes
	var at := pos
	for _i in 3:
		at = pos + going * (wait + start.distance_to(at) / strike)
	return Vector2(clampf(at.x, -Tune.LANE_HALF, Tune.LANE_HALF), at.y)


func _pick_shark() -> StringName:
	if force_type != &"":
		return force_type
	var y := maxf(pos.y, 0.0) + 40.0  # the island you rest on is the start of the next stretch
	var pool: Array[StringName] = []
	for k: StringName in Tune.SHARKS:
		if y >= float(Tune.SHARKS[k].unlock):
			pool.append(k)
	if pool.size() > 1 and pool.has(last_type):
		pool.erase(last_type)
	# The newest unlock shows up first the first time it can (a run should meet each new shark once it's reached).
	for k in pool:
		if not sharks_met.has(k) and k != &"great_white":
			return k
	return pool[rng.randi_range(0, pool.size() - 1)]


func _spawn_shark() -> void:
	var type := next_type
	last_type = type
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var from := pos - _way() * Tune.SHARK_SPAWN_BEHIND + Vector2(_way().y, -_way().x) * side * rng.randf_range(1.5, 4.0)
	var s := {
		"id": _id(), "type": type, "state": &"rise", "st": 0.0,
		"pos": Vector2(clampf(from.x, -Tune.LANE_HALF, Tune.LANE_HALF), from.y) if pos.y > 25.0 else Vector2(clampf(pos.x + side * 9.0, -Tune.LANE_HALF - 2.0, Tune.LANE_HALF + 2.0), pos.y + 1.0),
		"head": _way(), "speed": 0.0, "stalk": Tune.STALK_DIST,
		"attack": _attack_gap(), "legs": 0, "aim": Vector2.ZERO, "from": Vector2.ZERO, "side": side,
		"junk": -1, "travel": 0.0, "warn": 0.0, "warn_from": Vector2.ZERO, "warn_dir": Vector2.ZERO, "fin": 1.0, "bulge": 0.0, "flash": 0.0, "wiggle": 0.0, "gulped": false,
	}
	_off_land(s)
	sharks.append(s)
	shark = s
	var first := not sharks_met.has(type)
	if first:
		sharks_met.append(type)
	_emit(&"shark_appear", {"type": type, "first": first, "x": s.pos.x, "y": s.pos.y})


func _attack_gap() -> float:
	var k := clampf(pos.y / 2000.0, 0.0, 1.0)
	return rng.randf_range(Tune.ATTACK_GAP[0], Tune.ATTACK_GAP[1]) * lerpf(1.0, 0.75, k)


func _go(s: Dictionary, state: StringName) -> void:
	s.state = state
	s.st = 0.0


func _step_sharks(dt: float) -> void:
	if mode == Mode.SWIM and shark.is_empty() and not no_sharks:
		breather -= dt
		if breather <= 0.0:
			_spawn_shark()
	_ink_t = maxf(0.0, _ink_t - dt)
	for s in sharks.duplicate():
		s.st = float(s.st) + dt
		s.flash = maxf(0.0, float(s.flash) - dt)
		var m := Tune.shark_mult(pos.y) * (Tune.SEAWEED_MULT if _in_seaweed(s.pos) else 1.0)
		if _shark_water(s, dt):
			_off_land(s)
			continue
		_step_shark(s, dt, m)
		if s.state != &"gulp":
			_off_land(s)
		if s == shark and mode == Mode.SWIM:
			_check_bite(s)


func _step_shark(s: Dictionary, dt: float, m: float) -> void:
	var p: Vector2 = s.pos
	var me := pos
	# The gap: it creeps in while you just swim, faster when you're tired or floating; sprinting, dodges and pickups win it back.
	if s == shark and mode == Mode.SWIM and s.state != &"rise":
		var close := Tune.STALK_TIRED_CLOSE if is_tired() else Tune.CREEP
		if surf_t > 0.0 or ride_t > 0.0:
			close = -2.0
		if daze_t > 0.0:
			close = (float(s.stalk) - Tune.BOAT_SHARK_GAP) * 3.0
		elif _ink_t > 0.0:
			close = 0.0
		elif pressed or net_t > 0.0:
			close += Tune.ROPE_STUCK_CLOSE
		else:
			close += Tune.FLOAT_CLOSE * (1.0 - clampf(speed / (Tune.SWIM_SPEED * 0.6), 0.0, 1.0)) - Tune.SPRINT_GAIN * effort
		s.stalk = clampf(float(s.stalk) - close * dt, 0.0, 9.0)
	if s.state in [&"gw_tell", &"gw_lunge", &"hh_pause", &"hh_leg", &"tg_face", &"tg_charge", &"bl_charge", &"bl_tell"]:
		s.closest = minf(float(s.get("closest", 99.0)), _mouth(s).distance_to(me))
	_warn(s, me)
	match s.state:
		&"rise":
			s.fin = minf(1.0, float(s.st) / Tune.SHARK_RISE_TIME)
			_swim_to(s, me - _way() * (Tune.STALK_DIST + 3.0), Tune.SWIM_SPEED * 0.9, dt, 4.0)
			if s.st >= Tune.SHARK_RISE_TIME:
				_go(s, &"chase")
		&"chase":
			s.fin = 1.0
			s.bulge = 0.0
			if _ink_t > 0.0:
				_swim_to(s, _ink_spot, Tune.SWIM_SPEED * 1.1 * m, dt, 3.0)
				s.wiggle = 1.0
				return
			s.wiggle = 0.0
			var stalk_pt := _tail(s)
			var top := maxf(Tune.SWIM_SPEED * Tune.SHARK_CRUISE, speed * 1.2) * m
			_swim_to(s, stalk_pt, top, dt, 5.0, (me - p).normalized())
			var clear := Vector2(s.pos) - me
			var berth := minf(Tune.BERTH, float(s.stalk))
			if clear.length() < berth and clear.length() > 0.01:  # you turned back on it: it gives way and swings round
				s.pos = me + clear.normalized() * move_toward(clear.length(), berth, 12.0 * dt)
			if mode != Mode.SWIM:
				return
			s.attack = float(s.attack) - dt
			if s.attack <= 0.0 and p.distance_to(stalk_pt) < Tune.IN_PLACE and not is_tired() and daze_t <= 0.0 \
					and _open_water(p, me):
				_start_attack(s)
		&"recover":
			s.fin = 1.0
			s.wiggle = 1.0
			var drift := Tune.SWIM_SPEED * 0.35
			_swim_to(s, p + Vector2(0, drift), drift, dt, 2.0)
			var dur := Tune.GW_RECOVER
			match s.type:
				&"hammerhead": dur = Tune.HH_RECOVER
				&"tiger": dur = Tune.TG_RECOVER
				&"bull": dur = Tune.BL_RECOVER
			if s.st >= dur:
				s.wiggle = 0.0
				s.attack = _attack_gap()
				_go(s, &"chase")
		# Great White
		&"gw_tell":
			s.fin = 1.0 - minf(1.0, float(s.st) / (Tune.GW_TELL * 0.5))
			s.bulge = minf(1.0, float(s.st) / Tune.GW_TELL)
			_line_up(s, Tune.GW_LUNGE_SPEED * m)
			_swim_to(s, _tail(s), maxf(Tune.SWIM_SPEED * 1.1, speed * 1.05) * m, dt, 5.0, (Vector2(s.aim_at) - p).normalized())
			if s.st >= Tune.GW_TELL:
				var d := Vector2(s.aim_at) - p
				s.aim = d.normalized()
				s.head = s.aim
				s.travel = minf(clampf(d.length() + 5.0, 6.0, Tune.GW_LUNGE_DIST), _run_out(p, s.aim))
				_go(s, &"gw_lunge")
				_emit(&"lunge", {"type": s.type, "x": p.x, "y": p.y})
		&"gw_lunge":
			s.fin = 0.0
			s.bulge = 1.0
			var step := Tune.GW_LUNGE_SPEED * m * dt
			s.pos = p + Vector2(s.aim) * step
			s.speed = Tune.GW_LUNGE_SPEED * m
			s.travel = float(s.travel) - step
			if s.travel <= 0.0:
				s.bulge = 0.0
				_miss(s)
		# Hammerhead
		&"hh_pause":
			s.wiggle = 1.0
			if s.st < Tune.HH_PAUSE - Tune.COMMIT:
				_hh_plan(s)
			var d2: Vector2 = Vector2(s.aim) - p
			s.head = Vector2(s.head).slerp(d2.normalized(), minf(1.0, dt * 10.0))
			s.pos = p + _hh_drift(s) * dt
			s.speed = 2.0
			if s.st >= Tune.HH_PAUSE:
				s.wiggle = 0.0
				_go(s, &"hh_leg")
		&"hh_leg":
			var d3: Vector2 = Vector2(s.aim) - p
			var step3 := Tune.HH_SPEED * m * dt
			if d3.length() <= step3:
				s.pos = Vector2(s.aim)
				s.legs = int(s.legs) - 1
				if s.legs > 0:
					_hh_plan(s)
					_go(s, &"hh_pause")
				else:
					_miss(s)
			else:
				s.head = d3.normalized()
				s.pos = p + Vector2(s.head) * step3
				s.speed = Tune.HH_SPEED * m
		# Tiger
		&"tg_wide":
			s.flash = 0.2
			var side := float(s.side)
			var on := float(s.way)  # +1 swimming onward, -1 back
			var wp := Vector2(clampf(me.x + side * Tune.TG_WIDE_X, -Tune.LANE_HALF - 2.0, Tune.LANE_HALF + 2.0), me.y + on)
			if (p.y - me.y) * on > -2.0:
				wp = Vector2(me.x + side * 2.0, me.y + Tune.TG_AHEAD * on)
			_swim_to(s, wp, Tune.TG_PASS_SPEED * m, dt, 6.0)
			if (p.y - me.y) * on >= Tune.TG_AHEAD - 1.0 or s.st > 3.5:
				_go(s, &"tg_face")
		&"tg_face":
			s.flash = 0.2
			var want := (me - p).normalized()
			s.head = Vector2(s.head).slerp(want, minf(1.0, dt * 8.0))
			s.pos = p + Vector2(0, Tune.SWIM_SPEED * 0.3 * float(s.way) * dt)
			s.speed = 0.0
			if s.st >= Tune.TG_FACE:
				_go(s, &"tg_charge")
				_emit(&"lunge", {"type": s.type, "x": p.x, "y": p.y})
		&"tg_charge":
			var want2 := (me - p).normalized()
			var h: Vector2 = s.head
			var ang := h.angle_to(want2)
			if (me - p).dot(h) > 0.0 and p.distance_to(me) > Tune.TG_COMMIT:  # close in, its line is fixed
				h = h.rotated(clampf(ang, -Tune.TG_TURN * dt, Tune.TG_TURN * dt))
			s.head = h
			s.speed = Tune.TG_CHARGE_SPEED * m
			s.pos = p + h * float(s.speed) * dt
			if s.st >= Tune.TG_CHARGE_TIME or (p - me).dot(h) > 3.0 or _run_out(s.pos, h) < 0.3:
				_miss(s)
		# Bull
		&"bl_lineup":
			var j := _item(int(s.junk))
			if j.is_empty():
				_go(s, &"recover")
				return
			var jp := Vector2(j.x, j.y)
			var dirj := (_lead(jp, Tune.BL_JUNK_SPEED * m) - jp).normalized()
			j.wobble = 1.0
			# The junk drifts along with you a little, so the bull's line stays on you.
			j.y = float(j.y) + Tune.SWIM_SPEED * 0.55 * dt
			_swim_to(s, jp - dirj * 1.6, Tune.SWIM_SPEED * 1.8 * m, dt, 8.0, dirj)
			if s.st >= Tune.BL_LINEUP:
				j.wobble = 0.0
				j.flying = true
				j.vx = dirj.x * Tune.BL_JUNK_SPEED * m
				j.vy = dirj.y * Tune.BL_JUNK_SPEED * m
				j.travel = Tune.BL_JUNK_RANGE
				s.head = dirj
				_go(s, &"bl_ram")
				_emit(&"ram", {"x": jp.x, "y": jp.y})
		&"bl_ram":
			_swim_to(s, p + Vector2(s.head) * 3.0, Tune.SWIM_SPEED * 1.2 * m, dt, 4.0)
			if s.st >= 0.6:
				_go(s, &"recover")
		&"bl_charge":
			var step4 := Tune.BL_CHARGE_SPEED * m * dt
			s.pos = p + Vector2(s.aim) * step4
			s.head = s.aim
			s.speed = Tune.BL_CHARGE_SPEED * m
			s.travel = float(s.travel) - step4
			if s.travel <= 0.0:
				_miss(s)
		&"bl_tell":
			s.wiggle = 1.0
			s.bulge = minf(1.0, float(s.st) / Tune.GW_TELL)
			_line_up(s, Tune.BL_CHARGE_SPEED * m)
			_swim_to(s, _tail(s), maxf(Tune.SWIM_SPEED * 1.1, speed * 1.05) * m, dt, 5.0, (Vector2(s.aim_at) - p).normalized())
			if s.st >= Tune.GW_TELL:
				var d5 := Vector2(s.aim_at) - p
				s.aim = d5.normalized()
				s.travel = minf(clampf(d5.length() + 4.0, 4.0, Tune.BL_CHARGE_DIST), _run_out(p, s.aim))
				s.wiggle = 0.0
				s.bulge = 0.0
				_go(s, &"bl_charge")
				_emit(&"lunge", {"type": s.type, "x": p.x, "y": p.y})
		# Gave up: circles once, then swims off.
		&"sulk":
			s.fin = 1.0
			s.wiggle = 0.0
			var c: Vector2 = Vector2(s.from) if s.st > dt * 1.5 else p
			if s.st <= dt * 1.5:
				s.from = p
			var a := float(s.st) / Tune.SULK_TIME * TAU
			var cp := c + Vector2(cos(a - PI * 0.5), sin(a - PI * 0.5)) * 2.5 + Vector2(0, 2.5)
			_swim_to(s, cp, 6.0, dt, 6.0)
			if s.st >= Tune.SULK_TIME:
				_go(s, &"leave")
		&"leave":
			s.fin = maxf(0.0, 1.0 - float(s.st) / 2.5)
			var away := Vector2(signf(p.x + 0.01) * 0.6, -1.0).normalized()
			_swim_to(s, p + away * 10.0, 7.0, dt, 4.0)
			if s.st >= 2.6:
				sharks.erase(s)
		&"gulp":
			s.speed = 0.0
			s.wiggle = 1.0
		&"bounced":
			s.wiggle = 1.0
			_swim_to(s, p - Vector2(s.head) * 1.0, 2.0, dt, 3.0, Vector2(s.head))
			if s.st >= 1.2:
				s.attack = _attack_gap()
				_go(s, &"chase")


## The warning the view draws while a special move winds up (Mike: "a clear indication it's starting its move"):
## warn 0..1 grows to the moment it strikes, warn_from/warn_dir mark the lane it will strike along.
func _warn(s: Dictionary, me: Vector2) -> void:
	var p: Vector2 = s.pos
	var k := 0.0
	var from := p
	var dir := Vector2.ZERO
	match s.state:
		&"gw_tell", &"bl_tell":
			k = float(s.st) / Tune.GW_TELL
			dir = Vector2(s.get("aim_at", me)) - p
			if s.get("locked", false):
				k = 1.0
		&"hh_pause":
			k = float(s.st) / Tune.HH_PAUSE
			dir = Vector2(s.aim) - p
		&"tg_wide":
			k = 0.25
		&"tg_face":
			k = 0.3 + 0.7 * float(s.st) / Tune.TG_FACE
			dir = me - p
		&"bl_lineup":
			k = float(s.st) / Tune.BL_LINEUP
			var j := _item(int(s.junk))
			if not j.is_empty():
				from = Vector2(j.x, j.y)
				dir = _lead(from, Tune.BL_JUNK_SPEED) - from
	s.warn = clampf(k, 0.0, 1.0)
	s.warn_from = from
	s.warn_dir = dir


func _miss(s: Dictionary) -> void:
	_go(s, &"recover")
	s.stalk = minf(9.0, float(s.stalk) + Tune.DODGE_GAIN)
	var near := float(s.get("closest", 99.0))
	_emit(&"miss", {"type": s.type, "x": Vector2(s.pos).x, "y": Vector2(s.pos).y})
	if near < Tune.CLOSE_CALL and mode == Mode.SWIM and not s.get("paid", false):
		_emit(&"close_call", {"x": pos.x, "y": pos.y})


func _start_attack(s: Dictionary) -> void:
	s.closest = 99.0
	s.paid = false
	s.locked = false
	s.near = 99.0
	s.coming = false
	match s.type:
		&"great_white":
			_go(s, &"gw_tell")
			_emit(&"tell", {"type": s.type})
		&"hammerhead":
			s.legs = Tune.HH_LEGS
			s.side = -1.0 if pos.x > 3.0 or (pos.x > -3.0 and rng.randf() < 0.5) else 1.0
			_hh_plan(s)
			_go(s, &"hh_pause")
			_emit(&"tell", {"type": s.type})
		&"tiger":
			s.side = -1.0 if pos.x > 0.0 else 1.0
			if absf(pos.x) < 4.0:
				s.side = -1.0 if rng.randf() < 0.5 else 1.0
			s.way = -1.0 if cos(_course) < -0.2 else 1.0
			_go(s, &"tg_wide")
			_emit(&"tell", {"type": s.type})
		&"bull":
			var j := _bull_junk(s)
			if j.is_empty():
				_go(s, &"bl_tell")
			else:
				s.junk = j.id
				_go(s, &"bl_lineup")
			_emit(&"tell", {"type": s.type})


## Picks where the hammerhead's next sweep goes: through where you'll be, and out the other side.
func _hh_plan(s: Dictionary) -> void:
	var wait := maxf(0.0, Tune.HH_PAUSE - float(s.st))
	var from := Vector2(s.pos) + _hh_drift(s) * wait
	var going := _going()
	var at := pos + going * wait
	for _i in 4:
		at = pos + going * (wait + from.distance_to(at) / (Tune.HH_SPEED * Tune.shark_mult(pos.y)))
	s.aim = at + (at - from).normalized() * Tune.HH_OVERSHOOT
	s.aim.x = clampf(s.aim.x, -Tune.LANE_HALF - 1.5, Tune.LANE_HALF + 1.5)
	var sweep := Vector2(s.aim) - from
	s.aim = from + sweep.limit_length(maxf(0.5, _run_out(from, sweep.normalized())))  # it turns at the shore


## While it pauses: out to one side before the first sweep, then drifting along at the edge of each.
func _hh_drift(s: Dictionary) -> Vector2:
	var along := _way() * maxf(0.0, vel.dot(_way()))
	if int(s.legs) < Tune.HH_LEGS:
		return along * 0.6
	return along + Vector2(_way().y, -_way().x) * float(s.side) * Tune.HH_SLIDE


func _bull_junk(s: Dictionary) -> Dictionary:
	var best_j: Dictionary = {}
	var best_d := 9.0
	for it in items:
		if it.kind != &"junk" or it.flying:
			continue
		var d := Vector2(it.x, it.y).distance_to(s.pos)
		if d < best_d and (Vector2(it.x, it.y) - pos).dot(_way()) < 4.0:
			best_d = d
			best_j = it
	if best_j.is_empty():
		# Noses one up from below.
		var p: Vector2 = s.pos + Vector2(s.head) * 1.8
		best_j = {"id": _id(), "kind": &"junk", "x": p.x, "y": p.y, "r": Tune.BL_JUNK_RADIUS,
			"flying": false, "vx": 0.0, "vy": 0.0, "wobble": 0.0, "travel": 0.0, "log": rng.randf() < 0.5, "hit": false}
		items.append(best_j)
		_emit(&"junk_up", {"id": best_j.id})
	return best_j


func _swim_to(s: Dictionary, goal: Vector2, top: float, dt: float, accel: float, face := Vector2.ZERO) -> void:
	var p: Vector2 = s.pos
	for isl in islands:  # never bound for a spot on land
		var land := land_of(isl)
		var c := Vector2(land.x, land.y)
		if goal.distance_to(c) < land.z + Tune.SHORE_BERTH:
			goal = c + (goal - c).normalized() * (land.z + Tune.SHORE_BERTH)
	var d := goal - p
	var want_speed := minf(top, d.length() * accel)
	var dir := d.normalized() if d.length() > 0.001 else Vector2(s.head)
	var round_it := _round_land(p, d)
	if round_it != Vector2.ZERO:
		dir = round_it
		face = Vector2.ZERO
		want_speed = top
	s.speed = move_toward(float(s.speed), want_speed, 30.0 * dt)
	s.pos = p + dir * float(s.speed) * dt
	var h := face if face != Vector2.ZERO else (dir if float(s.speed) > 0.3 else Vector2(s.head))
	s.head = Vector2(s.head).slerp(h, minf(1.0, dt * 6.0)).normalized()


# Land, to a shark: circles it swims round, never through.

## Its middle and radius: (x, y, r).
func land_of(isl: Dictionary) -> Vector3:
	if isl.kind == &"beach":  # drawn far wider than the bit you land on
		return Vector3(isl.x, float(isl.y) + Tune.BEACH_SHORE[0], Tune.BEACH_SHORE[1])
	return Vector3(isl.x, isl.y, isl.r)


## The way to swim to get past an island that stands between p and p + d, along its shore on the nearer side.
## Zero when the way is clear.
func _round_land(p: Vector2, d: Vector2) -> Vector2:
	var far := d.length()
	if far < 0.3:
		return Vector2.ZERO
	var dir := d / far
	var best := Vector2.ZERO
	var nearest := 1e9
	for isl in islands:
		var land := land_of(isl)
		var to := Vector2(land.x, land.y) - p
		var along := to.dot(dir)
		var berth := land.z + Tune.SHORE_BERTH - 0.1  # a goal on the edge counts as clear
		if along <= 0.0 or absf(to.cross(dir)) >= berth or to.length() >= nearest:
			continue
		if to.length() > berth and along - sqrt(berth * berth - to.cross(dir) * to.cross(dir)) > far:
			continue
		nearest = to.length()
		var side := 1.0 if to.cross(dir) >= 0.0 else -1.0
		best = to.normalized().rotated(side * asin(minf(1.0, berth / to.length())))
	return best


## How far a shark at p can go straight along dir before its nose meets a shore.
func _run_out(p: Vector2, dir: Vector2) -> float:
	var out := 1e9
	for isl in islands:
		var land := land_of(isl)
		var to := Vector2(land.x, land.y) - p
		var along := to.dot(dir)
		var off := to.cross(dir)
		var r := land.z + Tune.SHORE_SIDE
		if along <= 0.0 or absf(off) >= r:
			continue
		var tip := land.z + Tune.SHORE_TIP + 0.1
		var side := along - sqrt(r * r - off * off)  # where its flank would touch
		if absf(off) < tip:
			side = minf(side, along - sqrt(tip * tip - off * off) - Tune.SHARK_NOSE)
		out = minf(out, maxf(0.0, side))
	return out


## Whether a strike from p can reach you without running aground first.
func _open_water(p: Vector2, me: Vector2) -> bool:
	return _run_out(p, (me - p).normalized()) + Tune.SHARK_NOSE + Tune.BITE_RADIUS >= p.distance_to(me)


## The last word: whatever put a shark against an island (a turn, a boat, a wave), its nose, flanks and tail stay in the water.
func _off_land(s: Dictionary) -> void:
	for isl in islands:
		var land := land_of(isl)
		var c := Vector2(land.x, land.y)
		var p: Vector2 = s.pos
		if p.distance_to(c) > land.z + Tune.SHARK_TAIL + 1.0:
			continue
		var n := (p - c).normalized() if p.distance_to(c) > 0.01 else Vector2.DOWN
		var out := maxf(0.0, land.z + Tune.SHORE_SIDE - p.distance_to(c))
		for tip: float in [Tune.SHARK_NOSE, -Tune.SHARK_TAIL]:
			# How far to slide it out along n until this end is clear.
			var q := p + Vector2(s.head) * tip - c
			var r := land.z + Tune.SHORE_TIP
			if q.length() < r:
				var b := q.dot(n)
				out = maxf(out, -b + sqrt(maxf(0.0, b * b - q.length_squared() + r * r)))
		s.pos = p + n * out


func _reach(s: Dictionary) -> float:
	return Tune.BITE_RADIUS + (Tune.HH_HEAD_RADIUS - 0.6 if s.type == &"hammerhead" else 0.0)


## The way you've been swimming lately, as the shark sees it: it sits on your tail, and swings round when you turn.
func _way() -> Vector2:
	return Vector2(sin(_course), cos(_course))


## Where a strike thinks you're going: all of your speed along your course, only part of a swerve off it.
func _going() -> Vector2:
	var along := _way() * vel.dot(_way())
	return along + (vel - along) * Tune.SIDE_LEAD


func _step_course(dt: float) -> void:
	if speed > 1.0:
		_course = wrapf(_course + clampf(wrapf(heading - _course, -PI, PI), -Tune.TRAIL_TURN * dt, Tune.TRAIL_TURN * dt), -PI, PI)


## Its place on your tail.
func _tail(s: Dictionary) -> Vector2:
	return pos - _way() * float(s.stalk)


## A lunge lines itself up on you until COMMIT before it goes; from then on its line is fixed (`locked`).
func _line_up(s: Dictionary, strike: float) -> void:
	var wait := maxf(0.0, Tune.GW_TELL - float(s.st))
	if not s.get("locked", false):
		s.aim_at = _lead(_mouth(s), strike, wait)
		s.locked = wait <= Tune.COMMIT


func _mouth(s: Dictionary) -> Vector2:
	return Vector2(s.pos) + Vector2(s.head) * (1.5 if s.type == &"hammerhead" else 1.35)


func _check_bite(s: Dictionary) -> void:
	if safe_t > 0.0:
		return
	if s.state in [&"rise", &"recover", &"tg_wide", &"sulk", &"leave", &"bounced", &"gulp", &"hh_pause", &"bl_lineup", &"bl_ram", &"gw_tell", &"bl_tell"]:
		return
	# The one rule: a shark only bites with its special move, or once you're too tired to keep ahead of it.
	if s.state == &"chase" and (float(s.stalk) > Tune.CHASE_BITE or (Vector2(s.pos) - pos).dot(_way()) > 0.0):
		return
	var r := _reach(s)
	if _mouth(s).distance_to(pos) > r:
		return
	if has_tube:
		has_tube = false
		safe_t = 1.0
		s.pos = Vector2(s.pos) - Vector2(s.head) * Tune.BOUNCE_BACK * 0.5
		s.bulge = 0.0
		_go(s, &"bounced")
		_emit(&"tube_pop", {"x": pos.x, "y": pos.y})
		return
	mode = Mode.CAUGHT
	vel = Vector2.ZERO
	s.gulped = true
	s.bulge = 0.0
	s.fin = 1.0
	_go(s, &"gulp")
	_emit(&"caught", {"type": s.type, "x": pos.x, "y": pos.y})


# --- Items -----------------------------------------------------------------------------------------------------

func _item(id: int) -> Dictionary:
	for it in items:
		if it.id == id:
			return it
	return {}


func _in_seaweed(p: Vector2) -> bool:
	for it in items:
		if it.kind == &"seaweed" and p.distance_to(Vector2(it.x, it.y)) < float(it.r):
			return true
	return false


func _current_push(p: Vector2) -> float:
	for it in items:
		if it.kind == &"current" and absf(p.x - float(it.x)) < Tune.CURRENT_HALF_W \
				and p.y > float(it.y) and p.y < float(it.y) + float(it.len):
			return Tune.CURRENT_PUSH * float(it.dir)
	return 0.0


func _step_items(dt: float) -> void:
	for it in items.duplicate():
		match it.kind:
			&"boat":
				_step_boat(it, dt)
			&"whirl":
				it.cool = maxf(0.0, float(it.cool) - dt)
			&"junk":
				if it.flying:
					var v := Vector2(it.vx, it.vy)
					it.x = float(it.x) + v.x * dt
					it.y = float(it.y) + v.y * dt
					it.travel = float(it.travel) - v.length() * dt
					if it.travel <= 0.0:
						it.flying = false
						it.vx = 0.0
						it.vy = 0.0
					elif islands.any(func(isl: Dictionary) -> bool: return Vector2(it.x, it.y).distance_to(Vector2(land_of(isl).x, land_of(isl).y)) < land_of(isl).z + float(it.r)):
						it.flying = false  # washed up against the shore
						it.vx = 0.0
						it.vy = 0.0
					elif mode == Mode.SWIM and not it.hit and Vector2(it.x, it.y).distance_to(pos) < float(it.r) + Tune.SWIMMER_RADIUS:
						it.hit = true
						if has_tube:
							has_tube = false
							safe_t = 0.8
							_emit(&"tube_pop", {"x": pos.x, "y": pos.y})
						else:
							stun_t = Tune.STUN_TIME * 1.3
							stamina = maxf(0.0, stamina - 0.1)
							_emit(&"bonk", {"x": pos.x, "y": pos.y})
				it.bob = float(it.get("bob", 0.0)) + dt
			&"jelly":
				it.cool = maxf(0.0, float(it.get("cool", 0.0)) - dt)
				# Jellies drift slowly side to side.
				if not it.get("still", false):
					it.x = float(it.x0) + sin(t * 0.6 + float(it.ph)) * 1.2
				if mode == Mode.SWIM and it.cool <= 0.0 and surf_t <= 0.0 and Vector2(it.x, it.y).distance_to(pos) < Tune.JELLY_RADIUS + Tune.SWIMMER_RADIUS:
					it.cool = 1.5
					stun_t = Tune.STUN_TIME
					stamina = maxf(0.0, stamina - Tune.JELLY_STING)
					_emit(&"sting", {"x": pos.x, "y": pos.y})
			&"coconut", &"tube", &"ink", &"surfboard", &"nut", &"shell":
				if mode == Mode.SWIM and Vector2(it.x, it.y).distance_to(pos) < Tune.PICKUP_RADIUS + Tune.SWIMMER_RADIUS:
					_pickup(it)


func _pickup(it: Dictionary) -> void:
	items.erase(it)
	match it.kind:
		&"coconut":
			stamina = minf(1.0, stamina + Tune.COCONUT)
		&"nut":
			stamina = minf(1.0, stamina + Tune.TRAIL_COCONUT)
		&"shell":
			shells += 1
		&"tube":
			has_tube = true
		&"ink":
			_ink_t = Tune.INK_TIME
			_ink_spot = pos
			if not shark.is_empty() and shark.state != &"rise":
				shark.bulge = 0.0
				shark.fin = 1.0
				_go(shark, &"chase")
		&"surfboard":
			surf_t = Tune.SURF_TIME
		&"tube", &"coconut":
			pass
	if it.kind in [&"coconut", &"surfboard"] and not shark.is_empty():
		shark.stalk = minf(9.0, float(shark.stalk) + 1.0)
	_emit(&"pickup", {"item": it.kind, "id": it.id, "x": it.x, "y": it.y})


# --- Water set pieces: boats, buoy lines, nets, whirlpools, rips ---------------------------------------------

## Sideways and swirling pushes at a point: rip currents, boat wakes and (for you) whirlpools.
func _water_push(p: Vector2, me: bool) -> Vector2:
	var f := Vector2.ZERO
	for it in items:
		match it.kind:
			&"rip":
				if me and p.y > float(it.y) and p.y < float(it.y) + float(it.len):
					f.x += Tune.RIP_PUSH * float(it.dir)
			&"boat":
				f.x += _wake(it, p)
			&"whirl":
				if not me or float(it.cool) > 0.0:
					continue
				var d := Vector2(it.x, it.y) - p
				var r := d.length()
				var big := float(it.r)
				if r < big and r > 0.01:
					var k := 1.0 - r / big
					var n := d / r
					var g := n * Tune.WHIRL_PULL * (0.45 + k) + Vector2(-n.y, n.x) * float(it.spin) * Tune.WHIRL_SWIRL * (0.35 + k * 0.65)
					f += g * (0.35 if sprinting else 1.0)
	return f


## A boat's wake pushes sideways along its row for a moment after the boat goes by.
func _wake(it: Dictionary, p: Vector2) -> float:
	if not it.state in [&"go", &"gone"]:
		return 0.0
	var dy := absf(p.y - float(it.y))
	if dy > Tune.WAKE_HALF:
		return 0.0
	var dir := float(it.dir)
	var behind := (float(it.x) - p.x) * dir - Tune.BOAT_LEN * 0.5
	if behind < 0.0:
		return 0.0
	var age := behind / Tune.BOAT_SPEED
	if age > Tune.WAKE_LIFE:
		return 0.0
	return dir * Tune.WAKE_PUSH * (1.0 - age / Tune.WAKE_LIFE) * (1.0 - 0.5 * dy / Tune.WAKE_HALF)


func _gap_of(it: Dictionary, x: float) -> Array:
	for g: Array in it.gaps:
		if absf(x - float(g[0])) < float(g[1]) - 0.35:
			return g
	return []


## Buoy lines stop you; you get through only at a gap. Channel walls (ropes along the swim) stop you sideways.
func _ropes(old: Vector2) -> void:
	pressed = false
	var rr := Tune.SWIMMER_RADIUS + 0.1
	for it in items:
		if it.kind == &"rope":
			var y := float(it.y)
			var from := -1.0 if old.y < y else 1.0
			var front := y + from * rr
			if (old.y - front) * from >= -0.02 and (pos.y - front) * from < 0.0:
				if _gap_of(it, pos.x).is_empty() and _gap_of(it, old.x).is_empty():
					pos.y = front
					pressed = true
					if not it.get("bumped", false):
						it.bumped = true
						_emit(&"rope_bump", {"x": pos.x, "y": pos.y})
			# Inside a gap: the rope's ends hold you in it until you're through.
			if absf(pos.y - y) < rr:
				var g := _gap_of(it, old.x)
				if not g.is_empty():
					pos.x = clampf(pos.x, float(g[0]) - float(g[1]) + rr, float(g[0]) + float(g[1]) - rr)
		elif it.kind == &"wall":
			var x := float(it.x)
			if pos.y > float(it.y) - 0.3 and pos.y < float(it.y) + float(it.len) + 0.3:
				var side := signf(old.x - x)
				if side == 0.0:
					side = 1.0
				if (pos.x - x) * side < rr:
					pos.x = x + side * rr


func _nets_and_whirls() -> void:
	for it in items:
		match it.kind:
			&"net":
				if net_t <= 0.0 and not it.torn and surf_t <= 0.0 and ride_t <= 0.0 and _in_net(it, pos):
					net_t = Tune.NET_HOLD
					net_id = it.id
					vel = Vector2.ZERO
					kick = Vector2.ZERO
					_emit(&"net_caught", {"x": pos.x, "y": pos.y})
			&"whirl":
				var c := Vector2(it.x, it.y)
				if float(it.cool) <= 0.0 and pos.distance_to(c) < Tune.WHIRL_CORE and surf_t <= 0.0 and ride_t <= 0.0:
					it.cool = 2.2
					stun_t = Tune.WHIRL_SPIN
					spin_t = Tune.WHIRL_SPIN
					stamina = maxf(0.0, stamina - Tune.WHIRL_STAMINA)
					var out := Vector2(signf(pos.x - c.x + 0.01) * 0.6, 1.0).normalized()
					kick = out * 11.0
					_emit(&"spin_out", {"x": pos.x, "y": pos.y})


func _in_net(it: Dictionary, p: Vector2) -> bool:
	return absf(p.x - float(it.x)) < float(it.w) * 0.5 and absf(p.y - float(it.y)) < float(it.h) * 0.5


func _free_net() -> void:
	net_t = 0.0
	var it := _item(net_id)
	if not it.is_empty():
		it.torn = true
	net_id = -1
	_emit(&"net_free", {"x": pos.x, "y": pos.y})


## Boats ram sharks aside, wakes shove them, nets hold them, whirlpools spin them out. Returns true while the shark
## is held (it doesn't hunt that frame).
func _shark_water(s: Dictionary, dt: float) -> bool:
	if s.state in [&"gulp", &"sulk", &"leave"]:
		return false
	var p: Vector2 = s.pos
	s.whirl_cool = maxf(0.0, float(s.get("whirl_cool", 0.0)) - dt)
	if float(s.get("net_t", 0.0)) > 0.0:
		s.net_t = float(s.net_t) - dt
		s.wiggle = 1.0
		s.speed = 0.0
		s.warn = 0.0
		if s.net_t <= 0.0:
			var n := _item(int(s.get("net_id", -1)))
			if not n.is_empty():
				n.torn = true
			s.stalk = 9.0
			_go(s, &"recover")
		return true
	if s.state == &"rise":
		return false
	var push := 0.0
	for it in items:
		match it.kind:
			&"boat":
				push += _wake(it, p)
				if it.state == &"go" and int(s.get("boat_hit", -1)) != int(it.id) and absf(p.x - float(it.x)) < Tune.BOAT_LEN * 0.5 + 0.9 and absf(p.y - float(it.y)) < Tune.BOAT_HALF_W + 0.9:
					s.boat_hit = it.id
					s.pos = p + Vector2(float(it.dir) * 3.5, -1.0)
					s.stalk = 9.0
					s.bulge = 0.0
					s.fin = 1.0
					s.flash = 0.6
					_go(s, &"recover")
					_emit(&"boat_shark", {"x": p.x, "y": p.y})
					return false
			&"net":
				if not it.torn and _in_net(it, p):
					s.net_t = Tune.NET_SHARK_HOLD
					s.net_id = it.id
					s.bulge = 0.0
					s.fin = 1.0
					_emit(&"shark_netted", {"x": p.x, "y": p.y})
					return true
			&"whirl":
				if float(s.whirl_cool) <= 0.0 and p.distance_to(Vector2(it.x, it.y)) < Tune.WHIRL_CORE + 0.6:
					s.whirl_cool = 3.0
					s.spin = 1.0
					s.stalk = 9.0
					s.bulge = 0.0
					s.fin = 1.0
					_go(s, &"recover")
					_emit(&"shark_spun", {"x": p.x, "y": p.y})
	if push != 0.0:
		s.pos = Vector2(s.pos) + Vector2(push * 0.8 * dt, 0.0)
	s.spin = maxf(0.0, float(s.get("spin", 0.0)) - dt)
	return false


func _step_boat(it: Dictionary, dt: float) -> void:
	it.st = float(it.st) + dt
	match it.state:
		&"idle":
			if mode == Mode.SWIM and pos.y >= float(it.y) - Tune.BOAT_SEE and pos.y < float(it.y):
				# Time the run so the bow crosses your line about when you'd get there: steer toward where it comes
				# from to slip behind it, or sprint to beat it across.
				var fwd := maxf(vel.y, Tune.SWIM_SPEED * 0.8)
				var arrive := (float(it.y) - pos.y) / fwd
				var to_me := (pos.x - float(it.x)) * float(it.dir) / Tune.BOAT_SPEED
				it.wait = clampf(arrive - to_me + rng.randf_range(-0.25, 0.2), Tune.BOAT_TELL, Tune.BOAT_TELL + 2.0)
				it.state = &"tell"
				it.st = 0.0
				_emit(&"boat_horn", {"id": it.id, "dir": it.dir, "x": it.x, "y": it.y})
		&"tell":
			if it.st >= float(it.wait):
				it.state = &"go"
				it.st = 0.0
				_emit(&"boat_go", {"id": it.id})
		&"go":
			it.x = float(it.x) + float(it.dir) * Tune.BOAT_SPEED * dt
			if mode == Mode.SWIM and not it.hit and absf(pos.x - float(it.x)) < Tune.BOAT_LEN * 0.5 + Tune.SWIMMER_RADIUS \
					and absf(pos.y - float(it.y)) < Tune.BOAT_HALF_W + Tune.SWIMMER_RADIUS:
				it.hit = true
				if has_tube:
					has_tube = false
					safe_t = 0.8
					_emit(&"tube_pop", {"x": pos.x, "y": pos.y})
				else:
					_knock_out()
				kick = Vector2(float(it.dir) * Tune.BOAT_KICK, -1.5)
			if (float(it.x) * float(it.dir)) > Tune.BOAT_START_X + Tune.BOAT_SPEED * Tune.WAKE_LIFE:
				it.state = &"gone"


## Run over: thrown clear, can't swim for a while, a big bite out of the stamina, and the shark catches up. What it was
## doing is called off and it can't bite until you've come round, so a hit costs a lot but never ends the run by itself.
func _knock_out() -> void:
	daze_t = Tune.BOAT_DAZE
	stun_t = Tune.BOAT_DAZE + Tune.BOAT_GROGGY
	safe_t = maxf(safe_t, Tune.BOAT_DAZE + Tune.BOAT_GRACE)
	surf_t = 0.0
	ride_t = 0.0
	speed = 0.0
	stamina = maxf(minf(stamina, Tune.BOAT_LEAVES), stamina - Tune.BOAT_HIT_STAMINA)
	if not shark.is_empty() and not shark.state in [&"rise", &"chase"]:
		var j := _item(int(shark.junk))
		if not j.is_empty():
			j.wobble = 0.0
		shark.fin = 1.0
		shark.bulge = 0.0
		shark.wiggle = 0.0
		_go(shark, &"chase")
	if not shark.is_empty():
		shark.attack = maxf(float(shark.attack), Tune.BOAT_DAZE + Tune.BOAT_GROGGY)
	_emit(&"boat_hit", {"x": pos.x, "y": pos.y})


func ink_active() -> bool:
	return _ink_t > 0.0


func ink_spot() -> Vector2:
	return _ink_spot


# --- Megalodon -------------------------------------------------------------------------------------------------

func _step_meg(dt: float) -> void:
	if meg.is_empty():
		if mode == Mode.SWIM and pos.y > meg_next:
			meg_next += rng.randf_range(Tune.MEG_EVERY[0], Tune.MEG_EVERY[1])
			if rng.randf() < meg_chance or not _meg_came:
				_meg_came = true
				meg = {"state": &"tell", "st": 0.0, "wave_y": 0.0, "hit": false, "x": rng.randf_range(-6.0, 6.0)}
				_emit(&"meg_tell", {})
		return
	meg.st = float(meg.st) + dt
	match meg.state:
		&"tell":
			if meg.st >= Tune.MEG_TELL:
				meg.state = &"wave"
				meg.st = 0.0
				meg.wave_y = pos.y - Tune.MEG_WAVE_START
				_emit(&"meg_wave", {})
		&"wave":
			var before := float(meg.wave_y)
			meg.wave_y = before + Tune.MEG_WAVE_SPEED * dt
			if not shark.is_empty() and before < float(shark.pos.y) and meg.wave_y >= float(shark.pos.y):
				shark.pos = Vector2(shark.pos) - Vector2(0, Tune.MEG_PUSH_SHARK)
				_go(shark, &"recover")
			if not meg.hit and meg.wave_y >= pos.y:
				meg.hit = true
				if mode == Mode.SWIM:
					if sprinting:
						ride_t = Tune.MEG_RIDE_TIME
						_emit(&"ride", {})
					else:
						stamina = maxf(0.0, stamina - Tune.MEG_SWAMP_STAMINA)
						stun_t = Tune.STUN_TIME
						_emit(&"swamped", {})
			if meg.wave_y > pos.y + 40.0:
				meg = {}


## How close the wave is, 0..1 (the window where swimming hard rides it), for the hint.
func meg_ride_window() -> bool:
	return not meg.is_empty() and meg.state == &"wave" and not meg.hit and pos.y - float(meg.wave_y) < 4.5


# --- Course ----------------------------------------------------------------------------------------------------

func _generate_to(y_to: float) -> void:
	while _gen_y < y_to:
		var prev_y := _gen_y
		var prev_r := 5.0 if islands.size() == 1 else float(islands[-1].r)
		var gap := Tune.FIRST_ISLAND if islands.size() == 1 else Tune.gap_at(prev_y)
		var y := prev_y + gap * rng.randf_range(0.9, 1.1)
		var lanes: Array = Tune.ISLAND_X.duplicate()
		if rng.randf() < 0.75:
			lanes.erase(_lane_of(_gen_x))
		var x := float(lanes[rng.randi_range(0, lanes.size() - 1)]) + rng.randf_range(-Tune.ISLAND_JITTER, Tune.ISLAND_JITTER)
		var r := rng.randf_range(Tune.ISLAND_RADIUS[0], Tune.ISLAND_RADIUS[1])
		var kinds := [&"sandbar", &"palm", &"lighthouse", &"raft"]
		var kind: StringName = kinds[rng.randi_range(0, kinds.size() - 1)]
		if islands.size() == 1:
			kind = &"palm"
		var isl := {"id": _id(), "x": x, "y": y, "r": r, "kind": kind, "visited": false}
		islands.append(isl)
		var had := items.size()
		_fill_gap(prev_y + prev_r + 7.0, y - r - 5.0, Vector2(x, y), r)
		_add_shells(prev_y + prev_r + 7.0, y - r - 5.0, Vector2(x, y), r, items.slice(had))
		_gen_y = y
		_gen_x = x


func _lane_of(x: float) -> float:
	var best_l := 0.0
	for l: float in Tune.ISLAND_X:
		if absf(x - l) < absf(x - best_l):
			best_l = l
	return best_l


func _fill_gap(y0: float, y1: float, isl: Vector2, isl_r: float) -> void:
	if y1 - y0 < 6.0:
		return
	var row := Tune.hazards_at(y0)
	var placed: Array[Vector2] = []
	_set_pieces(y0, y1, isl, isl_r, placed)
	var free_spot := func(min_d: float) -> Vector2:
		for _i in 12:
			var p := Vector2(rng.randf_range(-Tune.LANE_HALF + 1.5, Tune.LANE_HALF - 1.5), rng.randf_range(y0, y1))
			var ok := p.distance_to(isl) > isl_r + 4.0
			for q in placed:
				if p.distance_to(q) < min_d:
					ok = false
			if ok:
				placed.append(p)
				return p
		return Vector2.INF
	# Pickups
	var n := rng.randi_range(Tune.PICKUPS_PER_GAP[0], Tune.PICKUPS_PER_GAP[1])
	for _i in n:
		var p: Vector2 = free_spot.call(3.0)
		if p == Vector2.INF:
			continue
		items.append({"id": _id(), "kind": _pick_pickup(y0), "x": p.x, "y": p.y})
	# Currents (long strips)
	for _i in int(row[3]):
		var p: Vector2 = free_spot.call(6.0)
		if p == Vector2.INF:
			continue
		var length := rng.randf_range(Tune.CURRENT_LEN[0], Tune.CURRENT_LEN[1])
		if p.y + length > y1:
			continue
		items.append({"id": _id(), "kind": &"current", "x": clampf(p.x, -9.0, 9.0), "y": p.y, "len": length,
			"dir": 1.0 if rng.randf() < 0.55 else -1.0})
	for _i in int(row[2]):
		var p: Vector2 = free_spot.call(5.0)
		if p == Vector2.INF:
			continue
		items.append({"id": _id(), "kind": &"seaweed", "x": p.x, "y": p.y,
			"r": rng.randf_range(Tune.SEAWEED_RADIUS[0], Tune.SEAWEED_RADIUS[1])})
	for _i in int(row[1]):
		var p: Vector2 = free_spot.call(3.0)
		if p == Vector2.INF:
			continue
		items.append({"id": _id(), "kind": &"jelly", "x": p.x, "y": p.y, "x0": p.x, "ph": rng.randf() * TAU, "cool": 0.0})
	for _i in int(row[5]):
		_pattern(y0, y1, placed, isl, isl_r)
	for _i in int(row[4]):
		var p: Vector2 = free_spot.call(3.0)
		if p == Vector2.INF:
			continue
		items.append({"id": _id(), "kind": &"junk", "x": p.x, "y": p.y, "r": Tune.BL_JUNK_RADIUS, "flying": false,
			"vx": 0.0, "vy": 0.0, "wobble": 0.0, "travel": 0.0, "log": rng.randf() < 0.5, "hit": false})


## The gap's set pieces, placed first so the loose items keep clear of them. Each takes a band of the swim.
func _set_pieces(y0: float, y1: float, isl: Vector2, isl_r: float, placed: Array[Vector2]) -> void:
	var row := Tune.set_pieces_at(y0)
	var bands: Array[Vector2] = []
	y0 = maxf(y0, Tune.SET_PIECES_FROM)
	var take := func(depth: float) -> float:
		for _i in 14:
			var y := rng.randf_range(y0 + 3.0, y1 - depth - 4.0)
			if y1 - depth - 4.0 <= y0 + 3.0:
				return INF
			if y + depth > isl.y - isl_r - 6.0 and y < isl.y + isl_r:
				continue
			var ok := true
			for b in bands:
				if y < b.y + 5.0 and y + depth > b.x - 5.0:
					ok = false
			if ok:
				bands.append(Vector2(y, y + depth))
				return y
		return INF
	var kinds: Array[String] = []
	for _i in int(row[2]):
		kinds.append("rope")
	for _i in int(row[1]):
		kinds.append("boat")
	for _i in int(row[3]):
		kinds.append("whirl")
	for _i in int(row[4]):
		kinds.append("rip")
	for k in kinds:
		match k:
			"boat":
				var y: float = take.call(4.0)
				if y != INF:
					_add_boat(y + 2.0)
			"rope":
				_rope_piece(y0, take, placed)
			"whirl":
				var r := rng.randf_range(Tune.WHIRL_RADIUS[0], Tune.WHIRL_RADIUS[1])
				var y: float = take.call(r * 2.0 + 2.0)
				if y == INF:
					continue
				var c := Vector2(rng.randf_range(-Tune.LANE_HALF + r * 0.6, Tune.LANE_HALF - r * 0.6), y + r + 1.0)
				items.append({"id": _id(), "kind": &"whirl", "x": c.x, "y": c.y, "r": r, "cool": 0.0,
					"spin": 1.0 if rng.randf() < 0.5 else -1.0})
				for i in 8:
					placed.append(c + Vector2.from_angle(i * TAU / 8.0) * r * 0.7)
				placed.append(c)
			"rip":
				var length := rng.randf_range(Tune.RIP_LEN[0], Tune.RIP_LEN[1])
				var y: float = take.call(length)
				if y == INF:
					continue
				var dir := 1.0 if rng.randf() < 0.5 else -1.0
				items.append({"id": _id(), "kind": &"rip", "x": 0.0, "y": y, "len": length, "dir": dir})
				# A couple of jellies wait on the side it sweeps you to.
				for i in 2:
					var jp := Vector2(dir * rng.randf_range(Tune.LANE_HALF - 4.0, Tune.LANE_HALF - 1.0), y + length * (0.35 + 0.4 * i))
					items.append({"id": _id(), "kind": &"jelly", "x": jp.x, "y": jp.y, "x0": jp.x, "ph": 0.0, "cool": 0.0, "still": true})
					placed.append(jp)


func _add_boat(y: float) -> void:
	var dir := 1.0 if rng.randf() < 0.5 else -1.0
	items.append({"id": _id(), "kind": &"boat", "x": -dir * Tune.BOAT_START_X, "y": y, "dir": dir,
		"state": &"idle", "st": 0.0, "wait": 0.0, "hit": false, "color": rng.randi_range(0, 3)})


func _rope(y: float, gaps: Array, placed: Array[Vector2]) -> void:
	items.append({"id": _id(), "kind": &"rope", "x": 0.0, "y": y, "gaps": gaps})
	var x := -Tune.LANE_HALF
	while x <= Tune.LANE_HALF:
		placed.append(Vector2(x, y))
		x += 1.5


func _gap_x(margin := 2.5) -> float:
	return rng.randf_range(-Tune.LANE_HALF + margin, Tune.LANE_HALF - margin)


## One buoy-line set piece. Which kinds can come up grows with distance.
func _rope_piece(y0: float, take: Callable, placed: Array[Vector2]) -> void:
	var half := Tune.ROPE_GAP * 0.5
	var pick := [0, 1]
	if y0 >= Tune.NETS_FROM:
		pick.append(2)
	if y0 >= Tune.CHANNEL_FROM:
		pick.append(3)
	if y0 >= 900.0:
		pick.append(4)
	var k: int = pick[rng.randi_range(0, pick.size() - 1)]
	match k:
		0:  # One line, one gap.
			var y: float = take.call(2.0)
			if y != INF:
				_rope(y + 1.0, [[_gap_x(), half]], placed)
		1:  # Two lines, gaps on opposite sides: a zigzag.
			var y: float = take.call(10.0)
			if y == INF:
				return
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			_rope(y + 1.0, [[side * rng.randf_range(5.0, Tune.LANE_HALF - 2.5), half]], placed)
			_rope(y + 9.0, [[-side * rng.randf_range(5.0, Tune.LANE_HALF - 2.5), half]], placed)
		2:  # Two gaps, but one hides a net just past the line.
			var y: float = take.call(5.0)
			if y == INF:
				return
			var a := rng.randf_range(-Tune.LANE_HALF + 2.5, -2.5)
			var b := rng.randf_range(2.5, Tune.LANE_HALF - 2.5)
			_rope(y + 1.0, [[a, half], [b, half]], placed)
			var nx := a if rng.randf() < 0.5 else b
			items.append({"id": _id(), "kind": &"net", "x": nx, "y": y + 1.0 + Tune.NET_SIZE.y * 0.5 + 0.2,
				"w": Tune.NET_SIZE.x, "h": Tune.NET_SIZE.y, "torn": false})
		3:  # A channel: through the gap, then a corridor of ropes with a net in it to slip past.
			var length := rng.randf_range(Tune.CHANNEL_LEN[0], Tune.CHANNEL_LEN[1])
			var y: float = take.call(length + 2.0)
			if y == INF:
				return
			var cx := _gap_x(Tune.CHANNEL_HALF + 2.0)
			var cw := Tune.CHANNEL_HALF
			_rope(y + 1.0, [[cx, cw]], placed)
			for sx in [-1.0, 1.0]:
				items.append({"id": _id(), "kind": &"wall", "x": cx + sx * cw, "y": y + 1.0, "len": length})
				var py := y + 1.0
				while py < y + 1.0 + length:
					placed.append(Vector2(cx + sx * cw, py))
					py += 1.5
			var nside := 1.0 if rng.randf() < 0.5 else -1.0
			items.append({"id": _id(), "kind": &"net", "x": cx + nside * cw * 0.5, "y": y + 1.0 + length * 0.55,
				"w": cw, "h": 2.6, "torn": false})
			for i in 3:
				var p := Vector2(cx - nside * cw * 0.45, y + 3.0 + i * 2.0)
				items.append({"id": _id(), "kind": &"nut", "x": p.x, "y": p.y})
		4:  # Thread the gap, and a boat comes straight after it.
			var y: float = take.call(9.0)
			if y == INF:
				return
			_rope(y + 1.0, [[_gap_x(), half]], placed)
			_add_boat(y + 7.0)


## Shells on the risky line of what's already in the gap, and trails that lead away from the next island.
func _add_shells(y0: float, y1: float, isl: Vector2, isl_r: float, made: Array[Dictionary]) -> void:
	var spots: Array[Vector2] = []
	for it in made:
		var c := Vector2(it.x, it.y)
		match it.kind:
			&"rope":
				var gap: Array = it.gaps[0]
				var net := {}
				for n in made:
					if n.kind == &"net" and float(n.y) > c.y and float(n.y) - c.y < 4.0:
						for g: Array in it.gaps:
							if absf(float(g[0]) - float(n.x)) < 1.0:
								gap = g
								net = n
				for i in Tune.SHELL_ROPE:
					spots.append(Vector2(gap[0], c.y + (i - 1) * 1.6))
				if not net.is_empty():
					for i in Tune.SHELL_NET:
						spots.append(Vector2(float(net.x) + (i - 1) * 1.5, float(net.y) + 1.0))
			&"whirl":
				var a := _shell_rng.randf() * TAU
				for i in Tune.SHELL_WHIRL:
					spots.append(c + Vector2.from_angle(a + i * 0.55) * float(it.r) * 0.65)
			&"boat":
				if _shell_rng.randf() < Tune.SHELL_BOAT_CHANCE:
					var x := _shell_rng.randf_range(-Tune.LANE_HALF + 2.0, Tune.LANE_HALF - 2.0 - Tune.SHELL_BOAT * 1.7)
					for i in Tune.SHELL_BOAT:
						spots.append(Vector2(x + i * 1.7, c.y))
	for _i in maxi(1, floori((y1 - y0) / Tune.SHELL_TRAIL_EVERY)):
		var side := -signf(isl.x) if absf(isl.x) > 3.0 else (1.0 if _shell_rng.randf() < 0.5 else -1.0)
		var at := Vector2(side * _shell_rng.randf_range(4.0, 9.5), _shell_rng.randf_range(y0, maxf(y0, y1 - Tune.SHELL_TRAIL * Tune.SHELL_TRAIL_STEP)))
		var bend := _shell_rng.randf_range(-2.0, 2.0)
		for i in Tune.SHELL_TRAIL:
			var p := at + Vector2(sin(i * 0.6) * bend, i * Tune.SHELL_TRAIL_STEP)
			if not made.any(func(it: Dictionary) -> bool: return _in_the_way(it, p)):
				spots.append(p)
	var put: Array[Vector2] = []
	for p in spots:
		if absf(p.x) > Tune.LANE_HALF - 0.6 or p.y < y0 or p.distance_to(isl) < isl_r + 2.0 \
				or put.any(func(q: Vector2) -> bool: return p.distance_to(q) < 1.2):
			continue
		put.append(p)
		items.append({"id": _id(), "kind": &"shell", "x": p.x, "y": p.y})


## Whether something in the water already has this spot (a trail leaves it out).
func _in_the_way(it: Dictionary, p: Vector2) -> bool:
	match it.kind:
		&"rope":
			return absf(p.y - float(it.y)) < 1.5
		&"wall":
			return p.y > float(it.y) - 1.0 and p.y < float(it.y) + float(it.len) + 1.0
		&"net":
			return _in_net(it, p)
		&"whirl":
			return p.distance_to(Vector2(it.x, it.y)) < float(it.r)
		&"rip", &"current":
			return false
	return p.distance_to(Vector2(it.x, it.y)) < 1.8


## A set piece somewhere in the gap. Reserves its rows so the loose items keep clear of it.
func _pattern(y0: float, y1: float, placed: Array[Vector2], isl: Vector2, isl_r: float) -> void:
	var y := rng.randf_range(y0 + 4.0, y1 - 8.0)
	if Vector2(isl.x, y).distance_to(isl) < isl_r + 8.0:
		return
	for q in placed:
		if absf(q.y - y) < 4.0:
			return
	var kind := rng.randi_range(0, 2) if y > 60.0 else 1
	match kind:
		0:  # A wall of jellyfish across the lane with one gap to thread.
			var gap_x := rng.randf_range(-Tune.LANE_HALF + 3.0, Tune.LANE_HALF - 3.0)
			var x := -Tune.LANE_HALF + 1.0
			while x < Tune.LANE_HALF - 0.5:
				if absf(x - gap_x) > 2.2:
					items.append({"id": _id(), "kind": &"jelly", "x": x, "y": y, "x0": x, "ph": 0.0, "cool": 0.0, "still": true})
					placed.append(Vector2(x, y))
				x += 2.1
		1:  # A coconut trail that curves across the water (often toward a jelly or the shark's side).
			var x0 := rng.randf_range(-8.0, 8.0)
			var bend := rng.randf_range(-6.0, 6.0)
			for i in 6:
				var k := i / 5.0
				var p := Vector2(clampf(x0 + bend * k * k, -Tune.LANE_HALF + 1.0, Tune.LANE_HALF - 1.0), y + i * 2.6)
				items.append({"id": _id(), "kind": &"nut", "x": p.x, "y": p.y})
				placed.append(p)
			var end := Vector2(clampf(x0 + bend, -Tune.LANE_HALF + 1.0, Tune.LANE_HALF - 1.0), y + 17.0)
			if end.y < y1:
				items.append({"id": _id(), "kind": &"jelly", "x": end.x, "y": end.y, "x0": end.x, "ph": 0.0, "cool": 0.0})
				placed.append(end)
		2:  # A slalom: jellies left, right, left down the middle.
			var cx := rng.randf_range(-5.0, 5.0)
			for i in 4:
				var p := Vector2(cx + (2.4 if i % 2 == 0 else -2.4), y + i * 5.0)
				items.append({"id": _id(), "kind": &"jelly", "x": p.x, "y": p.y, "x0": p.x, "ph": float(i), "cool": 0.0})
				placed.append(p)


func _pick_pickup(y: float) -> StringName:
	var total := 0.0
	for k: StringName in Tune.PICKUPS:
		if y >= float(Tune.PICKUPS[k].from):
			total += float(Tune.PICKUPS[k].weight)
	var roll := rng.randf() * total
	for k: StringName in Tune.PICKUPS:
		if y >= float(Tune.PICKUPS[k].from):
			roll -= float(Tune.PICKUPS[k].weight)
			if roll <= 0.0:
				return k
	return &"coconut"


func _prune() -> void:
	var cut := dist - Tune.BACK_MAX - 25.0
	for it in items.duplicate():
		if float(it.y) + float(it.get("len", 0.0)) < cut:
			items.erase(it)
	while islands.size() > 2 and float(islands[0].y) < cut - 20.0 and islands[0] != rest_island:
		islands.remove_at(0)
	for s in sharks.duplicate():
		if s != shark and Vector2(s.pos).distance_to(pos) > 45.0:
			sharks.erase(s)


func next_island() -> Dictionary:
	for isl in islands:
		if float(isl.y) > pos.y and not isl.visited:
			return isl
	return {}


func _id() -> int:
	_next_id += 1
	return _next_id


func _emit(kind: StringName, data: Dictionary) -> void:
	data.kind = kind
	events.append(data)
