class_name Cosmetics
extends RefCounted
## The wardrobe: every look, by slot. A look is a mesh (art/export/cosmetics/<mesh>.glb, built by
## art/source/scripts/build_swimmer.py and build_her.py) plus colours for its zones a, b, c and a print on zone a, so one mesh gives any
## number of items: a new colourway or print is one line here and no art. "skin", "tube" and "board" recolour built-in parts.
##
##   Cosmetics.outfit()              what the player has on: {slot: item id}
##   Cosmetics.equip(&"hat_duck")    put on something they own
##   Cosmetics.unlock(&"hat_duck")   they bought or won it (synced, never lost)
##   view._swimmer.wear(outfit)      show it (OceanView.wear does it mid-game)
##
## Two swimmers ("who"), each with their own outfit; anything bought is owned once and fits both, unless it says "for". Three
## body types ("body"): a suit has a cut for each (build_bodies.py), <suit>__<m|f>_<body>.glb. Hair (either swimmer) has a
## second cut for under a hat, <hair>_hat.glb. "beach" is where every run starts: a look only, the rules are the same.
##
## There is no price here on purpose: the shop decides how things are sold. Debug: -- --wear=hat_duck,suit_palm

const SLOTS: Array[StringName] = [&"who", &"body", &"skin", &"hair", &"suit", &"hat", &"eyes", &"face", &"arms", &"feet", &"tube", &"board", &"beach"]
const SHARED: Array[StringName] = [&"who", &"beach"]  ## the same whoever is swimming
## Slots that can be left empty.
const OPTIONAL: Array[StringName] = [&"hair", &"eyes", &"face", &"arms", &"feet"]
enum Print { NONE, HOOPS, DOTS, PINSTRIPE, CENTRE, CHECKS, STARS, WAVES }

const STARTER := {
	&"who": &"who_him", &"body": &"body_mighty", &"beach": &"beach_home",
	&"skin": &"skin_peach", &"suit": &"suit_classic", &"hat": &"hat_red", &"eyes": &"eyes_navy", &"face": &"face_walrus",
	&"tube": &"tube_orange", &"board": &"board_sunset",
}
const STARTER_HER := {
	&"who": &"who_her", &"body": &"body_mighty", &"beach": &"beach_home",
	&"skin": &"skin_peach", &"hair": &"hair_pony", &"suit": &"suit_racer", &"hat": &"hat_none",
	&"tube": &"tube_orange", &"board": &"board_sunset",
}
## Body type -> how much bigger the whole swimmer is, and how much smaller the head: slim reads as taller.
const BUILDS := {&"body_swift": [1.07, 0.84], &"body_classic": [1.035, 0.92], &"body_mighty": [1.0, 1.0]}
## Hats that cover the hair; the others sit on top of it, this much higher (m).
const COVERS: Array[String] = ["hat_racer", "hat_petal", "hat_shark", "hat_bucket"]
## Suits with a hood of their own (suit mesh -> hood mesh). It's up when they wear no hat, and takes the suit's colours.
const HOODS := {"suit_shark": "hat_hood"}
const LIFT := {"hair_pony": 0.045, "hair_curls": 0.17, "hair_waves": 0.06}
const BODY := "res://art/export/bodies/%s_%s.glb"

const ITEMS := {
	&"who_him": {"slot": &"who", "name": "Who's Swimming?", "free": true, "a": "ffffff", "b": "ffffff", "c": "ffffff"},  # i18n
	&"who_her": {"slot": &"who", "name": "Who's Swimming?", "free": true, "a": "ffffff", "b": "ffffff", "c": "ffffff"},  # i18n
	# Body types (Mike's names). Free for everyone, always.
	&"body_swift": {"slot": &"body", "name": "Swift", "free": true, "a": "ffffff", "b": "ffffff", "c": "ffffff"},  # i18n
	&"body_classic": {"slot": &"body", "name": "Classic", "free": true, "a": "ffffff", "b": "ffffff", "c": "ffffff"},  # i18n
	&"body_mighty": {"slot": &"body", "name": "Mighty", "free": true, "a": "ffffff", "b": "ffffff", "c": "ffffff"},  # i18n
	# Skin tones: a skin, b nose and ears, c cheeks. Free for everyone, always.
	&"skin_porcelain": {"slot": &"skin", "free": true, "a": "ffd9c2", "b": "f7b49c", "c": "f79a8c"},
	&"skin_peach": {"slot": &"skin", "free": true, "a": "f6b58a", "b": "ea9468", "c": "ee7f66"},
	&"skin_honey": {"slot": &"skin", "free": true, "a": "dd9a62", "b": "c67c48", "c": "d56a4c"},
	&"skin_almond": {"slot": &"skin", "free": true, "a": "b97a4b", "b": "9f6038", "c": "b4553c"},
	&"skin_cocoa": {"slot": &"skin", "free": true, "a": "8a5636", "b": "734328", "c": "984030"},
	&"skin_espresso": {"slot": &"skin", "free": true, "a": "5f3a28", "b": "4d2d1f", "c": "7a3329"},
	# Hair: a hair, b its tie or band, c flower. The four natural ponytails are free.
	&"hair_pony": {"slot": &"hair", "name": "Ponytail", "mesh": "hair_pony", "free": true, "a": "d9622b", "b": "2ec4a6", "c": "ffffff"},  # i18n
	&"hair_pony_gold": {"slot": &"hair", "name": "Ponytail", "mesh": "hair_pony", "free": true, "a": "f2c14e", "b": "ff5d73", "c": "ffffff"},  # i18n
	&"hair_pony_brown": {"slot": &"hair", "name": "Ponytail", "mesh": "hair_pony", "free": true, "a": "6b3d24", "b": "ff7a2f", "c": "ffffff"},  # i18n
	&"hair_pony_black": {"slot": &"hair", "name": "Ponytail", "mesh": "hair_pony", "free": true, "a": "2f2422", "b": "ff5d73", "c": "ffffff"},  # i18n
	&"hair_curls": {"slot": &"hair", "name": "Big Curls", "mesh": "hair_curls", "a": "3a2420", "b": "ffc21f", "c": "ffffff"},  # i18n
	&"hair_curls_red": {"slot": &"hair", "name": "Big Curls", "mesh": "hair_curls", "a": "a8481e", "b": "2ec4a6", "c": "ffffff"},  # i18n
	&"hair_waves": {"slot": &"hair", "name": "Silver Screen", "mesh": "hair_waves", "a": "cfc3d6", "b": "ff5d73", "c": "ffd23f"},  # i18n
	&"hair_waves_red": {"slot": &"hair", "name": "Red Carpet", "mesh": "hair_waves", "a": "8a3b22", "b": "ffffff", "c": "ffd23f"},  # i18n
	# Suits
	&"suit_racer": {"slot": &"suit", "for": &"who_her", "name": "Racer", "mesh": "suit_racer", "free": true, "a": "2456a6", "b": "2ec4a6", "c": "fff6e0"},  # i18n
	&"suit_tangerine": {"slot": &"suit", "for": &"who_her", "name": "Tangerine", "mesh": "suit_racer", "a": "ff7a2f", "b": "ffd23f", "c": "fff6e0"},  # i18n
	&"suit_bikini": {"slot": &"suit", "for": &"who_her", "name": "Dotty", "mesh": "suit_bikini", "a": "ff5d73", "b": "fff6f2", "c": "fff6f2", "print": Print.DOTS, "size": 0.105},  # i18n
	&"suit_gingham": {"slot": &"suit", "for": &"who_her", "name": "Gingham", "mesh": "suit_bikini", "a": "2ec4a6", "b": "fff6f2", "c": "fff6e0", "print": Print.CHECKS, "size": 0.10},  # i18n
	&"suit_dress": {"slot": &"suit", "for": &"who_her", "name": "Swim Dress", "mesh": "suit_dress", "a": "27406b", "b": "ff5d73", "c": "fff6e0"},  # i18n
	&"suit_cherry": {"slot": &"suit", "for": &"who_her", "name": "Cherry", "mesh": "suit_dress", "a": "e5383b", "b": "fff6e0", "c": "fff6e0"},  # i18n
	&"suit_rash": {"slot": &"suit", "name": "Surf Top", "mesh": "suit_rash", "a": "2ba6a4", "b": "ffc21f", "c": "fff6e0"},  # i18n
	&"suit_classic": {"slot": &"suit", "name": "Old-Timer", "mesh": "suit_onepiece", "free": true, "a": "ffc21f", "b": "fff6e0", "c": "fff6e0", "print": Print.HOOPS, "size": 0.21},  # i18n
	&"suit_sailor": {"slot": &"suit", "name": "Sailor", "mesh": "suit_onepiece", "a": "fdfaf0", "b": "2456a6", "c": "e5383b", "print": Print.HOOPS, "size": 0.13},  # i18n
	&"suit_dots": {"slot": &"suit", "name": "Polka", "mesh": "suit_onepiece", "a": "ef4e7b", "b": "fff6f2", "c": "fff6f2", "print": Print.DOTS, "size": 0.12},  # i18n
	&"suit_palm": {"slot": &"suit", "for": &"who_him", "name": "Beach Bum", "mesh": "suit_trunks", "a": "ff6b4a", "b": "ffd23f", "c": "fff6e0", "print": Print.STARS, "size": 0.15},  # i18n
	&"suit_picnic": {"slot": &"suit", "for": &"who_him", "name": "Picnic", "mesh": "suit_trunks", "a": "fdfaf0", "b": "e5383b", "c": "fff6e0", "print": Print.CHECKS, "size": 0.12},  # i18n
	&"suit_lagoon": {"slot": &"suit", "for": &"who_him", "name": "Lagoon", "mesh": "suit_trunks", "a": "7b4fd6", "b": "6ff0c2", "c": "fff6e0", "print": Print.WAVES, "size": 0.13},  # i18n
	&"suit_frog": {"slot": &"suit", "name": "Frogman", "mesh": "suit_wet", "a": "2f3b52", "b": "ff7a2f", "c": "ffd23f"},  # i18n
	&"suit_mint": {"slot": &"suit", "name": "Reef Diver", "mesh": "suit_wet", "a": "f25c84", "b": "34344f", "c": "8df0d2"},  # i18n
	&"suit_shark": {"slot": &"suit", "name": "Open Wide", "mesh": "suit_shark", "a": "ff8066", "b": "fff9ec", "c": "a8324a"},  # i18n
	&"suit_strap": {"slot": &"suit", "for": &"who_him", "name": "Optimist", "mesh": "suit_mankini", "a": "a6f02c", "b": "a6f02c", "c": "a6f02c"},  # i18n
	# Hats
	&"hat_red": {"slot": &"hat", "name": "Club Cap", "mesh": "hat_racer", "free": true, "a": "f2412e", "b": "fff6e0", "c": "d2301f", "print": Print.CENTRE, "size": 0.15},  # i18n
	&"hat_melon": {"slot": &"hat", "name": "Melon Cap", "mesh": "hat_racer", "a": "3fb45f", "b": "1f7a42", "c": "f45b69", "print": Print.PINSTRIPE, "size": 0.13},  # i18n
	&"hat_petal": {"slot": &"hat", "name": "Petal Cap", "mesh": "hat_petal", "a": "ff8fb8", "b": "fff6f2", "c": "ffd23f"},  # i18n
	&"hat_shark": {"slot": &"hat", "name": "Shark Bait", "mesh": "hat_shark", "a": "5d88b3", "b": "fffdf5", "c": "1b2433"},  # i18n
	&"hat_duck": {"slot": &"hat", "name": "Quackers", "mesh": "hat_duck", "a": "ffd52e", "b": "ff8a1f", "c": "1b2433"},  # i18n
	&"hat_bucket": {"slot": &"hat", "name": "Bucket Hat", "mesh": "hat_bucket", "a": "fdf3d6", "b": "3b7dd8", "c": "3b7dd8"},  # i18n
	&"hat_none": {"slot": &"hat", "name": "Three Hairs", "mesh": "hat_tuft", "free": true, "a": "5a3524", "b": "5a3524", "c": "5a3524"},  # i18n
	# Eyewear
	&"eyes_navy": {"slot": &"eyes", "name": "Goggles", "mesh": "eyes_goggles", "free": true, "a": "27406b", "b": "1c2d4d", "c": "1c2d4d"},  # i18n
	&"eyes_lime": {"slot": &"eyes", "name": "Lime Goggles", "mesh": "eyes_goggles", "a": "b7f03a", "b": "2f3b52", "c": "2f3b52"},  # i18n
	&"eyes_snorkel": {"slot": &"eyes", "name": "Snorkel", "mesh": "eyes_mask", "a": "ff7a2f", "b": "2f3b52", "c": "fff6e0"},  # i18n
	&"eyes_star": {"slot": &"eyes", "name": "Film Star", "mesh": "eyes_stars", "a": "ff4f9a", "b": "3a1f4d", "c": "3a1f4d"},  # i18n
	# Face
	&"face_walrus": {"slot": &"face", "for": &"who_him", "name": "Walrus", "mesh": "face_moustache", "free": true, "a": "6b3d24", "b": "6b3d24", "c": "6b3d24"},  # i18n
	&"face_silver": {"slot": &"face", "for": &"who_him", "name": "Silver Fox", "mesh": "face_moustache", "a": "e9e6e0", "b": "e9e6e0", "c": "e9e6e0"},  # i18n
	&"face_captain": {"slot": &"face", "for": &"who_him", "name": "Sea Captain", "mesh": "face_beard", "a": "f4efe6", "b": "f4efe6", "c": "f4efe6"},  # i18n
	&"face_ginger": {"slot": &"face", "for": &"who_him", "name": "Ginger Beard", "mesh": "face_beard", "a": "e0702a", "b": "e0702a", "c": "e0702a"},  # i18n
	# Arms and feet
	&"arms_floaties": {"slot": &"arms", "name": "Floaties", "mesh": "arms_floaties", "a": "ff7a2f", "b": "ffd23f", "c": "fff6e0"},  # i18n
	&"feet_flippers": {"slot": &"feet", "name": "Flippers", "mesh": "feet_flippers", "a": "2ec4a6", "b": "15806c", "c": "15806c"},  # i18n
	# Gear
	&"tube_orange": {"slot": &"tube", "name": "Lifebuoy", "free": true, "a": "ff6b35", "b": "fff6e0", "c": "fff6e0"},  # i18n
	&"tube_donut": {"slot": &"tube", "name": "Donut", "a": "ff8fc0", "b": "ffb3d4", "c": "ffffff"},  # i18n
	&"board_sunset": {"slot": &"board", "name": "Sunset", "free": true, "a": "fff3d6", "b": "ff6b35", "c": "ffb21f"},  # i18n
	&"board_shark": {"slot": &"board", "name": "Shark Board", "a": "5d88b3", "b": "fffdf5", "c": "ef4e7b"},  # i18n
	# Starter beaches (place: its line in scripts/beaches.gd)
	&"beach_home": {"slot": &"beach", "name": "Home Beach", "place": &"home", "free": true, "a": "ffffff", "b": "ffffff", "c": "ffffff"},  # i18n
	&"beach_tiki": {"slot": &"beach", "name": "Tiki Bar", "place": &"tiki", "a": "ffffff", "b": "ffffff", "c": "ffffff"},  # i18n
	&"beach_snow": {"slot": &"beach", "name": "Snow Day", "place": &"snow", "a": "ffffff", "b": "ffffff", "c": "ffffff"},  # i18n
	&"beach_cape": {"slot": &"beach", "name": "Waddle Cove", "place": &"cape", "a": "ffffff", "b": "ffffff", "c": "ffffff"},  # i18n
	&"beach_cats": {"slot": &"beach", "name": "Nine Cats Bay", "place": &"cats", "a": "ffffff", "b": "ffffff", "c": "ffffff"},  # i18n
	&"beach_lagoon": {"slot": &"beach", "name": "Hammock Lagoon", "place": &"lagoon", "a": "ffffff", "b": "ffffff", "c": "ffffff"},  # i18n
	&"beach_cabana": {"slot": &"beach", "name": "Cabana Cove", "place": &"cabana", "a": "ffffff", "b": "ffffff", "c": "ffffff"},  # i18n
	&"beach_riviera": {"slot": &"beach", "name": "Red Roof Riviera", "place": &"riviera", "a": "ffffff", "b": "ffffff", "c": "ffffff"},  # i18n
	&"beach_harbour": {"slot": &"beach", "name": "Golden Harbour", "place": &"harbour", "a": "ffffff", "b": "ffffff", "c": "ffffff"},  # i18n
	&"beach_grand": {"slot": &"beach", "name": "Coral Grand", "place": &"grand", "a": "ffffff", "b": "ffffff", "c": "ffffff"},  # i18n
}

const SHADER := preload("res://assets/shaders/character.gdshader")
const FOLDER := "res://art/export/cosmetics/%s.glb"

static var _mats := {}
static var _parts := {}  ## mesh name -> {mesh, skin}


## Everything for a slot that this swimmer may wear ("" = either).
static func in_slot(slot: StringName, on: StringName = &"") -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ITEMS:
		if ITEMS[id].slot == slot and (on == &"" or fits(id, on)):
			out.append(id)
	return out


## Trunks, the Optimist and beards are his, the other swimwear is hers; the rest is for both.
static func fits(id: StringName, on: StringName) -> bool:
	return ITEMS[id].get("for", on) == on


# --- Owning and wearing ------------------------------------------------------------------------------------------

## The Save autoload, found by path so tests run with --script can load this file too.
static func _save() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Save")


static func owned(id: StringName) -> bool:
	return ITEMS.has(id) and (ITEMS[id].get("free", false) or (_save().get_value("wardrobe", []) as Array).has(String(id)))


static func unlock(id: StringName) -> void:
	if ITEMS.has(id) and not owned(id):
		_save().add_item("wardrobe", String(id))


## Who is swimming.
static func who() -> StringName:
	var id := StringName(str((_save().get_value("outfit", {}) as Dictionary).get("who", "who_him")))
	return id if ITEMS.has(id) and ITEMS[id].slot == &"who" else &"who_him"


## Put on something owned. False if it isn't theirs.
static func equip(id: StringName) -> bool:
	if not owned(id) or not fits(id, who()):
		return false
	_store(ITEMS[id].slot, String(id))
	if has_hood(id):
		_store(&"hat", "hat_none")
	return true


static func has_hood(id: StringName) -> bool:
	return ITEMS.has(id) and ITEMS[id].get("mesh", "") in HOODS


## Is the hood of their suit up? Any hat puts it down.
static func hooded(on: Dictionary) -> bool:
	return has_hood(on.get(&"suit", &"")) and on.get(&"hat", &"hat_none") == &"hat_none"


## The outfit with this put on over it. A suit with a hood takes the hat's place.
static func put_on(on: Dictionary, id: StringName) -> Dictionary:
	var out := on.duplicate()
	out[ITEMS[id].slot] = id
	if has_hood(id):
		out[&"hat"] = &"hat_none"
	return out


## Take off whatever is in a slot that may be empty.
static func take_off(slot: StringName) -> void:
	if slot in OPTIONAL and not (slot == &"hair" and who() == &"who_her"):
		_store(slot, "")


static func _store(slot: StringName, id: String) -> void:
	var key := "outfit" if slot in SHARED else _closet(who())
	var worn: Dictionary = (_save().get_value(key, {}) as Dictionary).duplicate()
	worn[String(slot)] = id
	_save().set_value(key, worn)


static func _closet(on: StringName) -> String:
	return "outfit_her" if on == &"who_her" else "outfit"


## What the swimmer (or the one named) has on: their starter look with the player's choices over it.
static func outfit(on: StringName = &"") -> Dictionary:
	if on == &"":
		on = who()
	var out := (STARTER_HER if on == &"who_her" else STARTER).duplicate()
	var both: Dictionary = _save().get_value("outfit", {})
	var closet: Dictionary = _save().get_value(_closet(on), {})
	for slot: StringName in SLOTS:
		if slot == &"who":
			continue
		var worn := both if slot in SHARED else closet
		var id := StringName(str(worn.get(String(slot), "-")))
		if id == &"" and slot in OPTIONAL and not (slot == &"hair" and on == &"who_her"):
			out.erase(slot)
		elif owned(id) and ITEMS[id].slot == slot and fits(id, on):
			out[slot] = id
	return dressed(Slip3.arg("--wear").split(",", false), out)


## An outfit with some items put on over it (tools and debug; doesn't check who owns them). "no_eyes" empties a slot.
static func dressed(ids: PackedStringArray, over := STARTER) -> Dictionary:
	var out := over.duplicate()
	for pick: String in ["who_him", "who_her"]:  # the other swimmer: start from their own clothes
		if pick in ids and String(over.get(&"who", &"who_him")) != pick:
			out = (STARTER_HER if pick == "who_her" else STARTER).duplicate()
	for id in ids:
		if id.begins_with("no_"):
			out.erase(StringName(id.trim_prefix("no_")))
		elif ITEMS.has(StringName(id)):
			out = put_on(out, StringName(id))
		else:
			push_warning("Cosmetics: no item called " + id)
	return out


# --- Making it -----------------------------------------------------------------------------------------------------

## The item's colours and print on the character shader.
static func material(id: StringName) -> ShaderMaterial:
	if not _mats.has(id):
		var it: Dictionary = ITEMS[id]
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("recolor", true)
		m.set_shader_parameter("col_a", Color(String(it.a)))
		m.set_shader_parameter("col_b", Color(String(it.b)))
		m.set_shader_parameter("col_c", Color(String(it.c)))
		m.set_shader_parameter("pattern", int(it.get("print", Print.NONE)))
		m.set_shader_parameter("pattern_size", float(it.get("size", 0.2)))
		if it.slot == &"skin":
			m.set_shader_parameter("flesh", 1.0)  # light bleeds through skin: its shadows stay warm
			m.set_shader_parameter("gloss", 0.14)
		_mats[id] = m
	return _mats[id]


## Which mesh an item is in this outfit: the suit cut to the body, the hair that shows under the hat. "" = nothing to see.
static func mesh_for(id: StringName, on := {}) -> String:
	var m: String = ITEMS[id].get("mesh", "")
	var hair: StringName = on.get(&"hair", &"")
	match ITEMS[id].slot:
		&"suit":
			var body := String(on.get(&"body", &"body_mighty")).trim_prefix("body_")
			if body != "mighty":
				return "%s__%s_%s" % [m, "f" if on.get(&"who", &"") == &"who_her" else "m", body]
		&"hair":
			var hat: StringName = on.get(&"hat", &"")
			if hooded(on):
				return ""
			if hat != &"" and ITEMS[hat].mesh in COVERS:
				return m + "_hat"
		&"hat":
			if hooded(on):
				return HOODS[ITEMS[on[&"suit"]].mesh]
			if m == "hat_tuft" and hair != &"":
				return ""
	return m


## How far a hat that doesn't cover the hair is lifted by it (m).
static func lift_for(id: StringName, on: Dictionary) -> float:
	var hair: StringName = on.get(&"hair", &"")
	return 0.0 if ITEMS[id].slot != &"hat" or hair == &"" or hooded(on) or ITEMS[id].mesh in COVERS else float(LIFT[ITEMS[hair].mesh])


## The bare swimmer: {"Skin", "Face" and, for her, "Brows": {mesh, skin}}. His Mighty body is the one in swimmer.glb.
static func body(on: Dictionary) -> Dictionary:
	var hers: bool = on.get(&"who", &"who_him") == &"who_her"
	var file := BODY % ["her" if hers else "him", String(on.get(&"body", &"body_mighty")).trim_prefix("body_")]
	if not _parts.has(file):
		var found := {}
		var scene: Node = (load(file) as PackedScene).instantiate()
		for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			found[String(m.name)] = {"mesh": m.mesh, "skin": m.skin}
		scene.free()
		_parts[file] = found
	return _parts[file]


## A mesh for the item, ready to hang on a swimmer's Skeleton3D (its skin binds by bone name). Null if it has none.
static func make(id: StringName, on := {}) -> MeshInstance3D:
	var mesh_name := mesh_for(id, on)
	if mesh_name == "":
		return null
	if not _parts.has(mesh_name):
		var scene: Node = (load(FOLDER % mesh_name) as PackedScene).instantiate()
		var src: MeshInstance3D = scene.find_children("Item", "MeshInstance3D", true, false)[0]
		_parts[mesh_name] = {"mesh": src.mesh, "skin": src.skin}
		scene.free()
	var mi := MeshInstance3D.new()
	mi.mesh = _parts[mesh_name].mesh
	mi.skin = _parts[mesh_name].skin
	var up := lift_for(id, on)
	if up > 0.0:
		mi.skin = mi.skin.duplicate()
		for i in mi.skin.get_bind_count():
			mi.skin.set_bind_pose(i, mi.skin.get_bind_pose(i) * Transform3D(Basis.IDENTITY, Vector3(0, up, 0)))
	mi.material_override = material(on[&"suit"] if ITEMS[id].slot == &"hat" and hooded(on) else id)
	return mi
