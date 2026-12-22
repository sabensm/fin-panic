shader_type spatial;
// Moving water you can ride or fight: a pale band with fat soft chevrons sliding the way it pushes (currents and rips).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://assets/shaders/light.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec2 size = vec2(5.2, 16.0);  // metres: across, along
uniform float speed = 3.0;  // m/s; the plane's -Z is the way it goes
uniform float every = 2.6;  // metres from one chevron to the next
uniform vec3 band : source_color = vec3(0.478, 0.890, 0.949);

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * size.x, (1.0 - UV.y) * size.y);
	float cols = max(1.0, floor(size.x / 3.6 + 0.5));
	float x = abs(fract(p.x / size.x * cols + 0.5 * mod(cols + 1.0, 2.0) + 0.5 * mod(cols, 2.0)) - 0.5) * size.x / cols;
	float bend = sqrt(x * x + 0.05);  // a rounded tip
	float d = abs(fract((p.y + bend * 0.85 - TIME * speed) / every) - 0.5) * every;
	float w = max(fwidth(p.y), 0.002);
	float arm = 0.24 * (1.0 - smoothstep(0.55, 1.10, x));
	float mark = smoothstep(-w, w, arm - d) * (1.0 - smoothstep(0.9, 1.1, x));
	float edge = (texture(noise, p * 0.09 + vec2(0.0, -TIME * speed * 0.05)).b - 0.5) * 1.1;
	float side = smoothstep(0.0, 0.5, size.x * 0.5 - abs(p.x) + edge - 0.35);
	float ends = smoothstep(0.0, 1.8, min(p.y, size.y - p.y) + edge);
	ALBEDO = airy(mix(band, vec3(1.0), mark), -VERTEX.z);
	ALPHA = side * ends * max(0.50, mark * 0.92);
}
