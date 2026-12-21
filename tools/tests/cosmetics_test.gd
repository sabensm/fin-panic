extends SceneTree
## The wardrobe: every item can be made and worn, and owning, equipping and taking off follow the rules.
##   tools/run_headless.sh 60 --path . --script res://tools/tests/cosmetics_test.gd

var fails := 0


func ok(good: bool, what: String) -> void:
	if not good:
		fails += 1
		print("FAIL ", what)


func _initialize() -> void:
	await process_frame  # autoloads are up
	var save: Node = root.get_node("Save")
	var before := [save.get_value("wardrobe", []), save.get_value("outfit", {})]
	save.set_value("wardrobe", [])
	save.set_value("outfit", {})

	var bather := SwimmerView.new()
	root.add_child(bather)
	for id: StringName in Cosmetics.ITEMS:
		var it: Dictionary = Cosmetics.ITEMS[id]
		ok(it.slot in Cosmetics.SLOTS, "%s: unknown slot" % id)
		for zone: String in ["a", "b", "c"]:
			ok(Color.html_is_valid(it.get(zone, "")), "%s: colour %s" % [id, zone])
		if it.has("mesh"):
			ok(ResourceLoader.exists(Cosmetics.FOLDER % it.mesh), "%s: no mesh %s" % [id, it.mesh])
			var mi := Cosmetics.make(id)
			for b in mi.skin.get_bind_count():
				ok(bather.skel.find_bone(mi.skin.get_bind_name(b)) >= 0, "%s: bone %s isn't on the swimmer" % [id, mi.skin.get_bind_name(b)])
			mi.free()
		bather.wear(Cosmetics.dressed([String(id)]))
		ok(bather._outfit[it.slot] == id, "%s: not worn" % id)
	for slot in Cosmetics.SLOTS:
		ok(slot in Cosmetics.OPTIONAL or Cosmetics.STARTER.has(slot), "%s: nothing to start with" % slot)
	for id: StringName in Cosmetics.STARTER.values():
		ok(Cosmetics.owned(id), "%s: a starter item must be free" % id)

	ok(not Cosmetics.equip(&"hat_duck"), "wore a hat that isn't owned")
	Cosmetics.unlock(&"hat_duck")
	Cosmetics.unlock(&"hat_duck")
	ok((save.get_value("wardrobe", []) as Array).size() == 1, "bought twice, owned twice")
	ok(Cosmetics.equip(&"hat_duck") and Cosmetics.outfit()[&"hat"] == &"hat_duck", "bought hat isn't worn")
	Cosmetics.take_off(&"face")
	ok(not Cosmetics.outfit().has(&"face"), "face hair didn't come off")
	Cosmetics.take_off(&"suit")
	ok(Cosmetics.outfit()[&"suit"] == Cosmetics.STARTER[&"suit"], "the suit must stay on")
	save.set_value("outfit", {"hat": "hat_gone", "eyes": "suit_classic"})
	ok(Cosmetics.outfit()[&"hat"] == Cosmetics.STARTER[&"hat"] and Cosmetics.outfit()[&"eyes"] == Cosmetics.STARTER[&"eyes"], "a bad save must fall back")

	save.set_value("wardrobe", before[0])
	save.set_value("outfit", before[1])
	bather.queue_free()
	await process_frame
	print("FAILS: ", fails)
	quit()
