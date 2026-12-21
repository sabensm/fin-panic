extends Node
## Frames captured screens into App Store screenshots and listing art: a background, a headline, the screen in
## a rounded bezel. Reads tools/store/shots.json (copy shots.example.json) and the PNGs grab.gd saved.
##   godot --path . res://tools/store/studio.tscn --resolution 300x600     (or tools/store/run.sh res://tools/store/studio.tscn)
## Settings (environment): SHOTS (json path), DEVS (default "iphone69,iphone63,ipad13"), ONLY (one shot name),
##   SAFE=1 outlines listing art's safe box, LOCALE=de (the German headlines and screens, under out/de/).
## Output: tools/store/out/studio/<slot>/<name>.png, RGB, exact size.

const MASK := preload("res://tools/store/round_mask.gdshader")

var cfg: Dictionary
var font: Font


func _ready() -> void:
	StoreDevices.apply_locale()
	cfg = StoreDevices.load_json(StoreDevices.env("SHOTS", "res://tools/store/shots.json"))
	if cfg.is_empty():
		push_error("WARN_STORE no tools/store/shots.json (copy shots.example.json)")
		get_tree().quit(1)
		return
	var fp := str(cfg.get("font", ""))
	font = (load(fp) as Font) if fp != "" and ResourceLoader.exists(fp) else ThemeDB.fallback_font
	var only := StoreDevices.env("ONLY")
	var n := 0
	for dev in StoreDevices.env("DEVS", "iphone69,iphone63,ipad13").split(",", false):
		for s: Dictionary in cfg.get("shots", []):
			if only == "" or only == s.get("name"):
				n += int(await _shot(dev, s))
	for a: Dictionary in cfg.get("art", []):
		if only == "" or only == a.get("name"):
			n += int(await _art(a))
	print("STUDIO_DONE %d images" % n)
	get_tree().quit()


func _shot(dev: String, s: Dictionary) -> bool:
	var d := StoreDevices.device(dev)
	var px: Vector2i = d["px"]
	var screen := _screen(str(s.get("dev", dev)), str(s.get("grab", s.get("name", ""))))
	if screen == null:
		return false
	var root := _canvas(px, s)
	var size := Vector2(px)
	var k := size.x / 1320.0  # every number below is for a 1320-wide canvas
	var head_box := Rect2(80 * k, size.y * 0.045, size.x - 160 * k, size.y * 0.17)
	_band(root, s, head_box.grow(30 * k), size)
	_headline(root, s, head_box, 150 * k)
	var box := Rect2(size.x * 0.08, size.y * 0.25, size.x * 0.84, size.y * 0.72)
	_framed(root, screen, StoreDevices.fit(Vector2(screen.get_size()), box), float(s.get("tilt", 0.0)), k)
	var out := "%s/studio/%s" % [StoreDevices.out_root(), d["slot"]]
	return await _save(root, px, out, str(s.get("name", "shot")))


## Listing art: the screen on one side of the safe box, the headline on the other.
func _art(a: Dictionary) -> bool:
	var spec: Dictionary = StoreDevices.ART.get(str(a.get("kind", a.get("name", ""))), {})
	if spec.is_empty():
		push_warning("WARN_STORE art kind must be header, search or universal")
		return false
	var screen := _screen(str(a.get("dev", "iphone69")), str(a.get("grab", "")))
	if screen == null:
		return false
	var px: Vector2i = spec["px"]
	var safe: Rect2 = spec["safe"]
	var root := _canvas(px, a)
	var k := safe.size.y / 661.0
	var left := Rect2(safe.position, Vector2(safe.size.x * 0.56, safe.size.y))
	var right := Rect2(safe.position + Vector2(safe.size.x * 0.6, -safe.size.y * 0.15),
		Vector2(safe.size.x * 0.4, safe.size.y * 1.3))
	_headline(root, a, left, 150 * k, HORIZONTAL_ALIGNMENT_LEFT)
	_framed(root, screen, StoreDevices.fit(Vector2(screen.get_size()), right), float(a.get("tilt", 4.0)), k * 0.5)
	if StoreDevices.env("SAFE") == "1":
		var r := ReferenceRect.new()
		r.position = safe.position
		r.size = safe.size
		r.border_color = Color.RED
		r.border_width = 6
		r.editor_only = false
		root.add_child(r)
	return await _save(root, px, StoreDevices.out_root() + "/studio/listing", "%s-%dx%d" % [a.get("name", "art"), px.x, px.y])


func _screen(dev: String, grab: String) -> Texture2D:
	var path := "%s/screens/%s/%s.png" % [StoreDevices.out_root(), dev, grab]
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img == null:
		push_warning("WARN_STORE missing %s (run grab first)" % path)
		return null
	return ImageTexture.create_from_image(img)


func _color(v: Variant, fallback: Color) -> Color:
	return Color.from_string(str(v), fallback) if v != null else fallback


## A SubViewport the size of the output with the background: one colour or a top-to-bottom gradient.
func _canvas(px: Vector2i, s: Dictionary) -> Control:
	var vp := SubViewport.new()
	vp.size = px
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var root := Control.new()
	root.size = Vector2(px)
	vp.add_child(root)
	var bg: Variant = s.get("bg", cfg.get("bg", ["#14204a", "#2b4fa8"]))
	var cols: Array = bg if bg is Array else [bg, bg]
	var g := Gradient.new()
	g.set_color(0, _color(cols[0], Color.BLACK))
	g.set_color(1, _color(cols[cols.size() - 1], Color.BLACK))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	gt.width = 64
	gt.height = 256
	var r := TextureRect.new()
	r.texture = gt
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.size = Vector2(px)
	root.add_child(r)
	return root


## A slanted colour band behind the headline ("band": "#ff5a4a" in the shot).
func _band(root: Control, s: Dictionary, box: Rect2, size: Vector2) -> void:
	if not s.has("band"):
		return
	var slant := box.size.y * 0.18
	var p := Polygon2D.new()
	p.color = _color(s["band"], Color.RED)
	p.polygon = PackedVector2Array([
		Vector2(-20, box.position.y + slant), Vector2(size.x + 20, box.position.y - slant),
		Vector2(size.x + 20, box.end.y - slant), Vector2(-20, box.end.y + slant)])
	root.add_child(p)


## The headline (fitted to the box width, up to 3 lines) and an optional sub line under it.
func _headline(root: Control, s: Dictionary, box: Rect2, big: float,
		align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var ink := _color(s.get("ink", cfg.get("ink", "#ffffff")), Color.WHITE)
	var outline := _color(s.get("outline", cfg.get("outline", "#00000000")), Color(0, 0, 0, 0))
	var head := StoreDevices.text(s.get("head", ""))
	var sub := StoreDevices.text(s.get("sub", ""))
	var size := fit_font(head, big, box.size.x)
	var lines := head.split("\n").size()
	var head_h := size * 1.1 * lines
	var y := box.position.y + (box.size.y - head_h - (size * 0.55 if sub != "" else 0.0)) * 0.5
	_label(root, head, Rect2(box.position.x, y, box.size.x, head_h), size, ink, outline, align)
	if sub != "":
		_label(root, sub, Rect2(box.position.x, y + head_h, box.size.x, size * 0.55), size * 0.4,
			Color(ink, 0.85), outline, align)


## The largest font size up to `big` at which every line of `text` fits `width`.
func fit_font(text: String, big: float, width: float) -> float:
	var size := big
	while size > 12.0:
		var widest := 0.0
		for line in text.split("\n"):
			widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size)).x)
		if widest <= width:
			break
		size -= 2.0
	return size


func _label(root: Control, text: String, box: Rect2, size: float, ink: Color, outline: Color,
		align: HorizontalAlignment) -> void:
	var l := Label.new()
	l.text = text
	l.position = box.position
	l.size = box.size
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = int(size)
	ls.font_color = ink
	ls.line_spacing = -size * 0.1
	if outline.a > 0.0:
		ls.outline_color = outline
		ls.outline_size = int(size * 0.12)
	l.label_settings = ls
	root.add_child(l)


## The screen with rounded corners inside a dark bezel, turned `tilt` degrees about its centre.
func _framed(root: Control, tex: Texture2D, r: Rect2, tilt: float, k: float) -> void:
	var holder := Control.new()
	holder.position = r.position
	holder.size = r.size
	holder.pivot_offset = r.size * 0.5
	holder.rotation_degrees = tilt
	root.add_child(holder)
	var radius := r.size.x * 0.075
	var bezel := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("101218")
	sb.set_corner_radius_all(int(radius + 18 * k))
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = int(40 * k)
	sb.shadow_offset = Vector2(0, 16 * k)
	bezel.add_theme_stylebox_override("panel", sb)
	bezel.position = Vector2(-18, -18) * k
	bezel.size = r.size + Vector2(36, 36) * k
	holder.add_child(bezel)
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = r.size
	var m := ShaderMaterial.new()
	m.shader = MASK
	m.set_shader_parameter("size", r.size)
	m.set_shader_parameter("radius", radius)
	t.material = m
	holder.add_child(t)


func _save(root: Control, px: Vector2i, dir: String, file: String) -> bool:
	var vp := root.get_parent() as SubViewport
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path := "%s/%s.png" % [dir, file]
	img.save_png(path)
	print("SAVED %s (%dx%d)" % [path, px.x, px.y])
	vp.queue_free()
	return true
