extends SceneTree
## Two rules: a shark never swims through land, whatever it's doing; and being run over by a boat costs far more than a
## jellyfish, without ending the run by itself.
##   tools/run_headless.sh 100 --path . --script res://tools/tests/hits_test.gd

const DT := 1.0 / 60.0
var fails := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL: ") + what)
	if not ok:
		fails += 1


func _init() -> void:
	_land()
	_round()
	_boat()
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)


func _open(sd: int, type: StringName) -> RunSim:
	var s := RunSim.new(sd)
	s.force_type = type
	s.next_type = type
	s.meg_next = 1e9
	s.step(DT, {"leave": true})
	s.pos = Vector2(0, 40)
	s.dist = 40.0
	return s


func _ashore(s: RunSim) -> bool:
	for k in s.sharks:
		for isl in s.islands:
			for tip: float in [Tune.SHARK_NOSE, 0.0, -Tune.SHARK_TAIL]:
				if (Vector2(k.pos) + Vector2(k.head) * tip).distance_to(Vector2(isl.x, isl.y)) < float(isl.r) - 0.01:
					return true
	return false


## Bots swim whole runs with each shark: no part of one is ever on an island.
func _land() -> void:
	for type: StringName in Tune.SHARKS:
		var bad := 0
		var frames := 0
		for i in 10:
			var s := RunSim.new(300 + i)
			s.force_type = type
			s.next_type = type
			var bot := SwimBot.new(i, true, 1.0)
			while s.mode != RunSim.Mode.CAUGHT and s.t < 90.0:
				s.step(DT, bot.input(s, DT))
				s.events.clear()
				frames += 1
				if _ashore(s):
					bad += 1
		_check(bad == 0 and frames > 3000, "%s stays off the islands (%d of %d frames ashore)" % [type, bad, frames])


## With an island dead between you, the shark comes round it, and gets to you.
func _round() -> void:
	for type: StringName in Tune.SHARKS:
		var ashore := 0
		var got := 0
		for off: float in [-1.5, 0.0, 1.5]:
			var s := _open(3, type)
			s.breather = 0.0
			s.step(DT, {"swim": false})
			s.items.clear()
			s.islands = [{"id": 1, "x": 0.0, "y": 40.0, "r": 3.0, "kind": &"palm", "visited": true}] as Array[Dictionary]
			s.pos = Vector2(off, 47.0)
			s.shark.pos = Vector2(0.0, 30.0)
			s.shark.state = &"chase"
			for f in 60 * 12:
				s.items = s.items.filter(func(i: Dictionary) -> bool: return i.kind == &"junk")
				s.islands = s.islands.slice(0, 1)
				s.stamina = 1.0
				s.step(DT, {"swim": false})
				if _ashore(s):
					ashore += 1
				if s.mode == RunSim.Mode.CAUGHT or Vector2(s.shark.pos).distance_to(s.pos) < 3.5:  # a bull bonks a floater, it doesn't bite
					got += 1
					break
		_check(ashore == 0 and got == 3, "%s swims round an island in its way (%d frames ashore, reached you %d/3)" % [type, ashore, got])


## Metres swum in the 5 s after a hit, the stamina it cost, and whether a hit alone gets you eaten.
func _boat() -> void:
	var clean := _after(&"")
	var jelly := _after(&"jelly")
	var boat := _after(&"boat")
	print("5 s on: no hit %.0f m, jelly %.0f m, boat %.0f m; stamina %.2f / %.2f / %.2f" % [clean[0], jelly[0], boat[0], clean[1], jelly[1], boat[1]])
	_check(clean[0] - boat[0] > 3.0 * (clean[0] - jelly[0]), "a boat costs over three times the ground a jelly does")
	_check(clean[1] - boat[1] > 3.0 * (clean[1] - jelly[1]), "and over three times the stamina")
	var early := 0
	var lived := 0
	var runs := 0
	for type: StringName in Tune.SHARKS:
		for i in 25:
			var s := _open(40 + i, type)
			var bot := SwimBot.new(i, true, 1.0)
			s.breather = 0.0
			for f in roundi((2.0 + i * 0.13) / DT):  # hit at any point of its hunt
				s.items = s.items.filter(func(k: Dictionary) -> bool: return k.kind == &"junk")
				s.islands = s.islands.slice(0, 1)
				s.step(DT, bot.input(s, DT))
			if s.mode == RunSim.Mode.CAUGHT:
				continue
			runs += 1
			s.has_tube = false
			s.stamina = 0.3  # already low, the worst time for it
			s._knock_out()
			var at := s.t
			for f in roundi(5.0 / DT):
				s.items = s.items.filter(func(k: Dictionary) -> bool: return k.kind == &"junk")
				s.islands = s.islands.slice(0, 1)
				s.step(DT, bot.input(s, DT))
				if s.mode == RunSim.Mode.CAUGHT:
					if s.t - at < Tune.BOAT_DAZE + Tune.BOAT_GRACE:
						early += 1
					break
			if s.mode != RunSim.Mode.CAUGHT:
				lived += 1
	_check(early == 0, "no shark bites someone who's out cold (%d of %d)" % [early, runs])
	_check(runs > 40 and lived > runs * 0.6, "a hit alone doesn't end the run (a dodging bot is alive 5 s on in %d of %d)" % [lived, runs])


func _after(what: StringName) -> Array:
	var s := _open(9, &"great_white")
	s.no_sharks = true
	s.islands = s.islands.slice(0, 1)
	s.items.clear()
	if what == &"jelly":
		s.items.append({"id": 900, "kind": &"jelly", "x": 0.0, "y": 40.5, "x0": 0.0, "ph": 0.0, "cool": 0.0, "still": true})
	elif what == &"boat":
		s.items.append({"id": 900, "kind": &"boat", "x": 0.0, "y": 40.5, "dir": 1.0, "state": &"go", "st": 0.0, "wait": 0.0, "hit": false, "color": 0})
	for f in roundi(5.0 / DT):
		s.items = s.items.filter(func(k: Dictionary) -> bool: return k.id == 900)
		s.islands = s.islands.slice(0, 1)
		s.step(DT, {"aim": 0.0, "swim": true})
	return [s.pos.y - 40.0, s.stamina]
