shader_type spatial;
// A floating fishing net (bible CV-8): fat brown cord in diamonds with a cream rope round it. torn opens a hole.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://assets/shaders/light.gdshaderinc"
uniform float torn = 0.0;
uniform vec2 size = vec2(5.0, 3.2);
uniform vec3 cord : source_color = vec3(0.541, 0.353, 0.208);
uniform vec3 rope : source_color = vec3(1.0, 0.965, 0.902);

void fragment() {
	vec2 p = (UV - 0.5) * size;
	p += vec2(sin(p.y * 2.1 + TIME * 1.1), sin(p.x * 1.7 + TIME * 0.9)) * 0.05;  // it breathes with the swell
	vec2 q = vec2(p.x + p.y, p.x - p.y) / 0.82;
	vec2 g = abs(fract(q) - 0.5);
	float near = (0.5 - max(g.x, g.y)) * 0.58;  // metres to the nearest cord
	float w = max(fwidth(p.x) + fwidth(p.y), 0.004) * 0.5;
	float line = smoothstep(-w, w, 0.050 - near);
	vec2 e = size * 0.5 - abs((UV - 0.5) * size);
	float edge = smoothstep(-w, w, 0.13 - min(e.x, e.y));
	vec2 c = UV - vec2(0.5, 0.55);
	float hole = torn * (1.0 - smoothstep(0.20, 0.24, length(c * vec2(1.0, 1.3)) + sin(atan(c.y, c.x) * 7.0) * 0.03));
	ALBEDO = airy(mix(cord, rope, edge), -VERTEX.z);
	ALPHA = max(max(line, 0.16) * (1.0 - hole), edge);
}
