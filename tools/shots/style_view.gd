class_name StyleView
extends OceanView
## Kickoff only: the game's own view with the world redrawn in one of three looks, for the style frames.
## Props come from art/source/scripts/build_world_frames.py (PROPS folder), water from the shaders below.

const NOISE := """
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2 h22(vec2 p) { float n = h21(p); return vec2(n, h21(p + n + 7.7)); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return vn(p) * 0.6 + vn(p * 2.1 + 9.0) * 0.3 + vn(p * 4.3 + 3.0) * 0.1; }
// Soft sun net: the borders between drifting cells.
float web(vec2 p, float t) {
	vec2 g = floor(p); vec2 f = fract(p); float a = 9.0; float b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 o = vec2(float(x), float(y));
		vec2 r = o + 0.5 + 0.38 * sin(t + 6.283 * h22(g + o)) - f;
		float d = length(r);
		if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
	}
	return b - a;
}
uniform vec4 isl[3];  // x, z, radius, foam on
uniform vec3 wob[3];
// Metres from an island's waterline (the same wobbly outline the build script cuts).
float shore(vec2 p) {
	float best = 99.0;
	for (int i = 0; i < 3; i++) {
		if (isl[i].w < 0.5) continue;
		vec2 d = p - isl[i].xy; float a = atan(-d.y, d.x);
		float r = isl[i].z * 1.03 * (1.0 + 0.055 * (sin(a * 2.0 + wob[i].x) + 0.6 * sin(a * 3.0 + wob[i].y) + 0.35 * sin(a * 5.0 + wob[i].z)));
		best = min(best, length(d) - r);
	}
	return best;
}
float aa(float d) { float w = clamp(fwidth(d), 0.0005, 0.03); return smoothstep(-w, w, d); }
"""

## Air: the sea pales with distance too, by the same amount as the props (style_light.gdshader).
const AIR := """
vec3 airy(vec3 c, float d) { return mix(c, vec3(0.80, 0.95, 0.99), smoothstep(31.0, 47.0, d) * 0.34); }
"""

const FLOORS := {
	&"lagoon": """
void fragment() {
	vec2 p = wp.xz;
	float s = shore(p);
	vec3 col = vec3(0.260, 0.770, 0.960);
	float patch = fbm(p * 0.085 + 3.0);
	col = mix(col, vec3(0.480, 0.890, 0.950), smoothstep(0.50, 0.66, patch));
	col = mix(col, vec3(0.180, 0.700, 0.940), smoothstep(0.43, 0.30, patch));
	// Sun net: wide, soft and broken up, only where the bottom is pale. It must never out-shout a shell.
	vec2 bend = vec2(vn(p * 0.35 + TIME * 0.05), vn(p * 0.35 + 17.0)) * 1.6;
	float e = web(p * 0.27 + bend, TIME * 0.6);
	float where = smoothstep(0.36, 0.62, patch) * (0.35 + 0.65 * vn(p * 0.22 + 31.0));
	col += vec3(0.60, 0.85, 0.75) * (1.0 - smoothstep(0.0, 0.26, e)) * 0.15 * where;
	ALBEDO = pow(col, vec3(2.2));
}
""", &"toy": "void fragment() { ALBEDO = pow(vec3(0.07, 0.33, 0.80), vec3(2.2)); }",
	&"postcard": "void fragment() { ALBEDO = pow(vec3(0.60, 0.86, 0.80), vec3(2.2)); }",
}

const WATERS := {
	&"lagoon": """
void fragment() {
	vec2 p = wp.xz;
	float s = shore(p);
	vec3 col = vec3(0.26, 0.77, 0.96); float a = 0.20;
	// The shallows: sand showing through, fading out to sea.
	float shallow = smoothstep(4.2, 0.2, s + (fbm(p * 0.35 + 5.0) - 0.5) * 2.2);
	col = mix(col, mix(vec3(0.46, 0.88, 0.82), vec3(0.93, 0.93, 0.74), smoothstep(0.55, 1.0, shallow)), smoothstep(0.0, 0.3, shallow));
	a = mix(a, 0.92, shallow);
	// Foam: one fat soft line at the sand, a thinner one breathing out from it.
	float w = (vn(p * 1.5 + TIME * 0.25) - 0.5) * 0.5;
	float line = aa(0.42 + w - s) * step(-1.5, s);
	float out_at = 1.25 + 0.25 * sin(TIME * 0.9);
	float ring = aa(0.10 + 0.05 * w - abs(s - out_at - w * 0.9)) * aa(vn(p * 0.9 - 4.0) - 0.34);
	// Glints: a few short curved strokes, never dots.
	vec2 q = p * vec2(0.24, 0.40); vec2 id = floor(q); vec2 f = fract(q) - 0.5; float h = h21(id);
	f.x += (h - 0.5) * 0.4; f.y += (h21(id + 5.0) - 0.5) * 0.5;
	float blink = smoothstep(0.35, 0.9, sin(TIME * 0.8 + h * 40.0));
	float arc = abs(f.y - 0.55 * f.x * f.x * 2.0) ;
	float stroke = aa(0.028 * (1.0 - smoothstep(0.0, 0.22, abs(f.x))) - arc) * step(0.55, h) * blink * step(2.0, s);
	col = mix(col, vec3(1.0), max(max(line, ring * 0.75), stroke * 0.65));
	a = max(max(a, line), max(ring * 0.75, stroke * 0.65));
	ALBEDO = pow(col, vec3(2.2)); ALPHA = a;
}
""", &"toy": """
void fragment() {
	vec2 p = wp.xz;
	float s = shore(p);
	vec3 col = vec3(0.086, 0.370, 0.850);
	float swell = sin(p.y * 0.55 + sin(p.x * 0.35) * 1.4 + TIME * 0.7);
	col = mix(col, vec3(0.130, 0.460, 0.930), smoothstep(-0.2, 0.9, swell));
	col = mix(col, vec3(0.160, 0.700, 0.960), smoothstep(2.6, 0.6, s));
	// Vinyl highlights: fat comma strokes on the swells.
	vec2 q = p * vec2(0.20, 0.27); vec2 id = floor(q); vec2 f = fract(q) - 0.5; float h = h21(id);
	f += (h22(id) - 0.5) * 0.4;
	float th = 0.050 * sqrt(max(0.0, 1.0 - pow(abs(f.x) / 0.26, 2.0)));
	float comma = aa(th - abs(f.y + 1.1 * f.x * f.x)) * step(0.45, h) * step(2.5, s);
	col = mix(col, vec3(0.42, 0.72, 1.0), comma * 0.75);
	ALBEDO = pow(col, vec3(2.2)); ALPHA = 0.94;
}
""", &"postcard": """
void fragment() {
	vec2 p = wp.xz;
	float s = shore(p);
	vec3 paper = vec3(0.655, 0.880, 0.820); vec3 cream = vec3(1.0, 0.975, 0.90); vec3 deep = vec3(0.420, 0.760, 0.740);
	vec3 col = mix(paper, vec3(0.590, 0.845, 0.800), aa(fbm(p * vec2(0.05, 0.11)) - 0.5));
	// Printed wave marks: rows of little double curls.
	vec2 q = p * vec2(0.30, 0.42); q.x += 0.5 * mod(floor(q.y), 2.0) + sin(TIME * 0.5 + floor(q.y)) * 0.08;
	vec2 id = floor(q); vec2 f = fract(q) - 0.5; float h = h21(id);
	float y = f.y - 0.07 * abs(sin(f.x * 3.14159 * 2.0 / 0.5 * 0.5));
	float mark = aa(0.022 - abs(y)) * aa(0.25 - abs(f.x)) * step(0.45, h) * step(3.2, s);
	col = mix(col, deep, mark);
	for (int i = 0; i < 3; i++) {
		float at = 0.25 + float(i) * 0.85 + 0.12 * sin(TIME * 0.8 + float(i));
		float half_w = i == 0 ? 0.36 : 0.15 - 0.03 * float(i);
		col = mix(col, cream, aa(half_w - abs(s - at)));
	}
	ALBEDO = pow(col, vec3(2.2)); ALPHA = 1.0;
}
""",
}

const LANE := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float warn = 0.0;
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0; float along = UV.y;
	float chev = fract(along * 5.0 + x * 0.55 + TIME * 3.0);
	float stripe = smoothstep(0.0, 0.03, chev) * (1.0 - smoothstep(0.46, 0.49, chev));
	float edge = 1.0 - smoothstep(0.94, 1.0, x); float rail = smoothstep(0.80, 0.84, x);
	float fade = smoothstep(0.0, 0.06, along) * (1.0 - smoothstep(0.86, 1.0, along));
	vec3 red = mix(vec3(1.0, 0.46, 0.08), vec3(1.0, 0.16, 0.12), warn);
	vec3 col = mix(red, vec3(1.0, 0.95, 0.85), rail);
	ALBEDO = pow(col, vec3(2.2));
	ALPHA = edge * fade * max(max(stripe * 0.95, rail * 0.9), 0.38);
}
"""

const BLOB := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color; uniform float soft = 0.5;
void fragment() { float r = length(UV * 2.0 - 1.0); ALBEDO = tint.rgb; ALPHA = tint.a * (1.0 - smoothstep(1.0 - soft, 1.0, r)); }
"""

const WOB := Vector3(1.4824, 0.6479, 2.4872)  ## the build script's outline(seed 4)

var look: StringName = &"lagoon"
var lit := true  ## the kickoff lighting pass (LIGHT=0 = as first shown)
var props := ""  ## folder with the built props
var _meshes := {}
var _floor_m: ShaderMaterial


func _ready() -> void:
	if lit:
		var shared: Shader = load("res://assets/shaders/character.gdshader")  # in memory only: every character and prop follows
		shared.code = (load("res://tools/shots/style_light.gdshader") as Shader).code
	super()
	_lane_shader = Shader.new()
	_lane_shader.code = LANE


func prop(name_: String) -> MeshInstance3D:
	if not _meshes.has(name_):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file("%s/%s_%s.glb" % [props, look, name_], st) != OK:
			push_error("no prop " + name_)
		var root := doc.generate_scene(st)
		_meshes[name_] = (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh if not root is MeshInstance3D else (root as MeshInstance3D).mesh
		root.free()
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[name_]
	mi.material_override = Character.PAINT
	return mi


func _sheet(code: String, blend: bool) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, shadows_disabled%s;\nvarying vec3 wp;\n" % (", blend_mix, depth_draw_never" if blend else "") \
		+ NOISE + AIR + "void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }\n" \
		+ (code.replace("ALBEDO = pow(col,", "col = airy(col, -VERTEX.z); ALBEDO = pow(col,") if lit else code)
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


func _build_water() -> void:
	super()
	_water_mat = _sheet(WATERS[look], true)
	_water_mat.render_priority = 1
	_water.material_override = _water_mat
	_floor_m = _sheet(FLOORS[look], false)
	_floor.material_override = _floor_m


func set_sim(s: RunSim) -> void:
	var a := PackedVector4Array()
	var b := PackedVector3Array()
	for i in 3:
		var on := i < s.islands.size()
		var isl: Dictionary = s.islands[i] if on else {"x": 0.0, "y": 0.0, "r": 1.0}
		a.append(Vector4(isl.x, -isl.y, isl.r, 1.0 if on else 0.0))
		b.append(WOB)
	for m: ShaderMaterial in [_water_mat, _floor_m]:
		m.set_shader_parameter("isl", a)
		m.set_shader_parameter("wob", b)
	super(s)


func _build_buoys() -> void:
	_buoys = MultiMeshInstance3D.new()
	add_child(_buoys)
	for i in 40:
		for side in [-1.0, 1.0]:
			var n := prop("lane%d" % (i % 2))
			n.position = Vector3(side * (Tune.LANE_HALF + 0.9), 0.04, 30.0 - i * 3.0)
			_buoys.add_child(n)
	for side in [-1.0, 1.0]:
		_buoys.add_child(part(box(Vector3(0.07, 0.05, 130.0)), Color("fff6e6"), Vector3(side * (Tune.LANE_HALF + 0.9), 0.02, -50.0), Vector3.ZERO, Vector3.ONE, null, true))


func _make_island(isl: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.set_meta("island", true)
	n.position = w(Vector2(isl.x, isl.y))
	n.add_child(prop("island"))
	if look == &"toy":
		n.add_child(prop("puffs"))
	return n


func _make_item(it: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.position = w(Vector2(it.x, it.y))
	match it.kind:
		&"shell":
			var m := prop("shell")
			m.rotation.y = sin(float(it.id)) * 0.5
			m.scale = Vector3.ONE * 1.3
			n.add_child(m)
		&"jelly":
			n.add_child(prop("jelly"))
			n.rotation.y = float(it.id)
		&"nut":
			n.add_child(prop("nut"))
		&"coconut":
			n.add_child(prop("coconut"))
			n.add_child(prop("halo"))
			n.scale = Vector3.ONE * 1.25
		&"rope":
			n.position = w(Vector2(0.0, it.y))
			_rope_row(n, it)
		_:
			n.free()
			return super(it)
	return n


func _rope_span(n: Node3D, a: Vector3, b: Vector3) -> void:
	var len := (b - a).length()
	if len < 0.2:
		return
	n.add_child(part(box(Vector3(len, 0.12, 0.14)), Color("fff6e6"), (a + b) * 0.5 + Vector3(0, 0.04, 0), Vector3.ZERO, Vector3.ONE, null, true))
	var steps := int(len / 1.35)
	for i in steps + 1:
		var m := prop("row")
		m.position = a + (b - a) * (float(i) / maxf(steps, 1))
		n.add_child(m)


func _gap_buoy(n: Node3D, at: Vector3) -> void:
	var m := prop("gap")
	m.position = at
	m.scale = Vector3.ONE * 1.25
	n.add_child(m)


## A shadow: on the sea floor in clear water, on the surface otherwise.
func shade(p: Vector2, size: Vector2, yaw: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = _shader("blob", BLOB)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * 2.0
	mi.mesh = pm
	mi.scale = Vector3(size.x, 1.0, size.y)
	mi.rotation.y = yaw
	mi.material_override = m
	match look:
		&"lagoon":
			m.set_shader_parameter("tint", Color(0.0, 0.25, 0.42, 0.42))
			mi.position = w(p, -2.5) + Vector3(1.1, 0, -1.1)
		&"toy":
			m.set_shader_parameter("tint", Color(0.0, 0.10, 0.40, 0.45))
			m.render_priority = 2
			mi.position = w(p, 0.01) + Vector3(0.35, 0, 0.35)
		&"postcard":
			m.set_shader_parameter("tint", Color(0.12, 0.42, 0.48, 0.55))
			m.set_shader_parameter("soft", 0.06)
			m.render_priority = 2
			mi.position = w(p, 0.01) + Vector3(0.75, 0, 0.55)
	add_child(mi)


func reef(p: Vector2, which: int, yaw: float) -> void:
	var m := prop("reef%d" % which)
	m.position = w(p, -2.6)
	m.rotation.y = yaw
	add_child(m)


## The ring under a shark that's winding up: solid, so it never washes out to pink.
func _sync_warning(s: Dictionary, n: Node3D) -> void:
	super(s, n)
	var alarm: MeshInstance3D = n.get_node("Alarm")
	if alarm.visible:
		(alarm.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.18, 0.12, 0.96)


## The soft dark line where a floating thing meets the water.
func contact(p: Vector2, size: Vector2, yaw := 0.0, strength := 0.42, h := 0.015) -> void:
	_blob(w(p, h), size, yaw, Color(0.03, 0.16, 0.42, strength), 0.75)


func _blob(at: Vector3, size: Vector2, yaw: float, c: Color, soft: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = _shader("blob", BLOB)
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("soft", soft)
	m.render_priority = 2
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * 2.0
	mi.mesh = pm
	mi.scale = Vector3(size.x, 1.0, size.y)
	mi.rotation.y = yaw
	mi.position = at
	mi.material_override = m
	add_child(mi)
