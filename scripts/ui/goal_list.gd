class_name GoalList
extends VBoxContainer
## The three goals on a cream card: what to do, how far along, and what it pays.

const INK := Color("13324a")
const GOOD := Color("14804a")


func _init() -> void:
	add_theme_constant_override("separation", 14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_goals(goals: Array[Dictionary]) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for g in goals:
		add_child(_row(g))


func _row(g: Dictionary) -> Control:
	var v := Slip3Ui.vbox(4)
	var top := Slip3Ui.hbox(6)
	var words := Slip3Ui.label(Goals.text(g), 27, GOOD if g.done else INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	words.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	top.add_child(words)
	top.add_child(Slip3Ui.label("%d" % (int(g.pay) * Deals.mult()), 28, GOOD if g.done else INK))
	top.add_child(ShellIcon.new(40.0))
	v.add_child(top)
	var under := Slip3Ui.hbox(12)
	under.add_child(make_bar(float(g.have), float(g.need)))
	var count := Slip3Ui.label(tr("DONE!") if g.done else "%s/%s" % [Slip3Ui.fmt_int(int(g.have)), Slip3Ui.fmt_int(int(g.need))], 23,
		GOOD if g.done else Color(INK, 0.75), HORIZONTAL_ALIGNMENT_RIGHT)
	count.custom_minimum_size.x = 104
	under.add_child(count)
	v.add_child(under)
	return v


static func make_bar(have: float, need: float, c := Color("2fc97e")) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = maxf(1.0, need)
	bar.value = have
	bar.custom_minimum_size.y = 18
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for st: Array in [["background", Color("e0d3bd")], ["fill", c]]:
		var b := StyleBoxFlat.new()
		b.bg_color = st[1]
		b.set_corner_radius_all(9)
		bar.add_theme_stylebox_override(st[0], b)
	return bar
