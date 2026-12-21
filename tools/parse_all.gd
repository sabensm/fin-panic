extends SceneTree
## Loads every script in the project (scripts/, scenes/, addons/, tools/, the root) so parse errors show up
## headless, before a phone build. Prints "BAD <path>" for each and "FAILS: N".
##   tools/run_headless.sh 60 --path . --script tools/parse_all.gd

const SKIP := ["res://.godot", "res://build", "res://art", "res://ios", "res://docs"]


func _initialize() -> void:
	var bad := 0
	var n := 0
	for path in _scripts("res://"):
		n += 1
		var s := load(path) as Script
		if s == null or not s.can_instantiate():
			print("BAD " + path)
			bad += 1
	print("parsed %d scripts" % n)
	print("FAILS: %d" % bad)
	quit(1 if bad > 0 else 0)


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	if SKIP.has(dir.trim_suffix("/")):
		return out
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		if not sub.begins_with("."):
			out.append_array(_scripts(dir.path_join(sub)))
	return out
