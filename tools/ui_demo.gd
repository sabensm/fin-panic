extends Control
## Try the screen kit on the Mac: every sheet, the safe area and a share card, with the template's own look.
##   godot --path . res://tools/ui_demo.tscn --resolution 390x844 -- --fake-notch
##   godot --path . res://tools/ui_demo.tscn --resolution 820x1180 -- --fake-ipad
## Debug builds fake the store (GameServices.PRODUCTS prices), so the store sheet shows rows once products exist.

var _layer: CanvasLayer


func _ready() -> void:
	Slip3Ui.fit_ui_scale(get_window())
	theme = Slip3Ui.theme()
	var bg := ColorRect.new()
	bg.color = Color("9fd3ff")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var safe := Slip3SafeArea.new()
	add_child(safe)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	safe.add_child(scroll)
	var col := Slip3Ui.vbox(20)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	Slip3Ui.touch_scroll(scroll)
	col.add_child(Slip3Ui.label("Screen kit", Slip3Ui.TITLE))
	col.add_child(Slip3Ui.label("The top and bottom of this list stay clear of the notch and the home bar.",
		Slip3Ui.SMALL, Color(-1, -1, -1), HORIZONTAL_ALIGNMENT_CENTER, true))
	_add(col, "SETTINGS", _settings)
	_add(col, "STORE", func() -> void: _sheet(Slip3StoreSheet.new()).open())
	_add(col, "OFFER", _offer)
	_add(col, "SHARE CARD", _share)
	_add(col, "A LONG SHEET (SCROLLS)", _long)
	for i in 12:
		_add(col, "Filler button %d (drag me to scroll)" % (i + 1), func() -> void: pass)
	_layer = CanvasLayer.new()
	_layer.layer = 10
	add_child(_layer)


func _add(col: VBoxContainer, text: String, f: Callable) -> void:
	var b := Slip3Ui.button(text)
	b.pressed.connect(f)
	col.add_child(b)


func _sheet(s: Slip3Sheet) -> Slip3Sheet:
	_layer.add_child(s)
	return s


func _settings() -> void:
	var s := _sheet(Slip3Settings.new()) as Slip3Settings
	s.add_section("Game", [Slip3Ui.switch_row("Screen shake",
		func() -> bool: return bool(Save.local("demo_shake", true)),
		func(on: bool) -> void: Save.set_local("demo_shake", on))])
	s.open()


func _offer() -> void:
	var s := _sheet(Slip3StoreSheet.new()) as Slip3StoreSheet
	var id: StringName = GameServices.PRODUCTS.keys()[0] if not GameServices.PRODUCTS.is_empty() else &"none"
	s.offer(id, "Starter Pack", ["No more ad breaks", "500 coins to spend now"])
	s.open()


func _share() -> void:
	var card := Slip3ShareCard.basic_card("12,345", "YARDS", "Think you can beat it?")
	var path := await Slip3ShareCard.render(self, card)
	print("share card: ", path)
	await Slip3ShareCard.share(path, "I hit it 12,345 yards!")


func _long() -> void:
	var s := _sheet(Slip3Sheet.new())
	s.body.add_child(Slip3Ui.label("Forty rows", Slip3Ui.TITLE))
	for i in 40:
		var b := Slip3Ui.button("Row %d" % (i + 1), Slip3Ui.color("muted"))
		b.pressed.connect(func() -> void: print("tapped row ", i + 1))
		s.body.add_child(b)
	s.open()
