extends Node
## Review (autoload): the App Store rating prompt, asked at good moments and never from a button.
##   Review.note(&"new_best")   # a good moment happened (a purchase, a first win, a streak): it waits
##   Review.ask_if_idle()       # call where the game is calm (the title, the tee): asks if one waits and caps allow
## Caps from GameServices.REVIEW_* (per year, days apart, not before day REVIEW_FROM_DAY); rules in review_rules.gd.
## Never right after an interstitial: pass skip = true to ask_if_idle() then (the trigger keeps waiting).


func _st() -> Dictionary:
	return ReviewRules.fixed(Save.local("review", {}).duplicate(true))


func note(trigger: StringName) -> bool:
	var st := _st()
	var first := str(Save.local("first_day", Slip3.today()))
	if Slip3.days_between(first, Slip3.today()) < GameServices.REVIEW_FROM_DAY:
		return false
	var ok := ReviewRules.note(st, String(trigger))
	if ok:
		Save.set_local("review", st)
		Save.flush()
	return ok


## True if StoreKit was asked (it may still show nothing).
func ask_if_idle(skip := false) -> bool:
	var st := _st()
	if skip or str(st.pending) == "":
		return false
	var res := ReviewRules.take(st, Slip3.now(), GameServices.REVIEW_MAX_A_YEAR, GameServices.REVIEW_GAP_DAYS)
	Save.set_local("review", st)
	Save.flush()
	if not bool(res.get("asked", false)):
		return false
	Analytics.track(&"review_prompt", {"trigger": res.trigger, "ask_n": res.ask_n})
	var n := Slip3.native()
	if n != null:
		n.call("request_review")
	elif OS.is_debug_build():
		print("[review] would ask for a rating (%s)" % res.trigger)
	return true
