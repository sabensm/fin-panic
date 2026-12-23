shader_type spatial;
// The character look: flat clean colour, the three lights of the bible (§5) and a wet glint. Colours come from the mesh's
// vertices (soft shadow in the creases is already painted into them); wardrobe pieces and skin are recoloured here.
// The light itself is in light.gdshaderinc, shared with the ground.
render_mode unshaded, cull_back, shadows_disabled;

#include "res://assets/shaders/light.gdshaderinc"

// Recolouring: the mesh is painted in zones A, B and C.
uniform bool recolor = false;
uniform vec3 col_a : source_color = vec3(1.0);
uniform vec3 col_b : source_color = vec3(1.0);
uniform vec3 col_c : source_color = vec3(1.0);
// Pattern printed on zone A in zone B's colour: 0 none, 1 hoops, 2 dots, 3 pinstripes, 4 centre stripe, 5 checks, 6 stars, 7 waves.
uniform int pattern = 0;
uniform float pattern_size = 0.2;
uniform float flesh = 0.0;  // 1 = skin
// A lump going down a shark's throat (the ending): how fat (m), and where along the body (z, nose at -2).
uniform float swell = 0.0;
uniform float swell_at = 0.0;

void vertex() {
	if (swell > 0.0) {
		float d = (VERTEX.z - swell_at) / 0.45;
		VERTEX.xy += VERTEX.xy / max(length(VERTEX.xy), 0.2) * swell * exp(-d * d) * smoothstep(-0.45, 0.1, VERTEX.z);  // the jaw keeps its shape
	}
}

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
		// The three zones add up to how open a spot is: tint the creases, red on skin and blue on everything else.
		float shut = 1.0 - clamp(COLOR.r + COLOR.g + COLOR.b, 0.0, 1.0);
		c *= mix(vec3(1.0), mix(vec3(0.84, 0.95, 1.16), vec3(1.42, 0.92, 0.74), flesh), shut);
	}
	ALBEDO = shaded(c, normalize(NORMAL), VIEW, VIEW_MATRIX, -VERTEX.z, wetness(COLOR.a), flesh);
}
