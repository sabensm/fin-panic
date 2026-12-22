extends SceneTree
## How long the moments music has to serve really last: runs, chases, breathers, rests, gaps between strikes.
##   tools/run_headless.sh 300 --path . --script res://tools/music/timing_probe.gd
## Bots, not people: rest length is the bot's own rule (2.5 s and full stamina), so it says nothing about how long
## a player rests. Three skills stand in for a new, a middling and a good player.

func _pct(a: Array, k: float) -> float:
	if a.is_empty():
		return 0.0
	a.sort()
	return a[clampi(int(k * (a.size() - 1) + 0.5), 0, a.size() - 1)]

func _show(name: String, a: Array) -> void:
	print("  %-26s n=%-5d p10 %6.1f  median %6.1f  p90 %6.1f  max %6.1f" % [name, a.size(), _pct(a, 0.1), _pct(a, 0.5), _pct(a, 0.9), _pct(a, 1.0)])

func _init() -> void:
	for skill: Array in [["new player (dodges 45%)", true, 0.45], ["middling (70%)", true, 0.7], ["good (90%)", true, 0.9], ["perfect bot", true, 1.0]]:
		var d := {"run s": [], "run m": [], "swim leg s (island to island)": [], "chase s (fin to end)": [], "calm before shark s": [],
			"tell to tell s": [], "tell to strike s": [], "first shark at s": [], "sfx a minute": [], "strikes per run": [], "stamina min per leg": [], "danger share of swim": []}
		var kinds := {}
		var megs := 0
		for i in 60:
			var sim := RunSim.new(500 + i)
			var bot := SwimBot.new(7 + i, bool(skill[1]), float(skill[2]))
			var f := 0
			var leg := -1.0
			var chase := -1.0
			var calm := -1.0
			var tell := -1.0
			var ev := 0
			var strikes := 0
			var low := 1.0
			var swim_f := 0
			var shark_f := 0
			var seen := false
			while sim.mode != RunSim.Mode.CAUGHT and f < 60 * 900:
				sim.step(1.0 / 60.0, bot.input(sim, 1.0 / 60.0))
				var now := f / 60.0
				if sim.mode == RunSim.Mode.SWIM:
					swim_f += 1
					low = minf(low, sim.stamina)
					if not sim.shark.is_empty():
						shark_f += 1
				for e in sim.events:
					ev += 1
					match e.kind:
						&"push_off":
							leg = now
							calm = now
							low = 1.0
						&"shark_appear":
							kinds[e.type] = int(kinds.get(e.type, 0)) + 1
							if calm >= 0.0: d["calm before shark s"].append(now - calm)
							if not seen: d["first shark at s"].append(now)
							seen = true
							chase = now
							tell = -1.0
						&"tell":
							if tell >= 0.0: d["tell to tell s"].append(now - tell)
							tell = now
							strikes += 1
						&"lunge", &"ram":
							if tell >= 0.0: d["tell to strike s"].append(now - tell)
						&"island", &"caught":
							if leg >= 0.0 and e.kind == &"island":
								d["swim leg s (island to island)"].append(now - leg)
								d["stamina min per leg"].append(low)
							if chase >= 0.0: d["chase s (fin to end)"].append(now - chase)
							chase = -1.0
							leg = -1.0
						&"meg_tell":
							megs += 1
				sim.events.clear()
				f += 1
			d["run s"].append(f / 60.0)
			d["run m"].append(sim.dist)
			d["strikes per run"].append(float(strikes))
			d["sfx a minute"].append(ev / (f / 3600.0))
			d["danger share of swim"].append(float(shark_f) / maxf(1.0, swim_f))
		print(skill[0])
		for k in d:
			_show(k, d[k])
		print("  sharks met ", kinds, "  megalodons ", megs)
	quit(0)
