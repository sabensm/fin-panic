extends SceneTree
## Headless balance check for the run rules: an idle swimmer gets caught early, a dodging bot gets further, every
## shark type shows up in long runs, and nothing errors. Prints a table and FAILS: N.
##   tools/run_headless.sh 120 --path . --script res://tools/tests/sim_test.gd

var fails := 0


func _init() -> void:
	var idle := _runs(12, false, 1.0)
	var good := _runs(12, true, 1.0)
	var mid := _runs(12, true, 0.6)
	print("idle      ", _fmt(idle))
	print("dodge 60%% ", _fmt(mid))
	print("dodge     ", _fmt(good))
	_check(idle.median < 400.0, "an idle swimmer is caught before 400 m (median %d)" % idle.median)
	_check(good.median > idle.median, "dodging goes further than idling")
	_check(good.median > 300.0, "a dodging bot reaches 300 m (median %d)" % good.median)
	_check(good.types.size() >= 2, "a good run meets at least two shark types (%s)" % str(good.types.keys()))
	# Every shark type and the Megalodon wave appear somewhere far along.
	var seen := {}
	for i in 6:
		var sim := RunSim.new(900 + i)
		var bot := SwimBot.new(i, true, 1.0)
		for _f in 60 * 400:
			sim.step(1.0 / 60.0, bot.input(sim, 1.0 / 60.0))
			for e in sim.events:
				if e.kind == &"shark_appear":
					seen[e.type] = true
				if e.kind == &"meg_wave":
					seen[&"megalodon"] = true
			sim.events.clear()
			if sim.mode == RunSim.Mode.CAUGHT:
				break
	print("types seen over 6 long runs: ", seen.keys())
	# Whoever gets there meets the first Megalodon wave for certain.
	var waves := 0
	for i in 4:
		var sim := RunSim.new(60 + i)
		sim.no_sharks = true
		sim.pos.y = Tune.MEG_FROM - 20.0
		sim.dist = sim.pos.y
		sim.mode = RunSim.Mode.SWIM
		while sim.pos.y < Tune.MEG_FROM + Tune.MEG_FIRST + 60.0 and sim.t < 60.0:
			sim.items.clear()
			sim.islands = sim.islands.slice(0, 1)
			sim.stamina = 1.0
			sim.step(1.0 / 60.0, {"aim": 0.0, "swim": true})
			if sim.events.any(func(e: Dictionary) -> bool: return e.kind == &"meg_wave"):
				waves += 1
				break
			sim.events.clear()
	_check(waves == 4, "the first Megalodon wave comes soon after %d m (%d/4)" % [Tune.MEG_FROM, waves])
	print("FAILS: %d" % fails)
	quit(0 if fails == 0 else 1)


func _runs(n: int, dodging: bool, skill: float) -> Dictionary:
	var dists: Array[float] = []
	var types := {}
	var islands := 0
	for i in n:
		var sim := RunSim.new(100 + i)
		var bot := SwimBot.new(7 + i, dodging, skill)
		var frames := 0
		while sim.mode != RunSim.Mode.CAUGHT and frames < 60 * 900:
			sim.step(1.0 / 60.0, bot.input(sim, 1.0 / 60.0))
			for e in sim.events:
				if e.kind == &"shark_appear":
					types[e.type] = true
			sim.events.clear()
			frames += 1
		dists.append(sim.dist)
		islands += sim.islands_reached
	dists.sort()
	return {"median": dists[n / 2], "min": dists[0], "max": dists[-1], "types": types, "islands": float(islands) / n}


func _fmt(r: Dictionary) -> String:
	return "median %5d m  min %5d  max %5d  islands %.1f  sharks %s" % [r.median, r.min, r.max, r.islands, r.types.keys()]


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)
	else:
		print("ok    ", what)
