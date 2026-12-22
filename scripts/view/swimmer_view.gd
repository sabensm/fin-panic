class_name SwimmerView
extends Character
## The bather (art/source/scripts/build_swimmer.py): front crawl, doggy paddle when tired, surfing, standing about on
## islands, flailing when stunned, and worried looks over the shoulder when a shark is about to strike.

const MODEL := preload("res://art/export/swimmer.glb")
const SIZE := 1.45  ## cartoon-big so they read from the high camera
const CHEST := 0.92  ## model height that sits at the swim position when lying in the water
const HAT_Y := 1.68  ## model height of a hat's brim
## Lying face down, head toward -Z (the model stands facing +Z).
const PRONE := Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))

var show_tube := false  ## trying one on in the wardrobe
var _hold := Node3D.new()  ## turns the whole body: standing, lying, surfing
var _tube: MeshInstance3D
var _board: MeshInstance3D
var _foam: Node3D
var _kick: MultiMeshInstance3D
var _stroke := 0.0
var _worn := {}  ## slot -> MeshInstance3D
var _outfit := {}
var _eyes := Vector2.ZERO  ## where the pupils point, -1..1 each way
var _yell := 0.0  ## 0 smile .. 1 screaming
var _blink := 0.0
var _look := 0.0  ## -1..1: looking back over a shoulder
var _bank := 0.0  ## leaning into a turn


func _init() -> void:
	load_model(MODEL)
	remove_child(model)
	add_child(_hold)
	_hold.add_child(model)
	model.position.y = -CHEST
	_tube = _take(self, "Tube")
	_board = _take(self, "Board")
	_foam = make_foam([[-0.95, 0.12], [-0.6, 0.42], [-0.1, 0.5], [0.5, 0.36], [1.1, 0.3], [1.5, 0.42], [2.1, 0.2], [2.6, 0.0]], 0.13, 0.7)
	_foam.position.y = 0.03
	add_child(_foam)
	_kick = make_spray(9)
	add_child(_kick)
	scale = Vector3.ONE * SIZE
	wear(Cosmetics.STARTER)


func _take(to: Node3D, part_name: String) -> MeshInstance3D:
	var m: MeshInstance3D = model.get_node(part_name)
	model.remove_child(m)
	m.owner = null
	to.add_child(m)
	return m


## Put on an outfit: {slot: item id} (Cosmetics.outfit()). Anything already worn stays as it is.
func wear(outfit: Dictionary) -> void:
	for slot: StringName in Cosmetics.SLOTS:
		var id: StringName = outfit.get(slot, &"")
		if _outfit.get(slot, &"-") == id:
			continue
		match slot:
			&"skin":
				(model.find_children("Skin", "MeshInstance3D", true, false)[0] as MeshInstance3D).material_override = Cosmetics.material(id)
			&"tube":
				_tube.material_override = Cosmetics.material(id)
			&"board":
				_board.material_override = Cosmetics.material(id)
			_:
				if _worn.has(slot):
					_worn[slot].queue_free()
					_worn.erase(slot)
				if id != &"":
					var mi := Cosmetics.make(id)
					skel.add_child(mi)
					mi.skeleton = NodePath("..")
					_worn[slot] = mi
		_outfit[slot] = id


## The hat being worn, on its own (the shark spits it out), sitting on its own origin.
func loose_hat() -> Node3D:
	var n := Node3D.new()
	var mi := Cosmetics.make(_outfit.get(&"hat", &"hat_red"))
	mi.skin = null
	mi.position.y = -HAT_Y
	n.add_child(mi)
	n.scale = Vector3.ONE * SIZE
	return n


## The surfboard or inner tube on its own (pickups), in the player's colours.
static func loose(part_name: String, id: StringName) -> MeshInstance3D:
	var all := MODEL.instantiate()
	var m: MeshInstance3D = all.get_node(part_name)
	all.remove_child(m)
	m.owner = null
	all.free()
	m.material_override = Cosmetics.material(id)
	return m


func sync(sim: RunSim, dt: float) -> void:
	var resting := sim.mode == RunSim.Mode.REST
	var caught := sim.mode == RunSim.Mode.CAUGHT
	var surfing := sim.surf_t > 0.0 and not resting
	var riding := sim.ride_t > 0.0 and not resting
	var tired := sim.is_tired() and not surfing and not riding
	var stunned := (sim.stun_t > 0.0 or sim.net_t > 0.0 or sim.spin_t > 0.0) and not resting
	var drifting := not (sim.swimming or resting or caught)
	var ease := 1.0 - exp(-dt * 22.0) if dt > 0.0 else 1.0
	_stroke += dt * (2.0 + sim.vel.length() * 1.05) * (1.0 + 0.5 * sim.effort)
	_tube.visible = sim.has_tube or show_tube
	_board.visible = surfing
	_foam.visible = not resting and not caught
	_kick.visible = _foam.visible and not surfing and not tired and not drifting
	flip_foam(_foam, sim.t)
	_foam.scale.z = move_toward(_foam.scale.z, 0.5 if tired or stunned else (clampf(sim.speed / Tune.SWIM_SPEED, 0.05, 1.0) if drifting else 1.0), dt * 2.0)
	if _kick.visible:
		_kick.position = Vector3(0, 0.0, 1.25)
		var hard := sim.sprinting or riding
		set_spray(_kick, sim.t, 0.19 if hard else 0.13, 0.85 if hard else 0.5, 0.7 if hard else 0.42)
	_bank = lerpf(_bank, clampf(-sim.turning * 0.14, -0.8, 0.8), 1.0 - exp(-dt * 10.0)) if dt > 0.0 else 0.0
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
		elif drifting and sim.speed > 2.2:
			want = PRONE * Basis(Vector3.UP, _bank)  # arms out, gliding on what's left of the stroke
			_superman(sim, ease)
		elif drifting:
			at.y = -0.02 + sin(sim.t * 3.0) * 0.05  # treading water, head up
			want = Basis(Vector3.RIGHT, 0.8) * PRONE * Basis(Vector3.UP, sin(sim.t * 3.0) * 0.1)
			_paddle(ease)
		else:
			var roll := sin(_stroke) * 0.38
			want = PRONE * Basis(Vector3.UP, roll + _bank)
			_crawl(sim, dt, roll, ease)
	_face(sim, dt, resting, tired, stunned, surfing or riding)
	if dt <= 0.0:
		_hold.basis = want
		_hold.position = at
	else:
		var k := 1.0 - exp(-dt * 14.0)
		_hold.basis = Basis(_hold.basis.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), k))
		_hold.position = _hold.position.lerp(at, k)


## Blinks, wandering eyes, and a mouth that goes from a smile to a yell.
func _face(sim: RunSim, dt: float, resting: bool, tired: bool, stunned: bool, thrilled: bool) -> void:
	var k := 1.0 if dt <= 0.0 else 1.0 - exp(-dt * 12.0)
	var hunted := not resting and not sim.shark.is_empty() and float(sim.shark.get("warn", 0.0)) > 0.0
	var eyes := Vector2(sin(sim.t * 0.8) * 0.6, sin(sim.t * 0.53) * 0.3)
	var yell := 0.12
	var brow := 0.0
	var lid := 0.0
	if stunned:
		eyes = Vector2(cos(sim.t * 14.0), sin(sim.t * 14.0))  # seeing stars
		yell = 0.75
		brow = 1.0
	elif hunted:
		eyes = Vector2(0.0, -0.2)
		yell = 0.8 + 0.2 * sin(sim.t * 22.0)
		brow = 1.0
	elif tired:
		yell = 0.4 + 0.25 * sin(sim.t * 7.0)  # panting
		lid = 0.45
		brow = 0.6
	elif thrilled:
		yell = 0.65
		brow = 0.7
	elif resting:
		yell = 0.32 + 0.12 * sin(sim.t * 2.0)
	_blink = 1.0 if fmod(sim.t, 3.4) < 0.11 or absf(fmod(sim.t, 3.4) - 0.24) < 0.05 else 0.0
	_eyes = _eyes.lerp(eyes, k)
	_yell = lerpf(_yell, yell, k)
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		shift("pupil" + side, Vector3(_eyes.x * 0.045 - s * 0.012, _eyes.y * 0.05, 0))
		var shut := 1.0 if _blink > 0.0 and not stunned else lid
		stretch("lid" + side, Vector3(1, shut, 1) if shut > 0.05 else Vector3.ONE * 0.02)  # open = tucked away inside the head
		shift("brow" + side, Vector3(0, brow * 0.035 + (0.01 * sin(sim.t * 5.0) if resting else 0.0), 0))
		turn("brow" + side, Vector3(0, 0, -s * brow * 18.0))
	stretch("mouth", Vector3(0.75 + _yell * 0.35, 0.22 + _yell * 0.9, 1))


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
