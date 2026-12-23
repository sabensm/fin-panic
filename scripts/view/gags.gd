class_name Gags
extends RefCounted
## Why they run into the sea: one quick, wordless joke per title screen (Beaches: gag). The body's part is the same everywhere
## (SwimmerView.opening: startled, up, three strides, dive), so each joke only has to give it a reason. The actors are parts
## of that beach's vista model. Before the touch the joke is being set up, so that the picture already asks a question.

const HOLD_TO := 1.46  ## s: when whatever is hanging on lets go, just after they've jumped


## The parts each joke plays with.
const CAST := {&"crab": ["crab", "nip"], &"penguin": ["thief", "towel"], &"iguana": ["iguana", "tail", "lids"], &"none": []}


## time: the sim's clock (what they do on the seat follows it). t: s since the touch, below 0 before it.
static func play(gag: StringName, actors: Dictionary, him: SwimmerView, time: float, t: float) -> void:
	match gag:
		&"crab": _crab(actors.crab, actors.nip, him, time, t)
		&"penguin": _penguin(actors.thief, actors.towel, actors.drape, time, t)
		&"iguana": _iguana(actors.iguana, actors.tail, actors.lids, him, time, t)


const PERCH := Vector3(-0.98, 1.12, 3.40)  ## the corner of the lounger
const GRIP := Vector3(-0.52, 1.02, 0.24)  ## the raised claw's tip, in the crab
const NIP := Vector3(-0.50, 0.66, 0.24)  ## NIP in build_hazards.py

## A crab can't take its eyes off a big toe keeping time. It nips it, and won't let go.
static func _crab(crab: MeshInstance3D, nip: MeshInstance3D, him: SwimmerView, time: float, t: float) -> void:
	var beat := sin(time * 5.0)
	var face := Basis(Vector3.UP, PI - 0.35)
	var sit := Transform3D(face * Basis(Vector3.BACK, beat * 0.10), PERCH + Vector3(0, absf(beat) * 0.03, 0))
	var open := 0.75 + 0.25 * beat
	var toe := him.toe()
	if t < 0.0:
		crab.transform = sit
	elif t < HOLD_TO:  # snap, and along for the ride
		var k := smoothstep(0.0, 0.07, t)
		var swing := Basis(Vector3.BACK, sin(t * 21.0) * 0.55 * k) * Basis(Vector3.RIGHT, sin(t * 15.0 + 1.0) * 0.5 * k)
		var hang := Transform3D(swing * face, Vector3.ZERO)
		hang.origin = toe - hang.basis * GRIP
		crab.transform = sit.interpolate_with(hang, k)
		open *= 1.0 - k
		crab.set_meta("off", crab.transform)
	else:  # and off it flies, end over end, to land on its feet beside the water
		var from: Transform3D = crab.get_meta("off", sit)
		var k := clampf((t - HOLD_TO) / 0.62, 0.0, 1.0)
		var land := Vector3(-2.7, 0.30, 2.2)
		crab.position = from.origin.lerp(land, k) + Vector3(0, 9.0 * k * (1.0 - k), 0)
		crab.basis = Basis(Vector3.UP, PI * 0.9) * Basis(Vector3.RIGHT, (1.0 - k) * TAU * 1.5)
		open = 0.5 + 0.5 * sin(t * 18.0)
	nip.transform = crab.transform * Transform3D(Basis(Vector3.BACK, -open * 0.9), NIP)


const BESIDE := Vector3(-1.42, 0.60, 2.70)  ## where the thief waits, a corner of the towel in its beak
const BEAK := Vector3(0.0, 0.74, 0.40)

## A penguin would like that towel. Out from under them it comes, and off into the sea with it.
static func _penguin(thief: MeshInstance3D, towel: MeshInstance3D, drape: MeshInstance3D, time: float, t: float) -> void:
	var on := Transform3D(Basis(Vector3.UP, 0.22) * Basis(Vector3.RIGHT, 0.04), Vector3(-0.05, 1.13, 4.05))
	drape.visible = t < 0.0
	towel.visible = t >= 0.0 and thief.visible
	if t < 0.0:
		var tug := maxf(0.0, sin(time * 2.2)) * maxf(0.0, sin(time * 11.0))
		thief.transform = Transform3D(Basis(Vector3.UP, 1.25) * Basis(Vector3.RIGHT, 0.22 - tug * 0.16), BESIDE)
		return
	var steps := t * 26.0
	var at := BESIDE.lerp(Vector3(-1.75, 0.45, 1.5), clampf((t - 0.12) / 0.75, 0.0, 1.0))
	var tip := 0.0
	if t > 0.87:  # in, belly first, and a leap further out
		var k := (t - 0.87) / 0.42
		var hop := fposmod(k, 1.0)
		at = Vector3(-1.75, 0.15, 1.5 - k * 2.6) + Vector3(0, 3.2 * hop * (1.0 - hop) - 0.45 * float(k > 1.0), 0)
		tip = 1.25 + 0.9 * (hop - 0.5)
	thief.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, tip) * Basis(Vector3.BACK, sin(steps) * 0.22 * float(t < 0.87)), at + Vector3(0, absf(sin(steps)) * 0.10 * float(t < 0.87), 0))
	# The towel streams out behind it.
	var drag := Transform3D(Basis(Vector3.UP, sin(t * 17.0) * 0.22) * Basis(Vector3.RIGHT, 0.62 * smoothstep(1.3, 0.9, t) + sin(t * 23.0) * 0.18) * Basis(Vector3.BACK, sin(t * 19.0) * 0.35) * Basis.from_scale(Vector3(0.62, 1.0, 0.95)), Vector3.ZERO)
	drag.origin = thief.transform * BEAK - drag.basis * Vector3(0, 0, -1.2)
	towel.transform = on.interpolate_with(drag, smoothstep(0.0, 0.16, t))


const THATCH := Vector3(0.0, 3.97, 5.34)  ## its belly, on the front slope of the roof (ROOF_AT in build_beaches.py)
const SLOPE := 0.60
const BED := Vector3(0.0, 1.24, 3.95)  ## where it ends up
const TAIL := Vector3(0, 0.19, -0.50)  ## where the tail hinges, in the iguana
const BACK_IN := 0.62  ## s its leap back takes

## An iguana asleep on the thatch is slipping, a little at a time. It lands on their head and hangs on all the way down the
## beach; when they dive it leaps back, and now the daybed is its own.
static func _iguana(it: MeshInstance3D, tail: MeshInstance3D, lids: MeshInstance3D, him: SwimmerView, time: float, t: float) -> void:
	var face := Basis(Vector3.UP, PI)
	var wag := sin(time * 1.3) * 0.18
	var lift := 0.0
	var awake := t >= 0.0 and t < HOLD_TO + BACK_IN + 0.15
	if t < HOLD_TO:
		var beat := fposmod(time / 4.6, 1.0)  # slides, slides... and shuffles back up without waking
		var slip := smoothstep(0.1, 0.9, beat) * 0.26 * (1.0 - smoothstep(0.92, 1.0, beat))
		var down := face * Basis(Vector3.RIGHT, SLOPE)
		var breath := 1.0 + 0.035 * sin(time * 1.9)
		it.transform = Transform3D(down * Basis(Vector3.UP, sin(beat * TAU * 9.0) * 0.07 * smoothstep(0.9, 0.93, beat)) * Basis.from_scale(Vector3(1, breath, 1)), THATCH + down.z * slip)
		if t >= 0.0:
			var head := him.crown()
			var splat := 1.0 - 0.45 * exp(-maxf(0.0, t - 0.12) * 9.0) * cos(maxf(0.0, t - 0.12) * 34.0)
			var hold := head.basis * Basis(Vector3.UP, sin(t * 17.0) * 0.16) * Basis(Vector3.BACK, sin(t * 23.0) * 0.10)
			it.transform = it.transform.interpolate_with(Transform3D(hold * Basis.from_scale(Vector3(2.0 - splat, splat, 1.0)), head.origin), smoothstep(0.0, 0.12, t))
			it.set_meta("off", Transform3D(hold, head.origin))
			wag = sin(t * 19.0) * 0.7
			lift = 0.35
	else:
		var from: Transform3D = it.get_meta("off", Transform3D(face, BED))
		var k := clampf((t - HOLD_TO) / BACK_IN, 0.0, 1.0)
		it.position = from.origin.lerp(BED, k) + Vector3(0, 7.0 * k * (1.0 - k), 0)
		it.basis = Basis(from.basis.get_rotation_quaternion().slerp(face.get_rotation_quaternion(), k)) * Basis(Vector3.RIGHT, -TAU * smoothstep(0.0, 0.95, k))
		if k < 1.0:
			wag = sin(t * 19.0) * 0.5
		lift = 0.45  # up the back of the bed
	lids.visible = it.visible and not awake
	lids.transform = it.transform
	tail.transform = it.transform * Transform3D(Basis(Vector3.UP, wag) * Basis(Vector3.RIGHT, lift), TAIL)
