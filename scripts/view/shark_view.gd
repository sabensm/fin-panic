class_name SharkView
extends Character
## One shark (art/source/scripts/build_sharks.py): the whole back sweeps as it swims, it banks into turns, its eyes
## follow the swimmer, it rolls on its side to bite, it scowls, blinks, gapes and lets its tongue hang out, opens wide to bite, and each type's
## tell (fin sinking, stripes flashing, hammer wiggling) is played on its own part.

const MODELS := {
	&"great_white": preload("res://art/export/shark_great_white.glb"),
	&"hammerhead": preload("res://art/export/shark_hammerhead.glb"),
	&"tiger": preload("res://art/export/shark_tiger.glb"),
	&"bull": preload("res://art/export/shark_bull.glb"),
	&"megalodon": preload("res://art/export/shark_megalodon.glb"),
}
const WIDTH := {&"great_white": 0.66, &"hammerhead": 0.52, &"tiger": 0.64, &"bull": 0.86, &"megalodon": 0.96}
const DROOP := {&"tiger": 16.0, &"megalodon": 20.0}  ## heavy eyelids: how far they hang when nothing is going on, in degrees
const LUNGING := [&"gw_lunge", &"tg_charge", &"bl_charge", &"hh_leg"]
const ROLL_FROM := 6.0  ## m from the swimmer where a lunging shark starts to roll
const FLOAT := 0.16  ## how high it rides: fins and gums clear of the water

var type: StringName
var _body := Node3D.new()
var _stripes: MeshInstance3D
var _foam: Node3D
var _spray: MultiMeshInstance3D
var _beat := randf() * TAU
var _jaw := 0.0
var _gaze := Vector2.ZERO  ## where the pupils point: x right, y forward, -1..1
var _scowl := 0.0  ## -1 surprised .. 1 furious
var _lick := 0.0  ## 0 tongue in .. 1 hanging out
var _bank := 0.0
var _tilt := 0.0  ## how far the head is thrown back, in degrees
var _roll := 0.0  ## 0 upright .. 1 on its side to bite, so the camera sees the jaws
var _roll_way := 1.0
var _own: ShaderMaterial  ## its own paint, for the lump in its throat (act)


func _init(kind: StringName) -> void:
	type = kind
	load_model(MODELS[kind])
	remove_child(model)
	add_child(_body)
	_body.add_child(model)
	var stripes := model.find_children("Stripes", "MeshInstance3D", true, false)
	if not stripes.is_empty():
		_stripes = stripes[0]
	var w: float = WIDTH[kind]
	_foam = make_foam([[-2.25, 0.0], [-1.95, w * 0.42], [-1.35, w * 0.88], [-0.6, w + 0.13], [0.4, w + 0.10], [1.3, w * 0.6 + 0.08], [2.2, 0.26], [3.1, 0.34], [4.1, 0.0]], 0.15, 0.72)
	_foam.position.y = 0.03
	add_child(_foam)
	_spray = make_spray(10)
	_spray.position = Vector3(0, 0, 2.3)
	add_child(_spray)


func sync(s: Dictionary, prey: Vector2, t: float, dt: float) -> void:
	var speed := float(s.speed)
	var fin := float(s.fin)
	var k := 1.0 - exp(-dt * 12.0)
	# Heading, and leaning into the turn.
	var h: Vector2 = s.head
	var yaw := atan2(-h.x, h.y)  # sim heading -> rotation about Y for a model facing -Z
	var turned := angle_difference(rotation.y, yaw)
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, dt * 14.0))
	_bank = lerpf(_bank, clampf(turned * 1.6, -0.6, 0.6), k)
	var dizzy := float(s.get("spin", 0.0)) > 0.0
	if dizzy:
		rotation.y = fposmod(t * 14.0, TAU)
	# Swimming: a wave running down the back into the tail.
	_beat += dt * (4.5 + speed * 0.85)
	var push := clampf(0.7 + speed * 0.04, 0.7, 1.35)
	turn(&"spine1", Vector3(0, sin(_beat) * 8.0 * push, 0))
	turn(&"spine2", Vector3(0, sin(_beat - 0.8) * 13.0 * push, 0))
	turn(&"tail", Vector3(0, sin(_beat - 1.7) * 30.0 * push, 0))
	var fold := _roll * 52.0  # fins swept back in the strike, clear of the jaws
	turn(&"finL", Vector3(sin(_beat * 0.5) * 6.0, -fold, 6.0 + sin(_beat * 0.5 + 1.0) * 7.0))
	turn(&"finR", Vector3(sin(_beat * 0.5) * 6.0, fold, -6.0 - sin(_beat * 0.5 + 1.0) * 7.0))
	# The mouth.
	var open := 0.06 + 0.05 * sin(t * 3.0)
	if s.state == &"gulp":
		var g := float(s.st)
		open = 1.2 if g < 0.28 else 0.45 * maxf(0.0, sin(g * 13.0)) * maxf(0.0, 1.0 - g * 0.7)
	elif s.state in LUNGING:
		open = lerpf(0.75, 1.15, _roll)
	elif float(s.get("warn", 0.0)) > 0.0:
		open = 0.25 + 0.2 * sin(t * 26.0)  # chattering teeth: here it comes
	elif dizzy:
		open = 0.5
	_jaw = lerpf(_jaw, open, minf(1.0, dt * 20.0))
	var shake := sin(_beat) * -5.0
	if s.state == &"hh_pause":
		shake = sin(t * 25.0) * 15.0
	_gape(_jaw, shake)
	# The face.
	var warn := float(s.get("warn", 0.0)) > 0.0
	var gaze := (prey - Vector2(s.pos)).rotated(h.angle_to(Vector2(0, 1))).limit_length(1.0)
	var scowl := 0.25
	var lick := 0.0
	if dizzy or s.state == &"bounced":
		gaze = Vector2(cos(t * 13.0), sin(t * 13.0))
		scowl = -1.0
		lick = 1.0
	elif s.state == &"gulp":
		scowl = -0.6
		gaze = Vector2(0.0, 0.5)
		lick = 1.0 if float(s.st) > 0.7 else 0.0  # licks its chops
	elif warn or s.state in LUNGING:
		scowl = 1.0
	elif s.state in [&"sulk", &"leave"]:
		scowl = -0.35
		gaze = Vector2(sin(t * 1.5), -0.6)
	elif s.state == &"recover":
		scowl = -0.7
		lick = 0.9
	elif s.state == &"chase":
		lick = 0.8 if fmod(t + float(int(s.id) % 5), 4.2) < 2.2 else 0.0  # panting after you like a dog
	_expression(gaze, scowl, lick, t, k)
	# It bites like a real shark: rolls on its side as it reaches you, and rights itself while it swallows.
	var near := prey.distance_to(Vector2(s.pos))
	var over := 0.0
	if s.state in LUNGING:
		over = 1.0 - smoothstep(ROLL_FROM * 0.5, ROLL_FROM, near)
	elif s.state == &"gulp":
		over = 1.0 - smoothstep(0.35, 0.7, float(s.st))
	if _roll < 0.05 and absf(gaze.x) > 0.02:
		_roll_way = -signf(gaze.x)  # belly, and mouth, toward you
	_roll = lerpf(_roll, over, minf(1.0, dt * 14.0))
	# Up from deep water when it rises. The fin sinking is the Great White's tell.
	var depth := (1.0 - fin) * (2.3 if s.state == &"rise" else 1.0)
	if s.state != &"rise":
		shift(&"fin", Vector3(0, -(1.0 - fin) * 1.1, 0))
	else:
		shift(&"fin", Vector3.ZERO)
	_body.position.y = FLOAT - depth * (1.0 - _roll) + _roll * 0.55 + sin(t * 2.6) * 0.03
	_body.rotation = Vector3(0.05 if s.state in LUNGING else 0.0, 0, _bank * (1.0 - _roll) + _roll * _roll_way * 1.3 + sin(t * 22.0) * 0.12 * float(s.wiggle))
	_body.scale = Vector3.ONE
	if s.state == &"gulp":
		var g := minf(float(s.st), 1.2)
		var fat := 0.13 * sin(g * 12.0)
		_body.scale = Vector3(1.0 + fat, 1.0 + fat, 1.0 - fat * 0.5)
		_body.position.y += 0.35 * sin(minf(g * 3.0, PI))
	if _stripes:
		_stripes.visible = float(s.flash) <= 0.0 or fmod(t, 0.16) < 0.08
	_foam.visible = depth < 0.45
	flip_foam(_foam, t)
	_spray.visible = depth < 0.45 and speed > 6.0
	if _spray.visible:
		set_spray(_spray, t, 0.24, 1.3, 0.8)


## The ending (finale.gd) says where it is and what its face does. how: jaw, gaze, scowl, lick, pace, swell, swell_at, afloat.
func act(at: Vector3, yaw: float, pitch: float, how: Dictionary, t: float, dt: float) -> void:
	position = at
	rotation = Vector3(pitch, yaw, 0)
	_roll = lerpf(_roll, 0.0, minf(1.0, dt * 14.0))
	_body.position = Vector3.ZERO
	_body.rotation = Vector3(0, 0, _roll * _roll_way * 1.3)
	_body.scale = Vector3.ONE
	_beat += dt * float(how.pace)
	turn(&"spine1", Vector3(0, sin(_beat) * 7.0, 0))
	turn(&"spine2", Vector3(0, sin(_beat - 0.8) * 11.0, 0))
	turn(&"tail", Vector3(0, sin(_beat - 1.7) * 26.0, 0))
	turn(&"finL", Vector3(0, 0, 8.0 + sin(t * 4.0) * 8.0))
	turn(&"finR", Vector3(0, 0, -8.0 - sin(t * 4.0) * 8.0))
	shift(&"fin", Vector3.ZERO)
	_jaw = lerpf(_jaw, float(how.jaw), minf(1.0, dt * 40.0))
	_gape(_jaw, 0.0)
	_expression(how.gaze, float(how.scowl), float(how.lick), t, 1.0 - exp(-dt * 16.0))
	if _own == null:
		_own = PAINT.duplicate()
		for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			m.material_override = _own
	_own.set_shader_parameter("swell", float(how.swell))
	_own.set_shader_parameter("swell_at", float(how.swell_at))
	if _stripes:
		_stripes.visible = true
	_foam.visible = how.afloat
	_foam.position.z = _jaw * 1.5  # not through an open mouth
	flip_foam(_foam, t)
	_spray.visible = false


## A place on its head, given in the model's own metres, in the world as the head is now.
func on_head(at: Transform3D) -> Transform3D:
	var i := skel.find_bone(&"head")
	return skel.global_transform * skel.get_bone_global_pose(i) * skel.get_bone_global_rest(i).affine_inverse() * at


## The mouth, 0 shut .. 1 wide open: a hinge, snout up and jaw down. The high camera only sees into it once the shark rolls (_roll).
func _gape(open: float, shake: float) -> void:
	var old := type == &"megalodon"  # it never rolls: behind its wave it throws the whole snout back
	_tilt = open * (64.0 if old else 44.0)
	turn(&"head", Vector3(_tilt, shake, 0))
	turn(&"jaw", Vector3(open * (-16.0 if old else -38.0), shake, 0))


## gaze: where it looks (x right, y forward). scowl: -1 surprised .. 1 furious. lick: tongue out. k: how fast it gets there.
func _expression(gaze: Vector2, scowl: float, lick: float, t: float, k: float) -> void:
	_gaze = _gaze.lerp(gaze, k)
	_scowl = lerpf(_scowl, scowl, k)
	_lick = lerpf(_lick, lick, k * 0.7)
	var blink := 1.0 if fmod(t + type.length() * 0.7, 3.1) < 0.12 and _scowl > -0.5 else 0.0
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		# The eyes roll forward and back after you, and stay on you, not on the camera, when the head is thrown back.
		turn("pupil" + side, Vector3(-_tilt * 0.55, s * _gaze.y * 16.0 - _gaze.x * 14.0, 0))
		var low := lerpf(float(DROOP.get(type, 0.0)) * (1.0 - maxf(0.0, -_scowl)), 34.0, maxf(0.0, _scowl))
		# The lid rests behind the eye and comes over it from the back; a frown slants it in toward the nose.
		turn("lid" + side, Vector3(-115.0 if blink > 0.0 else -low, 0, s * 14.0 * maxf(0.0, _scowl)))
	stretch(&"tongue", Vector3(0.3 + _lick * 0.7, 0.3 + _lick * 0.7, 0.3 + _lick * (0.75 + 0.08 * sin(t * 11.0))))
	turn(&"tongue", Vector3(0, sin(t * 5.5) * 7.0 * _lick, 0))


## The Megalodon only has to look alive: it swims in place at `speed` with its mouth `open`.
func idle(t: float, speed: float, open: float, lick := 0.0, roll := 0.0) -> void:
	_body.rotation.z = roll * 1.3
	turn(&"finL", Vector3(0, -52.0 * roll, 0))
	turn(&"finR", Vector3(0, 52.0 * roll, 0))
	turn(&"spine1", Vector3(0, sin(t * speed) * 7.0, 0))
	turn(&"spine2", Vector3(0, sin(t * speed - 0.8) * 12.0, 0))
	turn(&"tail", Vector3(0, sin(t * speed - 1.7) * 26.0, 0))
	_gape(open, 0.0)
	_expression(Vector2(sin(t * 0.7) * 0.5, 0.6), 0.6, lick, t, 1.0)
	_foam.visible = false
	_spray.visible = false


## A flat dark shape under the water.
func as_shadow(m: Material) -> void:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
