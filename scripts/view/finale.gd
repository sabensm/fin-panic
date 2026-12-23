class_name Finale
extends Node3D
## The ending, "Popcorn" (2026-12-23): the shark bops the swimmer out of the sea, the camera swoops down to the waterline,
## they paddle in thin air, it shoots up under them with its mouth open, CHOMP, two slurps, a gulp you can see go down, a
## belly flop, and it burps up their hat and wears it on the results screen. Goofy, never gory (bible PL-2).
## View only: the run ended at the bite. OceanView makes one of these at the bite and lets it place the shark, the
## swimmer and the camera; all times are seconds from the bite. A touch skips to SKIP_TO.

const RISE := 0.62  ## the shark leaves the deep
const TOP := 0.72  ## the swimmer is as high as they get
const DROP := 1.0  ## ... and gravity remembers them
const CHOMP := 1.2
const SLURPS: Array[float] = [1.36, 1.52]
const GULP := 1.66
const TIP := 1.95  ## it starts to topple
const FLOP := 2.25
const BURP := 2.62
const LAND := 3.12  ## the hat is on its head
const SKIP_TO := FLOP + 0.12

const HIGH := 6.0  ## m, how high the swimmer is thrown
const PEAK := 2.3  ## m, the shark's middle at the chomp (its nose is 2 m above that)
const DEEP := -6.5  ## m: out of sight under the painted sea floor
const LIPS := 1.75  ## m from the shark's middle to its lips
const SIDE_ON := 0.95  ## rad its belly is turned away from the camera: jaws and one eye both show
const DROPS := 30
const FAR := 8.8  ## m from the camera to the action, on a tall phone
const NEEDS := 3.2  ## m of view the shark in its hat needs on the results
const SKY_AT := 50.0  ## m behind the action
## Where the camera may stand (degrees round from behind the action). The sun is on this side, so near 0 looks best.
const STANDS: Array[float] = [24.0, -24.0, 50.0, -50.0, 80.0, -80.0, 115.0, -115.0, 150.0, -150.0]
const CUES := [[0.0, &"fin_toss"], [RISE + 0.1, &"fin_rise"], [CHOMP, &"fin_chomp"], [SLURPS[0], &"fin_slurp"], [SLURPS[1], &"fin_slurp"],
	[FLOP, &"fin_flop"], [BURP, &"fin_burp"], [LAND, &"fin_hat"]]
## Where a hat sits on each shark: height above and distance ahead of its middle, and how far it tips back (degrees).
const PERCH := {&"great_white": Vector3(0.60, 0.98, 8.0), &"hammerhead": Vector3(0.50, 1.15, 6.0), &"tiger": Vector3(0.66, 0.98, 8.0),
	&"bull": Vector3(0.80, 0.88, 8.0), &"megalodon": Vector3(0.88, 0.9, 8.0)}
## Where a moustache or glasses sit: height and distance ahead.
const SNOUT := {&"great_white": Vector2(0.02, 2.02), &"hammerhead": Vector2(0.02, 1.72), &"tiger": Vector2(0.04, 2.02),
	&"bull": Vector2(0.04, 1.94), &"megalodon": Vector2(0.04, 2.05)}

var t := 0.0
var want_band := Vector2(0.17, 0.59)  ## the open part of the screen, top and bottom (0..1), once the results are up
var _band := want_band
var _o := Vector3.ZERO  ## the action, on the water
var _az := 0.0  ## where the camera stands, rad
var _yaw := 0.0  ## the way the shark faces once it's up
var _shark: SharkView
var _shark_from: Transform3D
var _him: SwimmerView
var _him_from: Transform3D
var _cam_from: Transform3D
var _next := 0  ## in CUES
var _shake := 0.0
var _prize: Node3D  ## the hat (or moustache, or goggles) it burps up
var _prize_slot: StringName
var _prize_from := Vector3.ZERO
var _sky: MeshInstance3D
var _collar: MeshInstance3D  ## foam where it comes through the water
var _crowns: Array[Dictionary] = []  ## splashes: {node, t, size, seed}


## `lands`: every island as (x, y, radius) in sim metres.
func setup(at: Vector2, shark: SharkView, him: SwimmerView, cam: Transform3D, lands: Array[Vector3]) -> void:
	_shark = shark
	_him = him
	_shark_from = shark.transform
	_him_from = him.transform
	_cam_from = cam
	# Clear of the sand: the leap needs deep water.
	for l in lands:
		var c := Vector2(l.x, l.y)
		if at.distance_to(c) < l.z + 3.5:
			at = c + ((at - c).normalized() if at.distance_to(c) > 0.01 else Vector2.DOWN) * (l.z + 3.5)
	_o = Vector3(at.x, 0.0, -at.y)
	_az = stand(at, lands)
	_yaw = _az + PI + SIDE_ON * (1.0 if _az >= 0.0 else -1.0)
	_collar = make_collar()
	_collar.position = _o + Vector3(0, 0.05, 0)
	_collar.visible = false
	add_child(_collar)
	_sky = make_sky()
	add_child(_sky)
	_sky.rotation.y = _az
	_sky.position = _o - _toward() * SKY_AT + Vector3(0, 41, 0)


## The first place to stand, best first, with no island in the way.
static func stand(at: Vector2, lands: Array[Vector3]) -> float:
	var best := 0.0
	var best_room := -INF
	for deg in STANDS:
		var a := deg_to_rad(deg if at.x <= 0.0 else -deg)  # toward the middle of the course
		var end := at + Vector2(sin(a), -cos(a)) * (FAR + 1.0)
		var room := 99.0
		for l in lands:
			var c := Vector2(l.x, l.y)
			room = minf(room, Geometry2D.get_closest_point_to_segment(c, at, end).distance_to(c) - l.z)
		if room > 1.2:
			return a
		if room > best_room:
			best_room = room
			best = a
	return best


## True where the camera needs a clear view: props there aren't drawn.
func hides(p: Vector2) -> bool:
	var d := Vector3(p.x, 0, -p.y) - _o
	var out := d.dot(_toward())
	return out > -3.5 and out < FAR + 6.0 and absf(d.cross(_toward()).y) < 6.0


func skip() -> void:
	if t < SKIP_TO:
		t = SKIP_TO
		while _next < CUES.size() and float(CUES[_next][0]) < t:
			_next += 1


## Moves on by dt and returns what happens now (CUES names).
func step(dt: float) -> Array[StringName]:
	t += dt
	_shake = maxf(0.0, _shake - dt * 2.6)
	_band = _band.lerp(want_band, 1.0 - exp(-dt * 12.0))
	for c in _crowns.duplicate():
		c.t += dt
		if c.t >= 0.85:
			c.node.queue_free()
			_crowns.erase(c)
		else:
			_throw(c)
	var wide := smoothstep(RISE + 0.04, RISE + 0.2, t) * (1.0 - smoothstep(TIP + 0.1, FLOP, t))
	_collar.visible = wide > 0.01
	_collar.scale = Vector3(wide, 1.0, wide)
	var now: Array[StringName] = []
	while _next < CUES.size() and t >= float(CUES[_next][0]):
		now.append(CUES[_next][1])
		_next += 1
	return now


## A splash that opens outward in a ring, so it never hides what comes up through it.
func crown(size: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = drop_mesh()
	mm.instance_count = DROPS
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-9, -2, -9), Vector3(18, 12, 18))
	mi.position = _o
	add_child(mi)
	_crowns.append({"node": mi, "t": 0.0, "size": size, "seed": randf() * 50.0})
	_throw(_crowns[-1])


func _throw(c: Dictionary) -> void:
	var k := float(c.t) / 0.85
	var size := float(c.size)
	for i in DROPS:
		var r := float(c.seed) + i * 2.4
		var slow := 0.6 + 0.4 * absf(sin(r * 5.0))
		var out := size * (0.55 + 1.5 * slow * k)
		var up := size * (1.1 + 1.3 * absf(cos(r * 3.0))) * 4.0 * k * (1.0 - k) * 0.55
		var s := maxf(0.001, (0.10 + 0.045 * size) * (1.0 - k * k) * (0.5 + 0.7 * absf(sin(r * 1.7))))
		var tall := 1.0 + 0.5 * (1.0 - k)
		(c.node as MultiMeshInstance3D).multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s * tall, s)), Vector3(cos(r) * out, up, sin(r) * out)))


static var _drop: SphereMesh

## Rounder than the swim's drops: here the camera is close.
static func drop_mesh() -> SphereMesh:
	if _drop == null:
		_drop = Character.drop_mesh().duplicate()
		_drop.radial_segments = 16
		_drop.rings = 8
	return _drop


func jolt(k: float) -> void:
	_shake = maxf(_shake, k)


## Where its mouth is now, in the world.
func lips() -> Vector3:
	return _shark.transform * Vector3(0, 0.1, -LIPS)


func _toward() -> Vector3:
	return Vector3(sin(_az), 0, cos(_az))


# --- The shark ---------------------------------------------------------------------------------------------------

func pose_shark(clock: float, dt: float) -> void:
	var at := _o
	var pitch := 0.0
	var yaw := _yaw
	var jaw := 0.06
	var gaze := Vector2(0, 1)
	var scowl := 0.0
	var lick := 0.0
	var pace := 5.0
	var swell := 0.0
	var swell_at := 0.0
	if t < RISE:  # a flick of the snout, then down out of sight
		var k := clampf(t / RISE, 0.0, 1.0)
		var from := _shark_from.origin
		at = from.lerp(Vector3(_o.x, 0, _o.z), smoothstep(0.2, 1.0, k))
		at.y = lerpf(from.y, DEEP, smoothstep(0.16, 0.85, k))
		pitch = deg_to_rad(38.0) * sin(PI * clampf(t / 0.22, 0.0, 1.0)) - deg_to_rad(55.0) * smoothstep(0.2, 0.5, k)
		yaw = _shark_from.basis.get_euler().y
		scowl = 1.0
		pace = 16.0
	elif t < TIP:
		var up := clampf((t - RISE) / (CHOMP - RISE), 0.0, 1.0)
		var h := lerpf(DEEP, PEAK, 1.0 - pow(1.0 - up, 2.2))
		h -= 0.75 * smoothstep(CHOMP, TIP, t)
		for s in SLURPS:
			h += 0.22 * _bump(t, s, 0.16)
		at.y = h
		# A slow corkscrew on the way up.
		yaw += (1.0 - smoothstep(0.0, 1.0, up)) * 1.5 * (1.0 if _az >= 0.0 else -1.0)
		pitch = deg_to_rad(90.0 + 4.0 * sin(clock * 5.0))
		pace = 16.0 if t < CHOMP else 7.0
		if t < CHOMP:
			jaw = 1.2 * smoothstep(0.1, 0.6, up)
			scowl = -0.5
		elif t < GULP:
			jaw = 0.30
			for s in SLURPS:
				jaw += 0.22 * _bump(t, s, 0.12)
			scowl = -0.9
			gaze = Vector2(0, 0.9)
		else:
			jaw = 0.0
			scowl = -1.0
			gaze = Vector2(0, -0.6)  # "was that a flipper?"
	else:
		var k := clampf((t - TIP) / (FLOP - TIP), 0.0, 1.0)
		pitch = deg_to_rad(90.0) * (1.0 - k * k)
		var bob := exp(-maxf(0.0, t - FLOP) * 3.0) * sin(maxf(0.0, t - FLOP) * 11.0)
		at.y = lerpf(PEAK - 0.75, SharkView.FLOAT, k * k) - bob * 0.45
		pitch += deg_to_rad(6.0) * smoothstep(FLOP, FLOP + 0.4, t) - bob * 0.12
		pace = 3.0
		scowl = -0.35
		gaze = Vector2(0, 0.6)
		if t > BURP - 0.28:
			var b := t - BURP
			jaw = 0.95 * smoothstep(-0.02, 0.05, b) * (1.0 - smoothstep(0.26, 0.42, b))
			swell = 0.26 * (1.0 - smoothstep(-0.04, 0.10, b))  # here it comes again
			swell_at = lerpf(0.45, -0.3, smoothstep(-0.28, 0.0, b))
			pitch += deg_to_rad(18.0) * _bump(t, BURP + 0.08, 0.40)
			at.y += 0.35 * _bump(t, BURP + 0.08, 0.40)
			scowl = -1.0 if b < 0.5 else -0.35
		if t > LAND + 0.25:
			lick = 1.0
			jaw = 0.12
			gaze = Vector2(sin(clock * 0.9) * 0.5, 0.6)
	# What's going down.
	if t >= GULP and t < BURP - 0.28:
		var g := clampf((t - GULP) / 0.5, 0.0, 1.0)
		swell = 0.34 * smoothstep(0.0, 0.12, g) * lerpf(1.0, 0.45, g)
		swell_at = lerpf(-0.2, 0.5, smoothstep(0.0, 1.0, g))
	elif t >= BURP + 0.10:
		swell = 0.13 * smoothstep(0.10, 0.4, t - BURP)
		swell_at = 0.45
	_shark.act(at, yaw, pitch, {"jaw": jaw, "gaze": gaze, "scowl": scowl, "lick": lick, "pace": pace, "swell": swell, "swell_at": swell_at,
		"afloat": t > FLOP}, clock, dt)
	_pose_prize(dt)


## 0 .. 1 .. 0 round a moment.
static func _bump(at: float, mid: float, wide: float) -> float:
	var x := clampf(absf(at - mid) / wide, 0.0, 1.0)
	return (1.0 - x * x) * (1.0 - x * x)


# --- The swimmer ---------------------------------------------------------------------------------------------------

func pose_him(clock: float, dt: float) -> void:
	_him.visible = t < SLURPS[1] + 0.05  # all the way in
	if not _him.visible:
		return
	var face := Basis(Vector3.UP, _az)  # looking at the camera
	var at := _o
	var want: Basis
	var mode := &"tumble"
	var small := 1.0
	if t < DROP:
		var u := clampf(t / TOP, 0.0, 1.0)
		at = _him_from.origin.lerp(_o, smoothstep(0.0, 1.0, u))
		at.y = 0.15 + HIGH * (1.0 - pow(1.0 - u, 2.3))
		at.y += 0.12 * sin((t - TOP) * 22.0) * smoothstep(TOP, TOP + 0.05, t)
		# One somersault up, then upright and paddling for all they're worth.
		var turn := smoothstep(0.0, 0.92, u)
		var start := Quaternion(_him_from.basis.orthonormalized() * SwimmerView.PRONE)
		want = Basis(start.slerp(Quaternion(face), turn)) * Basis(Vector3.RIGHT, -TAU * turn)
		if u > 0.85:
			mode = &"paddle"
	else:
		var k := clampf((t - DROP) / (CHOMP - DROP), 0.0, 1.0)
		var lip := lips().y
		want = face * Basis(Vector3.BACK, PI * smoothstep(0.0, 0.8, k) * (1.0 if _az >= 0.0 else -1.0))  # head over heels
		at.y = lerpf(0.15 + HIGH, lip - 0.55, k * k)
		mode = &"dive"
		if t >= CHOMP:
			mode = &"legs"
			at = Vector3(lips().x, 0, lips().z)
			at.y = lip - 0.55 - 0.55 * smoothstep(SLURPS[0] - 0.05, SLURPS[0] + 0.05, t) - 0.9 * smoothstep(SLURPS[1] - 0.05, SLURPS[1] + 0.08, t)
			want = want * Basis(Vector3.UP, sin(clock * 21.0) * 0.12) * Basis(Vector3.BACK, sin(clock * 26.0) * 0.10)
		small = lerpf(1.0, 0.72, smoothstep(0.55, 1.0, k))
	_him.act(at, want, small, mode, clock, dt)


# --- What it burps up ----------------------------------------------------------------------------------------------

func _pose_prize(dt: float) -> void:
	if t < BURP:
		return
	if _prize == null:
		var got := _him.keepsake()
		_prize_slot = got[0]
		_prize = got[1]
		add_child(_prize)
		_prize_from = lips()
	var seat := _seat()
	var k := clampf((t - BURP) / (LAND - BURP), 0.0, 1.0)
	if k >= 1.0:
		var squash := 1.0 - 0.35 * _bump(t, LAND + 0.05, 0.14)
		_prize.transform = seat * Transform3D(Basis.from_scale(Vector3(2.0 - squash, squash, 2.0 - squash)))
	else:
		var at := _prize_from.lerp(seat.origin, k) + Vector3(0, 6.0 * k * (1.0 - k), 0)
		_prize.transform = Transform3D(seat.basis * Basis(Vector3.RIGHT, -TAU * 2.0 * (1.0 - k)), at)
	_prize.scale *= SwimmerView.SIZE * (0.82 if _prize_slot == &"hat" else 1.0) * smoothstep(0.0, 0.25, k + 0.05)


## Where it wears it. The keepsakes face +Z as built, a shark -Z.
func _seat() -> Transform3D:
	var p := Vector3.ZERO
	var tip := 0.0
	if _prize_slot == &"hat":
		var s: Vector3 = PERCH[_shark.type]
		p = Vector3(0, s.x, -s.y)
		tip = deg_to_rad(s.z)
	else:
		var s: Vector2 = SNOUT[_shark.type]
		p = Vector3(0, s.x, -s.y)
	return _shark.on_head(Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, tip), p))


# --- The camera ----------------------------------------------------------------------------------------------------

func pose_camera(cam: Camera3D) -> void:
	var see := cam.get_viewport().get_visible_rect().size
	var wide := maxf(1.0, 2.0 / maxf(0.4, see.y / see.x))  # an iPad is less tall: stand further off
	# Down to the waterline and still drifting round them, then back and up for the flop and the results.
	var a := _az + deg_to_rad(16.0) * signf(_az + 0.001) * (1.0 - smoothstep(0.0, TIP, t))
	var side := Vector3(sin(a), 0, cos(a))
	var after := smoothstep(TIP - 0.1, FLOP + 0.35, t)
	var push := 1.0 * smoothstep(CHOMP - 0.04, CHOMP + 0.10, t) * (1.0 - after)  # punches in on the chomp
	var at := _o + side * ((FAR - push) * wide) + Vector3(0, 1.25, 0)
	var look := _o + Vector3(0, 2.75 + 0.35 * smoothstep(CHOMP - 0.04, CHOMP + 0.1, t), 0)
	# On the results the shark sits between the headline and the sheet, however tall that is: far enough off to fit.
	var tall := 2.0 * tan(deg_to_rad(cam.fov * 0.5)) * see.y / see.x  # metres of view per metre away
	var off := maxf(8.2, NEEDS / (maxf(0.12, _band.y - _band.x) * tall))
	var aim := _o + Vector3(0, 0.35, 0)
	at = at.lerp(aim + (side + Vector3(0, 0.42, 0)).normalized() * off, after)
	look = look.lerp(aim, after)
	var low := Transform3D(Basis.looking_at(look - at), at)
	var k := smoothstep(0.02, 0.55, t)
	var sh := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * _shake * 0.35
	cam.v_offset = -(0.5 - (_band.x + _band.y) * 0.5) * off * tall * after
	cam.transform = _cam_from.interpolate_with(low, k).translated_local(sh)


# --- The sky, and the foam it comes through -------------------------------------------------------------------------------------------------------

const COLLAR := preload("res://assets/shaders/collar.gdshader")
const SKY := preload("res://assets/shaders/sky.gdshader")

## A painted sky, only ever seen here: every other camera looks down.
static func make_sky() -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(130, 90)
	var m := ShaderMaterial.new()
	m.shader = SKY
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func make_collar() -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * 4.2
	var m := ShaderMaterial.new()
	m.shader = COLLAR
	m.set_shader_parameter("r_in", 0.36)
	m.render_priority = 2
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
