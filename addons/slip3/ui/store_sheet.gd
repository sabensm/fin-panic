class_name Slip3StoreSheet
extends Slip3Sheet
## The store: every product in GameServices.PRODUCTS (skip one with "hidden": true) with its App Store price, a
## Restore button, and the links Apple asks for. Or, with offer(), one product's pitch with a "Not now" (a starter
## pack after a good run, Remove Ads after an interstitial).
##
##   var s := Slip3StoreSheet.new(); add_child(s); s.open()
##   var o := Slip3StoreSheet.new(); add_child(o)
##   o.offer(&"starter", "Starter Pack", ["No ads, ever", "500 coins"]); o.open()
## Buying goes through Store.buy; the kit grants packs (GameServices.grant_pack) and saves. The sheet closes itself
## after a successful buy in offer() mode, and stays open (showing OWNED) in the list.

var _rows := {}  # id -> Button
var _offer_id: StringName = &""


func _ready() -> void:
	super()
	Store.start()
	Store.load_prices()
	Store.changed.connect(_refresh)
	Store.purchase_finished.connect(_on_bought)


func open() -> void:
	if _offer_id == &"" and _rows.is_empty():
		_build_list()
	_refresh()
	Analytics.track(&"store_opened", {"offer": String(_offer_id)})
	super()


## One product's pitch: headline, up to four plain points, its price button, Not now. Call before open().
func offer(id: StringName, headline: String, points: Array) -> void:
	_offer_id = id
	body.add_child(Slip3Ui.label(headline, Slip3Ui.TITLE))
	for p: Variant in points:
		body.add_child(Slip3Ui.label("•  " + tr(str(p)), Slip3Ui.BODY, Color(-1, -1, -1), HORIZONTAL_ALIGNMENT_LEFT, true))
	body.add_child(Slip3Ui.spacer(8))
	body.add_child(_buy_button(id))
	var later := Slip3Ui.link("Not now", Slip3Ui.BODY)
	later.pressed.connect(close)
	body.add_child(later)
	_footer()


func _build_list() -> void:
	var top := Slip3Ui.hbox()
	var title := Slip3Ui.label("Store", Slip3Ui.TITLE, Color(-1, -1, -1), HORIZONTAL_ALIGNMENT_LEFT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var done := Slip3Ui.button("DONE", Color(-1, -1, -1), 26, 150)
	done.pressed.connect(close)
	top.add_child(done)
	body.add_child(top)
	for id: StringName in GameServices.PRODUCTS:
		var p: Dictionary = GameServices.PRODUCTS[id]
		if bool(p.get("hidden", false)):
			continue
		var row := Slip3Ui.hbox(16)
		row.custom_minimum_size.y = Slip3Ui.TAP
		var title_l := Slip3Ui.label(str(p.get("name", id)), Slip3Ui.BODY, Color(-1, -1, -1),
			HORIZONTAL_ALIGNMENT_LEFT, true)
		title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title_l)
		row.add_child(_buy_button(id))
		body.add_child(row)
	if GameServices.PRODUCTS.is_empty():
		body.add_child(Slip3Ui.label("Nothing for sale yet.", Slip3Ui.BODY, Slip3Ui.color("muted")))
	var restore := Slip3Ui.button("RESTORE PURCHASES", Slip3Ui.color("muted"), 26)
	restore.pressed.connect(func() -> void:
		restore.disabled = true
		Store.restore()
		await Store.restored
		restore.disabled = false)
	body.add_child(restore)
	_footer()


func _buy_button(id: StringName) -> Button:
	var b := Slip3Ui.button("...", Slip3Ui.color("good"), 28, 220)
	b.pressed.connect(func() -> void:
		b.disabled = true
		b.text = "..."
		Store.buy(id))
	_rows[id] = b
	return b


func _footer() -> void:
	var links := Slip3Ui.hbox(20)
	links.alignment = BoxContainer.ALIGNMENT_CENTER
	if not GameServices.PRIVACY_URL.is_empty():
		var pv := Slip3Ui.link("Privacy")
		pv.pressed.connect(func() -> void: OS.shell_open(GameServices.PRIVACY_URL))
		links.add_child(pv)
	var terms_url := GameServices.TERMS_URL
	if terms_url.is_empty():
		terms_url = "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"
	var tm := Slip3Ui.link("Terms")
	tm.pressed.connect(func() -> void: OS.shell_open(terms_url))
	links.add_child(tm)
	body.add_child(links)


func _refresh() -> void:
	for id: StringName in _rows:
		var b: Button = _rows[id]
		var once := str(Store.product(id).get("kind", "once")) == "once"
		if once and Store.owns(id):
			b.text = "OWNED"
			b.disabled = true
		elif Store.busy():
			b.disabled = true
		else:
			var price := Store.price(id)
			b.text = price if not price.is_empty() else "..."
			b.disabled = not Store.can_buy(id)


func _on_bought(id: StringName, ok: bool) -> void:
	_refresh()
	if ok and id == _offer_id:
		close()
