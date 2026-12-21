extends SceneTree
## Checks of the loading screen (addons/slip3/boot): the first-launch rule, the line under the bar, the progress
## share, the timing file, then a real run of boot.tscn over the empty main scene (it must hand over and go).
##   godot --headless --path . --script res://addons/slip3/tests/boot_test.gd     -> FAILS: 0

var fails := 0


func _initialize() -> void:
	_rule_tests()
	_clock_tests()
	await _run_test()
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + what)


func _rule_tests() -> void:
	check(Slip3Boot.is_first_launch("", "1.0.0"), "no version seen yet: first launch")
	check(not Slip3Boot.is_first_launch("1.0.0\n", "1.0.0"), "same version seen: not first launch")
	check(Slip3Boot.is_first_launch("1.0.0", "1.1.0"), "an update is a first launch again")
	check(Slip3Boot.pick_line(true, "once", ["a", "b"], 7) == "once", "first launch shows the notice")
	check(Slip3Boot.pick_line(false, "once", ["a", "b"], 7) == "b", "otherwise a tip by the roll")
	check(Slip3Boot.pick_line(false, "once", ["a", "b"], -3) == "b", "a negative roll still picks a tip")
	check(Slip3Boot.pick_line(false, "once", [], 7) == "", "no tips: no line")
	var b := Slip3Boot.new()
	b.progress(0.0)
	check(is_equal_approx(b._target, Slip3Boot.LOAD_SHARE), "main's 0 starts after the load share")
	b.progress(0.5)
	check(is_equal_approx(b._target, Slip3Boot.LOAD_SHARE + (1.0 - Slip3Boot.LOAD_SHARE) * 0.5), "main's half")
	b.progress(0.2)
	check(is_equal_approx(b._target, Slip3Boot.LOAD_SHARE + (1.0 - Slip3Boot.LOAD_SHARE) * 0.5), "never goes back")
	b.free()


func _clock_tests() -> void:
	BootClock.reset()
	BootClock.mark("a")
	BootClock.mark("b")
	var r := BootClock.report()
	check(r.begins_with("boot "), "report starts with its header")
	check(r.split("\n").size() == 3, "header + one line per mark (got %d)" % r.split("\n").size())
	check(r.contains(") a") and r.contains(") b"), "marks in order")
	BootClock.reset()


func _run_test() -> void:
	var keep := FileAccess.get_file_as_string(Slip3Boot.SEEN) if FileAccess.file_exists(Slip3Boot.SEEN) else ""
	var boot: Slip3Boot = (load("res://addons/slip3/boot/boot.tscn") as PackedScene).instantiate()
	root.add_child(boot)
	check(Slip3Boot.current == boot, "current is the loading screen while it is up")
	var frames := 0
	while is_instance_valid(boot) and frames < 600:
		await process_frame
		frames += 1
	check(not is_instance_valid(boot), "the loading screen fades out and frees itself (%d frames)" % frames)
	check(Slip3Boot.current == null, "current is cleared")
	check(current_scene != null and current_scene.scene_file_path == GameServices.BOOT_MAIN,
		"main is the current scene (got %s)" % (current_scene.scene_file_path if current_scene else "none"))
	check(BootClock.done(), "the timing is written")
	check(FileAccess.file_exists(BootClock.OUT), "user://boot.txt exists")
	check(not Slip3Boot.first_launch(), "this version is now seen")
	# Leave the desktop's first-launch state as it was.
	if keep.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Slip3Boot.SEEN))
	else:
		var f := FileAccess.open(Slip3Boot.SEEN, FileAccess.WRITE)
		if f:
			f.store_string(keep)
