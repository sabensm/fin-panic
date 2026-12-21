extends SceneTree
## What happens in the water per run: set-piece events and how each run ended. Not a pass/fail check.
##   tools/run_headless.sh 200 --path . --script res://tools/water_probe.gd

func _init() -> void:
	var tot := {}
	for i in 12:
		var sim := RunSim.new(100 + i)
		var bot := SwimBot.new(7 + i, true, 1.0)
		var frames := 0
		var counts := {}
		var last := []
		while sim.mode != RunSim.Mode.CAUGHT and frames < 60 * 900:
			sim.step(1.0 / 60.0, bot.input(sim, 1.0 / 60.0))
			for e in sim.events:
				if e.kind in [&"boat_horn", &"boat_hit", &"boat_shark", &"rope_bump", &"net_caught", &"shark_netted", &"spin_out", &"shark_spun", &"tired", &"sting", &"bonk", &"tube_pop"]:
					counts[e.kind] = int(counts.get(e.kind, 0)) + 1
					last.append("%s@%d" % [e.kind, int(sim.pos.y)])
				if e.kind == &"caught":
					last.append("CAUGHT by %s @%d stam %.2f stalk %.1f state %s" % [e.type, int(sim.pos.y), sim.stamina, float(sim.shark.get("stalk", 0)), sim.shark.get("state", "")])
			sim.events.clear()
			frames += 1
		for k in counts:
			tot[k] = int(tot.get(k, 0)) + int(counts[k])
		print("run %d: %d m  %s" % [i, int(sim.dist), str(last.slice(maxi(0, last.size() - 5)))])
	print(tot)
	quit(0)
