# Checks the store tools' maths and example configs (tools/store/). Run by tools/test.sh.
extends SceneTree

var fails := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)


func _init() -> void:
	# The expand view: the base viewport grown along the long side to the device's aspect.
	var v: Vector2 = StoreDevices.view_size(Vector2i(1320, 2868), Vector2(720, 1280))
	_check(is_equal_approx(v.x, 720.0), "view width keeps the base width on a tall phone")
	_check(is_equal_approx(v.y / v.x, 2868.0 / 1320.0), "view keeps the device aspect")
	var ipad: Vector2 = StoreDevices.view_size(Vector2i(2064, 2752), Vector2(720, 1280))
	_check(is_equal_approx(ipad.y, 1280.0), "view height keeps the base height on an iPad")
	# Insets: the device's safe area in view units.
	var ins: Vector4 = StoreDevices.insets("iphone69", v)
	_check(is_equal_approx(ins.y, 62.0 * v.y / 956.0), "top inset scales from points")
	_check(is_equal_approx(ins.w, 34.0 * v.y / 956.0), "bottom inset scales from points")
	_check(ins.x == 0.0 and ins.z == 0.0, "no side insets in portrait")
	# Fit: the largest rect of an aspect inside a box, centred.
	var r: Rect2 = StoreDevices.fit(Vector2(100, 200), Rect2(0, 0, 400, 400))
	_check(r.size.is_equal_approx(Vector2(200, 400)) and is_equal_approx(r.position.x, 100.0), "fit centres a tall picture")
	_check(is_equal_approx(StoreDevices.movie_time(30, 60), 3.0), "movie time counts from the take's first frame")
	# The store language: LOCALE picks a headline's language, then its base, then English; output goes under out/<locale>.
	var head := {"en": "ONE TAP", "de": "EIN TIPP", "pt": "UM TOQUE"}
	OS.set_environment("LOCALE", "de")
	_check(StoreDevices.text(head) == "EIN TIPP", "LOCALE=de picks the German headline")
	_check(StoreDevices.out_root() == "res://tools/store/out/de", "LOCALE=de writes under out/de")
	OS.set_environment("LOCALE", "pt_BR")
	_check(StoreDevices.text(head) == "UM TOQUE", "pt_BR falls back to pt")
	OS.set_environment("LOCALE", "ja")
	_check(StoreDevices.text(head) == "ONE TAP", "a language with no headline gets English")
	_check(StoreDevices.text("PLAIN") == "PLAIN", "a plain string is the same in every language")
	OS.set_environment("LOCALE", "en")
	_check(StoreDevices.locale() == "" and StoreDevices.out_root() == "res://tools/store/out", "English stays in out/")
	OS.unset_environment("LOCALE")
	# Tables and examples.
	for id: String in StoreDevices.DEVICES:
		var d: Dictionary = StoreDevices.DEVICES[id]
		for k: String in ["px", "pt", "top", "bottom", "slot"]:
			_check(d.has(k), "%s has %s" % [id, k])
	for id: String in StoreDevices.ART:
		var a: Dictionary = StoreDevices.ART[id]
		_check(a.has("px") and a.has("safe"), "%s art has px and safe" % id)
		var safe: Rect2 = a["safe"]
		_check(Rect2(Vector2.ZERO, Vector2(a["px"] as Vector2i)).encloses(safe), "%s safe box sits inside the art" % id)
	for p: String in ["res://tools/store/shots.example.json", "res://tools/store/reel.example.json"]:
		var j: Variant = StoreDevices.load_json(p)
		_check(j is Dictionary and not (j as Dictionary).is_empty(), "%s parses" % p)
	var shots: Dictionary = StoreDevices.load_json("res://tools/store/shots.example.json")
	_check((shots.get("shots", []) as Array).size() >= 3, "shots example has the 3 Apple asks for")
	var reel: Dictionary = StoreDevices.load_json("res://tools/store/reel.example.json")
	_check(StoreDevices.DEVICES.has(reel.get("dev", "")), "reel example names a known device")
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
