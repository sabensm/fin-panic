class_name Character
extends Node3D
## A character from art/export/*.glb (built by art/source/scripts/): soft low-poly, skinned, posed in code.
## Poses are given in the model's own axes (Godot's: +X right, +Y up, +Z back), as if the limb still hung in its rest
## pose, so turn("armL", Vector3(90, 0, 0)) always means the same thing whatever way the bone happens to point.

const PAINT: ShaderMaterial = preload("res://assets/materials/character.tres")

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


## Squash or stretch a bone about its own pivot (eyelids, mouths, tongues), along the model's axes.
func stretch(bone: StringName, by: Vector3) -> void:
	var b: Dictionary = _bones[bone]
	var r: Basis = (b.p as Basis) * (b.rest as Transform3D).basis  # rest bones line up with the axes: only the order changes
	skel.set_bone_pose_scale(b.i, (r.inverse() * by).abs().max(Vector3.ONE * 0.001))


# --- Foam: flat white shapes with soft scalloped edges ------------------------------------------------------------

## A strip of foam lying on the water, [z, half width] from front to back, edged with round bubbles like a cartoon
## cloud. Two cuts of the same shape swapped a few times a second (flip_foam) make it bubble.
static func make_foam(shape: Array, lobe := 0.12, alpha := 0.8) -> Node3D:
	var n := Node3D.new()
	var key := str([shape, lobe])
	if not _foams.has(key):
		_foams[key] = _cut_foam(shape, lobe)
	for cut in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = _foams[key][cut]
		mi.material_override = foam_mat(alpha)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = cut == 0
		n.add_child(mi)
	return n


static var _foams := {}  ## shape -> its two meshes, kept: cutting one takes a few milliseconds

static func _cut_foam(shape: Array, lobe: float) -> Array[ArrayMesh]:
	var out_meshes: Array[ArrayMesh] = []
	var z0 := float(shape[0][0])
	var z1 := float(shape[-1][0])
	var rng := RandomNumberGenerator.new()
	for cut in 2:
		rng.seed = 21 + cut
		var edge: Array[Array] = [[], []]  # bubbles down each side: [z, how far out, radius]
		for side in 2:
			var z := z0
			while z < z1 - lobe:
				var r := lobe * rng.randf_range(1.1, 1.9) * lerpf(1.0, 0.65, (z - z0) / (z1 - z0))
				z = maxf(z, z0 + r)
				edge[side].append([z, maxf(0.0, _width(shape, z) - r * 0.45), r])
				z += r * rng.randf_range(1.15, 1.5)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var last: Array[Vector3] = []
		var steps := int((z1 - z0) / 0.03)
		for i in steps + 1:
			var z := lerpf(z0, z1, float(i) / steps)
			var row: Array[Vector3] = []
			for side in 2:
				var out := 0.0
				for q: Array in edge[side]:
					var d := absf(z - float(q[0]))
					if d < float(q[2]):
						out = maxf(out, float(q[1]) + sqrt(float(q[2]) * float(q[2]) - d * d))
				row.append(Vector3(out if side else -out, 0, z))
			if not last.is_empty():
				for v: Vector3 in [last[0], last[1], row[1], last[0], row[1], row[0]]:
					st.add_vertex(v)
			last = row
		out_meshes.append(st.commit())
	return out_meshes


static func _width(shape: Array, z: float) -> float:
	for i in shape.size() - 1:
		if z <= float(shape[i + 1][0]):
			return lerpf(shape[i][1], shape[i + 1][1], smoothstep(float(shape[i][0]), float(shape[i + 1][0]), z))
	return shape[-1][1]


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


# --- Spray: fat round drops ---------------------------------------------------------------------------------------

static var _drop: SphereMesh

static func drop_mesh() -> SphereMesh:
	if _drop == null:
		_drop = SphereMesh.new()
		_drop.radius = 0.8
		_drop.height = 1.6
		_drop.radial_segments = 10
		_drop.rings = 5
		var m := ShaderMaterial.new()
		m.shader = Cosmetics.SHADER
		m.set_shader_parameter("recolor", true)  # vertices without colours read as white = every zone at once
		m.set_shader_parameter("col_a", Color("f4fdff"))
		m.set_shader_parameter("col_b", Color.BLACK)
		m.set_shader_parameter("col_c", Color.BLACK)
		m.set_shader_parameter("sky_col", Vector3(0.75, 0.85, 0.9))
		m.set_shader_parameter("sea_col", Vector3(0.6, 0.8, 0.88))
		_drop.material = m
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
