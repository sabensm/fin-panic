shader_type spatial;
// The sea out to the horizon round a title screen (scripts/view/postcard.gd): the swim's own water is a sheet 140 m long,
// and every other camera looks down. Same colours as the sea floor seen through the surface, streaked flat by distance.
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://assets/shaders/light.gdshaderinc"

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 base : source_color = vec3(0.259, 0.769, 0.961);
uniform vec3 pale : source_color = vec3(0.478, 0.890, 0.949);
uniform vec3 deep : source_color = vec3(0.180, 0.702, 0.941);

varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float patches = texture(noise, wp.xz * vec2(0.006, 0.0137)).r;
	vec3 col = mix(base, pale, smoothstep(0.52, 0.72, patches) * 0.8);
	col = mix(col, deep, smoothstep(0.50, 0.30, patches));
	ALBEDO = airy(col * sea_mood, -VERTEX.z);
}
