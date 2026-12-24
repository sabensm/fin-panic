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
const GONE := 17.0  ## m swum: the beach has left the picture
const HORIZON := 0.52  ## how far down the screen the horizon sits
const EYE := Vector3(0.0, 1.7, -4.3)  ## the title camera, on a tall phone
const EYE_WIDE := Vector3(0.0, 1.8, -7.2)  ## ... on an iPad, where the logo and the goals leave less of the picture
const SHOP_EYE := Vector3(0.0, 2.3, -4.0)
const SHOP_SPOT := Vector3(0.0, 0.07, 2.6)  ## where they stand to try things on

const PAWS := {"dog": 0.75, "pig": 0.80, "octo": 0.45}  ## a joke's cast -> how wide a shadow it throws
const ON_SAND: Array[StringName] = [&"waddle", &"cat", &"domino"]  ## life that is there when a swim starts, too

## The swim's light: the same numbers as [shader_globals] in project.godot (tools/tests/postcard_test.gd checks).
const SWIM := {&"sun_dir": Vector3(-0.396, 0.788, 0.472), &"sun_col": Vector3(0.64, 0.55, 0.35), &"sky_col": Vector3(0.38, 0.47, 0.68),
	&"sea_col": Vector3(0.24, 0.40, 0.62), &"rim_dir": Vector3(0.35, 0.30, -0.89), &"air_col": Vector3(0.60, 0.88, 0.98), &"sea_mood": Vector3.ONE}

const SKY := preload("res://assets/shaders/vista_sky.gdshader")
const BAY := preload("res://assets/shaders/bay.gdshader")
const VISTA := preload("res://assets/materials/vista.tres")

var id: StringName
var data: Dictionary
var turn := 0.0  ## 0 the postcard .. 1 the swim's camera
var t := -1.0  ## s since the first touch, below 0 before it
var _clock := 0.0
var actors := {}  ## the vista's parts by name (gags.gd plays with some of them)
var _sky: MeshInstance3D
var _bay: MeshInstance3D
var _set := Node3D.new()  ## everything that's only here for the picture
var _life: Array[Array] = []  ## [node, its line in Beaches: life]


func setup(beach: StringName) -> void:
	id = beach
	data = Beaches.line(beach)
	add_child(_set)
	_sky = _make_sky()
	add_child(_sky)
	_bay = _make_bay()
	add_child(_bay)
	_build_vista()


## Back to the title.
func rest() -> void:
	t = -1.0
	turn = 0.0
	_show(true, true)
	_light(1.0)


## Straight into a swim: only whoever lives on the sand is there, until it's behind us.
func leave() -> void:
	t = UP
	turn = 1.0
	_show(false, false)
	_light(0.0)


func _show(all: bool, gag: bool) -> void:
	visible = true
	_sky.visible = all
	_bay.visible = all
	for part: String in actors:
		(actors[part] as Node3D).visible = all or (gag and Gags.CAST[data.gag].has(part))
	for pair: Array in _life:
		(pair[0] as Node3D).visible = all or ON_SAND.has(pair[1].kind)


func start() -> void:
	t = 0.0


## behind: how far the swim's camera has gone (m).
func step(dt: float, him: SwimmerView, time: float, behind: float) -> void:
	_clock += dt
	_live(_clock)
	if t < 6.0 and (turn < 1.0 or t > UP):
		Gags.play(data.gag, actors, him, time, t)
	if t < 0.0:
		return
	t += dt
	if turn >= 1.0:
		if behind > GONE:  # nothing of the title is drawn or worked out for the rest of the run
			visible = false
		return
	turn = clampf((t - FROM) / (UP - FROM), 0.0, 1.0)
	_light(1.0 - smoothstep(FROM + 0.1, ROUND, t))
	if turn >= 1.0:
		_light(0.0)
		_show(false, true)


## Where feet need a shadow on the sand: (x, height, z, half width).
func feet() -> Array[Vector4]:
	var out: Array[Vector4] = []
	if t < 0.87 and actors.has("thief") and actors.thief.visible:
		var p: Vector3 = actors.thief.position
		out.append(Vector4(p.x, 0.60, p.z, 0.42))
	for who: String in PAWS:  # whoever is on the sand right now
		if actors.has(who) and actors[who].visible and actors[who].position.y < 1.2 and actors[who].position.z > 1.6:
			var p: Vector3 = actors[who].position
			out.append(Vector4(p.x, 0.60, p.z, PAWS[who]))
	for pair: Array in _life:
		if ON_SAND.has(pair[1].kind) and pair[0].visible:
			var p: Vector3 = pair[1].at
			if pair[1].kind == &"cat":
				p = Vector3(pair[0].position.x, p.y if pair[0].position.is_equal_approx(p) else 0.48, pair[0].position.z)
			out.append(Vector4(p.x, p.y, p.z, 0.36 * float(pair[1].get("size", 0.85))))
	return out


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
	RenderingServer.global_shader_parameter_set(&"lamps", float(data.get("lamps", 0.0)))


# --- Camera ------------------------------------------------------------------------------------------------------

## The title's camera, for this shape of screen.
func _eye(cam: Camera3D, at: Vector3, horizon: float) -> Transform3D:
	var see := cam.get_viewport().get_visible_rect().size
	var tall := tan(deg_to_rad(cam.fov * 0.5)) * see.y / see.x  # half the picture's height, a metre away
	var pitch := atan((1.0 - 2.0 * horizon) * tall)
	return Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -pitch), at)


## swim: where the swim's camera is now. him: the middle of the swimmer.
func pose_camera(cam: Camera3D, swim: Transform3D, him: Vector3) -> void:
	var see := cam.get_viewport().get_visible_rect().size
	var home := _eye(cam, EYE.lerp(EYE_WIDE, clampf(inverse_lerp(2.1, 1.34, see.y / see.x), 0.0, 1.0)), HORIZON)
	if t < 0.0:
		var clock := _clock
		home.origin += Vector3(sin(clock * 0.31) * 0.05, sin(clock * 0.9) * 0.03, 0)  # we're standing in the water
		cam.transform = home
		return
	var k := smoothstep(FROM, ROUND, t)
	var lift := smoothstep(FROM + 0.33, UP, t)  # late, so that the dive is seen from beside them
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
	var look := see_a.lerp(him, smoothstep(0.0, 0.35, k)).lerp(see_b, smoothstep(0.55, 1.0, lift))
	cam.transform = Transform3D(Basis.looking_at(look - at), at)
	if lift >= 1.0:
		cam.transform = swim


## Trying things on: the same picture from a step closer. Choosing a beach: all of it.
func shop_camera(cam: Camera3D, beach := false) -> Transform3D:
	return _eye(cam, EYE if beach else SHOP_EYE, 0.30)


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
	m.set_shader_parameter("mid", c[3])
	var at := PackedVector3Array(data.clouds)
	m.set_shader_parameter("cloud_count", at.size())
	at.resize(8)
	m.set_shader_parameter("clouds", at)
	var mi := MeshInstance3D.new()
	mi.mesh = dome
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The sea from the edge of the swim's water to the horizon, and all of it behind the beach.
func _make_bay() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		var a := TAU * i / 48.0
		var b := TAU * (i + 1) / 48.0
		var q := [Vector3(sin(a), 0, cos(a)), Vector3(sin(b), 0, cos(b))]
		for r: Array in [[34.0, 80.0], [80.0, 199.0]]:
			for v: Vector3 in [q[0] * r[0], q[1] * r[1], q[1] * r[0], q[0] * r[0], q[0] * r[1], q[1] * r[1]]:
				st.add_vertex(v)
	for i in 8:  # x -56..56, z 14..52: from under the sand's far edge to the ring
		var x := -56.0 + 14.0 * i
		for v: Vector3 in [Vector3(x, -0.01, 14), Vector3(x + 14, -0.01, 52), Vector3(x + 14, -0.01, 14), Vector3(x, -0.01, 14), Vector3(x, -0.01, 52), Vector3(x + 14, -0.01, 52)]:
			st.add_vertex(v)
	var m := ShaderMaterial.new()
	m.shader = BAY
	m.set_shader_parameter("noise", OceanView.NOISE)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = -0.03
	return mi


# --- The beach itself --------------------------------------------------------------------------------------------

## The sand to start from (OceanView puts it in the world, because a swim starts beside it).
static func near(beach: StringName) -> MeshInstance3D:
	var scene: Node = (load("%s%s_near.glb" % [Beaches.line(beach).get("dir", Beaches.DIR), beach]) as PackedScene).instantiate()
	var mi := _dress(scene.find_children("*", "MeshInstance3D", true, false)[0], OceanView.ISLAND)
	mi.owner = null
	mi.get_parent().remove_child(mi)
	scene.free()
	return mi


static func _dress(mi: MeshInstance3D, m: Material) -> MeshInstance3D:
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # shadows are painted in
	return mi


func _build_vista() -> void:
	var scene: Node = (load("%s%s_vista.glb" % [data.get("dir", Beaches.DIR), data.get("vista", id)]) as PackedScene).instantiate()
	var parts := {}
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		parts[String(mi.name)] = _dress(mi, VISTA)
	_set.add_child(scene)
	var idle: Array[String] = []
	for l: Dictionary in data.life:
		var part: MeshInstance3D = parts[l.part]
		var n := part
		if part.has_meta("used"):
			n = part.duplicate()
			part.get_parent().add_child(n)
		part.set_meta("used", true)
		if l.has("run"):  # two shapes, one node
			n.set_meta("sit", part.get_meta("sit", part.mesh))
			n.set_meta("run", (parts[l.run] as MeshInstance3D).mesh)
			(parts[l.run] as MeshInstance3D).visible = false
			idle.append(l.run)
		_life.append([n, l])
	for part: String in idle:
		parts.erase(part)
	actors = parts
	_live(0.0)


## What moves back there. Places are as the title camera sees them: degrees to the right, metres away.
func _live(time: float) -> void:
	for pair: Array in _life:
		var n: Node3D = pair[0]
		var l: Dictionary = pair[1]
		var size := float(l.get("size", 1.0))
		match l.kind:
			&"sail":  # along the bay and back, leaning on the wind
				var go := fposmod(time * float(l.speed) + float(l.at), 1.0) * 2.0
				var there := go < 1.0
				var k := smoothstep(0.0, 1.0, go if there else 2.0 - go)
				n.position = _spot(lerpf(l.from, l.to, k), l.far) + Vector3(0, sin(time * 1.1 + float(l.at) * 9.0) * 0.06 * size, 0)
				var way := float(l.to) > float(l.from) if there else float(l.to) < float(l.from)
				n.transform.basis = Basis(Vector3.UP, PI if way else 0.0) * Basis(Vector3.BACK, sin(time * 0.9) * 0.05) * Basis(Vector3.RIGHT, 0.10) * Basis.from_scale(Vector3.ONE * size)
			&"glide":  # round and round on the wind
				var a := time * float(l.speed) + float(l.at)
				n.position = _spot(float(l.deg) + sin(a) * float(l.wide), float(l.far) + cos(a) * 6.0, float(l.up) + sin(a * 2.3) * 0.5)
				n.transform.basis = Basis(Vector3.UP, a + PI * 0.5) * Basis(Vector3.BACK, 0.35 + 0.12 * sin(time * 1.7 + a)) * Basis.from_scale(Vector3(size, size * (1.0 + 0.8 * sin(time * 5.0 + float(l.at) * 3.0) * float(fmod(time + float(l.at) * 2.0, 5.0) < 1.3)), size))
			&"flow":  # cloud pouring slowly over an edge
				n.position = Vector3(sin(time * 0.10) * 2.2, sin(time * 0.17) * 0.35, 0)
			&"mill":  # its sails
				n.position = l.at
				n.transform.basis = Basis(Vector3.BACK, time * float(l.speed))
			&"cat":
				Gags.cat(n, l, time, t)
			&"domino":
				Gags.flamingo(n, l, time, t)
			&"waddle":  # shifting from foot to foot; now and then a good look round; a jump when something happens
				var me := float(n.get_instance_id() % 97)
				var shuffle := sin(time * 5.0 + me) * smoothstep(0.2, 0.6, sin(time * 0.6 + me))
				var look := smoothstep(0.3, 0.7, sin(time * 0.45 + me * 2.0)) * 0.7 - 0.3
				var jump := absf(sin(clampf((t - fmod(me * 0.013, 0.2)) / 0.45, 0.0, 1.0) * PI)) * 0.45 if t >= 0.0 else 0.0
				n.position = (l.at as Vector3) + Vector3(0, absf(shuffle) * 0.04 + jump, 0)
				n.transform.basis = Basis(Vector3.UP, float(l.yaw) + look * float(t < 0.0)) * Basis(Vector3.BACK, shuffle * 0.13) * Basis.from_scale(Vector3.ONE * size)


func _spot(deg: float, far: float, up := 0.0) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(-sin(a) * far, up, EYE.z + cos(a) * far)
