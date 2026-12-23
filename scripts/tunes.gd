class_name Tunes
extends Node
## Plays the songs (scripts/songs.gd) and follows the run. Three layers of one tune run in step and fade: `isle` at rest,
## `swim` in open water, `chase` on top while a shark is about. Rules (docs/audio/): the music never stops or dips for a
## wind-up, strike or dodge (Mike, 2026-12-22), only when you're caught; a new swim carries on from the next section.
## Its own players on the kit's "Music" bus, so the music setting and staying quiet under another app's audio still work.
##
## Godot 4.7 docs, read 2026-12-22 (docs.godotengine.org/en/4.7/classes/): AudioStreamSynchronized starts its streams
## together, volume per stream; AudioStreamOggVorbis.beat_count sets where it loops; AudioStreamPlayer.play(from) starts
## part-way, and setting `stream` stops it. They don't say whether a layer's volume may change while it plays: seen
## to work in a recording of the game (tools/music/record_take.sh).

const VOLUME := -5.5  ## dB: about 6 LU under the effects
const TURN := 90.0  ## s of a song before random moves on (at the next swim, never mid-run)
const LAND_AFTER := 0.35  ## s from touching sand to the island's music
const GULP := Finale.GULP + 0.1  ## s of silence after a bite, until the swimmer has gone down
const TAG := 3.1  ## s of the caught ending before the quiet results music
const NONE := {"isle": 0.0, "swim": 0.0, "chase": 0.0}

var song := {}
var _tune := AudioStreamPlayer.new()
var _stings: Array[AudioStreamPlayer] = []
var _next_sting := 0
var _sync: AudioStreamSynchronized
var _sting := {}  ## name -> stream
var _level := NONE.duplicate()
var _goal := NONE.duplicate()
var _fade := 0.05  ## s for a layer to come or go
var _later: Array[Dictionary] = []  ## {t, do}: what happens in a moment
var _loading: StringName = &""
var _heard := 0.0
var _section := 0
var _lands := 0
var _paused := false
var _choice: StringName = &""
var _fresh := true  ## the next swim starts the tune from a section (from the beach), rather than carrying on


func _ready() -> void:
	_tune.bus = &"Music"
	_tune.volume_db = VOLUME
	add_child(_tune)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"Music"
		p.volume_db = VOLUME
		add_child(p)
		_stings.append(p)
	choose()


## What the player picked: "random", a song, or off.
static func choice() -> StringName:
	return StringName(str(Save.setting("song"))) if bool(Save.setting("music")) else Songs.OFF


static func set_choice(id: StringName) -> void:
	Sound.set_music(id != Songs.OFF)
	if id != Songs.OFF:
		Save.set_setting("song", String(id))
		Analytics.track(&"song_picked", {"song": String(id)})


## After the player changed it, or at the start.
func choose() -> void:
	var was := _choice
	_choice = choice()
	var forced := StringName(Slip3.arg("--song"))  # debug: -- --song=surf, or off
	if not Songs.get_song(forced).is_empty() or forced == Songs.OFF:
		_choice = forced
	if _choice == was:
		return
	if _choice == Songs.OFF:
		_tune.stop()
		for p in _stings:
			p.stop()
	elif _choice != Songs.RANDOM or song.is_empty():
		_load(Songs.pick(_choice, StringName(str(Save.setting("song_last"))), randi()))
	elif not _tune.playing:
		_play_from(0.0)


func _load(id: StringName) -> void:
	if id == song.get("id", &""):
		if not _tune.playing:
			_play_from(0.0)
		return
	_loading = id
	for n in Songs.LAYERS + Songs.STINGS:
		ResourceLoader.load_threaded_request(Songs.DIR % [id, n])


func _loaded() -> bool:
	for n in Songs.LAYERS + Songs.STINGS:
		if ResourceLoader.load_threaded_get_status(Songs.DIR % [_loading, n]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
	return true


func _take() -> void:
	song = Songs.get_song(_loading)
	_sync = AudioStreamSynchronized.new()
	_sync.stream_count = Songs.LAYERS.size()
	for i in Songs.LAYERS.size():
		var s := ResourceLoader.load_threaded_get(Songs.DIR % [_loading, Songs.LAYERS[i]]) as AudioStreamOggVorbis
		s.bpm = song.bpm
		s.beat_count = Songs.BARS * 4
		s.loop = true
		_sync.set_sync_stream(i, s)
	for n in Songs.STINGS:
		_sting[n] = ResourceLoader.load_threaded_get(Songs.DIR % [_loading, n])
	Save.set_setting("song_last", String(_loading))
	_loading = &""
	_heard = 0.0
	_section = 0
	_lands = 0
	_push_levels()
	_tune.stream = _sync
	if _choice != Songs.OFF:
		_tune.play()


# --- The run ---------------------------------------------------------------------------------------------------

## On the beach: a new game, or back from a swim.
func home() -> void:
	_later.clear()
	_fresh = true
	_section = 0
	_to({"isle": 1.0}, 0.4)


## The first touch: the pick-up into the dive.
func opening() -> void:
	_later.clear()
	_to({}, 0.06)
	_play_sting("pickup")


## "Swim again": the quiet music stays until they push off. The place for a random song to change.
func again() -> void:
	_fresh = true
	_section = (_section + Songs.SECTION) % Songs.BARS
	if _choice == Songs.RANDOM and _heard > TURN and _loading == &"" and not song.is_empty():
		_load(Songs.pick(_choice, song.id, randi()))


func on_event(e: Dictionary) -> void:
	match e.kind:
		&"push_off":
			_later.clear()
			if _fresh:  # off the beach: the downbeat lands on the splash, shark or not
				_fresh = false
				for p in _stings:
					p.stop()
				_to({"swim": 1.0, "chase": 1.0}, 0.004)
				_play_from(_section * _bar())
			else:
				_to({"swim": 1.0}, 0.2)
		&"shark_appear":
			_after(_to_beat(), func() -> void: _to({"swim": 1.0, "chase": 1.0}, 0.03))
		&"perfect":
			_play_sting("perfect")  # over the tune, which plays on
		&"island":
			_later.clear()
			_fresh = false
			_to({}, 0.1)
			_play_sting("land")
			_after(LAND_AFTER, func() -> void:
				_to({"isle": 1.0}, 0.02)
				if not song.is_empty():
					_play_from(int(song.land[_lands % song.land.size()]) * _bar())
				_lands += 1)
		&"caught":
			_later.clear()
			_to({}, 0.02)
			_after(GULP, func() -> void: _play_sting("caught"))
			_after(GULP + TAG, func() -> void:
				_to({"isle": 0.6}, 0.6)
				_play_from(0.0))


## They touched to skip the ending: its music comes now.
func skip_gulp() -> void:
	if _later.size() == 2:  # the sting hasn't played yet
		var by := float(_later[0].t)
		for l in _later:
			l.t -= by


## The pause card: the same tune at rest, so a song can be tried there.
func set_paused(on: bool) -> void:
	_paused = on


## Every frame, in real seconds (a perfect dodge slows the game down, never the music).
func step(dt: float) -> void:
	if _loading != &"" and _loaded():
		_take()
	if _choice == Songs.OFF or song.is_empty():
		return
	_heard += dt
	if not _paused:
		var due := _later.filter(func(l: Dictionary) -> bool: return l.t <= dt)
		_later = _later.filter(func(l: Dictionary) -> bool: return l.t > dt)
		for l in _later:
			l.t -= dt
		for l: Dictionary in due:
			(l.do as Callable).call()
	var goal: Dictionary = {"isle": 0.8, "swim": 0.0, "chase": 0.0} if _paused else _goal
	var moved := false
	for n: String in goal:
		var to := move_toward(float(_level[n]), float(goal[n]), dt / (0.25 if _paused else maxf(_fade, 0.001)))
		moved = moved or to != _level[n]
		_level[n] = to
	if moved:
		_push_levels()


func _to(goal: Dictionary, fade: float) -> void:
	_goal = NONE.duplicate()
	_goal.merge(goal, true)
	_fade = fade


func _push_levels() -> void:
	if _sync:
		for i in Songs.LAYERS.size():
			_sync.set_sync_stream_volume(i, linear_to_db(maxf(float(_level[Songs.LAYERS[i]]), 0.00001)))


func _play_from(at: float) -> void:
	if song.is_empty() or _choice == Songs.OFF:
		return
	_level = _goal.duplicate()
	_push_levels()
	_tune.play(at)


func _play_sting(n: String) -> void:
	if _choice == Songs.OFF or not _sting.has(n):
		return
	var p := _stings[_next_sting]
	_next_sting = (_next_sting + 1) % _stings.size()
	p.stream = _sting[n]
	p.play()


func _after(t: float, what: Callable) -> void:
	_later.append({"t": t, "do": what})


func _bar() -> float:
	return Songs.bar_s(song) if not song.is_empty() else 2.0


## Seconds to the next beat, so the shark's layer comes in on it.
func _to_beat() -> float:
	var beat := _bar() / 4.0
	var left := beat - fmod(_tune.get_playback_position() + AudioServer.get_time_since_last_mix(), beat)
	return 0.0 if left > beat * 0.85 else left
