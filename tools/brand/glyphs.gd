extends SceneTree
## Fredoka's letters as SVG paths (1000 units to the em, y down), for marks.py:  godot --headless --path . --script res://tools/brand/glyphs.gd
## Also turns SVG files into PNG:  ... --script res://tools/brand/glyphs.gd -- in.svg out.png width [more triples]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 3:
		for i in range(0, a.size() - 2, 3):
			var svg := FileAccess.get_file_as_string(a[i])
			var w := float(svg.get_slice("viewBox=\"0 0 ", 1).get_slice(" ", 0))
			var im := Image.new()
			im.load_svg_from_string(svg, float(a[i + 2]) / w)
			im.save_png(a[i + 1])
		quit()
		return
	var f: Font = load("res://assets/fonts/fredoka-700.woff2")
	var ts := TextServerManager.get_primary_interface()
	var rid: RID = f.get_rids()[0]
	var out := {}
	for ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz!0123456789".split(""):
		var g := ts.font_get_glyph_index(rid, 1000, ch.unicode_at(0), 0)
		var c := ts.font_get_glyph_contours(rid, 1000, g)
		var path := ""
		var from := 0
		for last: int in c.contours:
			path += _trace(c.points.slice(from, last + 1))
			from = last + 1
		out[ch] = {"d": path, "w": ts.font_get_glyph_advance(rid, 1000, g).x}
	var o := FileAccess.open("res://tools/brand/glyphs.json", FileAccess.WRITE)
	o.store_string(JSON.stringify(out))
	quit()


## One outline: x, y and kind (1 on the curve, 0 conic control, 2 cubic control).
func _trace(p: PackedVector3Array) -> String:
	var n := p.size()
	var s := 0
	while s < n and int(p[s].z) != 1:
		s += 1
	var xy := func(v: Vector2) -> String: return "%.1f %.1f " % [v.x, v.y]
	var at := func(i: int) -> Vector2: return Vector2(p[(s + i) % n].x, p[(s + i) % n].y)
	var kind := func(i: int) -> int: return int(p[(s + i) % n].z)
	var d: String = "M" + xy.call(at.call(0))
	var i := 1
	while i <= n:
		match kind.call(i):
			1:
				d += "L" + xy.call(at.call(i))
				i += 1
			2:
				d += "C" + xy.call(at.call(i)) + xy.call(at.call(i + 1)) + xy.call(at.call(i + 2))
				i += 3
			_:
				var to: Vector2 = at.call(i + 1)
				if kind.call(i + 1) == 0:
					to = (to + at.call(i)) * 0.5
					d += "Q" + xy.call(at.call(i)) + xy.call(to)
					i += 1
				else:
					d += "Q" + xy.call(at.call(i)) + xy.call(to)
					i += 2
	return d + "Z"
