shader_type spatial;
// The sea floor, 2.6 m down (bible CV-1, MT-4, MT-5): calm pale and deep patches, with a soft sun net on the pale ones.
// All its noise comes from one small tiling picture (build_water_noise.py): R big soft patches, G the net, B fine.
render_mode unshaded, shadows_disabled;
#include "res://assets/shaders/light.gdshaderinc"

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 base : source_color = vec3(0.259, 0.769, 0.961);
uniform vec3 pale : source_color = vec3(0.478, 0.890, 0.949);
uniform vec3 deep : source_color = vec3(0.180, 0.702, 0.941);
uniform vec3 net_col : source_color = vec3(0.86, 1.0, 0.98);

varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wp.xz;
	float patches = texture(noise, p * 0.0137).r;
	vec3 col = mix(base, pale, smoothstep(0.52, 0.72, patches));
	col = mix(col, deep, smoothstep(0.46, 0.28, patches));
	// Two nets sliding over each other: only where they agree is it bright, so it breathes and breaks up.
	vec2 bend = vec2(texture(noise, p * 0.021 + TIME * 0.004).b, texture(noise, p.yx * 0.021 - TIME * 0.003).b) * 0.07;
	float net = min(texture(noise, p * 0.036 + bend + TIME * vec2(0.006, 0.004)).g, texture(noise, p * 0.029 - bend.yx - TIME * vec2(0.005, -0.003)).g);
	col = mix(col, net_col, net * 0.40 * smoothstep(0.48, 0.68, patches));
	ALBEDO = airy(col * sea_mood, -VERTEX.z);
}
