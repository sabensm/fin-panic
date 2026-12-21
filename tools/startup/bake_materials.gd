extends Node
## Collects every 3D material the game builds in code (StandardMaterial3D and ShaderMaterial on meshes, multimeshes,
## particles, overlays, the sky) while the game runs for a few seconds, and saves one quad per distinct shader into
## res://assets/shader_bake/materials.tscn. That scene ships in the pack, so the export's shader baker
## (export_presets.cfg shader_baker/enabled) precompiles those shaders and the phone doesn't on first launch.
## Materials saved in .tres/.tscn/.glb files are baked anyway; this is for the ones made in code.
## Rerun after adding a code-built material or changing a material's switches, and commit the scene:
##   godot --path . res://tools/startup/bake_materials.tscn --resolution 360x780
## Env: SCENES=res://a.tscn,res://b.tscn (default GameServices.BOOT_MAIN), SECS=8 (how long each runs).
## A game with screens that only open on a tap can add a tools/startup/bake_drive.gd with
## `static func drive(scene: Node, tree: SceneTree) -> void` (awaitable): it runs while materials are collected.
## Uses a GPU window (not --headless): the shader baker and the game's own materials want the renderer.
const OUT := "res://assets/shader_bake/materials.tscn"
const DRIVE := "res://tools/startup/bake_drive.gd"
var _seen := {}
var _order: Array = []
var _running := false


func _ready() -> void:
	var scenes := OS.get_environment("SCENES").split(",", false)
	if scenes.is_empty():
		scenes = PackedStringArray([GameServices.BOOT_MAIN])
	var secs := float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 8.0
	for path in scenes:
		var packed := load(path) as PackedScene
		if packed == null:
			push_error("bake_materials: can't load " + path)
			continue
		var s := packed.instantiate()
		get_tree().root.add_child.call_deferred(s)
		await get_tree().process_frame
		_running = true
		_sample(secs)
		if ResourceLoader.exists(DRIVE):
			await load(DRIVE).drive(s, get_tree())
		await get_tree().create_timer(secs).timeout
		_running = false
		_collect(get_tree().root)
		s.queue_free()
		await get_tree().process_frame
	_save()
	get_tree().quit()


func _sample(secs: float) -> void:
	var t := 0.0
	while _running and t < secs + 60.0:
		_collect(get_tree().root)
		await get_tree().create_timer(0.5).timeout
		t += 0.5


func _collect(n: Node) -> void:
	if n is GeometryInstance3D:
		_take(n.material_override)
		_take(n.material_overlay)
	if n is MeshInstance3D:
		for i in n.get_surface_override_material_count():
			_take(n.get_surface_override_material(i))
		_mesh(n.mesh)
	elif n is MultiMeshInstance3D and n.multimesh:
		_mesh(n.multimesh.mesh)
	elif n is CPUParticles3D:
		_mesh(n.mesh)
	elif n is GPUParticles3D:
		_take(n.process_material)
		for i in n.draw_passes:
			_mesh(n.get_draw_pass_mesh(i))
	if n is Viewport and n.world_3d and n.world_3d.environment:
		_env(n.world_3d.environment)
	if n is WorldEnvironment:
		_env(n.environment)
	for c in n.get_children(true):
		_collect(c)


func _env(e: Environment) -> void:
	if e and e.sky:
		_take(e.sky.sky_material)


func _mesh(m: Mesh) -> void:
	if m == null:
		return
	for i in m.get_surface_count():
		_take(m.surface_get_material(i))


func _take(m: Material) -> void:
	if m == null or not (m is BaseMaterial3D or m is ShaderMaterial):
		return
	var key := _key(m)
	if key.is_empty() or _seen.has(key):
		return
	_seen[key] = true
	_order.append(m)
	_take(m.next_pass)


## What decides the generated shader: the code of a ShaderMaterial; for a BaseMaterial3D its switches (bools, enums,
## flags, which textures are set), not colours or amounts.
func _key(m: Material) -> String:
	if m is ShaderMaterial:
		var sh: Shader = m.shader
		return "S:" + sh.code if sh else ""
	var parts := PackedStringArray([m.get_class()])
	for p in m.get_property_list():
		if not (p.usage & PROPERTY_USAGE_STORAGE):
			continue
		var v: Variant = m.get(p.name)
		match typeof(v):
			TYPE_BOOL, TYPE_INT:
				parts.append("%s=%s" % [p.name, v])
			TYPE_OBJECT:
				if p.name != "next_pass":
					parts.append("%s=%s" % [p.name, v != null])
	return "|".join(parts)


func _save() -> void:
	var root := Node3D.new()
	root.name = "ShaderBake"
	for i in _order.size():
		var mi := MeshInstance3D.new()
		mi.name = "M%02d" % i
		mi.mesh = QuadMesh.new()
		mi.material_override = (_order[i] as Material).duplicate()
		root.add_child(mi)
		mi.owner = root
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var ps := PackedScene.new()
	ps.pack(root)
	var err := ResourceSaver.save(ps, OUT)
	print("bake_materials: %d distinct shaders -> %s (err %d)" % [_order.size(), OUT, err])
	root.free()
