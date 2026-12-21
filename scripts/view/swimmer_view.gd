class_name SwimmerView
extends Character
## The bather (art/source/scripts/build_swimmer.py): front crawl, doggy paddle when tired, surfing, standing about on
## islands, flailing when stunned, and worried looks over the shoulder when a shark is about to strike.

const MODEL := preload("res://art/export/swimmer.glb")
const SIZE := 1.45  ## cartoon-big so they read from the high camera
const CHEST := 1.05  ## model height that sits at the swim position when lying in the water
## Lying face down, head toward -Z (the model stands facing +Z).
const PRONE := Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))

var _hold := Node3D.new()  ## turns the whole body: standing, lying, surfing
var _tube: MeshInstance3D
var _board: MeshInstance3D
var _foam: Node3D
var _kick: MultiMeshInstance3D
var _stroke := 0.0
var _look := 0.0  ## -1..1: looking back over a shoulder


func _init() -> void:
	load_model(MODEL)
	remove_child(model)
	add_child(_hold)
	_hold.add_child(model)
	model.position.y = -CHEST
	_tube = _take(self, "Tube")
	_board = _take(self, "Board")
	model.get_node("Cap").queue_free()
	_foam = make_foam([[-0.95, 0.12], [-0.6, 0.42], [-0.1, 0.5], [0.5, 0.36], [1.1, 0.3], [1.5, 0.42], [2.1, 0.2], [2.6, 0.0]], 0.13, 0.7)
	_foam.position.y = 0.03
	add_child(_foam)
	_kick = make_spray(9)
	add_child(_kick)
	scale = Vector3.ONE * SIZE


func _take(to: Node3D, part_name: String) -> MeshInstance3D:
	var m: MeshInstance3D = model.get_node(part_name)
	model.remove_child(m)
	m.owner = null
	to.add_child(m)
	return m


## One of the loose props on its own: "Cap" (the shark spits it out), "Board" and "Tube" (pickups).
static func loose(part_name: String) -> MeshInstance3D:
	var all := MODEL.instantiate()
	var m: MeshInstance3D = all.get_node(part_name)
	all.remove_child(m)
	m.owner = null
	all.free()
	m.material_override = PAINT
	return m


func sync(sim: RunSim, dt: float) -> void:
	var resting := sim.mode == RunSim.Mode.REST
	var caught := sim.mode == RunSim.Mode.CAUGHT
	var surfing := sim.surf_t > 0.0 and not resting
	var riding := sim.ride_t > 0.0 and not resting
	var tired := sim.is_tired() and not surfing and not riding
	var stunned := (sim.stun_t > 0.0 or sim.net_t > 0.0 or sim.spin_t > 0.0) and not resting
	var ease := 1.0 - exp(-dt * 22.0) if dt > 0.0 else 1.0
	_stroke += dt * (2.0 + sim.vel.length() * 1.05) * (1.7 if sim.dash_t > 0.0 else 1.0)
	_tube.visible = sim.has_tube
	_board.visible = surfing
	_foam.visible = not resting and not caught
	_kick.visible = _foam.visible and not surfing and not tired
	flip_foam(_foam, sim.t)
	_foam.scale.z = move_toward(_foam.scale.z, 0.5 if tired or stunned else 1.0, dt * 2.0)
	if _kick.visible:
		_kick.position = Vector3(0, 0.0, 1.25)
		var hard := sim.dash_t > 0.0 or riding
		set_spray(_kick, sim.t, 0.19 if hard else 0.13, 0.85 if hard else 0.5, 0.7 if hard else 0.42)
	var want := Basis.IDENTITY
	var at := Vector3.ZERO
	if resting:
		at = _stand(sim, ease)
		_tube.position = at + Vector3(0, -0.22, 0)
	elif surfing:
		# Leaning hard into it, side-on: from the high camera an upright surfer would be just a swim cap.
		want = Basis(Vector3.RIGHT, -0.72) * Basis(Vector3.UP, PI - 0.7)
		at = _surf(sim, ease) + want.y * (CHEST - 0.16)
		_tube.position = at + Vector3(0, -0.2, 0)
	else:
		_tube.position = Vector3(0, 0.02, 0.1)
		at = Vector3(0, 0.08 + sin(_stroke * 2.0) * 0.03, 0)
		if stunned:
			want = PRONE * Basis(Vector3.UP, sin(sim.t * 17.0) * 0.5)
			_flail(sim, ease)
		elif tired:
			at.y = -0.02 + sin(_stroke * 2.0) * 0.05
			want = Basis(Vector3.RIGHT, 0.62) * PRONE * Basis(Vector3.UP, sin(_stroke * 2.0) * 0.12)
			_paddle(ease)
		elif riding:
			want = Basis(Vector3.RIGHT, 0.15) * PRONE
			_superman(sim, ease)
		else:
			var roll := sin(_stroke) * 0.38
			want = PRONE * Basis(Vector3.UP, roll)
			_crawl(sim, dt, roll, ease)
	if dt <= 0.0:
		_hold.basis = want
		_hold.position = at
	else:
		var k := 1.0 - exp(-dt * 14.0)
		_hold.basis = Basis(_hold.basis.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), k))
		_hold.position = _hold.position.lerp(at, k)


func _crawl(sim: RunSim, dt: float, roll: float, ease: float) -> void:
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var a := fposmod(_stroke + (0.0 if s > 0.0 else PI), TAU)
		var over := maxf(0.0, sin(a))  # coming over the top, elbow high
		turn("arm" + side, Vector3(rad_to_deg(a), 0, 0) + Vector3(0, 0, s * (10.0 + over * 16.0)), ease)
		turn("fore" + side, Vector3(-55.0 * over - 8.0, 0, 0), ease)
		var kick := sin(_stroke * 3.0 + (0.0 if s > 0.0 else PI))
		turn("thigh" + side, Vector3(4.0 + kick * 15.0, 0, s * 4.0), ease)
		turn("shin" + side, Vector3(12.0 - kick * 14.0, 0, 0), ease)
		turn("foot" + side, Vector3(62.0, 0, 0), ease)
	turn("hips", Vector3(0, -rad_to_deg(roll) * 0.5, sin(_stroke) * 4.0), ease)
	turn("chest", Vector3(6, 0, 0), ease)
	# Look back at the shark when it's about to go, or right on your heels: goggles wide, over the nearer shoulder.
	var want := 0.0
	if not sim.shark.is_empty() and sim.shark.state != &"rise":
		var to := Vector2(sim.shark.pos) - sim.pos
		if float(sim.shark.warn) > 0.0 or (to.length() < 5.0 and fmod(sim.t, 2.4) < 0.8):
			want = 1.0 if to.x > 0.0 else -1.0
	_look = move_toward(_look, want, dt * 6.0)
	turn("head", Vector3(-34.0 + absf(_look) * 22.0, -rad_to_deg(roll) * 0.7 - _look * 118.0, 0), ease)


func _paddle(ease: float) -> void:
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var a := sin(_stroke * 2.2 + (0.0 if s > 0.0 else PI))
		turn("arm" + side, Vector3(-128.0 + a * 34.0, 0, s * 14.0), ease)
		turn("fore" + side, Vector3(-28.0 + a * 30.0, 0, 0), ease)
		turn("thigh" + side, Vector3(-18.0 + a * 24.0, 0, s * 8.0), ease)
		turn("shin" + side, Vector3(40.0 - a * 20.0, 0, 0), ease)
		turn("foot" + side, Vector3(50.0, 0, 0), ease)
	turn("hips", Vector3.ZERO, ease)
	turn("chest", Vector3(-8, 0, 0), ease)
	turn("head", Vector3(-38.0 + sin(_stroke * 1.1) * 8.0, 0, sin(_stroke * 1.1) * 14.0), ease)


func _superman(sim: RunSim, ease: float) -> void:
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		turn("arm" + side, Vector3(-172.0, 0, s * (10.0 + sin(sim.t * 14.0) * 4.0)), ease)
		turn("fore" + side, Vector3.ZERO, ease)
		turn("thigh" + side, Vector3(12, 0, s * 10.0), ease)
		turn("shin" + side, Vector3(20, 0, 0), ease)
		turn("foot" + side, Vector3(60, 0, 0), ease)
	turn("hips", Vector3.ZERO, ease)
	turn("chest", Vector3(-12, 0, 0), ease)
	turn("head", Vector3(-40, 0, 0), ease)


func _flail(sim: RunSim, ease: float) -> void:
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var a := sin(sim.t * 19.0 + s)
		turn("arm" + side, Vector3(a * 30.0, 0, s * (115.0 + a * 35.0)), ease)
		turn("fore" + side, Vector3(-20, 0, s * a * 40.0), ease)
		turn("thigh" + side, Vector3(-a * 25.0, 0, s * 32.0), ease)
		turn("shin" + side, Vector3(35.0 + a * 25.0, 0, 0), ease)
		turn("foot" + side, Vector3(20, 0, 0), ease)
	turn("hips", Vector3.ZERO, ease)
	turn("head", Vector3(-20, sin(sim.t * 9.0) * 50.0, sin(sim.t * 13.0) * 20.0), ease)


## Crouched, arms out, wobbling. Returns where the feet go.
func _surf(sim: RunSim, ease: float) -> Vector3:
	var wob := sin(sim.t * 7.0)
	var lean := clampf(sim.vel.x * 4.0, -24.0, 24.0)
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		turn("arm" + side, Vector3(0, 0, s * (84.0 + wob * 10.0 * s) + lean), ease)
		turn("fore" + side, Vector3(-14, 0, s * 12.0), ease)
		turn("thigh" + side, Vector3(-42, 0, s * 28.0), ease)
		turn("shin" + side, Vector3(70, 0, 0), ease)
		turn("foot" + side, Vector3(-24, 0, s * -22.0), ease)
	turn("hips", Vector3(14, 0, wob * 3.0), ease)
	turn("chest", Vector3(12, 0, lean * 0.3 + wob * 3.0), ease)
	turn("head", Vector3(-38, 30, 0), ease)
	_board.position = Vector3(0, 0.12 + sin(sim.t * 9.0) * 0.03, 0.1)
	_board.rotation = Vector3(0.09, 0, -deg_to_rad(lean) * 0.7)
	return Vector3(0, _board.position.y + 0.02, 0.62)


## Safe on the sand: bouncing on their toes, waving, then hands on hips. Returns where the chest goes.
func _stand(sim: RunSim, ease: float) -> Vector3:
	var hop := absf(sin(sim.t * 3.0))
	var waving := fmod(sim.t, 5.0) < 3.0
	turn("armL", Vector3(-10, 0, 150.0 + sin(sim.t * 9.0) * 14.0) if waving else Vector3(12, 0, 46), ease * 0.6)
	turn("foreL", Vector3(0, 0, sin(sim.t * 9.0 + 0.6) * 24.0) if waving else Vector3(-20, 0, -92), ease * 0.6)
	turn("armR", Vector3(12, 0, -46), ease * 0.6)
	turn("foreR", Vector3(-20, 0, 92), ease * 0.6)
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		turn("thigh" + side, Vector3(-8.0 * (1.0 - hop), 0, s * 5.0), ease)
		turn("shin" + side, Vector3(16.0 * (1.0 - hop), 0, 0), ease)
		turn("foot" + side, Vector3(-8.0 * (1.0 - hop), 0, 0), ease)
	turn("hips", Vector3(0, 0, sin(sim.t * 3.0) * 3.0), ease)
	turn("chest", Vector3(-3, sin(sim.t * 1.5) * 5.0, 0), ease)
	turn("head", Vector3(-24, sin(sim.t * 0.9) * 16.0, sin(sim.t * 3.0) * 4.0), ease)
	return Vector3(0, 0.42 + CHEST + hop * 0.07, 0)
