extends SceneTree
## Shells, goals and the shop: shells can be reached and add up, goals finish, pay once and are replaced, and nobody can
## buy what they can't afford. Also prints what a run earns.
##   tools/run_headless.sh 100 --path . --script res://tools/tests/shells_test.gd

const DT := 1.0 / 60.0
var fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	await process_frame  # autoloads are up
	_course()
	_goals()
	_shop()
	_career()
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)


func _course() -> void:
	var same := true
	var clear := true
	var per_m := 0.0
	for sd in 8:
		var a := RunSim.new(40 + sd)
		var b := RunSim.new(40 + sd)
		a._generate_to(2000.0)
		b._generate_to(2000.0)
		same = same and str(a.items) == str(b.items)
		for it in a.items:
			if it.kind == &"shell":
				per_m += 1.0
				clear = clear and absf(it.x) < Tune.LANE_HALF
				for isl in a.islands:
					clear = clear and Vector2(it.x, it.y).distance_to(Vector2(isl.x, isl.y)) > float(isl.r) + 1.0
	per_m /= 8.0 * 2000.0
	check(same, "a seed always gives the same shells")
	check(clear, "shells are in the lane and off the islands")
	check(per_m > 0.08 and per_m < 0.35, "%.2f shells per metre" % per_m)
	var s := RunSim.new(5)
	s.no_sharks = true
	s.step(DT, {"leave": true})
	s.items = [{"id": 1, "kind": &"shell", "x": s.pos.x, "y": s.pos.y + 2.0}] as Array[Dictionary]
	for f in 60:
		s.step(DT, {"aim": 0.0, "swim": true})
	check(s.shells == 1, "swimming over a shell picks it up")


func _goals() -> void:
	var g := Goals.new()
	check(g.active.size() == 3, "a new swimmer has three goals")
	g.start_run()
	var need := int(g.active[2].need)
	var paid := 0
	for i in need + 3:
		paid += g.on_event({"kind": &"perfect", "type": &"great_white"}).size()
	check(paid == 1 and g.active[2].done, "a goal finishes once")
	var shown := g.end_run(100.0)
	check(shown[2].done and g.active.size() == 3 and not g._has(&"perfects"), "and another takes its place")
	var g2 := Goals.new(JSON.parse_string(JSON.stringify(g.to_dict())), 100.0)
	check(str(g2.to_dict()) == str(JSON.parse_string(JSON.stringify(g.to_dict()))) or str(g2.active) == str(g.active), "they survive a save")
	check(Goals.new({"active": [{"id": "gone"}, 7], "steps": 3}, 0.0).active.size() == 3, "a bad save still gives three")
	var texts := true
	for id: StringName in Goals.POOL:
		var p: Dictionary = Goals.POOL[id]
		texts = texts and (p.steps as Array).size() == (p.pay as Array).size() and ((p.steps as Array)[0] > 1 or Goals.ONE.has(id))
		for n: int in p.steps:
			texts = texts and not Goals.text({"id": id, "need": n}).contains("%")
	check(texts, "every goal has its words and pay")
	# Whatever is finished or given up, there are always three different ones and one that adds up.
	var fine := true
	for i in 300:
		g.start_run()
		for a in g.active:
			if randf() < 0.4:
				g._reach(a.id, int(a.need))
		g.end_run(float(i * 6))
		var ids := {}
		for a in g.active:
			ids[a.id] = true
		fine = fine and ids.size() == 3 and g.active.any(func(a: Dictionary) -> bool: return not Goals.is_run(a.id))
	check(fine, "always three different goals, one of them adding up across runs")

	# One that gets nowhere makes room, comes back a step easier, and not straight away.
	var h := Goals.new({"active": [{"id": "net_shark"}, {"id": "islands", "have": 1}, {"id": "dist"}], "steps": {"net_shark": 2}}, 900.0)
	for i in Goals.GIVE_UP:
		check(h._has(&"net_shark"), "a stuck goal gets its %d runs" % Goals.GIVE_UP)
		h.start_run()
		h.on_event({"kind": &"island", "new": true})
		h.end_run(900.0)
	check(not h._has(&"net_shark") and int(h.steps[&"net_shark"]) == 1 and &"net_shark" in h.recent, "then it's swapped, and easier next time")


func _shop() -> void:
	var save: Node = root.get_node("Save")
	var before := {}
	for k: String in ["shells", "wardrobe", "outfit"]:
		before[k] = save.get_value(k)
	save.set_value("wardrobe", [])
	save.set_value("shells", 0)
	var priced := true
	for id: StringName in Cosmetics.ITEMS:
		priced = priced and (Shop.price(id) > 0) != bool(Cosmetics.ITEMS[id].get("free", false))
	for id: StringName in Shop.PRICES:
		priced = priced and Cosmetics.ITEMS.has(id)
	check(priced, "everything that isn't free has a price")
	check(not Shop.buy(&"hat_melon"), "no shells, no hat")
	save.add("shells", 50)
	check(Shop.buy(&"hat_melon") and Shop.wallet() == 10 and Cosmetics.outfit()[&"hat"] == &"hat_melon", "bought, paid for and worn")
	check(not Shop.buy(&"hat_melon") and Shop.wallet() == 10, "nothing is sold twice")
	check(Shop.saving_for() == &"eyes_lime", "saving for the cheapest thing left")
	Shop.wish(&"hat_duck")
	check(Shop.saving_for() == &"hat_duck", "or what they had their eye on")
	Shop.wish(&"")
	for k: String in before:
		save.set_value(k, before[k])


## A career of bot runs that go after shells: what they earn, and when the first few things can be bought.
func _career() -> void:
	for skill: float in [0.6, 0.85]:
		var g := Goals.new()
		var best := 0.0
		var wallet := 0
		var log := []
		var picked := 0
		var bonus := 0
		var bonks := {}
		for i in 16:
			var sim := RunSim.new(700 + i, best)
			var bot := SwimBot.new(i, true, skill)
			bot.greedy = true
			g.start_run()
			var f := 0
			while sim.mode != RunSim.Mode.CAUGHT and f < 60 * 240:
				sim.step(DT, bot.input(sim, DT))
				var got := g.on_run(sim)
				for e in sim.events:
					got += g.on_event(e)
					if e.kind in [&"boat_shark", &"shark_netted", &"shark_spun", &"ride"]:
						bonks[e.kind] = int(bonks.get(e.kind, 0)) + 1
				sim.events.clear()
				for d in got:
					bonus += int(d.pay)
				f += 1
			picked += sim.shells
			best = maxf(best, sim.dist)
			g.end_run(best)
			log.append("%dm/%d" % [int(sim.dist), picked + bonus])
		wallet = picked + bonus
		print("bot %.2f: 16 runs, best %d m, %d shells swum, %d from goals  %s  %s" % [skill, int(best), picked, bonus, bonks, log])
		check(wallet > 16 * 12 and wallet < 16 * 160, "a run earns about %d shells" % (wallet / 16))
