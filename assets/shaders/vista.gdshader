shader_type spatial;
// What stands behind a title screen's beach (build_beaches.py, scripts/view/postcard.gd): the same light and air as
// everything else, a slow sway for what grows (UV.x), and windows and lamps that are lit from inside (1 - UV.y).
render_mode unshaded, cull_back, shadows_disabled;
#include "res://assets/shaders/light.gdshaderinc"

global uniform float lamps;  // how much the lit windows glow: 0 at noon, 1 at dusk
const vec3 LAMP = vec3(1.0, 0.72, 0.30);

varying float far;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	far = length(at - CAMERA_POSITION_WORLD);
	float t = TIME * 1.1 + at.x * 0.15;
	VERTEX.x += UV.x * sin(t) * 0.0035 * far;
}

void fragment() {
	vec3 col = shaded(COLOR.rgb, normalize(NORMAL), VIEW, VIEW_MATRIX, -VERTEX.z, wetness(COLOR.a), 0.0);
	ALBEDO = mix(col, LAMP * 1.05, (1.0 - UV.y) * lamps);
}
