class_name ReviewRules
extends RefCounted
## Pure rules for the App Store rating prompt and for limited-time offer reminders (no nodes; tests in
## tests/kit_test.gd). Review (review.gd) keeps the state in Save.local "review" and does the asking.
##
## Apple's request "may or may not show any UI", is not for a button, and tells the app nothing back, so our own
## caps hold whatever StoreKit does: at most `max_a_year` asks in any 365 days, `gap_days` apart, each trigger once
## (a trigger that comes while the caps say no is dropped; the same kind of moment can fire it later).
## State: asks (unix times), fired (trigger names), pending (a trigger waiting for an idle moment, "" none).


static func new_state() -> Dictionary:
	return {"asks": [], "fired": [], "pending": ""}


## Fills in missing keys (an older save).
static func fixed(st: Variant) -> Dictionary:
	var d: Dictionary = st if st is Dictionary else {}
	var fresh := new_state()
	for k: String in fresh:
		if not d.has(k):
			d[k] = fresh[k]
	return d


## A trigger happened: it waits for the next idle moment. True if it is now waiting (false: it already fired, or
## another one is waiting).
static func note(st: Dictionary, trigger: String) -> bool:
	if (st.fired as Array).has(trigger) or str(st.pending) != "":
		return false
	st.pending = trigger
	return true


## Why the caps say no at `now` (unix seconds): "year", "gap", or "" when an ask is allowed.
static func blocked(st: Dictionary, now: int, max_a_year: int, gap_days: int) -> String:
	var year := 0
	var last := 0
	for t: Variant in st.asks:
		if now - int(t) < 365 * 86400:
			year += 1
		last = maxi(last, int(t))
	if year >= max_a_year:
		return "year"
	if last != 0 and now - last < gap_days * 86400:
		return "gap"
	return ""


## Takes the waiting trigger (used up either way): {trigger, asked (recorded: ask StoreKit now), blocked, ask_n};
## {} when nothing was waiting.
static func take(st: Dictionary, now: int, max_a_year: int, gap_days: int) -> Dictionary:
	var trigger := str(st.pending)
	st.pending = ""
	if trigger == "":
		return {}
	var why := blocked(st, now, max_a_year, gap_days)
	if why != "":
		return {"trigger": trigger, "asked": false, "blocked": why, "ask_n": (st.asks as Array).size()}
	(st.fired as Array).append(trigger)
	(st.asks as Array).append(now)
	return {"trigger": trigger, "asked": true, "blocked": "", "ask_n": (st.asks as Array).size()}


## A time-limited offer's auto-show slot (Sorry, Mayor's New Player Pack: as it opens, again with 24 to 36 hours
## left, again under 18 hours left and 6 hours after the show before). `until` = the offer's end (unix), `used` = a
## bit per slot already shown (1 << SLOT_*), `last_show` = when it last showed. Each slot at most once.
enum { SLOT_NONE, SLOT_OPEN, SLOT_MID, SLOT_LAST }
const MID_LEFT_H := Vector2(24, 36)
const LAST_LEFT_H := 18
const LAST_GAP_H := 6


static func offer_slot(until: int, used: int, last_show: int, now: int) -> int:
	var left := until - now
	if until == 0 or left <= 0:
		return SLOT_NONE
	var left_h := left / 3600.0
	if used == 0:
		return SLOT_OPEN
	if not (used & (1 << SLOT_MID)) and not (used & (1 << SLOT_LAST)) \
			and left_h >= MID_LEFT_H.x and left_h <= MID_LEFT_H.y:
		return SLOT_MID
	if not (used & (1 << SLOT_LAST)) and left_h < LAST_LEFT_H and now - last_show >= LAST_GAP_H * 3600:
		return SLOT_LAST
	return SLOT_NONE
