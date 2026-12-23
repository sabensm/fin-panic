extends Node3D
## A line-up of the character models in the game's own light, for checking the look up close:
##   godot --path . res://tools/shots/characters.tscn --resolution 1600x1000
## env: ONLY (swimmer, or shark types), VIEW = game (default) | top | front | side | back | three | island, OUT (png name),
##   OUTFITS=1 lines up the swimmer in a set of different outfits instead. POSE_T (s) moves the pose on. CLAY=1 grey clay, CLAY=black silhouettes. ZOOM (1.05 = the whole row) and AIM (height, m) frame it. WEAR=hat_duck,suit_palm dresses ONLY=swimmer; several outfits, split by "/", stand side by side.

const SHARKS: Array[StringName] = [&"great_white", &"hammerhead", &"tiger", &"bull", &"megalodon"]
const OUTFITS := ["", "suit_sailor,hat_bucket,face_captain,skin_porcelain,no_eyes", "suit_palm,hat_none,eyes_star,skin_cocoa,face_silver", "suit_frog,hat_none,eyes_snorkel,feet_flippers,no_face,skin_honey",
	"suit_dots,hat_petal,arms_floaties,no_face,skin_almond,no_eyes", "suit_picnic,hat_shark,eyes_lime,no_face,skin_espresso", "suit_strap,hat_duck,face_ginger,no_eyes", "suit_lagoon,hat_melon,no_face,skin_porcelain,arms_floaties,feet_flippers"]


var _sim := RunSim.new(1)


func _ready() -> void:
	OceanView.add_light(self)
	var list: Array[Node3D] = []
	var gap := 4.4
	var t := float(OS.get_environment("POSE_T")) if OS.get_environment("POSE_T") != "" else 0.6
	if OS.get_environment("OUTFITS") != "" or OS.get_environment("ONLY") == "swimmer":
		gap = 2.6
		for look: String in OUTFITS if OS.get_environment("OUTFITS") != "" else Array(OS.get_environment("WEAR").split("/")):
			var s := SwimmerView.new()
			s.wear(Cosmetics.dressed(look.split(",", false)))
			list.append(s)
	else:
		for kind in SHARKS:
			if OS.get_environment("ONLY") == "" or String(kind) in OS.get_environment("ONLY"):
				var s := SharkView.new(kind)
				list.append(s)
	for i in list.size():
		list[i].position.x = (i - (list.size() - 1) * 0.5) * gap
		add_child(list[i])
	var people := list[0] is SwimmerView
	var dir: Vector3 = {"top": Vector3(0, 1, 0.01), "front": Vector3(0, 0.45, -1), "side": Vector3(1, 0.3, 0), "back": Vector3(0, 0.3, 1),
		"three": Vector3(-0.5, 0.75, -0.9), "row": Vector3(0, 0.95, -1), "low": Vector3(-0.75, 0.12, -0.9), "game": Vector3(0, 26, 14.5), "island": Vector3(0.1, 0.6, 1)}.get(OS.get_environment("VIEW"), Vector3(0, 26, 14.5))
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	add_child(cam)
	# Flat-on and never more than 28 m away: air (bible LT-8) starts at 31 m and used to wash the line-up out.
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(4.0, list.size() * gap) * float(OS.get_environment("ZOOM") if OS.get_environment("ZOOM") != "" else "1.05")
	var aim := Vector3(0, float(OS.get_environment("AIM")) if OS.get_environment("AIM") != "" else (2.0 if people else 0.3), 0)
	cam.look_at_from_position(dir.normalized() * 24.0 + aim, aim)
	if OS.get_environment("CLAY") != "":  # judge the form alone: plain grey, or CLAY=black for silhouettes
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("b9b4ae")
		if OS.get_environment("CLAY") == "black":
			m.albedo_color = Color.BLACK
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for g: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
			g.material_override = m
	for i in 6:
		for n in list.size():  # posed every frame, like the game: a pose set before the node is in the tree isn't drawn
			if people:
				_sim.t = t + n * 0.37
				(list[n] as SwimmerView).sync(_sim, 0.0)
			else:
				(list[n] as SharkView).idle(t, 5.0, float(OS.get_environment("OPEN")) if OS.get_environment("OPEN") != "" else 0.08, float(OS.get_environment("LICK")), float(OS.get_environment("ROLL")))
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/out"))
	var out := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "characters"
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://tools/out/%s.png" % out))
	get_tree().quit()
