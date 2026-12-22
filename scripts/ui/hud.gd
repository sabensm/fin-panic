class_name Hud
extends Control
## Everything drawn over the water: distance, stamina, pickups held, shark banners and tips, the off-screen shark
## marker, hints, and the title, pause and results screens. Reads the sim and the view; changes neither.
## Lays out from the viewport size (720 wide base, any height).

signal retry_pressed
signal resume_pressed
signal quit_pressed
signal pause_pressed
signal feel_changed
signal shop_pressed

const INK := Color("13324a")
const BEST_NEAR := 60.0  ## m before their record when the HUD starts counting down to it
const SHARK_COLORS := {
	&"great_white": Color("6f8ca6"), &"hammerhead": Color("3a9ba6"), &"tiger": Color("ee8b2c"), &"bull": Color("a0525d"),
}

var sim: RunSim
var view: OceanView
var show_title := true
var _thumb: Thumb
var _thumb_on := false
var _pause_head: Label
var _quit: Button
var _sliders: Array[Callable] = []  ## refresh each tuning slider
var _bar_t := 0.0  ## the stamina bar glows after a perfect dodge
var first_run := true

var _dist: Label
var _best: Label
var _banner: Label
var _tip: Label
var _center: Label
var _hint: Label
var _next: Label
var _title: Control
var _over: Control
var _pause: Control
var _pause_btn: Button
var _banner_t := 0.0
var _center_t := 0.0
var _hint_t := 0.0
var _tips_seen := {}  ## water dangers already explained this session
var _pops: Array[Dictionary] = []
var _over_dist: Label
var _over_head: Label
var _over_by: Label
var _over_best: Label
var _over_stats: Label
var _sound_btn: Button
var _title_best: Label
var _shells: PanelContainer  ## top right: this run's shells, or on the title what there is to spend
var _shells_n := -1
var _shells_pop := 0.0
var _shop_btn: Button
var _goals_box: PanelContainer  ## shown while resting
var _goals_list: GoalList
var _toast: PanelContainer
var _toast_words: Label
var _toast_pay: Label
var _toasts: Array[Dictionary] = []
var _toast_t := 0.0
var _over_shells: Label
var _over_goals: GoalList
var _over_want: Label
var _over_bar: ProgressBar
var _top := 0.0  ## safe-area top inset


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dist = _label("0 m", 76, Color.WHITE, 14)
	_best = _label("", 26, Color("fff3b0"), 8)
	_banner = _label("", 44, Color.WHITE, 12)
	_tip = _label("", 28, Color.WHITE, 9)
	_center = _label("", 60, Color("ffd23f"), 14)
	_hint = _label("", 32, Color.WHITE, 10)
	_next = _label("", 26, Color.WHITE, 8)
	_warm_type()
	for l in [_banner, _tip, _hint, _next]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pause_btn = Button.new()
	_pause_btn.text = "II"
	_pause_btn.add_theme_font_override("font", Slip3Ui.font(900))
	_pause_btn.add_theme_font_size_override("font_size", 34)
	_pause_btn.add_theme_stylebox_override("normal", Slip3Ui.box(Color(0.05, 0.2, 0.3, 0.45), 40, false))
	_pause_btn.add_theme_stylebox_override("hover", Slip3Ui.box(Color(0.05, 0.2, 0.3, 0.55), 40, false))
	_pause_btn.add_theme_stylebox_override("pressed", Slip3Ui.box(Color(0.05, 0.2, 0.3, 0.7), 40, false))
	_pause_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.custom_minimum_size = Vector2(88, 88)
	_pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	add_child(_pause_btn)
	_build_goals()
	_build_title()
	_build_over()
	_build_pause()
	resized.connect(_layout)
	_layout()


func _label(text: String, size: int, c: Color, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = Slip3Ui.font(900)
	ls.font_size = size
	ls.font_color = c
	ls.outline_size = outline
	ls.outline_color = INK
	ls.shadow_size = 0
	l.label_settings = ls
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _layout() -> void:
	var s := size
	var ios := DisplayServer.get_display_safe_area()
	var screen := DisplayServer.screen_get_size()
	_top = 0.0
	if screen.y > 0 and ios.position.y > 0:
		_top = float(ios.position.y) / float(screen.y) * s.y
	_top = maxf(_top, 18.0)
	_dist.position = Vector2(0, _top + 4.0)
	_dist.size = Vector2(s.x, 90)
	_best.position = Vector2(0, _top + 86.0)
	_best.size = Vector2(s.x, 34)
	_banner.position = Vector2(30, _top + 290.0)
	_banner.size = Vector2(s.x - 60, 60)
	_tip.position = Vector2(50, _top + 350.0)
	_tip.size = Vector2(s.x - 100, 80)
	_center.position = Vector2(0, s.y * 0.36)
	_center.size = Vector2(s.x, 80)
	_hint.position = Vector2(40, s.y * 0.78)
	_hint.size = Vector2(s.x - 80, 110)
	_next.position = Vector2(40, s.y * 0.66)
	_next.size = Vector2(s.x - 80, 50)
	_pause_btn.position = Vector2(22, _top + 10.0)
	_place_corner()
	_place_goals()
	for c in [_title, _over, _pause]:
		c.size = s


func _place_corner() -> void:
	if _toast == null:  # still being built
		return
	_shop_btn.position = Vector2(size.x - _shop_btn.size.x - 22.0, _top + 10.0)
	_shells.position = Vector2(size.x - _shells.size.x - 22.0, _top + (112.0 if _shop_btn.visible else 18.0))
	_shells.pivot_offset = _shells.size * 0.5
	_toast.position = Vector2((size.x - _toast.size.x) * 0.5, _top + 176.0)


func _place_goals() -> void:
	var wide := minf(size.x - 60.0, 640.0)
	_goals_box.custom_minimum_size.x = wide
	_goals_box.position = Vector2((size.x - wide) * 0.5, size.y - _goals_box.size.y - 44.0)
	_hint.position.y = minf(size.y * 0.78, _goals_box.position.y - 116.0)
	_next.position.y = minf(size.y * 0.66, _hint.position.y - 200.0)


# --- Shells and goals ------------------------------------------------------------------------------------------

func _build_goals() -> void:
	_shells = Wardrobe.make_pill()
	_shells.resized.connect(_place_corner)
	add_child(_shells)
	_shop_btn = Slip3Ui.button("WARDROBE", Color("7b4fd6"), 28, 210)
	_shop_btn.pressed.connect(func() -> void: shop_pressed.emit())
	add_child(_shop_btn)
	_goals_box = PanelContainer.new()
	var st := Slip3Ui.box(Color(0.05, 0.2, 0.3, 0.78), 34, false)
	st.set_content_margin_all(22)
	_goals_box.add_theme_stylebox_override("panel", st)
	_goals_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goals_list = GoalList.new(true)
	_goals_box.add_child(_goals_list)
	_goals_box.resized.connect(_place_goals)
	add_child(_goals_box)
	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override("panel", Slip3Ui.box(Color("2fc97e"), 30, true))
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.resized.connect(_place_corner)
	var h := Slip3Ui.hbox(10)
	_toast.add_child(h)
	_toast_words = Slip3Ui.label("", 28, Color.WHITE)
	_toast_words.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	h.add_child(_toast_words)
	_toast_pay = Slip3Ui.label("", 30, Color("fff3b0"))
	h.add_child(_toast_pay)
	h.add_child(ShellIcon.new(32.0))
	_toast.modulate.a = 0.0
	add_child(_toast)


func show_goals(goals: Array[Dictionary]) -> void:
	_goals_list.show_goals(goals)
	_goals_box.reset_size()


## A goal was just finished: a green banner under the stamina bar, one at a time.
func goal_done(g: Dictionary) -> void:
	_toasts.append(g)


func _step_goals(dt: float) -> void:
	_goals_box.visible = sim.mode == RunSim.Mode.REST and not _over.visible and not _pause.visible
	_shop_btn.visible = show_title and not _pause.visible
	for box: Control in [_goals_box, _over.get_child(1)]:  # wrapped text starts out tall: settle to what it needs
		if box.is_visible_in_tree() and box.size.y > box.get_combined_minimum_size().y + 1.0:
			box.reset_size()
	_shells.visible = not _over.visible
	var n := Shop.wallet() if show_title else sim.shells
	if n != _shells_n:
		if n > _shells_n and _shells_n >= 0 and not show_title:
			_shells_pop = 1.0
		_shells_n = n
		(_shells.get_meta("label") as Label).text = Slip3Ui.fmt_int(n)
		_shells.reset_size()
	_place_corner()
	_shells_pop = maxf(0.0, _shells_pop - dt * 5.0)
	_shells.scale = Vector2.ONE * (1.0 + 0.18 * _shells_pop)
	_toast_t = maxf(0.0, _toast_t - dt)
	if _toast_t <= 0.0 and not _toasts.is_empty() and not _over.visible:
		var g: Dictionary = _toasts.pop_front()
		_toast_words.text = Goals.text(g)
		_toast_pay.text = "+%d" % int(g.pay)
		_toast.reset_size()
		_toast_t = 2.4
		Sound.play(&"best", -6.0, 1.15)
		Haptics.notify("success")
	_toast.modulate.a = clampf(minf(_toast_t / 0.3, (2.4 - _toast_t) / 0.15), 0.0, 1.0)


# --- Screens ---------------------------------------------------------------------------------------------------

func _build_title() -> void:
	_title = Control.new()
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	box.offset_top = 126
	box.offset_bottom = 520
	box.add_theme_constant_override("separation", -34)  # the swimmer's face is just below
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(box)
	var t1 := _label("FIN", 150, Color.WHITE, 26)
	var t2 := _label("PANIC!", 130, Color("ffd23f"), 26)
	t2.rotation_degrees = -4.0
	t2.pivot_offset = Vector2(360, 70)
	var tag := _label("How far can you swim before\nthe shark gets you?", 30, Color.WHITE, 10)
	_title_best = _label("", 30, Color("fff3b0"), 9)
	for l in [t1, t2, tag, _title_best]:
		l.get_parent().remove_child(l)
		box.add_child(l)
	var gap := Control.new()
	gap.custom_minimum_size.y = 64
	box.add_child(gap)
	box.move_child(gap, 2)


func _build_over() -> void:
	_over = Control.new()
	_over.visible = false
	add_child(_over)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.12, 0.2, 0.45)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.add_child(shade)
	var card := Slip3Ui.card(Color("fff6e6"), 44)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.custom_minimum_size = Vector2(620, 0)
	_over.add_child(card)
	var v := Slip3Ui.vbox(10)
	card.add_child(v)
	_over_head = Slip3Ui.label("GULP!", 84, Color("ef476f"))
	_over_by = Slip3Ui.label("", 28, Color("8d86a3"))
	_over_dist = Slip3Ui.label("0 m", 110, INK)
	_over_best = Slip3Ui.label("", 32, Color("e09f00"))
	_over_stats = Slip3Ui.label("", 26, Color("8d86a3"))
	var retry := Slip3Ui.button("SWIM AGAIN", Color("ff6b4a"), 48, 500)
	retry.custom_minimum_size.y = 120
	retry.pressed.connect(func() -> void: retry_pressed.emit())
	var earned := Slip3Ui.hbox(10)
	earned.alignment = BoxContainer.ALIGNMENT_CENTER
	earned.add_child(ShellIcon.new(48.0))
	_over_shells = Slip3Ui.label("+0", 46, INK)
	earned.add_child(_over_shells)
	_over_goals = GoalList.new(false)
	_over_want = Slip3Ui.label("", 26, Color("7b4fd6"))
	_over_bar = ProgressBar.new()
	_over_bar.show_percentage = false
	_over_bar.custom_minimum_size.y = 16
	_over_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for st: Array in [["background", Color("e6dccb")], ["fill", Color("7b4fd6")]]:
		var b := StyleBoxFlat.new()
		b.bg_color = st[1]
		b.set_corner_radius_all(8)
		_over_bar.add_theme_stylebox_override(st[0], b)
	var shop := Slip3Ui.button("WARDROBE", Color("7b4fd6"), 32, 500)
	shop.pressed.connect(func() -> void: shop_pressed.emit())
	for c in [_over_head, _over_by, _over_dist, _over_best, _over_stats, earned, _over_goals, Slip3Ui.spacer(2), _over_want, _over_bar, Slip3Ui.spacer(4), retry, shop]:
		v.add_child(c)
	card.resized.connect(func() -> void: card.position = (size - card.size) * 0.5)


func _build_pause() -> void:
	_pause = Control.new()
	_pause.visible = false
	add_child(_pause)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.12, 0.2, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(shade)
	var card := Slip3Ui.card(Color("fff6e6"), 44)
	card.custom_minimum_size = Vector2(540, 0)
	_pause.add_child(card)
	var v := Slip3Ui.vbox(16)
	card.add_child(v)
	_pause_head = Slip3Ui.label("PAUSED", 64, INK)
	v.add_child(_pause_head)
	var resume := Slip3Ui.button("RESUME", Color("2fc97e"), 40, 420)
	resume.pressed.connect(func() -> void: resume_pressed.emit())
	v.add_child(resume)
	v.add_child(Slip3Ui.label("Hold to swim, point any way.\nPush further to sprint, lift to float.", 24, Color("8d86a3")))
	if OS.is_debug_build():
		_add_slider(v, "Turning", "feel_turn")
		_add_slider(v, "Sensitivity", "feel_sens")
		_add_slider(v, "Glide", "feel_glide")
	_sound_btn = Slip3Ui.button("", Color("8d86a3"), 30, 420)
	_sound_btn.pressed.connect(func() -> void:
		Sound.set_sfx(not bool(Save.setting("sfx")))
		_refresh_pause())
	v.add_child(_sound_btn)
	_quit = Slip3Ui.button("BACK TO THE BEACH", Color("ef476f"), 30, 420)
	_quit.pressed.connect(func() -> void: quit_pressed.emit())
	v.add_child(_quit)
	card.resized.connect(func() -> void: card.position = (size - card.size) * 0.5)


func _refresh_pause() -> void:
	for refresh in _sliders:
		refresh.call()
	_sound_btn.text = "SOUND: ON" if bool(Save.setting("sfx")) else "SOUND: OFF"


## A tuning slider, 50% to 200% of the number in Tune (debug builds: Mike tunes the feel on his phone).
func _add_slider(to: Control, text: String, key: String) -> void:
	var row := Slip3Ui.hbox(14)
	var name_l := Slip3Ui.label(text, 26, INK, HORIZONTAL_ALIGNMENT_LEFT)
	name_l.custom_minimum_size.x = 150
	var bar := HSlider.new()
	bar.min_value = 0.5
	bar.max_value = 2.0
	bar.step = 0.05
	bar.custom_minimum_size = Vector2(230, 64)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := Slip3Ui.box(Color("d9d2e3"), 8, false)
	track.content_margin_top = 8
	track.content_margin_bottom = 8
	var fill := Slip3Ui.box(Color("3a86ff"), 8, false)
	bar.add_theme_stylebox_override("slider", track)
	bar.add_theme_stylebox_override("grabber_area", fill)
	bar.add_theme_stylebox_override("grabber_area_highlight", fill)
	var knob := GradientTexture2D.new()
	knob.width = 48
	knob.height = 48
	knob.fill = GradientTexture2D.FILL_RADIAL
	knob.fill_from = Vector2(0.5, 0.5)
	knob.fill_to = Vector2(1.0, 0.5)
	knob.gradient = Gradient.new()
	knob.gradient.offsets = PackedFloat32Array([0.0, 0.88, 0.96])
	knob.gradient.colors = PackedColorArray([INK, INK, Color(INK, 0.0)])
	for icon: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		bar.add_theme_icon_override(icon, knob)
	var num := Slip3Ui.label("100%", 26, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	num.custom_minimum_size.x = 84
	bar.value_changed.connect(func(x: float) -> void:
		num.text = "%d%%" % roundi(x * 100.0)
		if not is_equal_approx(x, float(Save.setting(key))):
			Save.set_setting(key, x)
			feel_changed.emit())
	_sliders.append(func() -> void: bar.value = float(Save.setting(key)))
	for c in [name_l, bar, num]:
		row.add_child(c)
	to.add_child(row)


## The thumb's stick, drawn round it while they swim.
func show_thumb(thumb: Thumb, on: bool) -> void:
	_thumb = thumb
	_thumb_on = on and thumb.down


func set_paused(on: bool, from_title := false) -> void:
	_refresh_pause()
	_pause_head.text = "SETTINGS" if from_title else "PAUSED"
	_quit.visible = not from_title
	_pause.visible = on


## `earned`: shells from this run, goals included. `goals`: how the three stood at the end.
func show_over(by: StringName, new_best: bool, best: float, earned: int, goals: Array[Dictionary]) -> void:
	_toasts.clear()
	_toast_t = 0.0
	_over_shells.text = "+%s" % Slip3Ui.fmt_int(earned)
	_over_goals.show_goals(goals)
	var want := Shop.saving_for()
	_over_want.visible = want != &""
	_over_bar.visible = want != &""
	if want != &"":
		var left := Shop.price(want) - Shop.wallet()
		var item := tr(Cosmetics.ITEMS[want].name)
		_over_want.text = tr("%s: %s more shells") % [item, Slip3Ui.fmt_int(left)] if left > 0 else tr("%s: you can get it now!") % item
		_over_bar.max_value = Shop.price(want)
		_over_bar.value = Shop.wallet()
	_over.visible = true
	_over_head.text = ["GULP!", "CHOMP!", "NOM!", "SNACK TIME!"][randi() % 4]
	var nm: String = Tune.SHARKS.get(by, {}).get("name", "A shark")
	_over_by.text = "The %s got you" % nm
	_over_dist.text = "%s m" % Slip3Ui.fmt_int(int(sim.dist))
	_over_best.text = "NEW BEST!" if new_best else "Best %s m" % Slip3Ui.fmt_int(int(best))
	_over_stats.text = "%d island%s · %d perfect dodge%s" % [sim.islands_reached, "" if sim.islands_reached == 1 else "s",
		sim.perfects, "" if sim.perfects == 1 else "s"]
	var card: Control = _over.get_child(1)
	card.reset_size()
	card.scale = Vector2(0.6, 0.6)
	card.pivot_offset = card.size * 0.5
	var tw := create_tween()
	tw.tween_property(card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Every letter of the big outlined sizes, drawn once almost invisibly at the start: cutting them the moment a shark's name
## first comes up costs frames.
func _warm_type() -> void:
	var made: Array[Label] = []
	for like: Label in [_dist, _banner, _tip, _center, _hint, _next]:
		var l := _label("ABCDEFGHIJKLMNOPQRSTUVWXYZ\nabcdefghijklmnopqrstuvwxyz\n0123456789 !?.,:'·+-", like.label_settings.font_size, Color.WHITE, like.label_settings.outline_size)
		l.modulate.a = 0.012
		made.append(l)
	for i in 3:
		await get_tree().process_frame
	for l in made:
		l.queue_free()


func hide_over() -> void:
	_over.visible = false


func reset(s: RunSim, v: OceanView, title: bool) -> void:
	sim = s
	view = v
	show_title = title
	_banner_t = 0.0
	_center_t = 0.0
	_pops.clear()
	_toasts.clear()
	_toast_t = 0.0
	_shells_n = -1
	_over.visible = false
	_pause.visible = false
	_title.visible = title
	_title_best.text = "Best: %s m" % Slip3Ui.fmt_int(int(s.best)) if s.best > 0.0 else ""
	if s.mode == RunSim.Mode.REST:
		hint(_go_words(), 999.0)


func _go_words() -> String:
	return "Hold to swim!"


# --- Messages --------------------------------------------------------------------------------------------------

func banner(text: String, tip: String, c: Color) -> void:
	_banner.text = text
	_banner.label_settings.font_color = c
	_tip.text = tip
	_banner_t = 3.2


func center(text: String, seconds := 1.4, c := Color("ffd23f")) -> void:
	_center.text = text
	_center.label_settings.font_color = c
	_center_t = seconds
	_center.pivot_offset = Vector2(size.x * 0.5, 40)
	_center.scale = Vector2(1.4, 1.4)
	create_tween().tween_property(_center, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)


func hint(text: String, seconds := 3.0) -> void:
	_hint.text = text
	_hint_t = seconds


func pop(text: String, at: Vector2, c: Color) -> void:
	_pops.append({"text": text, "at": at, "t": 0.0, "c": c})


func on_event(e: Dictionary) -> void:
	match e.kind:
		&"shark_appear":
			var info: Dictionary = Tune.SHARKS[e.type]
			banner("%s!" % String(info.name).to_upper(), info.tip if (e.first or first_run) else "", SHARK_COLORS[e.type].lightened(0.3))
		&"shark_gives_up":
			pop("Safe!", Vector2(sim.pos), Color("2fc97e"))
		&"island":
			hint("Rest as long as you like.\n" + _go_words(), 999.0)
		&"push_off":
			_hint_t = 0.0
			_next.text = ""
			if first_run and sim.islands_reached == 0:
				hint("Point any way, even back\nPush further to sprint · Lift to float", 5.0)
		&"next_shark":
			var nm: String = Tune.SHARKS[e.type].name
			_next.text = "Next up: %s" % nm
		&"new_best":
			center("NEW BEST!", 1.6)
		&"pickup":
			var words := {&"coconut": "+STAMINA", &"tube": "INNER TUBE!", &"ink": "INK CLOUD!", &"surfboard": "SURF'S UP!"}
			if e.item in [&"nut", &"shell"]:
				return
			pop(words.get(e.item, ""), Vector2(e.x, e.y), Color("ffe066"))
		&"close_call":
			center(["CLOSE CALL!", "PHEW!", "TOO CLOSE!", "WHOA!"][randi() % 4], 0.9, Color("ffd23f"))
		&"perfect":
			center("PERFECT!", 0.9, Color("ffd23f"))
			pop(tr("+%d shells") % Tune.PERFECT_SHELLS, Vector2(e.x, e.y), Color("ffb3c1"))
			_bar_t = 0.6
			_first_tip(&"perfect", "Near miss! That gives you stamina back.")
		&"too_tired":
			pop("Too tired!", Vector2(e.x, e.y), Color("ff6b4a"))
		&"tell":
			if first_run and sim.perfects == 0:
				hint("Turn hard when the red lane locks!", 1.6)
		&"tube_pop":
			center("SAVED BY THE TUBE!", 1.3, Color("ff8c42"))
		&"sting":
			pop("Ouch! Jelly!", Vector2(e.x, e.y), Color("ff8fd8"))
		&"bonk":
			pop("BONK!", Vector2(e.x, e.y), Color("ffb703"))
		&"tired":
			hint("Out of breath! Find an island or a coconut!", 3.0)
		&"meg_tell":
			center("THE SEA IS DIPPING...", 1.8, Color("90e0ef"))
		&"meg_wave":
			center("MEGALODON WAVE!", 1.2, Color("90e0ef"))
		&"ride":
			center("WAVE RIDER!", 1.6, Color("2fc97e"))
		&"swamped":
			center("SWAMPED!", 1.2, Color("90e0ef"))
		&"boat_horn":
			_first_tip(&"boat", "Boat! Swim behind it, or sprint past first!")
		&"boat_hit":
			center("WHAM!", 1.0, Color("ff8c42"))
		&"boat_shark":
			pop("BOAT BONK!", Vector2(e.x, e.y), Color("2fc97e"))
		&"rope_bump":
			_first_tip(&"rope", "Buoy line! Swim through a gap!")
		&"net_caught":
			pop("NET!", Vector2(e.x, e.y), Color("d4a373"))
			_first_tip(&"net", "Caught! Push hard to tear free!")
		&"net_free":
			pop("Free!", Vector2(e.x, e.y), Color("2fc97e"))
		&"shark_netted":
			pop("Shark in the net!", Vector2(e.x, e.y), Color("2fc97e"))
		&"spin_out":
			center("WHIRLPOOL!", 1.0, Color("90e0ef"))
		&"shark_spun":
			pop("Dizzy shark!", Vector2(e.x, e.y), Color("2fc97e"))


## A short how-to the first time each new water danger shows up in a run.
func _first_tip(key: StringName, text: String) -> void:
	if _tips_seen.has(key):
		return
	_tips_seen[key] = true
	hint(text, 2.6)


# --- Frame -----------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if sim == null:
		return
	_dist.text = "%s m" % Slip3Ui.fmt_int(int(sim.dist))
	_dist.modulate.a = 1.0 - 0.45 * clampf((sim.dist - sim.pos.y - 1.0) / 3.0, 0.0, 1.0)  # turned back: it isn't counting
	_dist.visible = not show_title
	var to_best := sim.best - sim.dist
	if sim.best <= 0.0 or sim.passed_best:
		_best.text = ""
	elif to_best < BEST_NEAR and sim.dist > 0.0:  # it's coming: count down to the gold line
		_best.text = tr("BEST IN %s m") % Slip3Ui.fmt_int(ceili(to_best))
	else:
		_best.text = tr("BEST %s m") % Slip3Ui.fmt_int(int(sim.best))
	_step_goals(dt)
	_best.visible = not show_title
	_pause_btn.visible = not _over.visible
	_banner_t = maxf(0.0, _banner_t - dt)
	_banner.modulate.a = clampf(_banner_t / 0.4, 0.0, 1.0)
	_tip.modulate.a = _banner.modulate.a
	_center_t = maxf(0.0, _center_t - dt)
	_bar_t = maxf(0.0, _bar_t - dt)
	_center.modulate.a = clampf(_center_t / 0.3, 0.0, 1.0)
	_hint_t = maxf(0.0, _hint_t - dt)
	_hint.modulate.a = clampf(_hint_t / 0.4, 0.0, 1.0) * (0.75 + 0.25 * sin(Time.get_ticks_msec() / 160.0))
	_next.visible = sim.mode == RunSim.Mode.REST and not show_title and _next.text != ""
	if sim.meg_ride_window() and sim.mode == RunSim.Mode.SWIM:
		_center.text = "SPRINT NOW!"
		_center.label_settings.font_color = Color("2fc97e")
		_center_t = 0.3
	for p in _pops.duplicate():
		p.t = float(p.t) + dt
		if p.t > 1.1:
			_pops.erase(p)
	queue_redraw()


func _draw() -> void:
	if sim == null or view == null:
		return
	var font := Slip3Ui.font(900)
	if not show_title and not _over.visible:
		_draw_stamina(font)
		_draw_island_marker(font)
		_draw_shark_marker()
		_draw_boat_markers()
	if _thumb_on and not _over.visible and not _pause.visible:
		_draw_thumb()
	for p in _pops:
		var sp := view.screen_of(Vector2(p.at), 1.0) + Vector2(0, -60.0 - float(p.t) * 70.0)
		var a := clampf(1.3 - float(p.t), 0.0, 1.0)
		var txt := String(p.text)
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		draw_string_outline(font, sp - Vector2(w * 0.5, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 16, Color(INK, a))
		draw_string(font, sp - Vector2(w * 0.5, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(p.c, a))
	if sim.mode == RunSim.Mode.REST and (show_title or _hint_t > 0.0):
		_draw_touch_hint()


func _draw_stamina(font: Font) -> void:
	var w := minf(size.x - 220.0, 440.0)
	var r := Rect2(Vector2((size.x - w) * 0.5, _top + 128.0), Vector2(w, 30))
	var k := clampf(sim.stamina, 0.0, 1.0)
	draw_rect(r.grow(5), Color(INK, 0.75), true)
	draw_rect(r, Color(1, 1, 1, 0.18), true)
	var c := Color("2fc97e").lerp(Color("ffd23f"), clampf(1.0 - k * 2.0, 0.0, 1.0))
	if k < 0.25:
		c = Color("ff6b4a")
	var free := sim.surf_t > 0.0 or sim.ride_t > 0.0
	if free:
		c = Color("4cc9f0")
	if k > 0.0:
		draw_rect(Rect2(r.position, Vector2(r.size.x * k, r.size.y)), c, true)
	if _bar_t > 0.0:  # a perfect dodge just filled it
		draw_rect(r.grow(5.0 + 5.0 * _bar_t), Color("ffd23f", minf(1.0, _bar_t * 2.5)), false, 6.0)
	if sim.is_tired() and fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25:
		draw_rect(r.grow(5), Color("ff6b4a"), false, 4.0)
	var label := "TIRED!" if sim.is_tired() else ("SURFING" if sim.surf_t > 0.0 else ("RIDING" if sim.ride_t > 0.0 else "STAMINA"))
	var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2(r.position.x + (r.size.x - lw) * 0.5, r.position.y + 23), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(INK, 0.85))
	# Held pickups to the right of the bar.
	var x := r.end.x + 30.0
	var cy := r.get_center().y
	if sim.has_tube:
		draw_arc(Vector2(x, cy), 18.0, 0, TAU, 24, Color("ff6b35"), 10.0)
		draw_arc(Vector2(x, cy), 18.0, 0, TAU, 24, Color(INK, 0.6), 2.0)
	if sim.ink_active():
		draw_circle(Vector2(r.position.x - 30.0, cy), 16.0, Color("3b3f8f"))


func _draw_shark_marker() -> void:
	var s := sim.shark
	if s.is_empty() or s.state == &"rise" and float(s.fin) < 0.1:
		return
	var p: Vector2 = s.pos
	var warn := float(s.get("warn", 0.0))
	if view.on_screen(p):
		if warn > 0.0:
			_draw_bang(view.screen_of(p, 1.2) + Vector2(0, -70), warn)
		return
	var sp := view.screen_of(p)
	var c: Color = SHARK_COLORS.get(s.type, Color.WHITE)
	if warn > 0.0:
		c = Color("ff3b30") if fmod(Time.get_ticks_msec() / 1000.0, 0.2) < 0.1 else Color("ffb703")
	var rect := Rect2(Vector2.ZERO, size).grow(-56.0)
	var centre := size * 0.5
	var d := sp - centre
	if view.cam.is_position_behind(view.w(p)):
		d = Vector2(d.x, absf(d.y) + 1.0)
	var k := 1e9
	if d.x != 0.0:
		k = minf(k, absf((rect.size.x * 0.5) / d.x))
	if d.y != 0.0:
		k = minf(k, absf((rect.size.y * 0.5) / d.y))
	var at := centre + d * k
	var dir := d.normalized()
	var pulse := 1.0 + 0.12 * sin(Time.get_ticks_msec() / 90.0)
	draw_circle(at, 38.0 * pulse, Color(INK, 0.8))
	draw_circle(at, 32.0 * pulse, c)
	# A little fin in the bubble, and an arrow pointing at the shark.
	draw_colored_polygon(PackedVector2Array([at + Vector2(-14, 12), at + Vector2(10, 12), at + Vector2(2, -18)]), Color.WHITE)
	var tip := at + dir * 54.0 * pulse
	var side := Vector2(-dir.y, dir.x) * 14.0
	draw_colored_polygon(PackedVector2Array([tip, at + dir * 36.0 + side, at + dir * 36.0 - side]), c)


## A boat on its way but off the side of the screen: an orange "!" bubble at that edge, at the row it'll cross.
func _draw_boat_markers() -> void:
	for it in sim.items:
		if it.kind != &"boat" or not it.state in [&"tell", &"go"]:
			continue
		var p := Vector2(it.x, it.y)
		var row := view.screen_of(Vector2(0.0, it.y))
		if row.y < _top + 180.0 or row.y > size.y:
			continue
		var sp := view.screen_of(p)
		if sp.x > 40.0 and sp.x < size.x - 40.0:
			continue
		var dir := float(it.dir)
		var at := Vector2(56.0 if dir > 0.0 else size.x - 56.0, row.y)
		var k := 0.4 + 0.6 * clampf(float(it.st) / maxf(float(it.wait), 0.01), 0.0, 1.0) if it.state == &"tell" else 1.0
		var c := Color("ff8c1a") if fmod(Time.get_ticks_msec() / 1000.0, 0.24) < 0.12 or k < 0.9 else Color("ff3b30")
		_draw_bang_c(at, k, c)
		var tip := at + Vector2(dir * 58.0, 0)
		draw_colored_polygon(PackedVector2Array([tip, at + Vector2(dir * 38.0, -14), at + Vector2(dir * 38.0, 14)]), c)


## The next island is usually past the top of the screen: a sand bubble on the top edge says which way and how far.
func _draw_island_marker(font: Font) -> void:
	if sim.mode != RunSim.Mode.SWIM:
		return
	var isl := sim.next_island()
	if isl.is_empty():
		return
	var p := Vector2(isl.x, isl.y)
	var sp := view.screen_of(p)
	var top := _top + 200.0
	if sp.y > top + 40.0:
		return
	var x := clampf(sp.x, 70.0, size.x - 70.0)
	var at := Vector2(x, top)
	var meters := int(maxf(0.0, float(isl.y) - float(isl.r) - sim.pos.y))
	draw_circle(at, 40.0, Color(INK, 0.75))
	draw_circle(at, 34.0, Color("e2b35f"))
	# A tiny palm.
	draw_line(at + Vector2(0, 16), at + Vector2(2, -6), Color("7a4a24"), 5.0)
	for a in [-2.6, -1.9, -1.2, -0.5]:
		draw_line(at + Vector2(2, -6), at + Vector2(2, -6) + Vector2(cos(a), sin(a)) * 16.0, Color("2b9348"), 5.0)
	var tip := at + Vector2(0, -52)
	draw_colored_polygon(PackedVector2Array([tip, at + Vector2(-13, -38), at + Vector2(13, -38)]), Color("e2b35f"))
	var txt := "%d m" % meters
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	draw_string_outline(font, at + Vector2(-w * 0.5, 70), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 10, INK)
	draw_string(font, at + Vector2(-w * 0.5, 70), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)


## A red "!" bubble over a shark that's winding up its move; it pops in and beats faster toward the strike.
func _draw_bang(at: Vector2, k: float) -> void:
	_draw_bang_c(at, k, Color("ff3b30"))


func _draw_bang_c(at: Vector2, k: float, c: Color) -> void:
	var pop := minf(1.0, k * 4.0)
	var r := (26.0 + 6.0 * sin(Time.get_ticks_msec() / lerpf(70.0, 35.0, k))) * pop
	draw_circle(at, r + 6.0, INK)
	draw_circle(at, r, c)
	var font := Slip3Ui.font(900)
	var fs := int(40.0 * pop)
	if fs > 4:
		var wdt := font.get_string_size("!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, at + Vector2(-wdt * 0.5, fs * 0.36), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


## A soft ripple where the thumb could go.
func _draw_touch_hint() -> void:
	var at := Vector2(size.x * 0.5, minf(size.y * 0.7, _hint.position.y - 70.0))
	for i in 2:
		var t := fmod(Time.get_ticks_msec() / 1400.0 + i * 0.5, 1.0)
		draw_arc(at, 26.0 + 60.0 * t, 0.0, TAU, 40, Color(1, 1, 1, 0.8 * (1.0 - t)), 8.0, true)
	draw_circle(at, 22.0, Color(1, 1, 1, 0.9))


## The stick: where the thumb landed, which way it points and how hard. The ring round the thumb is wide enough to see.
func _draw_thumb() -> void:
	var k := _thumb.effort()
	var c := Color.WHITE.lerp(Color("ff8c42"), k)
	if sim.is_tired():
		c = Color("ff6b4a")
	draw_circle(_thumb.origin, 14.0, Color(1, 1, 1, 0.35))
	draw_line(_thumb.origin, _thumb.at, Color(c, 0.35), 10.0, true)
	draw_arc(_thumb.at, 74.0 + 14.0 * k, 0.0, TAU, 48, Color(c, 0.55), 7.0 + 5.0 * k, true)
