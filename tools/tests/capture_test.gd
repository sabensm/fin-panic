# Checks the clip recorder's files (tools/capture/): the scripts load and every scene is well formed. Run by tools/test.sh.
extends SceneTree

var fails := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)


func _json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func _init() -> void:
	_check(load("res://tools/capture/runner.gd") is GDScript, "runner.gd loads")
	_check(load("res://tools/capture/adapter.example.gd") is GDScript, "adapter.example.gd loads")
	_check(load("res://tools/capture/rng.gd") is GDScript, "rng.gd loads")
	_check(ResourceLoader.exists("res://tools/capture/scene.tscn"), "scene.tscn is there")
	_check(_json("res://tools/capture/safe_zones.json") is Dictionary, "safe_zones.json parses")
	var dir := "res://tools/capture/scenes"
	var names := DirAccess.get_files_at(dir)
	_check(names.size() > 0, "at least one scene")
	for n in names:
		if not n.ends_with(".json"):
			continue
		var s: Variant = _json(dir + "/" + n)
		_check(s is Dictionary, n + " parses")
		if not s is Dictionary:
			continue
		var d: Dictionary = s
		_check(d.has("id") and d.has("stop_tick"), n + " has id and stop_tick")
		var last := -1
		for ev: Variant in d.get("inputs", []):
			_check(ev is Dictionary and (ev as Dictionary).has("t") and (ev as Dictionary).has("do"), n + ": every input has t and do")
			if ev is Dictionary:
				var t := int((ev as Dictionary).get("t", 0))
				_check(t >= last, n + ": inputs in time order")
				_check(t <= int(d.get("stop_tick", 0)), n + ": inputs before stop_tick")
				last = t
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
