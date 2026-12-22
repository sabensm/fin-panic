extends Node
## Fires every sound through the real Feel and checks it starts; then a wind-up's pause, slow motion and early end.
##   godot --headless --path . res://tools/sfx/feel_probe.tscn -- --debug-save=fresh
var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _ready() -> void:
	var t := Time.get_ticks_usec()
	var f := Feel.new()
	print("loading every sound: %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	add_child(f)
	var sim := RunSim.new(4, 0.0)
	for k: StringName in Sounds.EVENTS:
		for item: StringName in ([&"coconut", &"tube", &"ink", &"surfboard", &"shell", &"nut"] if k == &"pickup" else [&""]):
			f.reset()
			Feel.on_event({"kind": k, "item": item, "type": &"tiger", "effort": 0.5})
			var on := f._arm.playing or (f._front + f._soft).any(func(p: AudioStreamPlayer) -> bool: return p.playing)
			check(on == not k in [&"tell", &"lunge", &"ram", &"next_shark"], "%s %s" % [k, item])
	f.reset()
	sim.mode = RunSim.Mode.SWIM
	for st: StringName in Sounds.WINDUPS:
		sim.shark = {"state": st, "st": 0.0}
		f.step(0.016, sim, true)
		check(f._wind.playing and f._wind.stream == f._streams[Sounds.WINDUPS[st][0]], "%s winds up" % st)
		f.step(0.1, sim, true)
		check(AudioServer.get_bus_volume_db(f._soft_bus) == -5.0, "the rest steps back")
		f.set_paused(true)
		check(f._wind.stream_paused, "pause holds it")
		f.set_paused(false)
		Engine.time_scale = 0.25
		f.step(0.016, sim, true)
		check(f._wind.pitch_scale == 0.25, "slow motion slows it")
		Engine.time_scale = 1.0
		for i in 40:
			Feel.play(&"splash")
			Feel.play(&"horn")
		check(f._wind.playing, "forty other sounds don't cut it off")
		sim.shark = {}
		f.step(0.016, sim, true)
		check(not f._wind.playing, "it stops when the shark gives up")
	for st: StringName in Sounds.STRIKES:
		f.reset()
		sim.shark = {"state": st, "st": 0.0}
		f.step(0.016, sim, true)
		check(f._front.any(func(p: AudioStreamPlayer) -> bool: return p.playing and p.stream == f._streams[&"strike"]), "%s strikes" % st)
	f.reset()
	sim.shark = {}
	sim.stamina = 0.3
	f.step(0.016, sim, true)
	check(f._soft.any(func(p: AudioStreamPlayer) -> bool: return p.playing and p.stream == f._streams[&"low"]), "low stamina")
	f.reset()
	sim.meg = {"state": &"wave", "wave_y": sim.pos.y - 3.0, "hit": false}
	f.step(0.016, sim, true)
	check(f._front.any(func(p: AudioStreamPlayer) -> bool: return p.playing and p.stream == f._streams[&"megnow"]), "sprint now")
	sim.mode = RunSim.Mode.REST
	f.step(0.016, sim, true)
	check(f._sea.playing, "waves ashore")
	var b := Button.new()
	add_child(b)
	b.pressed.emit()
	await get_tree().process_frame
	check(f._ui.playing, "a button clicks")
	print("FAILS: %d" % fails)
	get_tree().quit(1 if fails else 0)
