class_name Character
extends Node3D
## A low-poly character from art/export/*.glb (built by art/source/scripts/): one skinned mesh, posed in code.
## Poses are given in the model's own axes (Godot's: +X right, +Y up, +Z back), as if the limb still hung in its rest
## pose, so turn("armL", Vector3(90, 0, 0)) always means the same thing whatever way the bone happens to point.

const PAINT: StandardMaterial3D = preload("res://assets/materials/lowpoly_paint.tres")

var model: Node3D
var skel: Skeleton3D
var _bones := {}  ## name -> {i, p: parent's rest basis, rest: Transform3D}


func load_model(scene: PackedScene) -> void:
	model = scene.instantiate()
	add_child(model)
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		m.material_override = PAINT
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	for i in skel.get_bone_count():
		var parent := skel.get_bone_parent(i)
		_bones[skel.get_bone_name(i)] = {"i": i, "rest": skel.get_bone_rest(i),
			"p": skel.get_bone_global_rest(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY}


## Turn a bone by `deg` about the model's axes. k < 1 eases toward it (pose changes flow instead of snapping).
func turn(bone: StringName, deg: Vector3, k := 1.0) -> void:
	var b: Dictionary = _bones[bone]
	var p: Basis = b.p
	var q := Basis.from_euler(deg * (PI / 180.0))
	var want := (p.inverse() * q * p * (b.rest as Transform3D).basis).get_rotation_quaternion()
	if k < 1.0:
		want = skel.get_bone_pose_rotation(b.i).slerp(want, k)
	skel.set_bone_pose_rotation(b.i, want)


## Move a bone from its rest place by `by` metres along the model's axes.
func shift(bone: StringName, by: Vector3) -> void:
	var b: Dictionary = _bones[bone]
	skel.set_bone_pose_position(b.i, (b.rest as Transform3D).origin + (b.p as Basis).inverse() * by)


# --- Foam: flat, ragged, hand-cut white shapes on the water ------------------------------------------------------

## A strip of foam lying on the water, [z, half width] from front to back, with torn edges. Two cuts of the same shape
## swapped a few times a second (flip_foam) make it bubble.
static func make_foam(shape: Array, tear := 0.12, alpha := 0.8) -> Node3D:
	var n := Node3D.new()
	var rng := RandomNumberGenerator.new()
	for cut in 2:
		rng.seed = 11 + cut
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var last := []
		var steps := 4
		for i in (shape.size() - 1) * steps + 1:
			var a: Array = shape[mini(i / steps, shape.size() - 1)]
			var b: Array = shape[mini(i / steps + 1, shape.size() - 1)]
			var t := float(i % steps) / steps
			var z := lerpf(a[0], b[0], t)
			var hw := lerpf(a[1], b[1], t)
			var out := tear if (i + cut) % 2 == 0 else -tear * 0.4
			var row := [Vector3(-maxf(0.0, hw + out * rng.randf_range(0.5, 1.3)), 0, z + rng.randf_range(-0.04, 0.04)),
				Vector3(maxf(0.0, hw + out * rng.randf_range(0.5, 1.3)), 0, z + rng.randf_range(-0.04, 0.04))]
			if not last.is_empty():
				for v: Vector3 in [last[0], last[1], row[1], last[0], row[1], row[0]]:
					st.add_vertex(v)
			last = row
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = foam_mat(alpha)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = cut == 0
		n.add_child(mi)
	return n


static func flip_foam(n: Node3D, t: float) -> void:
	var which := int(t * 7.0) % 2
	for i in 2:
		(n.get_child(i) as Node3D).visible = i == which


static var _foam_mats := {}

static func foam_mat(alpha: float) -> StandardMaterial3D:
	if not _foam_mats.has(alpha):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1, 1, 1, alpha)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.render_priority = 2  # over the water
		_foam_mats[alpha] = m
	return _foam_mats[alpha]


# --- Spray: chunky drops ------------------------------------------------------------------------------------------

static var _drop: ArrayMesh

## One faceted drop of water (an eight-sided gem).
static func drop_mesh() -> ArrayMesh:
	if _drop == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for sy in [1.0, -1.0]:
			for i in 4:
				var a := Vector3(cos(i * PI / 2), 0, sin(i * PI / 2))
				var b := Vector3(cos((i + 1) * PI / 2), 0, sin((i + 1) * PI / 2))
				for v: Vector3 in ([Vector3(0, sy, 0), a, b] if sy > 0 else [Vector3(0, sy, 0), b, a]):
					st.add_vertex(v)
		st.generate_normals()
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("f4fdff")
		m.roughness = 1.0
		m.emission_enabled = true
		m.emission = Color("8fb9c4")
		m.emission_energy_multiplier = 0.45
		st.set_material(m)
		_drop = st.commit()
	return _drop


## A little fountain of drops that never stops: set_spray() moves it on. `spread` = how far they fly.
static func make_spray(count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = drop_mesh()
	mm.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 6, 8))
	return mi


static func set_spray(mi: MultiMeshInstance3D, t: float, size: float, spread: float, height: float, back := 0.6) -> void:
	var mm := mi.multimesh
	for i in mm.instance_count:
		var f := t * (1.7 + 0.13 * (i % 3)) + i * 0.618
		var life := fposmod(f, 1.0)
		var seed_i := floorf(f) * 7.31 + i * 2.39
		var dir := Vector3(sin(seed_i * 3.1), 0, absf(cos(seed_i * 1.7)) * back + (1.0 - back) * cos(seed_i * 1.7))
		var at := dir * spread * life + Vector3(0, height * 4.0 * life * (1.0 - life), 0)
		var s := size * (1.0 - life * 0.7) * (0.7 + 0.5 * absf(sin(seed_i)))
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(seed_i, f * 5.0, 0)).scaled(Vector3.ONE * maxf(s, 0.001)), at))
