class_name SwimmerView
extends Character
## The bather, either of them (art/source/scripts/build_swimmer.py, build_her.py, build_bodies.py): front crawl, doggy paddle when tired, surfing, standing about on
## islands, flailing when stunned, and worried looks over the shoulder when a shark is about to strike.

const MODEL := preload("res://art/export/swimmer.glb")
const SIZE := 1.45  ## cartoon-big so they read from the high camera
const CHEST := 0.92  ## model height that sits at the swim position when lying in the water
const HAT_Y := 1.68  ## model height of a hat's brim
## Lying face down, head toward -Z (the model stands facing +Z).
const PRONE := Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))

## The opening: asleep on the beach's lounger, then up, over the back of it, down the sand and in. Metres in the world.
const HOP_TO := 3.2  ## z where they land in front of it
const TOE := Vector3(0.13, 0.08, 0.24)  ## model metres
const HOOD_TOP := 1.97  ## the top of a costume's hood, beside its fin
const CROWN := Vector3(0, 1.75, -0.04)  ## model metres, bareheaded or in the cap
const SAND := 0.62  ## height of the sand they run down
const DIVE_AT := Vector3(0, 0, 0.3)  ## where the swim starts (RunSim pushes off from here)
const WAKE := 0.42  ## s: when each part of it is over
const HOP := 0.90
const RUN := 1.32
const DIVE := 1.78  ## s, the whole thing
const HIP := 0.56 - CHEST  ## the hips, from the middle of the body (model metres)
const HIP_UP := -0.56 * SIZE  ## the hips to the soles, standing (m)

var seat := Vector3(0, 1.6, 4.45)  ## their hips on whatever this beach has to lie on (Beaches: seat)
var seat_yaw := PI
var seat_lean := 0.62  ## rad back from upright
var show_tube := false  ## trying one on in the wardrobe
var _hold := Node3D.new()  ## turns the whole body: standing, lying, surfing
var _tube: MeshInstance3D
var _board: MeshInstance3D
var _foam: Node3D
var _kick: MultiMeshInstance3D
var stroked := false  ## an arm went in this frame (ocean_view.gd plays it)
var _stroke := 0.0
var _worn := {}  ## slot -> MeshInstance3D
var _outfit := {}
var _tags := {}  ## slot -> what its mesh was made from
var _body := ""  ## whose body, and which type
var _bare := {}  ## the parts this model came with (his Mighty body)
var _brows: MeshInstance3D  ## hers take her hair's colour; his are part of his face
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
	for part: String in ["Skin", "Face"]:
		var m := _part(part)
		_bare[part] = {"mesh": m.mesh, "skin": m.skin}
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


func _part(part_name: String) -> MeshInstance3D:
	return model.find_children(part_name, "MeshInstance3D", true, false)[0]


## Whose body it is, and which type: skin and face, height, and the size of the head.
func _become(outfit: Dictionary) -> void:
	var who: StringName = outfit.get(&"who", &"who_him")
	var shape: StringName = outfit.get(&"body", &"body_mighty")
	if _body == who + shape:
		return
	_body = who + shape
	var parts: Dictionary = _bare if who == &"who_him" and shape == &"body_mighty" else Cosmetics.body(outfit)
	for part: String in ["Skin", "Face"]:
		var m := _part(part)
		m.mesh = parts[part].mesh
		m.skin = parts[part].skin
	if _brows:
		_brows.queue_free()
		_brows = null
	if parts.has("Brows"):
		_brows = MeshInstance3D.new()
		_brows.name = "Brows"
		_brows.mesh = parts.Brows.mesh
		_brows.skin = parts.Brows.skin
		skel.add_child(_brows)
		_brows.skeleton = NodePath("..")
	model.scale = Vector3.ONE * float(Cosmetics.BUILDS[shape][0])
	stretch(&"head", Vector3.ONE * float(Cosmetics.BUILDS[shape][1]))


## Put on an outfit: {slot: item id} (Cosmetics.outfit()). Anything already worn stays as it is.
func wear(outfit: Dictionary) -> void:
	_become(outfit)
	if _brows:
		_brows.material_override = Cosmetics.material(outfit.get(&"hair", &"hair_pony"))
	for slot: StringName in Cosmetics.SLOTS:
		var id: StringName = outfit.get(slot, &"")
		# The same item can need another mesh: a suit on another body, hair under a hat, a hat on top of hair.
		var tag := "%s %s %.3f" % [id, Cosmetics.mesh_for(id, outfit), Cosmetics.lift_for(id, outfit)] if id != &"" else ""
		if _tags.get(slot, "-") == tag:
			continue
		_tags[slot] = tag
		match slot:
			&"who", &"body", &"beach":
				pass
			&"skin":
				_part("Skin").material_override = Cosmetics.material(id)
			&"tube":
				_tube.material_override = Cosmetics.material(id)
			&"board":
				_board.material_override = Cosmetics.material(id)
			_:
				if _worn.has(slot):
					_worn[slot].queue_free()
					_worn.erase(slot)
				var mi := Cosmetics.make(id, outfit) if id != &"" else null
				if mi:
					skel.add_child(mi)
					mi.skeleton = NodePath("..")
					_worn[slot] = mi
		_outfit[slot] = id


## What the shark burps up and wears: [slot, node on its own origin]. The hat; without one, the moustache or the goggles;
## failing those, their hair, or the three hairs.
func keepsake() -> Array:
	var slot := &"hat"
	var id: StringName = _outfit.get(&"hat", &"hat_none")
	var hood := Cosmetics.hooded(_outfit)  # it burps up the hood: a shark dressed as a shark
	if id == &"hat_none" and not hood:
		for other: StringName in [&"face", &"eyes", &"hair"]:
			if _worn.has(other):
				id = _outfit[other]
				slot = other if other != &"hair" else &"hat"  # hair goes where a hat would
				break
	var n := Node3D.new()
	var mi := Cosmetics.make(id, _outfit if hood else {})
	mi.skin = null
	var box := mi.mesh.get_aabb()
	mi.position = Vector3(0, -HAT_Y + (0.3 if hood else 0.0), 0) if slot == &"hat" else -box.get_center()
	n.add_child(mi)
	return [slot, n]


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
	var arm := int(_stroke / PI)
	_stroke += dt * (2.0 + sim.vel.length() * 1.05) * (1.0 + 0.5 * sim.effort)
	stroked = arm != int(_stroke / PI) and sim.mode == RunSim.Mode.SWIM and not (surfing or riding or stunned or drifting)
	_tube.visible = sim.has_tube or show_tube
	_board.visible = surfing
	var thrown := fly(sim)
	_foam.visible = not resting and not caught and thrown <= 0.0
	_kick.visible = _foam.visible and not surfing and not tired and not drifting and sim.daze_t <= 0.0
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
		if sim.daze_t > 0.0:  # run over by a boat: head over heels through the air, then out cold on their back
			at.y = 0.16 + sin(sim.t * 3.5) * 0.05
			want = PRONE * Basis(Vector3.UP, PI + sin(sim.t * 3.0) * 0.12)
			if thrown > 0.0:
				want = Basis(Vector3.RIGHT, -thrown * TAU) * want
			_flop(sim, thrown, ease)
		elif stunned:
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


## The ending (finale.gd): thrown, paddling in thin air, falling in, then only legs. `at` is the middle of the body.
func act(at: Vector3, body: Basis, small: float, mode: StringName, t: float, dt: float) -> void:
	for n: Node3D in [_tube, _board, _foam, _kick]:
		n.visible = false
	position = at
	rotation = Vector3.ZERO
	scale = Vector3.ONE * SIZE * small
	_hold.basis = body
	_hold.position = Vector3.ZERO
	var ease := 1.0 - exp(-dt * 26.0)
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var a := sin(t * 30.0 + (0.0 if s > 0.0 else PI))
		match mode:
			&"tumble":
				turn("arm" + side, Vector3(a * 30.0, 0, s * (120.0 + a * 25.0)), ease)
				turn("fore" + side, Vector3(-15, 0, s * a * 30.0), ease)
				turn("thigh" + side, Vector3(-a * 30.0, 0, s * 30.0), ease)
				turn("shin" + side, Vector3(35.0 + a * 25.0, 0, 0), ease)
			&"paddle":  # it works in the water
				turn("arm" + side, Vector3(-75.0 + a * 45.0, 0, s * 30.0), ease)
				turn("fore" + side, Vector3(-35.0 + a * 35.0, 0, 0), ease)
				turn("thigh" + side, Vector3(-35.0 - a * 45.0, 0, s * 10.0), ease)
				turn("shin" + side, Vector3(55.0 + a * 30.0, 0, 0), ease)
			_:  # arms in, so they fit
				turn("arm" + side, Vector3(-172.0 if mode == &"dive" else 0.0, 0, s * 6.0), ease)
				turn("fore" + side, Vector3.ZERO, ease)
				turn("thigh" + side, Vector3(a * 34.0, 0, s * 14.0), ease)
				turn("shin" + side, Vector3(28.0 - a * 28.0, 0, 0), ease)
		turn("foot" + side, Vector3(20.0 + a * 20.0, 0, 0), ease)
	turn("hips", Vector3.ZERO, ease)
	turn("chest", Vector3.ZERO, ease)
	turn("head", Vector3(16.0 if mode == &"paddle" else -10.0, 0, sin(t * 13.0) * 6.0), ease)
	_show_face(ease, Vector2(0, -0.9 if mode == &"paddle" else 0.0), 0.95 + 0.15 * sin(t * 24.0), 1.0, 0.0)


## 0..1 through the flight a boat sends them on, 0 when they're not in the air.
static func fly(sim: RunSim) -> float:
	var k := (Tune.BOAT_DAZE - sim.daze_t) / Tune.BOAT_AIR
	return k if sim.daze_t > 0.0 and k < 1.0 else 0.0


## Move to `at` without the body jumping: it flows over from where it was.
func place(at: Vector3) -> void:
	_hold.position += (position - at) / SIZE
	position = at


## Where their hips are in the world.
func hips() -> Vector3:
	return position + (_hold.position + _hold.basis.y * HIP) * SIZE


## The big toe of their left foot, in the world: something may be hanging on to it.
func toe() -> Vector3:
	var i: int = _bones[&"footL"].i
	return skel.global_transform * (skel.get_bone_global_pose(i) * (skel.get_bone_global_rest(i).affine_inverse() * TOE))


## The top of their head, in the world, turned the way it faces: something may be sitting on it.
func crown() -> Transform3D:
	var i: int = _bones[&"head"].i
	var bone := skel.global_transform * skel.get_bone_global_pose(i) * skel.get_bone_global_rest(i).affine_inverse()
	var top := CROWN
	var hat: MeshInstance3D = _worn.get(&"hat")
	if hat != null and hat.mesh != null:  # on top of whatever they're wearing
		top.y = HOOD_TOP if Cosmetics.hooded(_outfit) else maxf(top.y, hat.mesh.get_aabb().end.y + hat.position.y - 0.10)
	return Transform3D(bone.basis.orthonormalized(), bone * top)


## The opening, t s after the player's first touch. Below 0: still sunbathing.
func opening(sim: RunSim, dt: float, t: float) -> void:
	var ease := 1.0 - exp(-dt * (24.0 if t >= 0.0 else 9.0)) if dt > 0.0 else 1.0
	_tube.visible = false
	_board.visible = false
	_foam.visible = false
	_kick.visible = false
	var hip := seat
	var want: Basis
	if t < 0.0:
		var breath := sin(sim.t * 1.7)
		want = Basis(Vector3.UP, seat_yaw) * Basis(Vector3.RIGHT, -seat_lean)
		hip.y += breath * 0.015
		_sunbathe(sim, ease, breath)
	elif t < WAKE:  # bolt upright
		var k := smoothstep(0.0, 0.16, t)
		want = Basis(Vector3.UP, seat_yaw) * Basis(Vector3.RIGHT, lerpf(-seat_lean, 0.1, k))
		hip.y += sin(PI * clampf(t / 0.3, 0.0, 1.0)) * 0.35
		_startled(sim, ease)
	elif t < HOP:  # off the end of the lounger
		var k := (t - WAKE) / (HOP - WAKE)
		want = Basis(Vector3.UP, lerpf(seat_yaw, PI, k)) * Basis(Vector3.RIGHT, 0.1 * (1.0 - k))
		hip = seat.lerp(Vector3(0, SAND - HIP_UP, HOP_TO), k) + Vector3(0, sin(PI * k) * 0.95, 0)
		_tuck(k, ease)
	elif t < RUN:  # three big daft strides
		var k := (t - HOP) / (RUN - HOP)
		var step := k * PI * 3.0
		want = Basis(Vector3.RIGHT, -0.28) * Basis(Vector3.UP, PI + sin(step) * 0.22)
		hip = Vector3(0, SAND - HIP_UP + absf(sin(step)) * 0.22, lerpf(HOP_TO, 2.1, k))
		_sprint(step, ease)
	else:  # and in, head first
		var k := clampf((t - RUN) / (DIVE - RUN), 0.0, 1.0)
		want = Basis(Vector3.RIGHT, lerpf(-0.5, -1.95, smoothstep(0.0, 1.0, k))) * Basis(Vector3.UP, PI)
		hip = Vector3(0, SAND - HIP_UP, 2.1).lerp(DIVE_AT - Vector3(0, -0.1, HIP * SIZE), k) + Vector3(0, sin(PI * k) * 1.25, 0)
		_superman(sim, ease)
	_face(sim, dt, true, false, false, t >= 0.0)
	if t < 0.0:  # half asleep, one slow blink now and then
		_doze(sim)
	var to := (hip - position) / SIZE - want.y * HIP
	if dt <= 0.0 or t >= 0.0:
		_hold.basis = want
		_hold.position = to
	else:  # may be coming back from the wardrobe
		var k := 1.0 - exp(-dt * 12.0)
		_hold.basis = Basis(_hold.basis.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), k))
		_hold.position = _hold.position.lerp(to, k)


## Hands behind the head, one knee up, a foot keeping time.
func _sunbathe(sim: RunSim, ease: float, breath: float) -> void:
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		turn("arm" + side, Vector3(0, 0, s * 112.0), ease)
		turn("fore" + side, Vector3(0, 0, s * 118.0), ease)
	turn("thighL", Vector3(-34, 0, 7), ease)
	turn("shinL", Vector3(4, 0, 0), ease)
	turn("footL", Vector3(sin(sim.t * 5.0) * 16.0, 0, 0), ease)
	turn("thighR", Vector3(-82, 0, -6), ease)
	turn("shinR", Vector3(88, 0, 0), ease)
	turn("footR", Vector3(0, 0, 0), ease)
	turn("hips", Vector3.ZERO, ease)
	turn("chest", Vector3(-2.0 - breath * 2.0, 0, 0), ease)
	turn("head", Vector3(18, sin(sim.t * 0.5) * 7.0, sin(sim.t * 0.8) * 5.0), ease)


func _doze(sim: RunSim) -> void:
	var shut := 0.55 + 0.45 * smoothstep(0.55, 0.95, sin(sim.t * 0.9))
	for side: String in ["L", "R"]:
		stretch("lid" + side, Vector3(1, shut, 1))
		shift("pupil" + side, Vector3(_eyes.x * 0.03 - (0.012 if side == "L" else -0.012), -0.055, -0.1 if shut > 0.93 else 0.0))
	stretch("mouth", Vector3(1.05, 0.3 + 0.06 * sin(sim.t * 1.7), 1))


func _startled(sim: RunSim, ease: float) -> void:
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		turn("arm" + side, Vector3(0, 0, s * (135.0 + sin(sim.t * 40.0) * 14.0)), ease)
		turn("fore" + side, Vector3(0, 0, s * 12.0), ease)
		turn("thigh" + side, Vector3(-88, 0, s * 14.0), ease)
		turn("shin" + side, Vector3(12, 0, 0), ease)
		turn("foot" + side, Vector3(-20, 0, 0), ease)
	turn("hips", Vector3.ZERO, ease)
	turn("chest", Vector3.ZERO, ease)
	turn("head", Vector3(-14, 0, 0), ease)


func _tuck(k: float, ease: float) -> void:
	var up := sin(PI * k)
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		turn("arm" + side, Vector3(-20, 0, s * (70.0 + up * 60.0)), ease)
		turn("fore" + side, Vector3(0, 0, s * 20.0), ease)
		turn("thigh" + side, Vector3(-85.0 * up, 0, s * (10.0 + up * 25.0)), ease)
		turn("shin" + side, Vector3(95.0 * up, 0, 0), ease)
		turn("foot" + side, Vector3(20.0 * up, 0, 0), ease)
	turn("chest", Vector3(8, 0, 0), ease)
	turn("head", Vector3(-10, 0, 0), ease)


func _sprint(step: float, ease: float) -> void:
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var a := sin(step) * s
		turn("arm" + side, Vector3(a * 50.0, 0, s * 100.0), ease)
		turn("fore" + side, Vector3(0, 0, s * 35.0), ease)
		turn("thigh" + side, Vector3(-18.0 - a * 58.0, 0, s * 6.0), ease)
		turn("shin" + side, Vector3(50.0 - a * 40.0, 0, 0), ease)
		turn("foot" + side, Vector3(10, 0, 0), ease)
	turn("hips", Vector3(0, 0, sin(step) * 6.0), ease)
	turn("chest", Vector3(6, 0, 0), ease)
	turn("head", Vector3(-14, 0, sin(step) * 8.0), ease)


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
	_show_face(k, eyes, yell, brow + (0.29 * sin(sim.t * 5.0) if resting else 0.0), 1.0 if _blink > 0.0 and not stunned else lid)


func _show_face(k: float, eyes: Vector2, yell: float, brow: float, shut: float) -> void:
	_eyes = _eyes.lerp(eyes, k)
	_yell = lerpf(_yell, yell, k)
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		shift("pupil" + side, Vector3(_eyes.x * 0.045 - s * 0.012, _eyes.y * 0.05, -0.1 if shut > 0.8 else 0.0))  # behind a closed lid
		stretch("lid" + side, Vector3(1, shut, 1) if shut > 0.05 else Vector3.ONE * 0.02)  # open = tucked away inside the head
		shift("brow" + side, Vector3(0, brow * 0.035, 0))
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


## Knocked out: arms and legs flung wide, going limp once they've landed.
func _flop(sim: RunSim, thrown: float, ease: float) -> void:
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var a := sin(sim.t * 21.0 + s) if thrown > 0.0 else sin(sim.t * 2.6 + s) * 0.25
		turn("arm" + side, Vector3(a * 25.0, 0, s * (82.0 + a * 16.0)), ease)
		turn("fore" + side, Vector3(0, 0, s * (12.0 + a * 25.0)), ease)
		turn("thigh" + side, Vector3(a * 18.0, 0, s * 26.0), ease)
		turn("shin" + side, Vector3(14.0 + a * 14.0, 0, 0), ease)
		turn("foot" + side, Vector3(20, 0, 0), ease)
	turn("hips", Vector3.ZERO, ease)
	turn("chest", Vector3.ZERO, ease)
	turn("head", Vector3(-6, 0, sin(sim.t * 4.0) * 12.0), ease)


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
	# The wave goes out to the side, bent at the elbow: the head is so big that a raised arm would go through it.
	turn("armL", Vector3(-10, 0, 88.0 + sin(sim.t * 9.0) * 5.0) if waving else Vector3(12, 0, 46), ease * 0.6)
	turn("foreL", Vector3(0, 0, 34.0 + sin(sim.t * 9.0 + 0.6) * 16.0) if waving else Vector3(-20, 0, -92), ease * 0.6)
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
