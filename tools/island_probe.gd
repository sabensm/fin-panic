extends SceneTree
## How often a shark's body overlaps an island, per state. Not a pass/fail check.
##   tools/run_headless.sh 60 --path . --script res://tools/island_probe.gd

func _init() -> void:
	var by := {}
	var jumps := {}
	var frames := 0
	for i in 24:
		var sim := RunSim.new(100 + i)
		var bot := SwimBot.new(7 + i, true, 1.0)
		var f := 0
		var was := {}
		while sim.mode != RunSim.Mode.CAUGHT and f < 60 * 240:
			sim.step(1.0 / 60.0, bot.input(sim, 1.0 / 60.0))
			sim.events.clear()
			f += 1
			for s in sim.sharks:
				frames += 1
				if was.has(s.id) and Vector2(s.pos).distance_to(was[s.id]) > 1.0:
					jumps[s.state] = int(jumps.get(s.state, 0)) + 1
				was[s.id] = s.pos
				for isl in sim.islands:
					var c := Vector2(isl.x, isl.y)
					for k: float in [2.0, 0.0, -3.0]:
						if (Vector2(s.pos) + Vector2(s.head) * k).distance_to(c) < float(isl.r):
							var key := "%s %s" % [s.state, isl.kind == &"beach"]
							by[key] = int(by.get(key, 0)) + 1
							break
	print(frames, " shark frames; overlapping (state, beach?): ", by, "  jumps over 1 m in a frame: ", jumps)
	quit(0)
