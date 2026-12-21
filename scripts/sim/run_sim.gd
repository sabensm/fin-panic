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

var dash_t := 0.0
var sprinting := false
var stun_t := 0.0
var surf_t := 0.0
var ride_t := 0.0
var safe_t := 0.0  ## after an inner tube pops: a moment nobody can bite
var has_tube := false
var tangled := false
var on_current := 0.0  ## push this frame (for the view)
var net_t := 0.0  ## caught in a net: time left before you wriggle out (a dash tears free at once)
var net_id := -1
var pressed := false  ## pressed against a buoy line this frame (the shark closes in)
var kick := Vector2.ZERO  ## a shove that fades: a boat hit, a whirlpool spin-out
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

var _next_id := 1
var _gen_y := 0.0  ## y of the last island generated
var _gen_x := 0.0
var _ink_spot := Vector2.ZERO
var _ink_t := 0.0


func _init(seed_value: int = 0, best_before: float = 0.0) -> void:
	rng.seed = seed_value if seed_value != 0 else randi()
	best = best_before
	var beach := {"id": _id(), "x": 0.0, "y": -6.0, "r": 5.0, "kind": &"beach", "visited": true}
	islands.append(beach)
	rest_island = beach
	pos = Vector2(0.0, beach.y + beach.r - 0.3)
	_gen_y = beach.y
	_gen_x = 0.0
	meg_next = Tune.MEG_FROM + rng.randf_range(0.0, Tune.MEG_EVERY[1])
	_generate_to(pos.y + 220.0)
	next_type = _pick_shark()


## input: {steer_x: float (absolute target x), dash: bool (this frame), sprint: bool (held), leave: bool}
func step(dt: float, input: Dictionary) -> void:
	t += dt
	target_x = clampf(float(input.get("steer_x", target_x)), -Tune.LANE_HALF, Tune.LANE_HALF)
	match mode:
		Mode.REST:
			_step_rest(dt, input)
		Mode.SWIM:
			_step_swim(dt, input)
		Mode.CAUGHT:
			pass
	_step_sharks(dt)
	_step_items(dt)
	_step_meg(dt)
	_generate_to(pos.y + 220.0)
	_prune()


func speed_now() -> float:
	return vel.y


func is_tired() -> bool:
	return stamina <= 0.0


func can_dash() -> bool:
	return mode == Mode.SWIM and stamina > 0.0 and dash_t <= 0.0


# --- Swimmer ---------------------------------------------------------------------------------------------------

func _step_rest(dt: float, input: Dictionary) -> void:
	vel = Vector2.ZERO
	stamina = minf(1.0, stamina + dt / Tune.REST_REFILL)
	dash_t = 0.0
	stun_t = 0.0
	if input.get("leave", false):
		var isl := rest_island
		var dx := clampf(pos.x - float(isl.x), -float(isl.r) * 0.6, float(isl.r) * 0.6)
		var r := float(isl.r)
		pos = Vector2(float(isl.x) + dx, float(isl.y) + sqrt(maxf(r * r - dx * dx, 0.0)) + 0.7)
		target_x = pos.x
		mode = Mode.SWIM
		breather = Tune.breather_at(pos.y) if shark.is_empty() else 0.0
		if isl.kind == &"beach":
			breather = Tune.FIRST_BREATHER
		_emit(&"push_off", {"x": pos.x, "y": pos.y})


func _step_swim(dt: float, input: Dictionary) -> void:
	dash_t = maxf(0.0, dash_t - dt)
	stun_t = maxf(0.0, stun_t - dt)
	surf_t = maxf(0.0, surf_t - dt)
	ride_t = maxf(0.0, ride_t - dt)
	safe_t = maxf(0.0, safe_t - dt)
	spin_t = maxf(0.0, spin_t - dt)
	if net_t > 0.0:
		net_t -= dt
		if net_t <= 0.0:
			_free_net()
	if input.get("dash", false) and can_dash():
		stamina = maxf(0.0, stamina - Tune.DASH_COST)
		dash_t = Tune.DASH_TIME
		if net_t > 0.0:
			_free_net()
		if not shark.is_empty():
			shark.stalk = minf(9.0, float(shark.stalk) + Tune.DASH_GAIN)
		_emit(&"dash", {"x": pos.x, "y": pos.y})
	sprinting = bool(input.get("sprint", false)) and stamina > 0.0 and surf_t <= 0.0
	var free := surf_t > 0.0 or ride_t > 0.0
	if not free:
		var drain := dt / Tune.STAMINA_SECONDS
		if sprinting:
			drain *= Tune.SPRINT_DRAIN
		var was := stamina
		stamina = maxf(0.0, stamina - drain)
		if was > 0.0 and stamina <= 0.0:
			_emit(&"tired", {})
	var mult := 1.0
	if stamina <= 0.0 and not free:
		mult = Tune.TIRED_SPEED_MULT
	if dash_t > 0.0:
		mult = maxf(mult, Tune.DASH_MULT)
	if sprinting:
		mult = maxf(mult, Tune.SPRINT_MULT)
	if surf_t > 0.0:
		mult = maxf(mult, Tune.SURF_MULT)
	if ride_t > 0.0:
		mult = maxf(mult, Tune.MEG_RIDE_MULT)
	tangled = _in_seaweed(pos) and surf_t <= 0.0 and ride_t <= 0.0
	if tangled:
		mult *= Tune.SEAWEED_MULT
	if stun_t > 0.0:
		mult *= Tune.STUN_MULT
	if net_t > 0.0:
		mult *= Tune.NET_MULT
	on_current = _current_push(pos) if surf_t <= 0.0 else 0.0
	var vy := Tune.SWIM_SPEED * mult + on_current
	var side_cap := Tune.SIDE_SPEED * (0.5 if stun_t > 0.0 else 1.0) * (0.6 if tangled else 1.0) * (0.15 if net_t > 0.0 else 1.0)
	var want := clampf((target_x - pos.x) * Tune.SIDE_FOLLOW, -side_cap, side_cap)
	var vx := move_toward(vel.x, want, 60.0 * dt)
	vel = Vector2(vx, vy)
	water_push = _water_push(pos, true) if surf_t <= 0.0 and ride_t <= 0.0 and net_t <= 0.0 else Vector2.ZERO
	kick = kick.move_toward(Vector2.ZERO, 14.0 * dt)
	var old := pos
	pos += (vel + water_push + kick) * dt
	pos.x = clampf(pos.x, -Tune.LANE_HALF, Tune.LANE_HALF)
	_ropes(old)
	_nets_and_whirls()
	if pos.y > dist:
		dist = pos.y
	if best > 0.0 and not passed_best and dist > best:
		passed_best = true
		_emit(&"new_best", {"y": best})
	# Islands
	for isl in islands:
		if isl == rest_island:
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
	dash_t = 0.0
	surf_t = 0.0
	ride_t = 0.0
	if not isl.visited:
		isl.visited = true
		islands_reached += 1
	_emit(&"island", {"id": isl.id, "count": islands_reached})
	if not shark.is_empty():
		_go(shark, &"sulk")
		_emit(&"shark_gives_up", {"type": shark.type})
		shark = {}
	next_type = _pick_shark()
	_emit(&"next_shark", {"type": next_type})


# --- Sharks ----------------------------------------------------------------------------------------------------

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
	var s := {
		"id": _id(), "type": type, "state": &"rise", "st": 0.0,
		"pos": Vector2(clampf(pos.x + side * rng.randf_range(1.5, 4.0), -Tune.LANE_HALF, Tune.LANE_HALF), pos.y - Tune.SHARK_SPAWN_BEHIND)
			if pos.y > 25.0 else Vector2(clampf(pos.x + side * 9.0, -Tune.LANE_HALF - 2.0, Tune.LANE_HALF + 2.0), pos.y + 1.0),
		"head": Vector2(0, 1), "speed": 0.0, "stalk": Tune.STALK_DIST,
		"attack": _attack_gap(), "legs": 0, "aim": Vector2.ZERO, "from": Vector2.ZERO, "side": side,
		"junk": -1, "travel": 0.0, "warn": 0.0, "warn_from": Vector2.ZERO, "warn_dir": Vector2.ZERO, "fin": 1.0, "bulge": 0.0, "flash": 0.0, "wiggle": 0.0, "gulped": false,
	}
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
			continue
		_step_shark(s, dt, m)
		if s == shark and mode == Mode.SWIM:
			_check_bite(s)


func _step_shark(s: Dictionary, dt: float, m: float) -> void:
	var p: Vector2 = s.pos
	var me := pos
	# The gap: it creeps in while you just swim, faster when you're tired; dashes, dodges and pickups win it back.
	if s == shark and mode == Mode.SWIM and s.state != &"rise":
		var close := Tune.STALK_TIRED_CLOSE if is_tired() else Tune.CREEP
		if surf_t > 0.0 or ride_t > 0.0:
			close = -2.0
		if _ink_t > 0.0:
			close = 0.0
		elif pressed or net_t > 0.0:
			close += Tune.ROPE_STUCK_CLOSE
		s.stalk = clampf(float(s.stalk) - close * dt, 0.0, 9.0)
	if s.state in [&"gw_tell", &"gw_lunge", &"hh_pause", &"hh_leg", &"tg_face", &"tg_charge", &"bl_charge", &"bl_tell"]:
		s.closest = minf(float(s.get("closest", 99.0)), _mouth(s).distance_to(me))
	_warn(s, me)
	match s.state:
		&"rise":
			s.fin = minf(1.0, float(s.st) / Tune.SHARK_RISE_TIME)
			_swim_to(s, me + Vector2(0, -Tune.STALK_DIST - 3.0), Tune.SWIM_SPEED * 0.9, dt, 4.0)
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
			var stalk_pt := me + Vector2(0, -float(s.stalk))
			var top := Tune.SWIM_SPEED * Tune.SHARK_CRUISE * m
			_swim_to(s, stalk_pt, top, dt, 5.0, (me - p).normalized())
			if mode != Mode.SWIM:
				return
			s.attack = float(s.attack) - dt
			if s.attack <= 0.0 and p.distance_to(stalk_pt) < 5.5 and not is_tired():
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
			_swim_to(s, me + Vector2(0, -float(s.stalk)), Tune.SWIM_SPEED * 1.1 * m, dt, 5.0, (me - p).normalized())
			if s.st >= Tune.GW_TELL:
				var lead := me + Vector2(0.0, Tune.SWIM_SPEED * 0.35)
				var d := (lead - p)
				s.aim = d.normalized()
				s.head = s.aim
				s.travel = clampf(d.length() + 3.0, 6.0, Tune.GW_LUNGE_DIST + 3.0)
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
			if s.st < 0.05:
				pass
			var d2: Vector2 = Vector2(s.aim) - p
			s.head = Vector2(s.head).slerp(d2.normalized(), minf(1.0, dt * 10.0))
			_swim_to(s, p + Vector2(0, 1), Tune.SWIM_SPEED * 0.6, dt, 2.0, Vector2(s.head))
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
			var wp := Vector2(clampf(me.x + side * Tune.TG_WIDE_X, -Tune.LANE_HALF - 2.0, Tune.LANE_HALF + 2.0), me.y + 1.0)
			if p.y > me.y - 2.0:
				wp = Vector2(me.x + side * 2.0, me.y + Tune.TG_AHEAD)
			_swim_to(s, wp, Tune.TG_PASS_SPEED * m, dt, 6.0)
			if p.y >= me.y + Tune.TG_AHEAD - 1.0 or s.st > 3.5:
				_go(s, &"tg_face")
		&"tg_face":
			s.flash = 0.2
			var want := (me - p).normalized()
			s.head = Vector2(s.head).slerp(want, minf(1.0, dt * 8.0))
			s.pos = p + Vector2(0, Tune.SWIM_SPEED * 0.3 * dt)
			s.speed = 0.0
			if s.st >= Tune.TG_FACE:
				_go(s, &"tg_charge")
				_emit(&"lunge", {"type": s.type, "x": p.x, "y": p.y})
		&"tg_charge":
			var want2 := (me - p).normalized()
			var h: Vector2 = s.head
			var ang := h.angle_to(want2)
			if p.y > me.y:  # only steers while it's still ahead of you
				h = h.rotated(clampf(ang, -Tune.TG_TURN * dt, Tune.TG_TURN * dt))
			s.head = h
			s.speed = Tune.TG_CHARGE_SPEED * m
			s.pos = p + h * float(s.speed) * dt
			if s.st >= Tune.TG_CHARGE_TIME or p.y < me.y - 3.0:
				_miss(s)
		# Bull
		&"bl_lineup":
			var j := _item(int(s.junk))
			if j.is_empty():
				_go(s, &"recover")
				return
			var jp := Vector2(j.x, j.y)
			var dirj := (me + Vector2(0, Tune.SWIM_SPEED * 0.8) - jp).normalized()
			j.wobble = 1.0
			# The junk drifts along with you a little, so the bull's line stays on you.
			j.y = float(j.y) + Tune.SWIM_SPEED * 0.55 * dt
			_swim_to(s, jp - dirj * 1.6, Tune.SWIM_SPEED * 1.8 * m, dt, 8.0, dirj)
			if s.st >= Tune.BL_LINEUP:
				j.wobble = 0.0
				j.flying = true
				j.vx = dirj.x * Tune.BL_JUNK_SPEED * m
				j.vy = dirj.y * Tune.BL_JUNK_SPEED * m
				j.travel = 18.0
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
			_swim_to(s, me + Vector2(0, -float(s.stalk)), Tune.SWIM_SPEED * 1.1 * m, dt, 5.0, (me - p).normalized())
			if s.st >= Tune.GW_TELL:
				var d5 := me + Vector2(0, Tune.SWIM_SPEED * 0.3) - p
				s.aim = d5.normalized()
				s.travel = clampf(d5.length() + 2.0, 4.0, Tune.BL_CHARGE_DIST + 2.0)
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
			dir = me + Vector2(0.0, Tune.SWIM_SPEED * 0.35) - p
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
				dir = me + Vector2(0.0, Tune.SWIM_SPEED * 0.8) - from
	s.warn = clampf(k, 0.0, 1.0)
	s.warn_from = from
	s.warn_dir = dir


func _miss(s: Dictionary) -> void:
	_go(s, &"recover")
	s.stalk = minf(9.0, float(s.stalk) + Tune.DODGE_GAIN)
	var near := float(s.get("closest", 99.0))
	_emit(&"miss", {"type": s.type, "x": Vector2(s.pos).x, "y": Vector2(s.pos).y})
	if near < Tune.CLOSE_CALL and mode == Mode.SWIM:
		_emit(&"close_call", {"x": pos.x, "y": pos.y})


func _start_attack(s: Dictionary) -> void:
	s.closest = 99.0
	match s.type:
		&"great_white":
			_go(s, &"gw_tell")
			_emit(&"tell", {"type": s.type})
		&"hammerhead":
			s.legs = Tune.HH_LEGS
			_hh_plan(s)
			_go(s, &"hh_pause")
			_emit(&"tell", {"type": s.type})
		&"tiger":
			s.side = -1.0 if pos.x > 0.0 else 1.0
			if absf(pos.x) < 4.0:
				s.side = -1.0 if rng.randf() < 0.5 else 1.0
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


## Picks where the hammerhead's next sweep goes: across your lane, past you.
func _hh_plan(s: Dictionary) -> void:
	var p: Vector2 = s.pos
	var side := -signf(p.x - pos.x)
	if side == 0.0:
		side = 1.0
	var lead := Tune.SWIM_SPEED * (Tune.HH_PAUSE + 0.45)
	var aim := Vector2(clampf(pos.x + side * Tune.HH_OVERSHOOT, -Tune.LANE_HALF - 1.0, Tune.LANE_HALF + 1.0), pos.y + lead)
	if aim.y < p.y + 1.0:
		aim.y = p.y + 1.0
	s.aim = aim


func _bull_junk(s: Dictionary) -> Dictionary:
	var best_j: Dictionary = {}
	var best_d := 9.0
	for it in items:
		if it.kind != &"junk" or it.flying:
			continue
		var d := Vector2(it.x, it.y).distance_to(s.pos)
		if d < best_d and float(it.y) < pos.y + 4.0:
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
	var d := goal - p
	var want_speed := minf(top, d.length() * accel)
	var dir := d.normalized() if d.length() > 0.001 else Vector2(s.head)
	s.speed = move_toward(float(s.speed), want_speed, 30.0 * dt)
	s.pos = p + dir * float(s.speed) * dt
	var h := face if face != Vector2.ZERO else (dir if float(s.speed) > 0.3 else Vector2(s.head))
	s.head = Vector2(s.head).slerp(h, minf(1.0, dt * 6.0)).normalized()


func _mouth(s: Dictionary) -> Vector2:
	return Vector2(s.pos) + Vector2(s.head) * (1.5 if s.type == &"hammerhead" else 1.35)


func _check_bite(s: Dictionary) -> void:
	if safe_t > 0.0:
		return
	if s.state in [&"rise", &"recover", &"tg_wide", &"sulk", &"leave", &"bounced", &"gulp", &"hh_pause", &"bl_lineup", &"bl_ram"]:
		return
	# The one rule: a shark only bites with its special move, or once you're too tired to keep ahead of it.
	if s.state == &"chase" and (float(s.stalk) > Tune.CHASE_BITE or Vector2(s.pos).y > pos.y):
		return
	var r := Tune.BITE_RADIUS + (Tune.HH_HEAD_RADIUS - 0.6 if s.type == &"hammerhead" else 0.0)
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
			&"coconut", &"tube", &"ink", &"surfboard", &"nut":
				if mode == Mode.SWIM and Vector2(it.x, it.y).distance_to(pos) < Tune.PICKUP_RADIUS + Tune.SWIMMER_RADIUS:
					_pickup(it)


func _pickup(it: Dictionary) -> void:
	items.erase(it)
	match it.kind:
		&"coconut":
			stamina = minf(1.0, stamina + Tune.COCONUT)
		&"nut":
			stamina = minf(1.0, stamina + Tune.TRAIL_COCONUT)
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
					f += g * (0.3 if dash_t > 0.0 else 1.0)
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
			var front := y - rr
			if old.y <= front + 0.02 and pos.y > front:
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
				# from to slip behind it, or dash to beat it across.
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
					stun_t = Tune.STUN_TIME * 1.4
					stamina = maxf(0.0, stamina - Tune.BOAT_HIT_STAMINA)
					_emit(&"boat_hit", {"x": pos.x, "y": pos.y})
				kick = Vector2(float(it.dir) * Tune.BOAT_SHOVE * 3.0, -1.5)
			if (float(it.x) * float(it.dir)) > Tune.BOAT_START_X + Tune.BOAT_SPEED * Tune.WAKE_LIFE:
				it.state = &"gone"


func ink_active() -> bool:
	return _ink_t > 0.0


func ink_spot() -> Vector2:
	return _ink_spot


# --- Megalodon -------------------------------------------------------------------------------------------------

func _step_meg(dt: float) -> void:
	if meg.is_empty():
		if mode == Mode.SWIM and pos.y > meg_next:
			meg_next += rng.randf_range(Tune.MEG_EVERY[0], Tune.MEG_EVERY[1])
			if rng.randf() < meg_chance:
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
					if dash_t > 0.0 or sprinting:
						ride_t = Tune.MEG_RIDE_TIME
						_emit(&"ride", {})
					else:
						stamina = maxf(0.0, stamina - Tune.MEG_SWAMP_STAMINA)
						stun_t = Tune.STUN_TIME
						_emit(&"swamped", {})
			if meg.wave_y > pos.y + 40.0:
				meg = {}


## How close the wave is, 0..1 (the window where a dash rides it), for the hint.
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
		_fill_gap(prev_y + prev_r + 7.0, y - r - 5.0, Vector2(x, y), r)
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
	var cut := pos.y - 40.0
	for it in items.duplicate():
		if float(it.y) + float(it.get("len", 0.0)) < cut:
			items.erase(it)
	while islands.size() > 2 and float(islands[0].y) < cut - 20.0 and islands[0] != rest_island:
		islands.remove_at(0)
	for s in sharks.duplicate():
		if s != shark and float(s.pos.y) < pos.y - 45.0:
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
