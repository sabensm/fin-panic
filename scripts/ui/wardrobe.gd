class_name Wardrobe
extends Control
## The shop and dressing room in one: the swimmer on the beach above, everything they could wear below. A tap tries it on
## (nothing is spent); the big button buys it, wears it or takes it off. Shells only.

signal closed
signal try_on(outfit: Dictionary, slot: StringName)

const INK := Color("13324a")
const TABS := {
	&"hat": {"name": "Hats"},  # i18n
	&"suit": {"name": "Suits"},  # i18n
	&"eyes": {"name": "Eyes"},  # i18n
	&"face": {"name": "Face"},  # i18n
	&"arms": {"name": "Arms"},  # i18n
	&"feet": {"name": "Feet"},  # i18n
	&"tube": {"name": "Tubes"},  # i18n
	&"board": {"name": "Boards"},  # i18n
	&"skin": {"name": "Skin"},  # i18n
}
const PANEL := 0.56  ## of the height, from the bottom

var _slot: StringName = &"hat"
var _pick: StringName = &""  ## what's being tried on; "" = nothing in this slot
var _panel: PanelContainer
var _tabs := {}
var _scroll: ScrollContainer
var _grid: GridContainer
var _wallet: Label
var _pill: PanelContainer
var _name: Label
var _act: Button
var _back: Button


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_panel = Slip3Ui.card(Color("fff6e6"), 44)
	(_panel.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(24)
	add_child(_panel)
	var v := Slip3Ui.vbox(14)
	_panel.add_child(v)
	var tabs := GridContainer.new()
	tabs.columns = 5
	tabs.add_theme_constant_override("h_separation", 8)
	tabs.add_theme_constant_override("v_separation", 8)
	v.add_child(tabs)
	for slot: StringName in TABS:
		var b := Button.new()
		b.text = TABS[slot].name
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 64
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_override("font", Slip3Ui.font(900))
		b.add_theme_font_size_override("font_size", 24)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.pressed.connect(_open_slot.bind(slot))
		tabs.add_child(b)
		_tabs[slot] = b
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_scroll)
	Slip3Ui.touch_scroll(_scroll)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_scroll.add_child(_grid)
	_name = Slip3Ui.label("", 30, INK)
	v.add_child(_name)
	_act = Slip3Ui.button("", Color("2fc97e"), 40, 400)
	_act.custom_minimum_size.y = 104
	_act.pressed.connect(_do)
	v.add_child(_act)
	_back = Slip3Ui.button("BACK", Color("8d86a3"), 28, 150)
	_back.pressed.connect(close)
	add_child(_back)
	_pill = make_pill()
	_wallet = _pill.get_meta("label")
	add_child(_pill)
	resized.connect(_layout)
	_pill.resized.connect(_layout)
	_layout()


## A dark pill with a shell and a number (its label is the "label" meta).
static func make_pill() -> PanelContainer:
	var p := PanelContainer.new()
	var st := Slip3Ui.box(Color(0.05, 0.2, 0.3, 0.6), 30, false)
	st.set_content_margin_all(10)
	st.content_margin_left = 18
	st.content_margin_right = 18
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := Slip3Ui.hbox(8)
	p.add_child(h)
	h.add_child(ShellIcon.new(38.0))
	var l := Slip3Ui.label("0", 34, Color.WHITE)
	h.add_child(l)
	p.set_meta("label", l)
	return p


func _layout() -> void:
	if _panel == null:
		return
	var i := Slip3SafeArea.insets(get_viewport())
	var h := size.y * PANEL - maxf(i.w, 16.0)
	var wide := minf(size.x - 32.0, 720.0)
	_panel.custom_minimum_size = Vector2(wide, h)
	_panel.size = Vector2(wide, h)
	_panel.position = Vector2((size.x - wide) * 0.5, size.y * (1.0 - PANEL))
	_back.position = Vector2(22, maxf(i.y, 18.0) + 10.0)
	_pill.position = Vector2(size.x - _pill.size.x - 22.0, maxf(i.y, 18.0) + 18.0)


func open() -> void:
	visible = true
	var want := Shop.saving_for()
	_open_slot(Cosmetics.ITEMS[want].slot if want != &"" else &"hat")
	_layout()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _open_slot(slot: StringName) -> void:
	_slot = slot
	for s: StringName in _tabs:
		var b: Button = _tabs[s]
		var on := s == slot
		for st: String in ["normal", "hover", "pressed"]:
			var bx := Slip3Ui.box(INK if on else Color("eadfcd"), 20, false)
			bx.set_content_margin_all(6)
			b.add_theme_stylebox_override(st, bx)
		for c: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, Color.WHITE if on else INK)
	_scroll.scroll_vertical = 0
	_try(Cosmetics.outfit().get(slot, &""))


func _try(id: StringName) -> void:
	_pick = id
	if id != &"" and not Cosmetics.owned(id):
		Shop.wish(id)
	_refresh()
	var look := Cosmetics.outfit()
	if id == &"":
		look.erase(_slot)
	else:
		look[_slot] = id
	try_on.emit(look, _slot)


func _refresh() -> void:
	_wallet.text = Slip3Ui.fmt_int(Shop.wallet())
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	var worn: StringName = Cosmetics.outfit().get(_slot, &"")
	var ids := Cosmetics.in_slot(_slot)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return Shop.price(a) < Shop.price(b))
	if _slot in Cosmetics.OPTIONAL:
		ids.push_front(&"")
	for id in ids:
		_grid.add_child(_tile(id, id == worn))
	var item: Dictionary = Cosmetics.ITEMS.get(_pick, {})
	_name.text = tr(item.get("name", "")) if _pick != &"" else tr("Nothing")
	_name.visible = _name.text != ""
	_act.disabled = false
	if _pick == worn:
		_act.text = tr("WEARING IT") if _pick != &"" else tr("ALL BARE")
		_act.disabled = true
	elif _pick == &"":
		_act.text = tr("TAKE IT OFF")
	elif Cosmetics.owned(_pick):
		_act.text = tr("WEAR IT")
	elif Shop.wallet() >= Shop.price(_pick):
		_act.text = tr("BUY FOR %s") % Slip3Ui.fmt_int(Shop.price(_pick))
	else:
		_act.text = tr("%s MORE SHELLS") % Slip3Ui.fmt_int(Shop.price(_pick) - Shop.wallet())
		_act.disabled = true


func _tile(id: StringName, worn: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 150)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for st: String in ["normal", "hover", "pressed", "focus"]:
		var bx := Slip3Ui.box(Color("ffe3a3") if id == _pick else Color("f3e8d6"), 24, false)
		if id == _pick:
			bx.set_border_width_all(5)
			bx.border_color = Color("ff9f1c")
		b.add_theme_stylebox_override(st, bx)
	b.pressed.connect(func() -> void:
		Haptics.select()
		_try(id))
	var v := Slip3Ui.vbox(8)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(v)
	var sw := Swatch.new()
	sw.item = Cosmetics.ITEMS.get(id, {})
	v.add_child(sw)
	var row := Slip3Ui.hbox(6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	if worn:
		row.add_child(Slip3Ui.label("ON", 24, Color("1fa564")))
	elif id == &"" or Cosmetics.owned(id):
		row.add_child(Slip3Ui.label("Yours", 22, Color("8d86a3")))
	else:
		row.add_child(ShellIcon.new(28.0))
		row.add_child(Slip3Ui.label(Slip3Ui.fmt_int(Shop.price(id)), 26, INK if Shop.wallet() >= Shop.price(id) else Color("8d86a3")))
	return b


func _do() -> void:
	if _pick == &"":
		Cosmetics.take_off(_slot)
	elif Cosmetics.owned(_pick):
		Cosmetics.equip(_pick)
	elif Shop.buy(_pick):
		Sound.play(&"best", -5.0)
		Haptics.notify("success")
	Save.flush()
	_try(_pick)


## An item's three colours as a badge; the swimmer shows the real thing.
class Swatch extends Control:
	var item := {}

	func _init() -> void:
		custom_minimum_size = Vector2(0, 76)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 38.0, INK, true, -1.0, true)
		if item.is_empty():
			draw_circle(c, 33.0, Color("f3e8d6"), true, -1.0, true)
			draw_line(c + Vector2(-20, 20), c + Vector2(20, -20), Color("ef476f"), 8.0, true)
			return
		draw_circle(c, 33.0, Color(String(item.a)), true, -1.0, true)
		draw_circle(c, 21.0, Color(String(item.b)), true, -1.0, true)
		draw_circle(c, 10.0, Color(String(item.c)), true, -1.0, true)
