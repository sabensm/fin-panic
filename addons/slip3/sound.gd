extends Node
## Sound (autoload): short effects and one music loop, on their own buses ("Sfx", "Music", made if missing), with
## the player's settings (setting "sfx" / "music") and the polite iOS rule: music stays quiet while another app
## (podcasts, Spotify) is playing, checked at launch and on every return to the app.
##
##   Sound.register(&"hit", preload("res://assets/audio/hit.wav"))        # a file
##   Sound.register(&"coin", func() -> AudioStream: return Sound.tone(880, 0.08))  # made in code, on a worker
##   Sound.play(&"hit", -3.0, randf_range(0.95, 1.05))
##   Sound.music(preload("res://assets/audio/theme.ogg"))
## Streams made in code are built on WorkerThreadPool so launch isn't held up; play() of one not yet built is skipped.

const VOICES := 12  ## effects that can play at once (the oldest is cut)

var _streams := {}  ## name -> AudioStream (null while being built)
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _other_audio := false
var _mutex := Mutex.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Sfx", "Music"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	_check_other_audio()
	apply_settings()


## After the player flips a sound setting.
func apply_settings() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Sfx"), not bool(Save.setting("sfx")))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), not bool(Save.setting("music")) or _other_audio)


func set_sfx(on: bool) -> void:
	Save.set_setting("sfx", on)
	apply_settings()
	Analytics.track(&"setting_changed", {"key": "sfx", "on": on})


func set_music(on: bool) -> void:
	Save.set_setting("music", on)
	apply_settings()
	Analytics.track(&"setting_changed", {"key": "music", "on": on})


## A stream, or a Callable returning one (built on a worker thread).
func register(sound: StringName, source: Variant) -> void:
	if source is AudioStream:
		_streams[sound] = source
	elif source is Callable:
		_streams[sound] = null
		var make: Callable = source
		WorkerThreadPool.add_task(func() -> void:
			var s: Variant = make.call()
			_mutex.lock()
			_streams[sound] = s
			_mutex.unlock())


func play(sound: StringName, volume_db := 0.0, pitch := 1.0) -> void:
	_mutex.lock()
	var s: Variant = _streams.get(sound)
	_mutex.unlock()
	if not s is AudioStream:
		return
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


func music(stream: AudioStream, volume_db := -6.0) -> void:
	if _music.stream == stream and _music.playing:
		return
	_music.stream = stream
	_music.volume_db = volume_db
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	_music.play()


func stop_music() -> void:
	_music.stop()


## A short sine blip with a fast attack and an exponential fade: a stand-in until real sounds are in.
static func tone(hz: float, seconds: float, volume := 0.5, mix_rate := 44100) -> AudioStreamWAV:
	var n := int(seconds * mix_rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / mix_rate
		var env := minf(t / 0.004, 1.0) * exp(-5.0 * t / seconds)
		data.encode_s16(i * 2, int(clampf(sin(TAU * hz * t) * env * volume, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = mix_rate
	w.data = data
	return w


func _check_other_audio() -> void:
	var n := Slip3.native()
	_other_audio = n != null and bool(n.call("is_other_audio_playing"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_check_other_audio()
		apply_settings()
