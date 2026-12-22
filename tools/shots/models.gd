extends Node3D
## Any models from art/export side by side in the game's light, for judging props up close:
##   MODELS=pickup_shell,hazard_jelly godot --path . res://tools/shots/models.tscn --resolution 1600x700
## env: GAP (m between them, default 2.6), VIEW = game (default) | front | top | side, ZOOM, OUT (png name), CLAY=1.


func _ready() -> void:
	OceanView.add_light(self)
	var names := OS.get_environment("MODELS").split(",", false)
	var gap := float(OS.get_environment("GAP")) if OS.get_environment("GAP") != "" else 2.6
	for i in names.size():
		var n: Node3D = (load("res://art/export/%s.glb" % names[i]) as PackedScene).instantiate()
		n.position.x = (i - (names.size() - 1) * 0.5) * gap
		add_child(n)
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			m.material_override = load("res://assets/materials/%s.tres" % ("island" if names[i].begins_with("island") else "character"))
			if OS.get_environment("CLAY") != "":
				var c := StandardMaterial3D.new()
				c.albedo_color = Color("b9b4ae")
				m.material_override = c
	var dir: Vector3 = {"front": Vector3(0.1, 0.5, 1), "top": Vector3(0, 1, 0.01), "side": Vector3(1, 0.4, 0.3)}.get(OS.get_environment("VIEW"), Vector3(0, 26, 14.5))
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = names.size() * gap * (float(OS.get_environment("ZOOM")) if OS.get_environment("ZOOM") != "" else 1.0)
	add_child(cam)
	cam.look_at_from_position(dir.normalized() * 24.0 + Vector3(0, 0.3, 0), Vector3(0, 0.3, 0))
	for i in 5:
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/out"))
	var out := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "models"
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://tools/out/%s.png" % out))
	get_tree().quit()
