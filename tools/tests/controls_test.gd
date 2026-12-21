extends SceneTree
## Hold to swim, and the swimming under it: the thumb sets the heading, small moves make small turns, nothing
## moves the swimmer a preset distance, every shark can be dodged by turning, and watching the shark beats playing blind.
##   tools/run_headless.sh 60 --path . --script res://tools/tests/controls_test.gd

const DT := 1.0 / 60.0
var fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func open_water(sd := 5) -> RunSim:
	var s := RunSim.new(sd)
	s.meg_next = 1e9
	s.step(DT, {"leave": true})
	s.pos.y = 40.0
	s.dist = 40.0
	s.breather = 1e9
	return s


func clear(s: RunSim) -> void:
	s.items = s.items.filter(func(i: Dictionary) -> bool: return i.kind == &"junk")
	s.islands = s.islands.slice(0, 1)


func swim(s: RunSim, input: Dictionary, secs: float) -> void:
	for f in roundi(secs / DT):
		clear(s)
		s.step(DT, input)


func _init() -> void:
	_thumb()
	_swimming()
	_dodging()
	_strategy()
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)


func _thumb() -> void:
	var t := Thumb.new()
	t.press(Vector2(300, 900))
	check(t.aim() == 0.0 and t.effort() == 0.0, "a thumb just put down swims easily, straight ahead")
	var last := 0.0
	var smooth := true
	for x in range(5, 120, 5):
		t.move(Vector2(300 + x, 900))
		smooth = smooth and t.aim() > last and t.aim() - last < 0.13
		last = t.aim()
	check(smooth, "the aim follows the thumb with no steps")
	t.press(Vector2(300, 900))
	t.move(Vector2(300, 700))
	check(t.effort() == 1.0, "pushed up: flat out")
	t.press(Vector2(300, 900))
	t.move(Vector2(500, 900))
	check(t.effort() == 1.0, "and pushed sideways too")
	t.move(Vector2(700, 900))
	t.move(Vector2(640, 900))
	var a := t.aim()
	t.move(Vector2(560, 900))
	check(t.aim() < a, "after a long drag, coming back answers at once")
	var worst := 0.0
	for i in 72:
		var a_to := -PI + TAU * i / 72.0
		t.press(Vector2(360, 800))
		t.move(Vector2(360, 800) + Vector2(sin(a_to), -cos(a_to)) * 150.0)
		worst = maxf(worst, absf(wrapf(t.aim() - a_to, -PI, PI)))
	check(worst < 0.01, "pushed out, it points exactly where the thumb went, all the way round")
	t.lift()
	check(t.effort() == 0.0, "lifted: no effort")


func _swimming() -> void:
	var s := open_water()
	swim(s, {"aim": 0.5, "swim": true}, 1.0)
	check(absf(s.heading - 0.5) < 0.02, "they face where the thumb points")
	check(absf(atan2(s.vel.x, s.vel.y) - s.heading) < 0.02, "and swim the way they face")
	s = open_water()
	swim(s, {"aim": 0.1, "swim": true}, 1.0)
	var small := s.pos.x
	s = open_water()
	swim(s, {"aim": 0.8, "swim": true}, 1.0)
	check(small > 0.3 and small < 0.8 and s.pos.x > 3.0, "small turn %.1f m, big turn %.1f m in a second" % [small, s.pos.x])
	var fast := open_water()
	var easy := open_water()
	swim(fast, {"aim": 0.0, "swim": true, "effort": 1.0}, 3.0)
	swim(easy, {"aim": 0.0, "swim": true}, 3.0)
	check(fast.pos.y > easy.pos.y + 8.0 and fast.stamina < easy.stamina - 0.15, "flat out is faster and costs more")
	s = open_water()
	s.stamina = 0.5
	swim(s, {"swim": false}, 0.6)
	check(s.speed > 2.5, "lifting glides (%.1f m/s after 0.6 s)" % s.speed)
	swim(s, {"swim": false}, 3.0)
	check(s.speed < 0.6 and s.stamina > 0.65, "then floats and gets breath back")
	s = open_water()
	swim(s, {"aim": PI, "swim": true}, 2.0)
	check(s.pos.y < 40.0 - 8.0 and s.dist >= 40.0, "they can swim straight back (%.1f m), the score stays" % (40.0 - s.pos.y))
	swim(s, {"aim": PI, "swim": true, "effort": 1.0}, 12.0)
	check(s.dist - s.pos.y < Tune.BACK_MAX + 0.5, "the tide stops them %.0f m back" % (s.dist - s.pos.y))
	s = RunSim.new(5)
	s.step(DT, {"leave": true})
	swim(s, {"aim": 0.0, "swim": true}, 0.2)
	swim(s, {"aim": PI, "swim": true}, 1.5)
	check(s.mode == RunSim.Mode.REST, "turning straight back lands on the island they left")
	s = open_water()
	swim(s, {"aim": PI - 0.05, "swim": true}, 0.1)
	var turned := s.turning
	swim(s, {"aim": -PI + 0.05, "swim": true}, 0.1)
	check(turned > 0.0 and s.turning > 0.0, "a wobble while turning round doesn't flip the turn")
	s = open_water()
	var t := 0.0
	s.target_x = 4.0
	while s.pos.x < 3.6 and t < 3.0:
		clear(s)
		s.step(DT, {"steer_x": 4.0})
		t += DT
	check(t < 1.0, "a bot: 4 m across in %.2f s" % t)
	var over := s.pos.x
	for f in 90:
		clear(s)
		s.step(DT, {"steer_x": 4.0})
		over = maxf(over, s.pos.x)
	check(over < 4.25 and absf(s.pos.x - 4.0) < 0.1, "a bot: settles on the line without weaving (%.2f)" % over)


## One strike, turning hard when it's `eta` seconds away. Returns [lived, perfect].
func strike(type: StringName, eta: float, turn: bool, sd: int, course := 0.0) -> Array[bool]:
	var s := open_water(sd)
	if course != 0.0:  # well clear of the beach
		s.pos.y = 200.0
		s.dist = 200.0
		swim(s, {"aim": course, "swim": true}, 3.0)  # and settled on the new heading
	s.breather = 0.6
	s.force_type = type
	s.next_type = type
	var turned := 0.0
	var tell := false
	var quiet := 0.0
	var side := 1.0 if sd % 2 == 0 else -1.0
	for f in 60 * 16:
		clear(s)
		s.stamina = 1.0
		var st: StringName = s.shark.get("state", &"")
		tell = tell or st in [&"gw_tell", &"hh_pause", &"tg_wide", &"bl_lineup", &"bl_tell"]
		var input := {"aim": course, "swim": true}
		if s.dist > s.pos.y + 20.0:  # room to keep going back
			s.dist = s.pos.y + 20.0
		if turn and tell and turned < 0.7 and (turned > 0.0 or s.strike_eta() < eta):
			if turned == 0.0 and type in [&"hammerhead", &"tiger"]:
				side = signf(float(s.shark.pos.x) - s.pos.x) if type == &"tiger" else signf(float(s.shark.pos.x) - float(s.shark.aim.x))
			turned += DT
			input = {"aim": course + 1.1 * side * cos(course), "swim": true, "effort": 1.0}
		s.step(DT, input)
		if s.mode == RunSim.Mode.CAUGHT or s.stun_t > 0.0:
			return [false, false]
		if s.perfects > 0:
			return [true, true]
		quiet = quiet + DT if tell and st in [&"recover", &"chase"] and s.strike_eta() > 50.0 else 0.0
		if quiet > 0.4:
			return [true, false]
	return [false, false]


func _dodging() -> void:
	for type: StringName in [&"great_white", &"hammerhead", &"tiger", &"bull"]:
		var lived := 0
		var perfect := 0
		var still := 0
		for sd in 6:
			lived += 1 if strike(type, 0.45, true, 300 + sd)[0] else 0
			for eta: float in [0.25, 0.35]:
				perfect += 1 if strike(type, eta, true, 300 + sd)[1] else 0
			still += 1 if strike(type, 0.0, false, 300 + sd)[0] else 0
		var back := 0
		var back_still := 0
		for sd in 6:
			back += 1 if strike(type, 0.45, true, 300 + sd, PI)[0] else 0
			back_still += 1 if strike(type, 0.0, false, 300 + sd, PI)[0] else 0
		check(back >= 5 and back_still == 0, "%s, swimming back: turning lives %d/6, not turning %d/6" % [type, back, back_still])
		check(lived >= 5 and perfect >= 3 and still == 0, "%s: turning in time lives %d/6, late turns pay %d/12, not turning lives %d/6" % [type, lived, perfect, still])


func _strategy() -> void:
	var median := func(kind: String) -> float:
		var d: Array[float] = []
		for i in 12:
			var s := RunSim.new(500 + i)
			var b := SwimBot.new(7 + i, kind == "watch")
			var f := 0
			while s.mode != RunSim.Mode.CAUGHT and f < 60 * 150:
				var input := b.input(s, DT)
				if kind == "sprint":
					input.effort = 1.0
				elif kind == "weave":
					input.steer_x = clampf(float(input.get("steer_x", s.pos.x)) + sin(s.t * 3.0) * 4.0, -12.0, 12.0)
				s.step(DT, input)
				s.events.clear()
				f += 1
			d.append(s.dist)
		d.sort()
		return d[6]
	var watch: float = median.call("watch")
	var sprint: float = median.call("sprint")
	var weave: float = median.call("weave")
	check(watch > 1.5 * maxf(sprint, weave), "watching the shark (%.0f m) beats sprinting (%.0f m) and weaving (%.0f m) blind" % [watch, sprint, weave])
