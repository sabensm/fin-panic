extends Node3D
## The three kickoff style frames: one frozen mid-swim moment in the game's own view, HUD on.
##   PROPS=<folder> LOOK=lagoon|toy|postcard OUT=<png> godot --path . res://tools/shots/style_frames.tscn --resolution 1170x2532
## LINEUP=1 swaps the chase for all five sharks, to check each one against that water.

var sim := RunSim.new(7, 640.0)


func _ready() -> void:
	Slip3Ui.fit_ui_scale(get_window())
	var view := StyleView.new()
	view.look = StringName(OS.get_environment("LOOK"))
	view.lit = OS.get_environment("LIGHT") != "0"
	view.props = OS.get_environment("PROPS")
	add_child(view)
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := Hud.new()
	layer.add_child(hud)
	var resting := OS.get_environment("REST") != ""
	_stage(OS.get_environment("LINEUP") != "")
	if resting:
		_rest()
	view.set_sim(sim)
	var tone := OS.get_environment("TONE")  # linear (default) | aces | agx
	if tone != "":
		var e: Environment = (view.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
		e.tonemap_mode = Environment.TONE_MAPPER_ACES if tone == "aces" else Environment.TONE_MAPPER_AGX
	hud.reset(sim, view, false)
	if resting:
		if view.lit:  # feet on the sand: a tight contact, then the body's soft shadow away from the sun
			view._blob(view.w(sim.pos, 0.60), Vector2(0.62, 0.45), 0.0, Color(0.20, 0.16, 0.42, 0.55), 0.8)
			view._blob(view.w(sim.pos + Vector2(0.55, 0.65), 0.62), Vector2(0.55, 1.15), -0.70, Color(0.24, 0.20, 0.46, 0.34), 0.45)
	else:
		view.shade(sim.pos, Vector2(0.75, 1.9), -sim.heading)
	for s in sim.sharks:
		view.shade(s.pos, Vector2(1.15, 2.5), atan2(-s.head.x, s.head.y))
	for it in sim.items:
		if it.kind in [&"shell", &"jelly", &"coconut", &"nut"]:
			view.shade(Vector2(it.x, it.y), Vector2.ONE * (0.55 if it.kind in [&"shell", &"nut"] else 1.0), 0.0)
	if view.lit:
		for it in sim.items:
			if it.kind in [&"shell", &"jelly", &"coconut", &"nut"]:
				view.contact(Vector2(it.x, it.y), Vector2.ONE * float({&"shell": 1.05, &"nut": 0.68, &"jelly": 1.15, &"coconut": 1.0}[it.kind]))
			elif it.kind == &"rope":
				for g: Array in it.gaps:
					for side in [-1.0, 1.0]:
						view.contact(Vector2(float(g[0]) + side * float(g[1]), it.y), Vector2.ONE * 1.05)
				var x := -13.0
				while x < 13.0:
					if absf(x + 3.9) > 1.9:
						view.contact(Vector2(x, it.y - 0.12), Vector2(0.9, 0.5), 0.0, 0.30)
					x += 0.9
	if view.look == &"lagoon" and not resting:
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


## The same place, resting on the island: the close camera, where light and contact show most.
func _rest() -> void:
	var isl: Dictionary = sim.islands[0]
	sim.mode = RunSim.Mode.REST
	sim.rest_island = isl
	sim.pos = Vector2(isl.x + 0.5, isl.y - 1.9)
	sim.heading = 0.0
	sim.sharks.clear()
	sim.shark = {}
	sim.items = sim.items.filter(func(it: Dictionary) -> bool: return it.kind != &"rope")
	for i in 3:
		sim.items.append({"id": 80 + i, "kind": &"shell" if i < 2 else &"coconut", "x": isl.x - 3.6 + i * 0.4, "y": isl.y - 1.6 - i * 1.5})
