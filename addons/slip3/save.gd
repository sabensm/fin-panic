extends Node
## Save (autoload): one file, safe writes, migrations and iCloud sync across the player's devices.
##
## Three kinds of data:
##   progress  synced between devices; every key has a default and a merge rule in GameServices
##             (save_defaults(), SAVE_SYNC). Read with get_value(), change with set_value() / add() / add_item().
##   settings  this device only (sound, haptics, usage data): setting() / set_setting().
##   local     this device only, kit bookkeeping (ids, ad pacing, review state): local() / set_local().
##
## Writes go temp file -> read back -> old file becomes .bak -> rename; load falls back file -> .tmp -> .bak, and
## "ok" is written last, so a cut-short file is skipped. Changes are written by flush() (called on pause/quit and
## after purchases; call it after a run or a buy). Progress merges with other devices only in pull(): call it at
## calm moments (title screen, between runs), never mid-run, then refresh what's on screen from `synced`.
## --debug-save (or any tool run) keeps everything in memory: nothing written, nothing synced.

signal synced  ## progress changed because another device's changes were merged in
signal saved

const PATH := "user://save.cfg"
const CLOUD_PREFIX := "save."
## Kit keys in progress: purchases stay owned on every device and through resets.
const KIT_DEFAULTS := {"_iap_owned": [], "_iap_tx": []}
const KIT_RULES := {"_iap_owned": "union", "_iap_tx": "union"}
const KEEP_ON_RESET := ["_iap_owned", "_iap_tx"]

var no_write := false
var data := {}
var _defaults := {}
var _rules := {}
var _dirty := false
var _cloud_dirty := true
var _native: Object


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Slip3Locale.apply_flags()  # --lang=de / --lang=pseudo (debug builds); first autoload, so before any text
	no_write = Slip3.tool_run()
	_defaults = GameServices.save_defaults().merged(KIT_DEFAULTS)
	_rules = GameServices.SAVE_SYNC.merged(KIT_RULES)
	_load()
	Slip3Perf.attach_if_asked(get_tree())  # --perf (debug builds): frame log to user://perf.txt
	Slip3Idle.attach(get_tree())  # calm-screen frame rate; off until the game calls Slip3Idle.calm(tree, true)
	_native = Slip3.native()
	if cloud_on():
		_native.connect("cloud_changed", func(_keys: PackedStringArray) -> void: _cloud_dirty = true)
		_native.call("cloud_sync")
		pull()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			flush()
		NOTIFICATION_APPLICATION_RESUMED:
			_cloud_dirty = true


func cloud_on() -> bool:
	return GameServices.CLOUD_SYNC and _native != null and not no_write


# --- progress (synced) -----------------------------------------------------------------------------------------

func get_value(key: String, fallback: Variant = null) -> Variant:
	var p: Dictionary = data.progress
	if p.has(key):
		return p[key]
	return _defaults.get(key) if fallback == null else fallback


func set_value(key: String, value: Variant) -> void:
	if not _defaults.has(key):
		push_error("Save: '%s' has no default in GameServices.save_defaults()" % key)
		return
	var rec: Dictionary = data.sync
	var before: Variant = get_value(key)
	if rule(key) == "sum":
		var own: Dictionary = rec.own
		own[key] = Slip3Merge.like(_defaults[key], float(own.get(key, 0)) + float(value) - float(before))
	else:
		rec.vals[key] = value
		rec.stamps[key] = Slip3.now_ms()
	data.progress[key] = value
	_dirty = true


## Add to a number (coins, xp, runs). Negative spends.
func add(key: String, n: Variant) -> void:
	set_value(key, get_value(key) + n)


## Append to a list once (owned items, seen tips). Returns false if it was already there.
func add_item(key: String, item: Variant) -> bool:
	var list: Array = (get_value(key) as Array).duplicate()
	if list.has(item):
		return false
	list.append(item)
	set_value(key, list)
	return true


func rule(key: String) -> String:
	return str(_rules.get(key, "newest"))


# --- settings and local (this device) --------------------------------------------------------------------------

func setting(key: String) -> Variant:
	return data.settings.get(key, GameServices.settings_defaults().get(key))


func set_setting(key: String, value: Variant) -> void:
	data.settings[key] = value
	_dirty = true
	flush()


func local(key: String, fallback: Variant = null) -> Variant:
	return data.local.get(key, fallback)


func set_local(key: String, value: Variant) -> void:
	data.local[key] = value
	_dirty = true


func device_id() -> String:
	return str(data.local.device_id)


# --- writing ---------------------------------------------------------------------------------------------------

func flush() -> void:
	if not _dirty:
		return
	_dirty = false
	if no_write:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("save", "data", data)
	cfg.set_value("save", "ok", true)
	var tmp := PATH + ".tmp"
	if cfg.save(tmp) != OK or not _readable(tmp):
		push_error("Save: write failed, keeping the old file")
		_dirty = true
		return
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH + ".bak")
		DirAccess.rename_absolute(PATH, PATH + ".bak")
	DirAccess.rename_absolute(tmp, PATH)
	_push()
	saved.emit()


## Start over: progress back to defaults on every device (bumps the epoch; purchases are kept). Settings stay.
func reset() -> void:
	var kept := {}
	for k: String in KEEP_ON_RESET:
		kept[k] = get_value(k)
	var rec: Dictionary = data.sync
	data.sync = Slip3Merge.blank(device_id(), int(rec.get("epoch", 0)) + 1)
	data.progress = _defaults.duplicate(true)
	for k: String in kept:
		set_value(k, kept[k])
	_dirty = true
	flush()
	synced.emit()


# --- iCloud ----------------------------------------------------------------------------------------------------

## Merge other devices' changes in. Cheap when nothing changed. Emits `synced` if progress moved.
func pull(force := false) -> void:
	if not cloud_on() or not (_cloud_dirty or force):
		return
	_cloud_dirty = false
	var others: Array = []
	for k: String in _native.call("cloud_keys"):
		if k.begins_with(CLOUD_PREFIX) and k != CLOUD_PREFIX + device_id():
			var rec: Variant = JSON.parse_string(str(_native.call("cloud_get", k)))
			if rec is Dictionary:
				others.append(rec)
	if apply_merge(others):
		_dirty = true
		flush()
		synced.emit()


## Merges records into this save. Returns true if progress changed. (Public for tests.)
func apply_merge(others: Array) -> bool:
	var kept := {}
	for k: String in KEEP_ON_RESET:
		kept[k] = get_value(k)
	var res := Slip3Merge.merge(_defaults, _rules, data.sync, others)
	var before: Dictionary = data.progress
	data.sync = res.record
	data.progress = res.progress
	if res.reset:  # another device started over: keep what was bought here
		for k: String in kept:
			for item: Variant in kept[k]:
				add_item(k, item)
	return data.progress != before


func _push() -> void:
	if not cloud_on():
		return
	var rec: Dictionary = (data.sync as Dictionary).duplicate()
	rec["t"] = Slip3.now_ms()
	rec["kit"] = Slip3.version()
	_native.call("cloud_set", CLOUD_PREFIX + device_id(), JSON.stringify(rec))


# --- loading ---------------------------------------------------------------------------------------------------

func _load() -> void:
	data = {}
	if not no_write:
		for path in [PATH, PATH + ".tmp", PATH + ".bak"]:
			var cfg := ConfigFile.new()
			if FileAccess.file_exists(path) and cfg.load(path) == OK and cfg.get_value("save", "ok", false):
				var d: Variant = cfg.get_value("save", "data", {})
				if d is Dictionary:
					data = d
					break
	var fresh := data.is_empty()
	for part in ["progress", "settings", "local", "sync"]:
		if not data.get(part) is Dictionary:
			data[part] = {}
	if not data.local.has("device_id"):
		data.local["device_id"] = Slip3.uuid4()
	if not data.local.has("first_day"):
		data.local["first_day"] = Slip3.today()
	var rec: Dictionary = data.sync
	if rec.is_empty():
		data.sync = Slip3Merge.blank(device_id())
	for part in ["own", "vals", "stamps"]:
		if not data.sync.get(part) is Dictionary:
			data.sync[part] = {}
	data.sync["device"] = device_id()
	for k: String in _defaults:
		if not data.progress.has(k):
			var d: Variant = _defaults[k]
			data.progress[k] = d.duplicate(true) if (d is Array or d is Dictionary) else d
	var v := int(data.get("v", GameServices.SAVE_VERSION if fresh else 0))
	while v < GameServices.SAVE_VERSION:
		_migrate_step(v)
		v += 1
	data["v"] = v
	_dirty = fresh or _dirty


## One migration step through the game's migrate(), keeping the sync record in step with the new values.
func _migrate_step(from: int) -> void:
	var old: Dictionary = (data.progress as Dictionary).duplicate(true)
	var p: Dictionary = GameServices.migrate((data.progress as Dictionary).duplicate(true), from)
	data.progress = old
	for k: String in p:
		if _defaults.has(k) and p[k] != old.get(k):
			set_value(k, p[k])
	_dirty = true


func _readable(path: String) -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(path) == OK and cfg.get_value("save", "ok", false)
