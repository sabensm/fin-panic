extends Node3D
## A line-up of the character models in the game's own light, for checking the look up close:
##   godot --path . res://tools/shots/characters.tscn --resolution 1600x1000
## env: ONLY (comma-separated GLB names), VIEW = game (default) | top | front | side | three, OUT (png name).

const NAMES := ["swimmer", "shark_great_white", "shark_hammerhead", "shark_tiger", "shark_bull", "shark_megalodon"]


func _ready() -> void:
	OceanView.add_light(self)
	var names := OS.get_environment("ONLY").split(",", false)
	if names.is_empty():
		names = PackedStringArray(NAMES)
	var gap := 4.2
	for i in names.size():
		var n: Node3D = load("res://art/export/%s.glb" % names[i]).instantiate()
		n.position.x = (i - (names.size() - 1) * 0.5) * gap
		for loose: String in ["Cap", "Tube", "Board"]:
			if n.has_node(loose):
				(n.get_node(loose) as Node3D).visible = false
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			m.material_override = load("res://assets/materials/lowpoly_paint.tres")
		add_child(n)
	var view := OS.get_environment("VIEW")
	var dir: Vector3 = {"top": Vector3(0, 1, 0.01), "front": Vector3(0, 0.35, -1), "side": Vector3(1, 0.3, 0), "back": Vector3(0, 0.3, 1),
		"three": Vector3(-0.7, 0.75, -0.9)}.get(view, Vector3(0, 26, 14.5))
	var cam := Camera3D.new()
	cam.fov = 20.0
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	add_child(cam)
	cam.look_at_from_position(dir.normalized() * maxf(5.0, names.size() * gap) * 2.9, Vector3(0, 0.4 if names[0] != "swimmer" else 1.0, 0))
	for i in 6:
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/out"))
	var out := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "characters"
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://tools/out/%s.png" % out))
	get_tree().quit()
