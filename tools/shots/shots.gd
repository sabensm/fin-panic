extends Node
## Screenshots of the real game for checking the look: runs main.tscn (pass -- --autoplay to let the bot swim) and
## saves the screen every EVERY seconds to tools/out/shot_NN.png.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
##     res://tools/shots/shots.tscn --resolution 720x1560 -- --autoplay
## env: EVERY (s, default 2), COUNT (default 12), START (s before the first, default 1.5)

var _t := 0.0
var _n := 0
var _every := 2.0
var _count := 12
var _next := 1.5
var _when := ""  ## WHEN=rest: wait until the swimmer rests on an island (not the beach), then start
var _main: Node


func _ready() -> void:
	_every = float(OS.get_environment("EVERY")) if OS.get_environment("EVERY") != "" else 2.0
	_count = int(OS.get_environment("COUNT")) if OS.get_environment("COUNT") != "" else 12
	_next = float(OS.get_environment("START")) if OS.get_environment("START") != "" else 1.5
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/out"))
	_when = OS.get_environment("WHEN")
	_main = load("res://scenes/main.tscn").instantiate()
	add_child(_main)


func _process(dt: float) -> void:
	_t += dt
	if _when == "rest":
		var sim: RunSim = _main.get("sim")
		if sim and sim.mode == RunSim.Mode.REST and sim.rest_island.get("kind") != &"beach":
			_when = ""
			_next = _t + 0.8
		else:
			return
	if _t >= _next:
		_next += _every
		var img := get_viewport().get_texture().get_image()
		var path := "res://tools/out/shot_%02d.png" % _n
		img.save_png(ProjectSettings.globalize_path(path))
		print("SHOT ", path, " t=%.1f" % _t)
		_n += 1
		if _n >= _count:
			get_tree().quit()
