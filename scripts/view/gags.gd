class_name Gags
extends RefCounted
## Why they run into the sea: one quick, wordless joke per title screen (Beaches: gag). The body's part is the same everywhere
## (SwimmerView.opening: startled, up, three strides, dive), so each joke only has to give it a reason. The actors are parts
## of that beach's vista model. Before the touch the joke is being set up, so that the picture already asks a question.

const HOLD_TO := 1.46  ## s: when whatever is hanging on lets go, just after they've jumped


## The parts each joke plays with.
const CAST := {&"crab": ["crab", "nip"], &"penguin": ["thief", "towel"], &"iguana": ["iguana", "tail", "lids"], &"cats": ["gull", "fish"],
	&"octopus": ["octo", "drink"], &"pig": ["pig"], &"dog": ["dog", "tail", "drops"], &"domino": [], &"none": []}


## time: the sim's clock (what they do on the seat follows it). t: s since the touch, below 0 before it.
static func play(gag: StringName, actors: Dictionary, him: SwimmerView, time: float, t: float) -> void:
	match gag:
		&"crab": _crab(actors.crab, actors.nip, him, time, t)
		&"penguin": _penguin(actors.thief, actors.towel, actors.drape, time, t)
		&"iguana": _iguana(actors.iguana, actors.tail, actors.lids, him, time, t)
		&"cats": _cats(actors.gull, actors.fish, him, time, t)
		&"octopus": _octopus(actors.octo, actors.drink, time, t)
		&"pig": _pig(actors.pig, him, time, t)
		&"dog": _dog(actors.dog, actors.tail, actors.drops, time, t)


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


const HOVER := Vector3(-0.15, 3.85, 5.3)  ## the gull, over their head
const SPLASH := Vector3(0.5, 0.05, -3.0)  ## where the fish gets away

## A gull has a fish and nine cats are looking at it. It drops it: on their head. Nine cats follow. The sea is the one place
## a cat won't go (each cat: `cat`, below; where it sits and stops is in Beaches).
static func _cats(gull: MeshInstance3D, fish: MeshInstance3D, him: SwimmerView, time: float, t: float) -> void:
	var beat := sin(time * 9.0)
	var up := smoothstep(0.1, 1.5, t)
	gull.position = HOVER + Vector3(sin(time * 1.1) * 0.12 - up * 4.0, sin(time * 2.1) * 0.07 + up * 3.4, up * 3.0)
	gull.transform.basis = Basis(Vector3.UP, PI + sin(time * 0.8) * 0.12 + up * 1.8) * Basis(Vector3.BACK, sin(time * 1.1) * 0.06) * Basis.from_scale(Vector3(1.35, 1.35 * (1.0 + 0.55 * beat), 1.35))
	gull.visible = gull.visible and t < 1.5
	var dangle := Transform3D(gull.basis.orthonormalized() * Basis(Vector3.BACK, -PI * 0.5 + sin(time * 13.0) * 0.16), gull.position)
	dangle.origin = gull.transform * Vector3(0, 0.0, 0.60) - dangle.basis * Vector3(-0.44, 0.15, 0)
	if t < 0.0:
		fish.transform = dangle
	elif t < HOLD_TO:  # flat on their head, flapping
		var head := him.crown()
		var on := Transform3D(head.basis * Basis(Vector3.UP, sin(t * 31.0) * 0.20) * Basis(Vector3.BACK, sin(t * 27.0) * 0.16), head.origin)
		fish.transform = dangle.interpolate_with(on, smoothstep(0.0, 0.13, t))
		fish.set_meta("off", on)
	else:
		var from: Transform3D = fish.get_meta("off", dangle)
		var k := clampf((t - HOLD_TO) / 0.7, 0.0, 1.0)
		fish.position = from.origin.lerp(SPLASH, k) + Vector3(0, 6.0 * k * (1.0 - k), 0)
		fish.basis = from.basis.orthonormalized() * Basis(Vector3.BACK, k * TAU * 1.5)
		fish.visible = fish.visible and k < 1.0


## One of the nine. at: where it sits; end: where the water stops it; run: its other shape, at full stretch.
static func cat(it: MeshInstance3D, l: Dictionary, time: float, t: float) -> void:
	var n := int(l.n)
	var me := n * 1.7
	var at: Vector3 = l.at
	var go := 0.16 + n * 0.022
	var k := clampf((t - go) / (1.18 + 0.05 * (n % 3)), 0.0, 1.0)
	var running := t > go and k < 1.0
	it.mesh = it.get_meta("run") if running else it.get_meta("sit")
	if not running:
		var look := sin(time * 0.7 + me) * 0.10
		var wiggle := sin(time * 16.0 + me) * 0.05 * smoothstep(0.55, 0.9, sin(time * 0.8 + me))  # about to pounce
		it.position = at if k <= 0.0 else l.end
		it.basis = Basis(Vector3.UP, float(l.yaw) + look + wiggle) * Basis(Vector3.RIGHT, -0.10 if k <= 0.0 else 0.0)
		if k >= 1.0:  # skids, and sits down as if it had meant to
			var stop := clampf((t - go - 1.2) / 0.3, 0.0, 1.0)
			it.scale = Vector3(1.0, 1.0 - 0.25 * sin(stop * PI), 1.0)
		return
	var to: Vector3 = l.end
	var ahead := to - at
	var hop := fposmod(k * 4.0, 1.0)
	it.position = Vector3(lerpf(at.x, to.x, k), lerpf(maxf(at.y, 0.62), to.y, smoothstep(0.7, 1.0, k)) if at.y < 1.0 else lerpf(at.y, to.y, smoothstep(0.0, 0.30, k)), lerpf(at.z, to.z, k))
	it.position.y += 0.75 * hop * (1.0 - hop)
	it.basis = Basis(Vector3.UP, atan2(ahead.x, ahead.z)) * Basis(Vector3.RIGHT, 0.45 * (hop - 0.5))


const TABLE := Vector3(-1.75, 1.27, 3.85)  ## the top of the tree-trunk table (build_resorts.py), and somebody on it

## An octopus is having their drink. Caught, it puts the coconut on its head and leaves on tiptoe.
static func _octopus(it: MeshInstance3D, drink: MeshInstance3D, time: float, t: float) -> void:
	var sip := 0.5 + 0.5 * sin(time * 2.6)
	var face := Basis(Vector3.UP, PI + 0.35)
	if t < 0.0:
		it.transform = Transform3D(face * Basis(Vector3.UP, sin(time * 0.9) * 0.18) * Basis.from_scale(Vector3(1.0 + 0.06 * sip, 1.0 - 0.07 * sip, 1.0 + 0.06 * sip)), TABLE)
		drink.transform = Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.35), TABLE + face * Vector3(0.0, 0.25, 0.46))
		return
	var hat := smoothstep(0.02, 0.24, t)
	var k := clampf((t - 0.30) / 1.0, 0.0, 1.0)
	var at := TABLE + Vector3(0, sin(clampf(t / 0.3, 0.0, 1.0) * PI) * 0.35, 0)
	var steps := t * 30.0
	if t > 0.30:
		at = Vector3(TABLE.x + 0.12 * sin(k * PI), lerpf(TABLE.y, 0.60, smoothstep(0.0, 0.22, k)) + 0.10 * absf(sin(steps)), lerpf(TABLE.z, 1.45, k))
	var tip := sin(steps) * 0.20 * float(t > 0.45)
	var out := maxf(0.0, t - 1.30)
	if out > 0.0:  # in it goes; only the coconut shows, making for the open sea
		var hop := clampf(out / 0.35, 0.0, 1.0)
		at = Vector3(TABLE.x - out * 0.9, lerpf(0.60, -0.62, hop) + 1.6 * hop * (1.0 - hop), 1.45 - minf(out, 0.8) * 2.2)
		tip = 0.0
	it.transform = Transform3D(Basis(Vector3.UP, lerp_angle(PI + 0.35, PI, k)) * Basis(Vector3.BACK, tip) * Basis.from_scale(Vector3(1.0, 1.0 + 0.10 * sin(steps * 2.0), 1.0)), at)
	var worn := it.transform * Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, 0.93, -0.04))
	drink.transform = Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.35), TABLE + face * Vector3(0.0, 0.25, 0.46)).interpolate_with(worn, hat)


## The slide's middle, world (SLIDE in build_resorts.py is the same, as (x, 8 - y)).
const CHUTE: Array[Vector3] = [Vector3(-4.55, 4.05, 9.6), Vector3(-4.05, 3.55, 8.4), Vector3(-3.35, 2.75, 7.3), Vector3(-2.65, 1.95, 6.2), Vector3(-2.10, 1.42, 5.2), Vector3(-1.85, 1.25, 4.3)]
const WHEE := 0.34  ## s the slide takes

## A pig in a swim ring, at the top, working up to it. Down it comes, right behind them all the way into the sea.
static func _pig(pig: MeshInstance3D, him: SwimmerView, time: float, t: float) -> void:
	var top := CHUTE[0].lerp(CHUTE[1], 0.35) + Vector3(0, -0.30, 0)
	var facing := Basis(Vector3.UP, PI - 0.42)
	if t < 0.0:  # rocks forward... thinks better of it
		var dare := smoothstep(0.2, 0.9, sin(time * 1.5)) * 0.5
		pig.transform = Transform3D(facing * Basis(Vector3.RIGHT, 0.10 + dare * 0.34) * Basis(Vector3.BACK, sin(time * 9.0) * 0.05 * dare), top + Vector3(0.10, -0.10, -0.24) * dare)
	elif t < WHEE:
		var k := pow(t / WHEE, 1.5) * (CHUTE.size() - 1.35) + 0.35
		var i := mini(int(k), CHUTE.size() - 2)
		pig.transform = Transform3D(facing * Basis(Vector3.RIGHT, 0.62) * Basis(Vector3.BACK, sin(t * 30.0) * 0.25), CHUTE[i].lerp(CHUTE[i + 1], k - i) + Vector3(0, -0.30, 0))
	else:
		var from := CHUTE[-1] + Vector3(0, -0.30, 0)
		var after := him.crown().origin
		var spin := (t - WHEE) * 9.0
		var behind := maxf(after.z + 0.9, 1.9)
		var chase := Vector3(lerpf(-1.75, -0.75, smoothstep(3.2, 2.2, behind)), 0.62, behind)  # round the lounger
		var k := smoothstep(WHEE, 0.80, t)
		var bounce := absf(sin((t - WHEE) * 8.5)) * 0.42
		var at := from.lerp(chase, k) + Vector3(0, bounce, 0)
		if t < HOLD_TO:
			pig.set_meta("off", at)
		var out := t - HOLD_TO
		var tilt := 0.0
		if out > 0.0:  # off the end of the beach, over their head, and afloat
			at = pig.get_meta("off", at)
			var fly := clampf(out / 0.62, 0.0, 1.0)
			at = at.lerp(Vector3(-1.9, -0.10, -2.4), fly) + Vector3(0, 7.0 * fly * (1.0 - fly), 0)
			tilt = -0.5 * sin(fly * PI)
			if fly >= 1.0:
				var bob := out - 0.62
				at += Vector3(0, sin(bob * 7.0) * 0.28 * exp(-bob * 1.6), 0.0) + Vector3(-0.9, 0, 0.3) * bob  # and out of the way
			spin = (HOLD_TO - WHEE) * 9.0 + 9.0 * (1.0 - exp(-out * 0.8)) / 0.8
		pig.transform = Transform3D(Basis(Vector3.UP, PI - 0.42 + spin) * Basis(Vector3.RIGHT, tilt), at)


const HEEL := Vector3(-1.95, 0.62, 3.70)  ## where the dog waits
const DOG_YAW := 2.50
const DOG_TAIL := Vector3(0, 0.86, -0.72)
const SHAKE := 0.50  ## s of it

## The captain's dog has been for a swim and would like to tell them about it. It shakes; then, best of all, everybody runs.
static func _dog(dog: MeshInstance3D, tail: MeshInstance3D, drops: MeshInstance3D, time: float, t: float) -> void:
	var wag := sin(time * 11.0) * 0.55
	var size := Basis.from_scale(Vector3.ONE * 0.95)
	drops.visible = t >= 0.0 and t < SHAKE + 0.15 and dog.visible
	if t < 0.0:
		var pant := sin(time * 8.0)
		dog.transform = Transform3D(Basis(Vector3.UP, DOG_YAW + wag * 0.08) * Basis(Vector3.BACK, sin(time * 0.9) * 0.07) * size * Basis.from_scale(Vector3(1, 1.0 + 0.012 * pant, 1)), HEEL)
	elif t < SHAKE:
		var hard := sin(clampf(t / SHAKE, 0.0, 1.0) * PI) ** 0.5
		dog.transform = Transform3D(Basis(Vector3.UP, DOG_YAW) * Basis(Vector3.BACK, sin(t * 62.0) * 0.34 * hard) * Basis(Vector3.UP, sin(t * 62.0 + 1.0) * 0.16 * hard) * size, HEEL)
	else:
		var k := clampf((t - SHAKE) / 0.92, 0.0, 1.0)
		var hop := fposmod(k * 3.0, 1.0) if k < 1.0 else 0.0
		var at := HEEL.lerp(Vector3(-1.55, 0.50, 1.55), k) + Vector3(0, 1.7 * hop * (1.0 - hop), 0)
		var tip := 0.55 * (hop - 0.5) * float(k < 1.0)
		var out := t - SHAKE - 0.92
		if out > 0.0:  # belly first
			var fly := clampf(out / 0.55, 0.0, 1.0)
			at = Vector3(-1.55, 0.50, 1.55).lerp(Vector3(-1.75, -0.72, -1.7), fly) + Vector3(0, 5.0 * fly * (1.0 - fly), 0)
			tip = -0.25 + 0.5 * fly * float(fly < 1.0)
			if fly >= 1.0:
				at += Vector3(0, sin(time * 4.0) * 0.05, 0.0) + Vector3(-0.8, 0, -0.15) * (out - 0.55)
		dog.transform = Transform3D(Basis(Vector3.UP, lerp_angle(DOG_YAW, PI, smoothstep(0.0, 0.25, k))) * Basis(Vector3.RIGHT, tip) * size, at)
	var burst := clampf(t / (SHAKE + 0.15), 0.0, 1.0)
	drops.transform = Transform3D(Basis(Vector3.UP, DOG_YAW + burst * 0.8) * Basis.from_scale(Vector3.ONE * (0.55 + 2.3 * sqrt(burst))), HEEL + Vector3(0.1, 0.85 - 1.1 * burst * burst, 0))
	tail.transform = dog.transform * Transform3D(Basis(Vector3.UP, wag * (1.0 if t < 0.0 else 1.5)), DOG_TAIL)


## The hotel's flamingos, asleep on one leg in a row. n: 0 is the far end, 4 stands by the bed. The far one nods off a
## little too far; the last lands on the bed. Afterwards they get up and none of them has seen anything.
static func flamingo(it: Node3D, l: Dictionary, time: float, t: float) -> void:
	var n := int(l.n)
	var toward := Vector3(1.0, 0, -0.10) if n == 4 else Vector3(0.75, 0, -0.80)
	var nod := smoothstep(0.35, 1.0, sin(time * 1.15)) if n == 0 else 0.0
	var lean := nod * 0.17 + sin(time * 1.3 + n * 1.9) * 0.025
	if t >= 0.0:
		var hit := n * 0.07
		var down := smoothstep(hit, hit + 0.15, t)  # the last lands as they leave the bed (SwimmerView.WAKE)
		var back := smoothstep(1.05 + 0.09 * (4 - n), 1.40 + 0.09 * (4 - n), t)
		var far := 1.22 if n == 4 else 0.88
		var settle := sin(maxf(0.0, t - hit - 0.15) * 30.0) * 0.07 * exp(-maxf(0.0, t - hit - 0.15) * 7.0)
		lean = lerpf(lean, far, down * down) + settle * down
		lean *= 1.0 - back
		lean -= sin(back * PI) * 0.12
	var look := smoothstep(1.7, 1.9, t) * sin(time * 3.0 + n) * 0.5
	it.position = l.at
	it.basis = Basis(Vector3.UP.cross(toward).normalized(), lean) * Basis(Vector3.UP, float(l.yaw) + look)
