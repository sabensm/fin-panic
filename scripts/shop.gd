class_name Shop
extends RefCounted
## What the wardrobe costs, in shells. Shells are earned by swimming, or bought in packs (scripts/ui/shell_shop.gd); nothing here has a real-money price.
## A free item (Cosmetics.ITEMS "free") has no price; everything else must have one here.
## A run earns about 10 (casual) to 20 (decent) shells plus about 5 from goals. Beaches cost about what clothes do (Mike, 2026-12-23: "just
## introductions, they're not worth a ton in gameplay"): all ten come to about one swimmer's whole wardrobe.
## Seas (5,000 and up, not built) are the big thing to save for.

const PRICES := {
	&"hat_melon": 40, &"eyes_lime": 40, &"face_silver": 50, &"tube_donut": 60,
	&"suit_sailor": 80, &"suit_dots": 80, &"arms_floaties": 90, &"hat_petal": 100, &"feet_flippers": 100,
	&"face_captain": 110, &"face_ginger": 110, &"suit_palm": 120, &"suit_picnic": 120, &"hat_bucket": 120,
	&"suit_lagoon": 140, &"eyes_snorkel": 140, &"board_shark": 150, &"eyes_star": 170, &"suit_frog": 180, &"suit_mint": 180,
	&"hat_duck": 220, &"hat_shark": 280, &"suit_strap": 350, &"suit_shark": 900,
	&"suit_tangerine": 90, &"suit_bikini": 140, &"suit_gingham": 140, &"suit_dress": 160, &"suit_cherry": 160, &"suit_rash": 160,
	&"hair_curls": 150, &"hair_curls_red": 150, &"hair_waves": 170, &"hair_waves_red": 170,
	&"beach_tiki": 150, &"beach_snow": 200, &"beach_cape": 300, &"beach_cats": 350, &"beach_lagoon": 400, &"beach_cabana": 450,
	&"beach_riviera": 500, &"beach_harbour": 600, &"beach_grand": 800,
}


## The Save autoload, found by path so tests run with --script can load this file too.
static func _save() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Save")


static func wallet() -> int:
	return int(_save().get_value("shells", 0))


static func price(id: StringName) -> int:
	return int(PRICES.get(id, 0))


## Buys it and puts it on. False if they can't afford it, or already have it.
static func buy(id: StringName) -> bool:
	if Cosmetics.owned(id) or not PRICES.has(id) or wallet() < price(id):
		return false
	_save().add("shells", -price(id))
	Cosmetics.unlock(id)
	Cosmetics.equip(id)
	_save().flush()
	return true


## Remember what they had their eye on (this device).
static func wish(id: StringName) -> void:
	_save().set_local("wish", String(id))


## What they're saving for: the last thing they tried on and couldn't afford, else the cheapest they don't have.
## &"" once they own everything this swimmer can wear.
static func saving_for() -> StringName:
	var w := StringName(str(_save().local("wish", "")))
	var on := Cosmetics.who()
	if PRICES.has(w) and not Cosmetics.owned(w) and Cosmetics.fits(w, on):
		return w
	var best: StringName = &""
	for id: StringName in PRICES:
		if not Cosmetics.owned(id) and Cosmetics.fits(id, on) and (best == &"" or price(id) < price(best)):
			best = id
	return best
