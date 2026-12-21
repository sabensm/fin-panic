shader_type spatial;
// The character look: flat clean colour, one soft sun, a bright edge and a wet glint. Colours come from the mesh's
// vertices (soft shadow in the creases is already painted into them); wardrobe pieces and skin are recoloured here.
//
// The lighting is worked out in fragment(), not light(): Godot skips light() when force_vertex_shading is on, and that
// is the default on phones (docs.godotengine.org 4.7, spatial shaders, "Light built-ins", read 2026-12-21). This way
// the iPhone looks the same as the Mac, and it costs no light pass.
render_mode unshaded, cull_back, shadows_disabled;

uniform vec3 sun_dir = vec3(-0.396, 0.788, 0.472);  // towards the sun, world space: matches OceanView.add_light
uniform vec3 sun_col = vec3(0.92, 0.84, 0.72);
uniform vec3 sky_col = vec3(0.50, 0.62, 0.74);
uniform vec3 sea_col = vec3(0.30, 0.52, 0.58);
uniform float rim = 0.24;
uniform float gloss = 0.22;

// Recolouring: the mesh is painted in zones A, B and C.
uniform bool recolor = false;
uniform vec3 col_a : source_color = vec3(1.0);
uniform vec3 col_b : source_color = vec3(1.0);
uniform vec3 col_c : source_color = vec3(1.0);
// Pattern printed on zone A in zone B's colour: 0 none, 1 hoops, 2 dots, 3 pinstripes, 4 centre stripe, 5 checks, 6 stars, 7 waves.
uniform int pattern = 0;
uniform float pattern_size = 0.2;

float edge(float d) {
	float w = max(fwidth(d), 0.0001);
	return smoothstep(-w, w, d);
}

float printed(vec2 p) {
	float s = pattern_size;
	if (pattern == 1) return edge(sin((p.y + 0.02) * PI * 2.0 / s));
	if (pattern == 2) {
		float row = floor(p.y / s);
		vec2 q = vec2(fract(p.x / s + 0.5 * mod(row, 2.0)), fract(p.y / s)) - 0.5;
		return edge(0.27 - length(q));
	}
	if (pattern == 3) return edge(sin(p.x * PI * 2.0 / s) - 0.55);
	if (pattern == 4) return edge(s * 0.5 - abs(p.x));
	if (pattern == 5) return edge(sin(p.x * PI * 2.0 / s) * sin(p.y * PI * 2.0 / s));
	if (pattern == 6) {
		float row = floor(p.y / s);
		vec2 q = vec2(fract(p.x / s + 0.5 * mod(row, 2.0)), fract(p.y / s)) - 0.5;
		float a = atan(q.x, q.y);
		float r = 0.24 + 0.12 * cos(a * 5.0);
		return edge(r - length(q));
	}
	if (pattern == 7) return edge(sin((p.y + sin(p.x * PI * 2.0 / s) * s * 0.18) * PI * 2.0 / s));
	return 0.0;
}

void fragment() {
	vec3 c = COLOR.rgb;
	if (recolor) {
		vec3 a = pattern == 0 ? col_a : mix(col_a, col_b, printed(UV));
		c = COLOR.r * a + COLOR.g * col_b + COLOR.b * col_c;
	}
	vec3 n = normalize(NORMAL);
	vec3 l = normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float sun = smoothstep(-0.45, 0.85, dot(n, l));  // the light wraps round: no hard dark side
	float high = dot(n, up) * 0.5 + 0.5;
	vec3 light = mix(sea_col, sky_col, high) + sun_col * sun * 0.72;
	float facing = clamp(dot(n, VIEW), 0.0, 1.0);
	float edge_light = pow(1.0 - facing, 2.6) * rim * (0.35 + 0.65 * high);
	float glint = smoothstep(0.90, 0.97, dot(n, normalize(l + VIEW))) * gloss;
	ALBEDO = c * light + (c * 0.95 + 0.05) * edge_light * 1.6 + (c * 0.85 + 0.15) * glint * sun;
}
