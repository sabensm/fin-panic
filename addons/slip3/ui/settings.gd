class_name Slip3Settings
extends Slip3Sheet
## The Settings sheet every game needs, laid out like Golf Gone Far's and Sorry, Mayor's:
##   SOUND & FEEL  sound, music, haptics
##   PURCHASES     Remove Ads (when a product has no_ads) and Restore Purchases (when there are products)
##   PRIVACY       usage data, Ad Privacy Choices (only where Google's consent says it is required), privacy policy
##   ABOUT         support, licences (assets/third_party/LICENSES.md + Godot's notices)
##   footer        version; debug builds add RESET SAVE (two taps)
## A game adds its own rows with add_section() before open():
##   var s := Slip3Settings.new(); add_child(s)
##   s.add_section("GAME", [Slip3Ui.switch_row("Screen shake", func(): return Save.setting("shake"),
##       func(on): Save.set_setting("shake", on))])
##   s.open()

const LICENSES_PATH := "res://assets/third_party/LICENSES.md"

var _extra: VBoxContainer
var _restore_btn: Button
var _remove_btn: Button
var _reset_armed := false


func _ready() -> void:
	super()
	Analytics.track(&"settings_opened")
	_build()
	Store.changed.connect(_refresh_store)
	Store.restored.connect(_on_restored)
	Store.purchase_finished.connect(func(_id: StringName, _ok: bool) -> void: _refresh_store())


## A titled group of rows, placed after the kit's own sound rows.
func add_section(title: String, rows: Array) -> void:
	_extra.add_child(Slip3Ui.heading(title))
	for r: Control in rows:
		_extra.add_child(r)


func _build() -> void:
	var top := Slip3Ui.hbox()
	var title := Slip3Ui.label("Settings", Slip3Ui.TITLE, Color(-1, -1, -1), HORIZONTAL_ALIGNMENT_LEFT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var done := Slip3Ui.button("DONE", Color(-1, -1, -1), 26, 150)
	done.pressed.connect(close)
	top.add_child(done)
	body.add_child(top)

	body.add_child(Slip3Ui.heading("Sound & feel"))
	body.add_child(Slip3Ui.switch_row("Sound",
		func() -> bool: return bool(Save.setting("sfx")), func(on: bool) -> void: Sound.set_sfx(on)))
	body.add_child(Slip3Ui.switch_row("Music",
		func() -> bool: return bool(Save.setting("music")), func(on: bool) -> void: Sound.set_music(on)))
	body.add_child(Slip3Ui.switch_row("Haptics",
		func() -> bool: return bool(Save.setting("haptics")), func(on: bool) -> void: _save_setting("haptics", on)))

	_extra = Slip3Ui.vbox(16)
	body.add_child(_extra)

	if not GameServices.PRODUCTS.is_empty():
		body.add_child(Slip3Ui.heading("Purchases"))
		var no_ads := _no_ads_product()
		if no_ads != &"":
			_remove_btn = Slip3Ui.button("", Color(-1, -1, -1), 28)
			_remove_btn.pressed.connect(func() -> void: Store.buy(no_ads))
			body.add_child(_remove_btn)
		_restore_btn = Slip3Ui.button("RESTORE PURCHASES", Slip3Ui.color("muted"), 26)
		_restore_btn.pressed.connect(func() -> void:
			_restore_btn.text = "RESTORING..."
			_restore_btn.disabled = true
			Store.restore())
		body.add_child(_restore_btn)
		Store.start()
		_refresh_store()

	body.add_child(Slip3Ui.heading("Privacy"))
	body.add_child(Slip3Ui.switch_row("Share usage data",
		func() -> bool: return bool(Save.setting("analytics")), func(on: bool) -> void: Analytics.set_enabled(on)))
	if Ads.privacy_options_required():
		var ad_privacy := Slip3Ui.button("AD PRIVACY CHOICES", Slip3Ui.color("muted"), 26)
		ad_privacy.pressed.connect(Ads.show_privacy_options)
		body.add_child(ad_privacy)
	if not GameServices.PRIVACY_URL.is_empty():
		body.add_child(_link_row("Privacy policy", GameServices.PRIVACY_URL))

	body.add_child(Slip3Ui.heading("About"))
	if not GameServices.SUPPORT_URL.is_empty():
		body.add_child(_link_row("Support", GameServices.SUPPORT_URL))
	var lic := Slip3Ui.link("Credits & licences", Slip3Ui.BODY)
	lic.alignment = HORIZONTAL_ALIGNMENT_LEFT
	lic.pressed.connect(_open_licenses)
	body.add_child(lic)

	body.add_child(Slip3Ui.spacer(12))
	var ver := Slip3Ui.label(version_line(), Slip3Ui.SMALL, Slip3Ui.color("muted"))
	body.add_child(ver)
	if OS.is_debug_build():
		var reset := Slip3Ui.button("RESET SAVE", Color("c0392b"), 24)  # no-i18n (debug only)
		reset.pressed.connect(func() -> void:
			if not _reset_armed:
				_reset_armed = true
				reset.text = "TAP AGAIN TO WIPE PROGRESS"  # no-i18n
				return
			Save.reset()
			reset.text = "PROGRESS WIPED"  # no-i18n
			reset.disabled = true)
		body.add_child(reset)


func _save_setting(key: String, on: bool) -> void:
	Save.set_setting(key, on)
	Analytics.track(&"setting_changed", {"setting": key, "on": on})


func _link_row(text: String, url: String) -> Button:
	var b := Slip3Ui.link(text, Slip3Ui.BODY)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func() -> void: OS.shell_open(url))
	return b


static func _no_ads_product() -> StringName:
	for id: StringName in GameServices.PRODUCTS:
		if bool((GameServices.PRODUCTS[id] as Dictionary).get("no_ads", false)):
			return id
	return &""


func _refresh_store() -> void:
	if _remove_btn == null:
		return
	var id := _no_ads_product()
	if Store.owns(id):
		_remove_btn.text = "ADS REMOVED"
		_remove_btn.disabled = true
	else:
		var p := Store.price(id)
		_remove_btn.text = tr("REMOVE ADS") + ("  " + p if not p.is_empty() else "")
		_remove_btn.disabled = not Store.can_buy(id)


func _on_restored(owned: Array[StringName]) -> void:
	if _restore_btn == null:
		return
	_restore_btn.disabled = false
	_restore_btn.text = tr("RESTORED %d") % owned.size() if not owned.is_empty() else "NOTHING TO RESTORE"
	_refresh_store()


## "Version 1.2 (202612141030) · kit 0.3": the marketing version and build number from the export preset are not
## readable at run time, so this shows config/version (./build.sh archive keeps it in step) and the kit's version.
static func version_line() -> String:
	var v := str(ProjectSettings.get_setting("application/config/version", ""))
	var line := Slip3Locale.t("Version %s") % (v if not v.is_empty() else "dev")
	return line + "  ·  kit " + Slip3.version()


func _open_licenses() -> void:
	var s := Slip3Sheet.new()
	s.width = 680.0
	get_parent().add_child(s)
	s.body.add_child(Slip3Ui.label("Credits & licences", Slip3Ui.TITLE))
	for row: Dictionary in parse_licenses(_read(LICENSES_PATH)):
		var t := "%s\n%s · %s" % [row.asset, row.author, row.licence]
		s.body.add_child(Slip3Ui.label(t, Slip3Ui.SMALL, Color(-1, -1, -1), HORIZONTAL_ALIGNMENT_LEFT, true))
	s.body.add_child(Slip3Ui.heading("Godot Engine"))  # no-i18n (a name)
	s.body.add_child(Slip3Ui.label(Engine.get_license_text(), 18, Color(-1, -1, -1), HORIZONTAL_ALIGNMENT_LEFT, true))
	var ok := Slip3Ui.button("BACK")
	ok.pressed.connect(s.close)
	s.body.add_child(ok)
	s.open()


static func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_as_text() if f != null else ""


## Rows of the credits table in LICENSES.md: | Asset | Source URL | Author | Licence | ... |. The header row,
## the separator row and rows with an empty asset are skipped. Pure, so a test can pin it.
static func parse_licenses(md: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var header := true
	for line: String in md.split("\n"):
		var l := line.strip_edges()
		if not l.begins_with("|"):
			header = true
			continue
		var cells := l.trim_prefix("|").trim_suffix("|").split("|")
		if cells.size() < 4:
			continue
		if header:
			header = false  # the first row of each table names the columns
			continue
		var asset := cells[0].strip_edges()
		if asset.is_empty() or asset.replace("-", "").replace(":", "").is_empty():
			continue  # the |---|---| separator
		out.append({"asset": asset, "url": cells[1].strip_edges(), "author": cells[2].strip_edges(),
			"licence": cells[3].strip_edges()})
	return out
