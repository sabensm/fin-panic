extends SceneTree
## The title screens (scripts/beaches.gd, scripts/view/postcard.gd): the swim's light is the one in project.godot, every
## beach has what it needs.
##   tools/run_headless.sh 60 --path . --script res://tools/tests/postcard_test.gd

const KEYS := ["name", "gag", "sun", "key", "fill", "bounce", "air", "haze", "mood", "sky", "clouds", "seat", "life"]

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	var card := load("res://scripts/view/postcard.gd") as GDScript
	var beaches := load("res://scripts/beaches.gd") as GDScript
	var gags := load("res://scripts/view/gags.gd") as GDScript
	var swim: Dictionary = card.get_script_constant_map().SWIM
	for key: StringName in swim:
		var set_to: Dictionary = ProjectSettings.get_setting("shader_globals/" + key)
		check((set_to.value as Vector3).is_equal_approx(swim[key]), "%s is the swim's" % key)
	var list: Dictionary = beaches.get_script_constant_map().LIST
	for id: StringName in list:
		var b: Dictionary = list[id]
		check(KEYS.all(func(k: String) -> bool: return b.has(k)), "%s: its line is complete" % id)
		check(b.sky.size() == 4 and b.clouds.size() <= 8, "%s: four sky colours, eight clouds at most" % id)
		var key: Vector3 = b.key + b.fill
		check(maxf(key.x, maxf(key.y, key.z)) <= 1.081, "%s: no blown-out light (LT-4) %s" % [id, key])
		var names := {}
		for half: String in ["near", "vista"]:
			var path := "res://art/export/beaches/%s_%s.glb" % [b.get("vista", id) if half == "vista" else id, half]
			check(ResourceLoader.exists(path), path)
			var scene: Node = (load(path) as PackedScene).instantiate()
			for n in scene.find_children("*", "MeshInstance3D", true, false):
				names[String(n.name)] = true
			scene.free()
		check(b.life.all(func(l: Dictionary) -> bool: return names.has(l.part)), "%s: everything that moves is in its model" % id)
		check((gags.get_script_constant_map().CAST[b.gag] as Array).all(func(n: String) -> bool: return names.has(n)), "%s: so is its joke's cast" % id)
	quit_with()


func quit_with() -> void:
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
