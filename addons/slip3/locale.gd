class_name Slip3Locale
## Translations. Godot does most of it by itself: a Label's or Button's `text` that matches a string in a loaded
## translation is shown translated, and changing the language redraws it. Only text built from pieces needs a call:
##   label.text = tr("RESTORED %d") % n              (inside a node)
##   Slip3Locale.t("Version %s") % v                  (static code, outside the tree)
##   Slip3Locale.tn("%d shot", "%d shots", n) % n     (plurals)
##
## Where the strings live:
##   addons/slip3/locale/  the kit's own (Settings, store sheet, share card). Synced with the kit, never edited in a game.
##   locale/                the game's. `messages.pot` is the English list; one `<lang>.po` per language.
## `python3 tools/i18n/i18n.py extract` rebuilds both lists from the code, `check` finds what is missing or broken.
## The languages a game ships are the ones listed in project.godot `internationalization/locale/translations`; the
## iOS export turns that list into the App Store's language list (CFBundleLocalizations), so add a language only
## when its strings are done (`i18n.py add <lang>`).
##
## Players pick a language the iOS way: iPhone Settings > the game > Language (no in-game picker; Apple prefers it).
## Debug builds: `-- --lang=de` starts in German, `-- --lang=pseudo` (or `--pseudo`) shows pseudolocalized,
## stretched text so untranslated and clipped strings stand out on screen.


## `text` in the current language (English when nothing matches). `context` picks between two strings that are
## the same in English but not in every language (msgctxt in the .po).
static func t(text: String, context := "") -> String:
	return String(TranslationServer.translate(StringName(text), StringName(context)))


## Singular or plural of a count, in the current language's plural rules.
static func tn(one: String, many: String, n: int, context := "") -> String:
	return String(TranslationServer.translate_plural(StringName(one), StringName(many), n, StringName(context)))


## The language in use, as a locale code ("en", "de", "pt_BR").
static func current() -> String:
	return TranslationServer.get_locale()


## The languages the game ships: English plus every locale in project.godot's translation list.
static func languages() -> PackedStringArray:
	var out := PackedStringArray(["en"])
	for path: String in ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray()):
		var code := path.get_file().get_basename()
		if code != "messages" and not out.has(code):
			out.append(code)
	return out


## Debug-build flags, read once at start (Save calls this first thing).
static func apply_flags() -> void:
	var lang := Slip3.arg("--lang")
	if lang == "pseudo" or Slip3.flag("--pseudo"):
		ProjectSettings.set_setting("internationalization/pseudolocalization/expansion_ratio", 0.3)
		if "pseudolocalization_enabled" in TranslationServer:
			TranslationServer.set("pseudolocalization_enabled", true)
	elif not lang.is_empty():
		TranslationServer.set_locale(lang)


## The thousands separator for the current language: 12,345 · 12.345 · 12 345.
static func group_sep(locale := "") -> String:
	var l := (locale if not locale.is_empty() else current()).to_lower()
	if l in ["es_mx", "es_us", "es_419"]:
		return ","
	match l.get_slice("_", 0):
		"de", "es", "pt", "it", "nl", "id", "tr", "da":
			return "."
		"fr", "pl", "ru", "uk", "cs", "sv", "nb", "fi":
			return " "  # narrow no-break space
	return ","
