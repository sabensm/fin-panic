class_name Slip3Sheet
extends Control
## A card over a dimmed screen. Taps on the shade close it (on release, so nothing underneath gets the tap), the
## back gesture / Escape closes it, and the content scrolls when it is taller than the screen. Build the content
## into `body` (a VBoxContainer) after add_child, then call open().
##
##   var s := Slip3Sheet.new()
##   add_child(s)            # under a CanvasLayer above the game
##   s.body.add_child(Slip3Ui.label("Hello"))
##   s.open()

signal closed

## How wide the card may get (base units); the column cap (GameServices.UI_COLUMN_MAX) and the screen also limit it.
var width := 640.0
## Tap anywhere (not only the shade) to close: for a reward pop-up with no buttons.
var tap_anywhere := false
var closable := true

var body: VBoxContainer
var card: PanelContainer
var _scroll: ScrollContainer
var _closing := false


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Slip3Ui.theme()
	var shade := ColorRect.new()
	shade.color = Slip3Ui.color("shade")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	card = Slip3Ui.card()
	center.add_child(card)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	card.add_child(_scroll)
	body = Slip3Ui.vbox(16)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(body)
	Slip3Ui.touch_scroll(_scroll)
	modulate.a = 0.0


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	body.resized.connect(_fit)
	_fit()


## Sizes the card: as wide as allowed, as tall as its content up to the space between the safe-area insets.
func _fit() -> void:
	if not is_inside_tree():
		return
	var view := get_viewport().get_visible_rect().size
	var i := Slip3SafeArea.insets(get_viewport())
	var w := minf(width, Slip3Ui.column_width(view.x))
	var room := view.y - i.y - i.w - 64.0
	var pad := 64.0  # card content margins, top + bottom
	_scroll.custom_minimum_size = Vector2(w - pad, minf(body.get_combined_minimum_size().y, room - pad))


func open() -> void:
	_fit()
	await get_tree().process_frame  # let the card take its size, so it grows from its centre
	if _closing:
		return
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.88, 0.88)
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "modulate:a", 1.0, 0.16)
	t.tween_property(card, "scale", Vector2.ONE, 0.24)


func close() -> void:
	if _closing:
		return
	_closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween().set_parallel()
	t.tween_property(self, "modulate:a", 0.0, 0.12)
	t.tween_property(card, "scale", Vector2(0.94, 0.94), 0.12)
	await t.finished
	closed.emit()
	queue_free()


func _gui_input(e: InputEvent) -> void:
	# Taps that reach the sheet itself landed on the shade (the card's content stops or passes to the scroll).
	if closable and Slip3Ui.is_tap_release(e):
		var on_card := card.get_global_rect().has_point(get_global_mouse_position())
		if tap_anywhere or not on_card:
			accept_event()
			close()


func _unhandled_input(e: InputEvent) -> void:
	if closable and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
