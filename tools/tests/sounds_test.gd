extends SceneTree
## The sound effects: every file is there and no spare ones, wind-ups last as long as the sharks' real ones, every event
## the rules send is listed, and the whole set stays inside its size budget.
##   tools/run_headless.sh 60 --path . --script res://tools/tests/sounds_test.gd

const BUDGET := 1500000  ## bytes, imported (docs/audio/SOUND_BRIEF.md: aim for 1.0 MB)
var fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	var files := 0
	var size := 0
	for id: StringName in Sounds.TAKES:
		for i: int in Sounds.TAKES[id]:
			var a := load(Sounds.PATH % [id, i]) as AudioStreamWAV
			if a == null:
				check(false, "%s take %d is missing" % [id, i])
				continue
			files += 1
			size += a.data.size()
			if a.stereo or (a.loop_mode != AudioStreamWAV.LOOP_DISABLED) != (id in [&"circle", &"waves"]):
				check(false, "%s take %d: mono, and only circle and waves loop" % [id, i])
	check(files > 0, "%d files" % files)
	var there := 0
	for f in DirAccess.get_files_at("res://assets/audio/sfx"):
		there += int(f.ends_with(".wav"))
	check(there == files, "no spare files (%d there)" % there)
	check(size < BUDGET, "%.2f MB of effects" % (size / 1e6))
	for st: StringName in Sounds.WINDUPS:
		var w: Array = Sounds.WINDUPS[st]
		for i: int in Sounds.TAKES[w[0]]:
			var l := (load(Sounds.PATH % [w[0], i]) as AudioStreamWAV).get_length()
			check(absf(l - float(w[1])) < 0.02, "%s take %d lasts %.2f s, the shark's %s %.2f s" % [w[0], i, l, st, w[1]])
	for id: StringName in Sounds.FRONT + Sounds.LOOSE:
		check(Sounds.TAKES.has(id), "%s exists" % id)
	for k: StringName in Sounds.EVENTS:
		var id: StringName = Sounds.EVENTS[k][0]
		if id != &"" and not Sounds.TAKES.has(id):
			check(false, "%s plays %s, which isn't there" % [k, id])
	for t: StringName in Tune.SHARKS:
		check(t == &"megalodon" or Sounds.TAKES.has(StringName("arrive_%s" % t)), "%s has its own arrival" % t)
	var re := RegEx.create_from_string("_emit\\(&\"(\\w+)\"")
	var seen := {}
	for m in re.search_all(FileAccess.get_file_as_string("res://scripts/sim/run_sim.gd")):
		seen[m.get_string(1)] = true
	for k: String in seen:
		if not Sounds.EVENTS.has(StringName(k)):
			check(false, "the rules send %s, which Sounds.EVENTS doesn't list" % k)
	check(seen.size() > 25, "%d kinds of event listed" % seen.size())
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
