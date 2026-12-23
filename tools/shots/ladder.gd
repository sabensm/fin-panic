extends Node
## The ladder sheet and the "pick your beach" mockup, from clean stills in tools/out/title/<id>_clean.png
## (NOHUD=1 NAME=<id>_clean tools/shots/title.sh <id>).   godot --path . res://tools/shots/ladder.tscn -> tools/out/ladder.png, picker.png

const SHELLS_A_RUN := 20  ## what the bots earn, goals included: 16-22 (tools/tests/shells_test.gd)
const ROWS := [  # id, name, after, reason to run, price, note
	["home", "Lazy Crab Bay", "Today's beach · FINISHED", "A crab pinches the tapping toe and hangs on.", 0, "Made up."],
	["cape", "Waddle Cove", "Penguin beach, flat mountain (Cape Town) · FINISHED", "A penguin whips the towel out from under them.", 300, "Natural landmarks. No rights concern found."],
	["crater", "Longboard Bay", "Surf beach under a crater (Waikiki)", "Their surfboard slides off to sea without them.", 500, "Natural landmark, made-up hotels. No rights concern found."],
	["tortoise", "Slowcoach Bay", "Granite and leaning palms (Seychelles)", "The boulder they nap on is a giant tortoise. It gets up.", 800, "Natural landmark. No rights concern found."],
	["towers", "Monkey Tower Bay", "Limestone towers (Thailand)", "Monkeys up in the trees start lobbing coconuts.", 1100, "The boat's ribbons honour its spirit: keep respectful, or leave out."],
	["loaf", "Windy Loaf Bay", "City bay at sunset (Rio)", "A gust takes the parasol, with them holding on.", 1400, "No Christ statue (rights claimed), no cable car."],
	["steps", "Nine Cats Bay", "White and blue village (Greek islands)", "A cat slowly pushes a flowerpot off the wall.", 1900, "Traditional style, own layout. No rights concern found."],
	["puffin", "Midnight Sun Bay", "Black sand and basalt (Iceland) · my addition", "A fat seal lands on the other end of the plank.", 2400, "Natural landmarks, but not researched yet."],
	["jade", "Hammock Lagoon", "Jagged green peak, huts on stilts (Bora Bora)", "The hammock winds up, spins, and fires them out.", 3000, "Natural landmark, generic huts. No rights concern found."],
	["palace", "The Pearl Palace", "Grand prize: pink palace (Bahamas)", "The fountains go off one by one. The last is under them.", 5000, "Own silhouette: one shell-topped gate, domed tiers, no twin towers or bridge. Worth a lawyer's look."],
]


func _ready() -> void:
	await _shoot(_sheet(), Vector2i(2600, 2010), "ladder")
	await _shoot(_picker(), Vector2i(720, 1560), "picker")
	get_tree().quit()


func _shoot(c: Control, px: Vector2i, file: String) -> void:
	var v := SubViewport.new()
	v.size = px
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	c.size = px
	v.add_child(c)
	for i in 6:
		await get_tree().process_frame
	v.get_texture().get_image().save_png("res://tools/out/%s.png" % file)
	print("SAVED ", file)
	v.queue_free()


func _still(id: String, crop: Rect2) -> TextureRect:
	var a := AtlasTexture.new()
	var img := Image.load_from_file("res://tools/out/title/%s_clean.png" % id)
	a.atlas = ImageTexture.create_from_image(img)
	a.region = crop
	var t := TextureRect.new()
	t.texture = a
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	return t


func _put(p: Control, c: Control, r: Rect2) -> Control:
	p.add_child(c)
	c.position = r.position
	c.size = r.size
	return c


func _text(p: Control, s: String, fs: int, r: Rect2, col := UiBits.INK, mid := false) -> Label:
	var l := Slip3Ui.label("", fs, col)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = s
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if mid else HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_put(p, l, r)
	return l


func _card(p: Control, r: Rect2, col: Color, radius := 28) -> Panel:
	var c := Panel.new()
	c.add_theme_stylebox_override("panel", Slip3Ui.box(col, radius, true, 0))
	_put(p, c, r)
	return c


func _shell(p: Control, at: Vector2, px: float) -> void:
	_put(p, ShellIcon.new(px), Rect2(at, Vector2(px, px)))


func _sheet() -> Control:
	var c := ColorRect.new()
	c.color = Color("cfeefa")
	_text(c, "Ten beaches, cheapest to grandest", 64, Rect2(60, 36, 1700, 90))
	_text(c, "Lazy Crab Bay and Waddle Cove are finished; the rest are rough blockouts. Prices are suggestions: a run earns about %d shells, and today's dearest item costs 350." % SHELLS_A_RUN, 30, Rect2(60, 118, 2480, 50))
	for i in ROWS.size():
		var row: Array = ROWS[i]
		var card := _card(c, Rect2(60 + (i % 5) * 500, 190 + (i / 5) * 900, 480, 870), UiBits.CREAM)
		_put(card, _still(row[0], Rect2(0, 330, 600, 560)), Rect2(16, 16, 448, 418))
		_text(card, "%d. %s" % [i + 1, row[1]], 36, Rect2(24, 446, 440, 46))
		_text(card, row[2], 24, Rect2(24, 494, 440, 64), Color(UiBits.INK, 0.72))
		_text(card, row[3], 27, Rect2(24, 562, 440, 80))
		if row[4] == 0:
			_text(card, "Free", 40, Rect2(24, 664, 440, 50), Color("1a8a4c"))
		else:
			_shell(card, Vector2(20, 660), 56)
			_text(card, Slip3Ui.fmt_int(row[4]), 40, Rect2(84, 664, 200, 50))
			_text(card, "about %d runs" % roundi(float(row[4]) / SHELLS_A_RUN), 26, Rect2(226, 676, 240, 40), Color(UiBits.INK, 0.72))
		_text(card, row[5], 22, Rect2(24, 734, 440, 120), Color(UiBits.INK, 0.72))
	return c


func _postcard(p: Control, i: int, mid: Vector2, wide: float, tilt: float, owned: bool) -> void:
	var row: Array = ROWS[i]
	var tall := wide * 1.32
	var card := _card(p, Rect2(mid - Vector2(wide, tall) * 0.5, Vector2(wide, tall)), Color.WHITE, 22)
	card.pivot_offset = Vector2(wide, tall) * 0.5
	card.rotation = deg_to_rad(tilt)
	var k := wide / 500.0
	_put(card, _still(row[0], Rect2(0, 290, 600, 640)), Rect2(22 * k, 22 * k, wide - 44 * k, wide * 1.07 - 44 * k))
	_text(card, row[1], int(42 * k), Rect2(10, wide * 1.06, wide - 20, 60 * k), UiBits.INK, true)
	if owned:
		_text(card, "You've been here", int(28 * k), Rect2(10, wide * 1.18, wide - 20, 40 * k), Color("1a8a4c"), true)
	else:
		_shell(card, Vector2(wide * 0.5 - 92 * k, wide * 1.165), 54 * k)
		_text(card, Slip3Ui.fmt_int(row[4]), int(38 * k), Rect2(wide * 0.5 - 28 * k, wide * 1.175, 200 * k, 50 * k))


func _picker() -> Control:
	var c := ColorRect.new()
	c.color = Color("8fd8f2")
	c.clip_contents = true
	var head := _text(c, "Where to?", 72, Rect2(0, 120, 720, 90), Color.WHITE, true)
	var ls := LabelSettings.new()
	ls.font = load("res://assets/fonts/fredoka-700.woff2")
	ls.font_size = 72
	ls.outline_size = 22
	ls.outline_color = UiBits.INK
	head.label_settings = ls
	var purse := _card(c, Rect2(520, 40, 170, 68), UiBits.CREAM, 34)
	_shell(purse, Vector2(14, 8), 52)
	_text(purse, "412", 36, Rect2(76, 12, 90, 50))
	_postcard(c, 0, Vector2(20, 640), 440, -7, true)
	_postcard(c, 2, Vector2(700, 640), 440, 7, false)
	_postcard(c, 1, Vector2(360, 620), 520, -1.5, false)
	for i in ROWS.size():  # the whole set: what you own is in colour, the rest is still to come
		var at := Vector2(62 + (i % 5) * 122, 1010 + (i / 5) * 132)
		var chip := _card(c, Rect2(at, Vector2(108, 116)), UiBits.NAVY if i == 1 else Color.WHITE, 18)
		var pic := _put(chip, _still(ROWS[i][0], Rect2(0, 330, 600, 640)), Rect2(7, 7, 94, 102))
		if i > 1:
			pic.modulate = Color(0.62, 0.72, 0.84)
	var go := Slip3Ui.button("", UiBits.CORAL, 44)
	UiBits.paint(go, UiBits.CORAL)
	go.text = "Buy a ticket"
	_put(c, go, Rect2(190, 1330, 490, 130))
	var back := Slip3Ui.button("", UiBits.NAVY, 44)
	UiBits.paint(back, UiBits.NAVY)
	back.text = "<"
	_put(c, back, Rect2(40, 1330, 130, 130))
	return c
