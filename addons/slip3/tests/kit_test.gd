extends SceneTree
## Pure checks of the kit: the cross-device save merge, the review caps, the offer slots, dates.
##   godot --headless --path . --script res://addons/slip3/tests/kit_test.gd     -> FAILS: 0

var fails := 0

const DEFAULTS := {"coins": 0, "best": 0, "owned": [], "look": ""}
const RULES := {"coins": "sum", "best": "max", "owned": "union", "look": "newest"}


func _init() -> void:
	_merge_tests()
	_review_tests()
	_offer_tests()
	_date_tests()
	_idle_tests()
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + what)


func rec(device: String, epoch: int, own: Dictionary, vals: Dictionary, stamps: Dictionary) -> Dictionary:
	return {"device": device, "epoch": epoch, "own": own, "vals": vals, "stamps": stamps}


func _merge_tests() -> void:
	# Phone earned 100 and spent 30; iPad earned 50 offline. Both changes count.
	var phone := rec("a", 0, {"coins": 70}, {"best": 500, "owned": ["hat"], "look": "red"}, {"look": 10})
	var ipad := rec("b", 0, {"coins": 50}, {"best": 800, "owned": ["cap", "hat"], "look": "blue"}, {"look": 20})
	# The iPad's record comes back through iCloud as JSON (ints become floats).
	var ipad_json: Variant = JSON.parse_string(JSON.stringify(ipad))
	var r := Slip3Merge.merge(DEFAULTS, RULES, phone, [ipad_json])
	var p: Dictionary = r.progress
	check(p.coins == 120 and typeof(p.coins) == TYPE_INT, "sum: 0 + 70 + 50 = 120 as an int (got %s)" % p.coins)
	check(p.best == 800, "max: best 800 (got %s)" % p.best)
	check(p.owned == ["hat", "cap"], "union: mine first, then theirs (got %s)" % [p.owned])
	check(p.look == "blue", "newest: the later stamp wins (got %s)" % p.look)
	check(not bool(r.reset), "no reset at the same epoch")
	check((r.record as Dictionary).own.coins == 70, "my own net change is untouched by the merge")

	# Same merge seen from the iPad: the same progress.
	var r2 := Slip3Merge.merge(DEFAULTS, RULES, ipad, [phone])
	check(r2.progress.coins == 120 and r2.progress.best == 800 and r2.progress.look == "blue",
		"both devices agree (got %s)" % [r2.progress])

	# A tie on the stamp goes to the higher device id, on both sides.
	var x := rec("a", 0, {}, {"look": "red"}, {"look": 30})
	var y := rec("b", 0, {}, {"look": "blue"}, {"look": 30})
	check(Slip3Merge.merge(DEFAULTS, RULES, x, [y]).progress.look == "blue"
		and Slip3Merge.merge(DEFAULTS, RULES, y, [x]).progress.look == "blue", "newest tie: higher device id")

	# A reset on a third device (epoch 1) wipes the others' older progress.
	var wiped := Slip3Merge.blank("c", 1)
	var r3 := Slip3Merge.merge(DEFAULTS, RULES, phone, [ipad, wiped])
	check(bool(r3.reset), "a higher epoch resets this device")
	check(r3.progress.coins == 0 and r3.progress.best == 0 and (r3.progress.owned as Array).is_empty(),
		"after a reset progress is the defaults (got %s)" % [r3.progress])
	check(int((r3.record as Dictionary).epoch) == 1, "my record moves to the new epoch")

	# An older epoch's record counts for nothing; junk is ignored.
	var stale := rec("d", -1, {"coins": 999}, {"best": 99999}, {})
	var r4 := Slip3Merge.merge(DEFAULTS, RULES, phone, [stale, "junk", null, 42])
	check(r4.progress.coins == 70 and r4.progress.best == 500, "older epochs and junk are ignored (got %s)" % [r4.progress])

	# My own record arriving as an "other" (read back from iCloud) is not counted twice.
	var r5 := Slip3Merge.merge(DEFAULTS, RULES, phone, [phone.duplicate(true)])
	check(r5.progress.coins == 70, "my own record is not counted twice (got %s)" % r5.progress.coins)


func _review_tests() -> void:
	var day := 86400
	var st := ReviewRules.new_state()
	check(ReviewRules.note(st, "new_best"), "a trigger waits")
	check(not ReviewRules.note(st, "purchase"), "one waits at a time")
	var t := 1_800_000_000
	var r := ReviewRules.take(st, t, 3, 14)
	check(bool(r.asked) and r.trigger == "new_best" and r.ask_n == 1, "first ask goes through")
	check(not ReviewRules.note(st, "new_best"), "a trigger fires once")
	ReviewRules.note(st, "purchase")
	r = ReviewRules.take(st, t + 3 * day, 3, 14)
	check(not bool(r.asked) and r.blocked == "gap", "14 days apart (got %s)" % [r])
	check(str(st.pending) == "", "a blocked trigger is used up")
	ReviewRules.note(st, "purchase")
	check(bool(ReviewRules.take(st, t + 15 * day, 3, 14).asked), "after the gap it asks")
	ReviewRules.note(st, "streak")
	check(bool(ReviewRules.take(st, t + 30 * day, 3, 14).asked), "third ask in the year")
	ReviewRules.note(st, "level_10")
	check(ReviewRules.take(st, t + 60 * day, 3, 14).blocked == "year", "three a year")
	ReviewRules.note(st, "level_20")
	check(bool(ReviewRules.take(st, t + 366 * day, 3, 14).asked), "a year later it asks again")
	check(ReviewRules.take(st, t + 400 * day, 3, 14).is_empty(), "nothing waiting: {}")
	var old := ReviewRules.fixed({"asks": [1]})
	check(old.has("fired") and old.has("pending"), "an older state gets its missing keys")


func _offer_tests() -> void:
	var h := 3600
	var now := 1_800_000_000
	var until := now + 48 * h
	check(ReviewRules.offer_slot(until, 0, 0, now) == ReviewRules.SLOT_OPEN, "offer: first show as it opens")
	var used := 1 << ReviewRules.SLOT_OPEN
	check(ReviewRules.offer_slot(until, used, now, now + 2 * h) == ReviewRules.SLOT_NONE, "offer: nothing at 46 h left")
	check(ReviewRules.offer_slot(until, used, now, now + 18 * h) == ReviewRules.SLOT_MID, "offer: mid at 30 h left")
	used |= 1 << ReviewRules.SLOT_MID
	check(ReviewRules.offer_slot(until, used, now + 18 * h, now + 32 * h) == ReviewRules.SLOT_LAST, "offer: last under 18 h")
	check(ReviewRules.offer_slot(until, used, now + 30 * h, now + 32 * h) == ReviewRules.SLOT_NONE, "offer: 6 h after a show")
	check(ReviewRules.offer_slot(until, used, 0, until + 1) == ReviewRules.SLOT_NONE, "offer: over")


func _date_tests() -> void:
	check(Slip3.days_between("2026-12-31", "2027-01-01") == 1, "days_between across a year")
	check(Slip3.days_between("2026-03-07", "2026-03-09") == 2, "days_between across a DST change")
	check(Slip3.days_between("2026-12-14", "2026-12-14") == 0, "days_between same day")
	var u := Slip3.uuid4()
	check(u.length() == 36 and u[14] == "4", "uuid4 shape (%s)" % u)
	var v := Slip3.uuid7()
	check(v.length() == 36 and v[14] == "7", "uuid7 shape (%s)" % v)


func _idle_tests() -> void:
	var before := Engine.max_fps
	var n := Slip3Idle.new()
	n.tick(10.0)
	check(not n.is_idle() and Engine.max_fps == before, "idle: nothing happens until the game marks a calm screen")
	n.set_calm(true)
	n.tick(Slip3Idle.CALM_AFTER - 0.5)
	check(not n.is_idle(), "idle: not before CALM_AFTER seconds")
	n.tick(1.0)
	check(n.is_idle() and Engine.max_fps == Slip3Idle.IDLE_FPS, "idle: IDLE_FPS once quiet (got %d)" % Engine.max_fps)
	n.poke()
	check(not n.is_idle() and Engine.max_fps == 0, "idle: a touch brings the full rate back (got %d)" % Engine.max_fps)
	n.awake = 60
	n.tick(Slip3Idle.CALM_AFTER + 0.1)
	n.set_calm(false)
	check(not n.is_idle() and Engine.max_fps == 60, "idle: leaving the calm screen restores the awake cap (got %d)" % Engine.max_fps)
	n.tick(10.0)
	check(not n.is_idle(), "idle: stays awake in play")
	n.free()
	Engine.max_fps = before
