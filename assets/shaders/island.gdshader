shader_type spatial;
// Islands: the character light on vertex colours, plus two things only land needs. Palms sway (how much is in the
// vertices' alpha, painted by build_islands.py) and whoever stands here gets a soft shadow that lies on the sand's own
// curve (bible LT-5, LT-7, MO-5).
render_mode unshaded, cull_back, shadows_disabled;
#include "res://assets/shaders/light.gdshaderinc"

uniform vec3 stand = vec3(0.0, 0.0, 1000000.0);  // the swimmer's feet, world space

varying vec3 wp;

void vertex() {
	float loose = 1.0 - COLOR.a;
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float t = TIME * 1.7 + at.z;
	VERTEX.x += loose * (sin(t) * 0.09 + sin(t * 2.3 + VERTEX.z * 1.5) * 0.025);
	VERTEX.z += loose * cos(t * 0.8 + VERTEX.x) * 0.05;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = lit(COLOR.rgb, normalize(NORMAL), VIEW, VIEW_MATRIX, -VERTEX.z);
	vec2 d = wp.xz - stand.xz;
	if (dot(d, d) < 9.0) {
		float feet = 1.0 - smoothstep(0.10, 1.0, length(d / vec2(0.85, 0.55)));
		vec2 away = normalize(vec2(0.64, -0.77));  // from the sun
		vec2 q = vec2(dot(d, away) - 0.85, dot(d, vec2(-away.y, away.x)));
		float body = 1.0 - smoothstep(0.45, 1.0, length(q / vec2(1.25, 0.62)));
		float k = max(feet * 0.60, body * 0.42) * (1.0 - smoothstep(1.2, 1.7, wp.y));
		col = mix(col, col * vec3(0.30, 0.28, 0.62), k);
	}
	ALBEDO = col;
}
