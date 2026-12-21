extends Node
## Analytics (autoload): anonymous usage events to PostHog over its plain HTTPS batch API (no SDK), the way Golf
## Gone Far, Plonk and Sorry, Mayor do it. One PostHog project per game: its public key goes in
## GameServices.ANALYTICS_KEY (empty = off).
##
## - Debug builds send only with SLIP3_ANALYTICS=1 in the environment (SLIP3_ANALYTICS_HOST / SLIP3_ANALYTICS_KEY
##   override host and key there). Tool runs (Slip3.tool_run(), Save.no_write) never send.
##   `-- --analytics-log` prints every event in a debug build.
## - One PostHog person per install, keyed by a random id kept on this device only (Save.local "analytics_id": never
##   synced, never linked to Game Center, iCloud or the IDFA). Turn on "discard client IP" in the PostHog project.
##   Players switch it off in Settings (setting "analytics"): set_enabled(false) drops everything waiting.
## - Events queue in memory, go out in batches every 30 s and when the app is backgrounded; the queue is saved to
##   disk so offline play isn't lost. Failures back off. Every event has a uuid, so PostHog drops a batch sent twice.
## - App Store Connect → App Privacy: Usage Data → Product Interaction, not linked to the user, not used for tracking.
##
## Kit events: first_open, app_open {days_since_first_day}, app_background {session_seconds}, setting_changed,
## ad_offer_taken / ad_finished / ad_interstitial / ad_unavailable {placement}, tracking_answered {allowed},
## purchase_started / purchase / purchase_failed / purchases_restored, review_prompt. Every event carries
## GameServices.analytics_props() plus app_version, os, device, locale. The game adds its own with Analytics.track().

const HOST := "https://us.i.posthog.com"
const QUEUE_PATH := "user://analytics_queue.json"
const FLUSH_EVERY := 30.0
const BATCH := 50
const MAX_QUEUE := 500
const SESSION_GAP := 1800.0  ## a new session after 30 minutes away

var key := ""
var host := HOST
var allow_debug := false  ## tests only
var verbose := false
var _up := false  ## the other autoloads are ready (start is deferred one frame)
var _early: Array = []  ## [event, props] tracked before that
var _queue: Array = []
var _inflight: Array = []  ## the batch being sent (out of _queue meanwhile)
var _http: HTTPRequest
var _base := {}
var _session := ""
var _session_t0 := 0.0
var _t := 0.0
var _fails := 0
var _left_at := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	verbose = Slip3.flag("--analytics-log")
	key = GameServices.ANALYTICS_KEY
	host = GameServices.ANALYTICS_HOST if GameServices.ANALYTICS_HOST != "" else HOST
	if OS.is_debug_build():
		if OS.has_environment("SLIP3_ANALYTICS_HOST"):
			host = OS.get_environment("SLIP3_ANALYTICS_HOST")
		if OS.has_environment("SLIP3_ANALYTICS_KEY"):
			key = OS.get_environment("SLIP3_ANALYTICS_KEY")
	_base = {
		"$process_person_profile": true, "$lib": "slip3-godot", "kit_version": Slip3.version(),
		"app_version": str(ProjectSettings.get_setting("application/config/version", "")),
		"os": OS.get_name(), "os_version": OS.get_version(), "device": OS.get_model_name(),
		"locale": OS.get_locale(), "debug": OS.is_debug_build(),
	}
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	add_child(_http)
	_http.request_completed.connect(_on_done)
	_start.call_deferred()


func _start() -> void:
	_up = true
	var fresh := str(Save.local("analytics_id", "")) == ""
	if fresh and not tool_run():
		Save.set_local("analytics_id", Slip3.uuid4())
		Save.flush()
	_load_queue()
	_new_session()
	if fresh:
		track(&"first_open")
	_app_open()
	for e: Array in _early:
		track(e[0], e[1])
	_early.clear()


static func tool_run() -> bool:
	return Slip3.tool_run() or Save.no_write


func enabled() -> bool:
	if key.is_empty() or not _up or not bool(Save.setting("analytics")) or tool_run():
		return false
	return allow_debug or not OS.is_debug_build() or OS.get_environment("SLIP3_ANALYTICS") == "1"


## The Settings switch. Off cancels any send in progress and drops everything waiting.
func set_enabled(on: bool) -> void:
	Save.set_setting("analytics", on)
	if not on:
		_http.cancel_request()
		_queue.clear()
		_inflight.clear()
		_delete_file()
	else:
		track(&"setting_changed", {"key": "analytics", "on": true})


func track(event: StringName, props: Dictionary = {}) -> void:
	if verbose:
		print("[analytics] %s %s" % [event, props])
	if not _up:
		_early.append([event, props])
		return
	if not enabled():
		return
	if str(Save.local("analytics_id", "")) == "":  # a save reset after launch
		Save.set_local("analytics_id", Slip3.uuid4())
	var p := _base.duplicate()
	p["distinct_id"] = str(Save.local("analytics_id", ""))
	p["$session_id"] = _session
	p.merge(GameServices.analytics_props(), true)
	p.merge(props, true)
	_queue.append({"event": String(event), "uuid": Slip3.uuid4(), "properties": p,
		"timestamp": Time.get_datetime_string_from_system(true) + "Z"})
	_trim()
	if _queue.size() >= BATCH:
		flush()


## A person property, for cohorts (e.g. a payer flag).
func set_user_property(k: StringName, value: Variant) -> void:
	track(&"$set", {"$set": {String(k): value}})


func flush() -> void:
	if not _inflight.is_empty() or _queue.is_empty() or not enabled():
		return
	var n := mini(BATCH, _queue.size())
	_inflight = _queue.slice(0, n)
	_queue = _queue.slice(n)
	var body := JSON.stringify({"api_key": key, "batch": _inflight})
	if _http.request(host + "/batch/", ["Content-Type: application/json"], HTTPClient.METHOD_POST, body) != OK:
		_requeue()
		_fails += 1


func _on_done(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	if _inflight.is_empty():
		return  # switched off while in flight
	if result == HTTPRequest.RESULT_SUCCESS and (code < 300 or (code >= 400 and code < 500)):
		# Delivered, or refused for good (a 4xx would only fail again): drop it either way.
		_inflight.clear()
		_fails = 0
		if _left_at > 0.0:
			_save_queue()
		flush()
	else:
		_requeue()
		_fails += 1


func _requeue() -> void:
	_queue = _inflight + _queue
	_inflight.clear()
	_trim()


func _trim() -> void:
	if _queue.size() > MAX_QUEUE:
		_queue = _queue.slice(_queue.size() - MAX_QUEUE)


func _process(delta: float) -> void:
	_t += delta
	if _t >= FLUSH_EVERY * pow(2.0, mini(_fails, 4)):
		_t = 0.0
		flush()


func _new_session() -> void:
	_session = Slip3.uuid7()
	_session_t0 = Time.get_unix_time_from_system()


func _app_open() -> void:
	var first := str(Save.local("first_day", Slip3.today()))
	track(&"app_open", {"days_since_first_day": Slip3.days_between(first, Slip3.today()),
		"$set": {"app_version": _base.get("app_version", "")}, "$set_once": {"first_day": first}})


func _notification(what: int) -> void:
	if not _up:
		return
	# Only real backgrounding: focus-out also fires for Control Center, the share sheet and alerts.
	if what == NOTIFICATION_APPLICATION_PAUSED:
		if _left_at == 0.0:
			_left_at = Time.get_unix_time_from_system()
			track(&"app_background", {"session_seconds": int(_left_at - _session_t0)})
			flush()
			_save_queue()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		if _left_at > 0.0:
			if Time.get_unix_time_from_system() - _left_at > SESSION_GAP:
				_new_session()
				_app_open()
			_left_at = 0.0
			_delete_file()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		flush()
		_save_queue()


func _save_queue() -> void:
	var pending := _inflight + _queue
	if pending.is_empty() or not enabled():
		_delete_file()
		return
	var f := FileAccess.open(QUEUE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(pending))


func _load_queue() -> void:
	if not FileAccess.file_exists(QUEUE_PATH):
		return
	if enabled():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(QUEUE_PATH))
		if d is Array:
			_queue = d
	_delete_file()


func _delete_file() -> void:
	if FileAccess.file_exists(QUEUE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(QUEUE_PATH))
