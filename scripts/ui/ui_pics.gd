class_name UiPics
extends RefCounted
## Pictures of the real models for the HUD and menus: every wardrobe item by its id, the shell, pickups, an island and the
## sharks ("shark_tiger"). Made by tools/shots/items.tscn, never by hand.

const FOLDER := "res://assets/ui/items/%s.png"

static var _pics := {}


static func pic(id: StringName) -> Texture2D:
	if not _pics.has(id):
		_pics[id] = load(FOLDER % id) if ResourceLoader.exists(FOLDER % id) else null
	return _pics[id]
