extends Node
## Fin Panic for tools/capture/runner.gd: the title, the opening, then a bot swims a seeded run (scene "run_seed").
## Inputs: "start" (the first touch), "retry" (Swim again). Besides the take it writes music_log.json: every game
## event and, per tick, what adaptive music would listen to (tools/music/conduct.py).
const MODES := ["classic"]
const SCREENS := ["title"]
const LoggedMain := preload("res://tools/music/logged_main.gd")
const MusicBot := preload("res://tools/music/music_bot.gd")
const SfxBot := preload("res://tools/sfx/sfx_bot.gd")  # scene "bot": "sfx"

var runner: Node
var main: Node
var _was := -1
var _states: Array = []

func skins() -> Array:
	return ["default"]

func build(r: Node, v: SubViewport) -> void:
	runner = r
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.set_script(LoggedMain)
	seed(int(r.scene.get("run_seed", 1)))
	v.add_child(main)
	for i in 10:
		await r.get_tree().process_frame
	if OS.get_environment("NOSFX") != "":  # only the music, so other effects can be laid over it (tools/sfx)
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Sfx"), true)

func begin(s: Dictionary, _skin: String) -> void:
	seed(int(s.get("run_seed", 1)))
	main._new_run(true)

func input(ev: Dictionary) -> void:
	match str(ev.do):
		"start":
			var who: GDScript = SfxBot if runner.scene.get("bot", "") == "sfx" else MusicBot
			main.bot = who.new(int(runner.scene.get("run_seed", 1)))
			main._want_leave = true
			main.note("start")
		"retry":
			main._on_retry()
			main.bot = MusicBot.new(7)
			main._want_leave = true
			main.note("retry")

func tick(t: int) -> void:
	main.tick = t
	if main.state == main.State.PAUSE:  # another window took the focus
		main._set_paused(false)
	if main.state != _was:
		if main.state == main.State.OVER:
			main.note("results")
		_was = main.state
	var sim: RunSim = main.sim
	_states.append([t, main.state, sim.mode, snappedf(sim.stamina, 0.001), snappedf(float(sim.shark.get("stalk", 9.0)), 0.01),
		String(sim.shark.get("type", "")), String(sim.shark.get("state", "")), snappedf(sim.dist, 0.1), snappedf(main._pace, 0.01), sim.surf_t > 0.0 or sim.ride_t > 0.0,
		snappedf(main.view._swimmer._stroke, 0.001), snappedf(sim.effort, 0.01), sim.winded, sim.stun_t > 0.0, sim.swimming, snappedf(float(sim.shark.get("warn", 0.0)), 0.01)])

func set_hud(on: bool) -> void:
	main.hud.visible = on

func state() -> Dictionary:
	var f := FileAccess.open(runner.out_dir + "/music_log.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"events": main.log_events, "ticks": _states, "record_from": runner.record_from}))
	f.close()
	return {"dist": main.sim.dist}
