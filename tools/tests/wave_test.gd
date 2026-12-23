extends SceneTree
## The island wave: the waving arm must stay clear of the big head and whatever hat it wears, all the way through.
##   tools/run_headless.sh 60 --path . --script res://tools/tests/wave_test.gd

const CLEAR := 0.03  ## m (model size) between the arm and the head

var fails := 0


func _init() -> void:
	var s := SwimmerView.new()
	var skin: MeshInstance3D = s.model.find_children("Skin", "MeshInstance3D", true, false)[0]
	var fore := _points(s, skin, ["foreL"])
	_check(fore.size() > 50, "found the forearm (%d points)" % fore.size())
	for hat: StringName in _hats():
		s.wear(Cosmetics.dressed([String(hat)]))
		var head := _points(s, skin, ["head"])
		for slot: String in s._worn:
			if s._worn[slot]:
				head.append_array(_points(s, s._worn[slot], ["head"]))
		var sim := RunSim.new(1)
		var worst := 99.0
		var when := 0.0
		for i in 60:
			sim.t = i * 0.05  # the 3 s it waves for
			s.sync(sim, 0.0)
			var to_head := _pose(s, "head").affine_inverse() * _pose(s, "foreL")
			for p in fore:
				var q := to_head * p
				# Clear when it's further out from the head's axis than anything on the head at that height and side.
				var side := Vector2(q.x, q.y)  # the head bone's Z points up
				for h in head:
					if absf(h.z - q.z) < 0.04 and absf(Vector2(h.x, h.y).angle_to(side)) < 0.15:
						var d := side.length() - Vector2(h.x, h.y).length()
						if d < worst:
							worst = d
							when = sim.t
		_check(head.size() > 200 and worst > CLEAR and worst < 1.0, "%s: the waving arm clears the head by %.3f m (t %.2f)" % [hat, worst, when])
	print("FAILS: %d" % fails)
	s.free()
	quit(0 if fails == 0 else 1)


func _hats() -> Array:
	return Cosmetics.ITEMS.keys().filter(func(id: StringName) -> bool: return String(id).begins_with("hat_"))


func _pose(s: SwimmerView, bone: String) -> Transform3D:
	var i := s.skel.find_bone(bone)
	var at := Transform3D.IDENTITY
	while i >= 0:  # by hand: the skeleton only works its global poses out inside the tree
		at = s.skel.get_bone_pose(i) * at
		i = s.skel.get_bone_parent(i)
	return at


## A mesh's points that mostly follow one of these bones, in that bone's own space (every 3rd: plenty).
func _points(s: SwimmerView, m: MeshInstance3D, bones: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for surf in m.mesh.get_surface_count():
		var a := m.mesh.surface_get_arrays(surf)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var per := b.size() / v.size()
		for i in range(0, v.size(), 3):
			for k in per:
				if w[i * per + k] > 0.6:
					var bind := b[i * per + k]
					var bone_name := String(m.skin.get_bind_name(bind))
					if bone_name == "":
						bone_name = s.skel.get_bone_name(m.skin.get_bind_bone(bind))
					if bone_name in bones:
						out.append(m.skin.get_bind_pose(bind) * v[i])
	return out


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print("ok    " if ok else "FAIL: ", what)
