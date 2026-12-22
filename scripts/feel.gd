class_name Feel
extends Node
## Plays the sound effects and haptics (which ones: scripts/sounds.gd) and follows the run. One of these lives in
## main.gd; anyone can call Feel.on_event / Feel.play. The brief: docs/audio/SOUND_BRIEF.md.
##
## It has its own players instead of the kit's Sound.play because a wind-up has to stop, pause and slow down with the
## game and must never be cut off by a later sound. They sit on the kit's "Sfx" bus, so its setting still applies.
## - A wind-up's sound lasts exactly as long as the shark's, and climbs until the strike's line locks (Tune.COMMIT).
## - While one plays, less important effects drop STEP_BACK dB ("SfxSoft" bus). The music never does (Mike, 2026-12-22).
##
## Godot 4.7 docs, read 2026-12-22 (docs.godotengine.org/en/4.7/): AudioStreamRandomizer (its no-repeats mode never plays
## the same take twice in a row), AudioStreamPlayer (stream_paused, pitch_scale), tutorials/audio/audio_buses (a bus
## sends only to one on its left), AudioEffectHardLimiter. The docs suggest a limiter on Master; ours is on Sfx, because
## one on Master would turn the music down under a loud effect.

const STEP_BACK := 5.0  ## dB
const CEILING := -4.5  ## dB: the loudest all effects together may get, leaving room for the music's own peaks
const SHELL_RUN := 900  ## ms between shells that still count as one run
const CLIMB: Array[int] = [0, 2, 4, 7, 9, 12]  ## semitones, for trail coconuts in a row
const LOW_AGAIN := 0.15  ## stamina to win back before the "getting tired" sound may come again

static var _me: Feel

var _streams := {}  ## name -> AudioStream
var _front: Array[AudioStreamPlayer] = []
var _soft: Array[AudioStreamPlayer] = []
var _ui: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _circle: AudioStreamPlayer
var _arm: AudioStreamPlayer
var _sea: AudioStreamPlayer
var _soft_bus := 0
var _shark: StringName = &""  ## the shark's state last frame
var _locked := false
var _low := false
var _meg_now := false
var _run := 0
var _run_ms := -99999


func _init() -> void:
	for id: StringName in Sounds.TAKES:
		_streams[id] = _stream(id)


func _ready() -> void:
	_me = self
	var sfx := AudioServer.get_bus_index("Sfx")
	if AudioServer.get_bus_effect_count(sfx) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = CEILING
		AudioServer.add_bus_effect(sfx, lim)
	if AudioServer.get_bus_index("SfxSoft") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "SfxSoft")
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Sfx")
	_soft_bus = AudioServer.get_bus_index("SfxSoft")
	for i in 5:
		_front.append(_player(&"Sfx"))
	for i in 7:
		_soft.append(_player(&"SfxSoft"))
	_ui = _player(&"Sfx", 3)
	_wind = _player(&"Sfx")
	_circle = _player(&"Sfx")
	_circle.stream = _streams[&"circle"]
	_arm = _player(&"SfxSoft", 3)
	_arm.stream = _streams[&"stroke"]
	_sea = _player(&"SfxSoft")
	_sea.stream = _streams[&"waves"]
	_sea.volume_db = -60.0
	get_tree().node_added.connect(_on_node)


func _exit_tree() -> void:
	if _me == self:
		_me = null


func _player(bus: StringName, voices := 1) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.max_polyphony = voices
	add_child(p)
	return p


func _stream(id: StringName) -> AudioStream:
	var n: int = Sounds.TAKES[id]
	var loose := id in Sounds.LOOSE
	if n == 1 and not loose:
		return load(Sounds.PATH % [id, 0])
	var r := AudioStreamRandomizer.new()
	r.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	for i in n:
		r.add_stream(-1, load(Sounds.PATH % [id, i]))
	if loose:
		r.random_pitch_semitones = 0.7
		r.random_volume_offset_db = 1.0
	return r


# --- For everyone ----------------------------------------------------------------------------------------------

static func on_event(e: Dictionary) -> void:
	if _me:
		_me._event(e)


## One of Sounds.TAKES by name. `ui` sounds still play while the game is paused.
static func play(id: StringName, db := 0.0, pitch := 1.0, ui := false) -> void:
	if _me:
		_me._play(id, db, pitch, ui)


func _play(id: StringName, db := 0.0, pitch := 1.0, ui := false) -> void:
	var p := _ui if ui else _free(_front if id in Sounds.FRONT else _soft)
	if not ui:
		p.stop()
	p.stream_paused = false
	if p.stream != _streams[id]:
		p.stream = _streams[id]
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


## A player with nothing on, or else the one that has been going longest.
func _free(pool: Array[AudioStreamPlayer]) -> AudioStreamPlayer:
	var best := pool[0]
	for p in pool:
		if not p.playing:
			best = p
			break
	pool.erase(best)
	pool.append(best)  # used last, so it's the last to be taken
	return best


func _event(e: Dictionary) -> void:
	var how: Array = Sounds.EVENTS.get(e.kind, [])
	if how.is_empty():
		return
	if how[0] != &"":
		_play(how[0])
	match e.kind:
		&"shark_appear":
			_play(StringName("arrive_%s" % e.type))
		&"stroke":  # harder strokes are louder and a bit higher
			_arm.volume_db = lerpf(-3.0, 3.0, float(e.effort))
			_arm.pitch_scale = lerpf(0.94, 1.12, float(e.effort))
			_arm.play()
		&"pickup":
			if e.item in [&"shell", &"nut"]:
				var now := Time.get_ticks_msec()
				_run = _run + 1 if now - _run_ms < SHELL_RUN else 0
				_run_ms = now
				if e.item == &"shell":
					_play(StringName("shell_%d" % mini(_run, Sounds.SHELL_STEPS - 1)))
				else:
					_play(&"nut", 0.0, pow(2.0, CLIMB[mini(_run, CLIMB.size() - 1)] / 12.0))
				Haptics.tap("light", minf(1.0, 0.4 + 0.07 * _run))
				return
			_play(e.item)
	_touch(how[1], how[2])


func _touch(kind: StringName, k: float) -> void:
	match kind:
		&"":
			pass
		&"success", &"warning":
			Haptics.notify(kind)
		&"buzz":
			Haptics.buzz(int(k))
		_:
			Haptics.tap(kind, k)


# --- Following the run -----------------------------------------------------------------------------------------

## Every frame the game runs. dt is real time; the sim may be in slow motion (Engine.time_scale), so the wind-up slows
## with it and still ends on the strike.
func step(dt: float, sim: RunSim, swimming: bool) -> void:
	var s: Dictionary = sim.shark
	var now: StringName = s.get("state", &"") if swimming and sim.mode == RunSim.Mode.SWIM else &""
	if now != _shark:
		_shark = now
		_wind.stop()
		_circle.stop()
		if Sounds.WINDUPS.has(now):
			_locked = false
			_wind.stream = _streams[Sounds.WINDUPS[now][0]]
			_wind.play()
			Haptics.prepare()
			Haptics.tap("soft", 0.6)
		elif now == &"tg_wide":
			_circle.play()
			Haptics.tap("soft", 0.6)
		elif now in Sounds.STRIKES:
			_play(&"strike")
			Haptics.tap("medium", 0.8)
	var winding := Sounds.WINDUPS.has(now)
	if winding:
		_wind.pitch_scale = maxf(0.05, Engine.time_scale)
		if not _locked and float(Sounds.WINDUPS[now][1]) - float(s.st) <= Tune.COMMIT:
			_locked = true  # turn now
			Haptics.tap("rigid", 1.0)
	var db := AudioServer.get_bus_volume_db(_soft_bus)
	AudioServer.set_bus_volume_db(_soft_bus, move_toward(db, -STEP_BACK if winding else 0.0, dt * (120.0 if winding else 30.0)))
	# Getting tired: once each time the stamina runs low.
	var free := sim.surf_t > 0.0 or sim.ride_t > 0.0
	if not swimming or sim.stamina > Hud.LOW + LOW_AGAIN:
		_low = false
	elif sim.stamina < Hud.LOW and not _low and not free and sim.mode == RunSim.Mode.SWIM:
		_low = true
		if not sim.winded:
			_play(&"low")
			Haptics.tap("soft", 0.8)
	var ride_now := swimming and sim.mode == RunSim.Mode.SWIM and sim.meg_ride_window()
	if ride_now and not _meg_now:
		_play(&"megnow")
		Haptics.tap("heavy")
	_meg_now = ride_now
	# Small waves on the sand while you rest.
	var ashore := sim.mode == RunSim.Mode.REST
	_sea.volume_db = move_toward(_sea.volume_db, 0.0 if ashore else -60.0, dt * 40.0)
	if ashore and not _sea.playing:
		_sea.play()
	elif not ashore and _sea.playing and _sea.volume_db <= -60.0:
		_sea.stop()


func set_paused(on: bool) -> void:
	for p: AudioStreamPlayer in _front + _soft + [_wind, _circle, _arm]:
		p.stream_paused = on


## A new run: nothing left over from the last one.
func reset() -> void:
	set_paused(false)
	for p: AudioStreamPlayer in _front + _soft + [_wind, _circle, _arm]:
		p.stop()
	_shark = &""
	_low = false
	_meg_now = false
	_run_ms = -99999


## Every button in the game clicks.
func _on_node(n: Node) -> void:
	if n is BaseButton:
		(n as BaseButton).pressed.connect(_on_button)


## Deferred: turning Sound on is then heard, turning it off isn't.
func _on_button() -> void:
	Haptics.select()
	_play.call_deferred(&"tap", 0.0, 1.0, true)
