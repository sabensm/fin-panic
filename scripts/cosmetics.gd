class_name Cosmetics
extends RefCounted
## The swimmer's wardrobe: every look, by slot. A look is a mesh (art/export/cosmetics/<mesh>.glb, built by
## art/source/scripts/build_swimmer.py) plus colours for its zones a, b, c and a print on zone a, so one mesh gives any
## number of items: a new colourway or print is one line here and no art. "skin", "tube" and "board" recolour built-in parts.
##
##   Cosmetics.outfit()              what the player has on: {slot: item id}
##   Cosmetics.equip(&"hat_duck")    put on something they own
##   Cosmetics.unlock(&"hat_duck")   they bought or won it (synced, never lost)
##   view._swimmer.wear(outfit)      show it (OceanView.wear does it mid-game)
##
## There is no price here on purpose: the shop decides how things are sold. Debug: -- --wear=hat_duck,suit_palm

const SLOTS: Array[StringName] = [&"skin", &"suit", &"hat", &"eyes", &"face", &"arms", &"feet", &"tube", &"board"]
## Slots that can be left empty.
const OPTIONAL: Array[StringName] = [&"eyes", &"face", &"arms", &"feet"]
enum Print { NONE, HOOPS, DOTS, PINSTRIPE, CENTRE, CHECKS, STARS, WAVES }

const STARTER := {
	&"skin": &"skin_peach", &"suit": &"suit_classic", &"hat": &"hat_red", &"eyes": &"eyes_navy", &"face": &"face_walrus",
	&"tube": &"tube_orange", &"board": &"board_sunset",
}

const ITEMS := {
	# Skin tones: a skin, b nose and ears, c cheeks. Free for everyone, always.
	&"skin_porcelain": {"slot": &"skin", "free": true, "a": "ffd9c2", "b": "f7b49c", "c": "f79a8c"},
	&"skin_peach": {"slot": &"skin", "free": true, "a": "f6b58a", "b": "ea9468", "c": "ee7f66"},
	&"skin_honey": {"slot": &"skin", "free": true, "a": "dd9a62", "b": "c67c48", "c": "d56a4c"},
	&"skin_almond": {"slot": &"skin", "free": true, "a": "b97a4b", "b": "9f6038", "c": "b4553c"},
	&"skin_cocoa": {"slot": &"skin", "free": true, "a": "8a5636", "b": "734328", "c": "984030"},
	&"skin_espresso": {"slot": &"skin", "free": true, "a": "5f3a28", "b": "4d2d1f", "c": "7a3329"},
	# Suits
	&"suit_classic": {"slot": &"suit", "name": "Old-Timer", "mesh": "suit_onepiece", "free": true, "a": "ffc21f", "b": "fff6e0", "c": "fff6e0", "print": Print.HOOPS, "size": 0.21},  # i18n
	&"suit_sailor": {"slot": &"suit", "name": "Sailor", "mesh": "suit_onepiece", "a": "fdfaf0", "b": "2456a6", "c": "e5383b", "print": Print.HOOPS, "size": 0.13},  # i18n
	&"suit_dots": {"slot": &"suit", "name": "Polka", "mesh": "suit_onepiece", "a": "ef4e7b", "b": "fff6f2", "c": "fff6f2", "print": Print.DOTS, "size": 0.12},  # i18n
	&"suit_palm": {"slot": &"suit", "name": "Beach Bum", "mesh": "suit_trunks", "a": "ff6b4a", "b": "ffd23f", "c": "fff6e0", "print": Print.STARS, "size": 0.15},  # i18n
	&"suit_picnic": {"slot": &"suit", "name": "Picnic", "mesh": "suit_trunks", "a": "fdfaf0", "b": "e5383b", "c": "fff6e0", "print": Print.CHECKS, "size": 0.12},  # i18n
	&"suit_lagoon": {"slot": &"suit", "name": "Lagoon", "mesh": "suit_trunks", "a": "7b4fd6", "b": "6ff0c2", "c": "fff6e0", "print": Print.WAVES, "size": 0.13},  # i18n
	&"suit_frog": {"slot": &"suit", "name": "Frogman", "mesh": "suit_wet", "a": "2f3b52", "b": "ff7a2f", "c": "ffd23f"},  # i18n
	&"suit_mint": {"slot": &"suit", "name": "Reef Diver", "mesh": "suit_wet", "a": "f25c84", "b": "34344f", "c": "8df0d2"},  # i18n
	&"suit_strap": {"slot": &"suit", "name": "Optimist", "mesh": "suit_mankini", "a": "a6f02c", "b": "a6f02c", "c": "a6f02c"},  # i18n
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
	&"face_walrus": {"slot": &"face", "name": "Walrus", "mesh": "face_moustache", "free": true, "a": "6b3d24", "b": "6b3d24", "c": "6b3d24"},  # i18n
	&"face_silver": {"slot": &"face", "name": "Silver Fox", "mesh": "face_moustache", "a": "e9e6e0", "b": "e9e6e0", "c": "e9e6e0"},  # i18n
	&"face_captain": {"slot": &"face", "name": "Sea Captain", "mesh": "face_beard", "a": "f4efe6", "b": "f4efe6", "c": "f4efe6"},  # i18n
	&"face_ginger": {"slot": &"face", "name": "Ginger Beard", "mesh": "face_beard", "a": "e0702a", "b": "e0702a", "c": "e0702a"},  # i18n
	# Arms and feet
	&"arms_floaties": {"slot": &"arms", "name": "Floaties", "mesh": "arms_floaties", "a": "ff7a2f", "b": "ffd23f", "c": "fff6e0"},  # i18n
	&"feet_flippers": {"slot": &"feet", "name": "Flippers", "mesh": "feet_flippers", "a": "2ec4a6", "b": "15806c", "c": "15806c"},  # i18n
	# Gear
	&"tube_orange": {"slot": &"tube", "name": "Lifebuoy", "free": true, "a": "ff6b35", "b": "fff6e0", "c": "fff6e0"},  # i18n
	&"tube_donut": {"slot": &"tube", "name": "Donut", "a": "ff8fc0", "b": "ffb3d4", "c": "ffffff"},  # i18n
	&"board_sunset": {"slot": &"board", "name": "Sunset", "free": true, "a": "fff3d6", "b": "ff6b35", "c": "ffb21f"},  # i18n
	&"board_shark": {"slot": &"board", "name": "Shark Board", "a": "5d88b3", "b": "fffdf5", "c": "ef4e7b"},  # i18n
}

const SHADER := preload("res://assets/shaders/character.gdshader")
const FOLDER := "res://art/export/cosmetics/%s.glb"

static var _mats := {}
static var _parts := {}  ## mesh name -> {mesh, skin}


static func in_slot(slot: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ITEMS:
		if ITEMS[id].slot == slot:
			out.append(id)
	return out


# --- Owning and wearing ------------------------------------------------------------------------------------------

## The Save autoload, found by path so tests run with --script can load this file too.
static func _save() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Save")


static func owned(id: StringName) -> bool:
	return ITEMS.has(id) and (ITEMS[id].get("free", false) or (_save().get_value("wardrobe", []) as Array).has(String(id)))


static func unlock(id: StringName) -> void:
	if ITEMS.has(id) and not owned(id):
		_save().add_item("wardrobe", String(id))


## Put on something owned. False if it isn't theirs.
static func equip(id: StringName) -> bool:
	if not owned(id):
		return false
	_store(ITEMS[id].slot, String(id))
	return true


## Take off whatever is in a slot that may be empty.
static func take_off(slot: StringName) -> void:
	if slot in OPTIONAL:
		_store(slot, "")


static func _store(slot: StringName, id: String) -> void:
	var worn: Dictionary = (_save().get_value("outfit", {}) as Dictionary).duplicate()
	worn[String(slot)] = id
	_save().set_value("outfit", worn)


## What the swimmer has on: the starter look with the player's choices over it.
static func outfit() -> Dictionary:
	var out := STARTER.duplicate()
	var worn: Dictionary = _save().get_value("outfit", {})
	for slot: StringName in SLOTS:
		var id := StringName(str(worn.get(String(slot), "-")))
		if id == &"" and slot in OPTIONAL:
			out.erase(slot)
		elif owned(id) and ITEMS[id].slot == slot:
			out[slot] = id
	return dressed(Slip3.arg("--wear").split(",", false), out)


## An outfit with some items put on over it (tools and debug; doesn't check who owns them). "no_eyes" empties a slot.
static func dressed(ids: PackedStringArray, over := STARTER) -> Dictionary:
	var out := over.duplicate()
	for id in ids:
		if id.begins_with("no_"):
			out.erase(StringName(id.trim_prefix("no_")))
		elif ITEMS.has(StringName(id)):
			out[ITEMS[StringName(id)].slot] = StringName(id)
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


## A mesh for the item, ready to hang on a swimmer's Skeleton3D (its skin binds by bone name). Null if it has none.
static func make(id: StringName) -> MeshInstance3D:
	var mesh_name: String = ITEMS[id].get("mesh", "")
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
	mi.material_override = material(id)
	return mi
