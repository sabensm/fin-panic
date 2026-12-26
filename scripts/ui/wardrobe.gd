class_name Wardrobe
extends Control
## The shop and dressing room in one: the swimmer on the beach above, one row of things to wear below, swiped sideways. A tap
## tries it on (nothing is spent); the big button buys it, wears it or takes it off.
## Two rooms, top left: the swimmer (who, body type, clothes) and the beaches. The "+" by the
## wallet and the "still need" button open the shell shop (ShellShop).
## Room kept for later (Mike, 2026-12-22): Seas as a third button top left.

signal closed
signal shells_pressed  ## they want more shells
signal try_on(outfit: Dictionary, slot: StringName)

const INK := UiBits.INK
const SLOTS: Array[StringName] = [&"who", &"body", &"hat", &"suit", &"hair", &"eyes", &"face", &"arms", &"feet", &"tube", &"board", &"skin"]
const PICKED: Array[StringName] = [&"who", &"body", &"beach"]  ## chosen, not worn
const TILE := Vector2(210, 232)
const TAB := 92.0
const ROOM := 104.0

var _slot: StringName = &"hat"
var _pick: StringName = &""  ## what's being tried on; "" = nothing in this slot
var _panel: PanelContainer
var _look: StyleBoxFlat
var _tabs := {}
var _rooms := {}  ## "swimmer", "beach" -> its button
var _rooms_box: HBoxContainer
var _tab_scroll: ScrollContainer
var _scroll: ScrollContainer
var _row: HBoxContainer
var _wallet: Label
var _pill: PanelContainer
var _name: Label
var _act: Button
var _act_words: Label
var _act_shell: ShellIcon
var _act_price: Label
var _back: Button
var _plus: Button
var _short := false  ## the big button leads to the shell shop


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_panel = PanelContainer.new()
	_look = sheet_look()
	_look.content_margin_left = 0
	_look.content_margin_right = 0
	_panel.add_theme_stylebox_override("panel", _look)
	add_child(_panel)
	var v := Slip3Ui.vbox(12)
	_panel.add_child(v)
	_tab_scroll = _side_scroll()
	v.add_child(_tab_scroll)
	var tabs := _padded(_tab_scroll, 10)
	for slot in SLOTS:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(TAB, TAB)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var p := UiBits.picture(TAB - 20.0)
		p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		b.add_child(p)
		b.set_meta("pic", p)
		b.pressed.connect(func() -> void:
			Haptics.select()
			_open_slot(slot))
		tabs.add_child(b)
		_tabs[slot] = b
	_name = Faces.set_on(Slip3Ui.label("", 36, INK), Faces.head())
	v.add_child(_name)
	_scroll = _side_scroll()
	v.add_child(_scroll)
	_row = _padded(_scroll, 14)
	var foot := MarginContainer.new()
	foot.add_theme_constant_override("margin_left", 36)
	foot.add_theme_constant_override("margin_right", 36)
	foot.add_theme_constant_override("margin_top", 10)
	v.add_child(foot)
	var h := Slip3Ui.hbox(16)
	foot.add_child(h)
	_back = Slip3Ui.button("", UiBits.NAVY, 28, 128)
	UiBits.paint(_back, UiBits.NAVY)
	_back.custom_minimum_size.y = 124
	_back.pressed.connect(close)
	_back.draw.connect(func() -> void:
		var c := _back.size * 0.5 + Vector2(-3, -5)
		_back.draw_polyline(PackedVector2Array([c + Vector2(14, -26), c + Vector2(-14, 0), c + Vector2(14, 26)]), Color.WHITE, 13.0, true))
	h.add_child(_back)
	_act = Slip3Ui.button("", UiBits.GREEN, 44)
	UiBits.paint(_act, UiBits.GREEN)
	_act.add_theme_stylebox_override("disabled", Slip3Ui.box(Color("8d86a3"), 38, false, 0))
	_act.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_act.custom_minimum_size.y = 124
	_act.pressed.connect(_do)
	h.add_child(_act)
	var words := Slip3Ui.hbox(10)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	words.offset_bottom = -8
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_act.add_child(words)
	_act_words = Faces.set_on(Slip3Ui.label("", 44, Color.WHITE), Faces.shout())
	_act_words.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_act_shell = ShellIcon.new(62.0)
	_act_price = Faces.set_on(Slip3Ui.label("", 44, Color.WHITE), Faces.shout())
	_act_price.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for c: Control in [_act_words, _act_shell, _act_price]:
		words.add_child(c)
	_rooms_box = Slip3Ui.hbox(12)
	for room: StringName in [&"swimmer", &"beach"]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(ROOM, ROOM)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var p := UiBits.picture(ROOM - 16.0)
		p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		b.add_child(p)
		b.set_meta("pic", p)
		b.pressed.connect(func() -> void:
			Haptics.select()
			_open_slot(&"beach" if room == &"beach" else &"who"))
		_rooms_box.add_child(b)
		_rooms[room] = b
	add_child(_rooms_box)
	_pill = make_pill()
	_wallet = _pill.get_meta("label")
	add_child(_pill)
	_plus = Slip3Ui.button("", UiBits.GREEN, 28)
	UiBits.paint(_plus, UiBits.GREEN, Color.WHITE, 32, 8)
	_plus.custom_minimum_size = Vector2(88, 88)
	_plus.size = Vector2(88, 88)
	_plus.draw.connect(func() -> void:
		var c := _plus.size * 0.5 + Vector2(0, -4)
		for d: Vector2 in [Vector2(18, 0), Vector2(0, 18)]:
			_plus.draw_line(c - d, c + d, Color.WHITE, 11.0, true))
	_plus.pressed.connect(func() -> void: shells_pressed.emit())
	add_child(_plus)
	Store.changed.connect(func() -> void:
		if visible:
			_refresh())
	resized.connect(_layout)
	_pill.resized.connect(_layout)
	_panel.resized.connect(_layout)
	_layout()


## A cream sheet that rises from the bottom edge: round at the top only.
static func sheet_look() -> StyleBoxFlat:
	var st := Slip3Ui.box(UiBits.CREAM, 56, true)
	st.corner_radius_bottom_left = 0
	st.corner_radius_bottom_right = 0
	st.content_margin_top = 26
	return st


static func _side_scroll() -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Slip3Ui.touch_scroll(s)
	return s


## A row inside a side scroll, starting in line with the buttons below but free to run off both edges.
static func _padded(scroll: ScrollContainer, gap: int) -> HBoxContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 36)
	m.add_theme_constant_override("margin_right", 36)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(m)
	var h := Slip3Ui.hbox(gap)
	m.add_child(h)
	return h


## A cream pill with a shell and a number (its label is the "label" meta).
static func make_pill() -> PanelContainer:
	var p := PanelContainer.new()
	var st := Slip3Ui.box(UiBits.CREAM, 32, false)
	st.set_content_margin_all(8)
	st.content_margin_left = 14
	st.content_margin_right = 18
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := Slip3Ui.hbox(8)
	p.add_child(h)
	h.add_child(ShellIcon.new(46.0))
	var l := Faces.set_on(Slip3Ui.label("0", 34, INK), Faces.head())
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	h.add_child(l)
	p.set_meta("label", l)
	return p


func _layout() -> void:
	if _pill == null:
		return
	var i := Slip3SafeArea.insets(get_viewport())
	_look.content_margin_bottom = maxf(i.w, 24.0) + 8.0
	_tab_scroll.custom_minimum_size.y = TAB
	_scroll.custom_minimum_size.y = TILE.y
	var wide := minf(size.x, 720.0)
	var h := _panel.get_combined_minimum_size().y
	_panel.custom_minimum_size.x = wide
	_panel.size = Vector2(wide, h)
	_panel.position = Vector2((size.x - wide) * 0.5, size.y - h)
	_rooms_box.position = Vector2(22.0, maxf(i.y, 18.0) + 10.0)
	var top := maxf(i.y, 18.0) + 10.0
	_plus.position = Vector2(size.x - _plus.size.x - 22.0, top)
	var right := _plus.position.x - 10.0 if _plus.visible else size.x - 22.0
	_pill.position = Vector2(right - _pill.size.x, top + (_plus.size.y - _pill.size.y) * 0.5)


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
	_tab_scroll.visible = slot != &"beach"
	for room: StringName in _rooms:
		for st: String in ["normal", "hover", "pressed"]:
			_rooms[room].add_theme_stylebox_override(st, Slip3Ui.box(UiBits.NAVY if (room == &"beach") == (slot == &"beach") else UiBits.CREAM, 30, false))
	for s: StringName in _tabs:
		var b: Button = _tabs[s]
		for st: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, Slip3Ui.box(UiBits.NAVY if s == slot else UiBits.SAND, 28, false))
	_try(Cosmetics.outfit().get(slot, &""))
	if _tabs.has(slot):
		_show_in(_tab_scroll, _tabs[slot], true)
	_layout.call_deferred()  # the beaches have no tabs: a shorter sheet


func _try(id: StringName) -> void:
	_pick = id
	if id != &"" and not Cosmetics.owned(id):
		Shop.wish(id)
	_refresh()
	var look := Cosmetics.outfit(id if _slot == &"who" else &"")
	if id == &"":
		look.erase(_slot)
	else:
		look = Cosmetics.put_on(look, id)
	try_on.emit(look, _slot)


func _refresh() -> void:
	_wallet.text = Slip3Ui.fmt_int(Shop.wallet())
	_plus.visible = Deals.open()
	_short = false
	UiBits.paint(_act, UiBits.GREEN)
	var outfit := Cosmetics.outfit()
	var who: StringName = outfit[&"who"]
	for s: StringName in _tabs:  # each tab wears what they wear
		var all := Cosmetics.in_slot(s, who)
		_tabs[s].visible = not all.is_empty()
		if not all.is_empty():
			(_tabs[s].get_meta("pic") as TextureRect).texture = _pic_of(outfit.get(s, all[0]), outfit) if outfit.get(s) != &"hat_none" else UiPics.pic(&"hat_red")
	(_rooms[&"swimmer"].get_meta("pic") as TextureRect).texture = UiPics.pic(who)
	(_rooms[&"beach"].get_meta("pic") as TextureRect).texture = UiPics.pic(outfit[&"beach"])
	var new_slot: bool = _row.get_meta("slot", &"") != _slot
	_row.set_meta("slot", _slot)
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	var worn: StringName = outfit.get(_slot, &"")
	var ids := Cosmetics.in_slot(_slot, who)
	if _slot in PICKED:
		ids = Cosmetics.in_slot(_slot)
	else:
		ids.sort_custom(func(a: StringName, b: StringName) -> bool: return Shop.price(a) < Shop.price(b))
	if _slot in Cosmetics.OPTIONAL and not (_slot == &"hair" and who == &"who_her"):
		ids.push_front(&"")
	for id in ids:
		var t := _tile(id, id == worn)
		_row.add_child(t)
		if id == _pick:
			_show_in(_scroll, t, new_slot)
	var item: Dictionary = Cosmetics.ITEMS.get(_pick, {})
	if _pick == &"":
		_name.text = "Nothing"
	else:
		_name.text = tr("Hood Up") if _pick == &"hat_none" and Cosmetics.has_hood(outfit[&"suit"]) else tr("No Hat") if _pick == &"hat_none" and outfit.has(&"hair") else item.get("name", tr("Skin"))
	_act.disabled = false
	var price := 0
	if _pick == worn:
		_say_act(tr("CHOSEN") if _slot in PICKED else (tr("WEARING IT") if _pick != &"" else tr("ALL BARE")))
		_act.disabled = true
	elif _pick == &"":
		_say_act(tr("TAKE IT OFF"))
	elif Cosmetics.owned(_pick):
		_say_act(tr("CHOOSE") if _slot in PICKED else tr("WEAR IT"))
	elif Shop.wallet() >= Shop.price(_pick):
		price = Shop.price(_pick)
		_say_act(tr("BUY"), Slip3Ui.fmt_int(price))
	else:
		_say_act(tr("STILL NEED"), Slip3Ui.fmt_int(Shop.price(_pick) - Shop.wallet()))
		_short = Deals.open()
		_act.disabled = not _short
		UiBits.paint(_act, UiBits.NAVY)


func _say_act(words: String, shells := "") -> void:
	UiBits.fit(_act_words, words, 44, 430.0 if shells == "" else 270.0)
	_act_shell.visible = shells != ""
	_act_price.visible = shells != ""
	_act_price.text = shells


## Slides a row so this one is in the middle.
func _show_in(scroll: ScrollContainer, what: Control, at_once: bool) -> void:
	await get_tree().process_frame  # its place is only known once the row is laid out
	if not is_instance_valid(what):
		return
	var to := maxi(0, int(what.position.x + 36.0 + what.size.x * 0.5 - scroll.size.x * 0.5))
	if at_once:
		scroll.scroll_horizontal = to
	else:
		create_tween().tween_property(scroll, "scroll_horizontal", to, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _tile(id: StringName, worn: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = TILE
	for st: String in ["normal", "hover", "pressed", "focus"]:
		var bx := Slip3Ui.box(Color.WHITE if id == _pick else UiBits.SAND, 32, false)
		if id == _pick:
			bx.set_border_width_all(7)
			bx.border_color = UiBits.NAVY
		b.add_theme_stylebox_override(st, bx)
	b.pressed.connect(func() -> void:
		Haptics.select()
		_try(id))
	var v := Slip3Ui.vbox(6)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(v)
	var pic := _pic_of(id, Cosmetics.outfit()) if id != &"" else null
	if pic:
		var p := UiBits.picture(148.0)
		p.texture = pic
		v.add_child(p)
	else:
		v.add_child(Bare.new())
	var row := Slip3Ui.hbox(6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.custom_minimum_size.y = 42
	v.add_child(row)
	if worn:
		row.add_child(Slip3Ui.label(tr("Chosen") if _slot in PICKED else tr("Wearing"), 25, Color("14804a")))
	elif id == &"" or Cosmetics.owned(id):
		row.add_child(Slip3Ui.label("Yours", 25, Color(INK, 0.75)))
	else:
		row.add_child(ShellIcon.new(42.0))
		var l := Slip3Ui.label(Slip3Ui.fmt_int(Shop.price(id)), 30, INK if Shop.wallet() >= Shop.price(id) else Color(INK, 0.6))
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		row.add_child(l)
	return b


## An item's picture on this swimmer. Null = "nothing" (no hat over a head of hair).
static func _pic_of(id: StringName, outfit: Dictionary) -> Texture2D:
	if id == &"hat_none" and Cosmetics.has_hood(outfit[&"suit"]):
		return UiPics.pic(outfit[&"suit"])
	if id == &"hat_none" and outfit.has(&"hair"):
		return null
	if String(id).begins_with("body_"):
		return UiPics.pic(StringName(id + ("_her" if outfit[&"who"] == &"who_her" else "_him")))
	return UiPics.pic(id)


func _do() -> void:
	if _short:
		shells_pressed.emit()
		return
	if _pick == &"":
		Cosmetics.take_off(_slot)
		Feel.play(&"wear")
	elif Cosmetics.owned(_pick):
		Cosmetics.equip(_pick)
		Feel.play(&"wear")
	elif Shop.buy(_pick):
		Feel.play(&"buy")
		Haptics.notify("success")
		Analytics.track(&"item_bought", {"item": String(_pick), "slot": String(_slot), "price": Shop.price(_pick)})
	Save.flush()
	_try(_pick)


## "Nothing in this slot".
class Bare extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(148, 148)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_arc(c, 44.0, 0.0, TAU, 48, Color(UiBits.INK, 0.45), 11.0, true)
		draw_line(c + Vector2(-30, 30), c + Vector2(30, -30), Color(UiBits.INK, 0.45), 11.0, true)
