extends Node
## Cuts preview takes (grab.gd JOB=take) into an App Store preview: each segment shows part of a take with a
## headline that pops in, then an end card with the game's art. Writes every frame and reel.json (the cuts, so
## make_preview.py lays the takes' own sound under the same moments).
##   REEL=res://tools/store/reel.json tools/store/run.sh res://tools/store/reel.tscn 900
##   python3 tools/store/make_preview.py tools/store/reel.json
## Output: tools/store/out/reel/<dev>/0000.jpg ... + reel.json. Keep the total 15-30 s (Apple's limits).
## LOCALE=de cuts the German takes (out/de/takes/) with the German headlines into out/de/reel/.

const POP := 0.35

var cfg: Dictionary
var vp: SubViewport
var root: Control
var shot: TextureRect
var font: Font
var out_dir := ""
var _n := 0
var _cuts: Array = []


func _ready() -> void:
	StoreDevices.apply_locale()
	cfg = StoreDevices.load_json(StoreDevices.env("REEL", "res://tools/store/reel.json"))
	if cfg.is_empty():
		push_error("WARN_STORE no tools/store/reel.json (copy reel.example.json)")
		get_tree().quit(1)
		return
	var dev := str(cfg.get("dev", "vid_iphone"))
	var px: Vector2i = StoreDevices.device(dev)["px"]
	var fp := str(cfg.get("font", ""))
	font = (load(fp) as Font) if fp != "" and ResourceLoader.exists(fp) else ThemeDB.fallback_font
	vp = SubViewport.new()
	vp.size = px
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	root = Control.new()
	root.size = Vector2(px)
	vp.add_child(root)
	shot = TextureRect.new()
	shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	shot.size = Vector2(px)
	shot.pivot_offset = Vector2(px) * 0.5
	root.add_child(shot)
	out_dir = StoreDevices.out_root() + "/reel/" + dev
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	for s: Dictionary in cfg.get("segments", []):
		await _segment(dev, s)
	var end_t := _n / StoreDevices.FPS
	await _end_card(cfg.get("end", {}) as Dictionary)
	var f := FileAccess.open(out_dir + "/reel.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"dev": dev, "fps": StoreDevices.FPS, "frames": _n, "end_t": end_t,
		"cuts": _cuts}, "\t"))
	var secs := _n / StoreDevices.FPS
	if secs < 15.0 or secs > 30.0:
		push_warning("WARN_STORE reel is %.1f s; Apple takes 15-30 s" % secs)
	print("REEL_DONE %s (%d frames, %.1f s)" % [out_dir, _n, secs])
	get_tree().quit()


func _segment(dev: String, s: Dictionary) -> void:
	var take := str(s.get("take", ""))
	var dir := "%s/takes/%s/%s" % [StoreDevices.out_root(), dev, take]
	var info := StoreDevices.load_json(dir + "/take.json")
	if info.is_empty():
		push_warning("WARN_STORE missing take %s (run grab with JOB=take)" % dir)
		return
	var first := int(round(float(s.get("in", 0.0)) * StoreDevices.FPS))
	var count := mini(int(round(float(s.get("dur", 3.0)) * StoreDevices.FPS)), int(info["frames"]) - first)
	_cuts.append({"take": take, "t": _n / StoreDevices.FPS, "in": first / StoreDevices.FPS,
		"dur": count / StoreDevices.FPS, "first_movie_frame": int(info["first_movie_frame"]),
		"gain": float(s.get("gain", 1.0))})
	var head := _overlay(s)
	var zoom := float(s.get("zoom", 1.0))
	var tex := ImageTexture.new()
	for i in count:
		var img := Image.load_from_file(ProjectSettings.globalize_path("%s/%04d.jpg" % [dir, first + i]))
		if img == null:
			break
		if i == 0:
			tex.set_image(img)
		else:
			tex.update(img)
		shot.texture = tex
		shot.scale = Vector2.ONE * lerpf(1.0, zoom, float(i) / maxf(count - 1, 1))
		if head != null:
			head.scale = Vector2.ONE * ease_back(clampf(i / (POP * StoreDevices.FPS), 0.0, 1.0))
		await _frame()
	if head != null:
		head.queue_free()


## The headline (and an optional slanted band behind it) for a segment; null when it has none.
func _overlay(s: Dictionary) -> Control:
	var text := StoreDevices.text(s.get("head", ""))
	if text == "":
		return null
	var size := root.size
	var holder := Control.new()
	holder.size = Vector2(size.x, size.y * 0.16)
	holder.position = Vector2(0, size.y * float(s.get("y", 0.08)))
	holder.pivot_offset = holder.size * 0.5
	root.add_child(holder)
	if s.has("band"):
		var slant := holder.size.y * 0.15
		var p := Polygon2D.new()
		p.color = Color.from_string(str(s["band"]), Color.RED)
		p.polygon = PackedVector2Array([Vector2(-20, slant), Vector2(size.x + 20, -slant),
			Vector2(size.x + 20, holder.size.y - slant), Vector2(-20, holder.size.y + slant)])
		holder.add_child(p)
	var l := Label.new()
	l.text = text
	l.size = holder.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = int(size.x * 0.11)
	ls.font_color = Color.from_string(str(s.get("ink", cfg.get("ink", "#ffffff"))), Color.WHITE)
	ls.outline_color = Color.from_string(str(s.get("outline", cfg.get("outline", "#0b1030"))), Color.BLACK)
	ls.outline_size = int(size.x * 0.014)
	l.label_settings = ls
	holder.add_child(l)
	return holder


## The closing card: background, the game's art (end.art, else GameServices.BOOT_ART), and a line or two.
func _end_card(e: Dictionary) -> void:
	for c in root.get_children():
		c.queue_free()
	var size := root.size
	var bg := ColorRect.new()
	bg.color = Color.from_string(str(e.get("bg", cfg.get("bg", "#14204a"))), Color.BLACK)
	bg.size = size
	root.add_child(bg)
	var art_path := str(e.get("art", GameServices.BOOT_ART))
	var art: Control = null
	if art_path != "" and ResourceLoader.exists(art_path):
		var t := TextureRect.new()
		t.texture = load(art_path) as Texture2D
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.size = Vector2(size.x * 0.8, size.y * 0.5)
		t.position = Vector2(size.x * 0.1, size.y * 0.15)
		t.pivot_offset = t.size * 0.5
		root.add_child(t)
		art = t
	var lines: Array = e.get("lines", ["FREE ON THE APP STORE"])
	for i in lines.size():
		var l := Label.new()
		l.text = StoreDevices.text(lines[i])
		l.size = Vector2(size.x, size.y * 0.07)
		l.position = Vector2(0, size.y * (0.7 + 0.08 * i))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var ls := LabelSettings.new()
		ls.font = font
		ls.font_size = int(size.x * (0.075 if i == 0 else 0.05))
		ls.font_color = Color.from_string(str(e.get("ink", cfg.get("ink", "#ffffff"))), Color.WHITE)
		l.label_settings = ls
		root.add_child(l)
	var frames := int(float(e.get("dur", 3.0)) * StoreDevices.FPS)
	for i in frames:
		if art != null:
			art.scale = Vector2.ONE * ease_back(clampf(i / (POP * StoreDevices.FPS), 0.0, 1.0))
		await _frame()


## 0 -> 1 with a little overshoot, for pops.
static func ease_back(x: float) -> float:
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(x - 1.0, 3.0) + c * pow(x - 1.0, 2.0)


func _frame() -> void:
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg("%s/%04d.jpg" % [out_dir, _n], 0.95)
	_n += 1
