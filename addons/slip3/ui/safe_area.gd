class_name Slip3SafeArea
extends MarginContainer
## Keeps its children out of the notch, the Dynamic Island and the home bar. Fills its parent and pads each edge by
## the screen's safe-area inset (in viewport units) plus `pad`. Every screen's root goes inside one.
## Desktop debug: `-- --fake-notch` pads like an iPhone with a Dynamic Island.

## Store screenshots and tests pin the insets so a capture looks the same on every machine (Vector4: left, top,
## right, bottom, in viewport units). Leave at -1 to read the real screen.
static var pinned_insets := Vector4(-1, -1, -1, -1)

@export var pad := 24.0
@export var pad_top := true
@export var pad_bottom := true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_apply)
	_apply()


func _apply() -> void:
	var i := insets(get_viewport())
	add_theme_constant_override("margin_left", int(i.x + pad))
	add_theme_constant_override("margin_top", int((i.y if pad_top else 0.0) + pad))
	add_theme_constant_override("margin_right", int(i.z + pad))
	add_theme_constant_override("margin_bottom", int((i.w if pad_bottom else 0.0) + pad))


## The safe-area insets of the screen in viewport units: left, top, right, bottom.
static func insets(vp: Viewport) -> Vector4:
	if pinned_insets.x >= 0.0:
		return pinned_insets
	var view := vp.get_visible_rect().size
	if Slip3.flag("--fake-notch"):
		return Vector4(0, 118, 0, 68) * (view.x / 720.0)
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var win := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	if win.x <= 0.0 or safe.size.x <= 0:
		return Vector4.ZERO
	return to_view(Rect2(safe), win, view)


## Screen pixels to viewport units. Pure, so a test can pin it.
static func to_view(safe: Rect2, win: Vector2, view: Vector2) -> Vector4:
	var k := view.x / win.x
	return Vector4(
		maxf(safe.position.x, 0.0) * k,
		maxf(safe.position.y, 0.0) * k,
		maxf(win.x - safe.end.x, 0.0) * k,
		maxf(win.y - safe.end.y, 0.0) * k)
