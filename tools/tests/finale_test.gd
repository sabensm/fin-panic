extends SceneTree
## The ending (scripts/view/finale.gd): the camera never stands on an island, every cue comes once and in order, a skip
## drops the ones it jumps over, and it ends with the results.
##   tools/run_headless.sh 60 --path . --script res://tools/tests/finale_test.gd

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var blocked := 0
	var tried := 0
	for i in 2000:  # a bite anywhere in the lane, 3.5 m or more off the sand of one island
		var land := Vector3(rng.randf_range(-7, 7), 100, rng.randf_range(2.6, 4.6))
		var at := Vector2(rng.randf_range(-12, 12), rng.randf_range(80, 120))
		if at.distance_to(Vector2(land.x, land.y)) < land.z + 3.5:
			continue
		tried += 1
		var a := Finale.stand(at, [land])
		var cam := at + Vector2(sin(a), -cos(a)) * Finale.FAR
		var near := Geometry2D.get_closest_point_to_segment(Vector2(land.x, land.y), at, cam)
		blocked += int(near.distance_to(Vector2(land.x, land.y)) < land.z + 1.0)
	check(tried > 1000 and blocked == 0, "a clear view past the islands (%d of %d blocked)" % [blocked, tried])
	check(absf(rad_to_deg(Finale.stand(Vector2(3, 50), []))) < 30.0, "open water: the camera stays on the sunny side")
	var last := -1.0
	for c: Array in Finale.CUES:
		check(float(c[0]) >= last, "%s comes in order" % c[1])
		check(Sounds.EVENTS.has(c[1]), "%s has a sound" % c[1])
		last = c[0]
	check(Finale.SKIP_TO > Finale.FLOP and Finale.SKIP_TO < Finale.BURP, "a skip still shows the burp")
	check(Finale.BURP < 3.0, "the results are up within 3 s")
	for t: StringName in Tune.SHARKS:
		check(Finale.PERCH.has(t) and Finale.SNOUT.has(t), "%s knows where to wear a hat" % t)
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
