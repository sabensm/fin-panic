extends Node
## Captures the real game for the App Store: the game's main scene runs in a SubViewport at a device's exact
## pixel size, with that device's safe-area insets pinned, so a Mac capture looks like the phone. Run it in a
## window (it needs the GPU) through tools/store/run.sh. A tool run never writes the save or sends analytics.
##
## JOB=shot    one PNG per time in TIMES (seconds after the game is ready), named NAME[_n]
## JOB=survey  a JPG every EVERY frames for DUR seconds: scrub through to pick moments for shots and takes
## JOB=take    every frame for DUR seconds + take.json (cut by reel.gd); run with MOVIE=... to record sound
## Settings (environment): DEV (StoreDevices.DEVICES, default iphone69), NAME, TIMES ("2" or "1.5,4,8"),
##   EVERY (15), DUR (8), SCENE (default GameServices.BOOT_MAIN).
## Game hooks: tools/store/hooks.gd (copy hooks.example.gd) sets each capture up: open a screen, seed a save,
##   start an autoplay. Without it the game runs from its first screen.
## Output: tools/store/out/<screens|surveys|takes>/<DEV>/... (git-ignored). LOCALE=de runs the game in German and
## writes under tools/store/out/de/.

const HOOKS := "res://tools/store/hooks.gd"

var vp: SubViewport
var main: Node
var hooks: Object
var dev := ""
var job := ""
var name_ := ""
var out_dir := ""
var _first := -1
var _saved := 0
var _rows: Array = []


func _ready() -> void:
	StoreDevices.apply_locale()
	dev = StoreDevices.env("DEV", "iphone69")
	job = StoreDevices.env("JOB", "shot")
	name_ = StoreDevices.env("NAME", "shot" if job == "shot" else job)
	if not StoreDevices.DEVICES.has(dev):
		push_warning("WARN_STORE unknown DEV %s, using iphone69" % dev)
		dev = "iphone69"
	var px: Vector2i = StoreDevices.device(dev)["px"]
	var view := StoreDevices.view_size(px, StoreDevices.base_view())
	Slip3SafeArea.pinned_insets = StoreDevices.insets(dev, view)
	vp = SubViewport.new()
	vp.size = px
	vp.size_2d_override = Vector2i(view.round())
	vp.size_2d_override_stretch = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var preview := TextureRect.new()  # what the window shows while it works
	preview.texture = vp.get_texture()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(preview)
	var scene := load(StoreDevices.env("SCENE", GameServices.BOOT_MAIN)) as PackedScene
	if scene == null:
		push_error("WARN_STORE no main scene")
		get_tree().quit(1)
		return
	main = scene.instantiate()
	vp.add_child(main)
	if ResourceLoader.exists(HOOKS):
		hooks = (load(HOOKS) as Script).new()
	await _call("prepare", [main, name_])
	await _until_ready()
	match job:
		"survey":
			await _survey()
		"take":
			await _take()
		_:
			await _shots()
	get_tree().quit()


## Calls a hook when hooks.gd has it (it may await).
func _call(method: String, args: Array) -> Variant:
	if hooks != null and hooks.has_method(method):
		return await hooks.callv(method, args)
	return null


## Waits until the hook says the scene is ready (at most 20 s), or one second without a hook.
func _until_ready() -> void:
	if hooks == null or not hooks.has_method("is_ready"):
		await wait(1.0)
		return
	var t := 0.0
	while t < 20.0 and not bool(hooks.call("is_ready", main)):
		await get_tree().process_frame
		t += 1.0 / StoreDevices.FPS
	if t >= 20.0:
		push_warning("WARN_STORE is_ready never answered true")


## Waits `secs` of game time (frames at --fixed-fps 30, so captures repeat exactly).
func wait(secs: float) -> void:
	for i in int(ceil(secs * StoreDevices.FPS)):
		await get_tree().process_frame


func dir_for(kind: String) -> String:
	var d := "%s/%s/%s" % [StoreDevices.out_root(), kind, dev]
	if kind != "screens":
		d += "/" + name_
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))
	return d


func _image() -> Image:
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)  # Apple refuses screenshots with alpha
	return img


func _shots() -> void:
	out_dir = dir_for("screens")
	var times := StoreDevices.env("TIMES", "2").split(",", false)
	var done := 0.0
	for i in times.size():
		var t := float(times[i])
		await wait(maxf(t - done, 0.0))
		done = maxf(t, done)
		await _call("before_shot", [main, i])
		var file := name_ if times.size() == 1 else "%s_%d" % [name_, i + 1]
		var img: Image = await _image()
		img.save_png("%s/%s.png" % [out_dir, file])
		print("SAVED %s/%s.png" % [out_dir, file])


func _survey() -> void:
	out_dir = dir_for("surveys")
	var every := int(StoreDevices.env("EVERY", "15"))
	var frames := int(float(StoreDevices.env("DUR", "8")) * StoreDevices.FPS)
	var rows: Array = []
	for f in frames:
		if f % every == 0:
			var img: Image = await _image()
			img.resize(int(img.get_width() / 3.0), int(img.get_height() / 3.0))
			img.save_jpg("%s/%04d.jpg" % [out_dir, f], 0.8)
			rows.append("%04d  %.2fs  %s" % [f, f / StoreDevices.FPS, str(await _call("label", [main]))])
		else:
			await get_tree().process_frame
	var file := FileAccess.open(out_dir + "/survey.txt", FileAccess.WRITE)
	file.store_string("\n".join(rows) + "\n")
	print("SAVED %s (%d frames)" % [out_dir, rows.size()])


func _take() -> void:
	out_dir = dir_for("takes")
	var frames := int(float(StoreDevices.env("DUR", "8")) * StoreDevices.FPS)
	var music := AudioServer.get_bus_index(&"Music")
	if music >= 0:
		AudioServer.set_bus_mute(music, true)  # the reel lays one music bed over every cut
	RenderingServer.frame_post_draw.connect(_on_drawn)
	await _call("take_start", [main])
	while _saved < frames:
		await get_tree().process_frame
	RenderingServer.frame_post_draw.disconnect(_on_drawn)
	var f := FileAccess.open(out_dir + "/take.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"dev": dev, "name": name_, "fps": StoreDevices.FPS,
		"first_movie_frame": _first, "frames": _saved, "rows": _rows}, "\t"))
	print("TAKE_DONE %s (%d frames)" % [out_dir, _saved])


func _on_drawn() -> void:
	if _first < 0:
		_first = Engine.get_frames_drawn()
	vp.get_texture().get_image().save_jpg("%s/%04d.jpg" % [out_dir, _saved], 0.92)
	if _saved % 15 == 0 and hooks != null and hooks.has_method("label"):
		_rows.append([_saved, str(hooks.call("label", main))])
	_saved += 1
