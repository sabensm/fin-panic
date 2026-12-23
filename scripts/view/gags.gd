class_name Gags
extends RefCounted
## Why they run into the sea: one quick, wordless joke per title screen (Beaches: gag). The body's part is the same everywhere
## (SwimmerView.opening: startled, up, three strides, dive), so each joke only has to give it a reason. The actors are parts
## of that beach's vista model. Before the touch the joke is being set up, so that the picture already asks a question.

const HOLD_TO := 1.46  ## s: when whatever is hanging on lets go, just after they've jumped


## time: the sim's clock (what they do on the seat follows it). t: s since the touch, below 0 before it.
static func play(gag: StringName, actors: Dictionary, him: SwimmerView, time: float, t: float) -> void:
	match gag:
		&"crab": _crab(actors.crab, actors.nip, him, time, t)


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
