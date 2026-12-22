shader_type spatial;
// A boat's wake: two ropes of foam spreading from the stern with churned water between them, breaking up as it ages.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

void fragment() {
	float age = 1.0 - UV.y;  // 0 at the boat
	float x = abs(UV.x - 0.5) * 2.0;
	float n = texture(noise, vec2(UV.x * 0.35, UV.y * 0.8 + TIME * 0.05)).b - 0.5;
	float at = mix(0.34, 0.80, sqrt(age)) + n * 0.16;
	float rope = 1.0 - smoothstep(0.09, 0.13, abs(x - at) + age * 0.05);
	float churn = (1.0 - smoothstep(at - 0.05, at, x)) * smoothstep(0.50, 0.56, texture(noise, vec2(UV.x * 0.8, UV.y * 1.7 + TIME * 0.12)).b + (1.0 - age) * 0.25);
	ALBEDO = vec3(1.0);
	ALPHA = max(rope * 0.95, churn * 0.70) * (1.0 - smoothstep(0.45, 1.0, age + n * 0.4));
}
