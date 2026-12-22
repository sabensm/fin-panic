class_name Feel
extends RefCounted
## Fin Panic's sounds, made in code (no audio files yet), and its haptic taps. Played through the kit's Sound
## autoload so the player's sound setting applies. Cheerful and splashy; the shark sting is two bright rising notes,
## nothing like a certain movie's two low ones.

const RATE := 22050


static func register_all() -> void:
	Sound.register(&"splash", _noise(0.35, 2200.0, 0.55, 9.0))
	Sound.register(&"dash", _sweep_noise(0.28, 600.0, 3200.0, 0.4))
	Sound.register(&"sting_note", _notes([[784.0, 0.11], [1175.0, 0.22]], 0.4, &"square"))
	Sound.register(&"tell", _notes([[1568.0, 0.05], [0.0, 0.04], [1568.0, 0.05]], 0.22, &"square"))
	Sound.register(&"windup", preload("res://assets/audio/windup.wav"))  # a wooden ratchet, over the music
	Sound.register(&"gulp", _gulp())
	Sound.register(&"pickup", _notes([[988.0, 0.06], [1319.0, 0.06], [1976.0, 0.12]], 0.35, &"sine"))
	Sound.register(&"shell", _notes([[1047.0, 0.04], [1568.0, 0.09]], 0.32, &"sine"))
	Sound.register(&"perfect", _notes([[1175.0, 0.05], [1568.0, 0.05], [2349.0, 0.22]], 0.4, &"sine"))
	Sound.register(&"puff", _noise(0.14, 700.0, 0.4, 22.0))
	Sound.register(&"pop", _noise(0.18, 5000.0, 0.6, 25.0))
	Sound.register(&"island", _notes([[659.0, 0.09], [784.0, 0.09], [988.0, 0.09], [1319.0, 0.25]], 0.35, &"sine"))
	Sound.register(&"best", _notes([[784.0, 0.08], [988.0, 0.08], [1175.0, 0.08], [1568.0, 0.08], [1976.0, 0.3]], 0.35, &"square"))
	Sound.register(&"bonk", _notes([[180.0, 0.12]], 0.6, &"square"))
	Sound.register(&"zap", _sweep_noise(0.22, 4000.0, 900.0, 0.35))
	Sound.register(&"whoosh", _sweep_noise(0.5, 300.0, 1600.0, 0.45))
	Sound.register(&"rumble", _noise(1.4, 260.0, 0.6, 1.5))
	Sound.register(&"tick", _notes([[1047.0, 0.03]], 0.2, &"sine"))
	Sound.register(&"horn", _notes([[392.0, 0.16], [0.0, 0.05], [392.0, 0.28]], 0.35, &"square"))
	Sound.register(&"motor", _sweep_noise(0.9, 180.0, 700.0, 0.35))


static var _chain := 0  ## shells picked up in a row: each one rings a step higher
static var _chain_ms := 0


static func on_event(e: Dictionary) -> void:
	match e.kind:
		&"wake":
			Sound.play(&"tell", -6.0, 0.8)
			Haptics.tap("light")
		&"hop":
			Sound.play(&"puff", -4.0, 1.3)
		&"leap":
			Sound.play(&"whoosh", -8.0, 1.2)
		&"push_off":
			Sound.play(&"splash", -2.0)
			Haptics.tap("light")
		&"sprint":
			Sound.play(&"dash", -3.0, randf_range(0.95, 1.08))
			Haptics.tap("medium", 0.7)
		&"too_tired":
			Sound.play(&"puff", -4.0)
		&"perfect":
			Sound.play(&"perfect", -2.0)
			Haptics.tap("heavy")
		&"shark_appear":
			Sound.play(&"sting_note", -4.0)
			Haptics.notify("warning")
		&"tell":
			Sound.play(&"tell", -8.0)
			Sound.play(&"windup")
		&"lunge", &"ram":
			Sound.play(&"whoosh", -6.0, 1.3)
		&"caught":
			Sound.play(&"gulp", 0.0)
			Haptics.buzz(90)
		&"pickup" when e.item == &"shell":
			var now := Time.get_ticks_msec()
			_chain = mini(_chain + 1, 9) if now - _chain_ms < 900 else 0
			_chain_ms = now
			Sound.play(&"shell", -7.0, pow(2.0, [0, 2, 4, 7, 9, 12, 14, 16, 19, 21][_chain] / 12.0))
			Haptics.tap("light", 0.5)
		&"pickup":
			Sound.play(&"pickup", -4.0, randf_range(0.97, 1.05))
			Haptics.tap("medium", 0.6)
		&"close_call":
			Sound.play(&"pickup", -6.0, 0.8)
			Haptics.tap("medium")
		&"tube_pop":
			Sound.play(&"pop", -1.0)
			Haptics.tap("heavy")
		&"island":
			Sound.play(&"island", -3.0)
			Haptics.notify("success")
		&"new_best":
			Sound.play(&"best", -3.0)
			Haptics.notify("success")
		&"sting":
			Sound.play(&"zap", -4.0)
			Haptics.tap("rigid")
		&"bonk":
			Sound.play(&"bonk", -3.0)
			Haptics.tap("heavy")
		&"meg_tell":
			Sound.play(&"rumble", -2.0)
			Haptics.buzz(70, 0.6)
		&"meg_wave":
			Sound.play(&"whoosh", -2.0, 0.7)
		&"ride":
			Sound.play(&"best", -5.0, 1.2)
		&"swamped":
			Sound.play(&"splash", 0.0, 0.7)
			Haptics.tap("heavy")
		&"boat_horn":
			Sound.play(&"horn", -5.0)
			Haptics.tap("light")
		&"boat_go":
			Sound.play(&"motor", -7.0)
		&"boat_hit":
			Sound.play(&"bonk", 0.0, 0.8)
			Sound.play(&"splash", -2.0)
			Haptics.tap("heavy")
		&"boat_shark", &"shark_spun", &"shark_netted":
			Sound.play(&"bonk", -4.0, 1.3)
			Haptics.tap("medium")
		&"rope_bump":
			Sound.play(&"bonk", -8.0, 1.6)
			Haptics.tap("light")
		&"net_caught":
			Sound.play(&"bonk", -5.0, 0.7)
			Haptics.tap("rigid")
		&"net_free":
			Sound.play(&"pop", -4.0, 0.8)
			Haptics.tap("medium")
		&"spin_out":
			Sound.play(&"whoosh", -3.0, 1.6)
			Haptics.buzz(60, 0.5)


static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w


## Filtered noise with a fast attack and exponential fade (splashes, pops, rumbles).
static func _noise(seconds: float, cutoff: float, vol: float, decay: float) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cutoff)
	var y := 0.0
	var a := clampf(TAU * cutoff / RATE, 0.0, 1.0)
	for i in n:
		var t := float(i) / RATE
		y += a * (rng.randf_range(-1.0, 1.0) - y)
		out[i] = y * vol * 2.2 * minf(t / 0.005, 1.0) * exp(-decay * t)
	return _wav(out)


static func _sweep_noise(seconds: float, f0: float, f1: float, vol: float) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 + f1)
	var y := 0.0
	for i in n:
		var k := float(i) / n
		var a := clampf(TAU * lerpf(f0, f1, k) / RATE, 0.0, 1.0)
		y += a * (rng.randf_range(-1.0, 1.0) - y)
		out[i] = y * vol * 2.5 * sin(PI * k)
	return _wav(out)


## A little tune: [[hz, seconds], ...] (hz 0 = rest).
static func _notes(notes: Array, vol: float, wave: StringName) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	for nt: Array in notes:
		var hz := float(nt[0])
		var n := int(float(nt[1]) * RATE)
		for i in n:
			var t := float(i) / RATE
			var env := minf(t / 0.004, 1.0) * exp(-3.5 * t / float(nt[1]))
			var v := 0.0
			if hz > 0.0:
				var ph := fmod(t * hz, 1.0)
				v = (1.0 if ph < 0.5 else -1.0) * 0.5 if wave == &"square" else sin(TAU * ph)
			out.append(v * env * vol)
	return _wav(out)


static func _gulp() -> AudioStreamWAV:
	var n := int(0.45 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / 0.45
		var hz := lerpf(420.0, 90.0, k) + sin(t * 60.0) * 30.0
		ph += hz / RATE
		var v := sin(TAU * ph) + 0.4 * sin(TAU * ph * 2.0)
		out[i] = v * 0.5 * minf(t / 0.01, 1.0) * (1.0 - k)
	return _wav(out)
