extends SceneTree
## The songs: every file is there, a song's layers are the same length and as long as its bars, and the picker steps
## round and never repeats a random song.
##   tools/run_headless.sh 60 --path . --script res://tools/tests/music_test.gd

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	for s in Songs.ALL:
		for n in Songs.LAYERS:
			var a := load(Songs.DIR % [s.id, n]) as AudioStreamOggVorbis
			check(a != null and absf(a.get_length() - Songs.BARS * Songs.bar_s(s)) < 0.005, "%s %s is %d bars long" % [s.id, n, Songs.BARS])
		for n in Songs.STINGS:
			check(load(Songs.DIR % [s.id, n]) is AudioStream, "%s %s" % [s.id, n])
		for b: int in s.land:
			check(b >= 0 and b < Songs.BARS, "%s lands on bar %d" % [s.id, b])
	var at := Songs.RANDOM
	var seen := {}
	for i in Songs.choices().size():
		seen[at] = true
		at = Songs.step(at, 1)
	check(seen.size() == Songs.ALL.size() + 2 and at == Songs.RANDOM, "the picker goes all the way round")
	check(Songs.step(Songs.RANDOM, -1) == Songs.OFF, "and backwards")
	var got := {}
	var last := &""
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 300:
		var p := Songs.pick(Songs.RANDOM, last, rng.randi())
		if p == last:
			check(false, "random repeated " + p)
		got[p] = true
		last = p
	check(got.size() == Songs.ALL.size(), "random plays them all")
	check(Songs.pick(&"surf", &"surf", 3) == &"surf", "a picked song stays")
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
