class_name OceanView
extends Node3D
## Draws a RunSim: the ocean, islands, swimmer, sharks, pickups and hazards. Finished to the art bible: the water, the beach,
## the palm island, shells, coconuts, jellies, ropes and buoys (models from art/export). The rest is still placeholder, primitive meshes made here. Reads the sim every frame; never changes it. Sim (x, y) -> world (x, 0, -y).


const WATER := preload("res://assets/materials/water.tres")
const SEA_FLOOR := preload("res://assets/materials/sea_floor.tres")
const ISLAND := preload("res://assets/materials/island.tres")
const MODELS := {
	&"island_palm": preload("res://art/export/island_palm.glb"),
	&"island_beach": preload("res://art/export/island_beach.glb"),
	&"shell": preload("res://art/export/pickup_shell.glb"),
	&"island_sandbar": preload("res://art/export/island_sandbar.glb"),
	&"island_lighthouse": preload("res://art/export/island_lighthouse.glb"),
	&"island_raft": preload("res://art/export/island_raft.glb"),
	&"nut": preload("res://art/export/pickup_nut.glb"),
	&"coconut": preload("res://art/export/pickup_coconut.glb"),
	&"jelly": preload("res://art/export/hazard_jelly.glb"),
	&"crab": preload("res://art/export/critter_crab.glb"),
	&"float": preload("res://art/export/rope_float.glb"),
	&"cord": preload("res://art/export/rope_cord.glb"),
	&"gap": preload("res://art/export/rope_gap.glb"),
	&"lane_coral": preload("res://art/export/lane_coral.glb"),
	&"lane_cream": preload("res://art/export/lane_cream.glb"),
	&"ring": preload("res://art/export/pickup_ring.glb"),
	&"ink": preload("res://art/export/pickup_ink.glb"),
	&"barrel": preload("res://art/export/hazard_barrel.glb"),
	&"log": preload("res://art/export/hazard_log.glb"),
	&"seaweed": preload("res://art/export/hazard_seaweed.glb"),
	&"boat_navy": preload("res://art/export/hazard_boat_navy.glb"),
	&"boat_orange": preload("res://art/export/hazard_boat_orange.glb"),
	&"boat_teal": preload("res://art/export/hazard_boat_teal.glb"),
	&"best_line": preload("res://art/export/best_line.glb"),
	&"floor_reef": preload("res://art/export/floor_reef.glb"),
	&"floor_kelp": preload("res://art/export/floor_kelp.glb"),
	&"floor_anchor": preload("res://art/export/floor_anchor.glb"),
	&"floor_star": preload("res://art/export/floor_star.glb"),
}
## Models that repeat: every copy of one is a single draw (bible BU-2), placed afresh each frame. name -> most at once.
const BATCHES := {&"shell": 64, &"nut": 64, &"coconut": 16, &"jelly": 64, &"float": 160, &"cord": 48, &"gap": 32, &"lane_coral": 32, &"lane_cream": 32,
	&"ring": 16, &"ink": 8, &"barrel": 24, &"log": 24, &"seaweed": 24, &"floor_reef": 12, &"floor_kelp": 12, &"floor_anchor": 6, &"floor_star": 12,
	&"crab": 6}
## The crabs that live on an island: where (x, height, z, as built) and which way they face.
const CRABS := {&"beach": [[Vector3(-1.9, 0.645, -4.6), 0.5], [Vector3(1.5, 0.635, -4.5), -0.4]], &"palm": [[Vector3(1.75, 0.505, 1.35), 0.35]]}
const SEAWEED_BUILT_AT := 2.6  ## m, its radius in build_props.py
const BOATS := [&"boat_navy", &"boat_orange", &"boat_teal"]
const NOISE := preload("res://assets/textures/water_noise.png")
## The water effects that lie on the surface, each one quad (kept as files so the phone gets them compiled in advance).
const SHEETS := {
	&"flow": preload("res://assets/shaders/flow.gdshader"),
	&"whirl": preload("res://assets/shaders/whirl.gdshader"),
	&"wake": preload("res://assets/shaders/wake.gdshader"),
	&"net": preload("res://assets/shaders/net.gdshader"),
}
const ISLAND_BUILT_AT := 3.3  ## m, the radius the island models are made at (RADIUS in build_islands.py)
## Their outlines, the wobble's three phases and strength: as in build_islands.py.
const SHORES := {&"palm": Vector4(1.4824, 0.6479, 2.4872, 0.055), &"beach": Vector4(0.0, 1.5708, 1.5708, 0.04),
	&"sandbar": Vector4(0.40, 2.10, 1.00, 0.070), &"lighthouse": Vector4(2.60, 1.10, 0.30, 0.055)}
const HALO := preload("res://assets/shaders/halo.gdshader")
const LAMP := Vector3(-0.70, 3.65, -0.75)  ## the lighthouse's, as built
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
var shop_beach := false  ## choosing a beach: the camera stands back
var _beach_k := 0.0
var _beach: StringName = &"beach_home"  ## Cosmetics.ITEMS: which one every run starts on
var _prop: Node3D  ## a surfboard being tried on, stood in the sand

var _water: MeshInstance3D
var _floor: MeshInstance3D
var _foam_shader: Shader
var _nodes := {}  ## id -> Node3D (islands, items)
var _sharks := {}  ## id -> Node3D
var _lanes := {}  ## shark id -> strike-lane MeshInstance3D
var _lane_shader: Shader
var _was_thrown := false  ## a boat had the swimmer in the air last frame
var _swimmer: SwimmerView
var _batches := {}  ## name -> MultiMesh
var _best_line: Node3D
var _wave: Node3D
var _meg_shadow: SharkView
var _beat := 0.0  ## how far the warning ring's pulse has got
var _beat_t := 0.0
var _meg_dark: StandardMaterial3D
var _fx: Array[Dictionary] = []  ## short-lived rings and splashes
var _mats := {}
var _finale: Finale  ## the ending, from the bite until the next run
var _warm := 0  ## frames left of the warm-up
var _warm_node: Node3D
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
	_meg_dark = mat(Color("08296b"), true, 0.55).duplicate()
	_meg_dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS  # one even shade where fins overlap
	_meg_dark.render_priority = 2  # over the water, or the surface washes it out
	_lane_shader = Shader.new()
	_lane_shader.code = LANE_SHADER
	if _wave_mesh == null:
		_wave_mesh = _cut_wave()
	_warm_up()


## Everything that turns up later in a run, drawn once at a speck's size in the first frames: otherwise its first
## appearance uploads the mesh and builds the pipeline in the middle of a chase.
func _warm_up() -> void:
	var n := Node3D.new()
	n.position = SwimmerView.LOUNGE
	n.scale = Vector3.ONE * 0.004
	add_child(n)
	_warm_node = n
	for kind: StringName in SharkView.MODELS:
		n.add_child(_make_shark(kind))
	for key: StringName in SHEETS:
		n.add_child(_overlay(key, Vector2.ONE, 2))
	for key: StringName in BOATS:
		n.add_child(model(key))
	for key: StringName in [&"island_sandbar", &"island_lighthouse", &"island_raft"]:
		n.add_child(model(key, ISLAND))
	var lane := _overlay(&"", Vector2.ONE, 3)
	(lane.material_override as ShaderMaterial).shader = _lane_shader
	n.add_child(lane)
	n.add_child(_make_wave())
	n.add_child(Finale.make_sky())
	n.add_child(Finale.make_collar())
	n.add_child(foam_ring(3.0))
	_warm = 4


## A flat square on the water with one of the SHEETS on it.
func _overlay(key: StringName, size: Vector2, layer: int) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = size
	var m := ShaderMaterial.new()
	if key != &"":
		m.shader = SHEETS[key]
	if key in [&"flow", &"wake"]:
		m.set_shader_parameter("noise", NOISE)
	if key in [&"flow", &"net"]:
		m.set_shader_parameter("size", size)
	m.render_priority = layer
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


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
	sun.shadow_enabled = false  # every shadow is painted (bible LT-12)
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
	if _finale:
		_finale.queue_free()
		_finale = null
	if _wave:
		_wave.queue_free()
		_wave = null
	if _meg_shadow:
		_meg_shadow.queue_free()
		_meg_shadow = null
	_swimmer = SwimmerView.new()
	_swimmer.wear(Cosmetics.outfit())
	_beach = Cosmetics.outfit()[&"beach"]
	add_child(_swimmer)
	opening_t = -1.0
	hurry = false
	_close = 1.0 if title_mode else 0.0
	_close_at = SwimmerView.LOUNGE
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
	var beach: StringName = outfit.get(&"beach", &"beach_home")
	if beach == _beach:
		return
	_beach = beach
	for isl in sim.islands:
		if isl.kind == &"beach" and _nodes.has(isl.id):
			_nodes[isl.id].queue_free()
			_nodes.erase(isl.id)


## The wardrobe is open on this slot: the tube goes round their waist, the board stands beside them.
func show_slot(slot: StringName, outfit: Dictionary) -> void:
	shop_beach = shop_mode and slot == &"beach"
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
	_begin_batches()
	_sync_islands()
	_sync_items(dt)
	_sync_lanes()
	_sync_floor()
	if _warm > 0 and dt > 0.0:
		_warm -= 1
		for key: StringName in BATCHES:
			_put(key, SwimmerView.LOUNGE, Basis.from_scale(Vector3.ONE * 0.004))
		if _warm == 0:
			_warm_node.queue_free()
	_sync_sharks(dt)
	if _finale:
		_step_finale(dt)
	else:
		_sync_swimmer(dt)
	_sync_meg(dt)
	_step_fx(dt)
	_update_camera(dt)
	var c := Vector3(cam_x, 0.0, -cam_y - 15.0)
	_water.position = Vector3(c.x, 0.0, c.z)
	_floor.position = Vector3(c.x, FLOOR_Y, c.z)


# --- The ending ------------------------------------------------------------------------------------------------

func _start_finale() -> void:
	var by := -1
	for s in sim.sharks:
		if s.gulped:
			by = s.id
	if not _sharks.has(by):
		return
	var lands: Array[Vector3] = []
	for isl in sim.islands:
		if absf(float(isl.y) - sim.pos.y) < 60.0:
			lands.append(sim.land_of(isl))
	for mark: String in ["Bulge", "Alarm"]:
		(_sharks[by].get_node(mark) as Node3D).visible = false
	if _lanes.has(by):
		_lanes[by].visible = false
	_finale = Finale.new()
	add_child(_finale)
	_finale.setup(sim.pos, _sharks[by], _swimmer, cam.transform, lands)


func _step_finale(dt: float) -> void:
	for cue in _finale.step(dt):
		Feel.on_event({"kind": cue})
		match cue:
			&"fin_toss":
				_finale.crown(1.5)
			&"fin_rise":
				_finale.crown(2.2)
				_finale.jolt(0.8)
			&"fin_chomp":
				_finale.jolt(1.0)
			&"fin_flop":
				_finale.crown(2.7)
				_finale.jolt(1.0)
	_finale.pose_shark(sim.t, dt)
	_finale.pose_him(sim.t, dt)


## The results are up and leave this much of the screen open (Hud.over_band).
func frame_finale(band: Vector2) -> void:
	if _finale:
		_finale.want_band = band


## A touch during the ending: straight to the shark lying there, pleased with itself.
func skip_finale() -> void:
	if _finale:
		_finale.skip()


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
		cam.position = cam.position.lerp(Vector3(rx, 4.9, -cam_y + 6.9), s)
		look = look.lerp(Vector3(rx, 0.15, -cam_y + 0.6), s)
		_beach_k = move_toward(_beach_k, 1.0 if shop_beach else 0.0, dt * 2.5)
		var far := smoothstep(0.0, 1.0, _beach_k) * s
		cam.position = cam.position.lerp(Vector3(0.6, 14.0, 13.6), far)
		look = look.lerp(Vector3(0.3, 0.0, 5.6), far)
	cam.look_at(look + sh, Vector3.UP)
	if _finale:
		_finale.pose_camera(cam)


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


## One soft shadow lying at a height of its own (on sand).
func _shade_top_at(at: Vector3, half: Vector2) -> void:
	var i := _shade_top.visible_instance_count
	if i < MAX_SHADES:
		_shade_top.visible_instance_count = i + 1
		_shade_top.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(half.x, 1.0, half.y)), at))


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
		mi.material_override = ISLAND if key == &"seaweed" else Character.PAINT  # weed sways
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
		&"seaweed":
			if _near(it.y):
				var p := w(Vector2(it.x, it.y), 0.02)
				var sc := float(it.r) / SEAWEED_BUILT_AT
				_put(&"seaweed", p, Basis(Vector3.UP, sin(it.id * 1.7) * 0.7).scaled(Vector3(sc, 1.0, sc)))
				_shade(p, Vector2.ONE * float(it.r) * 1.1)
		&"junk":
			if _near(it.y):
				var wob := float(it.get("wobble", 0.0))
				var p := w(Vector2(it.x, it.y), 0.05 + sin(sim.t * 2.0 + it.id) * 0.06) + Vector3(sin(sim.t * 30.0) * 0.08 * wob, 0, 0)
				var turn := sim.t * 9.0 if it.flying else sin(it.id * 2.1) * 0.5
				_put(&"log" if it.get("log", false) else &"barrel", p, Basis(Vector3.UP, turn) * Basis(Vector3.BACK, sin(sim.t * 25.0) * 0.25 * wob + sin(sim.t * 1.3 + it.id) * 0.10))
				_shade(p, Vector2(1.5, 1.0) if it.get("log", false) else Vector2(1.0, 1.2))
		&"ink":
			if _near(it.y):
				var p := w(Vector2(it.x, it.y), 0.12 + sin(sim.t * 3.0 + it.id) * 0.08)
				_put(&"ink", p, Basis(Vector3.UP, sin(sim.t * 0.9 + it.id) * 0.5))
				_shade(p, Vector2.ONE * 1.2)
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


## What lies on the bottom: a few quiet shapes, always the same ones in the same places (bible CV-12, BU-5).
func _sync_floor() -> void:
	var first := floori((cam_y - 24.0) / 8.0)
	for i in range(first, first + 11):
		var h := absi(hash(i * 7 + 3))
		if h % 10 < 3:
			continue
		var pick := h / 10 % 12
		var key: StringName = &"floor_anchor" if pick == 0 else ([&"floor_reef", &"floor_kelp", &"floor_star"] as Array)[pick % 3]
		var x := float(h / 1000 % 1000) / 1000.0 * 26.0 - 13.0
		var y := (i + float(h / 77 % 100) / 100.0) * 8.0
		if y < 6.0:
			continue  # the beach
		_put(key, w(Vector2(x, y), FLOOR_Y), Basis(Vector3.UP, float(h % 628) / 100.0) * Basis.from_scale(Vector3.ONE * (1.1 + float(h / 13 % 10) * 0.05)))


func _make_best_line() -> Node3D:
	var n := Node3D.new()
	n.add_child(model(&"best_line"))
	var l := Label3D.new()
	l.text = "BEST"
	l.font = Slip3Ui.font(900)
	l.font_size = 96
	l.pixel_size = 0.013
	l.outline_size = 26
	l.modulate = Color("ffd23f")
	l.outline_modulate = Color("13324a")
	l.rotation_degrees = Vector3(-90, 0, 0)
	l.position = Vector3(0, 0.10, 1.1)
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
	for isl in sim.islands:
		var n: Node3D = _nodes[isl.id]
		if n.has_meta("floats"):  # a raft: it bobs, and shades the water under it
			var deck: Node3D = n.get_meta("floats")
			deck.position.y = sin(sim.t * 1.3 + isl.id) * 0.05
			deck.rotation = Vector3(sin(sim.t * 0.9 + isl.id) * 0.016, 0.0, sin(sim.t * 1.1) * 0.016)
			_shade(n.position, Vector2.ONE * float(isl.r) * 1.18)
		if CRABS.has(isl.kind) and (isl.kind != &"beach" or _beach == &"beach_home") and absf(cam_y - float(isl.y)) < 60.0:
			for i in (CRABS[isl.kind] as Array).size():
				_crab(isl, i)
	if changed:
		_sync_shores()
	var stand := w(sim.pos) if sim.mode == RunSim.Mode.REST else Vector3(0, 0, 1e6)
	if _in_opening():
		stand = _swimmer.hips() if opening_t > SwimmerView.WAKE and opening_t < SwimmerView.DIVE - 0.25 else Vector3(0, 0, 1e6)
	ISLAND.set_shader_parameter("stand", Vector3(stand.x, 0.0, stand.z))


## A crab about its business: a quick scuttle sideways, a good long think, and back.
func _crab(isl: Dictionary, i: int) -> void:
	var home: Vector3 = CRABS[isl.kind][i][0]
	var yaw: float = CRABS[isl.kind][i][1]
	var k := 1.0 if isl.kind == &"beach" else float(isl.r) / ISLAND_BUILT_AT
	var at := w(Vector2(isl.x, isl.y)) + (home * k if isl.kind != &"beach" else home + Vector3(0, 0, BEACH_BACK))
	var t := fposmod(sim.t + float(isl.id) * 1.7 + i * 2.6, 7.0)
	var go := smoothstep(0.0, 0.7, t) - smoothstep(3.6, 4.3, t)
	var busy := float(t < 0.7 or (t > 3.6 and t < 4.3))
	var turn := Basis(Vector3.UP, yaw)
	at += turn * Vector3((go - 0.5) * 0.5, absf(sin(sim.t * 24.0)) * 0.05 * busy, 0.0) * k
	var tap := sin(sim.t * 24.0) * 0.10 * busy + sin(sim.t * 1.6 + i) * 0.03
	_put(&"crab", at, turn * Basis(Vector3.BACK, tap) * Basis.from_scale(Vector3.ONE * k))
	_shade_top_at(at + Vector3(0.05, 0.03, 0), Vector2(0.62, 0.42) * k)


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
	if isl.kind == &"beach":
		var beach := model(&"island_beach", ISLAND)
		if _beach != &"beach_home":  # the others are only loaded when they're wanted
			var scene: Node = (load("res://art/export/%s.glb" % Cosmetics.ITEMS[_beach].model) as PackedScene).instantiate()
			beach.mesh = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
			scene.free()
		beach.position.z = BEACH_BACK
		n.add_child(beach)
		return n
	var land := model(StringName("island_" + isl.kind), ISLAND)
	var k := r / ISLAND_BUILT_AT
	land.scale = Vector3.ONE * k
	n.add_child(land)
	match isl.kind:
		&"raft":
			n.set_meta("floats", land)
			n.add_child(foam_ring(r * 0.95))
		&"lighthouse":
			var quad := QuadMesh.new()
			quad.size = Vector2.ONE * 4.2
			var m := ShaderMaterial.new()
			m.shader = HALO
			m.render_priority = 3
			var halo := MeshInstance3D.new()
			halo.mesh = quad
			halo.material_override = m
			halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			halo.position = LAMP * k
			n.add_child(halo)
	return n


# --- Items -----------------------------------------------------------------------------------------------------

func _sync_items(dt: float) -> void:
	var live := {}
	for it in sim.items:
		if _finale and _finale.hides(Vector2(it.get("x", 0.0), it.y)):
			if _nodes.has(it.id):
				live[it.id] = true
				_nodes[it.id].visible = false
			continue  # nothing between the camera and the ending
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
			&"tube", &"surfboard":
				n.position = p + Vector3(0, 0.15 + sin(sim.t * 3.0 + it.id) * 0.1, 0)
				n.rotation.y += dt * 1.2
				if _near(it.y):
					_put(&"ring", n.position)
					_shade(p, Vector2.ONE * 1.2)
			&"boat":
				_sync_boat(it, n)
			&"whirl":
				n.rotation.y += dt * 0.4 * float(it.spin)
			&"net":
				if it.torn and not n.has_meta("torn"):
					n.set_meta("torn", true)
					var nm: ShaderMaterial = (n.get_child(0) as MeshInstance3D).material_override
					nm.set_shader_parameter("torn", 1.0)
				var caught: bool = sim.net_id == int(it.id) and sim.net_t > 0.0
				n.position.y = sin(sim.t * 18.0) * 0.06 if caught else 0.0
				if _near(it.y):
					var half := Vector2(it.w, it.h) * 0.5
					var across := int(it.w / 0.9)
					for side in [-1.0, 1.0]:
						for i in across + 1:
							_put(&"float", n.position + Vector3(lerpf(-half.x, half.x, float(i) / across), 0.02, side * half.y), Basis.from_scale(Vector3.ONE * 0.55))
	for id: int in _nodes.keys():
		if not live.has(id) and not _nodes[id].has_meta("island"):
			_nodes[id].queue_free()
			_nodes.erase(id)


func _make_item(it: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.position = w(Vector2(it.x, it.y))
	match it.kind:
		&"tube":
			var tube := SwimmerView.loose("Tube", Cosmetics.outfit()[&"tube"])
			tube.scale = Vector3.ONE * 1.35
			n.add_child(tube)
		&"surfboard":
			var board := SwimmerView.loose("Board", Cosmetics.outfit()[&"board"])
			board.scale = Vector3.ONE * 1.0
			board.position.y = 0.1
			n.add_child(board)
		&"current":
			var q := _overlay(&"flow", Vector2(Tune.CURRENT_HALF_W * 2.0, float(it.len)), 1)
			q.position = Vector3(0, 0.03, -float(it.len) * 0.5)
			q.rotation.y = 0.0 if float(it.dir) > 0.0 else PI
			n.add_child(q)
		&"rip":
			n.position = w(Vector2(0.0, it.y))
			var q := _overlay(&"flow", Vector2(float(it.len), Tune.LANE_HALF * 2.0 + 6.0), 1)
			(q.material_override as ShaderMaterial).set_shader_parameter("speed", 5.0)
			q.position = Vector3(0, 0.03, -float(it.len) * 0.5)
			q.rotation.y = -PI * 0.5 * float(it.dir)
			n.add_child(q)
		&"boat":
			_make_boat(it, n)
		&"net":
			var q := _overlay(&"net", Vector2(it.w, it.h), 2)
			q.position.y = 0.06
			n.add_child(q)
		&"whirl":
			var q := _overlay(&"whirl", Vector2.ONE * float(it.r) * 2.0 / 0.90, 1)
			(q.material_override as ShaderMaterial).set_shader_parameter("spin", float(it.spin))
			q.position.y = 0.04
			n.add_child(q)
	return n


# --- Water set pieces ------------------------------------------------------------------------------------------

## A cartoon speedboat (model faces -Z), its foam wake, and the horn lane across the water.
func _make_boat(it: Dictionary, n: Node3D) -> void:
	var b := model(BOATS[int(it.get("color", 0)) % BOATS.size()])
	b.name = "Boat"
	n.add_child(b)
	b.rotation.y = -float(it.dir) * PI * 0.5
	var wake := _overlay(&"wake", Vector2.ONE, 2)
	wake.name = "Wake"
	n.add_child(wake)
	var lane := _overlay(&"", Vector2.ONE, 3)
	lane.name = "Lane"
	(lane.material_override as ShaderMaterial).shader = _lane_shader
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
	if b.visible and _near(y):
		_shade(b.position, Vector2(3.0, 1.7))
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
		wake.scale = Vector3(Tune.WAKE_HALF * 2.0 * (1.0 + 0.1 * sin(sim.t * 12.0)), 1.0, wl)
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
	if s.stroked:
		Feel.on_event({"kind": &"stroke", "effort": sim.effort})
	if resting:
		s.rotation.y = 0.0
	else:
		s.rotation.y = -sim.heading  # the way they face is the way they swim
		var thrown := SwimmerView.fly(sim)
		s.position.y = 9.6 * thrown * (1.0 - thrown)  # 2.4 m up
		if _was_thrown and thrown <= 0.0:
			splash(sim.pos, Color.WHITE, 1.8, 0.6)
		_was_thrown = thrown > 0.0
		if sim.daze_t > 0.0:
			s.rotation.y += sin(sim.t * 2.0) * 0.3
		elif sim.spin_t > 0.0:
			s.rotation.y = fposmod(sim.t * 18.0, TAU)
		elif sim.net_t > 0.0:
			s.rotation.y += sin(sim.t * 26.0) * 0.3
		elif sim.stun_t > 0.0:
			s.rotation.y += sin(sim.t * 30.0) * 0.25
	s.visible = true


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
		if _finale and s.gulped:
			continue  # the ending has it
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
		# Added up step by step: sin(t * a changing speed) races, and strobes late in a run.
		_beat += clampf(sim.t - _beat_t, 0.0, 0.05) * lerpf(14.0, 30.0, k)
		_beat_t = sim.t
		var beat := 0.5 + 0.5 * sin(_beat)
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
			# From above, deeper = smaller; it stays over the painted floor or its eyes would be left behind.
			meg.position.y = 0.35 - 1.6 * (1.0 - up)
			meg.position.z = 5.6 + 2.5 * (1.0 - up)
			meg.rotation.x = -0.35 * (1.0 - up)
			meg.scale = Vector3.ONE * 2.6 * maxf(up, 0.02)
			meg.visible = up > 0.03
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
	var cut := [[-1.6, -0.25, Color("1f86c9")], [-0.95, 0.35, Color("2eb3f0")], [-1.0, 1.0, Color("ffffff")], [-0.35, 1.5, Color("ffffff")],
		[0.45, 1.15, Color("42c4f5")], [1.4, 0.50, Color("2eb3f0")], [2.3, 0.10, Color.WHITE], [2.6, -0.12, Color.WHITE]]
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
				var tail := smoothstep(0.4, 2.3, z) * (0.22 * sin(x * 0.8 + 2.0) + 0.13 * sin(x * 1.9))  # a ragged end, not a ruled one
				row.append(Vector3(x, y * swell - lip * curl * 0.22, z - lip * curl * 0.42 + tail))
		if not last.is_empty():
			for j in row.size() - 1:
				var strip := mini(j / fine, cut.size() - 2)
				var c0: Color = cut[strip][2]
				var c1: Color = cut[strip + 1][2] if strip == 4 else c0  # the back deepens softly; foam edges stay crisp
				var near := c0.lerp(c1, float(j % fine) / fine).srgb_to_linear()
				var far := c0.lerp(c1, float(j % fine + 1) / fine).srgb_to_linear()
				for v: Array in [[last[j], near], [row[j], near], [row[j + 1], far], [last[j], near], [row[j + 1], far], [last[j + 1], far]]:
					st.set_color(v[1])
					st.add_vertex(v[0])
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
		var n := part(sphere(1.0, 10), Color("3b3f8f"), w(p + Vector2(randf_range(-1.2, 1.2), randf_range(-1.2, 1.2)), 0.1),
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
			_start_finale()
		&"lunge", &"ram":
			splash(Vector2(e.x, e.y), Color.WHITE, 1.0, 0.4)
		&"island":
			splash(sim.pos, Color.WHITE, 1.0, 0.5)
		&"swamped":
			shake = 0.8
		&"boat_hit", &"boat_shark":
			splash(Vector2(e.x, e.y), Color.WHITE, 1.6, 0.6)
			shake = maxf(shake, 1.2 if e.kind == &"boat_hit" else 0.4)
		&"net_caught", &"shark_netted":
			splash(Vector2(e.x, e.y), Color("fff6e6"), 1.0, 0.5)
			shake = maxf(shake, 0.3)
		&"net_free":
			splash(Vector2(e.x, e.y), Color("fff6e6"), 1.4, 0.5)
		&"spin_out", &"shark_spun":
			splash(Vector2(e.x, e.y), Color.WHITE, 1.4, 0.6)
			shake = maxf(shake, 0.5)
		&"rope_bump":
			splash(Vector2(e.x, e.y), Color("ffd23f"), 0.7, 0.4)
		&"meg_wave":
			shake = 0.5
