extends SceneTree
## What money buys: the doubler, the starter pack's one payout, and when its offer opens and shows.
##   tools/run_headless.sh 60 --path . --script res://tools/tests/deals_test.gd -- --debug-save=fresh

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	await process_frame  # autoloads are up
	var save: Node = root.get_node("Save")
	var store: Node = root.get_node("Store")
	var before := {}
	for k: String in ["shells", "_iap_owned", "_iap_tx", "starter_until", "starter_paid"]:
		before[k] = save.get_value(k)
	var local: Variant = save.local("starter", {})
	var clean := func() -> void:
		save.set_value("shells", 0)
		save.set_value("_iap_owned", [])
		save.set_value("_iap_tx", [])
		save.set_value("starter_until", 0)
		save.set_value("starter_paid", 0)
		save.set_local("starter", {})
	const T0 := 1_800_000_000
	const H := 3600
	clean.call()
	check(Deals.mult() == 1 and not Deals.settle(), "nothing bought, nothing given")
	Deals.note_run(4, true, T0)
	Deals.note_run(7, false, T0)
	check(Deals.starter_left(T0) == 0, "no offer to someone who has barely swum")
	Deals.note_run(5, true, T0)
	check(Deals.starter_left(T0) == 48 * H, "a new best on run 5 opens it for 48 h")
	Deals.note_run(9, true, T0 + H)
	check(Deals.starter_left(T0 + H) == 47 * H, "and nothing opens it again")
	check(Deals.starter_slot(T0) == ReviewRules.SLOT_OPEN, "it shows at once")
	Deals.note_shown(ReviewRules.SLOT_OPEN, T0)
	check(Deals.starter_slot(T0 + H) == ReviewRules.SLOT_NONE, "then leaves them alone")
	check(Deals.starter_slot(T0 + 20 * H) == ReviewRules.SLOT_MID, "until the second day")
	check(Deals.starter_left(T0 + 49 * H) == 0, "over after 48 h")
	Deals.note_run(30, true, T0 + 60 * H)
	check(Deals.starter_left(T0 + 60 * H) == 0, "for good")
	check(Deals.starter_saves() == 60 and is_equal_approx(Deals.starter_worth(), 4.98), "worth $4.98, saves 60%%")
	clean.call()
	Deals.note_run(8, false, T0)
	check(Deals.starter_left(T0) > 0, "run 8 opens it without a record")
	store._own(&"starter_pack")
	Deals.settle()
	Deals.settle()
	check(int(save.get_value("shells")) == Deals.STARTER_SHELLS, "the starter pack pays its shells once")
	check(store.owns(&"no_ads") and store.no_ads() and Deals.starter_left(T0) == 0, "takes the ads away, and the offer")
	clean.call()
	store._own(&"no_ads")
	Deals.note_run(20, true, T0)
	check(Deals.starter_left(T0) == 0, "no starter offer once the ads are gone")
	store._own(&"shell_doubler")
	check(Deals.mult() == 2, "the doubler doubles")
	store._grant_pack(&"shells_3", "tx1")
	store._grant_pack(&"shells_3", "tx1")
	check(int(save.get_value("shells")) == 1500, "a pack is paid once per purchase")
	var last := 0.0
	var fair := true
	for id in Deals.PACKS:
		var p: Dictionary = store.product(id)
		var per: float = float(p.amount) / store.price_value(id)
		fair = fair and per > last
		last = per
	check(fair, "a bigger pack is always the better deal")
	for k: String in before:
		save.set_value(k, before[k])
	save.set_local("starter", local)
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
