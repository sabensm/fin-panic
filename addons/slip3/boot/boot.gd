class_name Slip3Boot
extends CanvasLayer
## The fast first launch screen (from Golf Gone Far 1.0.1 and Sorry, Mayor): the game's main scene is
## res://addons/slip3/boot/boot.tscn, a light loading screen that is on screen within a frame or two of launch.
##   1. Its first frame is the launch colour (and GameServices.BOOT_ART when set), the same as the iOS launch
##      screen, so Slip3Native's launch cover can go without a seam.
##   2. A progress bar and a tip fade in while the real main scene (GameServices.BOOT_MAIN) loads on a thread.
##   3. Main is added. It can build itself a step per frame and report progress, then say when its first screen is
##      drawn (below); otherwise the loading screen fades out once main has drawn two frames.
## The first launch of each app version shows GameServices.BOOT_FIRST_LAUNCH in place of a tip: on A12/A13 iPhones
## (XS, XR, 11, SE 2) Godot 4.7.2's baked shaders don't apply (they're baked for Apple GPU family 7), so that launch
## compiles every shader: ~20-30 s on an iPhone 11, then ~2-3 s. Remembered in user://boot_seen.txt (the version that
## last reached main). The version is application/config/version, which `./build.sh archive` keeps equal to the App
## Store version.
##
## In main's script, to build in steps and keep the screen up until the first screen is ready:
##   func _ready() -> void:
##       var boot := Slip3Boot.current      # null when main runs without it (a tool, the editor's Run Scene)
##       if boot: boot.hold()               # I'll call finish()
##       _build_world(); if boot: boot.progress(0.5)
##       await get_tree().process_frame     # one heavy step per frame keeps the bar moving
##       _build_hud();   if boot: boot.progress(1.0)
##       await RenderingServer.frame_post_draw
##       if boot: boot.finish()

const SEEN := "user://boot_seen.txt"
## Share of the bar for the threaded load of main; main's own progress(0..1) fills the rest.
const LOAD_SHARE := 0.2

## The loading screen while it is up, else null.
static var current: Slip3Boot = null

var _bg: ColorRect
var _ui: Control
var _bar_back: Panel
var _bar_fill: Panel
var _main_path := ""
var _loading := false
var _held := false
var _done := false
var _target := 0.0  # real progress 0..1
var _shown := 0.0
var _t := 0.0


func _ready() -> void:
	BootClock.mark("boot scene ready")
	current = self
	layer = 100
	_main_path = GameServices.BOOT_MAIN
	_bg = ColorRect.new()
	_bg.color = GameServices.BOOT_BG
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP  # nothing under it takes taps while loading
	add_child(_bg)
	var art: String = GameServices.BOOT_ART
	if not art.is_empty() and ResourceLoader.exists(art):
		var img := TextureRect.new()
		img.texture = load(art)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bg.add_child(img)
	_build_ui()
	ResourceLoader.load_threaded_request(_main_path, "", true)
	_loading = true
	for i in 2:  # drawn and presented: now the native launch cover can go
		await _frame()
	BootClock.mark("boot frame drawn")
	var native := Slip3.native()
	if native:
		native.call("hide_launch_cover", 0.15)
	create_tween().tween_property(_ui, "modulate:a", 1.0, 0.25)


func _exit_tree() -> void:
	if current == self:
		current = null


## Main: "I'll call finish() myself" (call it in main's _ready).
func hold() -> void:
	_held = true


## Main: share of its own build done, 0..1.
func progress(frac: float) -> void:
	_target = maxf(_target, LOAD_SHARE + (1.0 - LOAD_SHARE) * clampf(frac, 0.0, 1.0))


## Main: the first screen is drawn. Fade out and go.
func finish() -> void:
	if _done:
		return
	_done = true
	_target = 1.0
	if first_launch():
		var f := FileAccess.open(SEEN, FileAccess.WRITE)
		if f:
			f.store_string(version())
	BootClock.finish()
	var tw := create_tween()
	tw.tween_interval(0.12)  # let the bar reach the end
	tw.tween_property(_bg, "modulate:a", 0.0, GameServices.BOOT_FADE)
	tw.tween_callback(queue_free)


func _process(delta: float) -> void:
	_t += delta
	if _loading:
		var prog := []
		var st := ResourceLoader.load_threaded_get_status(_main_path, prog)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not prog.is_empty():
				_target = maxf(_target, LOAD_SHARE * float(prog[0]))
		elif st == ResourceLoader.THREAD_LOAD_LOADED:
			_loading = false
			_start_main(ResourceLoader.load_threaded_get(_main_path) as PackedScene)
		else:  # failed: a plain load, so the game still starts
			_loading = false
			push_error("boot: threaded load of %s failed (%d)" % [_main_path, st])
			_start_main(load(_main_path) as PackedScene)
	# Ease toward the real progress, and creep while a long step runs so it never looks stuck.
	_shown = move_toward(_shown, _target, delta * 1.6)
	if not _done and _shown >= _target - 0.001:
		_target = minf(_target + delta * 0.01, 0.97)
	if _bar_fill:
		_bar_fill.size.x = maxf(12.0, (_bar_back.size.x - 6.0) * _shown)
		var pulse := 0.85 + 0.15 * sin(_t * 6.0)
		_bar_fill.modulate = Color(pulse, pulse, pulse)


func _start_main(packed: PackedScene) -> void:
	BootClock.mark("main scene loaded (thread)")
	_target = maxf(_target, LOAD_SHARE)
	if packed == null:
		push_error("boot: %s did not load" % _main_path)
		finish()
		return
	var main := packed.instantiate()
	get_tree().root.add_child(main)  # main's _ready runs here and may hold()
	get_tree().current_scene = main
	BootClock.mark("main scene added")
	if _held:
		return
	for i in 2:
		await _frame()
	finish()


## A drawn frame; headless runs (tests) have no drawing, so a processed one.
func _frame() -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw


func _build_ui() -> void:
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.modulate.a = 0.0
	_bg.add_child(_ui)
	var w := 360.0
	var y := -150.0 - _safe_bottom()
	_bar_back = _panel(Color(0, 0, 0, 0.35), 9)
	_bar_back.anchor_left = 0.5
	_bar_back.anchor_right = 0.5
	_bar_back.anchor_top = 1.0
	_bar_back.anchor_bottom = 1.0
	_bar_back.offset_left = -w * 0.5
	_bar_back.offset_right = w * 0.5
	_bar_back.offset_top = y
	_bar_back.offset_bottom = y + 18
	_ui.add_child(_bar_back)
	_bar_fill = _panel(GameServices.BOOT_BAR, 9)
	_bar_fill.position = Vector2(3, 3)
	_bar_fill.size = Vector2(0, 12)
	_bar_back.add_child(_bar_fill)
	var tip := Label.new()
	tip.text = pick_line(first_launch(), GameServices.BOOT_FIRST_LAUNCH, GameServices.BOOT_TIPS, randi())
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_override("font", Slip3Ui.font(800))
	tip.add_theme_font_size_override("font_size", Slip3Ui.SMALL)
	tip.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	tip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	tip.add_theme_constant_override("outline_size", 8)
	tip.anchor_left = 0.0
	tip.anchor_right = 1.0
	tip.anchor_top = 1.0
	tip.anchor_bottom = 1.0
	tip.offset_left = 48
	tip.offset_right = -48
	tip.offset_top = y + 30
	tip.offset_bottom = y + 110
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(tip)


## The bottom inset (home indicator) in viewport units.
func _safe_bottom() -> float:
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if win.y <= 0 or safe.size.y <= 0:
		return 0.0
	return clampf((win.y - safe.end.y) * get_viewport().get_visible_rect().size.y / float(win.y), 0.0, 120.0)


func _panel(c: Color, r: int) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(r)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


## True until this app version has reached main once on this device.
static func first_launch() -> bool:
	if not FileAccess.file_exists(SEEN):
		return true
	return is_first_launch(FileAccess.get_file_as_string(SEEN), version())


## `seen` is the file's text (the version that last reached main).
static func is_first_launch(seen: String, ver: String) -> bool:
	return seen.strip_edges() != ver


## The line under the bar: the first-launch notice, else a tip, else nothing.
static func pick_line(first: bool, notice: String, tips: Array, roll: int) -> String:
	if first:
		return notice
	if tips.is_empty():
		return ""
	return str(tips[absi(roll) % tips.size()])
