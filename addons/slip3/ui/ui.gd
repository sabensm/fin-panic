class_name Slip3Ui
extends RefCounted
## The screen kit: look, building blocks and the touch fixes every Slip3 game needed. Screens are built in code
## from these helpers so they stay consistent. Sizes are for the 720-wide base viewport (44 pt, the smallest tap
## Apple allows, is about 82 units on a phone). Colours and fonts come from GameServices.UI_STYLE / UI_FONTS.
##
##   Slip3Ui.fit_ui_scale(get_window())   once at start: iPad keeps phone-sized UI (see below)
##   Slip3Ui.touch_scroll(scroll)          every ScrollContainer: drags start on cards and buttons too
##   Slip3Ui.is_tap_release(event)         every tap-anywhere-to-close layer: act on the release, never the press
##   Slip3Ui.column()                      a centred column capped at GameServices.UI_COLUMN_MAX (iPad)

const DEFAULT_STYLE := {
	"ink": Color("2b2340"),  # text, dark panels
	"paper": Color("fff6e6"),  # cards
	"accent": Color("ff6b4a"),  # primary buttons
	"good": Color("2fc97e"),  # on switches, success
	"muted": Color("8d86a3"),  # captions, off switches, disabled
	"shade": Color(0.1, 0.07, 0.18, 0.62),  # behind a sheet
	"white": Color("ffffff"),
}
const DEFAULT_FONTS := ["Avenir Next", "Arial Rounded MT Bold", "Helvetica Neue", "Arial", "sans-serif"]
const TITLE := 44
const BODY := 30
const SMALL := 24
const TAP := 88.0  ## minimum height of anything tappable

static var _fonts := {}
static var _theme: Theme


static func color(name: String) -> Color:
	var s: Dictionary = GameServices.UI_STYLE
	return s.get(name, DEFAULT_STYLE.get(name, Color.MAGENTA))


## A rounded heavy system font (Avenir Next on iOS); no font file shipped. A game can put a FontFile path first
## in UI_FONTS ("res://...ttf") to use its own.
static func font(weight := 800) -> Font:
	if not _fonts.has(weight):
		var names: Array = GameServices.UI_FONTS if not GameServices.UI_FONTS.is_empty() else DEFAULT_FONTS
		if str(names[0]).begins_with("res://"):
			_fonts[weight] = load(str(names[0]))
		else:
			var f := SystemFont.new()
			f.font_names = PackedStringArray(names)
			f.font_weight = weight
			_fonts[weight] = f
	return _fonts[weight]


static func theme() -> Theme:
	if _theme == null:
		_theme = Theme.new()
		_theme.default_font = font(800)
		_theme.default_font_size = BODY
		_theme.set_color("font_color", "Label", color("ink"))
	return _theme


static func box(c: Color, radius := 28, shadow := true, border_bottom := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	s.content_margin_left = 24
	s.content_margin_right = 24
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	if shadow:
		s.shadow_color = Color(0.1, 0.06, 0.2, 0.25)
		s.shadow_size = 8
		s.shadow_offset = Vector2(0, 5)
	if border_bottom > 0:
		s.border_width_bottom = border_bottom
		s.border_color = c.darkened(0.3)
	return s


static func label(text: String, size := BODY, c := Color(-1, -1, -1), align := HORIZONTAL_ALIGNMENT_CENTER,
		wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = font(800 if size >= TITLE else 700)
	ls.font_size = size
	ls.font_color = color("ink") if c.r < 0.0 else c
	l.label_settings = ls
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 80.0
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## A chunky button: squishes on press, a light haptic tap on release. `c` defaults to the accent colour.
static func button(text: String, c := Color(-1, -1, -1), size := 32, min_w := 0.0) -> Button:
	var col: Color = color("accent") if c.r < 0.0 else c
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font(900))
	b.add_theme_font_size_override("font_size", size)
	for st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(st, color("white"))
	b.add_theme_stylebox_override("normal", box(col, 30, true, 8))
	b.add_theme_stylebox_override("hover", box(col.lightened(0.08), 30, true, 8))
	b.add_theme_stylebox_override("pressed", box(col.darkened(0.08), 30, false, 3))
	b.add_theme_stylebox_override("disabled", box(color("muted"), 30, false, 5))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.custom_minimum_size = Vector2(min_w, TAP)
	b.focus_mode = Control.FOCUS_NONE
	b.button_down.connect(func() -> void:
		b.pivot_offset = b.size * 0.5
		b.scale = Vector2(0.95, 0.95))
	b.button_up.connect(func() -> void: b.scale = Vector2.ONE)
	b.pressed.connect(func() -> void: Haptics.tap("light", 0.6))
	return b


## A plain text button (links, "Not now").
static func link(text: String, size := SMALL) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font(700))
	b.add_theme_font_size_override("font_size", size)
	for st: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(st, color("muted"))
	b.custom_minimum_size.y = TAP * 0.75
	return b


static func card(c := Color(-1, -1, -1), radius := 40) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(color("paper") if c.r < 0.0 else c, radius, true)
	s.set_content_margin_all(32)
	p.add_theme_stylebox_override("panel", s)
	return p


static func vbox(sep := 14) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


static func hbox(sep := 14) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h


static func spacer(h := 0.0, expand := false) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## A settings row: a label on the left, a pill switch on the right. `getter` returns the state; `setter` is called with
## the new one. Returns the row; call row.get_meta("refresh").call() after the state changes elsewhere.
static func switch_row(text: String, getter: Callable, setter: Callable) -> HBoxContainer:
	var row := hbox(16)
	row.custom_minimum_size.y = TAP
	var l := label(text, BODY, Color(-1, -1, -1), HORIZONTAL_ALIGNMENT_LEFT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, 72)
	b.add_theme_font_override("font", font(900))
	b.add_theme_font_size_override("font_size", SMALL)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for st: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(st, color("white"))
	row.add_child(b)
	var refresh := func() -> void:
		var on := bool(getter.call())
		b.text = "ON" if on else "OFF"
		var st := box(color("good") if on else color("muted"), 36, false)
		for s: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(s, st)
	refresh.call()
	b.pressed.connect(func() -> void:
		setter.call(not bool(getter.call()))
		Haptics.select()
		refresh.call())
	row.set_meta("refresh", refresh)
	return row


## A section heading for a list of rows ("SOUND & FEEL").
static func heading(text: String) -> Label:
	# Translated before it is uppercased (the .po holds "Sound & feel", not "SOUND & FEEL"), so it is set once and
	# not re-translated; a heading built before a language change keeps the old language until the screen is rebuilt.
	var l := label(Slip3Locale.t(text).to_upper(), SMALL, color("muted"), HORIZONTAL_ALIGNMENT_LEFT)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.custom_minimum_size.y = 44
	return l


static func fmt_int(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var sep := Slip3Locale.group_sep()
	while s.length() > 3:
		out = sep + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


# --- Touch ---------------------------------------------------------------------------------------------------

## A finished tap on a dismiss-anywhere layer (a shade, an overlay). Act on the RELEASE, never the press: on iOS one
## touch arrives twice, as InputEventScreenTouch and then as an emulated mouse press. Closing on the touch press let
## the mouse press land on the button underneath (Sorry, Mayor's ROLL started a run, 2026-12-07; Godot 4.7.2
## scene/main/viewport.cpp). The release goes to the control that took the press, so nothing below sees any of it.
static func is_tap_release(e: InputEvent) -> bool:
	var mb := e as InputEventMouseButton
	return mb != null and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed


## Makes a ScrollContainer drag from anywhere, cards and buttons included. Godot only scrolls on touches that reach
## the ScrollContainer, and Button / PanelContainer / Control default to MOUSE_FILTER_STOP, so a drag that started on
## a card never scrolled. Every STOP control inside (now and added later) becomes PASS: the press still reaches the
## button first, then bubbles up; past the deadzone the scroll cancels the button's press, so a drag never fires a
## button (Godot 4.7.2 scene/gui/scroll_container.cpp, base_button.cpp).
static func touch_scroll(scroll: ScrollContainer, deadzone := 12) -> void:
	scroll.scroll_deadzone = deadzone
	scroll.follow_focus = false
	var on_added := func(n: Node) -> void:
		if n is Control and scroll.is_ancestor_of(n):
			_pass_tree(n)
	scroll.tree_entered.connect(func() -> void:
		for ch in scroll.get_children():
			_pass_tree(ch)
		if not scroll.get_tree().node_added.is_connected(on_added):
			scroll.get_tree().node_added.connect(on_added))
	scroll.tree_exiting.connect(func() -> void:
		if scroll.get_tree().node_added.is_connected(on_added):
			scroll.get_tree().node_added.disconnect(on_added))
	if scroll.is_inside_tree():
		scroll.tree_entered.emit()


static func _pass_tree(n: Node) -> void:
	var c := n as Control
	if c != null and not c is ScrollBar and c.mouse_filter == Control.MOUSE_FILTER_STOP:
		c.mouse_filter = Control.MOUSE_FILTER_PASS
	for ch in n.get_children():
		_pass_tree(ch)


# --- iPad ----------------------------------------------------------------------------------------------------

## Keeps UI near phone size on an iPad. With canvas_items + expand, the 720-unit-wide base fills any screen, so an
## iPad (about 2.6x a phone's width in points) drew every button 2x as big. This lowers the window's
## content_scale_factor on screens wider than a phone, so more base units fit and a centred column (column(),
## capped at UI_COLUMN_MAX) holds panels. Phones get 1.0. Call once at start; it follows rotation and resizes.
## Desktop debug: `-- --fake-ipad` previews an 11" iPad's factor.
static func fit_ui_scale(win: Window) -> void:
	var apply := func() -> void:
		var pts := _screen_points(win)
		win.content_scale_factor = ui_scale_for(pts)
	if not win.size_changed.is_connected(apply):
		win.size_changed.connect(apply)
	apply.call()


## The factor for a screen of `pts` points (portrait width x height). Pure, so tests can pin it.
## Phones (narrower than 500 pt) 1.0; wider screens sqrt(430 / width), never under GameServices.UI_SCALE_MIN.
static func ui_scale_for(pts: Vector2) -> float:
	var w := minf(pts.x, pts.y)
	if w <= 0.0 or w < 500.0:
		return 1.0
	return clampf(sqrt(430.0 / w), GameServices.UI_SCALE_MIN, 1.0)


static func _screen_points(win: Window) -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2(834, 1194) if Slip3.flag("--fake-ipad") else Vector2.ZERO
	var px := Vector2(DisplayServer.window_get_size())
	return px / maxf(DisplayServer.screen_get_scale(), 1.0)


## A full-rect container that centres its one child column, no wider than GameServices.UI_COLUMN_MAX.
## Put screens and panels inside the returned VBoxContainer; on a phone it is simply the full width.
static func column(sep := 14) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := vbox(sep)
	center.add_child(col)
	var fit := func() -> void:
		if center.is_inside_tree():
			col.custom_minimum_size.x = column_width(center.get_viewport().get_visible_rect().size.x)
	center.resized.connect(fit)
	center.tree_entered.connect(fit)
	col.set_meta("root", center)
	return col


## The width a column gets on a screen `view_w` units wide: the whole width less margins, up to UI_COLUMN_MAX.
static func column_width(view_w: float, margin := 32.0) -> float:
	return minf(view_w - margin * 2.0, GameServices.UI_COLUMN_MAX)
