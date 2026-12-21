extends SceneTree
func _init() -> void:
	var n := 1024
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var c := Vector2(n / 2.0, n * 0.58)
	for y in n:
		for x in n:
			var p := Vector2(x, y)
			var col := Color(0.06, 0.07, 0.13).lerp(Color(0.12, 0.1, 0.28), float(y) / n)
			var d := p.distance_to(c)
			if d < 300: col = col.lerp(Color(0.45, 0.92, 1), clamp((300 - d) / 120.0, 0, 1) * 0.35)
			if d < 190: col = Color(0.45, 0.92, 1)
			if p.distance_to(c - Vector2(55, 55)) < 62: col = Color(0.92, 1, 1)
			var q := p - Vector2(760, 230)
			q = q.rotated(0.5)
			if abs(q.x) < 80 and abs(q.y) < 80: col = Color(1, 0.3, 0.4)
			if p.distance_to(Vector2(250, 220)) < 70: col = Color(1, 0.8, 0.2)
			img.set_pixel(x, y, col)
	img.save_png("res://icon.png")
	quit()
