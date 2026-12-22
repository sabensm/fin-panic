shader_type spatial;
// A whirlpool: arms of foam running down into a dark blue middle, inside one ragged ring of foam.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://assets/shaders/light.gdshaderinc"
uniform float spin = 1.0;
uniform vec3 lip : source_color = vec3(0.259, 0.769, 0.961);
uniform vec3 deep : source_color = vec3(0.05, 0.27, 0.56);
const float EDGE = 0.90;  // of the plane: the whirlpool's own radius

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c) / EDGE;
	float a = atan(c.y, c.x);
	float w = max(fwidth(r), 0.002);
	float turn = a * 3.0 + spin * (log(max(r, 0.03)) * 5.0 - TIME * 4.0);
	float arm = sin(turn);
	float cut = mix(0.35, 0.80, smoothstep(0.15, 0.95, r));  // thick near the middle, thin at the rim
	float foam = smoothstep(cut, cut + 0.14, arm) * smoothstep(0.10, 0.22, r) * (1.0 - smoothstep(0.80, 0.95, r));
	float ragged = 0.97 + 0.020 * sin(a * 11.0 + TIME * 1.5 * spin) + 0.014 * sin(a * 19.0 - TIME * 2.2 * spin);
	float ring = smoothstep(-w, w, r - ragged + 0.055) * smoothstep(-w, w, ragged - r + 0.03);
	vec3 col = mix(deep, lip, smoothstep(0.05, 0.95, r));
	col = mix(col, vec3(1.0), max(foam * 0.92, ring));
	ALBEDO = airy(col, -VERTEX.z);
	ALPHA = max(ring, (1.0 - smoothstep(ragged - 0.05, ragged, r)) * max(mix(0.95, 0.55, r), foam));
}
