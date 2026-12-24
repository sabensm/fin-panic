extends Node
## A picture of every wardrobe item (and the shell, pickups, islands and sharks) on a clear background, from the real models:
##   godot --path . res://tools/shots/items.tscn -- --debug-save=fresh     OUT_DIR (default res://assets/ui/items), PX (default 192), ONLY=beach (names starting with that). Then: godot --headless --path . --import

const HEAD := ["Skin", "Face"]
const HEAD_SIZE := 1.42
const HEAD_UP := 0.4

var _px := 192
var _sim := RunSim.new(1)
var _still := false  ## a whole swimmer or a head, dressed: framed by hand
var _crop := Rect2()  ## what to show, as the camera sees it (m), instead of the whole model
var _head_only := false  ## the skin tones: just the bare head
var _dir := "res://assets/ui/items"


func _ready() -> void:
	_sim.t = 1.0  # not mid-blink
	if OS.get_environment("OUT_DIR") != "":
		_dir = OS.get_environment("OUT_DIR")
	if OS.get_environment("PX") != "":
		_px = int(OS.get_environment("PX"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var only := OS.get_environment("ONLY")
	for id: StringName in Cosmetics.ITEMS:
		if not String(id).begins_with(only):
			continue
		var slot: StringName = Cosmetics.ITEMS[id].slot
		var mi: MeshInstance3D
		if slot == &"who":
			var both := SwimmerView.new()
			both.wear(Cosmetics.dressed([String(id)]))
			await _portrait(String(id), both, 1.55, 0.42)
			continue
		if slot == &"body":
			for who: String in ["him", "her"]:
				var one := SwimmerView.new()
				one.wear(Cosmetics.dressed(["who_" + who, String(id)]))
				await _portrait("%s_%s" % [id, who], one, 2.95, -0.27)
			continue
		if slot == &"beach":
			await _beach(String(id))
			continue
		if slot == &"skin":
			var man := SwimmerView.new()
			man.wear({&"skin": id, &"tube": &"tube_orange", &"board": &"board_sunset"})
			_head_only = true
			await _shoot(String(id), man, Vector3(0.35, 0.3, 1.0))
			_head_only = false
			continue
		if slot == &"tube" or slot == &"board":
			mi = SwimmerView.loose("Tube" if slot == &"tube" else "Board", id)
		else:
			mi = Cosmetics.make(id)
		mi.skin = null
		if Cosmetics.has_hood(id):  # the whole costume
			var hood := Cosmetics.make(&"hat_none", Cosmetics.dressed([String(id)]))
			hood.skin = null
			mi.add_child(hood)
		var flat := slot == &"tube" or slot == &"board"
		await _shoot(String(id), mi, Vector3(0, 1.0, 0.35) if flat else Vector3(0.45, 0.42, 1.0))
	for n: String in ["pickup_shell", "pickup_coconut", "pickup_ink", "island_palm"]:
		if not n.begins_with(only):
			continue
		var scene: Node3D = (load("res://art/export/%s.glb" % n) as PackedScene).instantiate()
		for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			m.material_override = Character.PAINT
		await _shoot(n, scene, Vector3(0, 1.0, 0.8))
	for kind: StringName in [&"great_white", &"hammerhead", &"tiger", &"bull", &"megalodon"]:
		if not ("shark_" + String(kind)).begins_with(only):
			continue
		var s := SharkView.new(kind)
		await _shoot("shark_" + String(kind), s, Vector3(0.62, 0.34, 1.0))
	get_tree().quit()


## A dressed swimmer, `size` m of them, framed `up` m from the head's joint.
func _portrait(file: String, who: SwimmerView, size: float, up: float) -> void:
	_still = true
	await _shoot(file, who, Vector3(0.25, 0.2, 1.0), size, up)
	_still = false


## A starter beach as the title sees it, from a little higher.
func _beach(id: String) -> void:
	var scene: Node3D = (load("%s%s_near.glb" % [Beaches.DIR, Cosmetics.ITEMS[StringName(id)].place]) as PackedScene).instantiate()
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		m.material_override = OceanView.ISLAND
	_crop = Rect2(-3.9, -5.4, 7.4, 7.4)
	await _shoot(id, scene, Vector3(0, 0.55, -1.0))
	_crop = Rect2()


func _shoot(file: String, what: Node3D, from: Vector3, size := HEAD_SIZE, up := HEAD_SIZE * HEAD_UP) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(_px, _px) * 2
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	vp.add_child(what)
	if what is SharkView:  # it faces away from the sun: turn it round
		what.rotation.y = PI
	if what is SharkView:
		(what as SharkView).idle(0.6, 5.0, 0.15)
	var dir := from.normalized()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	cam.look_at_from_position(dir * 12.0, Vector3.ZERO)
	if _head_only:
		for g: GeometryInstance3D in what.find_children("*", "GeometryInstance3D", true, false):
			g.visible = String(g.name) in HEAD
	# Frame it: the models' corners as the camera sees them.
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for m: MeshInstance3D in what.find_children("*", "MeshInstance3D", true, false) + ([what] if what is MeshInstance3D else []):
		if not m.visible or m.mesh == null:
			continue
		for surf in m.mesh.get_surface_count():
			for v: Vector3 in m.mesh.surface_get_arrays(surf)[Mesh.ARRAY_VERTEX]:
				var p := cam.global_transform.affine_inverse() * (m.global_transform * v)
				lo = lo.min(Vector2(p.x, p.y))
				hi = hi.max(Vector2(p.x, p.y))
	if _crop.has_area():
		lo = _crop.position + Vector2(0, 2.0)
		hi = _crop.end + Vector2(0, 2.0)
	cam.size = maxf(hi.x - lo.x, hi.y - lo.y) * (1.0 if _crop.has_area() else 1.08)
	cam.position += cam.basis.x * (lo.x + hi.x) * 0.5 + cam.basis.y * (lo.y + hi.y) * 0.5
	for i in 3:
		if what is SwimmerView:  # poses the face: open eyes
			(what as SwimmerView).sync(_sim, 0.0)
			for g: GeometryInstance3D in what.find_children("*", "GeometryInstance3D", true, false):
				if not _still:
					g.visible = String(g.name) in HEAD
		if _head_only or _still:  # it stands up as it's posed: follow the head
			var skel := (what as SwimmerView).skel
			var at := cam.global_transform.affine_inverse() * (skel.global_transform * skel.get_bone_global_pose(skel.find_bone("head")).origin)
			cam.size = size
			cam.position += cam.basis.x * at.x + cam.basis.y * (at.y + up)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.resize(_px, _px, Image.INTERPOLATE_LANCZOS)
	img.save_png(ProjectSettings.globalize_path("%s/%s.png" % [_dir, file]))
	vp.queue_free()
