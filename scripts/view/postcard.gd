class_name Postcard
extends Node3D
## The title screen as a postcard: the camera stands low in the shallows and looks back at a beach (scripts/beaches.gd),
## with the swimmer facing us and somewhere beautiful behind them. On the first touch something makes them run: they come
## at us and dive, while the camera swings round them on the sunny side and up, and lands exactly in the swim's camera.
## View only. OceanView makes one, lets it place the camera while `turn` is under 1, and hides it for the swim.
##
## Two things this has to get right:
## - Light. The swim's sun would be behind the swimmer here, so each beach brings its own light (project.godot,
##   [shader_globals]) and it is back to the swim's (SWIM) by the end of the turn.
## - The turn. They stay in the same part of the frame all the way round, so the eye has something to hold on to, and
##   they run and dive toward "up the screen" by the time it ends: that is the way to swim.

const FROM := 0.62  ## s into the opening: the camera lets go
const ROUND := 1.80  ## ... is behind them
const UP := 2.45  ## ... and is where the swim wants it
const HORIZON := 0.50  ## how far down the screen the horizon sits
const EYE := Vector3(0.0, 2.15, -4.3)  ## the title camera, on a tall phone
const SHOP_EYE := Vector3(0.0, 2.3, -3.2)
const SHOP_SPOT := Vector3(0.0, 0.2, 3.4)  ## where they stand to try things on

## The swim's light: the same numbers as [shader_globals] in project.godot (tools/tests/postcard_test.gd checks).
const SWIM := {&"sun_dir": Vector3(-0.396, 0.788, 0.472), &"sun_col": Vector3(0.64, 0.55, 0.35), &"sky_col": Vector3(0.38, 0.47, 0.68),
	&"sea_col": Vector3(0.24, 0.40, 0.62), &"rim_dir": Vector3(0.35, 0.30, -0.89), &"air_col": Vector3(0.60, 0.88, 0.98), &"sea_mood": Vector3.ONE}

const SKY := preload("res://assets/shaders/vista_sky.gdshader")
const BAY := preload("res://assets/shaders/bay.gdshader")

var id: StringName
var data: Dictionary
var turn := 0.0  ## 0 the postcard .. 1 the swim's camera
var t := -1.0  ## s since the first touch, below 0 before it
var _sky: MeshInstance3D
var _bay: MeshInstance3D
var _set := Node3D.new()  ## everything that's only here for the picture


func setup(beach: StringName) -> void:
	id = beach
	data = Beaches.LIST[beach]
	add_child(_set)
	_sky = _make_sky()
	add_child(_sky)
	_bay = _make_bay()
	add_child(_bay)
	_block_out()


## Back to the title.
func rest() -> void:
	t = -1.0
	turn = 0.0
	visible = true
	_light(1.0)


## Straight into a swim: nothing of this is drawn or lit.
func leave() -> void:
	t = UP
	turn = 1.0
	visible = false
	_light(0.0)


func start() -> void:
	t = 0.0


func step(dt: float) -> void:
	if t < 0.0 or turn >= 1.0:
		return
	t += dt
	turn = clampf((t - FROM) / (UP - FROM), 0.0, 1.0)
	_light(1.0 - smoothstep(FROM + 0.1, ROUND, t))
	if turn >= 1.0:
		leave()


# --- Light -------------------------------------------------------------------------------------------------------

## k: 1 this beach's light .. 0 the swim's.
func _light(k: float) -> void:
	var s := data.sun as Vector2
	var az := deg_to_rad(s.x)
	var up := deg_to_rad(s.y)
	var sun := Vector3(-sin(az) * cos(up), sin(up), -cos(az) * cos(up))
	var mine := {&"sun_dir": sun, &"sun_col": data.key, &"sky_col": data.fill, &"sea_col": data.bounce,
		&"rim_dir": Vector3(-sun.x * 0.5, 0.35, 0.85).normalized(), &"air_col": data.air, &"sea_mood": data.mood}
	for key: StringName in SWIM:
		var v: Vector3 = (SWIM[key] as Vector3).lerp(mine[key], k)
		RenderingServer.global_shader_parameter_set(key, v)
	RenderingServer.global_shader_parameter_set(&"air_far", float(data.haze) / maxf(k, 0.001) if k > 0.01 else 0.0)


# --- Camera ------------------------------------------------------------------------------------------------------

## The title's camera, for this shape of screen.
func _eye(cam: Camera3D, at: Vector3, horizon: float) -> Transform3D:
	var see := cam.get_viewport().get_visible_rect().size
	var tall := tan(deg_to_rad(cam.fov * 0.5)) * see.y / see.x  # half the picture's height, a metre away
	var pitch := atan((1.0 - 2.0 * horizon) * tall)
	return Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -pitch), at)


## swim: where the swim's camera is now. him: the middle of the swimmer.
func pose_camera(cam: Camera3D, swim: Transform3D, him: Vector3) -> void:
	var home := _eye(cam, EYE, HORIZON)
	if t < 0.0:
		var clock := Time.get_ticks_msec() / 1000.0
		home.origin += Vector3(sin(clock * 0.31) * 0.05, sin(clock * 0.9) * 0.03, 0)  # we're standing in the water
		cam.transform = home
		return
	var k := smoothstep(FROM, ROUND, t)
	var lift := smoothstep(FROM + 0.15, UP, t)
	# Round them, on the sunny side: angle, distance and height each go from one camera to the other.
	var a := home.origin - him
	var b := swim.origin - him
	var side := signf((data.sun as Vector2).x)
	var az_a := atan2(a.x, -a.z)
	var az_b := atan2(b.x, -b.z)
	az_b = az_a - side * fposmod(side * (az_a - az_b), TAU)
	var az := lerpf(az_a, az_b, k)
	var far := lerpf(Vector2(a.x, a.z).length(), Vector2(b.x, b.z).length(), lift)
	var at := him + Vector3(sin(az) * far, 0, -cos(az) * far)
	at.y = lerpf(home.origin.y, swim.origin.y, lift)
	# Which way: what the title looked at, then them, then what the swim looks at.
	var see_a := home.origin - home.basis.z * (home.origin.distance_to(him))
	var see_b := swim.origin - swim.basis.z * (swim.origin.y / maxf(0.1, swim.basis.z.y))
	var see := see_a.lerp(him, smoothstep(0.0, 0.35, k)).lerp(see_b, smoothstep(0.55, 1.0, lift))
	cam.transform = Transform3D(Basis.looking_at(see - at), at)
	if lift >= 1.0:
		cam.transform = swim


## Trying things on: the same picture from a step closer.
func shop_camera(cam: Camera3D) -> Transform3D:
	return _eye(cam, SHOP_EYE, 0.30)


func follow(cam: Camera3D) -> void:
	_sky.position = cam.position


# --- Sky and sea -------------------------------------------------------------------------------------------------

func _make_sky() -> MeshInstance3D:
	var dome := SphereMesh.new()
	dome.radius = 200.0
	dome.height = 400.0
	dome.radial_segments = 32
	dome.rings = 16
	var m := ShaderMaterial.new()
	m.shader = SKY
	var c: Array = data.sky
	m.set_shader_parameter("low", c[0])
	m.set_shader_parameter("high", c[1])
	m.set_shader_parameter("shade", c[2])
	var at := PackedVector3Array(data.clouds)
	m.set_shader_parameter("cloud_count", at.size())
	at.resize(8)
	m.set_shader_parameter("clouds", at)
	var mi := MeshInstance3D.new()
	mi.mesh = dome
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A flat ring of sea from the edge of the swim's water to the horizon.
func _make_bay() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		var a := TAU * i / 48.0
		var b := TAU * (i + 1) / 48.0
		for r: Array in [[50.0, 80.0], [80.0, 199.0]]:
			var q := [Vector3(sin(a), 0, cos(a)), Vector3(sin(b), 0, cos(b))]
			for v: Vector3 in [q[0] * r[0], q[1] * r[1], q[1] * r[0], q[0] * r[0], q[0] * r[1], q[1] * r[1]]:
				st.add_vertex(v)
	var m := ShaderMaterial.new()
	m.shader = BAY
	m.set_shader_parameter("noise", OceanView.NOISE)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = -0.02
	return mi


# --- ROUGH: grey blocks ------------------------------------------------------------------------------------------

func _block_out() -> void:
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color("b9b4ae")
	for b: Array in [[Vector3(-9, 0, 95), 17.0, 13.0], [Vector3(14, 0, 110), 24.0, 9.0], [Vector3(-30, 0, 120), 26.0, 7.0]]:
		var s := SphereMesh.new()
		s.radius = b[1]
		s.height = float(b[2]) * 2.0
		var mi := MeshInstance3D.new()
		mi.mesh = s
		mi.material_override = clay
		mi.position = b[0]
		_set.add_child(mi)
