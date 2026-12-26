class_name Deals
extends RefCounted
## What real money does to a run and when the starter offer shows (Mike, 2026-12-22; prices OK'd 2026-12-26). The products are in
## GameServices.PRODUCTS, buying is the kit's Store. Nothing sold here changes how far anyone swims: no revives, no boosts.
##   Shell Doubler   every shell earned by swimming or goals counts twice, for good
##   Remove Ads      no ads between swims; the ad you choose to watch for double shells stays
##   starter pack    Remove Ads + STARTER_SHELLS, on offer once, for STARTER_HOURS, to someone who has got into the game

const NO_ADS := &"no_ads"
const DOUBLER := &"shell_doubler"
const STARTER := &"starter_pack"
const PACKS: Array[StringName] = [&"shells_1", &"shells_2", &"shells_3", &"shells_4", &"shells_5"]
const STARTER_SHELLS := 550
const STARTER_WORTH: Array[StringName] = [&"shells_2", NO_ADS]  ## the same things bought one by one
const STARTER_HOURS := 48
const STARTER_BEST_RUN := 5  ## a new best from this run on opens the offer...
const STARTER_RUN := 8  ## ...or simply having swum this often
const DOUBLE_FROM := 5  ## shells a run must have earned before an ad to double them is worth anyone's time


## Autoloads by path, so tests run with --script can load this file too.
static func _node(name: String) -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node(name)


static func _now() -> int:
	return int(Time.get_unix_time_from_system())


## What one shell earned is worth.
static func mult() -> int:
	return 2 if _node("Store").owns(DOUBLER) else 1


## There is something to buy: a price has come from the App Store (or this is the debug fake store).
static func open() -> bool:
	return _node("Store").price(PACKS[0]) != ""


## Gives what the starter pack holds, the first time this save owns it. Owning Remove Ads outright is what the kit's Settings row
## and shop look at. True if anything was given.
static func settle() -> bool:
	var save := _node("Save")
	if not _node("Store").owns(STARTER) or int(save.get_value("starter_paid", 0)) > 0:
		return false
	save.set_value("starter_paid", 1)
	save.add_item("_iap_owned", String(NO_ADS))
	save.add("shells", STARTER_SHELLS)
	save.flush()
	return true


# --- The starter offer -----------------------------------------------------------------------------------------------

## After a run: opens the offer's one window if they've got into the game.
static func note_run(runs: int, new_best: bool, now := _now()) -> void:
	var save := _node("Save")
	if int(save.get_value("starter_until", 0)) != 0 or _has_it() or not (runs >= STARTER_RUN or (new_best and runs >= STARTER_BEST_RUN)):
		return
	if _node("Store").price(STARTER) == "":  # offline: don't let the clock run on something they can't see
		return
	save.set_value("starter_until", now + STARTER_HOURS * 3600)
	save.flush()
	_node("Analytics").track(&"starter_offer_opened", {"runs": runs, "new_best": new_best})


static func _has_it() -> bool:
	return _node("Store").owns(STARTER) or _node("Store").no_ads()


## Seconds left to take it; 0 = not on offer.
static func starter_left(now := _now()) -> int:
	if _has_it() or _node("Store").price(STARTER) == "":
		return 0
	return maxi(0, int(_node("Save").get_value("starter_until", 0)) - now)


## Which of its three unasked showings is due (ReviewRules.SLOT_*).
static func starter_slot(now := _now()) -> int:
	if starter_left(now) <= 0:
		return ReviewRules.SLOT_NONE
	var st: Dictionary = _node("Save").local("starter", {})
	return ReviewRules.offer_slot(int(_node("Save").get_value("starter_until", 0)), int(st.get("used", 0)), int(st.get("last", 0)), now)


static func note_shown(slot: int, now := _now()) -> void:
	var st: Dictionary = _node("Save").local("starter", {})
	_node("Save").set_local("starter", {"used": int(st.get("used", 0)) | (1 << slot), "last": now})
	_node("Save").flush()


static func starter_worth() -> float:
	var sum := 0.0
	for id in STARTER_WORTH:
		sum += _node("Store").price_value(id)
	return sum


## % saved, rounded down.
static func starter_saves() -> int:
	var worth := starter_worth()
	return floori((1.0 - _node("Store").price_value(STARTER) / worth) * 100.0) if worth > 0.0 else 0
