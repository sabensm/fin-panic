extends Node
## Social clip recorder (from Golf Gone Far, made general). Read tools/capture/README.md.
## Scripted-scene runner (game-agnostic, debug builds only). Plays a scene file deterministically
## and saves every frame at the capture size (default 1080×1920, 9:16), one frame per 60 Hz tick.
## Run under Movie Maker with --fixed-fps 60 so the clock, physics and audio are exact
## (tools/capture/capture.sh does that and encodes the MP4).
##
## The game plugs in through an adapter script: tools/capture/adapter.gd (copy adapter.example.gd), or the
## `adapter_script` export on the runner scene. Without one the example adapter runs (title screen, taps).
##   const MODES := ["classic"]        modes the game has; a scene asking for another one fails
##   const SCREENS := ["play", "home"] screens a scene can start on
##   func skins() -> Array             skin ids a scene may name
##   func build(runner, vp)            put the game in the SubViewport (may await)
##   func begin(scene, skin)           start the scene on `skin` (may await)
##   func input(ev: Dictionary)        one scripted input ({"t": tick, "do": …})
##   func tick(t: int)                 called every tick before the game's own _process
##   func set_hud(on: bool)            show or hide the game's HUD
##   func state() -> Dictionary        end-of-scene state for the SCENE_END line and "expect" checks
##
## Scene file (JSON) — the generic keys; the adapter reads any others it needs:
##   id, skin (alias set), sets[] (replay once per skin: SKIN=<id> picks one), mode ("classic"),
##   screen, seed (alias gameplay_seed), inputs [{t, do, …}], hud, music, record_from, stop_tick,
##   size [w, h], covers {name: tick}, expect {key: value | [op, value]}.
## Generic inputs: {"do": "hud", "on": bool}, {"do": "music", "on": bool}, {"do": "xfade", "ticks": n}
## (cross-dissolve from the last frame). Everything else goes to the adapter.
##
## Env: SCENE=<id or res:// path>, SKIN=<id>, OUT=<dir>, CAPTURE=0 (preview only, no frames),
## FRAMES=jpg saves frames as quality-95 JPEG (several times faster than PNG at 1080×1920),
## FRAMES=movie keeps the Movie Maker picture and only writes cover stills,
## SEED / STOP_TICK / RECORD_FROM override the scene's (session captures: one seed, then a window of it),
## SAFE=1|0 (safe-zone overlay in the preview window; on by default when not writing a movie).
##
## A scene marks its best moment with {"t": n, "do": "payoff", "name": "…"} (or any input with a "payoff" key):
## the runner prints PAYOFF <tick> <name>, and tools/capture/master.sh and tools/edit/edit.py cut around it.
## Tool runs never write the save or send analytics (Slip3.tool_run), so `save_files` is only for a game
## that writes other user:// files while it plays.
##
## The SubViewport is 1080×1920 with a 720×1280 2D override, so 3D is full-bleed and the HUD
## lays out the way it does on the phone (canvas_items stretch).

const Rng := preload("res://tools/capture/rng.gd")

@export var adapter_script: Script
@export var scenes_dir := "res://tools/capture/scenes"
## user:// files the game writes while playing; backed up first and restored at the end.
@export var save_files: PackedStringArray = []
@export var music_bus := &"Music"

var scene: Dictionary
var skin := ""
var rng
var adapter: Node
var vp: SubViewport
var tick := 0
var record_from := 0
var stop_tick := 0
var out_dir := ""
var capturing := true
var saved := 0
var first_movie_frame := -1
var _inputs := {}   # tick -> Array of inputs
var _covers := {}   # tick -> cover name
var _frame_tick := -1
var _xfade: TextureRect
var _xfade_t := 0
var _xfade_n := 0
var _overlay: Control
var _done := false
var _started := false

func _env(k: String, d := "") -> String:
	var v := OS.get_environment(k)
	return v if v != "" else d

func _fail(msg: String) -> void:
	printerr("SCENE_ERROR ", msg)
	print("SCENE_ERROR ", msg)
	_restore_saves()
	get_tree().quit(2)

func _ready() -> void:
	if not OS.is_debug_build():
		_fail("scene mode is for debug builds only")
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var id := _env("SCENE")
	if id == "":
		_fail("set SCENE=<id> (a file in %s)" % scenes_dir)
		return
	var path := id if id.begins_with("res://") else "%s/%s.json" % [scenes_dir, id]
	if not FileAccess.file_exists(path):
		_fail("no scene file at " + path)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		_fail("%s is not a JSON object" % path)
		return
	scene = parsed
	scene["id"] = scene.get("id", path.get_file().get_basename())
	if adapter_script == null:
		var own := "res://tools/capture/adapter.gd"
		adapter_script = load(own if ResourceLoader.exists(own) else "res://tools/capture/adapter.example.gd")
	if adapter_script == null or not adapter_script.can_instantiate():
		_fail("adapter script failed to compile")
		return
	adapter = adapter_script.new()
	adapter.name = "Adapter"
	var err := _validate()
	if err != "":
		_fail(err)
		return
	_backup_saves()
	for k in [["SEED", "seed"], ["STOP_TICK", "stop_tick"], ["RECORD_FROM", "record_from"]]:
		if _env(k[0]) != "":
			scene[k[1]] = int(_env(k[0]))
	rng = Rng.new(int(scene.get("seed", scene.get("gameplay_seed", 0))))
	seed(rng.stream("cosmetic").randi())
	record_from = int(scene.get("record_from", 0))
	stop_tick = int(scene.stop_tick)
	for ev in scene.get("inputs", []):
		var t := int(ev.t)
		if not _inputs.has(t):
			_inputs[t] = []
		_inputs[t].append(ev)
	var covers: Dictionary = scene.get("covers", {})
	for name in covers:
		_covers[int(covers[name])] = name
	capturing = _env("CAPTURE", "1") != "0"
	out_dir = _env("OUT", ProjectSettings.globalize_path("res://tools/out/scenes/%s/%s" % [scene.id, skin]))
	if capturing:
		DirAccess.make_dir_recursive_absolute(out_dir + "/covers")
		for d in [out_dir, out_dir + "/covers"]:
			for f in DirAccess.get_files_at(d):
				if f.ends_with(".png") or f.ends_with(".jpg"):
					DirAccess.remove_absolute(d + "/" + f)
	_build_view()
	add_child(adapter)
	await adapter.build(self, vp)
	_mute_music(not bool(scene.get("music", true)))
	await adapter.begin(scene, skin)
	adapter.set_hud(bool(scene.get("hud", true)))
	RenderingServer.frame_post_draw.connect(_on_drawn)
	print("SCENE_START ", JSON.stringify({"scene": scene.id, "skin": skin, "ticks": stop_tick, "record_from": record_from,
		"size": [vp.size.x, vp.size.y], "out": out_dir if capturing else ""}))
	_started = true

func _validate() -> String:
	for k in ["stop_tick"]:
		if not scene.has(k):
			return "scene %s is missing \"%s\"" % [scene.id, k]
	var mode := str(scene.get("mode", "classic"))
	if not mode in adapter.MODES:
		return "mode \"%s\" isn't supported (this game has: %s)" % [mode, ", ".join(adapter.MODES)]
	var screen := str(scene.get("screen", adapter.SCREENS[0]))
	if not screen in adapter.SCREENS:
		return "screen \"%s\" isn't supported (use one of: %s)" % [screen, ", ".join(adapter.SCREENS)]
	var sets: Array = scene.get("sets", [])
	skin = _env("SKIN", _env("SET", str(scene.get("skin", scene.get("set", sets[0] if not sets.is_empty() else "")))))
	if not sets.is_empty() and not skin in sets:
		return "skin \"%s\" isn't in this scene's sets %s" % [skin, sets]
	if not skin in adapter.skins():
		return "unknown skin \"%s\"" % skin
	for ev in scene.get("inputs", []):
		if typeof(ev) != TYPE_DICTIONARY or not ev.has("t") or not ev.has("do"):
			return "every input needs \"t\" (tick) and \"do\": %s" % [ev]
	return ""

func _build_view() -> void:
	var size: Array = scene.get("size", [1080, 1920])
	var px := Vector2i(int(size[0]), int(size[1]))
	vp = SubViewport.new()
	vp.size = px
	vp.size_2d_override = Vector2(720, 1280)
	vp.size_2d_override_stretch = true
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.handle_input_locally = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var tr := TextureRect.new()
	tr.texture = vp.get_texture()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)
	var writing_movie := "--write-movie" in OS.get_cmdline_args()
	if _env("SAFE", "0" if writing_movie else "1") == "1":
		_overlay = SafeZones.new()
		_overlay.px = Vector2(px)
		_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_overlay)

func _ensure_xfade() -> void:
	if _xfade:
		return
	var layer := CanvasLayer.new()
	layer.layer = 120
	vp.add_child(layer)
	_xfade = TextureRect.new()
	_xfade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_xfade.stretch_mode = TextureRect.STRETCH_SCALE
	_xfade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_xfade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xfade.visible = false
	layer.add_child(_xfade)

func _process(_d: float) -> void:
	if not _started or _done:
		return
	if tick >= stop_tick:
		_finish()
		return
	for ev in _inputs.get(tick, []):
		_apply(ev)
	adapter.tick(tick)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if tick >= record_from - 2 else SubViewport.UPDATE_DISABLED
	if _xfade and _xfade.visible:
		_xfade_t += 1
		var k := float(_xfade_t) / _xfade_n
		_xfade.modulate.a = 1.0 - smoothstep(0.0, 1.0, k)
		_xfade.visible = k < 1.0
	_frame_tick = tick
	tick += 1

func _apply(ev: Dictionary) -> void:
	if ev.has("payoff") and str(ev.do) != "payoff":
		print("PAYOFF %d %s" % [tick, str(ev.payoff)])
	match str(ev.do):
		"payoff":
			print("PAYOFF %d %s" % [tick, str(ev.get("name", "payoff"))])
		"hud":
			adapter.set_hud(bool(ev.get("on", true)))
		"music":
			_mute_music(not bool(ev.get("on", true)))
		"xfade":
			var last := vp.get_texture().get_image()
			if last == null:
				return
			_ensure_xfade()
			_xfade.texture = ImageTexture.create_from_image(last)
			_xfade.modulate.a = 1.0
			_xfade.visible = true
			_xfade_t = 0
			_xfade_n = maxi(1, int(ev.get("ticks", 18)))
		_:
			adapter.input(ev)

func _mute_music(mute: bool) -> void:
	var i := AudioServer.get_bus_index(music_bus)
	if i >= 0:
		AudioServer.set_bus_mute(i, mute)

func _on_drawn() -> void:
	if _done or _frame_tick < record_from or _frame_tick >= stop_tick:
		return
	if first_movie_frame < 0:
		first_movie_frame = Engine.get_frames_drawn()
	if not capturing:
		_frame_tick = -1
		return
	var movie := _env("FRAMES") == "movie"
	var want_cover := _covers.has(_frame_tick)
	if not movie or want_cover:
		var img := vp.get_texture().get_image()
		if img != null:
			if not movie:
				if _env("FRAMES") == "jpg":
					img.save_jpg("%s/%05d.jpg" % [out_dir, saved], 0.95)
				else:
					img.save_png("%s/%05d.png" % [out_dir, saved])
			if want_cover:
				img.save_png("%s/covers/%s.png" % [out_dir, _covers[_frame_tick]])
	saved += 1
	_frame_tick = -1

func _finish() -> void:
	_done = true
	var st: Dictionary = adapter.state()
	var checks := _checks(st)
	var meta := {"scene": scene.id, "skin": skin, "fps": 60, "size": [vp.size.x, vp.size.y], "frames": saved,
		"record_from": record_from, "stop_tick": stop_tick, "first_movie_frame": first_movie_frame,
		"covers": scene.get("covers", {}), "end": st, "checks": checks}
	if capturing:
		var f := FileAccess.open(out_dir + "/scene.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(meta, "  "))
		f.close()
	print("SCENE_END ", JSON.stringify(st))
	for c in checks:
		print("SCENE_CHECK ", "PASS " if c.ok else "FAIL ", c.what)
	_restore_saves()
	get_tree().quit(0 if checks.all(func(c): return c.ok) else 1)

func _checks(st: Dictionary) -> Array:
	var out := []
	var exp: Dictionary = scene.get("expect", {})
	for k in exp:
		var want = exp[k]
		var got = st.get(k)
		var op := "=="
		if typeof(want) == TYPE_ARRAY:
			op = want[0]
			want = want[1]
		var ok := false
		match op:
			"==": ok = got == want
			">=": ok = got != null and float(got) >= float(want)
			"<=": ok = got != null and float(got) <= float(want)
			">": ok = got != null and float(got) > float(want)
			"<": ok = got != null and float(got) < float(want)
		out.append({"ok": ok, "what": "%s %s %s (got %s)" % [k, op, want, got]})
	return out

func _backup_saves() -> void:
	for f in save_files:
		var p := ProjectSettings.globalize_path(f)
		var bak := p + ".scenebak"
		if FileAccess.file_exists(bak):
			DirAccess.copy_absolute(bak, p)
		elif FileAccess.file_exists(p):
			DirAccess.copy_absolute(p, bak)
		else:
			FileAccess.open(bak + ".none", FileAccess.WRITE).close()

func _restore_saves() -> void:
	for f in save_files:
		var p := ProjectSettings.globalize_path(f)
		var bak := p + ".scenebak"
		if FileAccess.file_exists(bak):
			DirAccess.copy_absolute(bak, p)
			DirAccess.remove_absolute(bak)
		elif FileAccess.file_exists(bak + ".none"):
			DirAccess.remove_absolute(p)
			DirAccess.remove_absolute(bak + ".none")

class SafeZones extends Control:
	var px := Vector2(1080, 1920)
	var zones := {}
	func _ready() -> void:
		zones = JSON.parse_string(FileAccess.get_file_as_string("res://tools/capture/safe_zones.json")).zones
		resized.connect(queue_redraw)
	func _draw() -> void:
		var k := minf(size.x / px.x, size.y / px.y)
		var o := (size - px * k) / 2
		var font := get_theme_default_font()
		var row := 0
		for name in zones:
			var z: Dictionary = zones[name]
			var c := Color(z.color)
			var r := Rect2(o + Vector2(z.left, z.top) * k, (px - Vector2(z.left + z.right, z.top + z.bottom)) * k)
			draw_rect(r, c, false, 2.0)
			draw_string(font, r.position + Vector2(6, 16 + row * 16), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, c)
			row += 1
