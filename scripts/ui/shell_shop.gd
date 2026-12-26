class_name ShellShop
extends Slip3StoreSheet
## The real-money shop: shell packs, the Shell Doubler and Remove Ads; the starter pack on top while it's on offer. Or, with
## pitch(), only the starter pack. Opened from the wardrobe's "+" and its "still need" button (bible UI-3). Buying, restoring and
## prices are the kit's Store.

const INK := UiBits.INK

var _wallet: Label


func _ready() -> void:
	super()
	Store.changed.connect(_count)
	Store.purchase_finished.connect(func(id: StringName, ok: bool) -> void:
		if ok:
			Feel.play(&"bank" if id in Deals.PACKS or id == Deals.STARTER else &"buy")
			Haptics.notify("success"))


func _build_list() -> void:
	body.add_theme_constant_override("separation", 14)
	var top := Slip3Ui.hbox(12)
	var title := Slip3Ui.label("Shell shop", 44, INK, HORIZONTAL_ALIGNMENT_LEFT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var pill := Wardrobe.make_pill()
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	(pill.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = UiBits.SAND
	_wallet = pill.get_meta("label")
	top.add_child(pill)
	var x := _button("", UiBits.NAVY, 28)
	x.custom_minimum_size = Vector2(88, 88)
	x.draw.connect(func() -> void:
		var c := x.size * 0.5 + Vector2(0, -4)
		for d: Vector2 in [Vector2(15, 15), Vector2(15, -15)]:
			x.draw_line(c - d, c + d, Color.WHITE, 10.0, true))
	x.pressed.connect(close)
	top.add_child(x)
	body.add_child(top)
	if Deals.starter_left() > 0:
		body.add_child(_starter_row())
	for ids: Array in [Deals.PACKS.slice(0, 3), Deals.PACKS.slice(3)]:
		var row := Slip3Ui.hbox(12)
		for id: StringName in ids:
			row.add_child(_pack(id))
		body.add_child(row)
	body.add_child(_perk(Deals.DOUBLER, "Shell Doubler", tr("Every shell you earn counts twice, for good")))
	body.add_child(_perk(Deals.NO_ADS, "Remove Ads", "No ads between swims"))
	var restore := Slip3Ui.link("Restore purchases", Slip3Ui.SMALL)
	restore.pressed.connect(func() -> void:
		restore.disabled = true
		Store.restore()
		await Store.restored
		restore.disabled = false)
	body.add_child(restore)
	_footer()
	_count()


## Only the starter pack, big. Call before open().
func pitch() -> void:
	_offer_id = Deals.STARTER
	body.add_theme_constant_override("separation", 16)
	body.add_child(Faces.set_on(_line("New Swimmer Pack", 50), Faces.shout()))
	body.add_child(_line(_time_left(), 28))
	var row := Slip3Ui.hbox(14)
	for part: Array in [[Pile.new(9, 150.0), tr("%s shells") % Slip3Ui.fmt_int(Deals.STARTER_SHELLS)], [NoAds.new(150.0), tr("No ads between swims")]]:
		var card_ := _well()
		card_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := Slip3Ui.vbox(8)
		(part[0] as Control).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(part[0])
		var l := _line(part[1], 28)
		l.custom_minimum_size.y = 76
		v.add_child(l)
		card_.add_child(v)
		row.add_child(card_)
	body.add_child(row)
	if Deals.starter_saves() >= 10:
		body.add_child(_line(tr("Worth %s · Save %d%%") % [Store.format_price(Deals.starter_worth(), Deals.STARTER), Deals.starter_saves()], 30))
	var b := _buy_button(Deals.STARTER)
	b.add_theme_font_size_override("font_size", 52)
	b.custom_minimum_size.y = 124
	body.add_child(b)
	var later := Slip3Ui.link("Not now", Slip3Ui.BODY)
	later.pressed.connect(close)
	body.add_child(later)
	_footer()


func _time_left() -> String:
	return tr("One time only · %d h left") % _hours()


func _hours() -> int:
	return maxi(1, ceili(Deals.starter_left() / 3600.0))


func _count() -> void:
	if _wallet != null:
		_wallet.text = Slip3Ui.fmt_int(Shop.wallet())


## A line of (already translated or literal) centred ink text that may wrap.
func _line(text: String, px: int) -> Label:
	var l := Slip3Ui.label(tr(text), px, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


func _well(c := UiBits.SAND) -> PanelContainer:
	var p := PanelContainer.new()
	var st := Slip3Ui.box(c, 30, false)
	st.set_content_margin_all(14)
	p.add_theme_stylebox_override("panel", st)
	return p


func _button(text: String, c: Color, px: int) -> Button:
	var b := Slip3Ui.button(text, c, px)
	UiBits.paint(b, c, Color.WHITE, 28, 8)
	return b


## The kit's price button, in the game's text face (small slanted prices blur).
func _price_button(id: StringName, wide: float) -> Button:
	var b := _buy_button(id)
	b.add_theme_font_override("font", Faces.text())
	b.custom_minimum_size.x = wide
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


func _pack(id: StringName) -> Control:
	var p := _well()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = 1.0
	var v := Slip3Ui.vbox(6)
	p.add_child(v)
	var pile := Pile.new([1, 3, 6, 10, 16][Deals.PACKS.find(id)], 100.0)
	pile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(pile)
	var n := Faces.set_on(Slip3Ui.label(Slip3Ui.fmt_int(int(Store.product(id).amount)), 38, INK), Faces.head())
	n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(n)
	v.add_child(_price_button(id, 130.0))
	return p


func _perk(id: StringName, name_: String, words: String) -> Control:
	var p := _well()
	var h := Slip3Ui.hbox(14)
	p.add_child(h)
	h.add_child(Twice.new(76.0) if id == Deals.DOUBLER else NoAds.new(76.0))
	h.add_child(_words(name_, words))
	h.add_child(_price_button(id, 150.0))
	return p


func _starter_row() -> Control:
	var p := _well(UiBits.GOLD)
	var h := Slip3Ui.hbox(14)
	p.add_child(h)
	h.add_child(Pile.new(6, 76.0))
	h.add_child(_words("New Swimmer Pack", tr("%s shells") % Slip3Ui.fmt_int(Deals.STARTER_SHELLS) + " + " + tr("Remove Ads") + "\n" + tr("%d h left") % _hours()))
	h.add_child(_price_button(Deals.STARTER, 150.0))
	Store.changed.connect(func() -> void: p.visible = Deals.starter_left() > 0)
	return p


func _words(head: String, sub: String) -> Control:
	var v := Slip3Ui.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var a := Faces.set_on(Slip3Ui.label(tr(head), 30, INK, HORIZONTAL_ALIGNMENT_LEFT, true), Faces.head())
	var b := Slip3Ui.label(tr(sub), 23, Color(INK, 0.85), HORIZONTAL_ALIGNMENT_LEFT, true)
	for l: Label in [a, b]:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		v.add_child(l)
	return v


# --- Pictures ----------------------------------------------------------------------------------------------------------

## A heap of gold shells, wider at the bottom.
class Pile extends Control:
	var _n: int

	func _init(n: int, px: float) -> void:
		_n = n
		custom_minimum_size = Vector2(px * 1.25, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var rows: Array[int] = []  # bottom row first
		var left := _n
		var wide := ceili((sqrt(8.0 * _n + 1.0) - 1.0) * 0.5)
		while left > 0:
			rows.append(mini(wide, left))
			left -= wide
			wide = maxi(1, wide - 1)
		var px := minf(size.y / (0.55 + 0.45 * rows.size()), size.x / (0.4 + 0.6 * rows[0]))
		var tex := UiPics.pic(&"pickup_shell")
		var tall := px * (0.55 + 0.45 * rows.size())
		for r in range(rows.size() - 1, -1, -1):  # the front row is drawn last
			for i in rows[r]:
				var at := Vector2(size.x * 0.5 + (i - (rows[r] - 1) * 0.5) * px * 0.6, size.y * 0.5 + tall * 0.5 - px * (0.5 + 0.45 * r))
				draw_set_transform(at, sin(i * 2.3 + r * 1.7) * 0.28)
				draw_texture_rect(tex, Rect2(Vector2(-px, -px) * 0.5, Vector2(px, px)), false)


## Two shells and "x2".
class Twice extends Control:
	func _init(px: float) -> void:
		custom_minimum_size = Vector2(px * 1.25, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var px := size.y
		draw_texture_rect(UiPics.pic(&"pickup_shell"), Rect2(0, 0, px, px), false)
		var at := Vector2(size.x - px * 0.3, size.y - px * 0.28)
		draw_circle(at, px * 0.3, UiBits.NAVY, true, -1.0, true)
		var fs := int(px * 0.32)
		var w := Faces.text().get_string_size("×2", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(Faces.text(), at + Vector2(-w * 0.5, fs * 0.36), "×2", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


## A little screen with a play sign, crossed out.
class NoAds extends Control:
	func _init(px: float) -> void:
		custom_minimum_size = Vector2(px * 1.25, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var u := size.y / 100.0
		draw_style_box(Slip3Ui.box(UiBits.NAVY, int(16 * u), false), Rect2(c - Vector2(50, 36) * u, Vector2(100, 72) * u))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-13, -19) * u, c + Vector2(20, 0) * u, c + Vector2(-13, 19) * u]), Color.WHITE)
		draw_line(c + Vector2(-44, 40) * u, c + Vector2(44, -40) * u, UiBits.CREAM, 22.0 * u, true)
		draw_line(c + Vector2(-46, 42) * u, c + Vector2(46, -42) * u, UiBits.CORAL, 12.0 * u, true)
