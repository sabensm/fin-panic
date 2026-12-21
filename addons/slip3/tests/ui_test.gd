extends SceneTree
## Pure checks of the screen kit (addons/slip3/ui): the iPad scale, the column, safe-area units, the tap rule,
## the licences table.
##   godot --headless --path . --script res://addons/slip3/tests/ui_test.gd     -> FAILS: 0

var fails := 0


func _init() -> void:
	_scale_tests()
	_safe_area_tests()
	_tap_tests()
	_licence_tests()
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + what)


func _scale_tests() -> void:
	check(Slip3Ui.ui_scale_for(Vector2(393, 852)) == 1.0, "iPhone 16 keeps 1.0")
	check(Slip3Ui.ui_scale_for(Vector2(440, 956)) == 1.0, "Pro Max keeps 1.0")
	check(Slip3Ui.ui_scale_for(Vector2.ZERO) == 1.0, "unknown screen keeps 1.0")
	var ipad := Slip3Ui.ui_scale_for(Vector2(820, 1180))
	check(ipad < 0.8 and ipad > 0.65, "iPad Air shrinks to about 0.72 (got %.3f)" % ipad)
	check(Slip3Ui.ui_scale_for(Vector2(1180, 820)) == ipad, "landscape uses the short side")
	var big := Slip3Ui.ui_scale_for(Vector2(1032, 1376))
	check(big >= GameServices.UI_SCALE_MIN and big < ipad, "13-inch iPad shrinks more, not past the floor")
	check(Slip3Ui.column_width(720.0) == 656.0, "phone column is the width less margins")
	check(Slip3Ui.column_width(1400.0) == GameServices.UI_COLUMN_MAX, "wide column stops at UI_COLUMN_MAX")


func _safe_area_tests() -> void:
	# iPhone 16 Pro: 1206 x 2622 px, safe area from y 186 to 2622 - 102.
	var i := Slip3SafeArea.to_view(Rect2(0, 186, 1206, 2622 - 186 - 102), Vector2(1206, 2622), Vector2(720, 1565))
	check(absf(i.y - 186.0 * 720.0 / 1206.0) < 0.01, "top inset in viewport units")
	check(absf(i.w - 102.0 * 720.0 / 1206.0) < 0.01, "bottom inset in viewport units")
	check(i.x == 0.0 and i.z == 0.0, "no side insets in portrait")


func _tap_tests() -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	var touch := InputEventScreenTouch.new()
	touch.pressed = false
	check(not Slip3Ui.is_tap_release(press), "a press is not a tap")
	check(Slip3Ui.is_tap_release(release), "a left release is a tap")
	check(not Slip3Ui.is_tap_release(touch), "the touch event is left to its emulated mouse twin")


func _licence_tests() -> void:
	var md := """# Ledger

Some words.

| Asset | Source URL | Author | Licence | Date | Files |
|---|---|---|---|---|---|
| Godot Engine | https://godotengine.org | Godot contributors | MIT | 2026-11-22 | engine |
| Kenney Blocks | https://kenney.nl | Kenney | CC0 | 2026-12-01 | art/export/blocks |
"""
	var rows := Slip3Settings.parse_licenses(md)
	check(rows.size() == 2, "two credit rows (got %d)" % rows.size())
	if rows.size() == 2:
		check(rows[1].asset == "Kenney Blocks" and rows[1].licence == "CC0", "cells read in order")
	check(Slip3Settings.parse_licenses("").is_empty(), "empty file, no rows")
