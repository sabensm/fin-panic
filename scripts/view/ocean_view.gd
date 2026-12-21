class_name OceanView
extends Node3D
## Draws a RunSim: the ocean, islands, swimmer, sharks, pickups and hazards, all built from primitive meshes (no art
## files yet, brief: placeholder art). Reads the sim every frame; never changes it. Sim (x, y) -> world (x, 0, -y).

const WATER := Color("2ec4d6")
const SAND := Color("e2b35f")
const SAND_WET := Color("d9b86a")
const FLOOR := Color("0f6f86")

var sim: RunSim
var cam: Camera3D
var cam_x := 0.0
var cam_y := 0.0
var shake := 0.0

var _water: MeshInstance3D
var _floor: MeshInstance3D
var _water_mat: ShaderMaterial
var _nodes := {}  ## id -> Node3D (islands, items)
var _sharks := {}  ## id -> Node3D
var _swimmer: Node3D
var _parts := {}  ## swimmer parts by name
var _buoys: MultiMeshInstance3D
var _best_line: Node3D
var _wave: Node3D
var _meg_shadow: Node3D
var _cap: Node3D
var _cap_v := Vector3.ZERO
var _fx: Array[Dictionary] = []  ## short-lived rings and splashes
var _mats := {}
var _stroke := 0.0
var _gulp_t := -1.0


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("7fd6ea")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("dff6ff")
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58.0, -35.0, 0.0)
	sun.light_energy = 0.85
	sun.light_color = Color("fff4dc")
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.45
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 40.0
	cam.far = 220.0
	add_child(cam)
	_build_water()
	_build_buoys()
	_best_line = _make_best_line()
	add_child(_best_line)


func set_sim(s: RunSim) -> void:
	sim = s
	for n: Node in _nodes.values():
		n.queue_free()
	_nodes.clear()
	for n: Node in _sharks.values():
		n.queue_free()
	_sharks.clear()
	for f in _fx:
		f.node.queue_free()
	_fx.clear()
	if _swimmer:
		_swimmer.queue_free()
	if _cap:
		_cap.queue_free()
		_cap = null
	if _wave:
		_wave.queue_free()
		_wave = null
	if _meg_shadow:
		_meg_shadow.queue_free()
		_meg_shadow = null
	_swimmer = _make_swimmer()
	add_child(_swimmer)
	_gulp_t = -1.0
	cam_x = sim.pos.x * 0.5
	cam_y = sim.pos.y
	_best_line.visible = sim.best > 1.0
	_best_line.position = Vector3(0.0, 0.03, -sim.best)
	_update_camera(0.0, true)
	_process(0.0)


func w(p: Vector2, h := 0.0) -> Vector3:
	return Vector3(p.x, h, -p.y)


func _process(dt: float) -> void:
	if sim == null:
		return
	_sync_islands()
	_sync_items(dt)
	_sync_sharks(dt)
	_sync_swimmer(dt)
	_sync_meg(dt)
	_step_fx(dt)
	_update_camera(dt)
	var c := Vector3(cam_x, 0.0, -cam_y - 15.0)
	_water.position = Vector3(c.x, 0.0, c.z)
	_floor.position = Vector3(c.x, -2.6, c.z)
	_buoys.position = Vector3(0.0, 0.0, -floorf(cam_y / 3.0) * 3.0)


func _update_camera(dt: float, snap := false) -> void:
	var tx := sim.pos.x * 0.55
	var ty := sim.pos.y
	if snap:
		cam_x = tx
		cam_y = ty
	else:
		cam_x = lerpf(cam_x, tx, 1.0 - exp(-dt * 4.0))
		cam_y = lerpf(cam_y, ty, 1.0 - exp(-dt * 8.0))
	shake = maxf(0.0, shake - dt * 2.5)
	var sh := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * shake * shake * 0.6
	var look := Vector3(cam_x, 0.0, -cam_y - 3.5)
	cam.position = Vector3(cam_x, 26.0, -cam_y + 11.0) + sh
	cam.look_at(look + sh, Vector3.UP)


## Where a sim point lands on screen (for the HUD's labels and the off-screen shark marker).
func screen_of(p: Vector2, h := 0.0) -> Vector2:
	return cam.unproject_position(w(p, h))


func on_screen(p: Vector2) -> bool:
	var sp := screen_of(p)
	var r := get_viewport().get_visible_rect()
	return r.grow(-30.0).has_point(sp) and not cam.is_position_behind(w(p))


# --- Materials -------------------------------------------------------------------------------------------------

func mat(c: Color, unshaded := false, alpha := 1.0) -> StandardMaterial3D:
	var key := "%s%s%s" % [c.to_html(), unshaded, alpha]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, alpha)
	m.roughness = 0.85
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m


func part(mesh: Mesh, c: Color, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE, parent: Node3D = null,
		unshaded := false, alpha := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(c, unshaded, alpha)
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	if alpha < 1.0 or unshaded:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent:
		parent.add_child(mi)
	return mi


func sphere(r: float, segs := 12) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = segs
	m.rings = segs / 2
	return m


func capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 12
	m.rings = 4
	return m


func cyl(top: float, bottom: float, h: float, segs := 20) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = segs
	m.rings = 1
	return m


func box(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m


func prism(s: Vector3, left := 0.5) -> PrismMesh:
	var m := PrismMesh.new()
	m.size = s
	m.left_to_right = left
	return m


func torus(inner: float, outer: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 24
	m.ring_segments = 10
	return m


# --- Water, buoys, best line -----------------------------------------------------------------------------------

func _build_water() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 base : source_color;
uniform vec4 light : source_color;
uniform float alpha = 0.72;
uniform float dip = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float a = sin(p.x * 0.55 + TIME * 1.1 + sin(p.y * 0.35 + TIME * 0.4) * 1.6);
	float b = sin(p.y * 0.62 - TIME * 0.9 + sin(p.x * 0.42) * 1.4);
	float r = a * b;
	float glint = smoothstep(0.62, 0.9, r);
	vec3 col = mix(base.rgb, light.rgb, 0.14 + 0.16 * r) + glint * 0.18;
	col = mix(col, col * vec3(0.55, 0.6, 0.75), dip);
	ALBEDO = col;
	ALPHA = alpha + glint * 0.15;
}
"""
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = sh
	_water_mat.set_shader_parameter("base", WATER)
	_water_mat.set_shader_parameter("light", Color("7ff0ef"))
	_water_mat.render_priority = 1
	var pm := PlaneMesh.new()
	pm.size = Vector2(120.0, 140.0)
	_water = MeshInstance3D.new()
	_water.mesh = pm
	_water.material_override = _water_mat
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water)
	var fm := PlaneMesh.new()
	fm.size = Vector2(120.0, 140.0)
	_floor = MeshInstance3D.new()
	_floor.mesh = fm
	_floor.material_override = mat(FLOOR, true)
	add_child(_floor)


func _build_buoys() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = sphere(0.32, 10)
	var n := 2 * 40
	mm.instance_count = n
	for i in 40:
		for side in 2:
			var idx := i * 2 + side
			var x := Tune.LANE_HALF + 0.9 if side == 0 else -Tune.LANE_HALF - 0.9
			mm.set_instance_transform(idx, Transform3D(Basis(), Vector3(x, 0.08, 30.0 - i * 3.0)))
			mm.set_instance_color(idx, Color("ff4d4d") if i % 2 == 0 else Color.WHITE)
	_buoys = MultiMeshInstance3D.new()
	_buoys.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.6
	_buoys.material_override = m
	add_child(_buoys)
	# The rope between them.
	for side in [-1.0, 1.0]:
		var rope := part(box(Vector3(0.06, 0.06, 130.0)), Color("fff2c4"), Vector3(side * (Tune.LANE_HALF + 0.9), 0.05, -50.0))
		_buoys.add_child(rope)


func _make_best_line() -> Node3D:
	var n := Node3D.new()
	part(box(Vector3(Tune.LANE_HALF * 2.0 + 2.0, 0.05, 0.35)), Color("ffd23f"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n, true)
	for side in [-1.0, 1.0]:
		var flag := Node3D.new()
		flag.position = Vector3(side * (Tune.LANE_HALF + 0.9), 0.0, 0.0)
		part(cyl(0.06, 0.06, 2.4, 6), Color("8a6a3a"), Vector3(0, 1.2, 0), Vector3.ZERO, Vector3.ONE, flag)
		part(prism(Vector3(1.1, 0.7, 0.06), 0.0), Color("ffd23f"), Vector3(-side * 0.55, 2.05, 0), Vector3(0, 0, -side * 90.0), Vector3.ONE, flag, true)
		n.add_child(flag)
	var l := Label3D.new()
	l.text = "BEST"
	l.font_size = 96
	l.pixel_size = 0.012
	l.outline_size = 20
	l.modulate = Color("ffd23f")
	l.outline_modulate = Color("6b4b00")
	l.rotation_degrees = Vector3(-90, 0, 0)
	l.position = Vector3(0, 0.08, 0.9)
	n.add_child(l)
	return n


# --- Islands ---------------------------------------------------------------------------------------------------

func _sync_islands() -> void:
	var live := {}
	for isl in sim.islands:
		live[isl.id] = true
		if not _nodes.has(isl.id):
			var n := _make_island(isl)
			add_child(n)
			_nodes[isl.id] = n
	for id: int in _nodes.keys():
		if not live.has(id) and _nodes[id].has_meta("island"):
			_nodes[id].queue_free()
			_nodes.erase(id)


func _make_island(isl: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.set_meta("island", true)
	var r := float(isl.r)
	n.position = w(Vector2(isl.x, isl.y))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(isl.id) * 7919
	# Shallows: a sand cone under the water, so the water lightens near the island.
	part(cyl(r + 1.2, r + 4.5, 2.4, 28), SAND_WET, Vector3(0, -1.35, 0), Vector3.ZERO, Vector3.ONE, n)
	match isl.kind:
		&"beach":
			part(cyl(r, r + 0.8, 0.5, 32), SAND, Vector3(0, 0.1, 0), Vector3.ZERO, Vector3.ONE, n)
			part(box(Vector3(30.0, 0.5, 9.0)), SAND.darkened(0.12), Vector3(0, 0.1, 4.0), Vector3.ZERO, Vector3.ONE, n)
			_umbrella(n, Vector3(-3.2, 0.3, 2.0), Color("ff6b6b"))
			_umbrella(n, Vector3(3.6, 0.3, 3.2), Color("4dabf7"))
			part(box(Vector3(1.6, 0.08, 0.8)), Color("ffe066"), Vector3(-2.2, 0.38, 2.9), Vector3(0, 20, 0), Vector3.ONE, n)
		&"raft":
			for i in 5:
				part(capsule(0.22, 3.4), Color("b07a45"), Vector3(-0.9 + i * 0.45, 0.1, 0), Vector3(90, 0, 0), Vector3.ONE, n)
			part(cyl(0.35, 0.35, 0.7, 12), Color("c0392b"), Vector3(0.6, 0.5, -0.8), Vector3.ZERO, Vector3.ONE, n)
			part(cyl(0.05, 0.05, 2.2, 6), Color("7a5530"), Vector3(-0.4, 1.2, 0.6), Vector3.ZERO, Vector3.ONE, n)
			part(prism(Vector3(1.0, 1.2, 0.05), 0.0), Color.WHITE, Vector3(0.1, 1.5, 0.6), Vector3.ZERO, Vector3.ONE, n)
		_:
			part(cyl(r * 0.92, r + 0.3, 0.55, 28), SAND, Vector3(0, 0.12, 0), Vector3.ZERO, Vector3.ONE, n)
			part(cyl(r * 0.55, r * 0.92, 0.25, 22), SAND.lightened(0.12), Vector3(0, 0.45, 0), Vector3.ZERO, Vector3.ONE, n)
	match isl.kind:
		&"palm":
			_palm(n, Vector3(rng.randf_range(-0.6, 0.6), 0.5, rng.randf_range(-0.6, 0.6)), rng)
			if r > 3.0:
				_palm(n, Vector3(1.3, 0.5, 0.9), rng)
			part(sphere(0.25), Color("6b4423"), Vector3(-0.9, 0.6, 1.1), Vector3.ZERO, Vector3.ONE, n)
		&"lighthouse":
			part(sphere(1.0, 8), Color("8d99ae"), Vector3(-1.2, 0.4, 0.6), Vector3.ZERO, Vector3(1.2, 0.6, 1.0), n)
			part(sphere(0.8, 8), Color("7a869a"), Vector3(1.4, 0.35, -0.7), Vector3.ZERO, Vector3(1.0, 0.6, 1.2), n)
			for i in 4:
				part(cyl(0.62 - i * 0.06, 0.68 - i * 0.06, 0.7, 14), Color("ef476f") if i % 2 == 0 else Color.WHITE,
					Vector3(0.2, 0.85 + i * 0.7, -0.2), Vector3.ZERO, Vector3.ONE, n)
			part(cyl(0.5, 0.5, 0.5, 14), Color("fff3b0"), Vector3(0.2, 3.65, -0.2), Vector3.ZERO, Vector3.ONE, n, true)
			part(cyl(0.0, 0.62, 0.55, 14), Color("ef476f"), Vector3(0.2, 4.15, -0.2), Vector3.ZERO, Vector3.ONE, n)
		&"sandbar":
			for i in 3:
				var a := rng.randf() * TAU
				var star := part(prism(Vector3(0.45, 0.45, 0.08)), Color("ff8c42"), Vector3(cos(a) * r * 0.5, 0.5, sin(a) * r * 0.5),
					Vector3(-90, rng.randf() * 360.0, 0), Vector3.ONE, n)
				star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_umbrella(n, Vector3(0.4, 0.5, 0.0), Color("ffd43b"))
			part(box(Vector3(1.4, 0.06, 0.7)), Color("74c0fc"), Vector3(-0.9, 0.6, 0.8), Vector3(0, -25, 0), Vector3.ONE, n)
	return n


func _palm(n: Node3D, at: Vector3, rng: RandomNumberGenerator) -> void:
	var lean := rng.randf_range(-14.0, 14.0)
	var trunk := Node3D.new()
	trunk.position = at
	trunk.rotation_degrees = Vector3(lean, rng.randf() * 360.0, rng.randf_range(-10.0, 10.0))
	n.add_child(trunk)
	for i in 4:
		part(cyl(0.16, 0.2, 0.62, 8), Color("9c6b3f") if i % 2 == 0 else Color("85582f"), Vector3(0, 0.3 + i * 0.6, 0), Vector3.ZERO, Vector3.ONE, trunk)
	for i in 6:
		var leaf := Node3D.new()
		leaf.position = Vector3(0, 2.6, 0)
		leaf.rotation_degrees = Vector3(0, i * 60.0 + rng.randf_range(-10, 10), 0)
		trunk.add_child(leaf)
		part(box(Vector3(0.55, 0.08, 1.9)), Color("2b9348") if i % 2 == 0 else Color("55a630"), Vector3(0, -0.25, 0.85), Vector3(-18, 0, 0), Vector3.ONE, leaf)
	part(sphere(0.18), Color("6b4423"), Vector3(0.18, 2.45, 0.1), Vector3.ZERO, Vector3.ONE, trunk)
	part(sphere(0.18), Color("6b4423"), Vector3(-0.15, 2.42, -0.12), Vector3.ZERO, Vector3.ONE, trunk)


func _umbrella(n: Node3D, at: Vector3, c: Color) -> void:
	part(cyl(0.04, 0.04, 1.8, 6), Color.WHITE, at + Vector3(0, 0.9, 0), Vector3.ZERO, Vector3.ONE, n)
	part(cyl(0.05, 1.1, 0.45, 12), c, at + Vector3(0, 1.85, 0), Vector3.ZERO, Vector3.ONE, n)


# --- Items -----------------------------------------------------------------------------------------------------

func _sync_items(dt: float) -> void:
	var live := {}
	for it in sim.items:
		live[it.id] = true
		var n: Node3D = _nodes.get(it.id)
		if n == null:
			n = _make_item(it)
			add_child(n)
			_nodes[it.id] = n
		var p := w(Vector2(it.x, it.y))
		match it.kind:
			&"coconut", &"tube", &"ink", &"surfboard":
				n.position = p + Vector3(0, 0.15 + sin(sim.t * 3.0 + it.id) * 0.1, 0)
				n.rotation.y += dt * 1.2
			&"jelly":
				n.position = p + Vector3(0, sin(sim.t * 2.0 + it.id) * 0.05, 0)
				var pulse := 1.0 + sin(sim.t * 4.0 + it.id) * 0.08
				n.scale = Vector3(pulse, 1.0 / pulse, pulse)
			&"junk":
				var wob := float(it.get("wobble", 0.0))
				n.position = p + Vector3(sin(sim.t * 30.0) * 0.08 * wob, 0.05 + sin(sim.t * 2.0 + it.id) * 0.06, 0)
				if it.flying:
					n.rotation.y += dt * 9.0
				else:
					n.rotation.z = sin(sim.t * 25.0) * 0.25 * wob
			&"current":
				var arrows: Node3D = n.get_child(1)
				var dir := float(it.dir)
				var len := float(it.len)
				for i in arrows.get_child_count():
					var a: Node3D = arrows.get_child(i)
					var f := fposmod(float(i) / arrows.get_child_count() + sim.t * 0.35 * dir, 1.0)
					a.position = Vector3(0, 0.04, -f * len)
	for id: int in _nodes.keys():
		if not live.has(id) and not _nodes[id].has_meta("island"):
			_nodes[id].queue_free()
			_nodes.erase(id)


func _make_item(it: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.position = w(Vector2(it.x, it.y))
	if it.kind in [&"coconut", &"tube", &"ink", &"surfboard", &"jelly", &"junk"]:
		n.scale = Vector3.ONE * 1.4
	match it.kind:
		&"coconut":
			part(sphere(0.38), Color("7a4a24"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
			for i in 3:
				part(sphere(0.07), Color("2b1a0e"), Vector3(-0.12 + i * 0.12, 0.33, 0.12 - abs(i - 1) * 0.08), Vector3.ZERO, Vector3.ONE, n)
			_ring(n, Color("ffe066"))
		&"tube":
			part(torus(0.32, 0.62), Color("ff6b35"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
			for i in 4:
				part(box(Vector3(0.18, 0.34, 0.34)), Color.WHITE, Vector3(cos(i * PI / 2) * 0.47, 0, sin(i * PI / 2) * 0.47), Vector3(0, -i * 90, 0), Vector3.ONE, n)
			_ring(n, Color("ffe066"))
		&"ink":
			part(sphere(0.36), Color("9d4edd"), Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1.0, 1.0, 1.25), n)
			for i in 4:
				part(capsule(0.07, 0.6), Color("7b2cbf"), Vector3(-0.22 + i * 0.15, 0, 0.42), Vector3(90, 0, 0), Vector3.ONE, n)
			part(sphere(0.1), Color.WHITE, Vector3(-0.14, 0.38, -0.12), Vector3.ZERO, Vector3.ONE, n)
			part(sphere(0.1), Color.WHITE, Vector3(0.14, 0.38, -0.12), Vector3.ZERO, Vector3.ONE, n)
			part(sphere(0.05), Color.BLACK, Vector3(-0.14, 0.46, -0.16), Vector3.ZERO, Vector3.ONE, n)
			part(sphere(0.05), Color.BLACK, Vector3(0.14, 0.46, -0.16), Vector3.ZERO, Vector3.ONE, n)
			_ring(n, Color("ffe066"))
		&"surfboard":
			part(capsule(0.3, 2.0), Color("ffd43b"), Vector3.ZERO, Vector3(90, 0, 0), Vector3(1.0, 1.0, 0.25), n)
			part(box(Vector3(0.12, 0.1, 1.8)), Color("e8590c"), Vector3(0, 0.06, 0), Vector3.ZERO, Vector3.ONE, n)
			_ring(n, Color("ffe066"))
		&"jelly":
			n.scale = Vector3.ONE * 1.6
			part(sphere(0.5, 14), Color("ff5fc8"), Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1.0, 0.6, 1.0), n, true, 0.85)
			part(sphere(0.25, 10), Color("ffd6f3"), Vector3(0, 0.25, 0), Vector3.ZERO, Vector3(1.0, 0.5, 1.0), n, true)
			part(sphere(0.07), Color.BLACK, Vector3(-0.15, 0.33, -0.3), Vector3.ZERO, Vector3.ONE, n, true)
			part(sphere(0.07), Color.BLACK, Vector3(0.15, 0.33, -0.3), Vector3.ZERO, Vector3.ONE, n, true)
			for i in 5:
				var a := i * TAU / 5.0
				part(capsule(0.05, 0.9), Color("ff6fc8"), Vector3(cos(a) * 0.3, -0.2, sin(a) * 0.3 + 0.3), Vector3(70, 0, 0), Vector3.ONE, n)
		&"seaweed":
			var r := float(it.r)
			part(cyl(r, r, 0.05, 20), Color("1b4332"), Vector3(0, -0.25, 0), Vector3.ZERO, Vector3.ONE, n, true, 0.55)
			var rng := RandomNumberGenerator.new()
			rng.seed = int(it.id)
			for i in int(r * 5.0):
				var a := rng.randf() * TAU
				var d := sqrt(rng.randf()) * r * 0.9
				part(capsule(0.12, rng.randf_range(0.8, 1.6)), Color("2d6a4f") if i % 2 == 0 else Color("40916c"),
					Vector3(cos(a) * d, 0.02, sin(a) * d), Vector3(90, rng.randf() * 180.0, 0), Vector3(1.0, 1.0, 0.3), n)
		&"current":
			n.position = w(Vector2(it.x, it.y))
			var len := float(it.len)
			part(box(Vector3(Tune.CURRENT_HALF_W * 2.0, 0.02, len)), Color("b8f2ff"), Vector3(0, 0.02, -len * 0.5),
				Vector3.ZERO, Vector3.ONE, n, true, 0.3)
			var arrows := Node3D.new()
			n.add_child(arrows)
			var dir := float(it.dir)
			for i in int(len / 2.5):
				var a := Node3D.new()
				arrows.add_child(a)
				for s in [-1.0, 1.0]:
					part(box(Vector3(0.18, 0.04, 1.2)), Color("e7fbff"), Vector3(s * 0.35, 0, 0), Vector3(0, s * dir * 40.0, 0), Vector3.ONE, a, true, 0.85)
		&"junk":
			if it.get("log", false):
				part(capsule(0.35, 2.2), Color("8b5a2b"), Vector3.ZERO, Vector3(0, 0, 90), Vector3.ONE, n)
				part(cyl(0.3, 0.3, 0.02, 12), Color("d4a373"), Vector3(1.1, 0, 0), Vector3(0, 0, 90), Vector3.ONE, n)
			else:
				part(cyl(0.45, 0.45, 1.0, 14), Color("c1121f"), Vector3.ZERO, Vector3(90, 0, 0), Vector3.ONE, n)
				for z in [-0.3, 0.3]:
					part(cyl(0.47, 0.47, 0.08, 14), Color("3d3d3d"), Vector3(0, 0, z), Vector3(90, 0, 0), Vector3.ONE, n)
	return n


func _ring(n: Node3D, c: Color) -> void:
	part(torus(0.7, 0.8), c, Vector3(0, -0.12, 0), Vector3.ZERO, Vector3.ONE, n, true, 0.6)


# --- Swimmer ---------------------------------------------------------------------------------------------------

func _make_swimmer() -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	_parts.body = body
	var skin := Color("f1c27d")
	# Lying in the water, head toward -Z (forward).
	_parts.torso = part(capsule(0.26, 1.0), Color("ffbe0b"), Vector3(0, -0.05, 0.15), Vector3(90, 0, 0), Vector3(1.0, 1.0, 0.75), body)
	_parts.head = part(sphere(0.24), skin, Vector3(0, 0.1, -0.5), Vector3.ZERO, Vector3.ONE, body)
	_parts.cap = part(sphere(0.25), Color("ff3b30"), Vector3(0, 0.16, -0.53), Vector3.ZERO, Vector3(1.0, 0.75, 1.0), body)
	part(sphere(0.07), Color("1d1d1d"), Vector3(-0.09, 0.2, -0.7), Vector3.ZERO, Vector3.ONE, body)
	part(sphere(0.07), Color("1d1d1d"), Vector3(0.09, 0.2, -0.7), Vector3.ZERO, Vector3.ONE, body)
	for side in [-1.0, 1.0]:
		var sh := Node3D.new()
		sh.position = Vector3(side * 0.3, 0.02, -0.2)
		body.add_child(sh)
		part(capsule(0.09, 0.75), skin, Vector3(0, 0, -0.33), Vector3(90, 0, 0), Vector3.ONE, sh)
		_parts["arm%d" % int(side)] = sh
		var hip := Node3D.new()
		hip.position = Vector3(side * 0.13, -0.08, 0.6)
		body.add_child(hip)
		part(capsule(0.1, 0.8), skin, Vector3(0, 0, 0.35), Vector3(90, 0, 0), Vector3.ONE, hip)
		_parts["leg%d" % int(side)] = hip
	_parts.tube = part(torus(0.38, 0.66), Color("ff6b35"), Vector3(0, 0.0, -0.05), Vector3.ZERO, Vector3.ONE, root)
	_parts.board = part(capsule(0.32, 2.2), Color("ffd43b"), Vector3(0, -0.12, 0.1), Vector3(90, 0, 0), Vector3(1.0, 1.0, 0.25), root)
	_parts.wake = part(torus(0.55, 0.75), Color.WHITE, Vector3(0, 0.0, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 1.3), root, true, 0.45)
	root.scale = Vector3.ONE * 1.45  # cartoon-big so they read from the high camera
	return root


func _sync_swimmer(dt: float) -> void:
	var s := _swimmer
	var body: Node3D = _parts.body
	var resting := sim.mode == RunSim.Mode.REST
	var caught := sim.mode == RunSim.Mode.CAUGHT
	s.position = w(sim.pos, 0.0)
	_parts.tube.visible = sim.has_tube
	_parts.board.visible = sim.surf_t > 0.0
	_parts.wake.visible = not resting and not caught
	var spd := sim.vel.length()
	_stroke += dt * (2.0 + spd * 1.3) * (1.8 if sim.dash_t > 0.0 else 1.0)
	if resting:
		# Standing on the sand, bouncing on their toes, waving now and then.
		body.rotation_degrees = Vector3(-90, 0, 0)
		body.position = Vector3(0, 0.95 + absf(sin(sim.t * 3.0)) * 0.06, 0)
		_parts.arm1.rotation_degrees = Vector3(-150 + sin(sim.t * 8.0) * 25.0, 0, 0)
		_parts["arm-1"].rotation_degrees = Vector3(-10, 0, 0)
		_parts.leg1.rotation_degrees = Vector3.ZERO
		_parts["leg-1"].rotation_degrees = Vector3.ZERO
		s.rotation.y = 0.0
	else:
		var tired := sim.is_tired() and sim.surf_t <= 0.0 and sim.ride_t <= 0.0
		body.position = Vector3(0, (0.25 if sim.surf_t > 0.0 else 0.0) + sin(_stroke * 2.0) * 0.03, 0)
		if tired:
			# Doggy paddle: head up, little paws.
			body.rotation_degrees = Vector3(28, 0, sin(_stroke * 2.0) * 6.0)
			_parts.arm1.rotation_degrees = Vector3(sin(_stroke * 2.5) * 40.0 + 20.0, 0, 0)
			_parts["arm-1"].rotation_degrees = Vector3(-sin(_stroke * 2.5) * 40.0 + 20.0, 0, 0)
		else:
			body.rotation_degrees = Vector3(0, 0, sin(_stroke) * 14.0)
			_parts.arm1.rotation_degrees = Vector3(fmod(_stroke * 57.3, 360.0), 0, 0)
			_parts["arm-1"].rotation_degrees = Vector3(fmod(_stroke * 57.3 + 180.0, 360.0), 0, 0)
		_parts.leg1.rotation_degrees = Vector3(sin(_stroke * 4.0) * 22.0, 0, 0)
		_parts["leg-1"].rotation_degrees = Vector3(-sin(_stroke * 4.0) * 22.0, 0, 0)
		var lean := clampf(-sim.vel.x * 0.06, -0.45, 0.45)
		s.rotation.y = lerp_angle(s.rotation.y, lean, minf(1.0, dt * 10.0))
		if sim.stun_t > 0.0:
			s.rotation.y += sin(sim.t * 30.0) * 0.4
	if caught:
		if _gulp_t < 0.0:
			_gulp_t = 0.0
		_gulp_t += dt
		s.visible = _gulp_t < 0.25
		if _gulp_t > 0.55 and _cap == null:
			_spit_cap()
	else:
		s.visible = true
	if _cap:
		_cap_v.y -= 14.0 * dt
		_cap.position += _cap_v * dt
		_cap.rotation.x += dt * 9.0
		if _cap.position.y < 0.05:
			_cap.position.y = 0.05
			_cap_v = Vector3.ZERO
			_cap.rotation.x = 0.0


func _spit_cap() -> void:
	_cap = Node3D.new()
	part(sphere(0.25), Color("ff3b30"), Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.6, 1.0), _cap)
	var s := sim.shark
	var p := sim.pos
	if not s.is_empty():
		p = Vector2(s.pos) + Vector2(s.head) * 1.4
	_cap.position = w(p, 0.6)
	_cap_v = Vector3(randf_range(-2.0, 2.0), 7.0, -2.5)
	add_child(_cap)


# --- Sharks ----------------------------------------------------------------------------------------------------

const SHARK_LOOK := {
	&"great_white": {"body": Color("5c677d"), "belly": Color("edf2f4"), "len": 3.2, "w": 0.6, "fin": Vector3(0.34, 1.2, 1.0)},
	&"hammerhead": {"body": Color("3f6e8c"), "belly": Color("e0ecf2"), "len": 3.0, "w": 0.5, "fin": Vector3(0.3, 1.35, 0.7)},
	&"tiger": {"body": Color("c9792b"), "belly": Color("fbe7c6"), "len": 3.1, "w": 0.56, "fin": Vector3(0.3, 1.0, 0.95)},
	&"bull": {"body": Color("6b5e45"), "belly": Color("e9e3d3"), "len": 2.8, "w": 0.72, "fin": Vector3(0.4, 0.85, 1.1)},
}


func _make_shark(type: StringName) -> Node3D:
	var look: Dictionary = SHARK_LOOK[type]
	var root := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var c: Color = look.body
	var L: float = look.len
	var W: float = look.w
	# Head toward -Z. The body sits just under the surface; the fin and the top of the head break it.
	part(capsule(W, L), c, Vector3(0, -0.12, 0.1), Vector3(90, 0, 0), Vector3(1.0, 1.0, 0.7), body)
	part(capsule(W * 0.8, L * 0.45), look.belly, Vector3(0, -0.3, -0.15), Vector3(90, 0, 0), Vector3(1.0, 1.0, 0.5), body)
	var tail := Node3D.new()
	tail.name = "Tail"
	tail.position = Vector3(0, -0.2, L * 0.5 + 0.05)
	body.add_child(tail)
	part(prism(Vector3(1.3, 0.9, 0.12)), c.darkened(0.1), Vector3(0, 0, 0.35), Vector3(-90, 0, 0), Vector3.ONE, tail)
	for side in [-1.0, 1.0]:
		part(prism(Vector3(0.9, 0.55, 0.08)), c.darkened(0.08), Vector3(side * (W + 0.3), -0.3, -0.1), Vector3(-90, 0, side * 70.0), Vector3.ONE, body)
	var fin := Node3D.new()
	fin.name = "Fin"
	body.add_child(fin)
	var fs: Vector3 = look.fin
	var fin_mesh := part(prism(Vector3(fs.z, fs.y, fs.x), 0.25), c.darkened(0.25), Vector3(0, fs.y * 0.5, 0), Vector3(0, 90, 0), Vector3.ONE, fin)
	# White water peeling off the fin, so it reads from above.
	part(prism(Vector3(fs.x * 3.2, 0.06, fs.z * 1.6), 0.5), Color.WHITE, Vector3(0, 0.02, fs.z * 0.55), Vector3(90, 0, 0), Vector3.ONE, fin, true, 0.75)
	if type == &"bull":
		fin_mesh.scale = Vector3(1.0, 1.0, 1.4)
	fin.position = Vector3(0, -0.05, 0.05)
	var face := Node3D.new()
	face.name = "Face"
	face.position = Vector3(0, 0.12, -L * 0.5 + 0.1)
	body.add_child(face)
	if type == &"hammerhead":
		part(capsule(0.28, 2.0), c, Vector3(0, -0.12, -0.15), Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.45), face)
		for side in [-1.0, 1.0]:
			part(sphere(0.2), Color.WHITE, Vector3(side * 0.95, 0.06, -0.15), Vector3.ZERO, Vector3.ONE, face)
			part(sphere(0.1), Color.BLACK, Vector3(side * 0.95, 0.2, -0.22), Vector3.ZERO, Vector3.ONE, face)
		part(capsule(0.07, 0.7), Color.WHITE, Vector3(0, 0.02, -0.38), Vector3(0, 0, 90), Vector3.ONE, face)
	else:
		for side in [-1.0, 1.0]:
			part(sphere(0.21), Color.WHITE, Vector3(side * 0.22, 0.05, 0.1), Vector3.ZERO, Vector3.ONE, face)
			part(sphere(0.1), Color.BLACK, Vector3(side * 0.22, 0.2, 0.05), Vector3.ZERO, Vector3.ONE, face)
		# A big goofy grin across the snout, with a couple of blocky teeth.
		part(capsule(0.08, W * 1.6), Color.WHITE, Vector3(0, -0.05, -0.22), Vector3(0, 0, 90), Vector3.ONE, face)
		for i in 3:
			part(box(Vector3(0.1, 0.1, 0.1)), Color.WHITE, Vector3(-0.15 + i * 0.15, -0.12, -0.24), Vector3.ZERO, Vector3.ONE, face)
	if type == &"tiger":
		var stripes := Node3D.new()
		stripes.name = "Stripes"
		body.add_child(stripes)
		for i in 5:
			part(box(Vector3(W * 1.5, 0.08, 0.16)), Color("3d2b1f"), Vector3(0, W * 0.7 - 0.12, -0.7 + i * 0.4), Vector3.ZERO, Vector3.ONE, stripes)
	if type == &"bull":
		part(sphere(0.35), c.darkened(0.05), Vector3(0, -0.05, -L * 0.42), Vector3.ZERO, Vector3(1.4, 0.8, 1.0), body)
	var bulge := part(torus(0.9, 1.15), Color.WHITE, Vector3(0, 0.02, -L * 0.2), Vector3.ZERO, Vector3.ONE, root, true, 0.6)
	bulge.name = "Bulge"
	var wake := part(torus(0.4, 0.6), Color.WHITE, Vector3(0, 0.0, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 2.2), root, true, 0.35)
	wake.name = "Wake"
	return root


func _sync_sharks(dt: float) -> void:
	var live := {}
	for s in sim.sharks:
		live[s.id] = true
		var n: Node3D = _sharks.get(s.id)
		if n == null:
			n = _make_shark(s.type)
			add_child(n)
			_sharks[s.id] = n
		var body: Node3D = n.get_node("Body")
		var fin: Node3D = body.get_node("Fin")
		var tail: Node3D = body.get_node("Tail")
		var bulge: MeshInstance3D = n.get_node("Bulge")
		var p: Vector2 = s.pos
		n.position = w(p)
		var h: Vector2 = s.head
		var yaw := atan2(-h.x, h.y)  # sim heading -> rotation about Y for a model facing -Z
		n.rotation.y = lerp_angle(n.rotation.y, yaw, minf(1.0, dt * 14.0))
		var swim := sim.t * (6.0 + float(s.speed) * 1.2)
		tail.rotation.y = sin(swim) * 0.45
		var wig := float(s.wiggle)
		body.rotation.z = sin(sim.t * 22.0) * 0.12 * wig
		# Rising: the whole shark comes up from deep water. The fin sinking is the Great White's tell.
		var depth := (1.0 - float(s.fin)) * 0.75
		if s.state == &"rise":
			depth = (1.0 - float(s.fin)) * 1.6
		body.position.y = -depth
		fin.position.y = -0.05 - (1.0 - float(s.fin)) * 0.9 if s.state != &"rise" else -0.05
		bulge.visible = float(s.bulge) > 0.02
		var bs := 0.6 + float(s.bulge) * 0.9 + sin(sim.t * 18.0) * 0.06
		bulge.scale = Vector3(bs, 1.0, bs)
		(n.get_node("Wake") as Node3D).visible = float(s.speed) > 6.0
		if s.type == &"tiger":
			var stripes: Node3D = body.get_node("Stripes")
			stripes.visible = float(s.flash) <= 0.0 or fmod(sim.t, 0.16) < 0.08
		if s.type == &"hammerhead" and s.state == &"hh_pause":
			body.get_node("Face").rotation.y = sin(sim.t * 25.0) * 0.25
		elif s.type == &"hammerhead":
			body.get_node("Face").rotation.y = 0.0
		if s.state == &"gulp":
			var g := float(s.st)
			body.scale = Vector3.ONE * (1.0 + 0.15 * sin(minf(g, 1.2) * 12.0))
			body.position.y = 0.2 * sin(minf(g * 3.0, PI))
		else:
			body.scale = Vector3.ONE
	for id: int in _sharks.keys():
		if not live.has(id):
			_sharks[id].queue_free()
			_sharks.erase(id)


# --- Megalodon -------------------------------------------------------------------------------------------------

func _sync_meg(dt: float) -> void:
	var m := sim.meg
	var dip := 0.0
	if m.is_empty():
		if _wave:
			_wave.queue_free()
			_wave = null
		if _meg_shadow:
			_meg_shadow.queue_free()
			_meg_shadow = null
	else:
		if m.state == &"tell":
			var k := float(m.st) / Tune.MEG_TELL
			dip = sin(k * PI) * 0.7
			if _meg_shadow == null:
				_meg_shadow = Node3D.new()
				part(capsule(3.0, 16.0), Color("06283d"), Vector3.ZERO, Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.5), _meg_shadow, true, 0.75)
				part(prism(Vector3(3.5, 2.5, 0.3)), Color("06283d"), Vector3(7.5, 0, 0), Vector3(-90, 0, 90), Vector3.ONE, _meg_shadow, true, 0.75)
				add_child(_meg_shadow)
			_meg_shadow.position = Vector3(lerpf(-34.0, 34.0, k), -1.6, -sim.pos.y - 22.0)
		else:
			if _meg_shadow:
				_meg_shadow.queue_free()
				_meg_shadow = null
			if _wave == null:
				_wave = Node3D.new()
				part(capsule(1.4, 40.0), Color("48cae4"), Vector3(0, 0.0, 0), Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.6), _wave)
				part(capsule(0.45, 40.0), Color.WHITE, Vector3(0, 0.75, -0.5), Vector3(0, 0, 90), Vector3.ONE, _wave)
				for i in 12:
					part(sphere(0.5, 8), Color.WHITE, Vector3(-18.0 + i * 3.3, 0.9, -0.9), Vector3.ZERO, Vector3.ONE, _wave)
				add_child(_wave)
			_wave.position = Vector3(cam_x, 0.0, -float(m.wave_y))
	_water_mat.set_shader_parameter("dip", dip)


# --- Effects ---------------------------------------------------------------------------------------------------

func splash(p: Vector2, c := Color.WHITE, size := 1.0, life := 0.6) -> void:
	var n := part(torus(0.5 * size, 0.7 * size), c, w(p, 0.03), Vector3.ZERO, Vector3.ONE, null, true, 0.8)
	n.material_override = n.material_override.duplicate()
	add_child(n)
	_fx.append({"node": n, "t": 0.0, "life": life, "grow": 3.0, "a": 0.8})


func ink_cloud(p: Vector2) -> void:
	for i in 6:
		var n := part(sphere(1.0, 10), Color("3c096c"), w(p + Vector2(randf_range(-1.2, 1.2), randf_range(-1.2, 1.2)), 0.1),
			Vector3.ZERO, Vector3(1.0, 0.3, 1.0), null, true, 0.75)
		n.material_override = n.material_override.duplicate()
		add_child(n)
		_fx.append({"node": n, "t": 0.0, "life": Tune.INK_TIME, "grow": 0.6, "a": 0.75})


func _step_fx(dt: float) -> void:
	for f in _fx.duplicate():
		f.t = float(f.t) + dt
		var k := float(f.t) / float(f.life)
		var n: MeshInstance3D = f.node
		if k >= 1.0:
			n.queue_free()
			_fx.erase(f)
			continue
		var s := 1.0 + k * float(f.grow)
		n.scale = Vector3(s, n.scale.y, s)
		var m := n.material_override as StandardMaterial3D
		m.albedo_color.a = (1.0 - k) * float(f.a)


func on_event(e: Dictionary) -> void:
	match e.kind:
		&"push_off":
			splash(Vector2(e.x, e.y), Color.WHITE, 1.2)
		&"dash":
			splash(Vector2(e.x, e.y), Color.WHITE, 0.8, 0.4)
		&"pickup":
			splash(Vector2(e.x, e.y), Color("ffe066"), 1.0, 0.5)
			if e.item == &"ink":
				ink_cloud(Vector2(e.x, e.y))
		&"sting", &"bonk":
			splash(Vector2(e.x, e.y), Color("ff8fd8") if e.kind == &"sting" else Color("ffb703"), 0.8, 0.5)
			shake = maxf(shake, 0.5)
		&"tube_pop":
			splash(Vector2(e.x, e.y), Color("ff6b35"), 1.5, 0.6)
			shake = maxf(shake, 0.6)
		&"caught":
			splash(Vector2(e.x, e.y), Color.WHITE, 1.6, 0.8)
			shake = 1.0
		&"lunge", &"ram":
			splash(Vector2(e.x, e.y), Color.WHITE, 1.0, 0.4)
		&"island":
			splash(sim.pos, Color.WHITE, 1.0, 0.5)
		&"swamped":
			shake = 0.8
		&"meg_wave":
			shake = 0.5
