class_name ShellIcon
extends Control
## The shell, drawn in code: beside every number of shells. paint() draws one on any canvas.

const PINK := Color("ff8fa3")
const CREAM := Color("fff1e0")
const INK := Color("13324a")


func _init(px := 36.0) -> void:
	custom_minimum_size = Vector2(px, px)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	ShellIcon.paint(self, size * 0.5, minf(size.x, size.y) * 0.5)


static func paint(on: CanvasItem, at: Vector2, r: float, a := 1.0) -> void:
	for ring: Array in [[1.0, INK], [0.82, PINK]]:
		var pts := PackedVector2Array()
		var k: float = ring[0]
		var foot := at + Vector2(0, r * 0.72)
		pts.append(foot + Vector2(r * 0.26, 0) * k)
		for i in 21:  # a scalloped fan, right to left
			var ang := lerpf(0.12, PI - 0.12, i / 20.0)
			var scallop := 1.0 - 0.09 * absf(cos(i / 20.0 * PI * 5.0))
			pts.append(at + Vector2(cos(ang), -sin(ang) * 0.95 + 0.12) * r * scallop * k)
		pts.append(foot + Vector2(-r * 0.26, 0) * k)
		on.draw_colored_polygon(pts, Color(ring[1], a))
	for i in 4:
		var ang := lerpf(0.55, PI - 0.55, i / 3.0)
		on.draw_line(at + Vector2(0, r * 0.5), at + Vector2(cos(ang), -sin(ang)) * r * 0.6, Color(CREAM, a), maxf(1.5, r * 0.1), true)
