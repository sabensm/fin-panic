extends Node
## Ads (autoload): Google AdMob through the Slip3Ads iOS plugin (ios/plugins/slip3_ads; turn it on with
## plugins/Slip3Ads=true and the AdMob app id in export_presets.cfg). The game's placements, units, daily caps and
## interstitial pacing are in GameServices (AD_UNITS, INTER_*). Debug builds always load Google's test units.
## Without the plugin (editor, desktop, tools) a full-screen TEST AD card stands in.
##
## Order of asks, the same every launch so App Review sees it: call ask_tracking_early() at one fixed early point
## (after the first screen is up, before any ad): Apple's tracking question (ATT) if undecided, then Google's
## consent form where the law needs it (UMP), then the SDK starts and loads. If the game never calls it, the first
## ad asks ATT right before it plays.
##
##   await Ads.show_rewarded(&"bonus")       -> true if watched to the end (then pay the reward)
##   await Ads.break_moment()                -> at a natural break (after a run): an interstitial when due
## The game is muted while an ad plays. Store.no_ads() turns interstitials off; rewarded ads stay.

signal rewarded_finished(placement: StringName, watched: bool)

const TEST_REWARDED := "ca-app-pub-3940256099942544/1712485313"
const TEST_INTERSTITIAL := "ca-app-pub-3940256099942544/4411468910"
const WAIT_FOR_LOAD := 8.0  ## a rewarded tap waits this long behind "Loading ad..." for one to load

var _native: Object
var _started := false
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_native = Slip3.plugin("Slip3Ads")
	if _native != null:
		for p: StringName in GameServices.AD_UNITS:
			_native.call("add_placement", String(p), unit_id(p), kind(p))


static func kind(p: StringName) -> String:
	return str((GameServices.AD_UNITS.get(p, {}) as Dictionary).get("kind", "rewarded"))


## The unit a placement loads: Google's test unit in debug builds and while no real one is set.
static func unit_id(p: StringName) -> String:
	var u := str((GameServices.AD_UNITS.get(p, {}) as Dictionary).get("unit", ""))
	if OS.is_debug_build() or GameServices.REVIEW_DEMO or u.is_empty():
		return TEST_INTERSTITIAL if kind(p) == "interstitial" else TEST_REWARDED
	return u


func has_sdk() -> bool:
	return _native != null


## Consent form where required, SDK start, first loads. Once a launch.
func prepare() -> void:
	if _started or _native == null or Slip3.tool_run():
		return
	_started = true
	_native.call("start")


## Apple's tracking question, then prepare(). Call once at a fixed early point.
func ask_tracking_early() -> void:
	if _native == null or Slip3.tool_run():
		return
	await _ask_tracking()
	prepare()


func privacy_options_required() -> bool:
	return _native != null and bool(_native.call("privacy_options_required"))


func show_privacy_options() -> void:
	if _native != null:
		_native.call("show_privacy_options")


## How many of a capped placement are left today (-1: no cap).
func left_today(p: StringName) -> int:
	var cap := int((GameServices.AD_UNITS.get(p, {}) as Dictionary).get("daily", 0))
	if cap <= 0:
		return -1
	return maxi(cap - int(_state().counts.get(String(p), 0)), 0)


func can_reward(p: StringName) -> bool:
	return not _busy and GameServices.AD_UNITS.has(p) and left_today(p) != 0


## Shows a rewarded ad. Returns (and emits) whether it was watched to the end.
func show_rewarded(p: StringName) -> bool:
	if not can_reward(p):
		rewarded_finished.emit.call_deferred(p, false)
		return false
	_busy = true
	Analytics.track(&"ad_offer_taken", {"placement": String(p)})
	var watched := false
	if _native != null:
		watched = await _show_native_rewarded(p)
	else:
		watched = await _show_test_ad(String(p), 3.0, true)
	_busy = false
	if watched:
		var st := _state()
		st.counts[String(p)] = int(st.counts.get(String(p), 0)) + 1
		st.last = Slip3.now()  # a watched ad also spaces out the next interstitial
		_save_state(st)
		Analytics.track(&"ad_finished", {"placement": String(p)})
	rewarded_finished.emit(p, watched)
	return watched


## Whether the next break_moment() would show an interstitial (ignoring whether one has loaded).
func interstitial_due() -> bool:
	var p := _interstitial()
	if p == &"" or Store.no_ads():
		return false
	var st := _state()
	if int(st.breaks) < GameServices.INTER_FREE_BREAKS:
		return false
	return int(st.since) >= GameServices.INTER_EVERY - 1 and Slip3.now() - int(st.last) >= GameServices.INTER_GAP_SEC


## A natural break (a run ended, a level closed). Shows an interstitial when due and loaded. Returns true if shown.
## allow false: count the break but never show one now (right after a big moment, a purchase, a new best).
func break_moment(allow := true) -> bool:
	prepare()
	var p := _interstitial()
	var st := _state()
	var due := allow and interstitial_due()
	var loaded := _native == null or (p != &"" and bool(_native.call("is_ready", String(p))))
	st.breaks = int(st.breaks) + 1
	if due and loaded and not _busy:
		st.since = 0
		st.last = Slip3.now()
		_save_state(st)
		Analytics.track(&"ad_interstitial", {"placement": String(p)})
		_busy = true
		if _native != null:
			await _show_native(p)
		else:
			await _show_test_ad(String(p), 2.0, false)
		_busy = false
		return true
	if not due:
		st.since = int(st.since) + 1
	elif not loaded:
		Analytics.track(&"ad_unavailable", {"placement": String(p)})
	_save_state(st)
	await get_tree().process_frame
	return false


func _interstitial() -> StringName:
	for p: StringName in GameServices.AD_UNITS:
		if kind(p) == "interstitial":
			return p
	return &""


## Pacing state in Save's local data, with the daily counts reset on a new local day.
func _state() -> Dictionary:
	var st: Dictionary = Save.local("ads", {}).duplicate(true)
	for k: String in ["breaks", "since", "last"]:
		if not st.has(k):
			st[k] = 0
	if str(st.get("day", "")) != Slip3.today() or not st.get("counts") is Dictionary:
		st["day"] = Slip3.today()
		st["counts"] = {}
	return st


func _save_state(st: Dictionary) -> void:
	Save.set_local("ads", st)
	Save.flush()


func _ask_tracking() -> void:
	if _native != null and bool(_native.call("tracking_undecided")):
		_native.call("request_tracking")
		var allowed: bool = await _native.tracking_done
		Analytics.track(&"tracking_answered", {"allowed": allowed})


func _show_native_rewarded(p: StringName) -> bool:
	prepare()
	if not bool(_native.call("is_ready", String(p))):
		var card := _card("Loading ad...", "")  # i18n
		var t := WAIT_FOR_LOAD
		while t > 0.0 and not bool(_native.call("is_ready", String(p))):
			await get_tree().process_frame
			t -= get_process_delta_time()
		card.queue_free()
		if not bool(_native.call("is_ready", String(p))):
			Analytics.track(&"ad_unavailable", {"placement": String(p)})
			return false
	return await _show_native(p)


## Shows a loaded ad, muted, asking ATT first if nobody has yet. True = watched (rewarded) or shown.
func _show_native(p: StringName) -> bool:
	var bus := AudioServer.get_bus_index("Master")
	var was_muted := AudioServer.is_bus_mute(bus)
	AudioServer.set_bus_mute(bus, true)
	await _ask_tracking()
	_native.call("show", String(p))
	var ok := false
	while true:
		var res: Array = await _native.finished
		if StringName(str(res[0])) == p:
			ok = bool(res[1])
			break
	AudioServer.set_bus_mute(bus, was_muted)
	return ok


func _card(title: String, sub: String) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 90
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.1, 0.16, 0.97)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 24)
	bg.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_child(_label(title, 56))
	if sub != "":
		col.add_child(_label(sub, 30))
	return layer


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	return l


## The stand-in ad: rewarded counts down then pays (Close before that pays nothing); an interstitial can be
## closed after `seconds`.
func _show_test_ad(title: String, seconds: float, rewarded: bool) -> bool:
	var layer := _card("TEST AD", "%s\nNo real ad in this build." % title)
	var col: VBoxContainer = layer.get_child(0).get_child(0)
	var timer := _label("", 48)
	col.add_child(timer)
	var close := Button.new()
	close.text = "Close"  # no-i18n (debug test card)
	close.custom_minimum_size = Vector2(320, 100)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.visible = rewarded
	col.add_child(close)
	var state := [false, false]  # [done, watched]
	close.pressed.connect(func() -> void: state[0] = true)
	var t := seconds
	while not state[0]:
		await get_tree().process_frame
		t -= get_process_delta_time()
		if t > 0.0:
			timer.text = "%d" % ceili(t)
		elif rewarded:
			state[1] = true
			state[0] = true
		else:
			timer.text = ""
			close.visible = true
	layer.queue_free()
	return bool(state[1]) or not rewarded
