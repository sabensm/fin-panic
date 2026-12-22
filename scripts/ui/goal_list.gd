class_name GoalList
extends VBoxContainer
## The three goals: what to do, how far along, and what it pays. On a dark panel (over the water) or a cream card.

const INK := Color("13324a")
var on_dark := true


func _init(dark := true) -> void:
	on_dark = dark
	add_theme_constant_override("separation", 10)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_goals(goals: Array[Dictionary]) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for g in goals:
		add_child(_row(g))


func _row(g: Dictionary) -> Control:
	var ink := Color.WHITE if on_dark else INK
	var good := Color("7ff0b2") if on_dark else Color("1fa564")
	var v := Slip3Ui.vbox(4)
	var top := Slip3Ui.hbox(8)
	var words := Slip3Ui.label(Goals.text(g), 26, good if g.done else ink, HORIZONTAL_ALIGNMENT_LEFT, true)
	words.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	top.add_child(words)
	var pay := Slip3Ui.label("+%d" % int(g.pay), 26, good if g.done else (Color("ffd23f") if on_dark else Color("d98a00")))
	top.add_child(pay)
	top.add_child(ShellIcon.new(30.0))
	v.add_child(top)
	var under := Slip3Ui.hbox(12)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = maxf(1.0, float(g.need))
	bar.value = float(g.have)
	bar.custom_minimum_size.y = 12
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for st: Array in [["background", Color(1, 1, 1, 0.2) if on_dark else Color("e6dccb")], ["fill", Color("2fc97e")]]:
		var b := StyleBoxFlat.new()
		b.bg_color = st[1]
		b.set_corner_radius_all(6)
		bar.add_theme_stylebox_override(st[0], b)
	under.add_child(bar)
	var count := Slip3Ui.label(tr("DONE!") if g.done else "%s/%s" % [Slip3Ui.fmt_int(int(g.have)), Slip3Ui.fmt_int(int(g.need))], 20,
		good if g.done else Color(ink, 0.7), HORIZONTAL_ALIGNMENT_RIGHT)
	count.custom_minimum_size.x = 96
	under.add_child(count)
	v.add_child(under)
	return v
