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
	var before := [save.get_value("wardrobe", []), save.get_value("outfit", {}), save.get_value("outfit_her", {})]
	save.set_value("wardrobe", [])
	save.set_value("outfit", {})
	save.set_value("outfit_her", {})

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

	_two_swimmers(save, bather)

	save.set_value("wardrobe", before[0])
	save.set_value("outfit", before[1])
	save.set_value("outfit_her", before[2])
	bather.queue_free()
	await process_frame
	print("FAILS: ", fails)
	quit()


## Everything fits everyone who may wear it, on every body; each swimmer keeps their own outfit; bought once, owned by both.
func _two_swimmers(save: Node, bather: SwimmerView) -> void:
	for who: StringName in [&"who_him", &"who_her"]:
		for body: StringName in Cosmetics.BUILDS:
			var base := Cosmetics.dressed([String(who), String(body)])
			bather.wear(base)
			ok((bather._brows != null) == (who == &"who_her"), "%s %s: brows" % [who, body])
			for slot: StringName in [&"hair", &"suit", &"hat"]:
				for id in Cosmetics.in_slot(slot, who):
					for hat: String in ["hat_none", "hat_red", "hat_duck"]:
						var on := Cosmetics.dressed([hat, String(id)], base)
						var m := Cosmetics.mesh_for(id, on)
						ok(m == "" or ResourceLoader.exists(Cosmetics.FOLDER % m), "%s on %s %s: no mesh %s" % [id, who, body, m])
						bather.wear(on)
						ok(bather._worn.has(slot) == (m != ""), "%s on %s %s: not on" % [id, who, body])
			for bare: String in ["hat_red", "hat_none"]:  # what the shark burps up
				for off: Array in [[], ["no_face", "no_eyes"]]:
					bather.wear(Cosmetics.dressed(PackedStringArray([bare] + off), base))
					var got := bather.keepsake()
					ok(got[1].get_child_count() == 1, "%s %s %s: nothing for the shark to wear" % [who, body, bare])
					got[1].free()
	for id in Cosmetics.in_slot(&"beach"):
		ok(Beaches.LIST.has(Cosmetics.ITEMS[id].place), "%s: no beach" % id)
	for starter: Dictionary in [Cosmetics.STARTER, Cosmetics.STARTER_HER]:
		for id: StringName in starter.values():
			ok(Cosmetics.owned(id) and Cosmetics.fits(id, starter[&"who"]), "%s: a starter item must be free and fit" % id)
	save.set_value("wardrobe", ["suit_strap", "suit_bikini", "hat_duck", "beach_snow"])
	save.set_value("outfit", {})
	save.set_value("outfit_her", {})
	ok(Cosmetics.equip(&"hat_duck") and Cosmetics.equip(&"suit_strap") and Cosmetics.equip(&"beach_snow"), "his things don't go on")
	ok(not Cosmetics.equip(&"suit_bikini"), "he wore her bikini")
	ok(Cosmetics.equip(&"who_her") and Cosmetics.who() == &"who_her", "can't switch swimmer")
	ok(Cosmetics.outfit()[&"suit"] == &"suit_racer" and Cosmetics.outfit()[&"hat"] == &"hat_none", "she started in his clothes")
	ok(Cosmetics.outfit()[&"beach"] == &"beach_snow", "the beach changed with the swimmer")
	ok(not Cosmetics.equip(&"suit_strap") and Cosmetics.equip(&"suit_bikini") and Cosmetics.equip(&"hat_duck"), "wrong things fit her")
	Cosmetics.take_off(&"hair")
	ok(Cosmetics.outfit().has(&"hair"), "her hair came off")
	for i in 5:
		ok(Cosmetics.fits(Shop.saving_for(), &"who_her"), "saving for something she can't wear")
		Cosmetics.unlock(Shop.saving_for())
	# The shark costume: its hood is up until they put on a hat, for either swimmer, and the shark burps it up.
	Cosmetics.unlock(&"suit_shark")
	ok(Cosmetics.equip(&"suit_shark") and Cosmetics.hooded(Cosmetics.outfit()), "the hood isn't up")
	bather.wear(Cosmetics.outfit())
	ok(bather._worn.has(&"hat") and not bather._worn.has(&"hair"), "hood: no hood, or hair through it")
	var spat := bather.keepsake()
	ok(spat[0] == &"hat" and (spat[1].get_child(0) as MeshInstance3D).mesh == bather._worn[&"hat"].mesh, "the shark didn't get the hood")
	spat[1].free()
	ok(Cosmetics.equip(&"hat_duck") and not Cosmetics.hooded(Cosmetics.outfit()), "a hat must put the hood down")
	bather.wear(Cosmetics.outfit())
	ok(bather._worn.has(&"hair"), "her hair didn't come back")
	Cosmetics.equip(&"who_him")
	ok(Cosmetics.outfit()[&"suit"] == &"suit_strap" and not Cosmetics.outfit().has(&"hair"), "he lost his outfit")
