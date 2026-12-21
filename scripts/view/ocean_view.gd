class_name OceanView
extends Node3D
## Draws a RunSim: the ocean, islands, swimmer, sharks, pickups and hazards, all built from primitive meshes (no art
## files yet, brief: placeholder art). Reads the sim every frame; never changes it. Sim (x, y) -> world (x, 0, -y).

const WATER := Color("2ec4d6")
const SAND := Color("d9a352")
const SAND_WET := Color("d9b86a")
const FLOOR := Color("1d8aa0")

const CAUSTIC := """
float caustic(vec2 p, float t) {
	vec2 q = mod(p, 6.2831853) - 250.0;
	vec2 i = q;
	float c = 1.0;
	float inten = 0.005;
	for (int n = 0; n < 4; n++) {
		float tt = t * (1.0 - (3.5 / float(n + 1)));
		i = q + vec2(cos(tt - i.x) + sin(tt + i.y), sin(tt - i.y) + cos(tt + i.x));
		c += 1.0 / length(vec2(q.x / (sin(i.x + tt) / inten), q.y / (cos(i.y + tt) / inten)));
	}
	c /= 4.0;
	c = 1.17 - pow(c, 1.4);
	return clamp(pow(abs(c), 8.0), 0.0, 1.0);
}
"""

const WATER_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float dip = 0.0;
varying vec3 wp;
""" + CAUSTIC + """
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	// Toward the top of the screen (far away) the sea turns lighter and bluer, like looking across it.
	float far = clamp((CAMERA_POSITION_WORLD.z - wp.z - 8.0) / 40.0, 0.0, 1.0);
	vec3 near_col = vec3(0.05, 0.62, 0.74);
	vec3 far_col = vec3(0.30, 0.78, 0.90);
	vec3 col = mix(near_col, far_col, far);
	// Surface ripples: soft bright web lines drifting with the swell.
	float c1 = caustic(p * 0.42 + vec2(TIME * 0.05, TIME * 0.03), TIME * 0.5 + 23.0);
	float c2 = caustic(p * 0.23 - vec2(TIME * 0.02, 0.0), TIME * 0.35 + 7.0);
	col += vec3(0.55, 0.95, 1.0) * (c1 * 0.22 + c2 * 0.12);
	// Sun sparkle: tiny glints that flick on and off.
	float g = sin(p.x * 3.1 + TIME * 2.3) * sin(p.y * 2.7 - TIME * 1.9) * sin((p.x + p.y) * 1.7 + TIME * 1.3);
	float glint = smoothstep(0.82, 0.98, g) * (0.4 + 0.6 * far);
	col += glint * 0.55;
	col = mix(col, col * vec3(0.45, 0.5, 0.7), dip);
	ALBEDO = col;
	ALPHA = clamp(0.62 + far * 0.25 + c1 * 0.1 + glint * 0.3, 0.0, 1.0);
}
"""

const FLOOR_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform vec4 base : source_color;
varying vec3 wp;
""" + CAUSTIC + """
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float c = caustic(wp.xz * 0.55 + vec2(TIME * 0.04), TIME * 0.6);
	float c2 = caustic(wp.xz * 0.31 - vec2(TIME * 0.03), TIME * 0.45 + 11.0);
	// Deeper parts darker (sand cones slope down to the floor).
	float depth = clamp(-wp.y / 2.6, 0.0, 1.0);
	vec3 col = base.rgb * mix(1.15, 0.8, depth);
	col += vec3(1.0, 1.0, 0.92) * (c * 0.35 + c2 * 0.2) * mix(1.0, 0.6, depth);
	ALBEDO = col;
}
"""

## The strike lane a shark is about to use: red-orange chevrons racing along it, getting stronger to the strike.
const LANE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float warn = 0.0;
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float along = UV.y;
	float chev = fract(along * 5.0 + x * 0.6 + TIME * 3.0);
	float stripe = smoothstep(0.0, 0.08, chev) * (1.0 - smoothstep(0.35, 0.45, chev));
	float edge = 1.0 - smoothstep(0.75, 1.0, x);
	float fade = smoothstep(0.0, 0.15, along) * (1.0 - smoothstep(0.8, 1.0, along));
	vec3 col = mix(vec3(1.0, 0.62, 0.12), vec3(1.0, 0.2, 0.2), warn);
	ALBEDO = col;
	ALPHA = edge * fade * (0.25 + stripe * 0.7) * (0.45 + 0.55 * warn);
}
"""

## A floating fishing net: a brown mesh you can see the water through. torn opens a hole in it.
const NET_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float torn = 0.0;
uniform vec2 size = vec2(5.0, 3.0);
void fragment() {
	vec2 p = UV * size;
	vec2 g = abs(fract(p * 1.6 + vec2(p.y * 0.35, 0.0)) - 0.5);
	float line = 1.0 - smoothstep(0.05, 0.11, min(g.x, g.y));
	float edge = 1.0 - smoothstep(0.0, 0.06, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)));
	vec2 c = UV - vec2(0.5, 0.55);
	float hole = torn * (1.0 - smoothstep(0.18, 0.26, length(c * vec2(1.0, 1.6)) + sin(atan(c.y, c.x) * 7.0) * 0.03));
	ALBEDO = mix(vec3(0.55, 0.36, 0.18), vec3(0.95, 0.85, 0.55), edge * 0.3);
	ALPHA = max(line * 0.85, edge * 0.7) * (1.0 - hole) + 0.10 * (1.0 - hole);
}
"""

## A whirlpool: arms of foam spiralling into a dark middle.
const WHIRL_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float spin = 1.0;
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	if (r > 1.0) discard;
	float a = atan(c.y, c.x);
	float arms = sin(a * 3.0 + spin * (r * 9.0 - TIME * 5.0));
	float foam = smoothstep(0.55, 0.95, arms) * smoothstep(1.0, 0.55, r) * smoothstep(0.08, 0.3, r);
	vec3 deep = vec3(0.02, 0.22, 0.38);
	vec3 col = mix(vec3(0.10, 0.50, 0.66), deep, smoothstep(0.9, 0.0, r));
	col = mix(col, vec3(0.92, 0.98, 1.0), foam * 0.9);
	ALBEDO = col;
	ALPHA = smoothstep(1.0, 0.8, r) * (0.55 + 0.4 * (1.0 - r)) + foam * 0.3;
}
"""

## A boat's wake: foamy streaks, solid at the boat, fading out behind it.
const WAKE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
void fragment() {
	float head = UV.y;
	float x = abs(UV.x - 0.5) * 2.0;
	float streak = 0.5 + 0.5 * sin(UV.x * 40.0 + UV.y * 6.0 - TIME * 8.0);
	float body = 1.0 - smoothstep(0.55, 1.0, x);
	ALBEDO = vec3(0.95, 1.0, 1.0);
	ALPHA = body * head * head * (0.35 + 0.4 * streak);
}
"""

const FOAM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float r_in = 0.7;
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	float a = atan(d.y, d.x);
	float wob = sin(a * 9.0 + TIME * 1.3) * 0.02 + sin(a * 17.0 - TIME * 2.1) * 0.012;
	float edge = r_in + wob;
	float pulse = 0.5 + 0.5 * sin(TIME * 1.6);
	float band = smoothstep(edge - 0.02, edge + 0.01, r) * (1.0 - smoothstep(edge + 0.04 + pulse * 0.05, edge + 0.1 + pulse * 0.08, r));
	float outer = smoothstep(edge + 0.13, edge + 0.16, r) * (1.0 - smoothstep(edge + 0.18, edge + 0.24, r)) * (1.0 - pulse) * 0.6;
	ALBEDO = vec3(1.0);
	ALPHA = clamp(band * 0.85 + outer, 0.0, 1.0);
}
"""

var sim: RunSim
var cam: Camera3D
var cam_x := 0.0
var cam_y := 0.0
var shake := 0.0
var rest_k := 1.0  ## 0 swimming view .. 1 close-up on the resting swimmer
var title_mode := false  ## the title screen frames the beach wider

var _water: MeshInstance3D
var _floor: MeshInstance3D
var _water_mat: ShaderMaterial
var _floor_shader: Shader
var _foam_shader: Shader
var _nodes := {}  ## id -> Node3D (islands, items)
var _sharks := {}  ## id -> Node3D
var _lanes := {}  ## shark id -> strike-lane MeshInstance3D
var _lane_shader: Shader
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
var _shaders := {}
var _stroke := 0.0
var _gulp_t := -1.0


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("7fd6ea")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("cfefff")
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -40.0, 0.0)
	sun.light_energy = 0.85
	sun.light_color = Color("fff1d6")
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.35
	sun.shadow_blur = 1.5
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
	# Resting (Mike: "you can hardly see our swimmer on the island"): the camera comes down close to them.
	var resting := sim.mode == RunSim.Mode.REST
	var want := (0.45 if title_mode else 1.0) if resting else 0.0
	rest_k = want if snap else move_toward(rest_k, want, dt * (1.1 if resting else 1.8))
	var k := smoothstep(0.0, 1.0, rest_k)
	var rx := lerpf(cam_x, sim.pos.x, k)
	var look := Vector3(rx, 0.0, -cam_y - lerpf(3.5, -0.6, k))
	cam.position = Vector3(rx + k * 1.5, lerpf(26.0, 9.5, k), -cam_y + lerpf(11.0, 6.5, k)) + sh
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
	sh.code = WATER_SHADER
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = sh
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
	_floor.material_override = floor_mat(FLOOR)
	add_child(_floor)


## The sea floor and the sand under the shallows: lit by moving caustics, so the water reads as clear and sunny.
func floor_mat(c: Color) -> ShaderMaterial:
	var key := "floor" + c.to_html()
	if _mats.has(key):
		return _mats[key]
	if _floor_shader == null:
		_floor_shader = Shader.new()
		_floor_shader.code = FLOOR_SHADER
	var m := ShaderMaterial.new()
	m.shader = _floor_shader
	m.set_shader_parameter("base", c)
	_mats[key] = m
	return m


## Foam around an island's waterline: a ragged white band that breathes in and out.
func foam_ring(r: float) -> MeshInstance3D:
	if _foam_shader == null:
		_foam_shader = Shader.new()
		_foam_shader.code = FOAM_SHADER
	var m := ShaderMaterial.new()
	m.shader = _foam_shader
	m.set_shader_parameter("r_in", r / (r + 2.2))
	m.render_priority = 2
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * (r + 2.2) * 2.0
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.04
	return mi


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
	# Shallows: a sand slope under the water (caustics play on it) and foam at the waterline.
	var shelf := MeshInstance3D.new()
	shelf.mesh = cyl(r + 1.0, r + 4.8, 2.5, 32)
	shelf.material_override = floor_mat(SAND_WET)
	shelf.position.y = -1.3
	n.add_child(shelf)
	if isl.kind != &"raft":
		n.add_child(foam_ring(r + 0.15))
	match isl.kind:
		&"beach":
			_dome(n, Vector3(0, -0.1, 2.0), Vector3(12.0, 0.8, 7.0), SAND)
			_dome(n, Vector3(0, 0.1, 4.5), Vector3(10.0, 0.6, 5.0), SAND.lightened(0.06))
			_umbrella(n, Vector3(-3.4, 0.55, 2.4), Color("ff5a5f"), rng)
			_umbrella(n, Vector3(3.8, 0.55, 3.6), Color("3a86ff"), rng)
			_towel(n, Vector3(-2.2, 0.62, 3.4), Color("ffd166"), 15.0)
			_towel(n, Vector3(2.6, 0.6, 4.6), Color("06d6a0"), -20.0)
			_palm(n, Vector3(-7.5, 0.4, 5.5), rng, 1.2)
			_palm(n, Vector3(7.8, 0.4, 6.0), rng, 1.1)
			_rock(n, Vector3(5.6, 0.2, 1.4), 0.7, rng)
		&"raft":
			n.add_child(foam_ring(1.8))
			var deck := Node3D.new()
			deck.rotation_degrees.y = rng.randf_range(-20, 20)
			n.add_child(deck)
			for i in 6:
				part(capsule(0.24, 3.6), Color("c68a4e") if i % 2 == 0 else Color("b5793f"), Vector3(-1.2 + i * 0.48, 0.12, 0), Vector3(90, 0, 0), Vector3.ONE, deck)
			for z in [-1.2, 1.2]:
				part(box(Vector3(3.0, 0.12, 0.3)), Color("8a5a2b"), Vector3(0, 0.36, z), Vector3.ZERO, Vector3.ONE, deck)
			part(cyl(0.38, 0.38, 0.75, 14), Color("e63946"), Vector3(0.8, 0.75, -0.7), Vector3.ZERO, Vector3.ONE, deck)
			part(cyl(0.4, 0.4, 0.08, 14), Color("3d3d3d"), Vector3(0.8, 0.95, -0.7), Vector3.ZERO, Vector3.ONE, deck)
			part(cyl(0.06, 0.07, 2.6, 8), Color("7a5530"), Vector3(-0.5, 1.6, 0.6), Vector3.ZERO, Vector3.ONE, deck)
			part(prism(Vector3(1.3, 1.6, 0.05), 0.0), Color("fefae0"), Vector3(0.18, 1.85, 0.6), Vector3.ZERO, Vector3.ONE, deck)
			part(box(Vector3(0.5, 0.3, 0.03)), Color("ff006e"), Vector3(-0.25, 2.8, 0.6), Vector3.ZERO, Vector3.ONE, deck)
		_:
			_dome(n, Vector3(0, -0.15, 0), Vector3(r + 0.2, 0.85, r + 0.2), SAND)
			_dome(n, Vector3(rng.randf_range(-0.4, 0.4), 0.2, rng.randf_range(-0.4, 0.4)), Vector3(r * 0.7, 0.55, r * 0.7), SAND.lightened(0.08))
	match isl.kind:
		&"palm":
			_dome(n, Vector3(-0.3, 0.42, -0.2), Vector3(r * 0.5, 0.35, r * 0.45), Color("7cc95a"))
			_palm(n, Vector3(-0.3, 0.6, -0.2), rng, 1.0)
			if r > 3.0:
				_palm(n, Vector3(r * 0.45, 0.45, r * 0.3), rng, 0.8)
			for i in 3:
				var a := rng.randf() * TAU
				_bush(n, Vector3(cos(a) * r * 0.45, 0.5, sin(a) * r * 0.45), rng)
			_rock(n, Vector3(r * 0.65, 0.15, -r * 0.5), 0.45, rng)
		&"lighthouse":
			_rock(n, Vector3(-1.3, 0.25, 0.7), 1.0, rng)
			_rock(n, Vector3(1.5, 0.2, -0.8), 0.85, rng)
			_rock(n, Vector3(0.9, 0.2, 1.3), 0.55, rng)
			part(cyl(0.95, 1.05, 0.35, 18), Color("d8d2c2"), Vector3(0.2, 0.55, -0.2), Vector3.ZERO, Vector3.ONE, n)
			for i in 4:
				part(cyl(0.6 - i * 0.06, 0.66 - i * 0.06, 0.7, 18), Color("ef476f") if i % 2 == 0 else Color("fdfcfa"),
					Vector3(0.2, 1.05 + i * 0.7, -0.2), Vector3.ZERO, Vector3.ONE, n)
			part(cyl(0.62, 0.62, 0.1, 18), Color("2b2d42"), Vector3(0.2, 3.85, -0.2), Vector3.ZERO, Vector3.ONE, n)
			part(cyl(0.42, 0.42, 0.55, 14), Color("ffe66d"), Vector3(0.2, 4.15, -0.2), Vector3.ZERO, Vector3.ONE, n, true)
			part(cyl(0.0, 0.6, 0.6, 18), Color("ef476f"), Vector3(0.2, 4.7, -0.2), Vector3.ZERO, Vector3.ONE, n)
			part(sphere(0.12), Color("2b2d42"), Vector3(0.2, 5.05, -0.2), Vector3.ZERO, Vector3.ONE, n)
		&"sandbar":
			for i in 4:
				var a := rng.randf() * TAU
				var d := rng.randf_range(0.3, 0.7) * r
				var star := part(prism(Vector3(0.5, 0.5, 0.1)), Color("ff8c42") if i % 2 == 0 else Color("f15bb5"),
					Vector3(cos(a) * d, 0.5, sin(a) * d), Vector3(-90, rng.randf() * 360.0, 0), Vector3.ONE, n)
				star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_umbrella(n, Vector3(0.4, 0.55, 0.0), [Color("ffbe0b"), Color("8338ec"), Color("06d6a0")][rng.randi() % 3], rng)
			_towel(n, Vector3(-0.9, 0.62, 0.8), Color("4cc9f0"), -25.0)
			_rock(n, Vector3(-r * 0.6, 0.15, -r * 0.4), 0.5, rng)
	return n


## A soft rounded mound (flattened sphere): sand, grass.
func _dome(n: Node3D, at: Vector3, size: Vector3, c: Color) -> MeshInstance3D:
	return part(sphere(1.0, 24), c, at, Vector3.ZERO, size, n)


func _rock(n: Node3D, at: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	part(sphere(s, 7), Color("8d99ae").darkened(rng.randf_range(0.0, 0.2)), at, Vector3(rng.randf() * 40, rng.randf() * 360, 0),
		Vector3(1.0, rng.randf_range(0.55, 0.8), rng.randf_range(0.8, 1.2)), n)


func _bush(n: Node3D, at: Vector3, rng: RandomNumberGenerator) -> void:
	var c := Color("2d9a4b").lightened(rng.randf_range(0.0, 0.15))
	for i in 3:
		part(sphere(rng.randf_range(0.28, 0.4), 10), c, at + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, 0.15), rng.randf_range(-0.3, 0.3)),
			Vector3.ZERO, Vector3(1.0, 0.8, 1.0), n)


## A cartoon palm: a curving, ringed trunk and drooping fronds in two greens, coconuts under the crown.
func _palm(n: Node3D, at: Vector3, rng: RandomNumberGenerator, size := 1.0) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation_degrees.y = rng.randf() * 360.0
	root.scale = Vector3.ONE * size
	n.add_child(root)
	var seg := root
	var bend := rng.randf_range(5.0, 9.0)
	for i in 7:
		var s := Node3D.new()
		s.position = Vector3(0, 0.0 if i == 0 else 0.42, 0)
		s.rotation_degrees.x = bend
		seg.add_child(s)
		part(cyl(0.15 - i * 0.008, 0.19 - i * 0.008, 0.46, 10), Color("a06b3c") if i % 2 == 0 else Color("8b5a2b"), Vector3(0, 0.21, 0), Vector3.ZERO, Vector3.ONE, s)
		seg = s
	var crown := Node3D.new()
	crown.position = Vector3(0, 0.46, 0)
	crown.rotation_degrees.x = -bend * 6.0  # undo the lean so the fronds sit level
	seg.add_child(crown)
	for i in 8:
		var frond := Node3D.new()
		frond.rotation_degrees = Vector3(0, i * 45.0 + rng.randf_range(-12, 12), 0)
		crown.add_child(frond)
		var f := frond
		var c := Color("2f9e44") if i % 2 == 0 else Color("51cf66")
		for j in 3:
			var leaf := Node3D.new()
			leaf.position = Vector3(0, 0, 0.0 if j == 0 else 0.62)
			leaf.rotation_degrees.x = (-14.0 if j == 0 else 22.0) + rng.randf_range(-4, 4)
			f.add_child(leaf)
			part(box(Vector3(0.5 - j * 0.12, 0.06, 0.7)), c.lightened(j * 0.08), Vector3(0, 0, 0.32), Vector3.ZERO, Vector3.ONE, leaf)
			f = leaf
	for i in 3:
		var a := i * TAU / 3.0
		part(sphere(0.14, 8), Color("5c3a1e"), Vector3(cos(a) * 0.17, -0.12, sin(a) * 0.17), Vector3.ZERO, Vector3.ONE, crown)


func _umbrella(n: Node3D, at: Vector3, c: Color, rng: RandomNumberGenerator) -> void:
	var u := Node3D.new()
	u.position = at
	u.rotation_degrees = Vector3(rng.randf_range(-10, 10), 0, rng.randf_range(-10, 10))
	n.add_child(u)
	part(cyl(0.04, 0.04, 1.9, 6), Color("fdfcfa"), Vector3(0, 0.95, 0), Vector3.ZERO, Vector3.ONE, u)
	part(cyl(0.08, 1.15, 0.42, 16), c, Vector3(0, 1.92, 0), Vector3.ZERO, Vector3.ONE, u)
	part(cyl(0.02, 0.5, 0.2, 16), Color("fdfcfa"), Vector3(0, 2.07, 0), Vector3.ZERO, Vector3.ONE, u)
	part(sphere(0.07), c, Vector3(0, 2.17, 0), Vector3.ZERO, Vector3.ONE, u)


func _towel(n: Node3D, at: Vector3, c: Color, yaw: float) -> void:
	part(box(Vector3(0.9, 0.04, 1.7)), c, at, Vector3(0, yaw, 0), Vector3.ONE, n)
	part(box(Vector3(0.9, 0.05, 0.18)), Color("fdfcfa"), at + Vector3(0, 0.01, 0), Vector3(0, yaw, 0), Vector3.ONE, n)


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
			&"coconut", &"tube", &"ink", &"surfboard", &"nut":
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
			&"boat":
				_sync_boat(it, n)
			&"whirl":
				n.rotation.y += dt * 0.4 * float(it.spin)
			&"rip":
				var arrows: Node3D = n.get_child(1)
				var dir := float(it.dir)
				var span := Tune.LANE_HALF * 2.0 + 4.0
				for i in arrows.get_child_count():
					var a: Node3D = arrows.get_child(i)
					var f := fposmod(float(i) / arrows.get_child_count() + sim.t * 0.22 * dir, 1.0)
					a.position.x = -span * 0.5 + f * span
			&"net":
				if it.torn and not n.has_meta("torn"):
					n.set_meta("torn", true)
					var nm: ShaderMaterial = (n.get_child(0) as MeshInstance3D).material_override
					nm.set_shader_parameter("torn", 1.0)
				var caught: bool = sim.net_id == int(it.id) and sim.net_t > 0.0
				n.position.y = sin(sim.t * 18.0) * 0.06 if caught else 0.0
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
		&"nut":
			part(sphere(0.3, 10), Color("8a5a2b"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
			part(sphere(0.06), Color("2b1a0e"), Vector3(0, 0.27, 0.06), Vector3.ZERO, Vector3.ONE, n)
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
		&"boat":
			_make_boat(it, n)
		&"rope":
			n.position = w(Vector2(0.0, it.y))
			_rope_row(n, it)
		&"wall":
			n.position = w(Vector2(it.x, it.y))
			_rope_span(n, Vector3.ZERO, Vector3(0, 0, -float(it.len)))
			_gap_buoy(n, Vector3.ZERO)
			_gap_buoy(n, Vector3(0, 0, -float(it.len)))
		&"net":
			var sz := Vector2(it.w, it.h)
			var q := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = sz
			q.mesh = pm
			var sm := ShaderMaterial.new()
			sm.shader = _shader("net", NET_SHADER)
			sm.set_shader_parameter("size", sz)
			sm.render_priority = 2
			q.material_override = sm
			q.position.y = 0.06
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(q)
			var k := 0
			for side in [-1.0, 1.0]:
				var x := -sz.x * 0.5
				while x <= sz.x * 0.5 + 0.01:
					part(sphere(0.16, 8), Color("ffd23f") if k % 2 == 0 else Color("e8590c"), Vector3(x, 0.08, side * sz.y * 0.5), Vector3.ZERO, Vector3(1.0, 0.7, 1.0), n)
					x += 0.8
					k += 1
		&"whirl":
			var r := float(it.r)
			var q := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(r * 2.0, r * 2.0)
			q.mesh = pm
			var sm := ShaderMaterial.new()
			sm.shader = _shader("whirl", WHIRL_SHADER)
			sm.set_shader_parameter("spin", float(it.spin))
			sm.render_priority = 1
			q.material_override = sm
			q.position.y = 0.04
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(q)
			n.add_child(foam_ring(r * 0.98))
		&"rip":
			n.position = w(Vector2(0.0, it.y))
			var len := float(it.len)
			var span := Tune.LANE_HALF * 2.0 + 4.0
			part(box(Vector3(span, 0.02, len)), Color("b8f2ff"), Vector3(0, 0.02, -len * 0.5), Vector3.ZERO, Vector3.ONE, n, true, 0.28)
			var arrows := Node3D.new()
			n.add_child(arrows)
			var dir := float(it.dir)
			for i in 9:
				var a := Node3D.new()
				arrows.add_child(a)
				for row in int(len / 3.0):
					for sd in [-1.0, 1.0]:
						part(box(Vector3(1.2, 0.04, 0.18)), Color("e7fbff"), Vector3(0, 0.04, -1.5 - row * 3.0 + sd * 0.35), Vector3(0, sd * dir * 40.0, 0), Vector3.ONE, a, true, 0.85)
		&"junk":
			if it.get("log", false):
				part(capsule(0.35, 2.2), Color("8b5a2b"), Vector3.ZERO, Vector3(0, 0, 90), Vector3.ONE, n)
				part(cyl(0.3, 0.3, 0.02, 12), Color("d4a373"), Vector3(1.1, 0, 0), Vector3(0, 0, 90), Vector3.ONE, n)
			else:
				part(cyl(0.45, 0.45, 1.0, 14), Color("c1121f"), Vector3.ZERO, Vector3(90, 0, 0), Vector3.ONE, n)
				for z in [-0.3, 0.3]:
					part(cyl(0.47, 0.47, 0.08, 14), Color("3d3d3d"), Vector3(0, 0, z), Vector3(90, 0, 0), Vector3.ONE, n)
	return n


# --- Water set pieces ------------------------------------------------------------------------------------------

func _shader(key: String, code: String) -> Shader:
	if not _shaders.has(key):
		var sh := Shader.new()
		sh.code = code
		_shaders[key] = sh
	return _shaders[key]


const BOAT_STRIPES := [Color("e63946"), Color("1d6fd8"), Color("ffb703"), Color("2b9348")]


## A cartoon speedboat (model faces -Z), its foam wake, and the horn lane across the water.
func _make_boat(it: Dictionary, n: Node3D) -> void:
	var b := Node3D.new()
	b.name = "Boat"
	n.add_child(b)
	var stripe: Color = BOAT_STRIPES[int(it.get("color", 0)) % BOAT_STRIPES.size()]
	var L := Tune.BOAT_LEN
	part(box(Vector3(1.9, 0.6, L * 0.72)), Color.WHITE, Vector3(0, 0.25, L * 0.1), Vector3.ZERO, Vector3.ONE, b)
	part(prism(Vector3(1.9, L * 0.32, 0.6)), Color.WHITE, Vector3(0, 0.25, -L * 0.42), Vector3(-90, 0, 0), Vector3.ONE, b)
	part(box(Vector3(1.95, 0.16, L * 0.72)), stripe, Vector3(0, 0.12, L * 0.1), Vector3.ZERO, Vector3.ONE, b)
	part(box(Vector3(1.3, 0.5, 1.2)), stripe, Vector3(0, 0.75, L * 0.15), Vector3.ZERO, Vector3.ONE, b)
	part(box(Vector3(1.25, 0.45, 0.12)), Color("9be7ff"), Vector3(0, 0.85, L * 0.15 - 0.62), Vector3(-25, 0, 0), Vector3.ONE, b)
	part(box(Vector3(0.5, 0.8, 0.45)), Color("3d3d3d"), Vector3(0, 0.45, L * 0.5 + 0.15), Vector3.ZERO, Vector3.ONE, b)
	# A captain in sunglasses, waving.
	part(sphere(0.28), Color("f2c29b"), Vector3(0.35, 1.15, L * 0.32), Vector3.ZERO, Vector3.ONE, b)
	part(box(Vector3(0.4, 0.09, 0.08)), Color("1f1f1f"), Vector3(0.35, 1.2, L * 0.32 - 0.26), Vector3.ZERO, Vector3.ONE, b)
	part(cyl(0.3, 0.3, 0.1, 12), Color.WHITE, Vector3(0.35, 1.42, L * 0.32), Vector3.ZERO, Vector3.ONE, b)
	b.rotation.y = -float(it.dir) * PI * 0.5
	var wake := MeshInstance3D.new()
	wake.name = "Wake"
	var wpm := PlaneMesh.new()
	wpm.size = Vector2.ONE
	wake.mesh = wpm
	var wm := ShaderMaterial.new()
	wm.shader = _shader("wake", WAKE_SHADER)
	wm.render_priority = 2
	wake.material_override = wm
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(wake)
	var lane := MeshInstance3D.new()
	lane.name = "Lane"
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE
	lane.mesh = pm
	var lm := ShaderMaterial.new()
	lm.shader = _shader("lane", LANE_SHADER)
	lm.render_priority = 3
	lane.material_override = lm
	lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(lane)


func _sync_boat(it: Dictionary, n: Node3D) -> void:
	var dir := float(it.dir)
	var bx := float(it.x)
	var y := float(it.y)
	n.position = Vector3.ZERO
	var b: Node3D = n.get_node("Boat")
	b.position = w(Vector2(bx, y), sin(sim.t * 9.0) * 0.06)
	b.rotation.z = sin(sim.t * 7.0) * 0.04
	b.visible = absf(bx) < Tune.BOAT_START_X + 6.0
	var wake: MeshInstance3D = n.get_node("Wake")
	var start := -dir * Tune.BOAT_START_X
	var stern := bx - dir * Tune.BOAT_LEN * 0.5
	var tail_x := stern - dir * Tune.BOAT_SPEED * Tune.WAKE_LIFE * 0.6
	if dir > 0.0:
		tail_x = maxf(tail_x, start)
	else:
		tail_x = minf(tail_x, start)
	var wl := absf(stern - tail_x)
	wake.visible = it.state in [&"go", &"gone"] and wl > 0.2
	if wake.visible:
		wake.position = w(Vector2((stern + tail_x) * 0.5, y), 0.05)
		# Plane UV.y runs along local Z: turn it so UV.y = 1 is at the boat.
		wake.rotation = Vector3(0.0, dir * PI * 0.5, 0.0)
		wake.scale = Vector3(Tune.WAKE_HALF * 1.4 * (1.0 + 0.1 * sin(sim.t * 12.0)), 1.0, wl)
	var lane: MeshInstance3D = n.get_node("Lane")
	var k := 0.0
	if it.state == &"tell":
		k = clampf(float(it.st) / maxf(float(it.wait), 0.01), 0.0, 1.0)
	elif it.state == &"go":
		k = 1.0
	lane.visible = it.state in [&"tell", &"go"] and (bx * dir) < Tune.LANE_HALF + 1.0
	if lane.visible:
		var from := maxf(bx * dir, -Tune.LANE_HALF - 6.0) * dir
		var to := (Tune.LANE_HALF + 2.0) * dir
		lane.position = w(Vector2((from + to) * 0.5, y), 0.07)
		lane.rotation = Vector3(0.0, atan2(dir, 0.0), 0.0)
		lane.scale = Vector3(2.4, 1.0, absf(to - from))
		(lane.material_override as ShaderMaterial).set_shader_parameter("warn", 0.4 + 0.6 * k)
	if it.state == &"go" and b.visible and Engine.get_process_frames() % 4 == 0:
		splash(Vector2(stern, y + randf_range(-0.6, 0.6)), Color.WHITE, 0.7, 0.45)


func _rope_span(n: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.2:
		return
	var rope := part(cyl(0.08, 0.08, len, 6), Color("fff3b0"), (a + b) * 0.5 + Vector3(0, 0.12, 0), Vector3.ZERO, Vector3.ONE, n)
	rope.look_at_from_position(rope.position, rope.position + d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.9 else Vector3.RIGHT)
	rope.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var steps := int(len / 1.4)
	for i in steps + 1:
		var q := a + d * (float(i) / maxf(steps, 1))
		part(sphere(0.36, 10), Color("ffd23f") if i % 2 == 0 else Color("1d3557"), q + Vector3(0, 0.14, 0), Vector3.ZERO, Vector3(1.0, 0.85, 1.0), n)


## A big gap-end buoy with a pole and a flag, so the way through reads from far off.
func _gap_buoy(n: Node3D, at: Vector3) -> void:
	part(sphere(0.55, 12), Color("2fc97e"), at + Vector3(0, 0.18, 0), Vector3.ZERO, Vector3(1.0, 0.9, 1.0), n)
	part(cyl(0.07, 0.07, 1.9, 6), Color("3d3d3d"), at + Vector3(0, 1.1, 0), Vector3.ZERO, Vector3.ONE, n)
	part(box(Vector3(0.8, 0.5, 0.05)), Color("2fc97e"), at + Vector3(0.4, 1.8, 0), Vector3.ZERO, Vector3.ONE, n)


func _rope_row(n: Node3D, it: Dictionary) -> void:
	var gaps: Array = it.gaps.duplicate()
	gaps.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var x := -Tune.LANE_HALF - 1.0
	for g: Array in gaps:
		var g0 := float(g[0]) - float(g[1])
		_rope_span(n, Vector3(x, 0, 0), Vector3(g0, 0, 0))
		_gap_buoy(n, Vector3(g0, 0, 0))
		x = float(g[0]) + float(g[1])
		_gap_buoy(n, Vector3(x, 0, 0))
	_rope_span(n, Vector3(x, 0, 0), Vector3(Tune.LANE_HALF + 1.0, 0, 0))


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
	_parts.cap = part(sphere(0.255), Color("ff3b30"), Vector3(0, 0.08, -0.6), Vector3.ZERO, Vector3(1.0, 1.0, 0.75), body)
	part(sphere(0.06), Color("1d1d1d"), Vector3(-0.09, 0.3, -0.55), Vector3.ZERO, Vector3.ONE, body)
	part(sphere(0.06), Color("1d1d1d"), Vector3(0.09, 0.3, -0.55), Vector3.ZERO, Vector3.ONE, body)
	part(capsule(0.03, 0.16), Color("8a2b2b"), Vector3(0, 0.3, -0.42), Vector3(0, 0, 90), Vector3.ONE, body)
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
	_parts.tube.position.y = 1.15 if resting else 0.0
	_parts.board.visible = sim.surf_t > 0.0
	_parts.wake.visible = not resting and not caught
	var spd := sim.vel.length()
	_stroke += dt * (2.0 + spd * 1.3) * (1.8 if sim.dash_t > 0.0 else 1.0)
	if resting:
		# Standing on the sand, bouncing on their toes, waving now and then.
		body.rotation_degrees = Vector3(90, 0, 0)  # upright, facing the camera
		body.position = Vector3(0, 1.75 + absf(sin(sim.t * 3.0)) * 0.08, 0)
		_parts.arm1.rotation_degrees = Vector3(sin(sim.t * 8.0) * 28.0, 0, 0)
		_parts["arm-1"].rotation_degrees = Vector3(165, 0, 0)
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
		if sim.spin_t > 0.0:
			s.rotation.y = fposmod(sim.t * 18.0, TAU)
		elif sim.net_t > 0.0:
			s.rotation.y += sin(sim.t * 26.0) * 0.5
			body.rotation_degrees.z = sin(sim.t * 20.0) * 30.0
		elif sim.stun_t > 0.0:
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
	var alarm := part(torus(1.5, 1.8), Color("ff3b30"), Vector3(0, 0.2, -0.4), Vector3.ZERO, Vector3.ONE, root, true, 0.8)
	var am: StandardMaterial3D = alarm.material_override.duplicate()
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.render_priority = 4
	alarm.material_override = am
	alarm.name = "Alarm"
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
		if float(s.get("spin", 0.0)) > 0.0:
			n.rotation.y = fposmod(sim.t * 14.0, TAU)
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
		_sync_warning(s, n)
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
			if _lanes.has(id):
				_lanes[id].queue_free()
				_lanes.erase(id)


func _sync_warning(s: Dictionary, n: Node3D) -> void:
	var k := float(s.get("warn", 0.0))
	var alarm: MeshInstance3D = n.get_node("Alarm")
	alarm.visible = k > 0.0
	if k > 0.0:
		var beat := 0.5 + 0.5 * sin(sim.t * lerpf(14.0, 30.0, k))
		var sc := lerpf(1.25, 0.85, k) + beat * 0.12
		alarm.scale = Vector3(sc, 1.0, sc)
		(alarm.material_override as StandardMaterial3D).albedo_color = Color(1.0, lerpf(0.6, 0.18, k), 0.15, 0.45 + 0.45 * beat)
	var dir: Vector2 = s.get("warn_dir", Vector2.ZERO)
	var lane: MeshInstance3D = _lanes.get(s.id)
	if k <= 0.0 or dir.length() < 0.5:
		if lane:
			lane.visible = false
		return
	if lane == null:
		if _lane_shader == null:
			_lane_shader = Shader.new()
			_lane_shader.code = LANE_SHADER
		var m := ShaderMaterial.new()
		m.shader = _lane_shader
		m.render_priority = 3
		lane = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE
		lane.mesh = pm
		lane.material_override = m
		lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lane)
		_lanes[s.id] = lane
	lane.visible = true
	var length := clampf(dir.length() + 3.0, 5.0, 15.0)
	var width := 2.8 if s.type == &"hammerhead" else 1.9
	var from: Vector2 = s.warn_from
	var mid := from + dir.normalized() * length * 0.5
	lane.position = w(mid, 0.06)
	lane.rotation = Vector3(0.0, atan2(dir.x, -dir.y), 0.0)
	lane.scale = Vector3(width, 1.0, length)
	(lane.material_override as ShaderMaterial).set_shader_parameter("warn", k)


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
		&"boat_hit", &"boat_shark":
			splash(Vector2(e.x, e.y), Color.WHITE, 1.6, 0.6)
			shake = maxf(shake, 0.8 if e.kind == &"boat_hit" else 0.4)
		&"net_caught", &"shark_netted":
			splash(Vector2(e.x, e.y), Color("d4a373"), 1.0, 0.5)
			shake = maxf(shake, 0.3)
		&"net_free":
			splash(Vector2(e.x, e.y), Color("d4a373"), 1.4, 0.5)
		&"spin_out", &"shark_spun":
			splash(Vector2(e.x, e.y), Color.WHITE, 1.4, 0.6)
			shake = maxf(shake, 0.5)
		&"rope_bump":
			splash(Vector2(e.x, e.y), Color("ffd23f"), 0.7, 0.4)
		&"meg_wave":
			shake = 0.5
