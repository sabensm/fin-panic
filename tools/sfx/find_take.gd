extends SceneTree
## Two jobs, both headless and quick:
##   COUNT=60  how often every sound event happens, per minute, for three skill levels (bots, not people)
##   SEEDS=3000 [FROM=0]  (stops after 50 s) which run_seed gives the demo clip the most to hear (same steps as main.gd, slow motion included)
## tools/run_headless.sh 600 --path . --script res://tools/sfx/find_take.gd
const Bot := preload("res://tools/sfx/sfx_bot.gd")
const DT := 1.0 / 60.0

func _initialize() -> void:
	await process_frame
	if OS.get_environment("COUNT") != "":
		_count(int(OS.get_environment("COUNT")))
	if OS.get_environment("SEEDS") != "":
		_search(int(OS.get_environment("SEEDS")))
	quit()

func _run(sim: RunSim, bot: SwimBot, limit: float) -> Array:
	var out := []
	var slow := 99.0
	var tm := 0.0
	var leave := true
	var was: StringName = &""
	while tm < limit:
		tm += DT
		slow += DT
		var pace := lerpf(0.25, 1.0, smoothstep(0.16, 0.38, slow))
		var input := bot.input(sim, DT * pace)
		input.leave = input.leave or leave
		leave = false
		sim.step(DT * pace, input)
		for e in sim.events:
			out.append([tm, String(e.kind) + (":" + String(e.item) if e.kind == &"pickup" else "") + (":" + String(e.type) if e.kind == &"tell" else "")])
			if e.kind == &"perfect":
				slow = 0.0
		sim.events.clear()
		var st: StringName = sim.shark.get("state", &"")
		if st != was and st in [&"hh_pause", &"hh_leg", &"tg_face", &"bl_charge"]:
			out.append([tm, "(state) " + String(st)])
		was = st
		if sim.mode == RunSim.Mode.CAUGHT:
			break
	return out

func _count(n: int) -> void:
	for sk: float in [0.4, 0.75, 1.0]:
		var per := {}
		var secs := 0.0
		var most := 0
		for i in n:
			var bot := SwimBot.new(100 + i, true, sk)
			bot.greedy = i % 2 == 0
			var ev := _run(RunSim.new(500 + i), bot, 240.0)
			if ev.is_empty():
				continue
			secs += float(ev[-1][0])
			for a in ev.size():
				per[ev[a][1]] = int(per.get(ev[a][1], 0)) + 1
				var k := 0
				for b in range(a, ev.size()):
					if float(ev[b][0]) - float(ev[a][0]) > 0.5:
						break
					k += 1
				most = maxi(most, k)
		var keys := per.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return per[a] > per[b])
		print("skill %.2f: %.0f s a run, most events in any 0.5 s: %d" % [sk, secs / n, most])
		for k: String in keys:
			print("  %-28s %6.2f /min   %5.2f a run" % [k, per[k] * 60.0 / secs, float(per[k]) / n])

func _search(n: int) -> void:
	var best := []
	var from := int(OS.get_environment("FROM"))
	var t0 := Time.get_ticks_msec()
	var done := 0
	for sd in range(from + 1, from + n):
		if Time.get_ticks_msec() - t0 > 50000:
			break
		done += 1
		seed(sd)
		var ev := _run(RunSim.new(randi(), 0.0), Bot.new(sd), 62.0)
		if ev.is_empty() or ev[-1][1] != "caught":
			continue
		var c := {}
		var chain := 0
		var top := 0
		var last := -9.0
		for e in ev:
			c[e[1]] = int(c.get(e[1], 0)) + 1
			if e[1] == "pickup:shell":
				chain = chain + 1 if float(e[0]) - last < 0.9 else 1
				last = float(e[0])
				top = maxi(top, chain)
		var end := float(ev[-1][0])
		if int(c.get("island", 0)) != 2 or end < 34.0:
			continue
		var s := mini(top, 6) * 1.5 + mini(int(c.get("perfect", 0)), 3) * 2.0 + mini(int(c.get("sting", 0)), 1) + mini(int(c.get("boat_horn", 0)), 1) * 1.5 \
			+ mini(int(c.get("pickup:coconut", 0)), 2) + mini(int(c.get("pickup:tube", 0)), 1) * 0.7 + mini(int(c.get("tube_pop", 0)), 1) + (1.5 if c.has("tell:tiger") else 0.0) + (1.0 if c.has("tell:hammerhead") else 0.0) - maxf(0.0, end - 44.0) * 0.5 \
			+ mini(int(c.get("lunge", 0)), 7) * 0.3
		best.append([s, sd, end, top, c])
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("tried ", done)
	for b in best.slice(0, 5):
		print(b)
