extends Node3D
## The three kickoff style frames: one frozen mid-swim moment in the game's own view, HUD on.
##   PROPS=<folder> LOOK=lagoon|toy|postcard OUT=<png> godot --path . res://tools/shots/style_frames.tscn --resolution 1170x2532
## LINEUP=1 swaps the chase for all five sharks, to check each one against that water.

var sim := RunSim.new(7, 640.0)


func _ready() -> void:
	Slip3Ui.fit_ui_scale(get_window())
	var view := StyleView.new()
	view.look = StringName(OS.get_environment("LOOK"))
	view.props = OS.get_environment("PROPS")
	add_child(view)
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := Hud.new()
	layer.add_child(hud)
	_stage(OS.get_environment("LINEUP") != "")
	view.set_sim(sim)
	hud.reset(sim, view, false)
	view.shade(sim.pos, Vector2(0.75, 1.9), -sim.heading)
	for s in sim.sharks:
		view.shade(s.pos, Vector2(1.15, 2.5), atan2(-s.head.x, s.head.y))
	for it in sim.items:
		if it.kind in [&"shell", &"jelly", &"coconut", &"nut"]:
			view.shade(Vector2(it.x, it.y), Vector2.ONE * (0.55 if it.kind in [&"shell", &"nut"] else 1.0), 0.0)
	if view.look == &"lagoon":
		view.reef(Vector2(-7.5, 304.5), 0, 0.4)
		view.reef(Vector2(6.8, 309.0), 1, 2.0)
		view.reef(Vector2(-8.5, 325.0), 1, 1.0)
	for i in 50:
		sim.t += 1.0 / 60.0
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	get_tree().quit()


func _stage(lineup: bool) -> void:
	sim.islands.clear()
	sim.items.clear()
	sim.rest_island = {}
	sim.mode = RunSim.Mode.SWIM
	sim.pos = Vector2(-0.6, 312.0)
	sim.dist = 312.0
	sim.heading = -0.42
	sim.speed = 6.5
	sim.effort = 0.5
	sim.swimming = true
	sim.stamina = 0.58
	sim.shells = 14
	var y := sim.pos.y
	sim.islands.append({"id": 900, "x": 5.0, "y": y + 13.2, "r": 3.3, "kind": &"palm", "visited": false})
	var id := 1
	var put := func(kind: StringName, x: float, dy: float, more := {}) -> void:
		var it := {"id": sim.items.size() + 1, "kind": kind, "x": x, "y": y + dy, "x0": x, "ph": 0.0, "cool": 0.0}
		it.merge(more, true)
		sim.items.append(it)
	put.call(&"rope", 0.0, 6.6, {"gaps": [[-3.9, 1.7]]})
	for i in 3:
		put.call(&"shell", -3.9, 5.0 + i * 1.7)
	for i in 5:
		put.call(&"nut", -4.6 + i * 0.75 - i * i * 0.06, 11.4 + i * 1.5)
	put.call(&"jelly", 5.4, 3.0)
	put.call(&"jelly", -7.6, 11.5)
	if not lineup:
		put.call(&"jelly", 7.4, -3.6)
	put.call(&"coconut", -6.4, 0.6)
	if lineup:
		for i in 5:
			_shark([&"great_white", &"hammerhead", &"tiger", &"bull", &"megalodon"][i], Vector2(-7.0 + i * 3.4, y - 4.6), Vector2(0, 1), 0.0)
	else:
		var from := Vector2(3.6, y - 6.2)
		_shark(&"great_white", from, (sim.pos - from).normalized(), 0.8)
		sim.shark = sim.sharks[0]


func _shark(type: StringName, at: Vector2, head: Vector2, warn: float) -> void:
	sim.sharks.append({"id": 50 + sim.sharks.size(), "type": type, "state": &"gw_tell" if warn > 0.0 else &"chase", "st": 0.2, "pos": at, "head": head,
		"speed": 7.0, "warn": warn, "warn_from": at + head * 1.6, "warn_dir": head * 9.0, "fin": 1.0, "bulge": 0.0, "flash": 0.0, "wiggle": 0.0, "side": 1.0,
		"junk": -1, "stalk": 5.0, "legs": 0})
