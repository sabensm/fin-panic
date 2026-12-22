class_name OceanView
extends Node3D
## Draws a RunSim: the ocean, islands, swimmer, sharks, pickups and hazards. Finished to the art bible: the water, the beach,
## the palm island, shells, coconuts, jellies, ropes and buoys (models from art/export). The rest is still placeholder, primitive meshes made here. Reads the sim every frame; never changes it. Sim (x, y) -> world (x, 0, -y).

const SAND := Color("d9a352")

const WATER := preload("res://assets/materials/water.tres")
const SEA_FLOOR := preload("res://assets/materials/sea_floor.tres")
const ISLAND := preload("res://assets/materials/island.tres")
const MODELS := {
	&"island_palm": preload("res://art/export/island_palm.glb"),
	&"island_beach": preload("res://art/export/island_beach.glb"),
	&"shell": preload("res://art/export/pickup_shell.glb"),
	&"nut": preload("res://art/export/pickup_nut.glb"),
	&"coconut": preload("res://art/export/pickup_coconut.glb"),
	&"jelly": preload("res://art/export/hazard_jelly.glb"),
	&"float": preload("res://art/export/rope_float.glb"),
	&"cord": preload("res://art/export/rope_cord.glb"),
	&"gap": preload("res://art/export/rope_gap.glb"),
	&"lane_coral": preload("res://art/export/lane_coral.glb"),
	&"lane_cream": preload("res://art/export/lane_cream.glb"),
}
## Models that repeat: every copy of one is a single draw (bible BU-2), placed afresh each frame. name -> most at once.
const BATCHES := {&"shell": 64, &"nut": 64, &"coconut": 16, &"jelly": 64, &"float": 160, &"cord": 48, &"gap": 32, &"lane_coral": 32, &"lane_cream": 32}
const ISLAND_BUILT_AT := 3.3  ## m, the radius the island models are made at (RADIUS in build_islands.py)
## Their outlines, the wobble's three phases and strength: as in build_islands.py.
const SHORES := {&"palm": Vector4(1.4824, 0.6479, 2.4872, 0.055), &"beach": Vector4(0.0, 1.5708, 1.5708, 0.04)}
const BEACH_HALF := Vector2(12.0, 7.0)  ## m, BEACH in build_islands.py
const BEACH_BACK := 2.0  ## m the beach's middle lies behind its sim position
const MAX_SHORES := 6  ## as in water.gdshader
const FLOOR_Y := -2.6
## Half size (m) of the soft shadow under each floating thing (bible LT-7).
const SHADES := {&"shell": 0.75, &"nut": 0.45, &"coconut": 0.95, &"jelly": 0.95}
const MAX_SHADES := 128

## The strike lane a shark is about to use: solid red chevrons racing along it between two pale rails (bible CV-5), so it
## reads on pale water too. Starts orange, turns red as the strike comes.
const LANE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float warn = 0.0;
uniform vec3 early : source_color = vec3(1.0, 0.459, 0.078);
uniform vec3 strike : source_color = vec3(1.0, 0.165, 0.122);
uniform vec3 rail_col : source_color = vec3(1.0, 0.949, 0.851);
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float along = UV.y;
	float chev = fract(along * 5.0 + x * 0.55 + TIME * 3.0);
	float stripe = smoothstep(0.0, 0.03, chev) * (1.0 - smoothstep(0.46, 0.49, chev));
	float rail = smoothstep(0.80, 0.84, x);
	float edge = 1.0 - smoothstep(0.94, 1.0, x);
	float fade = smoothstep(0.0, 0.06, along) * (1.0 - smoothstep(0.86, 1.0, along));
	ALBEDO = mix(mix(early, strike, warn), rail_col, rail);
	ALPHA = edge * fade * max(max(stripe * 0.95, rail * 0.9), 0.38) * (0.7 + 0.3 * warn);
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
var _cam_back := 0.0  ## 0..1: turned back, so the camera shows more of the water below
var shake := 0.0
var rest_k := 1.0  ## 0 swimming view .. 1 close-up on the resting swimmer
var title_mode := false  ## the title screen: the swimmer sunbathes, seen from close by
var opening_t := -1.0  ## s into the opening (up off the lounger and into the sea); below 0 it isn't playing
var hurry := false  ## a second touch: get on with it
var _close := 0.0  ## 1 on the lounger .. 0 the usual camera
var _close_at := Vector3.ZERO  ## what the close camera follows

var shop_k := 0.0  ## 1 in the wardrobe: closer still, with the swimmer above the panel
var shop_mode := false
var _prop: Node3D  ## a surfboard being tried on, stood in the sand

var _water: MeshInstance3D
var _floor: MeshInstance3D
var _foam_shader: Shader
var _nodes := {}  ## id -> Node3D (islands, items)
var _sharks := {}  ## id -> Node3D
var _lanes := {}  ## shark id -> strike-lane MeshInstance3D
var _lane_shader: Shader
var _swimmer: SwimmerView
var _batches := {}  ## name -> MultiMesh
var _best_line: Node3D
var _wave: Node3D
var _meg_shadow: SharkView
var _meg_dark: StandardMaterial3D
var _cap: Node3D
var _cap_v := Vector3.ZERO
var _fx: Array[Dictionary] = []  ## short-lived rings and splashes
var _mats := {}
var _shaders := {}
var _gulp_t := -1.0
var _shade_top: MultiMesh  ## soft dark edges where things meet the water
var _shade_floor: MultiMesh  ## their shadows on the sea floor
static var _meshes := {}


func _ready() -> void:
	add_light(self)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 40.0
	cam.far = 220.0
	add_child(cam)
	_build_water()
	_build_shades()
	_build_batches()
	_best_line = _make_best_line()
	add_child(_best_line)
	# Cut the foam and the wave and compile the sharks' shaders now, not in the middle of a chase (the Megalodon's
	# shadow alone froze an iPhone 17 Pro for 120 ms when it first appeared).
	for kind: StringName in SharkView.MODELS:
		_make_shark(kind).free()
	_meg_dark = mat(Color("06283d"), true, 0.55).duplicate()
	_meg_dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS  # one even shade where fins overlap
	_meg_dark.render_priority = 2  # over the water, or the surface washes it out
	_lane_shader = Shader.new()
	_lane_shader.code = LANE_SHADER
	if _wave_mesh == null:
		_wave_mesh = _cut_wave()


## The game's sky colour, fill light and sun (static: the model line-up in tools/shots uses the same light).
static func add_light(to: Node3D) -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("7fd6ea")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("cfefff")
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	to.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -40.0, 0.0)
	sun.light_energy = 0.85
	sun.light_color = Color("fff1d6")
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.35
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 60.0
	to.add_child(sun)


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
	_swimmer = SwimmerView.new()
	_swimmer.wear(Cosmetics.outfit())
	add_child(_swimmer)
	opening_t = -1.0
	hurry = false
	_close = 1.0 if title_mode else 0.0
	_close_at = SwimmerView.LOUNGE
	_gulp_t = -1.0
	cam_x = sim.pos.x * 0.5
	cam_y = sim.pos.y
	_best_line.visible = sim.best > 1.0
	_best_line.position = Vector3(0.0, 0.03, -sim.best)
	_update_camera(0.0, true)
	_process(0.0)


## The first touch on the title: up and into the sea. opening_done() says when the swim can start.
func play_opening() -> void:
	opening_t = 0.0
	hurry = false
	Feel.on_event({"kind": &"wake"})


func opening_done() -> bool:
	return opening_t >= SwimmerView.DIVE


## Change the swimmer's clothes on the spot (a shop's try-on, a new item).
func wear(outfit: Dictionary) -> void:
	_swimmer.wear(outfit)


## The wardrobe is open on this slot: the tube goes round their waist, the board stands beside them.
func show_slot(slot: StringName, outfit: Dictionary) -> void:
	_swimmer.show_tube = shop_mode and slot == &"tube"
	if _prop:
		_prop.queue_free()
		_prop = null
	if shop_mode and slot == &"board":
		_prop = SwimmerView.loose("Board", outfit[&"board"])
		add_child(_prop)
		_prop.scale = Vector3.ONE * SwimmerView.SIZE
		_prop.position = w(sim.pos) + Vector3(1.9, 1.3, 0.0)
		_prop.rotation_degrees = Vector3(62, 0, -6)


func w(p: Vector2, h := 0.0) -> Vector3:
	return Vector3(p.x, h, -p.y)


func _process(dt: float) -> void:
	if sim == null:
		return
	_sync_islands()
	_begin_batches()
	_sync_items(dt)
	_sync_lanes()
	_sync_sharks(dt)
	_sync_swimmer(dt)
	_sync_meg(dt)
	_step_fx(dt)
	_update_camera(dt)
	var c := Vector3(cam_x, 0.0, -cam_y - 15.0)
	_water.position = Vector3(c.x, 0.0, c.z)
	_floor.position = Vector3(c.x, FLOOR_Y, c.z)


func _update_camera(dt: float, snap := false) -> void:
	var tx := sim.pos.x * 0.55
	var back := clampf(-cos(sim.heading) * 1.4, 0.0, 1.0) if sim.mode == RunSim.Mode.SWIM else 0.0
	_cam_back = 0.0 if snap else lerpf(_cam_back, back, 1.0 - exp(-dt * 2.2))
	var ty := sim.pos.y - _cam_back * 5.0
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
	var want := (0.45 if title_mode or opening_t >= 0.0 else 1.0) if resting else 0.0
	rest_k = want if snap else move_toward(rest_k, want, dt * (1.1 if resting else 1.8))
	var k := smoothstep(0.0, 1.0, rest_k)
	var rx := lerpf(cam_x, sim.pos.x, k)
	var look := Vector3(rx, 0.0, -cam_y - lerpf(3.5, -0.6, k))
	cam.position = Vector3(rx + k * 1.5, lerpf(26.0, 9.5, k), -cam_y + lerpf(11.0, 6.5, k)) + sh
	# The opening (Mike: "a bit more zoomed in on the player"): close on the lounger, along down the sand, out as they dive.
	if sim.mode == RunSim.Mode.SWIM:
		opening_t = -1.0
	if not title_mode and (opening_t < 0.0 or opening_t > SwimmerView.RUN + 0.1):
		_close = move_toward(_close, 0.0, dt / 1.3)
	if _close > 0.0:
		var c := smoothstep(0.0, 1.0, _close)
		var at := _swimmer.hips() if opening_t >= 0.0 or sim.mode == RunSim.Mode.SWIM else SwimmerView.LOUNGE
		_close_at = at if snap else _close_at.lerp(at, 1.0 - exp(-dt * 5.0))
		var push := 0.6 * smoothstep(0.0, 0.3, opening_t)
		cam.position = cam.position.lerp(Vector3(_close_at.x * 0.6 + 0.9, 9.8 - push, _close_at.z + 5.2 - push), c)
		look = look.lerp(Vector3(_close_at.x * 0.6 + 0.1, 0.6, _close_at.z - 1.7), c)
	shop_k = move_toward(shop_k, 1.0 if shop_mode else 0.0, dt * 3.0)
	if shop_k > 0.0:
		var s := smoothstep(0.0, 1.0, shop_k)
		cam.position = cam.position.lerp(Vector3(rx, 6.6, -cam_y + 9.2), s)
		look = look.lerp(Vector3(rx, -0.9, -cam_y + 1.1), s)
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
	_water = _sheet(WATER)
	_floor = _sheet(SEA_FLOOR)


func _sheet(m: Material) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2(120.0, 140.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## A finished model from art/export: one mesh, one shared material.
static func model(key: StringName, m: Material = Character.PAINT) -> MeshInstance3D:
	if not _meshes.has(key):
		var scene: Node = (MODELS[key] as PackedScene).instantiate()
		_meshes[key] = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		scene.free()
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[key]
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # shadows are painted in
	return mi


## All soft shadows of floating things in two draws: one sheet on the water, one on the sea floor.
func _build_shades() -> void:
	var both: Array[MultiMesh] = []
	for top in [true, false]:
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE * 2.0
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pm
		mm.instance_count = MAX_SHADES
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3(-60, -5, -100000), Vector3(120, 10, 200000))
		var m := ShaderMaterial.new()
		m.shader = preload("res://assets/shaders/shade.gdshader")
		m.set_shader_parameter("strength", 0.42 if top else 0.36)
		m.render_priority = 2 if top else 0  # the sea floor's are seen through the water
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		both.append(mm)
	_shade_top = both[0]
	_shade_floor = both[1]


## A soft shadow under something floating: its half size on the water, and (unless it's a rope) one on the sea floor.
func _shade(at: Vector3, half: Vector2, deep := true) -> void:
	var i := _shade_top.visible_instance_count
	if i < MAX_SHADES:
		_shade_top.visible_instance_count = i + 1
		_shade_top.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(half.x, 1.0, half.y)), Vector3(at.x + 0.05, 0.015, at.z - 0.05)))
	i = _shade_floor.visible_instance_count
	if deep and i < MAX_SHADES:
		_shade_floor.visible_instance_count = i + 1
		_shade_floor.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(half.x * 0.8, 1.0, half.y * 0.8)), Vector3(at.x + 1.1, FLOOR_Y + 0.05, at.z - 1.1)))


func _build_batches() -> void:
	for key: StringName in BATCHES:
		var one := model(key)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = one.mesh
		mm.instance_count = BATCHES[key]
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3(-60, -5, -100000), Vector3(120, 10, 200000))
		one.free()
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = Character.PAINT
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_batches[key] = mm


func _begin_batches() -> void:
	for mm: MultiMesh in _batches.values():
		mm.visible_instance_count = 0
	_shade_top.visible_instance_count = 0
	_shade_floor.visible_instance_count = 0


func _put(key: StringName, at: Vector3, basis_ := Basis.IDENTITY) -> void:
	var mm: MultiMesh = _batches[key]
	var i := mm.visible_instance_count
	if i < mm.instance_count:
		mm.visible_instance_count = i + 1
		mm.set_instance_transform(i, Transform3D(basis_, at))


## True for things near enough to be on screen (y = metres swum).
func _near(y: float) -> bool:
	return y > cam_y - 24.0 and y < cam_y + 52.0


## Things that are drawn in batches. False = this one has a node of its own.
func _draw_item(it: Dictionary) -> bool:
	match it.kind:
		&"shell", &"nut", &"coconut":
			if _near(it.y):
				var p := w(Vector2(it.x, it.y), 0.15 + sin(sim.t * 3.0 + it.id) * 0.1)
				_put(it.kind, p, Basis(Vector3.UP, float(it.id) * 0.7 + sim.t * 1.2))
				_shade(p, Vector2.ONE * float(SHADES[it.kind]) * 1.25)
		&"jelly":
			if _near(it.y):
				var pulse := 1.0 + sin(sim.t * 4.0 + it.id) * 0.08
				var p := w(Vector2(it.x, it.y), sin(sim.t * 2.0 + it.id) * 0.05)
				_put(&"jelly", p, Basis(Vector3.UP, sin(it.id * 2.4) * 0.9) * Basis.from_scale(Vector3(pulse, 1.0 / pulse, pulse)))
				_shade(p, Vector2.ONE * float(SHADES[&"jelly"]) * 1.25)
		&"rope":
			if _near(it.y):
				_rope_row(it)
		&"wall":
			var a := Vector2(it.x, it.y)
			var b := a + Vector2(0, it.len)
			if _near(a.y) or _near(b.y) or (a.y < cam_y and b.y > cam_y):
				_rope_span(a, b)
				_gap_buoy(a)
				_gap_buoy(b)
		_:
			return false
	return true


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


## The floats down both sides of the course.
func _sync_lanes() -> void:
	var first := floori((cam_y - 24.0) / 3.0)
	for i in range(first, first + 26):
		for side in [-1.0, 1.0]:
			_put(&"lane_coral" if posmod(i, 2) == 0 else &"lane_cream", w(Vector2(side * (Tune.LANE_HALF + 0.9), i * 3.0), 0.02 + sin(sim.t * 1.8 + i * 0.9) * 0.05))
	for side in [-1.0, 1.0]:
		_put(&"cord", w(Vector2(side * (Tune.LANE_HALF + 0.9), cam_y + 15.0)), Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(80.0, 0.7, 0.6)))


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
	var changed := false
	for isl in sim.islands:
		live[isl.id] = true
		if not _nodes.has(isl.id):
			changed = true
			var n := _make_island(isl)
			add_child(n)
			_nodes[isl.id] = n
	for id: int in _nodes.keys():
		if not live.has(id) and _nodes[id].has_meta("island"):
			_nodes[id].queue_free()
			_nodes.erase(id)
			changed = true
	if changed:
		_sync_shores()
	var stand := w(sim.pos) if sim.mode == RunSim.Mode.REST else Vector3(0, 0, 1e6)
	if _in_opening():
		stand = _swimmer.hips() if opening_t > SwimmerView.WAKE and opening_t < SwimmerView.DIVE - 0.25 else Vector3(0, 0, 1e6)
	ISLAND.set_shader_parameter("stand", Vector3(stand.x, 0.0, stand.z))


## Tells the water where land is: it draws the shallows and the foam (water.gdshader).
func _sync_shores() -> void:
	var at := PackedVector4Array()
	var wobble := PackedVector4Array()
	for isl in sim.islands:
		if isl.kind == &"raft" or float(isl.y) < cam_y - 40.0 or at.size() >= MAX_SHORES:
			continue
		var r := float(isl.r)
		if isl.kind == &"beach":
			at.append(Vector4(isl.x, BEACH_BACK - float(isl.y), BEACH_HALF.x, BEACH_HALF.y))
		else:
			at.append(Vector4(isl.x, -float(isl.y), r, r))
		wobble.append(SHORES.get(isl.kind, Vector4.ZERO))
	WATER.set_shader_parameter("shore_count", at.size())
	at.resize(MAX_SHORES)
	wobble.resize(MAX_SHORES)
	WATER.set_shader_parameter("shores", at)
	WATER.set_shader_parameter("wobble", wobble)


func _make_island(isl: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.set_meta("island", true)
	var r := float(isl.r)
	n.position = w(Vector2(isl.x, isl.y))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(isl.id) * 7919
	if isl.kind == &"palm":
		var land := model(&"island_palm", ISLAND)
		land.scale = Vector3.ONE * (r / ISLAND_BUILT_AT)
		n.add_child(land)
		return n
	if isl.kind == &"beach":
		var land := model(&"island_beach", ISLAND)
		land.position.z = BEACH_BACK
		n.add_child(land)
		return n
	match isl.kind:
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
		if _draw_item(it):
			continue
		live[it.id] = true
		var n: Node3D = _nodes.get(it.id)
		if n == null:
			n = _make_item(it)
			add_child(n)
			_nodes[it.id] = n
		var p := w(Vector2(it.x, it.y))
		match it.kind:
			&"tube", &"ink", &"surfboard":
				n.position = p + Vector3(0, 0.15 + sin(sim.t * 3.0 + it.id) * 0.1, 0)
				n.rotation.y += dt * 1.2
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
	if it.kind in [&"tube", &"ink", &"surfboard", &"junk"]:
		n.scale = Vector3.ONE * 1.4
	match it.kind:
		&"tube":
			n.add_child(SwimmerView.loose("Tube", Cosmetics.outfit()[&"tube"]))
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
			var board := SwimmerView.loose("Board", Cosmetics.outfit()[&"board"])
			board.scale = Vector3.ONE * 0.85
			n.add_child(board)
			_ring(n, Color("ffe066"))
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


func _rope_span(a: Vector2, b: Vector2) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.2:
		return
	var mid := w((a + b) * 0.5)
	_put(&"cord", mid, Basis(Vector3.UP, d.angle()) * Basis.from_scale(Vector3(len, 1.0, 1.0)))
	_shade(mid, Vector2(absf(d.x) * 0.55 + 0.6, absf(d.y) * 0.55 + 0.6), false)
	var steps := maxi(1, int(len / 1.35))
	for i in steps + 1:
		var q := a + d * (float(i) / steps)
		if _near(q.y):
			_put(&"float", w(q, sin(sim.t * 2.0 + i * 0.8) * 0.04))


## The way through: a big green buoy with a flag at each end of a gap (bible CV-7).
func _gap_buoy(at: Vector2) -> void:
	var p := w(at, sin(sim.t * 1.7 + at.x) * 0.06)
	_put(&"gap", p, Basis(Vector3.FORWARD, sin(sim.t * 1.4 + at.x) * 0.06))
	_shade(p, Vector2.ONE * 1.1)


func _rope_row(it: Dictionary) -> void:
	var gaps: Array = it.gaps.duplicate()
	gaps.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var y := float(it.y)
	var x := -Tune.LANE_HALF - 1.0
	for g: Array in gaps:
		var g0 := float(g[0]) - float(g[1])
		_rope_span(Vector2(x, y), Vector2(g0, y))
		_gap_buoy(Vector2(g0, y))
		x = float(g[0]) + float(g[1])
		_gap_buoy(Vector2(x, y))
	_rope_span(Vector2(x, y), Vector2(Tune.LANE_HALF + 1.0, y))


func _ring(n: Node3D, c: Color) -> void:
	part(torus(0.7, 0.8), c, Vector3(0, -0.12, 0), Vector3.ZERO, Vector3.ONE, n, true, 0.6)


# --- Swimmer ---------------------------------------------------------------------------------------------------

func _in_opening() -> bool:
	return sim.mode == RunSim.Mode.REST and not shop_mode and (title_mode or opening_t >= 0.0)


func _sync_swimmer(dt: float) -> void:
	var s := _swimmer
	var resting := sim.mode == RunSim.Mode.REST
	if _in_opening():
		if dt <= 0.0:
			s.position = SwimmerView.DIVE_AT
		s.place(SwimmerView.DIVE_AT)
		if opening_t >= 0.0:
			var was := opening_t
			opening_t += dt * (2.5 if hurry else 1.0)
			for cue: Array in [[SwimmerView.WAKE, &"hop"], [SwimmerView.RUN, &"leap"]]:
				if was < float(cue[0]) and opening_t >= float(cue[0]):
					Feel.on_event({"kind": cue[1]})
		s.rotation.y = 0.0
		s.visible = true
		s.opening(sim, dt, opening_t)
		return
	if resting and dt > 0.0:
		s.place(w(sim.pos, 0.0))  # off the lounger to the wardrobe's spot
	s.position = w(sim.pos, 0.0)
	s.sync(sim, dt)
	if resting:
		s.rotation.y = 0.0
	else:
		s.rotation.y = -sim.heading  # the way they face is the way they swim
		if sim.spin_t > 0.0:
			s.rotation.y = fposmod(sim.t * 18.0, TAU)
		elif sim.net_t > 0.0:
			s.rotation.y += sin(sim.t * 26.0) * 0.3
		elif sim.stun_t > 0.0:
			s.rotation.y += sin(sim.t * 30.0) * 0.25
	if sim.mode == RunSim.Mode.CAUGHT:
		if _gulp_t < 0.0:
			_gulp_t = 0.0
		_gulp_t += dt
		s.visible = _gulp_t < 0.14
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
	_cap = _swimmer.loose_hat()
	var s := sim.shark
	var p := sim.pos
	if not s.is_empty():
		p = Vector2(s.pos) + Vector2(s.head) * 1.4
	_cap.position = w(p, 0.6)
	_cap_v = Vector3(randf_range(-2.0, 2.0), 7.0, -2.5)
	add_child(_cap)


# --- Sharks ----------------------------------------------------------------------------------------------------

func _make_shark(type: StringName) -> SharkView:
	var n := SharkView.new(type)
	var bulge := part(torus(0.9, 1.15), Color.WHITE, Vector3(0, 0.02, -0.65), Vector3.ZERO, Vector3.ONE, n, true, 0.6)
	bulge.name = "Bulge"
	var alarm := part(torus(1.9, 2.2), Color("ff3b30"), Vector3(0, 0.05, 0.1), Vector3.ZERO, Vector3.ONE, n, true, 0.8)
	var am: StandardMaterial3D = alarm.material_override.duplicate()
	am.render_priority = 4
	alarm.material_override = am
	alarm.name = "Alarm"
	return n


func _sync_sharks(dt: float) -> void:
	var live := {}
	for s in sim.sharks:
		live[s.id] = true
		var n: SharkView = _sharks.get(s.id)
		if n == null:
			n = _make_shark(s.type)
			add_child(n)
			_sharks[s.id] = n
		n.position = w(s.pos)
		n.sync(s, sim.pos, sim.t, dt)
		var bulge: MeshInstance3D = n.get_node("Bulge")
		bulge.visible = float(s.bulge) > 0.02
		var bs := 0.6 + float(s.bulge) * 0.9 + sin(sim.t * 18.0) * 0.06
		bulge.scale = Vector3(bs, 1.0, bs)
		_sync_warning(s, n)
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
		(alarm.material_override as StandardMaterial3D).albedo_color = Color("ff7514").lerp(Color("ff2a1f"), k) * Color(1, 1, 1, 0.80 + 0.16 * beat)
	var dir: Vector2 = s.get("warn_dir", Vector2.ZERO)
	var lane: MeshInstance3D = _lanes.get(s.id)
	if k <= 0.0 or dir.length() < 0.5:
		if lane:
			lane.visible = false
		return
	if lane == null:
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
				_meg_shadow = SharkView.new(&"megalodon")
				_meg_shadow.as_shadow(_meg_dark)
				_meg_shadow.scale = Vector3(4.0, 0.12, 4.0)
				_meg_shadow.rotation.y = -PI / 2  # crossing left to right
				add_child(_meg_shadow)
			_meg_shadow.idle(sim.t, 5.0, 0.0)
			_meg_shadow.position = Vector3(lerpf(-34.0, 34.0, k), 0.05, -sim.pos.y - 22.0)
		else:
			if _meg_shadow:
				_meg_shadow.queue_free()
				_meg_shadow = null
			if _wave == null:
				_wave = _make_wave()
				add_child(_wave)
			_wave.position = Vector3(cam_x, sin(sim.t * 5.0) * 0.08, -float(m.wave_y))
			# The old shark rides right behind its wave, jaws working.
			var meg: SharkView = _wave.get_node("Meg")
			meg.idle(sim.t, 9.0, 0.55 + 0.45 * sin(sim.t * 7.0))
			meg.position.x = clampf(sim.pos.x - cam_x, -7.0, 7.0)
			# It dives as the wave reaches you: it never bites, and it must not hide the swimmer.
			var up := smoothstep(1.5, 7.0, sim.pos.y - float(m.wave_y))
			meg.position.y = 0.35 - 6.0 * (1.0 - up)
			meg.visible = up > 0.01
	WATER.set_shader_parameter("dip", dip)


## The Megalodon's wave with the old shark behind it.
func _make_wave() -> Node3D:
	var n := Node3D.new()
	if _wave_mesh == null:
		_wave_mesh = _cut_wave()
	var face := MeshInstance3D.new()
	face.mesh = _wave_mesh
	face.material_override = Character.PAINT
	n.add_child(face)
	var meg := SharkView.new(&"megalodon")
	meg.name = "Meg"
	meg.scale = Vector3.ONE * 2.6
	meg.position = Vector3(0, 0.35, 5.6)
	n.add_child(meg)
	return n


static var _wave_mesh: ArrayMesh

## A rolling wall of water: dark face, bright lip curling over in scallops, foam on top.
static func _cut_wave() -> ArrayMesh:
	# Profile from the front foot, up the face, over the lip and down the back: [z, y, colour of the strip that follows].
	var cut := [[-1.6, -0.25, Color("1a8fa8")], [-0.95, 0.35, Color("2ba7bf")], [-1.0, 1.0, Color("f4fdff")], [-0.35, 1.5, Color("e3f8fb")],
		[0.45, 1.15, Color("3bb4cc")], [1.4, 0.45, Color("2a9fb8")], [2.5, -0.3, Color.WHITE]]
	var fine := 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last: Array[Vector3] = []
	for i in 177:
		var x := -22.0 + i * 0.25
		var row: Array[Vector3] = []
		var swell := 1.0 + 0.10 * sin(x * 0.9) + 0.06 * sin(x * 2.1 + 1.0)
		var curl := absf(sin(x * 1.15 + 0.4 * sin(x * 0.5)))
		for c in cut.size() - 1:
			for k in fine if c < cut.size() - 2 else fine + 1:
				var t := float(k) / fine
				var q := [cut[maxi(c - 1, 0)], cut[c], cut[c + 1], cut[mini(c + 2, cut.size() - 1)]]
				var z := cubic_interpolate(q[1][0], q[2][0], q[0][0], q[3][0], t)
				var y := cubic_interpolate(q[1][1], q[2][1], q[0][1], q[3][1], t)
				var lip := exp(-pow((c + t - 2.0) / 0.55, 2.0))
				row.append(Vector3(x, y * swell - lip * curl * 0.22, z - lip * curl * 0.42))
		if not last.is_empty():
			for j in row.size() - 1:
				st.set_color((cut[mini(j / fine, cut.size() - 2)][2] as Color).srgb_to_linear())
				for v: Vector3 in [last[j], row[j], row[j + 1], last[j], row[j + 1], last[j + 1]]:
					st.add_vertex(v)
		last = row
	st.generate_normals()
	return st.commit()


# --- Effects ---------------------------------------------------------------------------------------------------

func splash(p: Vector2, c := Color.WHITE, size := 1.0, life := 0.6) -> void:
	var n := part(torus(0.5 * size, 0.7 * size), c, w(p, 0.03), Vector3.ZERO, Vector3.ONE, null, true, 0.8)
	n.material_override = n.material_override.duplicate()
	add_child(n)
	_fx.append({"node": n, "t": 0.0, "life": life, "grow": 3.0, "a": 0.8})
	if c == Color.WHITE:
		_drops(p, size, life)


## A burst of chunky drops thrown up by a splash.
func _drops(p: Vector2, size: float, life: float) -> void:
	var n := Character.make_spray(12)
	n.position = w(p, 0.0)
	add_child(n)
	_fx.append({"node": n, "t": 0.0, "life": life * 1.25, "size": size, "drops": true, "seed": randf() * 50.0})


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
		if k >= 1.0:
			f.node.queue_free()
			_fx.erase(f)
			continue
		if f.has("drops"):
			_throw_drops(f, k)
			continue
		var n: MeshInstance3D = f.node
		var s := 1.0 + k * float(f.grow)
		n.scale = Vector3(s, n.scale.y, s)
		var m := n.material_override as StandardMaterial3D
		m.albedo_color.a = (1.0 - k) * float(f.a)


func _throw_drops(f: Dictionary, k: float) -> void:
	var mm := (f.node as MultiMeshInstance3D).multimesh
	var size := float(f.size)
	for i in mm.instance_count:
		var r := float(f.seed) + i * 2.4
		var far := size * (1.1 + 0.9 * absf(sin(r * 5.0))) * k
		var up := size * (1.5 + 1.6 * absf(cos(r * 3.0))) * 4.0 * k * (1.0 - k) * 0.6
		var sc := maxf(0.001, 0.32 * size * (1.0 - k) * (0.7 + 0.6 * absf(sin(r))))
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(r, k * 6.0, 0)).scaled(Vector3.ONE * sc), Vector3(cos(r) * far, up, sin(r) * far)))


func on_event(e: Dictionary) -> void:
	match e.kind:
		&"push_off":
			splash(Vector2(e.x, e.y), Color.WHITE, 1.2)
		&"sprint":
			splash(Vector2(e.x, e.y), Color.WHITE, 1.1, 0.4)
		&"perfect":
			splash(Vector2(e.x, e.y), Color("ffd23f"), 1.8, 0.7)
			splash(Vector2(e.x, e.y), Color.WHITE, 1.4, 0.6)
			shake = maxf(shake, 0.35)
		&"pickup":
			splash(Vector2(e.x, e.y), Color("ffdf7a") if e.item == &"shell" else Color("ffe066"), 0.6 if e.item == &"shell" else 1.0, 0.4 if e.item == &"shell" else 0.5)
			if e.item == &"ink":
				ink_cloud(Vector2(e.x, e.y))
		&"sting", &"bonk":
			splash(Vector2(e.x, e.y), Color("f0b8fa") if e.kind == &"sting" else Color("ffb703"), 0.8, 0.5)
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
