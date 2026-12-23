shader_type spatial;
// The surface (bible CV-2, MT-4, MT-6, MT-7): see-through, so a sunk shark still shows. It knows where the shores are, so
// one sheet draws every shallow and every line of foam, with nothing laid on top.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://assets/shaders/light.gdshaderinc"

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.259, 0.769, 0.961);
uniform vec3 aqua : source_color = vec3(0.459, 0.878, 0.820);
uniform vec3 sandy : source_color = vec3(0.929, 0.929, 0.741);
uniform float dip = 0.0;  // the sea darkens before the Megalodon's wave
uniform int shore_count = 0;
uniform vec4 shores[6];  // x, z, half width, half depth
uniform vec4 wobble[6];  // the outline's three phases (build_islands.py) and how strong

varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

// Metres out from the nearest waterline (99 = open sea).
float shore(vec2 p) {
	float best = 99.0;
	for (int i = 0; i < shore_count; i++) {
		vec2 d = p - shores[i].xy;
		float len = length(d);
		if (len > max(shores[i].z, shores[i].w) + 7.0) continue;
		float a = atan(-d.y, d.x);
		vec4 w = wobble[i];
		float r = length(shores[i].zw * d) / max(len, 0.01);  // near enough for a mild oval
		r *= 1.0 + w.w * (sin(a * 2.0 + w.x) + 0.6 * sin(a * 3.0 + w.y) + 0.35 * sin(a * 5.0 + w.z));
		best = min(best, len - r);
	}
	return best;
}

float line(float d) {
	float w = clamp(fwidth(d), 0.0005, 0.05);
	return smoothstep(-w, w, d);
}

float h21(vec2 p) {
	p = fract(p * vec2(0.1234, 0.4562));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y * 91.7);
}

void fragment() {
	vec2 p = wp.xz;
	vec3 col = tint;
	float a = 0.20;
	float s = shore(p);
	if (s < 7.0) {
		float shallow = smoothstep(4.2, 0.2, s + (texture(noise, p * 0.045).r - 0.5) * 3.4);
		col = mix(col, mix(aqua, sandy, smoothstep(0.55, 1.0, shallow)), smoothstep(0.0, 0.3, shallow));
		a = mix(a, 0.92, shallow);
		// A fat soft line at the sand, and a thin broken one breathing out from it.
		float w = texture(noise, p * 0.11 + TIME * 0.012).b - 0.5;
		float foam = line(0.42 + w * 0.7 - s) * step(-1.5, s);
		float out_at = 1.25 + 0.25 * sin(TIME * 0.9);
		float thin = line(0.10 + 0.05 * w - abs(s - out_at - w * 0.9)) * smoothstep(0.42, 0.47, texture(noise, p * 0.06 + 0.4).b);
		foam = max(foam, thin * 0.75);
		col = mix(col, vec3(1.0), foam);
		a = max(a, foam);
	} else {
		// Glints: a few short curved strokes that come and go. Never dots.
		vec2 q = p * vec2(0.24, 0.40);
		vec2 id = floor(q);
		float h = h21(id);
		if (h > 0.55) {
			vec2 f = fract(q) - 0.5 + vec2(h - 0.78, h21(id + 5.0) - 0.5) * 0.4;
			float thick = 0.030 * (1.0 - smoothstep(0.0, 0.22, abs(f.x)));
			float stroke = smoothstep(-0.008, 0.008, thick - 0.008 - abs(f.y - 1.1 * f.x * f.x)) * smoothstep(0.35, 0.9, sin(TIME * 0.8 + h * 40.0));
			col = mix(col, vec3(1.0), stroke * 0.65);
			a = max(a, stroke * 0.65);
		}
	}
	col = mix(col, col * vec3(0.18, 0.22, 0.45), dip);
	a = mix(a, max(a, 0.62), dip);
	ALBEDO = airy(col * sea_mood, -VERTEX.z);
	ALPHA = a;
}
