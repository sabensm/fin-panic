extends Node
## Screenshots of the real game for checking the look: runs main.tscn (pass -- --autoplay to let the bot swim) and
## saves the screen every EVERY seconds to tools/out/shot_NN.png.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
##     res://tools/shots/shots.tscn --resolution 720x1560 -- --autoplay
## POSE=surf|tube|tired|ride|stun|behind|meg holds the swimmer in that state. OUT_DIR (default res://tools/out) lets runs go in parallel.
## SHOP=hat opens the wardrobe on that slot, TRY=hat_duck tries one on, DO=1 then presses the big button (buy, wear, choose), DONE=1 also goes back to the title, SHELLS=120 fills the wallet (use --debug-save=fresh).
## SHOW=boat|net|whirl|rip|current|seaweed|junk|ink|tube|surfboard|best puts the first one of those just ahead (with --autoplay --far=...).
## ISLAND=raft makes the first island that kind (palm|sandbar|lighthouse|raft).
## TOUCH=1.0,1.8 puts a thumb down at those times (s), held until the next one; RETRY=1 starts from "Swim again".
## BITE=0,-5 (with WHEN=caught): the first shark catches you there, metres from the first island's middle. SKIP=0.6 touches that long after the bite.
## GOALS=3 (with WHEN=caught) finishes that many goals first: the tallest results sheet.
## PAUSE=1 opens the pause card (settings, on the title); BEST=640 sets the record before the run (use --debug-save=fresh).
## MONEY=shop|starter|both opens the shell shop, the starter offer, or the shop with the offer on; DOUBLED=1 with WHEN=caught presses "watch an ad".
## NOHUD=1 hides every overlay (clean backgrounds for mockups).
## HEAVY=130000 lists what fills any shot with more triangles than that.
## env: EVERY (s, default 2), COUNT (default 12), START (s before the first, default 1.5)

var _t := 0.0
var _n := 0
var _every := 2.0
var _count := 12
var _next := 1.5
var _when := ""  ## WHEN=caught: from the bite. WHEN=rest: wait until the swimmer rests on an island (not the beach), then start
var _main: Node
var _dir := "res://tools/out"
var _show := ""
var _touches: PackedFloat64Array = []


func _ready() -> void:
	_every = float(OS.get_environment("EVERY")) if OS.get_environment("EVERY") != "" else 2.0
	_count = int(OS.get_environment("COUNT")) if OS.get_environment("COUNT") != "" else 12
	_next = float(OS.get_environment("START")) if OS.get_environment("START") != "" else 1.5
	if OS.get_environment("OUT_DIR") != "":
		_dir = OS.get_environment("OUT_DIR")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_when = OS.get_environment("WHEN")
	_show = OS.get_environment("SHOW")
	Beaches.extra = Blockouts.LIST
	_main = load("res://scenes/main.tscn").instantiate()
	if OS.get_environment("SHELLS") != "":
		Save.add("shells", int(OS.get_environment("SHELLS")))
	if OS.get_environment("BEST") != "":
		Save.set_value("best", int(OS.get_environment("BEST")))
	add_child(_main)
	if OS.get_environment("TOUCH") != "":
		_touches = OS.get_environment("TOUCH").split_floats(",")
	if OS.get_environment("ISLAND") != "":
		var isl: Dictionary = _main.sim.islands[1]
		isl.kind = StringName(OS.get_environment("ISLAND"))
		_main.view._nodes[isl.id].queue_free()
		_main.view._nodes.erase(isl.id)
	if OS.get_environment("RETRY") != "":
		_main.call("_on_retry")
	if OS.get_environment("SHOP") != "":
		_main.call("_open_shop")
		_main.shop._open_slot(StringName(OS.get_environment("SHOP")))
		if OS.get_environment("TRY") != "":
			_main.shop._try(StringName(OS.get_environment("TRY")))
		if OS.get_environment("DO") != "":
			_main.shop._do()
		if OS.get_environment("DONE") != "":
			_main.shop.close()


func _process(dt: float) -> void:
	_t += dt
	if OS.get_environment("MONEY") != "" and _t > 0.5:
		if OS.get_environment("MONEY") != "shop":
			Deals.note_run(20, true)
		_main.call("_open_shells", OS.get_environment("MONEY") == "starter")
		OS.set_environment("MONEY", "")
	if OS.get_environment("NOHUD") != "":
		_main.hud.visible = false
		_main.shop.modulate.a = 0.0
	if not _touches.is_empty() and _t >= _touches[0]:
		_touches.remove_at(0)
		for down: bool in [false, true]:
			var e := InputEventScreenTouch.new()
			e.pressed = down
			e.position = Vector2(get_viewport().get_visible_rect().size) * Vector2(0.5, 0.75)
			Input.parse_input_event(e)
	var held: RunSim = _main.get("sim")
	if _main.get("state") == _main.State.PAUSE:  # another window took the focus: the game pauses itself, the shots go on
		if OS.get_environment("PAUSE") == "":
			_main.call("_set_paused", false)
	elif OS.get_environment("PAUSE") != "" and _t >= _next - 0.3:
		_main.call("_set_paused", true)
	if _show != "" and held and held.mode == RunSim.Mode.SWIM:
		var found := Vector2(0, held.best) if _show == "best" else Vector2.INF
		for it in held.items:
			if String(it.kind) == _show and float(it.y) > held.pos.y + 6.0 and found == Vector2.INF:
				found = Vector2(0.0 if _show in ["rip", "boat"] else float(it.x), it.y)
		if found != Vector2.INF:
			held.pos = found + Vector2(2.5, -9.0)
			held.stamina = 1.0
			held.dist = maxf(held.dist, held.pos.y)
			_main.view.cam_x = held.pos.x * 0.55
			_main.view.cam_y = held.pos.y
			_next = _t + float(OS.get_environment("LAG") if OS.get_environment("LAG") != "" else "0.4")
			_show = ""
	if held and held.mode == RunSim.Mode.SWIM:
		match OS.get_environment("POSE"):
			"surf": held.surf_t = 1.0
			"tube": held.has_tube = true
			"tired": held.stamina = 0.0
			"ride": held.ride_t = 1.0
			"stun": held.stun_t = 0.5
			"behind":  # come ashore from the far side of the first island (is the swimmer hidden by the palms?)
				if held.islands.size() > 1 and not held.islands[1].visited:
					held.pos = Vector2(held.islands[1].x + 0.4, held.islands[1].y + held.islands[1].r + 0.2)
			"meg":  # the Megalodon's shadow, then its wave, right away
				if held.meg.is_empty() and held.pos.y > 4.0 and held.pos.y < 40.0:
					held.meg = {"state": &"tell", "st": 0.0, "wave_y": 0.0, "hit": false, "x": 0.0}
	if OS.get_environment("BITE") != "" and held and held.mode == RunSim.Mode.SWIM and held.shark.get("state", &"") == &"chase":
		var by := OS.get_environment("BITE").split_floats(",")
		held.pos = Vector2(held.islands[1].x + by[0], held.islands[1].y + by[1])
		_main.view.cam_x = held.pos.x * 0.55
		_main.view.cam_y = held.pos.y
		held.shark.pos = held.pos - Vector2(held.shark.head) * 1.4
		held.shark.stalk = 0.0
	if OS.get_environment("SKIP") != "" and _main.get("_over_t") >= float(OS.get_environment("SKIP")) and _main.get("state") == _main.State.PLAY:
		OS.set_environment("SKIP", "")
		_touches = [0.0]
	if OS.get_environment("GOALS") != "" and held and held.mode == RunSim.Mode.CAUGHT:
		for g: Dictionary in _main.goals.active.slice(0, int(OS.get_environment("GOALS"))):
			g.done = true
			g.have = g.need
		OS.set_environment("GOALS", "")
	if OS.get_environment("DOUBLED") != "" and _main.get("state") == _main.State.OVER:
		OS.set_environment("DOUBLED", "")
		_main.hud.doubled()
	if _when == "caught":
		if held and held.mode == RunSim.Mode.CAUGHT:
			_when = ""
			_next = _t
		else:
			return
	if _when == "rest":
		var sim: RunSim = _main.get("sim")
		if sim and sim.mode == RunSim.Mode.REST and sim.rest_island.get("kind") != &"beach":
			_when = ""
			_next = _t + 0.8
		else:
			return
	if _t >= _next:
		_next += _every
		var img := get_viewport().get_texture().get_image()
		var path := "%s/shot_%02d.png" % [_dir, _n]
		img.save_png(ProjectSettings.globalize_path(path))
		if OS.get_environment("HEAVY") != "" and RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) > int(OS.get_environment("HEAVY")):
			_what_is_heavy()
		print("SHOT ", path, " t=%.1f draws=%d tris=%d" % [_t, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		_n += 1
		if _n >= _count:
			get_tree().quit()


## HEAVY=130000: for every shot over that many triangles, print what they are, the biggest first (nodes the camera can't see count too).
func _what_is_heavy() -> void:
	var sums := {}
	for n: Node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not (n as GeometryInstance3D).is_visible_in_tree():
			continue
		var mesh: Mesh = null
		var times := 1
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
			var mm := (n as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			times = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		elif n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
		if mesh == null or times == 0:
			continue
		var one := 0
		for i in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(i)
			one += ((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		var key := "%s %d" % [mesh.resource_name if mesh.resource_name != "" else (str(n.name) if not str(n.name).begins_with("@") else mesh.get_class()), one]
		sums[key] = int(sums.get(key, 0)) + times
	var keys := sums.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return int(x.get_slice(" ", x.get_slice_count(" ") - 1)) * sums[x] > int(y.get_slice(" ", y.get_slice_count(" ") - 1)) * sums[y])
	for k: String in keys.slice(0, 14):
		print("  HEAVY ", k, " x", sums[k])
