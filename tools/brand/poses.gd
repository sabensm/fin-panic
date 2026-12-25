extends Node
## The game's own characters, posed for the icon, logo and key art, on nothing (transparent PNG):
##   godot --path . res://tools/brand/poses.tscn        -> tools/out/brand/<shot>.png
## env: SHOT=name,name (default all), SIZE=1024. The light is the bible's (LT-1 to LT-3), turned to stay front-left of the camera.

const HAT := ["face_walrus", "hat_red"]
var _vp: SubViewport
var _set: Node3D
var _cam: Camera3D


## Every shot: the sharks and swimmers in it, and the camera (from, at, fov).
func _shots() -> Dictionary:
	var out := {}
	for kind: StringName in SharkView.MODELS:
		# Head-on and hungry: the mouth is the picture.
		out["front_" + kind] = {"cam": [Vector3(0, 1.1, -7.2), Vector3(0, 0.12, -1.0), 30.0], "shark": [kind, 1.0, Vector2(0, 0.6), 0.7, 0.0], "tuck": true}
		out["three_" + kind] = {"cam": [Vector3(-4.6, 1.7, -6.0), Vector3(0, 0.15, -0.8), 32.0], "shark": [kind, 1.0, Vector2(0.2, 0.6), 0.8, 1.0]}
		out["side_" + kind] = {"cam": [Vector3(-9.0, 0.9, -2.0), Vector3(0, 0.2, 0.1), 32.0], "shark": [kind, 0.95, Vector2(0, 0.8), 0.8, 0.6]}
		out["top_" + kind] = {"cam": [Vector3(0, 13, 3.4), Vector3(0, 0, 0.35), 30.0], "shark": [kind, 0.1, Vector2(0, 1.0), 0.9, 0.0]}
	out["smug"] = {"cam": [Vector3(-1.5, 1.35, -6.9), Vector3(0, 0.45, -1.0), 28.0], "shark": [&"great_white", 0.1, Vector2(0.1, 0.4), 0.15, 0.0], "wears": true}
	out["smug_front"] = {"cam": [Vector3(0, 1.0, -7.0), Vector3(0, 0.45, -1.0), 26.0], "shark": [&"great_white", 0.12, Vector2(0, 0.6), 0.2, 0.0], "wears": true}
	out["scream"] = {"cam": [Vector3(0.0, 1.2, 6.4), Vector3(0, 0.55, 0), 30.0], "swim": [&"tumble", Basis.IDENTITY, Vector3.ZERO, 1.0]}
	out["scream_her"] = {"cam": [Vector3(0.0, 1.2, 6.4), Vector3(0, 0.55, 0), 30.0], "swim": [&"tumble", Basis.IDENTITY, Vector3.ZERO, 1.0], "wear": "who_her"}
	out["flee"] = {"cam": [Vector3(-3.4, 1.4, -5.4), Vector3(0, 0.1, 0.0), 34.0], "swim": [&"paddle", Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.9), Vector3.ZERO, 1.0]}
	out["mouthful"] = {"cam": [Vector3(0, 0.9, -7.2), Vector3(0, 0.10, -1.0), 28.0], "shark": [&"great_white", 1.0, Vector2(0, 0.7), 0.6, 0.0],
		"swim": [&"tumble", Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.25), Vector3(0, -0.55, -1.0), 0.62]}
	# A: someone is already in there.
	for kind: StringName in [&"tiger", &"great_white", &"megalodon"]:
		out["snack_" + kind] = {"cam": [Vector3(0, 0.75, -7.0), Vector3(0, 0.0, -1.0), 21.5], "shark": [kind, 1.12, Vector2(0, 0.5), 0.3, 0.0],
			"swim": [&"tumble", Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.1), Vector3(0, -0.42, -0.95), 0.52], "tuck": true}
		out["hole_" + kind] = {"cam": out["snack_" + kind].cam, "shark": out["snack_" + kind].shark, "tuck": true}
		out["behind_" + kind] = {"cam": [Vector3(0, 0.9, -8.6), Vector3(0, 0.12, -1.0), 24.0], "shark": [kind, 1.1, Vector2(0, 0.5), 0.8, 0.0],
			"swim": [&"tumble", Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.2), Vector3(0.0, -0.66, -3.6), 0.62]}
		out["chase_" + kind] = {"cam": [Vector3(0, 17, 1.0), Vector3(0, 0, -0.75), 29.0], "up": Vector3(-0.62, 0, -0.78), "shark": [kind, 0.55, Vector2(0, 1.0), 0.9, 0.0], "wet": true,
			"swim": [&"paddle", SwimmerView.PRONE, Vector3(0, 0.1, -3.9), 0.95]}
	out["snack_her"] = {"cam": out.snack_megalodon.cam, "shark": out.snack_megalodon.shark, "tuck": true, "wear": "who_her", "swim": out.snack_megalodon.swim}
	out["away"] = {"cam": [Vector3(0, 2.6, 5.6), Vector3(0, 0.3, 0), 30.0], "wet": true, "swim": [&"paddle", SwimmerView.PRONE, Vector3(0, 0.1, 0), 1.0]}
	out["bite_left"] = {"cam": [Vector3(-9.0, 2.2, -2.6), Vector3(0, 0.2, 0.1), 32.0], "shark": [&"great_white", 0.9, Vector2(0, 0.8), 0.8, 0.0]}
	return out


func _ready() -> void:
	var size := int(OS.get_environment("SIZE")) if OS.get_environment("SIZE") != "" else 1024
	_vp = SubViewport.new()
	_vp.size = Vector2i(size, size)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_8X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR  # LT-9
	_vp.add_child(env)
	_cam = Camera3D.new()
	_vp.add_child(_cam)
	var dir := ProjectSettings.globalize_path("res://tools/out/brand")
	DirAccess.make_dir_recursive_absolute(dir)
	var want := OS.get_environment("SHOT").split(",", false)
	var shots := _shots()
	for key: String in shots:
		if want.is_empty() or key in want:
			await _shoot(shots[key])
			_vp.get_texture().get_image().save_png(dir + "/" + key + ".png")
	get_tree().quit()


func _shoot(q: Dictionary) -> void:
	if _set:
		_set.free()
	_set = Node3D.new()
	_vp.add_child(_set)
	_cam.fov = q.cam[2]
	_cam.look_at_from_position(q.cam[0], q.cam[1], q.get("up", Vector3.FORWARD if absf(q.cam[0].y) > 10.0 else Vector3.UP))
	var b := _cam.global_basis
	RenderingServer.global_shader_parameter_set(&"sun_dir", (b.x * -0.45 + b.y * 0.72 + b.z * 0.53).normalized())
	RenderingServer.global_shader_parameter_set(&"rim_dir", (b.x * 0.5 + b.y * 0.35 - b.z * 0.79).normalized())
	var shark: SharkView
	var him: SwimmerView
	if q.has("shark"):
		shark = SharkView.new(q.shark[0])
		_set.add_child(shark)
	if q.has("swim"):
		him = SwimmerView.new()
		_set.add_child(him)
		him.wear(Cosmetics.dressed(String(q.get("wear", "")).split(",", false)))
	for i in 8:
		if shark:
			shark._beat = 0.6
			shark.act(Vector3.ZERO, 0.0, float(q.get("pitch", 0.0)), {"jaw": q.shark[1], "gaze": q.shark[2], "scowl": q.shark[3], "lick": q.shark[4], "pace": 0.0, "swell": 0.0, "swell_at": 0.0, "afloat": q.get("wet", false)}, 1.0, 1.0)
			if q.get("tuck", false):  # the roots of the fins show inside a mouth this wide
				for f: StringName in [&"finL", &"finR"]:
					shark.stretch(f, Vector3.ONE * 0.001)
		if him:
			him.act(q.swim[2], q.swim[1], q.swim[3], q.swim[0], 1.02, 1.0)
			him._foam.visible = q.get("wet", false)
		await get_tree().process_frame
	if q.get("wears", false):
		for id: StringName in [&"hat_red", &"face_walrus"]:
			var n := Node3D.new()
			var mi := Cosmetics.make(id, {})
			mi.skin = null
			var hat := id == &"hat_red"
			mi.position = Vector3(0, -SwimmerView.HAT_Y, 0) if hat else -mi.mesh.get_aabb().get_center()
			n.add_child(mi)
			_set.add_child(n)
			var p: Vector3 = Finale.PERCH.great_white
			var s: Vector2 = Finale.SNOUT.great_white
			var local := Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, deg_to_rad(-p.z)), Vector3(0, p.x - 0.13, -p.y - 0.08)) if hat else Transform3D(Basis(Vector3.UP, PI), Vector3(0, s.x + 0.03, -s.y + 0.10))
			n.global_transform = shark.on_head(local)
			n.scale = Vector3.ONE * (1.45 if hat else 1.7)
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
