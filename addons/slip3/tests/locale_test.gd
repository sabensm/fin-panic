extends SceneTree
## The kit's translations: every line of addons/slip3/locale/messages.pot is translated in every kit language, with
## the same placeholders, and Godot loads each file as that language. Also the thousands separators.
##   godot --headless --path . --script res://addons/slip3/tests/locale_test.gd     -> FAILS: 0
## (tools/i18n/i18n.py check does the same for the game's own words, and more.)

const DIR := "res://addons/slip3/locale/"

var fails := 0
var _ph := RegEx.create_from_string("%[-+ 0#]*\\d*(?:\\.\\d+)?[sdifxXc]")


func _init() -> void:
	_files_tests()
	_runtime_tests()
	_separator_tests()
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + what)


func _files_tests() -> void:
	var ids := _msgids(DIR + "messages.pot")
	check(ids.size() > 20, "the kit's word list has its lines (got %d)" % ids.size())
	var langs := 0
	for f: String in DirAccess.get_files_at(DIR):
		if not f.ends_with(".po"):
			continue
		langs += 1
		var code := f.get_basename()
		var tr_res: Translation = load(DIR + f)
		check(tr_res != null, "%s loads as a translation" % f)
		if tr_res == null:
			continue
		check(tr_res.locale == code, "%s says it is %s (got %s)" % [f, code, tr_res.locale])
		for id: String in ids:
			var out := String(tr_res.get_message(StringName(id)))
			check(not out.is_empty(), "%s: \"%s\" is translated" % [code, id])
			if out.is_empty():
				continue
			check(_placeholders(out) == _placeholders(id), "%s: \"%s\" keeps its placeholders (got \"%s\")" % [code, id, out])
			check(out.count("\n") == id.count("\n"), "%s: \"%s\" keeps its line breaks" % [code, id])
	check(langs >= 6, "the kit ships its six languages (got %d)" % langs)


func _runtime_tests() -> void:
	var langs := Slip3Locale.languages()
	check(langs[0] == "en", "English comes first")
	for code: String in ["es", "pt_BR", "de", "fr", "ja", "ko"]:
		check(langs.has(code), "project.godot lists %s" % code)
	var before := TranslationServer.get_locale()
	var de: Translation = load(DIR + "de.po")  # also loaded from project.godot; added here so the check stands alone
	TranslationServer.add_translation(de)
	TranslationServer.set_locale("de")
	check(Slip3Locale.t("Settings") == "Einstellungen", "German Settings (got %s)" % Slip3Locale.t("Settings"))
	TranslationServer.set_locale("en")
	check(Slip3Locale.t("Settings") == "Settings", "English stays English")
	check(Slip3Locale.t("Not a kit line") == "Not a kit line", "an unknown line comes back unchanged")
	TranslationServer.remove_translation(de)
	TranslationServer.set_locale(before)


func _separator_tests() -> void:
	check(Slip3Locale.group_sep("en") == ",", "en 12,345")
	check(Slip3Locale.group_sep("de") == ".", "de 12.345")
	check(Slip3Locale.group_sep("pt_BR") == ".", "pt_BR 12.345")
	check(Slip3Locale.group_sep("es") == ".", "es 12.345")
	check(Slip3Locale.group_sep("es_MX") == ",", "es_MX 12,345")
	check(Slip3Locale.group_sep("fr") == " ", "fr 12 345 (narrow no-break space)")
	check(Slip3Locale.group_sep("ja") == ",", "ja 12,345")


## Sorted placeholders, so "%d of %s" and "%s ... %d" count as the same set.
func _placeholders(s: String) -> Array:
	var out := []
	for m: RegExMatch in _ph.search_all(s):
		out.append(m.get_string())
	out.sort()
	return out


## The msgids of a .pot (no plural or context lines in the kit's list; those are checked by i18n.py).
func _msgids(path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		check(false, "can't open " + path)
		return out
	var cur := ""
	var in_id := false
	for raw: String in f.get_as_text().split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("msgid \""):
			cur = _unquote(line.substr(6))
			in_id = true
		elif line.begins_with("\"") and in_id:
			cur += _unquote(line)
		else:
			if in_id and not cur.is_empty():
				out.append(cur)
			in_id = false
	if in_id and not cur.is_empty():
		out.append(cur)
	return out


func _unquote(q: String) -> String:
	var s := q.strip_edges().trim_prefix("\"").trim_suffix("\"")
	return s.replace("\\n", "\n").replace("\\\"", "\"").replace("\\t", "\t").replace("\\\\", "\\")
