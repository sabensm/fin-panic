class_name Hud
extends Control
## Everything drawn over the water: one cream float across the top (pause, distance, shells, the stamina bar under it), one
## message slot below it, the off-screen shark and boat markers, the low-stamina arc, and the title, rest, pause and results
## screens. Reads the sim and the view; changes neither.
## Mid-swim rules (Mike, 2026-12-22): one message at a time, only in the slot (say()), and nothing below the swimmer.
## Lays out from the viewport size (720 wide base, any height).

signal retry_pressed
signal resume_pressed
signal quit_pressed
signal pause_pressed
signal feel_changed
signal song_changed
signal shop_pressed
signal double_pressed  ## watch an ad for the run's shells again

const LOGO := preload("res://assets/ui/brand/logo.png")
const LOGO_TALL := 330.0  ## on a tall phone; less on short screens, to keep off the swimmer's face
const INK := Color("13324a")
const CREAM := Color("fff6e6")
const GREEN := Color("2fc97e")
const GOLD := Color("ffc52e")
const ORANGE := Color("ff8f3a")
const BEST_NEAR := 60.0  ## m before their record when the HUD starts counting down to it
const LOW := 0.35  ## stamina below this: the bar turns orange and the arc shows beside the swimmer
const FLOAT_H := 88.0
const BEST_W := 300.0
const SLOT_Y := 142.0  ## below the safe area: the message slot, the island tag and what they're holding
const TAP_GUARD := 0.25  ## s the results ignore taps: a panicky one from the chase mustn't start a new swim
const GOT_YOU := {
	&"great_white": {"text": "The Great White got you"},  # i18n
	&"hammerhead": {"text": "The Hammerhead got you"},  # i18n
	&"tiger": {"text": "The Tiger Shark got you"},  # i18n
	&"bull": {"text": "The Bull Shark got you"},  # i18n
	&"": {"text": "A shark got you"},  # i18n
}
enum Say { PRAISE, NEWS, DANGER }  ## what may push what out of the message slot
const LOOKS := {&"plain": CREAM, &"gold": GOLD, &"green": GREEN}
## A few words for the first meeting mid-chase; the island card has the whole how-to (Tune.SHARKS).
const SHARK_SHORT := {
	&"great_white": {"tip": "Swerve when its fin sinks"},  # i18n
	&"hammerhead": {"tip": "Slip behind its head"},  # i18n
	&"tiger": {"tip": "It gets ahead, then charges"},  # i18n
	&"bull": {"tip": "It rams junk at you"},  # i18n
}
const SHARK_COLORS := {
	&"great_white": Color("6f8ca6"), &"hammerhead": Color("3a9ba6"), &"tiger": Color("ee8b2c"), &"bull": Color("a0525d"),
}

var sim: RunSim
var view: OceanView
var show_title := true
var _thumb: Thumb
var _thumb_on := false
var _pause_head: Label
var _pause_card: PanelContainer
var _pause_how: Label
var _resume: Button
var _quit: Button
var _switches: Array[Callable] = []  ## refresh each on/off button
var _bar_t := 0.0  ## the stamina bar glows after a perfect dodge
var _hurt_t := 0.0  ## ...and flashes red after a boat takes a chunk out of it
var first_run := true

var _dist: Label
var _hint: Label  ## on the beach and the islands only
var _msg: PanelContainer  ## the message slot
var _msg_look := StyleBoxFlat.new()
var _msg_pic: TextureRect
var _msg_head: Label
var _msg_sub: Label
var _msg_pay: HBoxContainer
var _msg_now := {}
var _msg_t := 0.0  ## s it has been up
var _msg_wait: Array[Dictionary] = []
var _tells := 0  ## times this run they were told when to turn
var _next_row: Control  ## who's next, on the island card
var _next_pic: TextureRect
var _next_head: Label
var _next_tip: Label
var _tube: StringName = &"tube_orange"  ## the one they wear
var _boxes := {}
var _fill := StyleBoxFlat.new()
var _beat := 0.0  ## how far the "!" badge's pulse has got
var _beat_ms := 0
var _arc_a := 0.0  ## how much of the low-stamina arc shows
var _arc_side := -1.0
var _arc_wait := 0.0
var _bottom := 0.0  ## safe-area bottom inset
var _title: Control
var _over: Control
var _pause: Control
var _pause_btn: Button
var _hint_t := 0.0
var _tips_seen := {}  ## water dangers already explained this session
var _pops: Array[Dictionary] = []
var _over_dist: Label
var _sheet: PanelContainer
var _sheet_look: StyleBoxFlat
var _sheet_t := 0.0  ## s since the results came up
var _retry: Button
var _over_shop: Button
var _over_new: PanelContainer
var _over_head: Label
var _over_by: Label
var _over_best: Label
var _title_best: Label
var _title_pill: PanelContainer
var _title_box: VBoxContainer
var _logo: TextureRect
var _shells: PanelContainer  ## top right: this run's shells, or on the title what there is to spend
var _shells_n := -1
var _shells_pop := 0.0
var _shop_btn: Button
var _goals_box: PanelContainer  ## shown while resting
var _goals_list: GoalList
var _over_shells: Label
var _over_goals: GoalList
var _double: Button  ## "watch an ad" for the shells again
var _double_words: Label
var _double_shell: ShellIcon
var _earned := 0
var _top := 0.0  ## safe-area top inset


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_fill.set_corner_radius_all(17)
	_dist = Faces.set_on(_label("", 60, INK, 0), Faces.head())
	_dist.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_hint = _label("", 46, Color.WHITE, 13)
	_hint.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_msg()
	_warm_type()
	_pause_btn = Button.new()  # its picture is drawn in _draw: bars on the float, a gear on the title
	for st: String in ["normal", "hover", "pressed", "focus"]:
		_pause_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.size = Vector2(FLOAT_H, FLOAT_H)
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
	var i := Slip3SafeArea.insets(get_viewport())
	_top = maxf(i.y, 18.0)
	_bottom = maxf(i.w, 44.0)
	var f := _float()
	_dist.position = f.position + Vector2(170, 0)
	_dist.size = f.size - Vector2(340, 0)
	_dist.pivot_offset = _dist.size * 0.5
	_hint.size = Vector2(size.x - 80, 60)
	_pause_btn.position = f.position
	_place_msg()
	_place_corner()
	_place_goals()
	for c in [_title, _over, _pause]:
		c.size = size
	_title_box.offset_top = _top + 74.0  # clear of the gear and the shells
	_logo.custom_minimum_size.y = clampf(size.y * 0.20 + 18.0, 265.0, LOGO_TALL)
	_place_sheet()
	_place_pause()


## The cream float across the top.
func _float() -> Rect2:
	var w := minf(size.x - 44.0, 676.0)
	return Rect2((size.x - w) * 0.5, _top + 4.0, w, FLOAT_H)


func _place_msg() -> void:
	_msg.position = Vector2((size.x - _msg.size.x) * 0.5, _top + SLOT_Y)
	_msg.pivot_offset = Vector2(_msg.size.x * 0.5, 0)


func _place_corner() -> void:
	if _shop_btn == null:  # still being built
		return
	var f := _float()
	_shop_btn.position = Vector2(f.end.x - _shop_btn.size.x, _goals_box.position.y - _shop_btn.size.y - 18.0)
	_shells.position = Vector2(f.end.x - _shells.size.x - (0.0 if show_title else 12.0), f.get_center().y - _shells.size.y * 0.5)
	_shells.pivot_offset = _shells.size * 0.5


func _place_goals() -> void:
	var wide := minf(size.x - 56.0, 664.0)
	_goals_box.custom_minimum_size.x = wide
	_goals_box.position = Vector2((size.x - wide) * 0.5, size.y - _goals_box.size.y - _bottom)
	_hint.position = Vector2(40, _goals_box.position.y - 78.0)


# --- The message slot --------------------------------------------------------------------------------------------

func _build_msg() -> void:
	_msg = PanelContainer.new()
	_msg_look = Slip3Ui.box(CREAM, 40, true)
	_msg_look.content_margin_top = 10
	_msg_look.content_margin_bottom = 12
	_msg_look.content_margin_left = 30
	_msg_look.content_margin_right = 30
	_msg.add_theme_stylebox_override("panel", _msg_look)
	_msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_msg.visible = false
	var h := Slip3Ui.hbox(14)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_msg.add_child(h)
	_msg_pic = UiBits.picture(84.0)
	h.add_child(_msg_pic)
	var v := Slip3Ui.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	_msg_head = Faces.set_on(Slip3Ui.label("", 34, INK), Faces.head())
	_msg_sub = Slip3Ui.label("", 26, Color(INK, 0.85))
	for l: Label in [_msg_head, _msg_sub]:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # say() gets it translated
		v.add_child(l)
	_msg_pay = Slip3Ui.hbox(4)
	_msg_pay.add_child(Faces.set_on(Slip3Ui.label("", 32, INK), Faces.head()))
	_msg_pay.add_child(ShellIcon.new(44.0))
	h.add_child(_msg_pay)
	_msg.resized.connect(_place_msg)
	add_child(_msg)


## Says something in the slot, `head` and `sub` already translated. Danger pushes out news, news pushes out praise. `more`:
## look (LOOKS), pic (UiPics), pay (shells), wait = true if it may queue for its turn rather than be dropped.
func say(head: String, sub := "", seconds := 1.4, rank := Say.PRAISE, more := {}) -> void:
	var m := {"head": head, "sub": sub, "t": seconds, "rank": rank, "look": &"plain", "pic": &"", "pay": 0, "wait": false, "age": 0.0}
	m.merge(more, true)
	if _msg_now.is_empty() or rank > int(_msg_now.rank) or (rank == int(_msg_now.rank) and (_msg_t > 1.2 or rank != Say.NEWS)):
		if not _msg_now.is_empty() and bool(_msg_now.wait) and _msg_t < 1.0:
			_msg_wait.push_front(_msg_now)  # it was barely up: show it again after
		_show_msg(m)
	elif m.wait:
		_msg_wait.append(m)


func _show_msg(m: Dictionary) -> void:
	_msg_now = m
	_msg_t = 0.0
	_msg.visible = not m.is_empty()
	if m.is_empty():
		return
	_msg_look.bg_color = LOOKS[m.look]
	_msg_pic.texture = UiPics.pic(m.pic) if m.pic != &"" else null
	_msg_pic.visible = _msg_pic.texture != null
	_msg_pay.visible = int(m.pay) > 0
	(_msg_pay.get_child(0) as Label).text = "+%d" % int(m.pay)
	var room := _float().size.x - 60.0 - (98.0 if _msg_pic.visible else 0.0) - (130.0 if _msg_pay.visible else 0.0)
	UiBits.fit(_msg_head, m.head, 34, room)
	UiBits.fit(_msg_sub, m.sub, 26, room)
	_msg_sub.visible = m.sub != ""
	_msg.reset_size()
	_place_msg()
	if m.pay > 0:
		Feel.play(&"goal")
		Haptics.notify("success")


func _step_msg(dt: float) -> void:
	for m in _msg_wait:
		m.age = float(m.age) + dt
	if _msg_now.is_empty():
		while not _msg_wait.is_empty():
			var m: Dictionary = _msg_wait.pop_front()
			if int(m.pay) > 0 or float(m.age) < 4.0:  # old news isn't worth it; a paid goal always is
				_show_msg(m)
				break
		return
	_msg_t += dt
	var left := float(_msg_now.t) - _msg_t
	if left <= 0.0:
		_show_msg({})
		return
	_msg.visible = not _over.visible and not show_title
	_msg.modulate.a = clampf(minf(left / 0.2, _msg_t / 0.08), 0.0, 1.0)
	var k := clampf(_msg_t / 0.28, 0.0, 1.0) - 1.0  # pops in, back ease-out (MO-1)
	_msg.scale = Vector2.ONE * (0.7 + 0.3 * (1.0 + 2.7 * k * k * k + 1.7 * k * k))


func _clear_msgs() -> void:
	_msg_wait.clear()
	_show_msg({})


# --- Shells and goals ------------------------------------------------------------------------------------------

func _build_goals() -> void:
	_shells = Wardrobe.make_pill()
	_shells.resized.connect(_place_corner)
	add_child(_shells)
	_shop_btn = UiBits.pic_button(Vector2(156, 156), tr("Wardrobe"))
	_shop_btn.pressed.connect(func() -> void: shop_pressed.emit())
	add_child(_shop_btn)
	_goals_box = PanelContainer.new()
	var st := Slip3Ui.box(CREAM, 44, true)
	st.set_content_margin_all(30)
	_goals_box.add_theme_stylebox_override("panel", st)
	_goals_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := Slip3Ui.vbox(14)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goals_box.add_child(v)
	_next_row = Slip3Ui.vbox(12)
	var h := Slip3Ui.hbox(16)
	_next_pic = UiBits.picture(96.0)
	h.add_child(_next_pic)
	var words := Slip3Ui.vbox(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	_next_head = Faces.set_on(Slip3Ui.label("", 32, INK, HORIZONTAL_ALIGNMENT_LEFT, true), Faces.head())
	_next_tip = Slip3Ui.label("", 26, Color(INK, 0.85), HORIZONTAL_ALIGNMENT_LEFT, true)
	for l: Label in [_next_head, _next_tip]:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		words.add_child(l)
	h.add_child(words)
	_next_row.add_child(h)
	var line := ColorRect.new()
	line.color = Color("e0d3bd")
	line.custom_minimum_size.y = 4
	_next_row.add_child(line)
	_next_row.visible = false
	v.add_child(_next_row)
	_goals_list = GoalList.new()
	v.add_child(_goals_list)
	_goals_box.resized.connect(_place_goals)
	add_child(_goals_box)


func show_goals(goals: Array[Dictionary]) -> void:
	_goals_list.show_goals(goals)
	_goals_box.reset_size()


## A goal was just finished: it says so in the message slot, with what it paid.
func goal_done(g: Dictionary) -> void:
	say(Goals.text(g), "", 2.4, Say.NEWS, {"look": &"green", "pay": int(g.pay) * Deals.mult(), "wait": true})


func _step_goals(dt: float) -> void:
	_goals_box.visible = sim.mode == RunSim.Mode.REST and not _over.visible and not _pause.visible
	_shop_btn.visible = show_title and not _pause.visible
	for box: Control in [_goals_box, _sheet, _pause_card]:  # wrapped text starts out tall: settle to what it needs
		if box.is_visible_in_tree() and box.size.y > box.get_combined_minimum_size().y + 1.0:
			box.reset_size()
	_shells.visible = not _over.visible
	var n := Shop.wallet() if show_title else sim.shells * Deals.mult()
	if n != _shells_n:
		if n > _shells_n and _shells_n >= 0 and not show_title:
			_shells_pop = 1.0
		_shells_n = n
		(_shells.get_meta("label") as Label).text = Slip3Ui.fmt_int(n)
		_shells.reset_size()
	_place_corner()
	_shells_pop = maxf(0.0, _shells_pop - dt * 5.0)
	_shells.scale = Vector2.ONE * (1.0 + 0.18 * _shells_pop)

# --- Screens ---------------------------------------------------------------------------------------------------

func _build_title() -> void:
	_title = Control.new()
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_title_box = box
	box.add_theme_constant_override("separation", 10)  # the swimmer's face is just below
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(box)
	var logo := TextureRect.new()  # tools/brand/r3
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(logo)
	_logo = logo
	_title_best = Faces.set_on(Slip3Ui.label("", 28, INK), Faces.head())
	_title_best.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_title_pill = _pill_of(_title_best, CREAM)
	box.add_child(_title_pill)


## A label in a small round pill, centred.
func _pill_of(l: Label, c: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var st := Slip3Ui.box(c, 28, false)
	st.set_content_margin_all(8)
	st.content_margin_left = 24
	st.content_margin_right = 24
	p.add_theme_stylebox_override("panel", st)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p


## The wardrobe buttons and the held tube show what's in the wardrobe now.
func refresh_shop() -> void:
	_tube = Cosmetics.outfit().get(&"tube", &"tube_orange")
	for b: Button in [_shop_btn, _over_shop]:
		(b.get_meta("pic") as TextureRect).texture = UiBits.wardrobe_pic()


## The results: the bite stays in view (the camera slides it up), the sheet rises below it with "Swim again" by the thumb.
func _build_over() -> void:
	_over = Control.new()
	_over.visible = false
	_over.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_over)
	_over_head = _label("", 130, Color.WHITE, 30)
	_over_by = Faces.set_on(_label("", 32, Color.WHITE, 11), Faces.text())
	for l: Label in [_over_head, _over_by]:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.get_parent().remove_child(l)
		_over.add_child(l)
	_sheet = PanelContainer.new()
	_sheet_look = Wardrobe.sheet_look()
	_sheet.add_theme_stylebox_override("panel", _sheet_look)
	_over.add_child(_sheet)
	var v := Slip3Ui.vbox(14)
	_sheet.add_child(v)
	_over_dist = Slip3Ui.label("", 124, INK)
	_over_dist.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(_over_dist)
	var h := Slip3Ui.hbox(30)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	_over_best = Slip3Ui.label("", 32, Color(INK, 0.8))
	_over_best.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	h.add_child(_over_best)
	_over_new = _pill_of(Faces.set_on(Slip3Ui.label("NEW BEST!", 34, INK), Faces.shout()), GOLD)
	h.add_child(_over_new)
	var earned := Slip3Ui.hbox(8)
	earned.add_child(ShellIcon.new(64.0))
	_over_shells = Slip3Ui.label("", 46, INK)
	_over_shells.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	earned.add_child(_over_shells)
	h.add_child(earned)
	v.add_child(h)
	var well := PanelContainer.new()
	var st := Slip3Ui.box(UiBits.SAND, 30, false)
	st.set_content_margin_all(18)
	st.content_margin_left = 26
	st.content_margin_right = 26
	well.add_theme_stylebox_override("panel", st)
	_over_goals = GoalList.new()
	well.add_child(_over_goals)
	v.add_child(well)
	_build_double()
	v.add_child(_double)
	v.add_child(Slip3Ui.spacer(4))
	var foot := Slip3Ui.hbox(16)
	_over_shop = UiBits.pic_button(Vector2(146, 164))
	_over_shop.pressed.connect(func() -> void:
		if _sheet_t > TAP_GUARD:
			shop_pressed.emit())
	foot.add_child(_over_shop)
	_retry = Slip3Ui.button("", UiBits.CORAL, 58)
	UiBits.paint(_retry, UiBits.CORAL)
	_retry.custom_minimum_size.y = 164
	_retry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiBits.fit_button(_retry, tr("SWIM AGAIN"), 58, 420.0)
	_retry.pressed.connect(func() -> void:
		if _sheet_t > TAP_GUARD:
			retry_pressed.emit())
	foot.add_child(_retry)
	v.add_child(foot)
	_sheet.resized.connect(_place_sheet)


## Says what it is before it's pressed: an ad, and how many shells it pays (AdMob's rewarded policy,
## support.google.com/admob/answer/7313578, read 2026-12-26).
func _build_double() -> void:
	_double = Slip3Ui.button("", GREEN, 34)
	UiBits.paint(_double, GREEN, Color.WHITE, 32, 8)
	_double.add_theme_stylebox_override("disabled", Slip3Ui.box(UiBits.SAND, 32, false))
	_double.custom_minimum_size.y = 100
	_double.pressed.connect(func() -> void:
		if _sheet_t > TAP_GUARD:
			double_pressed.emit())
	var h := Slip3Ui.hbox(10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_bottom = -6
	_double.add_child(h)
	_double_words = Slip3Ui.label("", 34, Color.WHITE)
	_double_words.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	h.add_child(_double_words)
	_double_shell = ShellIcon.new(52.0)
	h.add_child(_double_shell)


## The offer to double what the run earned; on = false hides it.
func offer_double(on: bool) -> void:
	_double.visible = on
	_double.disabled = false
	_double_shell.visible = true
	_double_words.label_settings.font_color = Color.WHITE
	UiBits.fit(_double_words, tr("Watch an ad: +%s") % Slip3Ui.fmt_int(_earned), 34, 500.0)


## The ad paid: the number counts up to twice what it was.
func doubled() -> void:
	_double.disabled = true
	_double_shell.visible = false
	_double_words.label_settings.font_color = Color("14804a")
	UiBits.fit(_double_words, tr("Shells doubled!"), 34, 500.0)
	create_tween().tween_method(func(k: float) -> void: _over_shells.text = "+%s" % Slip3Ui.fmt_int(roundi(_earned * k)), 1.0, 2.0, 0.6)


func _place_sheet() -> void:
	_sheet_look.content_margin_bottom = _bottom + 16.0
	_sheet_look.content_margin_left = maxf(40.0, (size.x - 640.0) * 0.5)
	_sheet_look.content_margin_right = _sheet_look.content_margin_left
	_sheet.custom_minimum_size.x = size.x
	var k := clampf(_sheet_t / 0.3, 0.0, 1.0) - 1.0
	var up := 1.0 + 1.9 * k * k * k + 0.9 * k * k  # up from below, a small overshoot
	_sheet.position = Vector2(0, size.y - _sheet.size.y * minf(up, 1.0))


func _build_pause() -> void:
	_pause = Control.new()
	_pause.visible = false
	add_child(_pause)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.12, 0.2, 0.45)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(shade)
	_pause_card = Slip3Ui.card(CREAM, 44)
	_pause.add_child(_pause_card)
	var v := Slip3Ui.vbox(18)
	_pause_card.add_child(v)
	_pause_head = Slip3Ui.label("Paused", 60, INK)
	v.add_child(_pause_head)
	var top := Slip3Ui.hbox(16)
	v.add_child(top)
	top.add_child(_switch(tr("Sound"), "sfx", func(on: bool) -> void: Sound.set_sfx(on)))
	top.add_child(_switch(tr("Haptics"), "haptics", func(on: bool) -> void: Save.set_setting("haptics", on)))
	v.add_child(_song_row())
	var mid := Slip3Ui.hbox(16)
	v.add_child(mid)
	_quit = _quiet(tr("Back to the beach"))
	_quit.pressed.connect(func() -> void: quit_pressed.emit())
	mid.add_child(_quit)
	var more := _quiet(tr("More settings"))
	more.pressed.connect(_open_settings)
	mid.add_child(more)
	_pause_how = Slip3Ui.label("Hold to swim, point any way.\nPush further to sprint, lift to float.", 25, Color(INK, 0.8))
	v.add_child(_pause_how)
	_resume = Slip3Ui.button("", GREEN, 52)
	UiBits.paint(_resume, GREEN)
	_resume.custom_minimum_size.y = 132
	_resume.pressed.connect(func() -> void: resume_pressed.emit())
	v.add_child(_resume)
	_pause_card.resized.connect(_place_pause)


func _place_pause() -> void:
	var wide := minf(size.x - 56.0, 664.0)
	_pause_card.custom_minimum_size.x = wide
	_pause_card.position = Vector2((size.x - wide) * 0.5, size.y - _pause_card.size.y - _bottom)


## A big on/off button: green when on.
func _switch(text: String, key: String, setter: Callable) -> Button:
	var b := Slip3Ui.button("", GREEN, 30)
	b.add_theme_font_override("font", Faces.button(30))
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.custom_minimum_size.y = 128
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = 1.0
	var refresh := func() -> void:
		var on := bool(Save.setting(key))
		b.text = "%s\n%s" % [text, tr("On") if on else tr("Off")]
		UiBits.paint(b, GREEN if on else Color("d8cbb6"), INK, 34, 8)
	b.pressed.connect(func() -> void:
		setter.call(not bool(Save.setting(key)))
		refresh.call())
	_switches.append(refresh)
	return b


## The song: random, one of them, or no music. It plays while they choose.
func _song_row() -> Control:
	var row := Slip3Ui.hbox(12)
	var show_l := Slip3Ui.vbox(0)
	show_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	show_l.alignment = BoxContainer.ALIGNMENT_CENTER
	show_l.add_child(Slip3Ui.label("Music", 24, Color(INK, 0.8)))
	var name_l := Slip3Ui.label("", 32, INK)
	name_l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	show_l.add_child(name_l)
	var refresh := func() -> void:
		var id := Tunes.choice()
		UiBits.fit(name_l, tr("Random") if id == Songs.RANDOM else tr("Off") if id == Songs.OFF else str(Songs.get_song(id).name), 32, 380.0)
	var arrow := func(sign: String, by: int) -> Button:
		var b := _quiet(sign)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size = Vector2(96, 92)
		b.add_theme_font_size_override("font_size", 52)
		b.pressed.connect(func() -> void:
			Tunes.set_choice(Songs.step(Tunes.choice(), by))
			refresh.call()
			song_changed.emit())
		return b
	row.add_child(arrow.call("‹", -1))
	row.add_child(show_l)
	row.add_child(arrow.call("›", 1))
	_switches.append(refresh)
	return row


func _quiet(text: String) -> Button:
	var b := Slip3Ui.button("", UiBits.SAND, 28)
	UiBits.paint(b, UiBits.SAND, INK, 30, 6)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(250, 92)
	UiBits.fit_button(b, text, 28, 246.0)
	return b


## The kit's own sheet: music, privacy, credits, and in debug builds the feel sliders.
func _open_settings() -> void:
	var s := Slip3Settings.new()
	get_parent().add_child(s)
	if OS.is_debug_build():
		s.add_section("Feel (debug)", [_slider_row("Turning", "feel_turn"), _slider_row("Sensitivity", "feel_sens"), _slider_row("Glide", "feel_glide")])  # no-i18n
	s.closed.connect(func() -> void:
		_refresh_pause()
		song_changed.emit())  # its Music switch
	s.open()


func _refresh_pause() -> void:
	for refresh in _switches:
		refresh.call()


## A tuning slider, 50% to 200% of the number in Tune (debug builds: Mike tunes the feel on his phone).
func _slider_row(text: String, key: String) -> Control:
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
	bar.set_value_no_signal(float(Save.setting(key)))
	num.text = "%d%%" % roundi(bar.value * 100.0)
	for c in [name_l, bar, num]:
		row.add_child(c)
	return row


## The thumb's stick, drawn round it while they swim.
func show_thumb(thumb: Thumb, on: bool) -> void:
	_thumb = thumb
	_thumb_on = on and thumb.down


func set_paused(on: bool, from_title := false) -> void:
	_refresh_pause()
	_pause_head.text = "Settings" if from_title else "Paused"
	_quit.visible = not from_title
	_pause_how.visible = not from_title
	UiBits.fit_button(_resume, tr("DONE") if from_title else tr("RESUME"), 52, 540.0)
	_pause_card.reset_size()
	_pause.visible = on


## `earned`: shells from this run, goals included. `goals`: how the three stood at the end.
func show_over(by: StringName, new_best: bool, best: float, earned: int, goals: Array[Dictionary]) -> void:
	_clear_msgs()
	_earned = earned
	_over_shells.text = "+%s" % Slip3Ui.fmt_int(earned)
	_over_goals.show_goals(_worth_showing(goals))
	var words := [tr("GULP!"), tr("CHOMP!"), tr("NOM!"), tr("SNACK TIME!")]
	UiBits.fit(_over_head, words[randi() % 4], 130, size.x - 60.0)
	UiBits.fit(_over_by, tr(GOT_YOU.get(by, GOT_YOU[&""]).text), 32, size.x - 80.0)
	_over_dist.text = tr("%s m") % Slip3Ui.fmt_int(int(sim.dist))
	_over_best.text = tr("Best %s m") % Slip3Ui.fmt_int(int(best))
	_over_best.visible = not new_best
	_over_new.visible = new_best
	refresh_shop()
	_sheet_t = 0.0
	_over.visible = true
	_sheet.reset_size()
	_place_sheet()
	_over_head.position = Vector2(30, _top + 30.0)
	_over_head.size = Vector2(size.x - 60.0, 150)
	_over_by.position = Vector2(40, _top + 180.0)
	_over_by.size = Vector2(size.x - 80.0, 44)
	_over_head.pivot_offset = _over_head.size * 0.5
	_over_head.scale = Vector2(0.6, 0.6)
	create_tween().tween_property(_over_head, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The part of the screen the results leave open, from the headline down to the sheet: top and bottom, 0..1.
func over_band() -> Vector2:
	return Vector2(_over_by.position.y + 44.0, size.y - _sheet.size.y) / size.y


## The goals this run finished, or else just the one closest to done.
func _worth_showing(goals: Array[Dictionary]) -> Array[Dictionary]:
	var done := goals.filter(func(g: Dictionary) -> bool: return g.done)
	if not done.is_empty() or goals.is_empty():
		return done
	var near := goals[0]
	for g in goals:
		if float(g.have) / maxf(1.0, float(g.need)) > float(near.have) / maxf(1.0, float(near.need)):
			near = g
	return [near]


## Every letter of the big outlined sizes, drawn once almost invisibly at the start: cutting them the moment a shark's name
## first comes up costs frames.
func _warm_type() -> void:
	var made: Array[Label] = []
	# size, outline, face: the distance, the hint, the pops, then the message slot and the cards
	for like: Array in [[60, 0, Faces.head()], [130, 30, Faces.shout()], [46, 13, Faces.shout()], [40, 16, Faces.shout()],
			[34, 0, Faces.head()], [32, 11, Faces.text()], [32, 0, Faces.head()], [28, 0, Faces.head()], [26, 0, Faces.text()]]:
		var l := _label("ABCDEFGHIJKLMNOPQRSTUVWXYZ\nabcdefghijklmnopqrstuvwxyz\n0123456789 !?.,:'·+-", like[0], Color.WHITE, like[1])
		Faces.set_on(l, like[2])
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
	_tube = Cosmetics.outfit().get(&"tube", &"tube_orange")
	_pops.clear()
	_clear_msgs()
	_tells = 0
	_arc_a = 0.0
	_next_row.visible = false
	_shells_n = -1
	_over.visible = false
	_pause.visible = false
	_title.visible = title
	_title_pill.visible = s.best > 0.0
	_title_best.text = tr("Best %s m") % Slip3Ui.fmt_int(int(s.best))
	refresh_shop()
	if s.mode == RunSim.Mode.REST:
		hint(_go_words(), 999.0)


func _go_words() -> String:
	return tr("Hold to swim!")


# --- Messages --------------------------------------------------------------------------------------------------

func hint(text: String, seconds := 3.0) -> void:
	UiBits.fit(_hint, text, 46, 340.0 if show_title else size.x - 80.0)  # the title has the wardrobe button beside it
	_hint_t = seconds


func pop(text: String, at: Vector2, c: Color) -> void:
	_pops = [{"text": text, "at": at, "t": 0.0, "c": c}]


func on_event(e: Dictionary) -> void:
	match e.kind:
		&"shark_appear":
			var tip: String = tr(SHARK_SHORT[e.type].tip) if (e.first or first_run) else ""
			say(tr(Tune.SHARKS[e.type].name), tip, 3.2 if tip != "" else 2.0, Say.NEWS, {"pic": StringName("shark_%s" % e.type)})
		&"shark_gives_up":
			if sim.mode == RunSim.Mode.SWIM:  # ashore it would sit on their face
				pop(tr("Safe!"), Vector2(sim.pos), GREEN)
		&"island":
			if not _msg_now.is_empty() and int(_msg_now.pay) == 0:  # the island card takes over
				_show_msg({})
			hint(_go_words(), 999.0)
		&"push_off":
			_hint_t = 0.0
			_next_row.visible = false
			if first_run and sim.islands_reached == 0:
				say(tr("Point any way, even back"), tr("Push further to sprint · Lift to float"), 5.0, Say.NEWS)
		&"next_shark":
			_next_head.text = tr("Next up: %s") % tr(Tune.SHARKS[e.type].name)
			_next_tip.text = tr(Tune.SHARKS[e.type].tip)
			_next_pic.texture = UiPics.pic(StringName("shark_%s" % e.type))
			_next_row.visible = true
			_goals_box.reset_size()
		&"new_best":
			say(tr("NEW BEST!"), "", 1.8, Say.NEWS, {"look": &"gold", "wait": true})
		&"pickup":
			match e.item:
				&"coconut": pop(tr("+STAMINA"), Vector2(e.x, e.y), GOLD)
				&"tube": pop(tr("INNER TUBE!"), Vector2(e.x, e.y), GOLD)
				&"ink": pop(tr("INK CLOUD!"), Vector2(e.x, e.y), GOLD)
				&"surfboard": pop(tr("SURF'S UP!"), Vector2(e.x, e.y), GOLD)
		&"close_call":
			say([tr("CLOSE CALL!"), tr("PHEW!"), tr("TOO CLOSE!"), tr("WHOA!")][randi() % 4], "", 0.9)
		&"perfect":
			_bar_t = 0.6
			pop(tr("+%d shells") % (Tune.PERFECT_SHELLS * Deals.mult()), Vector2(e.x, e.y), GOLD)
			if _tips_seen.has(&"perfect"):
				say(tr("PERFECT!"), "", 0.9, Say.PRAISE, {"look": &"gold"})
			else:
				_tips_seen[&"perfect"] = true
				say(tr("PERFECT!"), tr("Near misses give you stamina"), 2.4, Say.NEWS, {"look": &"gold", "wait": true})
		&"too_tired":
			pop(tr("Too tired!"), Vector2(e.x, e.y), ORANGE)
		&"tell":
			if first_run and sim.perfects == 0 and _tells < 3:
				_tells += 1
				say(tr("Turn hard when the red lane locks!"), "", 1.6, Say.NEWS)
		&"tube_pop":
			say(tr("SAVED BY THE TUBE!"), "", 1.4, Say.NEWS, {"pic": &"tube_orange"})
		&"sting":
			pop(tr("Ouch! Jelly!"), Vector2(e.x, e.y), Color("f0b8fa"))
		&"bonk":
			pop(tr("BONK!"), Vector2(e.x, e.y), Color.WHITE)
		&"tired":
			say(tr("Out of breath!"), tr("Find an island or a coconut"), 2.6, Say.DANGER, {"pic": &"pickup_coconut"})
		&"meg_tell":
			say(tr("THE SEA IS DIPPING..."), "", 1.8, Say.DANGER)
		&"meg_wave":
			say(tr("MEGALODON WAVE!"), tr("Sprint as it reaches you"), 2.0, Say.DANGER, {"pic": &"shark_megalodon"})
		&"ride":
			say(tr("WAVE RIDER!"), "", 1.6, Say.DANGER, {"look": &"green"})
		&"swamped":
			say(tr("SWAMPED!"), "", 1.2, Say.DANGER)
		&"boat_horn":
			_first_tip(&"boat", tr("Boat!"), tr("Swim behind it, or sprint past first"))
		&"boat_hit":
			_hurt_t = 1.2
			say(tr("WHAM!"), "", 1.6, Say.DANGER)
		&"boat_shark":
			pop(tr("BOAT BONK!"), Vector2(e.x, e.y), GREEN)
		&"rope_bump":
			_first_tip(&"rope", tr("Buoy line!"), tr("Swim through a green gap"))
		&"net_caught":
			pop(tr("NET!"), Vector2(e.x, e.y), Color.WHITE)
			_first_tip(&"net", tr("Caught in a net!"), tr("Push hard to tear free"))
		&"net_free":
			pop(tr("Free!"), Vector2(e.x, e.y), GREEN)
		&"shark_netted":
			pop(tr("Shark in the net!"), Vector2(e.x, e.y), GREEN)
		&"spin_out":
			say(tr("WHIRLPOOL!"), "", 1.0)
		&"shark_spun":
			pop(tr("Dizzy shark!"), Vector2(e.x, e.y), GREEN)


## A short how-to the first time each new water danger shows up in a run.
func _first_tip(key: StringName, head: String, sub: String) -> void:
	if _tips_seen.has(key):
		return
	_tips_seen[key] = true
	say(head, sub, 2.8, Say.DANGER)


# --- Frame -----------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if sim == null:
		return
	_dist.text = tr("%s m") % Slip3Ui.fmt_int(int(sim.dist))
	_dist.modulate.a = 1.0 - 0.45 * clampf((sim.dist - sim.pos.y - 1.0) / 3.0, 0.0, 1.0)  # turned back: it isn't counting
	_dist.visible = not show_title and not _over.visible
	_step_goals(dt)
	if _over.visible and _sheet_t < 1.0:
		_sheet_t += dt
		_place_sheet()
	_pause_btn.visible = not _over.visible
	_bar_t = maxf(0.0, _bar_t - dt)
	_hurt_t = maxf(0.0, _hurt_t - dt)
	_hint_t = maxf(0.0, _hint_t - dt)
	_hint.visible = sim.mode == RunSim.Mode.REST and not _over.visible and not _pause.visible
	_hint.modulate.a = clampf(_hint_t / 0.4, 0.0, 1.0)
	if sim.meg_ride_window() and sim.mode == RunSim.Mode.SWIM:
		if _msg_now.get("key") != &"sprint":
			say(tr("SPRINT NOW!"), "", 0.4, Say.DANGER, {"look": &"green", "key": &"sprint"})
		_msg_now.t = _msg_t + 0.3  # stays while the window is open
	_step_msg(dt)
	_step_arc(dt)
	for p in _pops.duplicate():
		p.t = float(p.t) + dt
		if p.t > 1.1:
			_pops.erase(p)
	queue_redraw()


func _draw() -> void:
	if sim == null or view == null:
		return
	var font := Slip3Ui.font(900)
	if show_title:
		_draw_gear(_pause_btn.position + _pause_btn.size * 0.5)
	elif not _over.visible:
		if sim.mode == RunSim.Mode.SWIM:
			_draw_arc_low()
			_draw_shark_marker()
			_draw_boat_markers()
			_draw_best(Faces.head())
			_draw_island_tag(Faces.head())
		_draw_held()
		_draw_float(Faces.text())
	if _thumb_on and not _over.visible and not _pause.visible:
		_draw_thumb()
	for p in _pops:
		var sp := view.screen_of(Vector2(p.at), 1.0) + Vector2(0, -60.0 - float(p.t) * 70.0)
		var a := clampf(1.3 - float(p.t), 0.0, 1.0)
		var txt := String(p.text)
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		var x := clampf(sp.x - w * 0.5, 16.0, maxf(16.0, size.x - w - 16.0))
		draw_string_outline(font, Vector2(x, sp.y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 16, Color(INK, a))
		draw_string(font, Vector2(x, sp.y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(p.c, a))
	if _hint.visible and (show_title or _hint_t > 0.0):
		_draw_touch_hint()


## A rounded box, made once per colour and radius.
func _box(r: Rect2, c: Color, radius: int, shadow := false) -> void:
	var key := [c.to_rgba32(), radius, shadow]
	if not _boxes.has(key):
		_boxes[key] = Slip3Ui.box(c, radius, shadow)
	draw_style_box(_boxes[key], r)


func _draw_pic(id: StringName, at: Vector2, px: float) -> void:
	draw_texture_rect(UiPics.pic(id), Rect2(at - Vector2(px, px) * 0.5, Vector2(px, px)), false)


func _draw_float(font: Font) -> void:
	var f := _float()
	var bar := Rect2(f.position.x + 38.0, f.end.y - 6.0, f.size.x - 76.0, 34.0)
	var k := clampf(sim.stamina, 0.0, 1.0)
	var beat := fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25
	var free := sim.surf_t > 0.0 or sim.ride_t > 0.0
	if _bar_t > 0.0:  # a perfect dodge just filled it
		_box(bar.grow(16.0), GOLD, 33)
	if _hurt_t > 0.0 and fmod(_hurt_t, 0.3) > 0.12:
		_box(bar.grow(16.0), Color("ff2a1f"), 33)
	_box(bar.grow(7.0), ORANGE if sim.is_tired() and beat else CREAM, 24, true)
	_box(bar, Color(INK, 0.85), 17)
	if k > 0.01:
		_fill.bg_color = Color("42c4f5") if free else (ORANGE if k < LOW else GREEN)
		var full := Rect2(bar.position, Vector2(maxf(bar.size.x * k, bar.size.y), bar.size.y))
		draw_style_box(_fill, full)
		if full.size.x > 60.0:
			_box(Rect2(full.position + Vector2(17, 20), Vector2(full.size.x - 34.0, 5)), Color(1, 1, 1, 0.45), 3)
	_box(f, CREAM, 44, true)
	var c := _pause_btn.position + _pause_btn.size * 0.5 + Vector2(6, 0)
	for x: float in [-15.0, 5.0]:
		_box(Rect2(c + Vector2(x, -17), Vector2(10, 34)), Color(INK, 0.6 if _pause_btn.button_pressed else 1.0), 5)
	if sim.is_tired():
		_centred(font, tr("TIRED!"), Vector2(bar.get_center().x, bar.end.y - 13.0), 24, Color.WHITE)


func _centred(font: Font, txt: String, at: Vector2, fs: int, c: Color) -> void:
	draw_string(font, Vector2(at.x - font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5, at.y + fs * 0.35), txt,
		HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _draw_gear(at: Vector2) -> void:
	_box(Rect2(at - Vector2(42, 42), Vector2(84, 84)), CREAM, 42, true)
	for i in 8:
		var d := Vector2.from_angle(i * TAU / 8.0)
		draw_line(at + d * 14.0, at + d * 27.0, INK, 11.0, true)
	draw_circle(at, 20.0, INK, true, -1.0, true)
	draw_circle(at, 9.0, CREAM, true, -1.0, true)


## What they're holding, tucked under the left end of the bar.
func _draw_held() -> void:
	var at := Vector2(_float().position.x + 44.0, _top + SLOT_Y + 32.0)
	if _msg.visible and _msg.position.x < at.x + 40.0:
		at.y = _msg.position.y + _msg.size.y + 40.0
	if sim.has_tube:
		_draw_pic(_tube, at, 64.0)
		at.x += 72.0
	if sim.ink_active():
		_draw_pic(&"pickup_ink", at, 68.0)


## The last stretch to their record, in the slot whenever nobody's speaking.
func _draw_best(font: Font) -> void:
	var left := sim.best - sim.dist
	if sim.best <= 0.0 or sim.passed_best or left > BEST_NEAR or sim.dist <= 0.0 or _msg.visible:
		return
	var txt := tr("BEST IN %s m") % Slip3Ui.fmt_int(ceili(left))
	var r := Rect2(size.x * 0.5 - BEST_W * 0.5, _top + SLOT_Y, BEST_W, 54.0)
	_box(r, GOLD, 27, true)
	_centred(font, txt, r.get_center(), 28, INK)


# --- The low-stamina arc -------------------------------------------------------------------------------------------

## Beside the swimmer, on whichever side has less to dodge, so it never covers what's coming.
func _step_arc(dt: float) -> void:
	var on := sim.mode == RunSim.Mode.SWIM and sim.stamina < LOW and sim.surf_t <= 0.0 and sim.ride_t <= 0.0
	_arc_wait = maxf(0.0, _arc_wait - dt)
	_arc_a = move_toward(_arc_a, 1.0 if on else 0.0, dt * 6.0)
	if not on or _arc_wait > 0.0:
		return
	var threat := {-1.0: 0.0, 1.0: 0.0}
	if not sim.shark.is_empty():
		_add_threat(threat, Vector2(sim.shark.pos) - sim.pos, 9.0, 2.0)
	for it in sim.items:
		if it.kind in [&"jelly", &"junk", &"net", &"whirl", &"boat"]:
			_add_threat(threat, Vector2(it.x, it.y) - sim.pos, 6.0, 1.0)
	if threat[_arc_side] > threat[-_arc_side] + 0.15:
		_arc_side = -_arc_side
		_arc_a = 0.0
		_arc_wait = 0.5


func _add_threat(threat: Dictionary, d: Vector2, reach: float, weight: float) -> void:
	if d.length() < reach:
		threat[1.0 if d.x > 0.0 else -1.0] += weight * (1.0 - d.length() / reach)


func _draw_arc_low() -> void:
	if _arc_a <= 0.0:
		return
	var at := view.screen_of(sim.pos, 0.3)
	var half := deg_to_rad(48.0)
	var mid := 0.0 if _arc_side > 0.0 else PI
	var up := -_arc_side  # filling goes from the bottom up, whichever side it's on
	var k := clampf(sim.stamina, 0.0, 1.0) / LOW
	draw_arc(at, 84.0, mid - half * 1.1, mid + half * 1.1, 32, Color(ORANGE if sim.is_tired() and fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25 else CREAM, _arc_a), 24.0, true)
	draw_arc(at, 84.0, mid - half, mid + half, 32, Color(INK, _arc_a), 14.0, true)
	if k > 0.02:
		draw_arc(at, 84.0, mid - up * half, mid - up * half + up * half * 2.0 * k, 32, Color(ORANGE, _arc_a), 14.0, true)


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
		c = Color("ff2a1f") if fmod(Time.get_ticks_msec() / 1000.0, 0.2) < 0.1 else Color("ffb703")
	var rect := Rect2(56.0, _top + 290.0, size.x - 112.0, size.y - _top - 290.0 - maxf(_bottom, 60.0) - 20.0)  # clear of the float and the slot
	var centre := rect.get_center()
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
		if row.y < _top + SLOT_Y + 20.0 or row.y > size.y:
			continue
		var sp := view.screen_of(p)
		if sp.x > 40.0 and sp.x < size.x - 40.0:
			continue
		var dir := float(it.dir)
		if (sp.x - size.x * 0.5) * dir > 0.0:  # it has crossed: nothing left to warn about
			continue
		var at := Vector2(56.0 if dir > 0.0 else size.x - 56.0, row.y)
		var k := 0.4 + 0.6 * clampf(float(it.st) / maxf(float(it.wait), 0.01), 0.0, 1.0) if it.state == &"tell" else 1.0
		var c := Color("ff7514") if fmod(Time.get_ticks_msec() / 1000.0, 0.24) < 0.12 or k < 0.9 else Color("ff2a1f")
		_draw_bang_c(at, k, c)
		var tip := at + Vector2(dir * 58.0, 0)
		draw_colored_polygon(PackedVector2Array([tip, at + Vector2(dir * 38.0, -14), at + Vector2(dir * 38.0, 14)]), c)


## The next island is usually past the top of the screen: a tag hanging under the float says which way and how far. It steps
## aside for the message slot.
func _draw_island_tag(font: Font) -> void:
	var isl := sim.next_island()
	if isl.is_empty():
		return
	var sp := view.screen_of(Vector2(isl.x, isl.y))
	var f := _float()
	var y := _top + SLOT_Y
	if sp.y > y - 10.0:
		return
	var txt := tr("%s m") % Slip3Ui.fmt_int(int(maxf(0.0, float(isl.y) - float(isl.r) - sim.pos.y)))
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 84.0
	var lo := f.position.x + w * 0.5 + (92.0 if sim.has_tube else 20.0)
	var hi := f.end.x - w * 0.5 - 20.0
	var x := clampf(sp.x, lo, hi)
	var taken := 0.0
	if _msg.visible:
		taken = _msg.size.x
	elif sim.best > 0.0 and not sim.passed_best and sim.best - sim.dist <= BEST_NEAR:
		taken = BEST_W
	if taken > 0.0 and absf(x - size.x * 0.5) < (taken + w) * 0.5 + 12.0:
		x = size.x * 0.5 + (1.0 if x >= size.x * 0.5 else -1.0) * ((taken + w) * 0.5 + 12.0)
		if x < lo - 12.0 or x > hi + 12.0:
			return
	draw_colored_polygon(PackedVector2Array([Vector2(x, y - 14), Vector2(x - 16, y + 4), Vector2(x + 16, y + 4)]), CREAM)
	_box(Rect2(x - w * 0.5, y, w, 54), CREAM, 27, true)
	_draw_pic(&"island_palm", Vector2(x - w * 0.5 + 34.0, y + 25.0), 54.0)
	draw_string(font, Vector2(x - w * 0.5 + 64.0, y + 37.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, INK)


## A red "!" bubble over a shark that's winding up its move; it pops in and beats faster toward the strike.
func _draw_bang(at: Vector2, k: float) -> void:
	_draw_bang_c(at, k, Color("ff2a1f"))


func _draw_bang_c(at: Vector2, k: float, c: Color) -> void:
	var pop := minf(1.0, k * 4.0)
	var now := Time.get_ticks_msec()
	_beat += clampf(now - _beat_ms, 0.0, 50.0) / lerpf(70.0, 35.0, k)  # added up: a changing speed inside sin() strobes
	_beat_ms = now
	var r := (26.0 + 6.0 * sin(_beat)) * pop
	draw_circle(at, r + 6.0, INK)
	draw_circle(at, r, c)
	var font := Slip3Ui.font(900)
	var fs := int(40.0 * pop)
	if fs > 4:
		var wdt := font.get_string_size("!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, at + Vector2(-wdt * 0.5, fs * 0.36), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


## A soft ripple where the thumb could go.
func _draw_touch_hint() -> void:
	var at := Vector2(size.x * 0.5, _hint.position.y - 56.0)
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
